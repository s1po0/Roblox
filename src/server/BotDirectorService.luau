--!strict
-- Human-Like Smart Agent Director (BotDirectorService):
-- Dynamically populates low-player servers with realistic, non-robotic Roblox companions:
-- - Natural usernames & DisplayNames (zero "Bot"/"NPC" labels)
-- - Authentic R15 HumanoidDescription outfits when online + rich articulated Motor6D rig fallback
-- - Individual skill tiers, personal lane preferences, edge pauses, coil speeds, meteor dodging
-- - Participates in Lobby wandering, Map Voting pads, Tower Climbing, Color-Block Royale, & sparse natural chat!

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared:WaitForChild("GameConfig"))
local PureLogic = require(Shared:WaitForChild("PureLogic"))
local Remotes = require(Shared:WaitForChild("Remotes"))

local ChaosService = require(script.Parent:WaitForChild("ChaosService"))
local LobbyBuilderService = require(script.Parent:WaitForChild("LobbyBuilderService"))
local MapGeneratorService = require(script.Parent:WaitForChild("MapGeneratorService"))
local ShopAndCosmeticsService = require(script.Parent:WaitForChild("ShopAndCosmeticsService"))

local BotDirectorService = {}

export type SmartAgent = {
	Id: string,
	Persona: GameConfig.AgentPersona,
	Model: Model,
	Humanoid: Humanoid,
	RootPart: BasePart,
	Wins: number,
	Coins: number,
	Level: number,
	InActiveRound: boolean,
	Eliminated: boolean,
	ReachedSummit: boolean,
	CurrentWaypointIdx: number,
	LaneChoice: number, -- -1 (Left), 0 (Center), 1 (Right)
	LaneJitter: Vector3,
	StageArrivalClock: number,
	NextThinkClock: number,
	NextJumpAllowedClock: number,
	LastProgressPos: Vector3,
	StuckTime: number,
	LobbyTarget: Vector3?,
	LobbyWaitUntil: number,
	ColorTargetPos: Vector3?,
	ColorReactionReadyAt: number,
	VotedThisIntermission: boolean,
	ProceduralRigJoints: {
		RightShoulder: Motor6D?,
		LeftShoulder: Motor6D?,
		RightHip: Motor6D?,
		LeftHip: Motor6D?,
	}?,
}

local agentsFolder: Folder? = nil
local activeAgents: { [string]: SmartAgent } = {}
local roundPhase: "Lobby" | "Vote" | "Tower" | "ColorRoyale" = "Lobby"
local announcedSafeColorId: string? = nil
local lastGlobalChatClock = 0

local function getAgentsFolder(): Folder
	if agentsFolder and agentsFolder.Parent then
		return agentsFolder
	end
	local found = workspace:FindFirstChild("SolarisAgents") :: Folder?
	if not found then
		found = Instance.new("Folder")
		found.Name = "SolarisAgents"
		found.Parent = workspace
	end
	agentsFolder = found
	return found
end

local function buildArticulatedFallbackRig(persona: GameConfig.AgentPersona): (Model, Humanoid, BasePart, any)
	local model = Instance.new("Model")
	model.Name = persona.Username

	local root = Instance.new("Part")
	root.Name = "HumanoidRootPart"
	root.Size = Vector3.new(2, 2, 1)
	root.Transparency = 1
	root.CanCollide = false
	root.Parent = model
	model.PrimaryPart = root

	local torso = Instance.new("Part")
	torso.Name = "Torso"
	torso.Size = Vector3.new(2, 2, 1)
	torso.Color = persona.ShirtColor
	torso.Material = Enum.Material.SmoothPlastic
	torso.Parent = model

	local head = Instance.new("Part")
	head.Name = "Head"
	head.Size = Vector3.new(1.2, 1.2, 1.2)
	head.Color = persona.SkinColor
	head.Material = Enum.Material.SmoothPlastic
	head.Parent = model

	local headMesh = Instance.new("SpecialMesh")
	headMesh.MeshType = Enum.MeshType.Head
	headMesh.Scale = Vector3.new(1.25, 1.25, 1.25)
	headMesh.Parent = head

	local face = Instance.new("Decal")
	face.Name = "face"
	face.Face = Enum.NormalId.Front
	face.Texture = "rbxasset://textures/face.png"
	face.Parent = head

	-- Styled Hair / Cap Accessory so every player silhouette looks unique!
	local hair = Instance.new("Part")
	hair.Name = "HairAccessory"
	hair.Size = Vector3.new(1.42, 0.55, 1.42)
	hair.Color = persona.HairColor
	hair.Material = Enum.Material.SmoothPlastic
	hair.CanCollide = false
	hair.Massless = true
	hair.Parent = model

	local hairWeld = Instance.new("Weld")
	hairWeld.Part0 = head
	hairWeld.Part1 = hair
	hairWeld.C0 = CFrame.new(0, 0.52, 0)
	hairWeld.Parent = hair

	local function makeLimb(name: string, color: Color3): Part
		local limb = Instance.new("Part")
		limb.Name = name
		limb.Size = Vector3.new(1, 2, 1)
		limb.Color = color
		limb.Material = Enum.Material.SmoothPlastic
		limb.CanCollide = false
		limb.Massless = true
		limb.Parent = model
		return limb
	end

	local rightArm = makeLimb("Right Arm", persona.SkinColor)
	local leftArm = makeLimb("Left Arm", persona.SkinColor)
	local rightLeg = makeLimb("Right Leg", persona.PantsColor)
	local leftLeg = makeLimb("Left Leg", persona.PantsColor)

	local rootJoint = Instance.new("Motor6D")
	rootJoint.Name = "RootJoint"
	rootJoint.Part0 = root
	rootJoint.Part1 = torso
	rootJoint.Parent = root

	local neck = Instance.new("Motor6D")
	neck.Name = "Neck"
	neck.Part0 = torso
	neck.Part1 = head
	neck.C0 = CFrame.new(0, 1.5, 0)
	neck.Parent = torso

	local rShoulder = Instance.new("Motor6D")
	rShoulder.Name = "Right Shoulder"
	rShoulder.Part0 = torso
	rShoulder.Part1 = rightArm
	rShoulder.C0 = CFrame.new(1.5, 0.5, 0)
	rShoulder.C1 = CFrame.new(0, 0.5, 0)
	rShoulder.Parent = torso

	local lShoulder = Instance.new("Motor6D")
	lShoulder.Name = "Left Shoulder"
	lShoulder.Part0 = torso
	lShoulder.Part1 = leftArm
	lShoulder.C0 = CFrame.new(-1.5, 0.5, 0)
	lShoulder.C1 = CFrame.new(0, 0.5, 0)
	lShoulder.Parent = torso

	local rHip = Instance.new("Motor6D")
	rHip.Name = "Right Hip"
	rHip.Part0 = torso
	rHip.Part1 = rightLeg
	rHip.C0 = CFrame.new(0.5, -1, 0)
	rHip.C1 = CFrame.new(0, 1, 0)
	rHip.Parent = torso

	local lHip = Instance.new("Motor6D")
	lHip.Name = "Left Hip"
	lHip.Part0 = torso
	lHip.Part1 = leftLeg
	lHip.C0 = CFrame.new(-0.5, -1, 0)
	lHip.C1 = CFrame.new(0, 1, 0)
	lHip.Parent = torso

	local humanoid = Instance.new("Humanoid")
	humanoid.DisplayName = persona.DisplayName
	humanoid.UseJumpPower = true
	humanoid.JumpPower = 54
	humanoid.WalkSpeed = if persona.HasSpeedCoil then 19.5 else 16
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.Viewer
	humanoid.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
	humanoid.Parent = model

	local animator = Instance.new("Animator")
	animator.Parent = humanoid

	return model, humanoid, root, {
		RightShoulder = rShoulder,
		LeftShoulder = lShoulder,
		RightHip = rHip,
		LeftHip = lHip,
	}
end

local function createAgentModel(persona: GameConfig.AgentPersona): (Model, Humanoid, BasePart, any)
	-- Try genuine Roblox R15 outfit from HumanoidDescription first; gracefully fall back offline
	local loadedModel: Model? = nil
	if not RunService:IsStudio() then
		local ok, result = pcall(function()
			local desc = Players:GetHumanoidDescriptionFromUserId(persona.OutfitSeedUserId)
			return Players:CreateHumanoidModelFromDescription(desc, Enum.HumanoidRigType.R15)
		end)
		if ok and result and result:IsA("Model") then
			loadedModel = result
		end
	end

	if loadedModel then
		local hum = loadedModel:FindFirstChildOfClass("Humanoid")
		local root = loadedModel:FindFirstChild("HumanoidRootPart") :: BasePart?
		if hum and root then
			loadedModel.Name = persona.Username
			hum.DisplayName = persona.DisplayName
			hum.UseJumpPower = true
			hum.JumpPower = 54
			hum.WalkSpeed = if persona.HasSpeedCoil then 19.5 else 16
			hum.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
			if not hum:FindFirstChildOfClass("Animator") then
				local anim = Instance.new("Animator")
				anim.Parent = hum
			end
			return loadedModel, hum, root, nil
		end
		loadedModel:Destroy()
	end

	return buildArticulatedFallbackRig(persona)
end

local function emitNaturalReaction(category: keyof<typeof(GameConfig.NaturalChatReactions)>)
	local now = os.clock()
	if now - lastGlobalChatClock < 9.5 then
		return
	end
	local list: { SmartAgent } = {}
	for _, ag in pairs(activeAgents) do
		if ag.Model.Parent and not ag.Eliminated then
			table.insert(list, ag)
		end
	end
	if #list == 0 then
		return
	end

	local speaker = list[math.random(1, #list)]
	local pool = (GameConfig.NaturalChatReactions :: any)[category]
	if not pool or #pool == 0 then
		return
	end
	local line = pool[math.random(1, #pool)]
	lastGlobalChatClock = now

	Remotes.get().BotChatBubbleEvent:FireAllClients({
		SpeakerModel = speaker.Model,
		DisplayName = speaker.Persona.DisplayName,
		Text = line,
	})
end

local function spawnOneAgent(persona: GameConfig.AgentPersona)
	if activeAgents[persona.Username] then
		return
	end

	local model, humanoid, root, joints = createAgentModel(persona)
	model:SetAttribute("IsSolarisAgent", true)
	model:SetAttribute("SolarisLevel", persona.BaseLevel)
	model:SetAttribute("SolarisWins", persona.BaseWins)
	model.ModelStreamingMode = Enum.ModelStreamingMode.Atomic

	local spawnCF = LobbyBuilderService.getRandomSpawnCFrame()
	model:PivotTo(spawnCF)
	model.Parent = getAgentsFolder()

	-- Start standard R15 walk/jump animations if R15 rig was loaded
	if not joints then
		local animator = humanoid:FindFirstChildOfClass("Animator")
		if animator then
			pcall(function()
				local runAnim = Instance.new("Animation")
				runAnim.AnimationId = "http://www.roblox.com/asset/?id=507767714"
				local runTrack = animator:LoadAnimation(runAnim)
				runTrack.Priority = Enum.AnimationPriority.Movement
				humanoid.Running:Connect(function(speed)
					if speed > 1.5 then
						if not runTrack.IsPlaying then
							runTrack:Play(0.15)
						end
					else
						if runTrack.IsPlaying then
							runTrack:Stop(0.15)
						end
					end
				end)
			end)
		end
	end

	ShopAndCosmeticsService.applyTrailToModel(model, persona.PreferredTrail)
	ShopAndCosmeticsService.applyPetToModel(model, persona.PreferredPet)
	ShopAndCosmeticsService.clearCharacterTrails(model)

	local lanePick = math.random(-1, 1)
	local agent: SmartAgent = {
		Id = persona.Username,
		Persona = persona,
		Model = model,
		Humanoid = humanoid,
		RootPart = root,
		Wins = persona.BaseWins,
		Coins = 180 + persona.BaseWins * 35,
		Level = persona.BaseLevel,
		InActiveRound = false,
		Eliminated = false,
		ReachedSummit = false,
		CurrentWaypointIdx = 1,
		LaneChoice = lanePick,
		LaneJitter = Vector3.new((math.random() - 0.5) * 2.4, 0, (math.random() - 0.5) * 2.4),
		StageArrivalClock = os.clock(),
		NextThinkClock = os.clock() + math.random() * 0.35,
		NextJumpAllowedClock = 0,
		LastProgressPos = root.Position,
		StuckTime = 0,
		LobbyTarget = nil,
		LobbyWaitUntil = os.clock() + 0.8 + math.random() * 1.8,
		ColorTargetPos = nil,
		ColorReactionReadyAt = 0,
		VotedThisIntermission = false,
		ProceduralRigJoints = joints,
	}

	activeAgents[persona.Username] = agent
end

local function despawnOneSurplusAgent()
	for id, ag in pairs(activeAgents) do
		if not ag.InActiveRound or ag.Eliminated then
			ShopAndCosmeticsService.applyPetToModel(ag.Model, "pet_none")
			if ag.Model.Parent then
				ag.Model:Destroy()
			end
			activeAgents[id] = nil
			return
		end
	end
end

function BotDirectorService.reconcilePopulation()
	local realCount = #Players:GetPlayers()
	local desired = PureLogic.computeTargetBotCount(
		realCount,
		GameConfig.Population.TargetServerPlayers,
		GameConfig.Population.MaxBots
	)

	local currentCount = 0
	for _ in pairs(activeAgents) do
		currentCount += 1
	end

	if currentCount < desired then
		-- Pick an unused persona and spawn ONE agent (caller loops with natural stagger)
		for _, persona in ipairs(GameConfig.AgentPersonas) do
			if not activeAgents[persona.Username] then
				spawnOneAgent(persona)
				break
			end
		end
	elseif currentCount > desired then
		despawnOneSurplusAgent()
	end
end

function BotDirectorService.getActiveAgents(): { SmartAgent }
	local out: { SmartAgent } = {}
	for _, ag in pairs(activeAgents) do
		if ag.Model.Parent then
			table.insert(out, ag)
		end
	end
	return out
end

function BotDirectorService.getLeaderboardEntries(): { { Name: string, Wins: number } }
	local rows: { { Name: string, Wins: number } } = {}
	for _, ag in pairs(activeAgents) do
		table.insert(rows, { Name = ag.Persona.DisplayName, Wins = ag.Wins })
	end
	return rows
end

function BotDirectorService.setLobbyPhase(isVoting: boolean)
	roundPhase = if isVoting then "Vote" else "Lobby"
	announcedSafeColorId = nil
	for _, ag in pairs(activeAgents) do
		ag.InActiveRound = false
		ag.Eliminated = false
		ag.ReachedSummit = false
		ag.LobbyTarget = nil
		if isVoting then
			ag.VotedThisIntermission = false
			ag.LobbyWaitUntil = os.clock() + 0.4 + math.random() * 2.2
		end
	end
	if not isVoting and math.random() < 0.45 then
		task.delay(1.8, function()
			emitNaturalReaction("LobbyIdle")
		end)
	end
end

function BotDirectorService.enterRound(arena: MapGeneratorService.BuiltArena)
	roundPhase = arena.MapDef.Mode
	local spawns = arena.SpawnCFrames
	local idx = 1
	for _, ag in pairs(activeAgents) do
		if ag.Model.Parent and ag.Humanoid.Health > 0 then
			local cf = spawns[((idx - 1) % math.max(1, #spawns)) + 1] or CFrame.new(0, 12, 0)
			idx += 1
			ShopAndCosmeticsService.teleportCharacterSafely(ag.Model, cf * CFrame.new((math.random() - 0.5) * 3, 0, (math.random() - 0.5) * 3))
			ag.InActiveRound = true
			ag.Eliminated = false
			ag.ReachedSummit = false
			ag.CurrentWaypointIdx = 1
			ag.LaneChoice = math.random(-1, 1)
			ag.LaneJitter = Vector3.new((math.random() - 0.5) * 2.4, 0, (math.random() - 0.5) * 2.4)
			ag.StageArrivalClock = os.clock()
			ag.LastProgressPos = ag.RootPart.Position
			ag.StuckTime = 0
			ag.ColorTargetPos = nil
		end
	end

	task.delay(1.6, function()
		if roundPhase == "Tower" or roundPhase == "ColorRoyale" then
			emitNaturalReaction("RoundStart")
		end
	end)
end

function BotDirectorService.announceColorRoyaleTarget(safeColorId: string)
	announcedSafeColorId = safeColorId
	local now = os.clock()
	for _, ag in pairs(activeAgents) do
		-- Human reaction delay inversely proportional to skill (0.28s for pros, ~0.95s for casuals)
		local reactionDelay = PureLogic.lerp(0.98, 0.26, ag.Persona.Skill) + math.random() * 0.22
		ag.ColorReactionReadyAt = now + reactionDelay
		ag.ColorTargetPos = nil
	end
	if math.random() < 0.4 then
		task.delay(1.1, function()
			emitNaturalReaction("ColorRoyale")
		end)
	end
end

function BotDirectorService.eliminateAgent(ag: SmartAgent)
	if ag.Eliminated then
		return
	end
	ag.Eliminated = true
	ag.InActiveRound = false
	Remotes.get().VFXEvent:FireAllClients("LavaElimination", ag.RootPart.CFrame)
	ShopAndCosmeticsService.teleportCharacterSafely(ag.Model, LobbyBuilderService.getRandomSpawnCFrame())
end

function BotDirectorService.returnAllToLobby(winningAgents: { SmartAgent })
	for _, winner in ipairs(winningAgents) do
		winner.Wins += 1
		winner.Level += if winner.Wins % 3 == 0 then 1 else 0
		winner.Model:SetAttribute("SolarisWins", winner.Wins)
		winner.Model:SetAttribute("SolarisLevel", winner.Level)
	end

	for _, ag in pairs(activeAgents) do
		if ag.InActiveRound then
			ShopAndCosmeticsService.teleportCharacterSafely(ag.Model, LobbyBuilderService.getRandomSpawnCFrame())
		end
		ag.InActiveRound = false
		ag.Eliminated = false
		ag.ReachedSummit = false
	end

	if #winningAgents > 0 then
		task.delay(1.2, function()
			emitNaturalReaction("RoundWin")
		end)
	end
end

local function stepLobbyBehavior(ag: SmartAgent, now: number)
	if now < ag.LobbyWaitUntil then
		if ag.LobbyTarget and (ag.RootPart.Position - ag.LobbyTarget).Magnitude > 3.2 then
			ag.Humanoid:MoveTo(ag.LobbyTarget)
		end
		return
	end

	if roundPhase == "Vote" and not ag.VotedThisIntermission then
		local pads = LobbyBuilderService.getVotePadPositions()
		if #pads > 0 then
			local pick = pads[math.random(1, #pads)]
			ag.LobbyTarget = pick.Position + Vector3.new((math.random() - 0.5) * 3.5, 0, (math.random() - 0.5) * 3.5)
			ag.VotedThisIntermission = true
			ag.LobbyWaitUntil = now + 3.2 + math.random() * 2.5
			ag.Humanoid:MoveTo(ag.LobbyTarget :: Vector3)
			return
		end
	end

	local points = LobbyBuilderService.getInterestPoints()
	if #points > 0 then
		local pt = points[math.random(1, #points)]
		ag.LobbyTarget = pt + Vector3.new((math.random() - 0.5) * 6, 0, (math.random() - 0.5) * 6)
		ag.LobbyWaitUntil = now + 2.8 + math.random() * 4.2
		ag.Humanoid:MoveTo(ag.LobbyTarget :: Vector3)
		if math.random() < 0.22 and now >= ag.NextJumpAllowedClock then
			ag.Humanoid.Jump = true
			ag.NextJumpAllowedClock = now + 1.4
		end
	end
end

local function stepTowerBehavior(ag: SmartAgent, arena: MapGeneratorService.BuiltArena, now: number, dt: number)
	local waypoints = arena.Waypoints
	if #waypoints == 0 then
		return
	end

	local wpIndex = math.clamp(ag.CurrentWaypointIdx, 1, #waypoints)
	local wp = waypoints[wpIndex]
	local targetPos = if ag.LaneChoice < 0
		then wp.LeftLane
		elseif ag.LaneChoice > 0 then wp.RightLane
		else wp.Position
	targetPos += ag.LaneJitter * 0.45

	local rootPos = ag.RootPart.Position
	local flatDelta = Vector3.new(targetPos.X - rootPos.X, 0, targetPos.Z - rootPos.Z)
	local flatDist = flatDelta.Magnitude
	local heightDelta = targetPos.Y - rootPos.Y

	-- Advance waypoint when close!
	if flatDist < 4.6 and math.abs(heightDelta) < 5.2 then
		if wp.IsSummit then
			ag.ReachedSummit = true
		elseif ag.CurrentWaypointIdx < #waypoints then
			ag.CurrentWaypointIdx += 1
			ag.StageArrivalClock = now
			if math.random() < 0.35 then
				ag.LaneChoice = math.random(-1, 1)
			end
			return
		end
	end

	-- Detect if agent slipped onto a lower platform or got stuck for >1.8s (per roblox-npc-ai progress rule)
	if (rootPos - ag.LastProgressPos).Magnitude < 1.2 then
		ag.StuckTime += dt
	else
		ag.StuckTime = 0
		ag.LastProgressPos = rootPos
	end

	if heightDelta > 13 then
		-- Fell below current waypoint: find nearest reachable waypoint by height
		local bestIdx = 1
		local bestScore = math.huge
		for idx, cand in ipairs(waypoints) do
			local dy = cand.Position.Y - rootPos.Y
			if dy >= -2 and dy <= 9 then
				local d = (cand.Position - rootPos).Magnitude
				if d < bestScore then
					bestScore = d
					bestIdx = idx
				end
			end
		end
		ag.CurrentWaypointIdx = bestIdx
		ag.StuckTime = 0
		return
	end

	-- Check active Meteor hazards
	local nearestMeteorDist = -1
	local awayFromMeteor: Vector3? = nil
	for _, hz in ipairs(ChaosService.getActiveHazards()) do
		local d = (rootPos - hz.Position).Magnitude
		if d < hz.Radius + 3 and (nearestMeteorDist < 0 or d < nearestMeteorDist) then
			nearestMeteorDist = d
			local diff = Vector3.new(rootPos.X - hz.Position.X, 0, rootPos.Z - hz.Position.Z)
			awayFromMeteor = if diff.Magnitude > 0.1 then diff.Unit else Vector3.new(1, 0, 0)
		end
	end

	local action = PureLogic.decideBotTowerAction({
		CurrentY = rootPos.Y,
		LavaTopY = ChaosService.getLavaTopY(),
		DistToWaypointXZ = flatDist,
		HeightDelta = heightDelta,
		RequiresJump = wp.RequiresJump,
		NearestMeteorDist = nearestMeteorDist,
		SkillRating = ag.Persona.Skill,
		TimeAtCurrentStage = now - ag.StageArrivalClock,
	})

	if action == "DodgeHazard" and awayFromMeteor then
		ag.Humanoid:MoveTo(rootPos + awayFromMeteor * 12)
		if now >= ag.NextJumpAllowedClock then
			ag.Humanoid.Jump = true
			ag.NextJumpAllowedClock = now + 0.85
		end
		if math.random() < 0.06 then
			emitNaturalReaction("MeteorChaos")
		end
	elseif action == "EdgePause" then
		-- Brief human hesitation looking toward the next platform!
		ag.Humanoid:MoveTo(rootPos + (if flatDist > 0.1 then flatDelta.Unit * 0.5 else Vector3.zero))
	elseif action == "Celebrate" then
		if math.random() < 0.18 and now >= ag.NextJumpAllowedClock then
			ag.Humanoid.Jump = true
			ag.NextJumpAllowedClock = now + 1.3
		end
		ag.Humanoid:MoveTo(Vector3.new(math.cos(now * 1.4 + ag.Persona.Skill * 8) * 8, targetPos.Y, math.sin(now * 1.4 + ag.Persona.Skill * 8) * 8))
	elseif action == "PrecisionJump" then
		ag.Humanoid:MoveTo(targetPos)
		if (flatDist < 12.5 or ag.StuckTime > 0.75) and now >= ag.NextJumpAllowedClock then
			ag.Humanoid.Jump = true
			ag.NextJumpAllowedClock = now + 0.68
			-- Assist arc cleanly across spiral gaps (higher skill = cleaner landing!)
			local accuracy = PureLogic.lerp(0.84, 1.0, ag.Persona.Skill)
			local dir = if flatDist > 0.05 then flatDelta.Unit else Vector3.zero
			local jumpBoostY = math.clamp(38 + math.max(0, heightDelta) * 2.3, 40, 58)
			ag.RootPart.AssemblyLinearVelocity = dir * (ag.Humanoid.WalkSpeed * 1.08 * accuracy)
				+ Vector3.new(0, jumpBoostY, 0)
			ag.StuckTime = 0
		end
	else
		ag.Humanoid:MoveTo(targetPos)
		if ag.StuckTime > 1.1 and now >= ag.NextJumpAllowedClock then
			ag.Humanoid.Jump = true
			ag.NextJumpAllowedClock = now + 0.75
		end
	end
end

local function stepColorRoyaleBehavior(ag: SmartAgent, arena: MapGeneratorService.BuiltArena, now: number)
	if not announcedSafeColorId or now < ag.ColorReactionReadyAt then
		return
	end

	if not ag.ColorTargetPos then
		-- Find nearest safe tile, adding slight randomness so agents spread across safe tiles naturally!
		local candidates: { Vector3 } = {}
		for _, tile in ipairs(arena.ColorTiles) do
			if tile.Active and tile.ColorId == announcedSafeColorId then
				table.insert(candidates, tile.Part.Position + Vector3.new(0, 3.5, 0))
			end
		end
		table.sort(candidates, function(a, b)
			return (a - ag.RootPart.Position).Magnitude < (b - ag.RootPart.Position).Magnitude
		end)
		if #candidates > 0 then
			local topK = math.min(2, #candidates)
			local chosen = candidates[math.random(1, topK)]
			ag.ColorTargetPos = chosen + Vector3.new((math.random() - 0.5) * 4.5, 0, (math.random() - 0.5) * 4.5)
		end
	end

	if ag.ColorTargetPos then
		local dist = (ag.ColorTargetPos - ag.RootPart.Position).Magnitude
		ag.Humanoid:MoveTo(ag.ColorTargetPos)
		if dist > 8.5 and dist < 16 and now >= ag.NextJumpAllowedClock and math.random() < 0.35 then
			ag.Humanoid.Jump = true
			ag.NextJumpAllowedClock = now + 0.9
		end
	end
end

function BotDirectorService.init()
	getAgentsFolder()

	-- Staggered natural join/leave loop (never spawns all bots in the same millisecond!)
	task.spawn(function()
		task.wait(1.0)
		while true do
			BotDirectorService.reconcilePopulation()
			local waitSec = GameConfig.Population.BotJoinStaggerMin
				+ math.random() * (GameConfig.Population.BotJoinStaggerMax - GameConfig.Population.BotJoinStaggerMin)
			task.wait(waitSec)
		end
	end)

	-- Staggered AI Think + Smooth Procedural Limb Animation Loop
	RunService.Heartbeat:Connect(function(dt)
		local now = os.clock()
		local arena = MapGeneratorService.getCurrentArena()

		for _, ag in pairs(activeAgents) do
			if ag.Model.Parent and ag.Humanoid.Health > 0 then
				-- Procedural walk/jump limb swing for fallback R6 rigs so they look completely alive!
				local joints = ag.ProceduralRigJoints
				if joints then
					local vel = ag.RootPart.AssemblyLinearVelocity
					local horizSpeed = Vector3.new(vel.X, 0, vel.Z).Magnitude
					local inAir = math.abs(vel.Y) > 4.5
					local swing = if inAir
						then 1.15
						elseif horizSpeed > 1.2 then math.sin(now * 10.5) * math.clamp(horizSpeed / 16, 0.25, 0.95)
						else math.sin(now * 2.0) * 0.05

					if joints.RightShoulder then
						joints.RightShoulder.C0 = CFrame.new(1.5, 0.5, 0)
							* CFrame.Angles(if inAir then math.rad(145) else -swing, 0, 0)
					end
					if joints.LeftShoulder then
						joints.LeftShoulder.C0 = CFrame.new(-1.5, 0.5, 0)
							* CFrame.Angles(if inAir then math.rad(145) else swing, 0, 0)
					end
					if joints.RightHip then
						joints.RightHip.C0 = CFrame.new(0.5, -1, 0) * CFrame.Angles(swing * 0.85, 0, 0)
					end
					if joints.LeftHip then
						joints.LeftHip.C0 = CFrame.new(-0.5, -1, 0) * CFrame.Angles(-swing * 0.85, 0, 0)
					end
				end

				-- Think on staggered ~0.12s interval per roblox-npc-ai
				if now >= ag.NextThinkClock then
					local thinkInterval = 0.11 + math.random() * 0.05
					ag.NextThinkClock = now + thinkInterval

					if ag.InActiveRound and not ag.Eliminated and arena then
						if arena.MapDef.Mode == "Tower" then
							stepTowerBehavior(ag, arena, now, thinkInterval)
						else
							stepColorRoyaleBehavior(ag, arena, now)
						end
					else
						stepLobbyBehavior(ag, now)
					end
				end
			end
		end
	end)
end

return BotDirectorService
