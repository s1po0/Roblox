--!strict
-- High-craft Multi-Layer Roblox VFX Engine (VFXController):
-- Implements measured Studio VFX craft principles:
-- 1. Tight 5-color palettes + 3-value stacks (ZOffset -1 dark LightEmission=0 backing + ZOffset 0 hot core + ZOffset +1 thin white flash)
-- 2. LightInfluence = 0 on glowing layers so Brightness blooms against SolarisBloom (Threshold = 1.18)
-- 3. Grid4x4 / Grid8x8 OneShot flipbooks + VelocityPerpendicular ground rings
-- 4. Expanding Neon shockwave meshes + PointLights whose Range grows while Brightness decays
-- 5. Raycast-matched 3D Crater Rock Rings that erupt, hold, and sink cleanly
-- 6. Safe cleanup: never destroys an Attachment before the longest particle Lifetime finishes!

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared:WaitForChild("Remotes"))
local VFXCatalog = require(Shared:WaitForChild("VFXCatalog"))

local CameraAndJuiceController = require(script.Parent:WaitForChild("CameraAndJuiceController"))
local SoundController = require(script.Parent:WaitForChild("SoundController"))

local VFXController = {}

local effectsFolder: Folder? = nil

local function getEffectsFolder(): Folder
	if effectsFolder and effectsFolder.Parent then
		return effectsFolder
	end
	local f = workspace:FindFirstChild("SolarisClientVFX") :: Folder?
	if not f then
		f = Instance.new("Folder")
		f.Name = "SolarisClientVFX"
		f.Parent = workspace
	end
	effectsFolder = f
	return f
end

local function createBurstAttachment(worldCF: CFrame, cleanupAfterSec: number): Attachment
	local att = Instance.new("Attachment")
	att.WorldCFrame = worldCF
	att.Parent = workspace.Terrain
	task.delay(cleanupAfterSec, function()
		if att.Parent then
			att:Destroy()
		end
	end)
	return att
end

local function emitPointLightFlash(att: Attachment, color: Color3, peakBrightness: number, startRange: number, endRange: number, duration: number)
	local light = Instance.new("PointLight")
	light.Color = color
	light.Brightness = math.min(peakBrightness, 2.0)
	light.Range = math.min(startRange, 18)
	light.Shadows = false
	light.Parent = att

	TweenService:Create(light, TweenInfo.new(duration, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Brightness = 0,
		Range = math.min(endRange, 26),
	}):Play()
end

local function spawnExpandingShockwaveRing(
	worldPos: Vector3,
	color: Color3,
	startDiameter: number,
	endDiameter: number,
	thickness: number,
	duration: number
)
	local ring = Instance.new("Part")
	ring.Name = "VFXShockwaveDisc"
	ring.Shape = Enum.PartType.Cylinder
	ring.Anchored = true
	ring.CanCollide = false
	ring.CanQuery = false
	ring.CanTouch = false
	ring.CastShadow = false
	ring.Material = Enum.Material.Neon
	ring.Color = color
	ring.Transparency = 0.12
	ring.Size = Vector3.new(thickness, startDiameter, startDiameter)
	ring.CFrame = CFrame.new(worldPos) * CFrame.Angles(0, 0, math.rad(90))
	ring.Parent = getEffectsFolder()

	local tween = TweenService:Create(ring, TweenInfo.new(duration, Enum.EasingStyle.Quart, Enum.EasingDirection.Out), {
		Size = Vector3.new(math.max(0.06, thickness * 0.2), endDiameter, endDiameter),
		Transparency = 1,
	})
	tween:Play()
	task.delay(duration + 0.05, function()
		if ring.Parent then
			ring:Destroy()
		end
	end)
end

local function spawnCraterRockRing(centerPos: Vector3, rockCount: number, radius: number, accentColor: Color3)
	-- Raycast downward to copy the hit surface's real Color & Material (per vfx-camera-world!)
	local rayParams = RaycastParams.new()
	rayParams.FilterType = Enum.RaycastFilterType.Exclude
	rayParams.FilterDescendantsInstances = { getEffectsFolder() }

	local hit = workspace:Raycast(centerPos + Vector3.new(0, 5, 0), Vector3.new(0, -16, 0), rayParams)
	local rockColor = if hit and hit.Instance then hit.Instance.Color else Color3.fromRGB(46, 40, 52)
	local rockMat = if hit and hit.Instance then hit.Instance.Material else Enum.Material.Basalt
	local groundY = if hit then hit.Position.Y else centerPos.Y

	local container = getEffectsFolder()
	for i = 1, rockCount do
		local ang = (i / rockCount) * math.pi * 2 + (math.random() - 0.5) * 0.28
		local posXZ = Vector3.new(centerPos.X + math.cos(ang) * radius, groundY - 0.9, centerPos.Z + math.sin(ang) * radius)
		local targetPos = Vector3.new(posXZ.X, groundY + 0.45, posXZ.Z)

		local rock = Instance.new("Part")
		rock.Name = "CraterDebris"
		rock.Anchored = true
		rock.CanCollide = false
		rock.CanQuery = false
		rock.CanTouch = false
		rock.CastShadow = false
		rock.Size = Vector3.new(0.4, 0.4, 0.4)
		rock.Color = if i % 4 == 0 then accentColor else rockColor
		rock.Material = if i % 4 == 0 then Enum.Material.Neon else rockMat
		rock.CFrame = CFrame.lookAt(posXZ, Vector3.new(centerPos.X, groundY, centerPos.Z))
			* CFrame.Angles(math.rad(math.random(18, 46)), math.rad(math.random(-20, 20)), 0)
		rock.Parent = container

		local fullSize = Vector3.new(1.6 + math.random() * 1.3, 1.1 + math.random() * 0.8, 1.5 + math.random() * 1.1)
		TweenService:Create(rock, TweenInfo.new(0.22, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
			Size = fullSize,
			Position = targetPos,
		}):Play()

		task.delay(1.35, function()
			if rock.Parent then
				TweenService:Create(rock, TweenInfo.new(0.65, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
					Size = Vector3.new(0.1, 0.1, 0.1),
					Position = targetPos - Vector3.new(0, 1.4, 0),
					Transparency = 1,
				}):Play()
				task.delay(0.7, function()
					if rock.Parent then
						rock:Destroy()
					end
				end)
			end
		end)
	end
end

local function makeBurstEmitter(parent: Instance, config: { [string]: any }): ParticleEmitter
	local em = Instance.new("ParticleEmitter")
	em.Rate = 0
	em.LightInfluence = 0
	for k, v in pairs(config) do
		if k == "Brightness" and type(v) == "number" then
			v = math.min(v, 3.6)
		elseif k == "LightEmission" and type(v) == "number" then
			v = math.min(v, 0.85)
		end
		(em :: any)[k] = v
	end
	em.Parent = parent
	return em
end

function VFXController.playMeteorImpact(cf: CFrame)
	local pal = VFXCatalog.Palettes.SolarMagma
	local pos = cf.Position
	local att = createBurstAttachment(CFrame.new(pos), 3.4)

	-- 1. Dark Backing Smoke Twin (ZOffset = -1, LightEmission = 0 so bright core pops cleanly!)
	local darkBacking = makeBurstEmitter(att, {
		Name = "DarkSmokeBacking",
		Texture = VFXCatalog.Textures.SmokePlume,
		Color = ColorSequence.new(pal.DarkBacking),
		LightEmission = 0,
		Brightness = 0.5,
		ZOffset = -1,
		Lifetime = NumberRange.new(0.75, 1.35),
		Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 2.5),
			NumberSequenceKeypoint.new(0.25, 11.5),
			NumberSequenceKeypoint.new(1, 15.0),
		}),
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.12),
			NumberSequenceKeypoint.new(0.55, 0.38),
			NumberSequenceKeypoint.new(1, 1),
		}),
		Speed = NumberRange.new(6, 22),
		Drag = 5,
		SpreadAngle = Vector2.new(85, 85),
		RotSpeed = NumberRange.new(-65, 65),
	})
	darkBacking:Emit(14)

	-- 2. Saturated Magma Flipbook Core (Brightness = 28, Grid4x4 OneShot!)
	local magmaCore = makeBurstEmitter(att, {
		Name = "MagmaCoreFlip",
		Texture = VFXCatalog.Textures.FlameShards4x4,
		FlipbookLayout = Enum.ParticleFlipbookLayout.Grid4x4,
		FlipbookMode = Enum.ParticleFlipbookMode.OneShot,
		Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, pal.HotGold),
			ColorSequenceKeypoint.new(0.45, pal.PrimaryOrange),
			ColorSequenceKeypoint.new(0.85, pal.SecondaryCrimson),
			ColorSequenceKeypoint.new(1, pal.DarkBacking),
		}),
		LightEmission = 0.85,
		Brightness = 26,
		ZOffset = 0,
		Lifetime = NumberRange.new(0.35, 0.68),
		Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1.5),
			NumberSequenceKeypoint.new(0.2, 9.8),
			NumberSequenceKeypoint.new(1, 12.5),
		}),
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0),
			NumberSequenceKeypoint.new(0.7, 0.25),
			NumberSequenceKeypoint.new(1, 1),
		}),
		Speed = NumberRange.new(8, 34),
		Drag = 6,
		SpreadAngle = Vector2.new(80, 80),
	})
	magmaCore:Emit(18)

	-- 3. White-Hot Center Impact Star Flash (ZOffset = +1, ultra-short 0.12s!)
	local hotStar = makeBurstEmitter(att, {
		Name = "WhiteHotGlare",
		Texture = VFXCatalog.Textures.StarGlare,
		Color = ColorSequence.new(pal.CoreWhite),
		LightEmission = 1,
		Brightness = 42,
		ZOffset = 1.2,
		Lifetime = NumberRange.new(0.09, 0.16),
		Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 2),
			NumberSequenceKeypoint.new(0.35, 16),
			NumberSequenceKeypoint.new(1, 0),
		}),
		Speed = NumberRange.new(0.01, 0.05),
	})
	hotStar:Emit(3)

	-- 4. High-Velocity Ember Shards with gravity arc
	local sparks = makeBurstEmitter(att, {
		Name = "MagmaSpecs",
		Texture = VFXCatalog.Textures.CrispSpecs,
		Orientation = Enum.ParticleOrientation.VelocityParallel,
		Color = ColorSequence.new(pal.HotGold, pal.PrimaryOrange),
		LightEmission = 1,
		Brightness = 18,
		ZOffset = 0.5,
		Lifetime = NumberRange.new(0.45, 0.95),
		Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.65),
			NumberSequenceKeypoint.new(1, 0),
		}),
		Squash = NumberSequence.new(0, 1.8),
		Speed = NumberRange.new(26, 62),
		Drag = 3,
		Acceleration = Vector3.new(0, -58, 0),
		SpreadAngle = Vector2.new(75, 75),
	})
	sparks:Emit(32)

	emitPointLightFlash(att, pal.PrimaryOrange, 8.5, 6, 40, 0.55)
	spawnExpandingShockwaveRing(pos + Vector3.new(0, 0.35, 0), pal.HotGold, 3, 25, 0.65, 0.42)
	spawnExpandingShockwaveRing(pos + Vector3.new(0, 0.6, 0), pal.PrimaryOrange, 2, 18, 0.45, 0.32)
	spawnCraterRockRing(pos, 11, 8.5, pal.PrimaryOrange)

	SoundController.play3D(VFXCatalog.Sounds.MeteorImpact, pos, 0.85, 220)
	CameraAndJuiceController.addShakeAtPosition(pos, 2.4, 15, 165)

	local cam = workspace.CurrentCamera
	if cam and (cam.CFrame.Position - pos).Magnitude < 42 then
		CameraAndJuiceController.punchFOV(-5.5, 0.07, 0.28)
		CameraAndJuiceController.flashImpactTint(Color3.fromRGB(255, 212, 186), 8, 0.24)
	end
end

function VFXController.playLavaElimination(cf: CFrame)
	local pal = VFXCatalog.Palettes.SolarMagma
	local pos = cf.Position
	local att = createBurstAttachment(CFrame.new(pos), 2.5)

	local plume = makeBurstEmitter(att, {
		Texture = VFXCatalog.Textures.SmokePlume,
		Color = ColorSequence.new(pal.DarkBacking),
		LightEmission = 0,
		Brightness = 0.4,
		ZOffset = -1,
		Lifetime = NumberRange.new(0.55, 0.95),
		Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 2),
			NumberSequenceKeypoint.new(1, 8.5),
		}),
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.2),
			NumberSequenceKeypoint.new(1, 1),
		}),
		Speed = NumberRange.new(8, 20),
		Acceleration = Vector3.new(0, 12, 0),
		SpreadAngle = Vector2.new(35, 35),
	})
	plume:Emit(10)

	local column = makeBurstEmitter(att, {
		Texture = VFXCatalog.Textures.FlameShards4x4,
		FlipbookLayout = Enum.ParticleFlipbookLayout.Grid4x4,
		FlipbookMode = Enum.ParticleFlipbookMode.OneShot,
		Orientation = Enum.ParticleOrientation.VelocityParallel,
		Color = ColorSequence.new(pal.HotGold, pal.SecondaryCrimson),
		LightEmission = 1,
		Brightness = 22,
		Lifetime = NumberRange.new(0.35, 0.65),
		Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1.8),
			NumberSequenceKeypoint.new(0.3, 5.5),
			NumberSequenceKeypoint.new(1, 0),
		}),
		Speed = NumberRange.new(18, 42),
		Drag = 4,
		SpreadAngle = Vector2.new(25, 25),
	})
	column:Emit(16)

	emitPointLightFlash(att, pal.HotGold, 6, 4, 24, 0.4)
	spawnExpandingShockwaveRing(pos, pal.PrimaryOrange, 2, 14, 0.5, 0.35)
	SoundController.play3D(VFXCatalog.Sounds.LavaSizzle, pos, 0.7, 150)
	CameraAndJuiceController.addShakeAtPosition(pos, 1.35, 16, 90)
end

function VFXController.playVictoryNova(cf: CFrame)
	local pal = VFXCatalog.Palettes.AstralVictory
	local pos = cf.Position
	local att = createBurstAttachment(CFrame.new(pos), 3.6)

	local darkHalo = makeBurstEmitter(att, {
		Texture = VFXCatalog.Textures.SoftGlow4x4,
		FlipbookLayout = Enum.ParticleFlipbookLayout.Grid4x4,
		FlipbookMode = Enum.ParticleFlipbookMode.OneShot,
		Color = ColorSequence.new(pal.DarkBacking),
		LightEmission = 0,
		Brightness = 0.3,
		ZOffset = -1,
		Lifetime = NumberRange.new(0.6, 0.9),
		Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 3),
			NumberSequenceKeypoint.new(1, 13),
		}),
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.25),
			NumberSequenceKeypoint.new(1, 1),
		}),
		Speed = NumberRange.new(1, 4),
	})
	darkHalo:Emit(4)

	local rays = makeBurstEmitter(att, {
		Texture = VFXCatalog.Textures.HolyRays,
		Color = ColorSequence.new(pal.BrightGold, pal.EmeraldAccent),
		LightEmission = 1,
		Brightness = 24,
		ZOffset = 0.5,
		Lifetime = NumberRange.new(0.45, 0.85),
		Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.25, 11),
			NumberSequenceKeypoint.new(1, 0),
		}),
		RotSpeed = NumberRange.new(-90, 90),
		Speed = NumberRange.new(0.1, 0.5),
	})
	rays:Emit(6)

	local confettiSpecs = makeBurstEmitter(att, {
		Texture = VFXCatalog.Textures.StarGlare,
		Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, pal.BrightGold),
			ColorSequenceKeypoint.new(0.5, pal.EmeraldAccent),
			ColorSequenceKeypoint.new(1, pal.RoyalViolet),
		}),
		LightEmission = 1,
		Brightness = 16,
		ZOffset = 1,
		Lifetime = NumberRange.new(0.8, 1.6),
		Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.9),
			NumberSequenceKeypoint.new(0.6, 0.65),
			NumberSequenceKeypoint.new(1, 0),
		}),
		Speed = NumberRange.new(18, 44),
		Drag = 3.5,
		Acceleration = Vector3.new(0, -24, 0),
		SpreadAngle = Vector2.new(180, 180),
	})
	confettiSpecs:Emit(36)

	emitPointLightFlash(att, pal.BrightGold, 8, 6, 36, 0.85)
	spawnExpandingShockwaveRing(pos, pal.BrightGold, 2.5, 22, 0.6, 0.52)
	task.delay(0.12, function()
		spawnExpandingShockwaveRing(pos + Vector3.new(0, 1.5, 0), pal.EmeraldAccent, 2, 16, 0.4, 0.45)
	end)
	SoundController.play3D(VFXCatalog.Sounds.VictoryFanfare, pos, 0.75, 200)
end

function VFXController.playCoinBurst(cf: CFrame)
	local pos = cf.Position
	local att = createBurstAttachment(CFrame.new(pos), 1.5)

	local glare = makeBurstEmitter(att, {
		Texture = VFXCatalog.Textures.StarGlare,
		Color = ColorSequence.new(Color3.fromRGB(255, 232, 92)),
		LightEmission = 1,
		Brightness = 20,
		ZOffset = 1,
		Lifetime = NumberRange.new(0.15, 0.28),
		Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.5),
			NumberSequenceKeypoint.new(0.3, 4.2),
			NumberSequenceKeypoint.new(1, 0),
		}),
		Speed = NumberRange.new(0.01, 0.1),
	})
	glare:Emit(2)

	local specs = makeBurstEmitter(att, {
		Texture = VFXCatalog.Textures.CrispSpecs,
		Color = ColorSequence.new(Color3.fromRGB(255, 216, 54), Color3.fromRGB(255, 138, 32)),
		LightEmission = 1,
		Brightness = 14,
		Lifetime = NumberRange.new(0.28, 0.52),
		Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.45),
			NumberSequenceKeypoint.new(1, 0),
		}),
		Speed = NumberRange.new(10, 22),
		Drag = 4,
		SpreadAngle = Vector2.new(180, 180),
	})
	specs:Emit(14)

	spawnExpandingShockwaveRing(pos, Color3.fromRGB(255, 218, 58), 1.2, 6.8, 0.25, 0.25)
	SoundController.play3D(VFXCatalog.Sounds.CoinPickup, pos, 0.55, 95)
end

function VFXController.playJumpPadLaunch(cf: CFrame)
	local pal = VFXCatalog.Palettes.CyberPlasma
	local pos = cf.Position
	local att = createBurstAttachment(CFrame.new(pos), 1.6)

	local wind = makeBurstEmitter(att, {
		Texture = VFXCatalog.Textures.ShockwaveRing4x4,
		FlipbookLayout = Enum.ParticleFlipbookLayout.Grid4x4,
		FlipbookMode = Enum.ParticleFlipbookMode.OneShot,
		Color = ColorSequence.new(pal.HotCyan, pal.AccentMagenta),
		LightEmission = 1,
		Brightness = 18,
		Lifetime = NumberRange.new(0.25, 0.42),
		Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 2),
			NumberSequenceKeypoint.new(1, 9.5),
		}),
		Speed = NumberRange.new(4, 12),
		SpreadAngle = Vector2.new(15, 15),
	})
	wind:Emit(6)

	spawnExpandingShockwaveRing(pos, pal.HotCyan, 3, 13, 0.45, 0.3)
	SoundController.play3D(VFXCatalog.Sounds.JumpPadLaunch, pos, 0.65, 120)

	local cam = workspace.CurrentCamera
	if cam and (cam.CFrame.Position - pos).Magnitude < 22 then
		CameraAndJuiceController.punchFOV(8.5, 0.1, 0.38)
	end
end

function VFXController.playPushShockwave(cf: CFrame)
	local pal = VFXCatalog.Palettes.CyberPlasma
	local pos = cf.Position
	local att = createBurstAttachment(CFrame.new(pos), 1.8)

	local burst = makeBurstEmitter(att, {
		Texture = VFXCatalog.Textures.RadialImpact,
		Color = ColorSequence.new(Color3.fromRGB(255, 68, 138), pal.HotCyan),
		LightEmission = 1,
		Brightness = 24,
		ZOffset = 0.8,
		Lifetime = NumberRange.new(0.18, 0.32),
		Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 2),
			NumberSequenceKeypoint.new(0.3, 15),
			NumberSequenceKeypoint.new(1, 18),
		}),
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.05),
			NumberSequenceKeypoint.new(1, 1),
		}),
		Speed = NumberRange.new(0.1, 0.5),
	})
	burst:Emit(3)

	emitPointLightFlash(att, Color3.fromRGB(255, 72, 146), 7, 5, 28, 0.35)
	spawnExpandingShockwaveRing(pos, Color3.fromRGB(255, 64, 136), 3, 36, 0.7, 0.36)
	SoundController.play3D(VFXCatalog.Sounds.PushWave, pos, 0.75, 140)
	CameraAndJuiceController.addShakeAtPosition(pos, 1.6, 18, 85)
end

function VFXController.playDoubleJumpBurst(cf: CFrame)
	local pos = cf.Position
	local att = createBurstAttachment(CFrame.new(pos), 1.2)
	local sparks = makeBurstEmitter(att, {
		Texture = VFXCatalog.Textures.CrispSpecs,
		Color = ColorSequence.new(Color3.fromRGB(255, 212, 68), Color3.fromRGB(255, 88, 32)),
		LightEmission = 1,
		Brightness = 16,
		Lifetime = NumberRange.new(0.22, 0.42),
		Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.5),
			NumberSequenceKeypoint.new(1, 0),
		}),
		Speed = NumberRange.new(8, 18),
		SpreadAngle = Vector2.new(85, 85),
	})
	sparks:Emit(14)
	spawnExpandingShockwaveRing(pos, Color3.fromRGB(255, 154, 42), 1.5, 7.5, 0.3, 0.24)
	SoundController.play3D(VFXCatalog.Sounds.JumpPadLaunch, pos, 0.45, 75)
end

function VFXController.playTileCollapse(cf: CFrame)
	local pos = cf.Position
	local att = createBurstAttachment(CFrame.new(pos), 1.0)
	local shards = makeBurstEmitter(att, {
		Texture = VFXCatalog.Textures.SharpShards,
		Color = ColorSequence.new(Color3.fromRGB(255, 192, 82), Color3.fromRGB(48, 36, 68)),
		LightEmission = 0.6,
		Brightness = 8,
		Lifetime = NumberRange.new(0.25, 0.48),
		Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.7),
			NumberSequenceKeypoint.new(1, 0),
		}),
		Speed = NumberRange.new(8, 18),
		Acceleration = Vector3.new(0, -45, 0),
		SpreadAngle = Vector2.new(120, 120),
	})
	shards:Emit(8)
end

local function showOverheadSpeechBubble(speakerModel: Model, text: string)
	local head = speakerModel:FindFirstChild("Head") :: BasePart?
	if not head or text == "" then
		return
	end

	local existing = head:FindFirstChild("SolarisSpeechBubble")
	if existing then
		existing:Destroy()
	end

	local bb = Instance.new("BillboardGui")
	bb.Name = "SolarisSpeechBubble"
	bb.Adornee = head
	bb.Size = UDim2.fromScale(6.2, 1.55)
	bb.StudsOffset = Vector3.new(0, 2.75, 0)
	bb.MaxDistance = 85
	bb.AlwaysOnTop = false
	bb.Parent = head

	local bubble = Instance.new("Frame")
	bubble.AnchorPoint = Vector2.new(0.5, 0.5)
	bubble.Position = UDim2.fromScale(0.5, 0.5)
	bubble.Size = UDim2.fromScale(0.92, 0.86)
	bubble.BackgroundColor3 = Color3.fromRGB(248, 250, 255)
	bubble.BackgroundTransparency = 0.06
	bubble.BorderSizePixel = 0
	bubble.Parent = bb

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.35, 0)
	corner.Parent = bubble

	local label = Instance.new("TextLabel")
	label.AnchorPoint = Vector2.new(0.5, 0.5)
	label.Position = UDim2.fromScale(0.5, 0.5)
	label.Size = UDim2.fromScale(0.88, 0.76)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.GothamBold
	label.Text = text -- Plain text (RichText = false per roblox-ui!)
	label.RichText = false
	label.TextColor3 = Color3.fromRGB(24, 26, 38)
	label.TextScaled = true
	label.Parent = bubble

	task.delay(3.4, function()
		if bb.Parent then
			TweenService:Create(bubble, TweenInfo.new(0.28), { BackgroundTransparency = 1 }):Play()
			TweenService:Create(label, TweenInfo.new(0.28), { TextTransparency = 1 }):Play()
			task.delay(0.3, function()
				if bb.Parent then
					bb:Destroy()
				end
			end)
		end
	end)
end

function VFXController.init()
	local remotes = Remotes.get()

	remotes.VFXEvent.OnClientEvent:Connect(function(effectName: string, targetCF: CFrame)
		if typeof(targetCF) ~= "CFrame" then
			return
		end
		if effectName == "MeteorImpact" then
			VFXController.playMeteorImpact(targetCF)
		elseif effectName == "LavaElimination" then
			VFXController.playLavaElimination(targetCF)
		elseif effectName == "VictoryNova" then
			VFXController.playVictoryNova(targetCF)
		elseif effectName == "CoinBurst" then
			VFXController.playCoinBurst(targetCF)
		elseif effectName == "JumpPadLaunch" then
			VFXController.playJumpPadLaunch(targetCF)
		elseif effectName == "PushShockwave" then
			VFXController.playPushShockwave(targetCF)
		elseif effectName == "DoubleJumpBurst" then
			VFXController.playDoubleJumpBurst(targetCF)
		elseif effectName == "TileCollapse" then
			VFXController.playTileCollapse(targetCF)
		elseif effectName == "CheckpointPulse" or effectName == "EquipSparkle" then
			spawnExpandingShockwaveRing(targetCF.Position, Color3.fromRGB(82, 236, 255), 2, 10, 0.35, 0.3)
		end
	end)

	remotes.BotChatBubbleEvent.OnClientEvent:Connect(function(payload: any)
		if type(payload) == "table" and typeof(payload.SpeakerModel) == "Instance" and payload.SpeakerModel:IsA("Model") then
			showOverheadSpeechBubble(payload.SpeakerModel, tostring(payload.Text or ""))
		end
	end)
end

return VFXController
