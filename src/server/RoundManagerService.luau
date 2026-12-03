--!strict
-- Orchestrates the endless round state machine:
-- Intermission -> MapVote -> Countdown -> ActiveRound (Tower Climb or Color Royale) -> Celebration

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared:WaitForChild("GameConfig"))
local PureLogic = require(Shared:WaitForChild("PureLogic"))
local Remotes = require(Shared:WaitForChild("Remotes"))

local BotDirectorService = require(script.Parent:WaitForChild("BotDirectorService"))
local ChaosService = require(script.Parent:WaitForChild("ChaosService"))
local DataService = require(script.Parent:WaitForChild("DataService"))
local LightingSetup = require(script.Parent:WaitForChild("LightingSetup"))
local LobbyBuilderService = require(script.Parent:WaitForChild("LobbyBuilderService"))
local MapGeneratorService = require(script.Parent:WaitForChild("MapGeneratorService"))
local ShopAndCosmeticsService = require(script.Parent:WaitForChild("ShopAndCosmeticsService"))

local RoundManagerService = {}

type ParticipantStats = {
	InRound: boolean,
	Eliminated: boolean,
	MaxHeight: number,
	CoinsCollected: number,
}

local playerRoundStats: { [Player]: ParticipantStats } = {}
local currentVoteOptions: { GameConfig.MapDef } = {}
local votesByVoterKey: { [string]: number } = {}
local lastRoundStatePayload: any = nil

local function computeVoteCounts(): { number }
	local counts = { 0, 0, 0 }
	for _, slot in pairs(votesByVoterKey) do
		if slot >= 1 and slot <= 3 then
			counts[slot] += 1
		end
	end
	return counts
end

local function broadcastState(payload: { [string]: any })
	lastRoundStatePayload = payload
	Remotes.get().RoundStateEvent:FireAllClients(payload)
end

local function refreshLobbyBoard()
	local top = DataService.getTopWinners(BotDirectorService.getLeaderboardEntries())
	LobbyBuilderService.refreshLeaderboard(top)
end

local function pickThreeVoteMaps(roundNumber: number): { GameConfig.MapDef }
	local allMaps = GameConfig.Maps
	local copy = table.clone(allMaps)
	-- Shuffle deterministically-random
	for i = #copy, 2, -1 do
		local j = math.random(1, i)
		copy[i], copy[j] = copy[j], copy[i]
	end
	local selected = { copy[1], copy[2], copy[3] }
	-- Ensure Color Royale appears regularly every 2-3 votes as an exciting change-of-pace option
	if roundNumber % 2 == 0 then
		local hasColor = false
		for _, m in ipairs(selected) do
			if m.Mode == "ColorRoyale" then
				hasColor = true
				break
			end
		end
		if not hasColor then
			selected[3] = GameConfig.findMap("color_royale")
		end
	end
	return selected
end

local function eliminateRealPlayer(
	plr: Player,
	chaosDef: GameConfig.ChaosEventDef,
	lavaStartBaseY: number
)
	local st = playerRoundStats[plr]
	if not st or not st.InRound or st.Eliminated then
		return
	end
	st.Eliminated = true
	st.InRound = false

	local character = plr.Character
	if character then
		local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if root then
			Remotes.get().VFXEvent:FireAllClients("LavaElimination", root.CFrame)
		end
		ShopAndCosmeticsService.teleportCharacterSafely(character, LobbyBuilderService.getRandomSpawnCFrame())
	end

	local reward = PureLogic.computeSurvivalReward(
		false,
		math.max(0, st.MaxHeight - lavaStartBaseY),
		st.CoinsCollected,
		chaosDef.CoinMult > 1,
		1.0
	)
	local gainedCoins = DataService.addCoins(plr, reward.Coins, true)
	DataService.addXPAndWin(plr, reward.XP, false)

	Remotes.get().ToastNotifyEvent:FireClient(plr, {
		Kind = "Eliminated",
		TextEN = `Eliminated! +{gainedCoins} Coins, +{reward.XP} XP`,
		TextKU = `لاڤاکە گرتتی! +{gainedCoins} کۆین، +{reward.XP} ئەزموون`,
	})
end

local function getSurvivorCount(): (number, { Player }, { BotDirectorService.SmartAgent })
	local alivePlayers: { Player } = {}
	for plr, st in pairs(playerRoundStats) do
		if plr.Parent and st.InRound and not st.Eliminated then
			table.insert(alivePlayers, plr)
		end
	end

	local aliveAgents: { BotDirectorService.SmartAgent } = {}
	for _, ag in ipairs(BotDirectorService.getActiveAgents()) do
		if ag.InActiveRound and not ag.Eliminated then
			table.insert(aliveAgents, ag)
		end
	end

	return (#alivePlayers + #aliveAgents), alivePlayers, aliveAgents
end

local function checkEliminations(chaosDef: GameConfig.ChaosEventDef, lavaStartBaseY: number)
	local lavaY = ChaosService.getLavaTopY()

	for plr, st in pairs(playerRoundStats) do
		if not plr.Parent then
			playerRoundStats[plr] = nil
		elseif st.InRound and not st.Eliminated then
			local char = plr.Character
			local hum = if char then char:FindFirstChildOfClass("Humanoid") else nil
			local root = if char then char:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
			if not char or not hum or not root or hum.Health <= 0 then
				eliminateRealPlayer(plr, chaosDef, lavaStartBaseY)
			else
				if root.Position.Y > st.MaxHeight then
					st.MaxHeight = root.Position.Y
				end
				if root.Position.Y <= lavaY + 1.85 then
					eliminateRealPlayer(plr, chaosDef, lavaStartBaseY)
				end
			end
		end
	end

	for _, ag in ipairs(BotDirectorService.getActiveAgents()) do
		if ag.InActiveRound and not ag.Eliminated then
			if ag.Humanoid.Health <= 0 or ag.RootPart.Position.Y <= lavaY + 1.85 then
				BotDirectorService.eliminateAgent(ag)
			end
		end
	end
end

local function runTowerRound(
	arena: MapGeneratorService.BuiltArena,
	chaosDef: GameConfig.ChaosEventDef
)
	local mapDef = arena.MapDef
	local startLavaY = 0.5
	local maxLavaY = mapDef.SummitHeight - 2.5

	ChaosService.spawnLavaSea(startLavaY, maxLavaY, mapDef.BaseLavaRiseSpeed, chaosDef)

	local totalSec = GameConfig.RoundTiming.TowerRoundSeconds
	local startedAt = os.clock()

	while true do
		local elapsed = os.clock() - startedAt
		local remaining = math.max(0, math.ceil(totalSec - elapsed))

		checkEliminations(chaosDef, 10)
		local totalAlive, alivePlayers, aliveAgents = getSurvivorCount()

		-- Build spectate target list (positions/names of living climbers)
		local survivorNames: { string } = {}
		for _, p in ipairs(alivePlayers) do
			table.insert(survivorNames, p.DisplayName)
		end
		for _, a in ipairs(aliveAgents) do
			table.insert(survivorNames, a.Persona.DisplayName)
		end

		broadcastState({
			Phase = "ActiveTower",
			TimeLeft = remaining,
			MapId = mapDef.Id,
			MapNameEN = mapDef.NameEN,
			MapNameKU = mapDef.NameKU,
			ChaosId = chaosDef.Id,
			ChaosNameEN = chaosDef.NameEN,
			ChaosNameKU = chaosDef.NameKU,
			LavaHeight = math.floor(ChaosService.getLavaTopY()),
			SummitHeight = mapDef.SummitHeight,
			AliveCount = totalAlive,
			SurvivorNames = survivorNames,
		})

		if totalAlive == 0 or elapsed >= totalSec then
			break
		end

		-- If lava reached max height and everyone remaining is safely on the Summit, finish cleanly!
		if ChaosService.getLavaTopY() >= maxLavaY - 0.5 then
			local allAtSummit = true
			for _, p in ipairs(alivePlayers) do
				local r = if p.Character then p.Character:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
				if not r or r.Position.Y < mapDef.SummitHeight - 1.5 then
					allAtSummit = false
					break
				end
			end
			if allAtSummit and elapsed > 20 then
				task.wait(1.2)
				break
			end
		end

		task.wait(0.2)
	end
end

local function runColorRoyaleRound(
	arena: MapGeneratorService.BuiltArena,
	chaosDef: GameConfig.ChaosEventDef
)
	local mapDef = arena.MapDef
	ChaosService.spawnLavaSea(10, 10, 0, chaosDef)

	local totalWaves = GameConfig.RoundTiming.ColorRoyaleWaves
	for wave = 1, totalWaves do
		local totalAlive = getSurvivorCount()
		if totalAlive == 0 then
			break
		end

		local chosenColor: any = MapGeneratorService.randomizeColorRoyaleBoard(arena.ColorTiles)
		if not chosenColor then
			break
		end

		BotDirectorService.announceColorRoyaleTarget(chosenColor.Id)

		-- Reaction window tightens each wave (4.4s -> 2.4s) for thrilling tension!
		local reactionWindow = math.max(2.4, 4.6 - (wave - 1) * 0.38)
		local waveStart = os.clock()

		while os.clock() - waveStart < reactionWindow do
			checkEliminations(chaosDef, 36)
			local left = math.max(0, reactionWindow - (os.clock() - waveStart))
			local aliveNow = getSurvivorCount()
			broadcastState({
				Phase = "ActiveColorRoyale",
				Wave = wave,
				TotalWaves = totalWaves,
				TimeLeft = tonumber(string.format("%.1f", left)) or 0,
				TargetColorId = chosenColor.Id,
				TargetColorEN = chosenColor.NameEN,
				TargetColorKU = chosenColor.NameKU,
				TargetColorRGB = {
					math.floor(chosenColor.Color.R * 255),
					math.floor(chosenColor.Color.G * 255),
					math.floor(chosenColor.Color.B * 255),
				},
				AliveCount = aliveNow,
			})
			if aliveNow == 0 then
				break
			end
			task.wait(0.15)
		end

		MapGeneratorService.dropNonMatchingTiles(arena.ColorTiles, chosenColor.Id)

		local dropHoldStart = os.clock()
		while os.clock() - dropHoldStart < 2.1 do
			checkEliminations(chaosDef, 36)
			task.wait(0.15)
		end
	end
end

function RoundManagerService.init()
	local remotes = Remotes.get()

	local function registerVote(voterKey: string, slotIndex: number)
		if #currentVoteOptions < 3 or slotIndex < 1 or slotIndex > 3 then
			return
		end
		votesByVoterKey[voterKey] = slotIndex
		local counts = computeVoteCounts()
		LobbyBuilderService.updateVoteDisplay(currentVoteOptions, counts)
	end

	LobbyBuilderService.setVoteHandler(registerVote)

	local function tryJoinActiveRound(player: Player)
		local arena = MapGeneratorService.getCurrentArena()
		local phase = if lastRoundStatePayload then lastRoundStatePayload.Phase else ""
		if not arena or (phase ~= "Countdown" and phase ~= "ActiveTower" and phase ~= "ActiveColorRoyale") then
			Remotes.get().ToastNotifyEvent:FireClient(player, {
				Kind = "Info",
				TextEN = "Next round starts in a few seconds!",
				TextKU = "خولی نوێ دوای چەند چرکەیەک دەست پێ دەکات!",
			})
			return
		end

		local existing = playerRoundStats[player]
		if existing and existing.InRound and not existing.Eliminated then
			return
		end
		if existing and existing.Eliminated then
			Remotes.get().ToastNotifyEvent:FireClient(player, {
				Kind = "Info",
				TextEN = "You played this round — next match starts very soon!",
				TextKU = "تۆ لەم خولەدا بەشدار بوویت — خولی داهاتوو زۆر نزیکە!",
			})
			return
		end

		local char = player.Character
		local hum = if char then char:FindFirstChildOfClass("Humanoid") else nil
		if not char or not hum or hum.Health <= 0 then
			return
		end

		local targetCF: CFrame? = nil
		if phase == "ActiveColorRoyale" then
			for _, tile in ipairs(arena.ColorTiles) do
				if tile.Active then
					targetCF = CFrame.new(tile.Part.Position + Vector3.new(0, 4.2, 0))
					break
				end
			end
		else
			local lavaY = ChaosService.getLavaTopY()
			if lavaY < 8 and #arena.SpawnCFrames > 0 then
				targetCF = arena.SpawnCFrames[math.random(1, #arena.SpawnCFrames)]
			else
				for _, wp in ipairs(arena.StageWaypoints) do
					if wp.Position.Y >= lavaY + 14 then
						targetCF = CFrame.new(wp.Position + Vector3.new(0, 3.8, 0))
						break
					end
				end
			end
		end

		if targetCF then
			ShopAndCosmeticsService.teleportCharacterSafely(char, targetCF)
			ShopAndCosmeticsService.applyGearStatsAndTools(player, char)
			playerRoundStats[player] = {
				InRound = true,
				Eliminated = false,
				MaxHeight = targetCF.Position.Y,
				CoinsCollected = 0,
			}
			Remotes.get().VFXEvent:FireAllClients("CheckpointPulse", targetCF)
		end
	end

	LobbyBuilderService.setPortalJoinHandler(tryJoinActiveRound)

	remotes.JoinRoundEvent.OnServerEvent:Connect(function(player)
		if not Remotes.allowAction(player.UserId, "join_round", 3, 2.0) then
			return
		end
		tryJoinActiveRound(player)
	end)

	remotes.VoteMapEvent.OnServerEvent:Connect(function(player, slotIndex: any)
		if not Remotes.allowAction(player.UserId, "hud_vote", 6, 2.0) then
			return
		end
		if type(slotIndex) == "number" then
			registerVote(`plr_{player.UserId}`, math.floor(slotIndex))
		end
	end)

	Players.PlayerAdded:Connect(function(player)
		if lastRoundStatePayload then
			task.delay(0.8, function()
				if player.Parent and lastRoundStatePayload then
					remotes.RoundStateEvent:FireClient(player, lastRoundStatePayload)
				end
			end)
		end
	end)

	Players.PlayerRemoving:Connect(function(player)
		playerRoundStats[player] = nil
	end)

	-- Master Non-Stop Game Loop
	task.spawn(function()
		task.wait(1.5)
		local roundCounter = 0

		while true do
			roundCounter += 1
			ChaosService.cleanup()
			MapGeneratorService.clearArena()
			LightingSetup.applyChaosMood("solar_standard")
			BotDirectorService.setLobbyPhase(false)
			refreshLobbyBoard()

			-- PHASE 1: INTERMISSION
			for t = GameConfig.RoundTiming.IntermissionSeconds, 1, -1 do
				broadcastState({
					Phase = "Intermission",
					TimeLeft = t,
				})
				task.wait(1)
			end

			-- PHASE 2: MAP VOTING (3 Pads + HUD Cards)
			votesByVoterKey = {}
			currentVoteOptions = pickThreeVoteMaps(roundCounter)
			LobbyBuilderService.updateVoteDisplay(currentVoteOptions, { 0, 0, 0 })
			BotDirectorService.setLobbyPhase(true)

			for t = GameConfig.RoundTiming.MapVoteSeconds, 1, -1 do
				local counts = computeVoteCounts()
				LobbyBuilderService.updateVoteDisplay(currentVoteOptions, counts)
				local optionSummaries = {}
				for idx, m in ipairs(currentVoteOptions) do
					table.insert(optionSummaries, {
						Slot = idx,
						Id = m.Id,
						Mode = m.Mode,
						NameEN = m.NameEN,
						NameKU = m.NameKU,
						Votes = counts[idx] or 0,
					})
				end
				broadcastState({
					Phase = "MapVote",
					TimeLeft = t,
					VoteOptions = optionSummaries,
				})
				task.wait(1)
			end

			local finalCounts = computeVoteCounts()
			local bestSlot = 1
			local bestVotes = -1
			for slot = 1, 3 do
				if finalCounts[slot] > bestVotes then
					bestVotes = finalCounts[slot]
					bestSlot = slot
				end
			end
			local chosenMap = currentVoteOptions[bestSlot] or GameConfig.Maps[1]
			currentVoteOptions = {}

			-- Roll Chaos Modifier
			local weightedChaos: { PureLogic.WeightedEntry } = {}
			for _, ev in ipairs(GameConfig.ChaosEvents) do
				table.insert(weightedChaos, { Id = ev.Id, Weight = ev.Weight })
			end
			local chaosId = if chosenMap.Mode == "ColorRoyale"
				then "solar_standard"
				else PureLogic.pickWeighted(weightedChaos, math.random())
			local chaosDef = GameConfig.findChaosEvent(chaosId)

			LightingSetup.applyChaosMood(chaosDef.Id)

			-- Build 3D Arena & Teleport Participants!
			playerRoundStats = {}
			local arena = MapGeneratorService.buildArena(chosenMap.Id, chaosDef.CoinMult, function(coinPlr)
				local st = playerRoundStats[coinPlr]
				if st then
					st.CoinsCollected += 1
				end
			end)

			local spawns = arena.SpawnCFrames
			local spawnIdx = 1
			for _, plr in ipairs(Players:GetPlayers()) do
				local char = plr.Character
				local hum = if char then char:FindFirstChildOfClass("Humanoid") else nil
				if char and hum and hum.Health > 0 then
					local cf = spawns[((spawnIdx - 1) % math.max(1, #spawns)) + 1] or CFrame.new(0, 12, 0)
					spawnIdx += 1
					ShopAndCosmeticsService.teleportCharacterSafely(char, cf)
					ShopAndCosmeticsService.applyGearStatsAndTools(plr, char)
					playerRoundStats[plr] = {
						InRound = true,
						Eliminated = false,
						MaxHeight = cf.Position.Y,
						CoinsCollected = 0,
					}
				end
			end

			BotDirectorService.enterRound(arena)

			-- PHASE 3: PRE-ROUND COUNTDOWN ON THE ARENA FLOOR
			for t = GameConfig.RoundTiming.CountdownSeconds, 1, -1 do
				broadcastState({
					Phase = "Countdown",
					TimeLeft = t,
					MapId = chosenMap.Id,
					MapNameEN = chosenMap.NameEN,
					MapNameKU = chosenMap.NameKU,
					ChaosId = chaosDef.Id,
					ChaosNameEN = chaosDef.NameEN,
					ChaosNameKU = chaosDef.NameKU,
				})
				task.wait(1)
			end

			-- PHASE 4: ACTIVE SURVIVAL
			if chosenMap.Mode == "ColorRoyale" then
				runColorRoyaleRound(arena, chaosDef)
			else
				runTowerRound(arena, chaosDef)
			end

			-- PHASE 5: VICTORY CELEBRATION & PAYOUTS
			local _, survivingPlayers, survivingAgents = getSurvivorCount()
			local winnerNames: { string } = {}

			for _, winPlr in ipairs(survivingPlayers) do
				table.insert(winnerNames, winPlr.DisplayName)
				local profile = DataService.getProfile(winPlr)
				local streakMult = if profile then 1 + math.min(1.0, profile.CurrentStreak * 0.15) else 1.0
				local st = playerRoundStats[winPlr]
				local reward = PureLogic.computeSurvivalReward(
					true,
					if st then math.max(0, st.MaxHeight - 10) else 100,
					if st then st.CoinsCollected else 0,
					chaosDef.CoinMult > 1,
					streakMult
				)
				local earnedCoins = DataService.addCoins(winPlr, reward.Coins, true)
				DataService.addXPAndWin(winPlr, reward.XP, true)
				DataService.savePlayer(winPlr)

				if winPlr.Character then
					local root = winPlr.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
					if root then
						remotes.VFXEvent:FireAllClients("VictoryNova", root.CFrame)
					end
				end

				remotes.ToastNotifyEvent:FireClient(winPlr, {
					Kind = "Victory",
					TextEN = `🏆 VICTORY! +{earnedCoins} Coins & +{reward.XP} XP!`,
					TextKU = `🏆 سەرکەوتن! +{earnedCoins} کۆین و +{reward.XP} ئەزموون!`,
				})
			end

			for _, winAg in ipairs(survivingAgents) do
				table.insert(winnerNames, winAg.Persona.DisplayName)
				remotes.VFXEvent:FireAllClients("VictoryNova", winAg.RootPart.CFrame)
			end

			broadcastState({
				Phase = "Celebration",
				TimeLeft = GameConfig.RoundTiming.PostRoundCelebrationSeconds,
				WinnerNames = winnerNames,
				MapNameEN = chosenMap.NameEN,
				MapNameKU = chosenMap.NameKU,
			})

			task.wait(GameConfig.RoundTiming.PostRoundCelebrationSeconds)

			-- Return all remaining survivors cleanly to Sky Lobby
			for _, winPlr in ipairs(survivingPlayers) do
				if winPlr.Parent and winPlr.Character then
					ShopAndCosmeticsService.teleportCharacterSafely(
						winPlr.Character,
						LobbyBuilderService.getRandomSpawnCFrame()
					)
				end
			end
			BotDirectorService.returnAllToLobby(survivingAgents)
			ChaosService.cleanup()
			MapGeneratorService.clearArena()
			refreshLobbyBoard()
		end
	end)
end

return RoundManagerService
