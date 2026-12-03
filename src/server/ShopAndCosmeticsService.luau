--!strict
-- Server-authoritative Shop, Gears, Multi-layer Trails/Auras, 3D Orbiting Companion Pets,
-- Lucky Spin Wheel, Daily Streak Rewards, and Impulse Shockwave ability handler.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared:WaitForChild("GameConfig"))
local PureLogic = require(Shared:WaitForChild("PureLogic"))
local Remotes = require(Shared:WaitForChild("Remotes"))
local VFXCatalog = require(Shared:WaitForChild("VFXCatalog"))

local DataService = require(script.Parent:WaitForChild("DataService"))

local ShopAndCosmeticsService = {}

type ActivePetEntry = {
	OwnerModel: Model,
	PetModel: Model,
	Phase: number,
}

local activePets: { [Model]: ActivePetEntry } = {}

local function findItemById(itemId: string): GameConfig.ShopItem?
	return GameConfig.findShopItem(itemId)
end

-- Clears all Trails on a character immediately after a teleport so ribbons never streak across the sky!
function ShopAndCosmeticsService.clearCharacterTrails(character: Model)
	for _, desc in ipairs(character:GetDescendants()) do
		if desc:IsA("Trail") then
			desc:Clear()
		end
	end
end

function ShopAndCosmeticsService.teleportCharacterSafely(character: Model, targetCFrame: CFrame)
	local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if root then
		root.AssemblyLinearVelocity = Vector3.zero
		root.AssemblyAngularVelocity = Vector3.zero
	end
	character:PivotTo(targetCFrame)
	ShopAndCosmeticsService.clearCharacterTrails(character)
end

function ShopAndCosmeticsService.applyTrailToModel(character: Model, trailId: string)
	local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		return
	end

	-- Remove old Solaris trail/aura instances cleanly
	for _, child in ipairs(root:GetChildren()) do
		if string.sub(child.Name, 1, 12) == "SolarisTrail" then
			child:Destroy()
		end
	end

	if trailId == "trail_none" or trailId == "" then
		return
	end

	local item = findItemById(trailId)
	if not item then
		return
	end

	local attTop = Instance.new("Attachment")
	attTop.Name = "SolarisTrailTop"
	attTop.Position = Vector3.new(0, 1.35, 0)
	attTop.Parent = root

	local attBottom = Instance.new("Attachment")
	attBottom.Name = "SolarisTrailBottom"
	attBottom.Position = Vector3.new(0, -1.35, 0)
	attBottom.Parent = root

	local trail = Instance.new("Trail")
	trail.Name = "SolarisTrailRibbon"
	trail.Attachment0 = attTop
	trail.Attachment1 = attBottom
	trail.FaceCamera = true
	trail.LightInfluence = 0
	trail.LightEmission = 0.45
	trail.Brightness = 1.35
	trail.Lifetime = 0.55
	trail.MinLength = 0.08
	trail.WidthScale = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1.0),
		NumberSequenceKeypoint.new(0.65, 0.55),
		NumberSequenceKeypoint.new(1, 0),
	})
	trail.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.08),
		NumberSequenceKeypoint.new(0.7, 0.45),
		NumberSequenceKeypoint.new(1, 1),
	})

	if trailId == "trail_rainbow_legend" then
		trail.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 88, 92)),
			ColorSequenceKeypoint.new(0.25, Color3.fromRGB(255, 214, 58)),
			ColorSequenceKeypoint.new(0.5, Color3.fromRGB(68, 255, 152)),
			ColorSequenceKeypoint.new(0.75, Color3.fromRGB(58, 212, 255)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(218, 78, 255)),
		})
	else
		trail.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, item.Color),
			ColorSequenceKeypoint.new(0.72, item.SecondaryColor),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(16, 12, 28)),
		})
	end
	trail.Parent = root

	-- High-craft ambient spark emitter (LightInfluence = 0 so Brightness blooms cleanly!)
	local auraAtt = Instance.new("Attachment")
	auraAtt.Name = "SolarisTrailSparks"
	auraAtt.Parent = root

	local sparks = Instance.new("ParticleEmitter")
	sparks.Name = "AuraSpecs"
	sparks.Texture = VFXCatalog.Textures.CrispSpecs
	sparks.LightInfluence = 0
	sparks.LightEmission = 0.65
	sparks.Brightness = 1.6
	sparks.Color = trail.Color
	sparks.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0),
		NumberSequenceKeypoint.new(0.2, 0.24),
		NumberSequenceKeypoint.new(1, 0),
	})
	sparks.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.25),
		NumberSequenceKeypoint.new(0.8, 0.55),
		NumberSequenceKeypoint.new(1, 1),
	})
	sparks.Lifetime = NumberRange.new(0.35, 0.6)
	sparks.Rate = 7
	sparks.Speed = NumberRange.new(2, 5.5)
	sparks.SpreadAngle = Vector2.new(180, 180)
	sparks.Acceleration = Vector3.new(0, 8, 0)
	sparks.Drag = 3
	sparks.Parent = auraAtt
end

local function build3DPetModel(petItem: GameConfig.ShopItem): Model
	local petModel = Instance.new("Model")
	petModel.Name = `SolarisPet_{petItem.Id}`

	local core = Instance.new("Part")
	core.Name = "Core"
	core.Shape = if petItem.Id == "pet_cyber_drone" then Enum.PartType.Ball else Enum.PartType.Block
	core.Size = Vector3.new(1.35, 1.35, 1.35)
	core.Color = petItem.Color
	core.Material = Enum.Material.SmoothPlastic
	core.Anchored = true
	core.CanCollide = false
	core.CanQuery = false
	core.CanTouch = false
	core.CastShadow = false
	core.Parent = petModel
	petModel.PrimaryPart = core

	local coreCorner = Instance.new("SpecialMesh")
	if petItem.Id == "pet_frost_spirit" then
		coreCorner.MeshType = Enum.MeshType.Sphere
		coreCorner.Scale = Vector3.new(0.95, 1.25, 0.95)
		coreCorner.Parent = core
	end

	-- Glowing visor / eyes
	local visor = Instance.new("Part")
	visor.Name = "Visor"
	visor.Size = Vector3.new(0.95, 0.36, 0.18)
	visor.Color = petItem.SecondaryColor
	visor.Material = Enum.Material.Neon
	visor.Anchored = true
	visor.CanCollide = false
	visor.CanQuery = false
	visor.CanTouch = false
	visor.Parent = petModel

	-- Left & Right floating wings
	local leftWing = Instance.new("Part")
	leftWing.Name = "LeftWing"
	leftWing.Size = Vector3.new(0.9, 0.55, 0.18)
	leftWing.Color = petItem.SecondaryColor
	leftWing.Material = Enum.Material.Neon
	leftWing.Anchored = true
	leftWing.CanCollide = false
	leftWing.CanQuery = false
	leftWing.CanTouch = false
	leftWing.Parent = petModel

	local rightWing = leftWing:Clone()
	rightWing.Name = "RightWing"
	rightWing.Parent = petModel

	-- Crown/Halo for higher-tier pets
	local halo = Instance.new("Part")
	halo.Name = "Halo"
	halo.Shape = Enum.PartType.Cylinder
	halo.Size = Vector3.new(0.1, 1.05, 1.05)
	halo.Color = petItem.SecondaryColor
	halo.Material = Enum.Material.Foil
	halo.Anchored = true
	halo.CanCollide = false
	halo.CanQuery = false
	halo.CanTouch = false
	halo.Parent = petModel

	local glowAtt = Instance.new("Attachment")
	glowAtt.Parent = core

	local sparkle = Instance.new("ParticleEmitter")
	sparkle.Texture = VFXCatalog.Textures.StarGlare
	sparkle.LightInfluence = 0
	sparkle.LightEmission = 0.6
	sparkle.Brightness = 1.5
	sparkle.Color = ColorSequence.new(petItem.SecondaryColor)
	sparkle.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0),
		NumberSequenceKeypoint.new(0.35, 0.22),
		NumberSequenceKeypoint.new(1, 0),
	})
	sparkle.Lifetime = NumberRange.new(0.4, 0.7)
	sparkle.Rate = 3
	sparkle.Speed = NumberRange.new(0.5, 1.8)
	sparkle.SpreadAngle = Vector2.new(180, 180)
	sparkle.Parent = glowAtt

	return petModel
end

function ShopAndCosmeticsService.applyPetToModel(character: Model, petId: string)
	local existing = activePets[character]
	if existing then
		existing.PetModel:Destroy()
		activePets[character] = nil
	end

	if petId == "pet_none" or petId == "" then
		return
	end

	local petItem = findItemById(petId)
	if not petItem or petItem.Category ~= "Pet" then
		return
	end

	local petFolder = workspace:FindFirstChild("SolarisActivePets")
	if not petFolder then
		petFolder = Instance.new("Folder")
		petFolder.Name = "SolarisActivePets"
		petFolder.Parent = workspace
	end

	local petModel = build3DPetModel(petItem)
	petModel.Parent = petFolder

	activePets[character] = {
		OwnerModel = character,
		PetModel = petModel,
		Phase = math.random() * math.pi * 2,
	}
end

local function createGearTool(gearItem: GameConfig.ShopItem): Tool
	local tool = Instance.new("Tool")
	tool.Name = gearItem.NameEN
	tool.CanBeDropped = false
	tool.RequiresHandle = true
	tool:SetAttribute("SolarisGearId", gearItem.Id)

	local handle = Instance.new("Part")
	handle.Name = "Handle"
	handle.Size = Vector3.new(0.85, 0.85, 1.35)
	handle.Color = gearItem.Color
	handle.Material = Enum.Material.Neon
	handle.CanCollide = false
	handle.Massless = true
	handle.Parent = tool

	local light = Instance.new("PointLight")
	light.Color = gearItem.Color
	light.Brightness = 1.4
	light.Range = 9
	light.Parent = handle

	return tool
end

function ShopAndCosmeticsService.applyGearStatsAndTools(player: Player, character: Model)
	local profile = DataService.getProfile(player)
	if not profile then
		return
	end

	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if not humanoid then
		return
	end

	humanoid.UseJumpPower = true
	local walkSpeed = 16
	local jumpPower = 52

	local backpack = player:FindFirstChildOfClass("Backpack")
	if backpack then
		for _, child in ipairs(backpack:GetChildren()) do
			if child:IsA("Tool") and child:GetAttribute("SolarisGearId") then
				child:Destroy()
			end
		end
	end
	for _, child in ipairs(character:GetChildren()) do
		if child:IsA("Tool") and child:GetAttribute("SolarisGearId") then
			child:Destroy()
		end
	end

	local gearId = profile.EquippedGear
	local gearItem = findItemById(gearId)
	if gearItem and gearItem.Category == "Gear" and profile.OwnedItems[gearId] then
		walkSpeed += (gearItem.WalkSpeedBonus or 0)
		jumpPower += (gearItem.JumpPowerBonus or 0)
		if backpack then
			local tool = createGearTool(gearItem)
			tool.Parent = backpack
		end
	end

	humanoid.WalkSpeed = walkSpeed
	humanoid.JumpPower = jumpPower
	character:SetAttribute("SolarisGearId", gearId)

	ShopAndCosmeticsService.applyTrailToModel(character, profile.EquippedTrail)
	ShopAndCosmeticsService.applyPetToModel(character, profile.EquippedPet)
end

local function handleImpulseShockwave(player: Player)
	if not Remotes.allowAction(player.UserId, "impulse_wave", 1, 5.0) then
		return
	end
	local profile = DataService.getProfile(player)
	if not profile or profile.EquippedGear ~= "gear_push_glove" or not profile.OwnedItems["gear_push_glove"] then
		return
	end

	local character = player.Character
	local root = if character then character:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
	if not root then
		return
	end

	local origin = root.Position
	Remotes.get().VFXEvent:FireAllClients("PushShockwave", CFrame.new(origin))

	-- Server-authoritative radial impulse on nearby rivals & smart agents
	local candidates: { Model } = {}
	for _, otherPlr in ipairs(Players:GetPlayers()) do
		if otherPlr ~= player and otherPlr.Character then
			table.insert(candidates, otherPlr.Character)
		end
	end
	local agentsFolder = workspace:FindFirstChild("SolarisAgents")
	if agentsFolder then
		for _, agent in ipairs(agentsFolder:GetChildren()) do
			if agent:IsA("Model") then
				table.insert(candidates, agent)
			end
		end
	end

	for _, targetModel in ipairs(candidates) do
		local targetRoot = targetModel:FindFirstChild("HumanoidRootPart") :: BasePart?
		if targetRoot then
			local delta = targetRoot.Position - origin
			local dist = delta.Magnitude
			if dist > 0.1 and dist <= 20 then
				local horiz = Vector3.new(delta.X, 0, delta.Z)
				local dir = if horiz.Magnitude > 0.05 then horiz.Unit else Vector3.new(1, 0, 0)
				local strength = PureLogic.lerp(68, 32, dist / 20)
				targetRoot.AssemblyLinearVelocity = dir * strength + Vector3.new(0, 32, 0)
			end
		end
	end
end

function ShopAndCosmeticsService.init()
	local remotes = Remotes.get()

	remotes.AbilityTriggerEvent.OnServerEvent:Connect(function(player, abilityName: any)
		if abilityName == "ImpulseWave" then
			handleImpulseShockwave(player)
		elseif abilityName == "DoubleJumpFX" then
			if not Remotes.allowAction(player.UserId, "djump_fx", 3, 1.5) then
				return
			end
			local profile = DataService.getProfile(player)
			if not profile or profile.EquippedGear ~= "gear_double_jump" then
				return
			end
			local root = if player.Character then player.Character:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
			if root then
				remotes.VFXEvent:FireAllClients("DoubleJumpBurst", root.CFrame * CFrame.new(0, -2.5, 0))
			end
		end
	end)

	remotes.ShopActionFunction.OnServerInvoke = function(player: Player, action: any, payload: any)
		if not Remotes.allowAction(player.UserId, "shop_fn", 8, 2.0) then
			return { Ok = false, Error = "Slow down!" }
		end

		local profile = DataService.getProfile(player)
		if not profile then
			return { Ok = false, Error = "Profile loading" }
		end

		if action == "BuyOrEquip" and type(payload) == "string" then
			if payload == "gear_none" then
				profile.EquippedGear = "gear_none"
				if player.Character then
					ShopAndCosmeticsService.applyGearStatsAndTools(player, player.Character)
				end
				DataService.pushToClient(player)
				return { Ok = true, Status = "Unequipped" }
			elseif payload == "trail_none" then
				profile.EquippedTrail = "trail_none"
				if player.Character then
					ShopAndCosmeticsService.applyTrailToModel(player.Character, "trail_none")
				end
				DataService.pushToClient(player)
				return { Ok = true, Status = "Unequipped" }
			elseif payload == "pet_none" then
				profile.EquippedPet = "pet_none"
				if player.Character then
					ShopAndCosmeticsService.applyPetToModel(player.Character, "pet_none")
				end
				DataService.pushToClient(player)
				return { Ok = true, Status = "Unequipped" }
			end

			local item = findItemById(payload)
			if not item then
				return { Ok = false, Error = "Invalid item" }
			end

			if not profile.OwnedItems[item.Id] then
				if not DataService.spendCoins(player, item.Price) then
					return { Ok = false, Error = "NotEnoughCoins" }
				end
				profile.OwnedItems[item.Id] = true
			end

			if item.Category == "Gear" then
				profile.EquippedGear = item.Id
			elseif item.Category == "Trail" then
				profile.EquippedTrail = item.Id
			elseif item.Category == "Pet" then
				profile.EquippedPet = item.Id
			end

			if player.Character then
				ShopAndCosmeticsService.applyGearStatsAndTools(player, player.Character)
				local root = player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
				if root then
					remotes.VFXEvent:FireAllClients("EquipSparkle", root.CFrame)
				end
			end

			DataService.pushToClient(player)
			DataService.savePlayer(player)
			return { Ok = true, Status = "Equipped", ItemId = item.Id }
		elseif action == "ClaimDaily" then
			local now = os.time()
			local state = PureLogic.computeDailyStreakState(profile.LastDailyClaim, now, profile.DailyStreak)
			if not state.CanClaim then
				return { Ok = false, Error = "AlreadyClaimed", SecondsRemaining = state.SecondsRemaining }
			end

			local rewardDef = GameConfig.DailyRewards[state.NextStreak] or GameConfig.DailyRewards[1]
			profile.LastDailyClaim = now
			profile.DailyStreak = state.NextStreak
			profile.FreeSpins = math.clamp(profile.FreeSpins + rewardDef.Spins, 0, 999)
			DataService.addCoins(player, rewardDef.Coins, false)
			DataService.savePlayer(player)

			if player.Character then
				local root = player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
				if root then
					remotes.VFXEvent:FireAllClients("VictoryNova", root.CFrame)
				end
			end

			return {
				Ok = true,
				Day = state.NextStreak,
				Coins = rewardDef.Coins,
				Spins = rewardDef.Spins,
			}
		elseif action == "SpinWheel" then
			local spinCost = 200
			if profile.FreeSpins > 0 then
				profile.FreeSpins -= 1
			else
				if not DataService.spendCoins(player, spinCost) then
					return { Ok = false, Error = "NotEnoughCoins" }
				end
			end

			local weighted: { PureLogic.WeightedEntry } = {}
			for _, slice in ipairs(GameConfig.SpinWheelRewards) do
				table.insert(weighted, { Id = slice.Id, Weight = slice.Weight })
			end

			local chosenId = PureLogic.pickWeighted(weighted, math.random())
			local chosenIndex = 1
			local chosenSlice = GameConfig.SpinWheelRewards[1]
			for idx, slice in ipairs(GameConfig.SpinWheelRewards) do
				if slice.Id == chosenId then
					chosenIndex = idx
					chosenSlice = slice
					break
				end
			end

			if chosenSlice.Kind == "Coins" then
				DataService.addCoins(player, chosenSlice.Amount or 100, false)
			elseif chosenSlice.Kind == "XP" then
				DataService.addXPAndWin(player, chosenSlice.Amount or 150, false)
			elseif chosenSlice.Kind == "Item" and chosenSlice.ItemId then
				if profile.OwnedItems[chosenSlice.ItemId] then
					DataService.addCoins(player, 400, false)
				else
					profile.OwnedItems[chosenSlice.ItemId] = true
					profile.EquippedTrail = chosenSlice.ItemId
					if player.Character then
						ShopAndCosmeticsService.applyGearStatsAndTools(player, player.Character)
					end
				end
			end

			DataService.pushToClient(player)
			DataService.savePlayer(player)
			return {
				Ok = true,
				SliceIndex = chosenIndex,
				SliceId = chosenSlice.Id,
				LabelEN = chosenSlice.LabelEN,
				LabelKU = chosenSlice.LabelKU,
			}
		end

		return { Ok = false, Error = "UnknownAction" }
	end

	local function hookPlayer(player: Player)
		player.CharacterAdded:Connect(function(character)
			character:WaitForChild("Humanoid", 10)
			character:WaitForChild("HumanoidRootPart", 10)
			task.wait(0.15)
			if character.Parent then
				ShopAndCosmeticsService.applyGearStatsAndTools(player, character)
			end
		end)
		if player.Character then
			task.spawn(function()
				ShopAndCosmeticsService.applyGearStatsAndTools(player, player.Character :: Model)
			end)
		end
	end

	for _, existing in ipairs(Players:GetPlayers()) do
		hookPlayer(existing)
	end
	Players.PlayerAdded:Connect(hookPlayer)

	-- Smooth 60Hz pet orbit animation using workspace:BulkMoveTo (per roblox-npc-ai §1!)
	RunService.Heartbeat:Connect(function(dt)
		local partsToMove: { BasePart } = {}
		local targetCFrames: { CFrame } = {}
		local t = os.clock()

		for ownerModel, entry in pairs(activePets) do
			if not ownerModel.Parent or not entry.PetModel.Parent then
				if entry.PetModel.Parent then
					entry.PetModel:Destroy()
				end
				activePets[ownerModel] = nil
			else
				local root = ownerModel:FindFirstChild("HumanoidRootPart") :: BasePart?
				local core = entry.PetModel:FindFirstChild("Core") :: BasePart?
				local visor = entry.PetModel:FindFirstChild("Visor") :: BasePart?
				local leftWing = entry.PetModel:FindFirstChild("LeftWing") :: BasePart?
				local rightWing = entry.PetModel:FindFirstChild("RightWing") :: BasePart?
				local halo = entry.PetModel:FindFirstChild("Halo") :: BasePart?

				if root and core then
					entry.Phase += dt * 2.6
					local bob = math.sin(entry.Phase) * 0.55
					local orbitOffset = CFrame.new(2.65, 2.25 + bob, 1.35)
					local desiredCF = root.CFrame * orbitOffset
					local smoothCF = core.CFrame:Lerp(desiredCF, math.clamp(dt * 10, 0, 1))
					table.insert(partsToMove, core)
					table.insert(targetCFrames, smoothCF)

					if visor then
						table.insert(partsToMove, visor)
						table.insert(targetCFrames, smoothCF * CFrame.new(0, 0.1, -0.68))
					end
					local flap = math.sin(t * 11 + entry.Phase) * 0.42
					if leftWing then
						table.insert(partsToMove, leftWing)
						table.insert(targetCFrames, smoothCF * CFrame.new(-0.92, 0.12, 0.15) * CFrame.Angles(0, 0, flap))
					end
					if rightWing then
						table.insert(partsToMove, rightWing)
						table.insert(targetCFrames, smoothCF * CFrame.new(0.92, 0.12, 0.15) * CFrame.Angles(0, 0, -flap))
					end
					if halo then
						table.insert(partsToMove, halo)
						table.insert(
							targetCFrames,
							smoothCF * CFrame.new(0, 1.05, 0) * CFrame.Angles(0, t * 2, math.rad(90))
						)
					end
				end
			end
		end

		if #partsToMove > 0 then
			workspace:BulkMoveTo(partsToMove, targetCFrames, Enum.BulkMoveMode.FireCFrameChanged)
		end
	end)
end

return ShopAndCosmeticsService
