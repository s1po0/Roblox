--!strict
-- Authoritative Rising Lava / Plasma Sea + Chaos Event Hazard Engine (Meteor Showers,
-- Acid Tsunami Surges, Lunar Zero-G) with server-side elevation elimination checks.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared:WaitForChild("GameConfig"))
local Remotes = require(Shared:WaitForChild("Remotes"))
local VFXCatalog = require(Shared:WaitForChild("VFXCatalog"))

local ChaosService = {}

type ActiveHazard = {
	Position: Vector3,
	Radius: number,
	ExpiresAt: number,
}

local lavaModel: Model? = nil
local lavaSurfacePart: Part? = nil
local lavaCrustPart: Part? = nil
local currentLavaTopY = -12
local targetMaxY = 134
local baseRiseSpeed = 0
local currentPaletteName: "SolarMagma" | "CyberPlasma" | "AcidTsunami" = "SolarMagma"
local isRising = false
local activeChaosId = "solar_standard"
local activeHazards: { ActiveHazard } = {}
local roundToken = 0

function ChaosService.getLavaTopY(): number
	return currentLavaTopY
end

function ChaosService.getActiveHazards(): { ActiveHazard }
	local now = os.clock()
	local valid: { ActiveHazard } = {}
	for _, hz in ipairs(activeHazards) do
		if hz.ExpiresAt > now then
			table.insert(valid, hz)
		end
	end
	activeHazards = valid
	return valid
end

function ChaosService.cleanup()
	roundToken += 1
	isRising = false
	baseRiseSpeed = 0
	currentLavaTopY = -20
	activeHazards = {}
	workspace.Gravity = 196.2

	if lavaModel then
		lavaModel:Destroy()
		lavaModel = nil
		lavaSurfacePart = nil
		lavaCrustPart = nil
	end

	local meteorFolder = workspace:FindFirstChild("SolarisMeteors")
	if meteorFolder then
		meteorFolder:Destroy()
	end
end

function ChaosService.spawnLavaSea(
	initialTopY: number,
	maxTopY: number,
	riseSpeed: number,
	chaosDef: GameConfig.ChaosEventDef
)
	ChaosService.cleanup()
	local myToken = roundToken

	currentLavaTopY = initialTopY
	targetMaxY = maxTopY
	baseRiseSpeed = riseSpeed * chaosDef.LavaSpeedMult
	activeChaosId = chaosDef.Id
	currentPaletteName = chaosDef.LavaPalette
	workspace.Gravity = chaosDef.Gravity

	local palette = VFXCatalog.Palettes[currentPaletteName] or VFXCatalog.Palettes.SolarMagma

	local model = Instance.new("Model")
	model.Name = "SolarisLavaSea"

	local seaThickness = 60
	local sea = Instance.new("Part")
	sea.Name = "MoltenSurface"
	sea.Anchored = true
	sea.CanCollide = false
	sea.CanQuery = false
	sea.CanTouch = false
	sea.Size = Vector3.new(280, seaThickness, 280)
	sea.Position = Vector3.new(0, initialTopY - seaThickness * 0.5, 0)
	sea.Material = Enum.Material.Neon
	sea.Color = palette.PrimaryOrange or palette.HotCyan or palette.NeonLime or Color3.fromRGB(255, 88, 24)
	sea.Transparency = 0.08
	sea.Parent = model

	-- Dark cooled magma crust streaks slightly inset for rich 3-value contrast!
	local crust = Instance.new("Part")
	crust.Name = "MagmaSubGlow"
	crust.Anchored = true
	crust.CanCollide = false
	crust.CanQuery = false
	crust.CanTouch = false
	crust.Size = Vector3.new(284, 1.2, 284)
	crust.Position = Vector3.new(0, initialTopY - 0.8, 0)
	crust.Material = Enum.Material.ForceField
	crust.Color = palette.HotGold or palette.AccentMagenta or palette.TealAccent or Color3.fromRGB(255, 196, 56)
	crust.Transparency = 0.35
	crust.Parent = model

	-- Ambient rising magma embers across the sea (LightInfluence = 0, Rate bounded <= 65 for mobile!)
	local emberAtt = Instance.new("Attachment")
	emberAtt.Position = Vector3.new(0, seaThickness * 0.5, 0)
	emberAtt.Parent = sea

	local embers = Instance.new("ParticleEmitter")
	embers.Name = "SeaEmbers"
	embers.Texture = VFXCatalog.Textures.CrispSpecs
	embers.LightInfluence = 0
	embers.LightEmission = 1
	embers.Brightness = 10
	embers.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 245, 210)),
		ColorSequenceKeypoint.new(0.4, sea.Color),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(24, 10, 14)),
	})
	embers.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.55),
		NumberSequenceKeypoint.new(0.7, 0.35),
		NumberSequenceKeypoint.new(1, 0),
	})
	embers.Lifetime = NumberRange.new(1.2, 2.4)
	embers.Rate = 48
	embers.Speed = NumberRange.new(6, 15)
	embers.SpreadAngle = Vector2.new(75, 75)
	embers.Parent = emberAtt

	model.Parent = workspace
	lavaModel = model
	lavaSurfacePart = sea
	lavaCrustPart = crust
	isRising = riseSpeed > 0

	if activeChaosId == "meteor_storm" then
		task.spawn(function()
			local meteorFolder = Instance.new("Folder")
			meteorFolder.Name = "SolarisMeteors"
			meteorFolder.Parent = workspace

			while roundToken == myToken and model.Parent do
				task.wait(2.1)
				if roundToken ~= myToken then
					break
				end
				ChaosService.spawnMeteorStrike(meteorFolder)
			end
		end)
	end
end

function ChaosService.spawnMeteorStrike(meteorFolder: Folder)
	-- Pick a strike target along the tower radius (18..27 studs from center, above current lava)
	local angle = math.random() * math.pi * 2
	local rad = 16 + math.random() * 11
	local probeOrigin = Vector3.new(math.cos(angle) * rad, math.max(currentLavaTopY + 95, 165), math.sin(angle) * rad)

	local rayParams = RaycastParams.new()
	rayParams.FilterType = Enum.RaycastFilterType.Exclude
	local excludeList: { Instance } = { meteorFolder }
	if lavaModel then
		table.insert(excludeList, lavaModel)
	end
	local lobby = workspace:FindFirstChild("SolarisLobby")
	if lobby then
		table.insert(excludeList, lobby)
	end
	rayParams.FilterDescendantsInstances = excludeList

	local hit = workspace:Raycast(probeOrigin, Vector3.new(0, -180, 0), rayParams)
	local impactPos = if hit then hit.Position else Vector3.new(probeOrigin.X, math.max(12, currentLavaTopY + 14), probeOrigin.Z)
	if impactPos.Y <= currentLavaTopY + 2 then
		return
	end

	local radius = 11
	table.insert(activeHazards, {
		Position = impactPos,
		Radius = radius,
		ExpiresAt = os.clock() + 1.55,
	})

	-- Telegraph ring on the ground for 1.25s so skilled players & smart bots can dodge!
	local warnRing = Instance.new("Part")
	warnRing.Name = "MeteorTelegraph"
	warnRing.Shape = Enum.PartType.Cylinder
	warnRing.Anchored = true
	warnRing.CanCollide = false
	warnRing.CanQuery = false
	warnRing.CanTouch = false
	warnRing.Material = Enum.Material.Neon
	warnRing.Color = Color3.fromRGB(255, 52, 52)
	warnRing.Transparency = 0.35
	warnRing.Size = Vector3.new(0.25, 2, 2)
	warnRing.CFrame = CFrame.new(impactPos + Vector3.new(0, 0.16, 0)) * CFrame.Angles(0, 0, math.rad(90))
	warnRing.Parent = meteorFolder

	TweenService:Create(warnRing, TweenInfo.new(1.15, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Size = Vector3.new(0.25, radius * 2, radius * 2),
		Transparency = 0.12,
	}):Play()

	-- Falling blazing meteor rock
	local skyStart = impactPos + Vector3.new(math.random(-18, 18), 82, math.random(-18, 18))
	local meteor = Instance.new("Part")
	meteor.Name = "SolarMeteor"
	meteor.Shape = Enum.PartType.Ball
	meteor.Anchored = true
	meteor.CanCollide = false
	meteor.CanQuery = false
	meteor.CanTouch = false
	meteor.Size = Vector3.new(4.8, 4.8, 4.8)
	meteor.Color = Color3.fromRGB(255, 118, 36)
	meteor.Material = Enum.Material.Neon
	meteor.Position = skyStart
	meteor.Parent = meteorFolder

	local fallTween = TweenService:Create(meteor, TweenInfo.new(1.18, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
		Position = impactPos,
	})
	fallTween:Play()

	task.delay(1.18, function()
		if warnRing.Parent then
			warnRing:Destroy()
		end
		if meteor.Parent then
			meteor:Destroy()
		end
		-- Broadcast full multi-layer VFX explosion + crater rocks + camera shake!
		Remotes.get().VFXEvent:FireAllClients("MeteorImpact", CFrame.new(impactPos))

		-- Knockback anyone standing inside the blast zone
		for _, desc in ipairs(workspace:GetChildren()) do
			local targetModels: { Model } = {}
			if desc:IsA("Model") and desc:FindFirstChildOfClass("Humanoid") then
				table.insert(targetModels, desc)
			elseif desc.Name == "SolarisAgents" then
				for _, ag in ipairs(desc:GetChildren()) do
					if ag:IsA("Model") then
						table.insert(targetModels, ag)
					end
				end
			end

			for _, charModel in ipairs(targetModels) do
				local root = charModel:FindFirstChild("HumanoidRootPart") :: BasePart?
				if root then
					local delta = root.Position - impactPos
					local d = delta.Magnitude
					if d <= radius then
						local outDir = Vector3.new(delta.X, 0, delta.Z)
						local unit = if outDir.Magnitude > 0.05 then outDir.Unit else Vector3.new(1, 0, 0)
						root.AssemblyLinearVelocity = unit * 52 + Vector3.new(0, 38, 0)
					end
				end
			end
		end
	end)
end

function ChaosService.init()
	RunService.Heartbeat:Connect(function(dt)
		local sea = lavaSurfacePart
		local crust = lavaCrustPart
		if not sea or not sea.Parent then
			return
		end

		local t = os.clock()
		if isRising and currentLavaTopY < targetMaxY then
			local speedMultiplier = 1.0
			if activeChaosId == "acid_tsunami" then
				-- Pulsing tidal surges!
				speedMultiplier = 1.0 + math.max(0, math.sin(t * 1.9)) * 0.85
			end
			currentLavaTopY = math.min(targetMaxY, currentLavaTopY + baseRiseSpeed * speedMultiplier * dt)
		end

		local waveBob = math.sin(t * 2.4) * 0.28
		local visualTopY = currentLavaTopY + waveBob
		local seaThickness = sea.Size.Y

		workspace:BulkMoveTo(
			{ sea, crust :: BasePart },
			{
				CFrame.new(0, visualTopY - seaThickness * 0.5, 0),
				CFrame.new(math.sin(t * 0.9) * 1.5, visualTopY - 0.55, math.cos(t * 0.9) * 1.5),
			},
			Enum.BulkMoveMode.FireCFrameChanged
		)
	end)
end

return ChaosService
