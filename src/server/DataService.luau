--!strict
-- Session-safe player persistence, leaderstats, global OrderedDataStore Wins board,
-- studio store-name isolation, budget-checked saves, and parallel BindToClose flush.

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared:WaitForChild("GameConfig"))
local PureLogic = require(Shared:WaitForChild("PureLogic"))
local Remotes = require(Shared:WaitForChild("Remotes"))

local DataService = {}

export type PlayerProfile = typeof(PureLogic.sanitizeSaveProfile({}))

local STORE_SUFFIX = if RunService:IsStudio() then "_StudioDev_v1" else "_Live_v1"
local PROFILE_STORE_NAME = "SolarisPlayerProfiles" .. STORE_SUFFIX
local ORDERED_WINS_NAME = "SolarisGlobalWins" .. STORE_SUFFIX

local profiles: { [Player]: PlayerProfile } = {}
local dirtyWinsFlush: { [number]: { Name: string, Wins: number } } = {}
local cachedTopWinners: { { Name: string, Wins: number, IsAgent: boolean? } } = {}

local profileStore: GlobalDataStore? = nil
local orderedWinsStore: OrderedDataStore? = nil

pcall(function()
	profileStore = DataStoreService:GetDataStore(PROFILE_STORE_NAME)
	orderedWinsStore = DataStoreService:GetOrderedDataStore(ORDERED_WINS_NAME)
end)

local function syncLeaderstats(player: Player, profile: PlayerProfile)
	local ls = player:FindFirstChild("leaderstats")
	if not ls then
		ls = Instance.new("Folder")
		ls.Name = "leaderstats"
		ls.Parent = player
	end

	local winsVal = ls:FindFirstChild("Wins") :: IntValue?
	if not winsVal then
		winsVal = Instance.new("IntValue")
		winsVal.Name = "Wins"
		winsVal.Parent = ls
	end
	winsVal.Value = profile.Wins

	local coinsVal = ls:FindFirstChild("Coins") :: IntValue?
	if not coinsVal then
		coinsVal = Instance.new("IntValue")
		coinsVal.Name = "Coins"
		coinsVal.Parent = ls
	end
	coinsVal.Value = profile.Coins

	local levelVal = ls:FindFirstChild("Level") :: IntValue?
	if not levelVal then
		levelVal = Instance.new("IntValue")
		levelVal.Name = "Level"
		levelVal.Parent = ls
	end
	local lvl = PureLogic.computeLevelFromTotalXP(profile.XP)
	levelVal.Value = lvl

	player:SetAttribute("SolarisLevel", lvl)
	player:SetAttribute("SolarisWins", profile.Wins)
	player:SetAttribute("SolarisCoins", profile.Coins)
	player:SetAttribute("EquippedGear", profile.EquippedGear)
	player:SetAttribute("EquippedTrail", profile.EquippedTrail)
	player:SetAttribute("EquippedPet", profile.EquippedPet)
end

function DataService.pushToClient(player: Player)
	local profile = profiles[player]
	if not profile then
		return
	end
	syncLeaderstats(player, profile)
	local level, xpIntoLevel, xpNeeded = PureLogic.computeLevelFromTotalXP(profile.XP)
	local rank = PureLogic.getRankForLevel(level)
	local dailyState = PureLogic.computeDailyStreakState(profile.LastDailyClaim, os.time(), profile.DailyStreak)

	Remotes.get().PlayerDataEvent:FireClient(player, {
		Profile = profile,
		Level = level,
		XPIntoLevel = xpIntoLevel,
		XPNeeded = xpNeeded,
		RankEN = rank.TitleEN,
		RankKU = rank.TitleKU,
		Daily = dailyState,
	})
end

function DataService.getProfile(player: Player): PlayerProfile?
	return profiles[player]
end

function DataService.getCoinMultiplier(player: Player): number
	local profile = profiles[player]
	if not profile then
		return 1
	end
	local mult = 1.0
	local petItem = GameConfig.findShopItem(profile.EquippedPet)
	if petItem and petItem.CoinMultiplierBonus then
		mult += petItem.CoinMultiplierBonus
	end
	return mult
end

function DataService.addCoins(player: Player, baseAmount: number, applyPetBonus: boolean?): number
	local profile = profiles[player]
	if not profile or baseAmount <= 0 then
		return 0
	end
	local mult = if applyPetBonus then DataService.getCoinMultiplier(player) else 1
	local finalAmount = math.max(1, math.floor(baseAmount * mult))
	profile.Coins = math.clamp(profile.Coins + finalAmount, 0, 99999999)
	DataService.pushToClient(player)
	return finalAmount
end

function DataService.spendCoins(player: Player, cost: number): boolean
	local profile = profiles[player]
	if not profile or cost < 0 or profile.Coins < cost then
		return false
	end
	profile.Coins -= math.floor(cost)
	DataService.pushToClient(player)
	return true
end

function DataService.addXPAndWin(player: Player, xpGain: number, wonRound: boolean)
	local profile = profiles[player]
	if not profile then
		return
	end
	local oldLevel = PureLogic.computeLevelFromTotalXP(profile.XP)
	profile.XP = math.clamp(profile.XP + math.max(0, math.floor(xpGain)), 0, 99999999)
	profile.TotalRounds += 1

	if wonRound then
		profile.Wins += 1
		profile.CurrentStreak += 1
		if profile.CurrentStreak > profile.BestStreak then
			profile.BestStreak = profile.CurrentStreak
		end
		if player.UserId > 0 then
			dirtyWinsFlush[player.UserId] = { Name = player.DisplayName, Wins = profile.Wins }
		end
	else
		profile.CurrentStreak = 0
	end

	local newLevel = PureLogic.computeLevelFromTotalXP(profile.XP)
	if newLevel > oldLevel then
		profile.FreeSpins = math.clamp(profile.FreeSpins + 1, 0, 999)
		Remotes.get().ToastNotifyEvent:FireClient(player, {
			Kind = "LevelUp",
			Level = newLevel,
			TextEN = `LEVEL UP! Level {newLevel} (+1 Free Spin!)`,
			TextKU = `ئاستت بەرزبووەوە بۆ {newLevel}! (+١ خولاندنی بەخت)`,
		})
	end

	DataService.pushToClient(player)
end

function DataService.savePlayer(player: Player)
	local profile = profiles[player]
	if not profile or player.UserId <= 0 or not profileStore then
		return
	end

	local budget = DataStoreService:GetRequestBudgetForRequestType(Enum.DataStoreRequestType.UpdateAsync)
	if budget < 1 then
		return
	end

	local key = `player_{player.UserId}` -- RTBF-compliant key format per roblox-data
	local snapshot = PureLogic.sanitizeSaveProfile(profile)

	pcall(function()
		(profileStore :: GlobalDataStore):UpdateAsync(key, function(_old)
			-- Pure transform per roblox-data (no yielding or side effects inside UpdateAsync)
			return snapshot
		end)
	end)
end

local function loadPlayer(player: Player)
	local loaded: any = nil
	if player.UserId > 0 and profileStore then
		local key = `player_{player.UserId}`
		local ok, data = pcall(function()
			return (profileStore :: GlobalDataStore):GetAsync(key)
		end)
		if ok and data then
			loaded = data
		end
	end

	if not player.Parent then
		return
	end

	local clean = PureLogic.sanitizeSaveProfile(loaded)
	profiles[player] = clean
	DataService.pushToClient(player)
end

function DataService.getTopWinners(agentEntries: { { Name: string, Wins: number } }): { { Name: string, Wins: number } }
	local combined: { { Name: string, Wins: number } } = {}
	local seenNames: { [string]: boolean } = {}

	for _, plr in ipairs(Players:GetPlayers()) do
		local prof = profiles[plr]
		if prof then
			table.insert(combined, { Name = plr.DisplayName, Wins = prof.Wins })
			seenNames[plr.DisplayName] = true
		end
	end

	for _, row in ipairs(cachedTopWinners) do
		if not seenNames[row.Name] then
			table.insert(combined, { Name = row.Name, Wins = row.Wins })
			seenNames[row.Name] = true
		end
	end

	for _, botRow in ipairs(agentEntries) do
		if not seenNames[botRow.Name] then
			table.insert(combined, { Name = botRow.Name, Wins = botRow.Wins })
			seenNames[botRow.Name] = true
		end
	end

	table.sort(combined, function(a, b)
		return a.Wins > b.Wins
	end)

	local top: { { Name: string, Wins: number } } = {}
	for i = 1, math.min(10, #combined) do
		table.insert(top, combined[i])
	end
	return top
end

local function flushOrderedLeaderboard()
	if not orderedWinsStore then
		return
	end
	for userId, entry in pairs(dirtyWinsFlush) do
		local budget = DataStoreService:GetRequestBudgetForRequestType(Enum.DataStoreRequestType.SetIncrementSortedAsync)
		if budget < 2 then
			break
		end
		local ok = pcall(function()
			(orderedWinsStore :: OrderedDataStore):SetAsync(`u_{userId}`, math.floor(entry.Wins))
		end)
		if ok then
			dirtyWinsFlush[userId] = nil
		end
	end

	local readBudget = DataStoreService:GetRequestBudgetForRequestType(Enum.DataStoreRequestType.GetSortedAsync)
	if readBudget >= 2 then
		local ok, pages = pcall(function()
			return (orderedWinsStore :: OrderedDataStore):GetSortedAsync(false, 10)
		end)
		if ok and pages then
			local page = pages:GetCurrentPage()
			local refreshed: { { Name: string, Wins: number } } = {}
			for _, row in ipairs(page) do
				local uid = tonumber(string.match(tostring(row.key), "%d+"))
				local label = if uid then `Player #{uid}` else tostring(row.key)
				if uid then
					local livePlr = Players:GetPlayerByUserId(uid)
					if livePlr then
						label = livePlr.DisplayName
					else
						pcall(function()
							label = Players:GetNameFromUserIdAsync(uid)
						end)
					end
				end
				table.insert(refreshed, { Name = label, Wins = tonumber(row.value) or 0 })
			end
			cachedTopWinners = refreshed
		end
	end
end

function DataService.init()
	-- Security honeypot listener per roblox-security
	Remotes.get().HoneypotAdminEvent.OnServerEvent:Connect(function(player)
		warn(`[SolarisSecurity] Honeypot remote triggered by {player.Name} ({player.UserId})`)
	end)

	Remotes.get().LanguageEvent.OnServerEvent:Connect(function(player, requestedLang: any)
		if not Remotes.allowAction(player.UserId, "lang", 6, 5) then
			return
		end
		local profile = profiles[player]
		if not profile or type(requestedLang) ~= "string" then
			return
		end
		if requestedLang == "KU" or requestedLang == "EN" then
			profile.Language = requestedLang
			DataService.pushToClient(player)
		end
	end)

	for _, existing in ipairs(Players:GetPlayers()) do
		task.spawn(loadPlayer, existing)
	end

	Players.PlayerAdded:Connect(loadPlayer)

	Players.PlayerRemoving:Connect(function(player)
		DataService.savePlayer(player)
		profiles[player] = nil
		Remotes.clearPlayerBuckets(player.UserId)
	end)

	-- Periodic auto-save & OrderedDataStore batch flush
	task.spawn(function()
		while true do
			task.wait(75)
			for _, plr in ipairs(Players:GetPlayers()) do
				DataService.savePlayer(plr)
			end
			flushOrderedLeaderboard()
		end
	end)

	-- Parallel BindToClose save within Roblox's 30s shutdown window (per roblox-data)
	game:BindToClose(function()
		local active = Players:GetPlayers()
		local remaining = #active
		if remaining == 0 then
			return
		end
		for _, plr in ipairs(active) do
			task.spawn(function()
				DataService.savePlayer(plr)
				remaining -= 1
			end)
		end
		local deadline = os.clock() + 24
		while remaining > 0 and os.clock() < deadline do
			task.wait(0.1)
		end
	end)
end

return DataService
