--!strict
--[[
	ActorAndCameraDirector.luau
	Spawns and animates the stylized 3D Romance Lead on the active 3D Cinema Set,
	drives expressive anime/VN facial moods (eyes, catchlights, eyebrows, blush, lips),
	steps the character closer as romantic tension rises, and executes silky
	TweenService bokeh camera framing.
]]

local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local StoryCatalog = require(Shared:WaitForChild("StoryCatalog"))

type CharacterRoute = StoryCatalog.CharacterRoute
type CameraShot = StoryCatalog.CameraShot
type SetId = StoryCatalog.SetId
type MoodId = StoryCatalog.MoodId

local ActorAndCameraDirector = {}

local activeActorModel: Model? = nil
local activeRouteId: string = ""
local activeSetId: SetId = "PenthouseBalcony"
local activeShot: CameraShot = "MediumFocus"
local activeStepCloser: number = 0
local activeMood: MoodId = "TeasingSmirk"

local baseCamCFrame = CFrame.new(0, 124.5, 7.5)
local baseCamFOV = 46

-- Facial UI references inside the actor's head SurfaceGui for instant mood transitions
type FaceRefs = {
	LeftBrow: Frame,
	RightBrow: Frame,
	LeftBlush: Frame,
	RightBlush: Frame,
	MouthSmile: Frame,
	MouthParted: Frame,
	LeftIris: Frame,
	RightIris: Frame,
}
local currentFaceRefs: FaceRefs? = nil
local heartEmitter: ParticleEmitter? = nil
local actorPartsOffset: { { Part: BasePart, LocalCF: CFrame } } = {}
local actorBasePos = Vector3.new(0, 120, 0)
local targetActorZOffset = 0
local currentActorZOffset = 0

local function makeActorPart(
	parent: Instance,
	name: string,
	size: Vector3,
	localCF: CFrame,
	color: Color3,
	mat: Enum.Material?,
	shape: Enum.PartType?
): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanCollide = false
	p.CastShadow = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Size = size
	p.Color = color
	p.Material = mat or Enum.Material.SmoothPlastic
	if shape then
		p.Shape = shape
	end
	p.Parent = parent
	table.insert(actorPartsOffset, { Part = p, LocalCF = localCF })
	return p
end

local function addSpecialSphere(part: Part, scale: Vector3)
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Sphere
	mesh.Scale = scale
	mesh.Parent = part
end

local function buildExpressiveFace(headPart: Part, eyeColor: Color3): FaceRefs
	local sg = Instance.new("SurfaceGui")
	sg.Name = "ExpressiveVNFace"
	sg.Face = Enum.NormalId.Front
	sg.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
	sg.CanvasSize = Vector2.new(320, 320)
	sg.LightInfluence = 0.35
	sg.Brightness = 1.0
	sg.AlwaysOnTop = false
	sg.Parent = headPart

	local root = Instance.new("Frame")
	root.Size = UDim2.fromScale(1, 1)
	root.BackgroundTransparency = 1
	root.Parent = sg

	local function buildEye(xScale: number): Frame
		local eyeOuter = Instance.new("Frame")
		eyeOuter.AnchorPoint = Vector2.new(0.5, 0.5)
		eyeOuter.Position = UDim2.fromScale(xScale, 0.47)
		eyeOuter.Size = UDim2.fromOffset(58, 42)
		eyeOuter.BackgroundColor3 = Color3.fromRGB(252, 248, 250)
		eyeOuter.BorderSizePixel = 0
		eyeOuter.Parent = root
		local c = Instance.new("UICorner")
		c.CornerRadius = UDim.new(0.48, 0)
		c.Parent = eyeOuter

		-- Thick alluring upper eyelash line
		local lash = Instance.new("Frame")
		lash.AnchorPoint = Vector2.new(0.5, 0)
		lash.Position = UDim2.new(0.5, 0, 0, -4)
		lash.Size = UDim2.fromOffset(64, 11)
		lash.BackgroundColor3 = Color3.fromRGB(24, 14, 22)
		lash.BorderSizePixel = 0
		lash.Parent = eyeOuter
		local lc = Instance.new("UICorner")
		lc.CornerRadius = UDim.new(1, 0)
		lc.Parent = lash

		local iris = Instance.new("Frame")
		iris.AnchorPoint = Vector2.new(0.5, 0.5)
		iris.Position = UDim2.fromScale(0.5, 0.54)
		iris.Size = UDim2.fromOffset(34, 34)
		iris.BackgroundColor3 = eyeColor
		iris.BorderSizePixel = 0
		iris.Parent = eyeOuter
		local ic = Instance.new("UICorner")
		ic.CornerRadius = UDim.new(1, 0)
		ic.Parent = iris

		local pupil = Instance.new("Frame")
		pupil.AnchorPoint = Vector2.new(0.5, 0.5)
		pupil.Position = UDim2.fromScale(0.5, 0.54)
		pupil.Size = UDim2.fromOffset(16, 16)
		pupil.BackgroundColor3 = Color3.fromRGB(18, 10, 18)
		pupil.BorderSizePixel = 0
		pupil.Parent = iris
		local pc = Instance.new("UICorner")
		pc.CornerRadius = UDim.new(1, 0)
		pc.Parent = pupil

		local catchlight = Instance.new("Frame")
		catchlight.Position = UDim2.fromScale(0.62, 0.2)
		catchlight.Size = UDim2.fromOffset(9, 9)
		catchlight.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
		catchlight.BorderSizePixel = 0
		catchlight.Parent = iris
		local cc = Instance.new("UICorner")
		cc.CornerRadius = UDim.new(1, 0)
		cc.Parent = catchlight

		return iris
	end

	local leftIris = buildEye(0.32)
	local rightIris = buildEye(0.68)

	local function buildBrow(xScale: number, rot: number): Frame
		local brow = Instance.new("Frame")
		brow.AnchorPoint = Vector2.new(0.5, 0.5)
		brow.Position = UDim2.fromScale(xScale, 0.34)
		brow.Size = UDim2.fromOffset(56, 7)
		brow.Rotation = rot
		brow.BackgroundColor3 = Color3.fromRGB(34, 20, 28)
		brow.BorderSizePixel = 0
		brow.Parent = root
		local bc = Instance.new("UICorner")
		bc.CornerRadius = UDim.new(1, 0)
		bc.Parent = brow
		return brow
	end

	local leftBrow = buildBrow(0.32, -5)
	local rightBrow = buildBrow(0.68, 5)

	local function buildBlush(xScale: number): Frame
		local bl = Instance.new("Frame")
		bl.AnchorPoint = Vector2.new(0.5, 0.5)
		bl.Position = UDim2.fromScale(xScale, 0.61)
		bl.Size = UDim2.fromOffset(48, 22)
		bl.BackgroundColor3 = Color3.fromRGB(246, 86, 126)
		bl.BackgroundTransparency = 0.65
		bl.BorderSizePixel = 0
		bl.Parent = root
		local bc = Instance.new("UICorner")
		bc.CornerRadius = UDim.new(1, 0)
		bc.Parent = bl
		return bl
	end

	local leftBlush = buildBlush(0.24)
	local rightBlush = buildBlush(0.76)

	-- Subtle nose highlight
	local nose = Instance.new("Frame")
	nose.AnchorPoint = Vector2.new(0.5, 0.5)
	nose.Position = UDim2.fromScale(0.5, 0.59)
	nose.Size = UDim2.fromOffset(5, 13)
	nose.BackgroundColor3 = Color3.fromRGB(198, 142, 132)
	nose.BackgroundTransparency = 0.55
	nose.BorderSizePixel = 0
	nose.Parent = root
	local nc = Instance.new("UICorner")
	nc.CornerRadius = UDim.new(1, 0)
	nc.Parent = nose

	-- Lips / Smirk line + Parted breathless mouth
	local mouthSmile = Instance.new("Frame")
	mouthSmile.AnchorPoint = Vector2.new(0.5, 0.5)
	mouthSmile.Position = UDim2.fromScale(0.5, 0.74)
	mouthSmile.Size = UDim2.fromOffset(40, 9)
	mouthSmile.Rotation = -4
	mouthSmile.BackgroundColor3 = Color3.fromRGB(208, 68, 98)
	mouthSmile.BorderSizePixel = 0
	mouthSmile.Parent = root
	local mc = Instance.new("UICorner")
	mc.CornerRadius = UDim.new(1, 0)
	mc.Parent = mouthSmile

	local mouthParted = Instance.new("Frame")
	mouthParted.AnchorPoint = Vector2.new(0.5, 0.5)
	mouthParted.Position = UDim2.fromScale(0.5, 0.745)
	mouthParted.Size = UDim2.fromOffset(28, 15)
	mouthParted.BackgroundColor3 = Color3.fromRGB(186, 48, 82)
	mouthParted.BackgroundTransparency = 1
	mouthParted.BorderSizePixel = 0
	mouthParted.Parent = root
	local mpc = Instance.new("UICorner")
	mpc.CornerRadius = UDim.new(1, 0)
	mpc.Parent = mouthParted

	return {
		LeftBrow = leftBrow,
		RightBrow = rightBrow,
		LeftBlush = leftBlush,
		RightBlush = rightBlush,
		MouthSmile = mouthSmile,
		MouthParted = mouthParted,
		LeftIris = leftIris,
		RightIris = rightIris,
	}
end

local function applyMoodToFace(mood: MoodId)
	local f = currentFaceRefs
	if not f then
		return
	end
	local ti = TweenInfo.new(0.32, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	if mood == "TeasingSmirk" then
		TweenService:Create(f.LeftBrow, ti, { Rotation = -8, Position = UDim2.fromScale(0.32, 0.33) }):Play()
		TweenService:Create(f.RightBrow, ti, { Rotation = 3, Position = UDim2.fromScale(0.68, 0.35) }):Play()
		TweenService:Create(f.LeftBlush, ti, { BackgroundTransparency = 0.68 }):Play()
		TweenService:Create(f.RightBlush, ti, { BackgroundTransparency = 0.68 }):Play()
		TweenService:Create(f.MouthSmile, ti, { BackgroundTransparency = 0, Rotation = -7, Size = UDim2.fromOffset(42, 9) }):Play()
		TweenService:Create(f.MouthParted, ti, { BackgroundTransparency = 1 }):Play()
	elseif mood == "FlushedBreathless" then
		TweenService:Create(f.LeftBrow, ti, { Rotation = 7, Position = UDim2.fromScale(0.32, 0.33) }):Play()
		TweenService:Create(f.RightBrow, ti, { Rotation = -7, Position = UDim2.fromScale(0.68, 0.33) }):Play()
		TweenService:Create(f.LeftBlush, ti, { BackgroundTransparency = 0.28 }):Play()
		TweenService:Create(f.RightBlush, ti, { BackgroundTransparency = 0.28 }):Play()
		TweenService:Create(f.MouthSmile, ti, { BackgroundTransparency = 1 }):Play()
		TweenService:Create(f.MouthParted, ti, { BackgroundTransparency = 0.05, Size = UDim2.fromOffset(30, 16) }):Play()
	elseif mood == "IntenseGaze" or mood == "JealousSpark" then
		TweenService:Create(f.LeftBrow, ti, { Rotation = -10, Position = UDim2.fromScale(0.32, 0.355) }):Play()
		TweenService:Create(f.RightBrow, ti, { Rotation = 10, Position = UDim2.fromScale(0.68, 0.355) }):Play()
		TweenService:Create(f.LeftBlush, ti, { BackgroundTransparency = 0.58 }):Play()
		TweenService:Create(f.RightBlush, ti, { BackgroundTransparency = 0.58 }):Play()
		TweenService:Create(f.MouthSmile, ti, { BackgroundTransparency = 0, Rotation = 0, Size = UDim2.fromOffset(34, 7) }):Play()
		TweenService:Create(f.MouthParted, ti, { BackgroundTransparency = 1 }):Play()
	elseif mood == "MidnightWhisper" then
		TweenService:Create(f.LeftBrow, ti, { Rotation = 4, Position = UDim2.fromScale(0.32, 0.34) }):Play()
		TweenService:Create(f.RightBrow, ti, { Rotation = -4, Position = UDim2.fromScale(0.68, 0.34) }):Play()
		TweenService:Create(f.LeftBlush, ti, { BackgroundTransparency = 0.38 }):Play()
		TweenService:Create(f.RightBlush, ti, { BackgroundTransparency = 0.38 }):Play()
		TweenService:Create(f.MouthSmile, ti, { BackgroundTransparency = 1 }):Play()
		TweenService:Create(f.MouthParted, ti, { BackgroundTransparency = 0.1, Size = UDim2.fromOffset(25, 13) }):Play()
	else -- VelvetSmile
		TweenService:Create(f.LeftBrow, ti, { Rotation = -3, Position = UDim2.fromScale(0.32, 0.34) }):Play()
		TweenService:Create(f.RightBrow, ti, { Rotation = 3, Position = UDim2.fromScale(0.68, 0.34) }):Play()
		TweenService:Create(f.LeftBlush, ti, { BackgroundTransparency = 0.45 }):Play()
		TweenService:Create(f.RightBlush, ti, { BackgroundTransparency = 0.45 }):Play()
		TweenService:Create(f.MouthSmile, ti, { BackgroundTransparency = 0, Rotation = -2, Size = UDim2.fromOffset(44, 10) }):Play()
		TweenService:Create(f.MouthParted, ti, { BackgroundTransparency = 1 }):Play()
	end
end

local function spawnStylizedActor(route: CharacterRoute)
	if activeActorModel then
		activeActorModel:Destroy()
		activeActorModel = nil
	end
	table.clear(actorPartsOffset)

	local app = route.Appearance
	local model = Instance.new("Model")
	model.Name = "VelvetActor_" .. route.Id
	model.Parent = workspace
	activeActorModel = model

	local isFemale = app.Gender == "Female"

	-- Sculpted Head (local -Z is Front toward camera when oriented with CFrame.lookAt!)
	local head = makeActorPart(
		model,
		"Head",
		Vector3.new(1.22, 1.32, 1.18),
		CFrame.new(0, 4.78, 0),
		app.SkinColor,
		Enum.Material.SmoothPlastic
	)
	local headCorner = Instance.new("SpecialMesh")
	headCorner.MeshType = Enum.MeshType.Head
	headCorner.Scale = Vector3.new(1.18, 1.18, 1.18)
	headCorner.Parent = head

	-- Expressive face panel slightly in front of head (-Z = -0.56) so SurfaceGui renders crisp on flat plane!
	local facePlate = makeActorPart(
		model,
		"FacePlane",
		Vector3.new(1.02, 1.02, 0.04),
		CFrame.new(0, 4.76, -0.56),
		app.SkinColor,
		Enum.Material.SmoothPlastic
	)
	facePlate.Transparency = 1
	facePlate.CastShadow = false
	currentFaceRefs = buildExpressiveFace(facePlate, app.EyeColor)

	-- Graceful Neck & Collarbone
	makeActorPart(model, "Neck", Vector3.new(0.46, 0.52, 0.46), CFrame.new(0, 4.02, 0.02), app.SkinColor)

	if isFemale then
		-- Evening Gown Silhouette: bare shoulders/collarbone, fitted velvet bodice, gold waist cinch, flowing silk skirt
		makeActorPart(
			model,
			"Collarbone",
			Vector3.new(1.52, 0.36, 0.72),
			CFrame.new(0, 3.72, 0),
			app.SkinColor
		)
		-- Gold / Jewel Necklace
		makeActorPart(
			model,
			"Necklace",
			Vector3.new(0.68, 0.09, 0.56),
			CFrame.new(0, 3.84, -0.08),
			app.OutfitSecondary,
			Enum.Material.Foil
		)
		-- Fitted Velvet Bodice
		makeActorPart(
			model,
			"BodiceUpper",
			Vector3.new(1.42, 0.95, 0.82),
			CFrame.new(0, 3.22, 0),
			app.OutfitPrimary,
			Enum.Material.Fabric
		)
		makeActorPart(
			model,
			"WaistCinch",
			Vector3.new(1.14, 0.52, 0.72),
			CFrame.new(0, 2.58, 0),
			app.OutfitPrimary,
			Enum.Material.Fabric
		)
		makeActorPart(
			model,
			"GoldBelt",
			Vector3.new(1.18, 0.11, 0.75),
			CFrame.new(0, 2.42, 0),
			app.OutfitSecondary,
			Enum.Material.Foil
		)
		-- Flowing Evening Gown Skirt
		makeActorPart(
			model,
			"SkirtHips",
			Vector3.new(1.46, 0.95, 0.92),
			CFrame.new(0, 1.92, 0.02),
			app.OutfitPrimary,
			Enum.Material.Fabric
		)
		makeActorPart(
			model,
			"SkirtLower",
			Vector3.new(1.72, 1.55, 1.12),
			CFrame.new(0, 0.78, 0.04),
			app.OutfitPrimary,
			Enum.Material.Fabric
		)
		-- Graceful Bare Arms & Hands posed naturally
		makeActorPart(
			model,
			"LeftArm",
			Vector3.new(0.36, 1.85, 0.36),
			CFrame.new(-0.92, 2.86, -0.06) * CFrame.Angles(0, 0, math.rad(10)),
			app.SkinColor
		)
		makeActorPart(
			model,
			"RightArm",
			Vector3.new(0.36, 1.85, 0.36),
			CFrame.new(0.92, 2.88, -0.14) * CFrame.Angles(math.rad(-14), 0, math.rad(-12)),
			app.SkinColor
		)
	else
		-- Tailored Midnight Billionaire Suit Silhouette (Darian)
		makeActorPart(
			model,
			"SuitShoulders",
			Vector3.new(1.92, 1.28, 0.92),
			CFrame.new(0, 3.35, 0),
			app.OutfitPrimary,
			Enum.Material.Fabric
		)
		-- Open-collar dress shirt V-neck
		makeActorPart(
			model,
			"OpenCollarSkin",
			Vector3.new(0.48, 0.55, 0.2),
			CFrame.new(0, 3.68, -0.39),
			app.SkinColor
		)
		makeActorPart(
			model,
			"GoldLapelPin",
			Vector3.new(0.24, 0.08, 0.08),
			CFrame.new(0.46, 3.45, -0.46),
			app.OutfitSecondary,
			Enum.Material.Foil
		)
		makeActorPart(
			model,
			"SuitTorsoLower",
			Vector3.new(1.56, 0.95, 0.84),
			CFrame.new(0, 2.38, 0),
			app.OutfitPrimary,
			Enum.Material.Fabric
		)
		makeActorPart(
			model,
			"LeftTrouser",
			Vector3.new(0.68, 1.95, 0.72),
			CFrame.new(-0.42, 0.98, 0),
			app.OutfitPrimary,
			Enum.Material.Fabric
		)
		makeActorPart(
			model,
			"RightTrouser",
			Vector3.new(0.68, 1.95, 0.72),
			CFrame.new(0.42, 0.98, 0),
			app.OutfitPrimary,
			Enum.Material.Fabric
		)
		makeActorPart(
			model,
			"LeftSuitSleeve",
			Vector3.new(0.48, 1.95, 0.48),
			CFrame.new(-1.14, 2.86, 0) * CFrame.Angles(0, 0, math.rad(7)),
			app.OutfitPrimary,
			Enum.Material.Fabric
		)
		makeActorPart(
			model,
			"RightSuitSleeve",
			Vector3.new(0.48, 1.95, 0.48),
			CFrame.new(1.14, 2.86, -0.1) * CFrame.Angles(math.rad(-10), 0, math.rad(-7)),
			app.OutfitPrimary,
			Enum.Material.Fabric
		)
	end

	-- Stylized 3D Hair Sculpting per Character
	local hairCrown = makeActorPart(
		model,
		"HairCrown",
		Vector3.new(1.36, 0.62, 1.32),
		CFrame.new(0, 5.26, 0.04),
		app.HairColor
	)
	addSpecialSphere(hairCrown, Vector3.new(1.12, 1.05, 1.12))

	-- Side framing bangs
	makeActorPart(
		model,
		"BangsLeft",
		Vector3.new(0.34, 0.85, 0.36),
		CFrame.new(-0.54, 4.86, -0.36) * CFrame.Angles(0, 0, math.rad(12)),
		app.HairColor
	)
	makeActorPart(
		model,
		"BangsRight",
		Vector3.new(0.34, 0.85, 0.36),
		CFrame.new(0.54, 4.86, -0.36) * CFrame.Angles(0, 0, math.rad(-12)),
		app.HairColor
	)

	if app.HairStyle == "LongWaves" then
		makeActorPart(
			model,
			"HairBackLong",
			Vector3.new(1.42, 2.45, 0.56),
			CFrame.new(0, 4.15, 0.48),
			app.HairColor
		)
		makeActorPart(
			model,
			"HairWaveShoulder",
			Vector3.new(0.38, 1.45, 0.38),
			CFrame.new(-0.58, 3.92, -0.28),
			app.HairColor
		)
	elseif app.HairStyle == "SilkBob" then
		makeActorPart(
			model,
			"HairBobBack",
			Vector3.new(1.38, 1.35, 0.55),
			CFrame.new(0, 4.65, 0.45),
			app.HairColor
		)
	elseif app.HairStyle == "HighPonytail" then
		makeActorPart(
			model,
			"HairBackSleek",
			Vector3.new(1.3, 1.15, 0.48),
			CFrame.new(0, 4.8, 0.44),
			app.HairColor
		)
		makeActorPart(
			model,
			"PonytailCascade",
			Vector3.new(0.52, 2.25, 0.52),
			CFrame.new(0, 4.35, 0.78) * CFrame.Angles(math.rad(-16), 0, 0),
			app.HairColor
		)
	else -- TousledDark
		makeActorPart(
			model,
			"HairBackShort",
			Vector3.new(1.34, 0.95, 0.48),
			CFrame.new(0, 4.85, 0.42),
			app.HairColor
		)
		makeActorPart(
			model,
			"ForeheadStrand",
			Vector3.new(0.28, 0.48, 0.24),
			CFrame.new(0.18, 5.08, -0.52) * CFrame.Angles(0, 0, math.rad(-18)),
			app.HairColor
		)
	end

	-- Soft romantic heart/shimmer emitter for bold choices (low brightness, zero glare!)
	local auraAnchor = makeActorPart(
		model,
		"HeartAuraAnchor",
		Vector3.new(0.4, 0.4, 0.4),
		CFrame.new(0, 4.4, -0.2),
		Color3.new(1, 1, 1)
	)
	auraAnchor.Transparency = 1
	auraAnchor.CastShadow = false

	local emitter = Instance.new("ParticleEmitter")
	emitter.Texture = "rbxassetid://241685484"
	emitter.Color = ColorSequence.new(app.AccentGlow)
	emitter.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.35),
		NumberSequenceKeypoint.new(0.7, 0.5),
		NumberSequenceKeypoint.new(1, 1),
	})
	emitter.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.14),
		NumberSequenceKeypoint.new(0.5, 0.22),
		NumberSequenceKeypoint.new(1, 0),
	})
	emitter.Lifetime = NumberRange.new(1.2, 1.9)
	emitter.Speed = NumberRange.new(0.8, 1.8)
	emitter.SpreadAngle = Vector2.new(45, 45)
	emitter.Rate = 3
	emitter.LightInfluence = 0.35
	emitter.Brightness = 1.25
	emitter.Parent = auraAnchor
	heartEmitter = emitter

	applyMoodToFace(activeMood)
end

local function findSetCenter(setId: SetId): Vector3
	local setsFolder = workspace:FindFirstChild("VelvetCinemaSets")
	if setsFolder then
		local setModel = setsFolder:FindFirstChild(setId)
		if setModel then
			local origin = setModel:FindFirstChild("StageOrigin")
			if origin and origin:IsA("BasePart") then
				return origin.Position
			end
		end
	end
	if setId == "CrimsonLounge" then
		return Vector3.new(140, 120, 0)
	elseif setId == "SecretLibrary" then
		return Vector3.new(280, 120, 0)
	elseif setId == "MoonlitRooftop" then
		return Vector3.new(420, 120, 0)
	end
	return Vector3.new(0, 120, 0)
end

local function computeShotFraming(center: Vector3, shot: CameraShot): (CFrame, number, number)
	-- Actor stands around center + (0, 0, zStep), head at Y + 4.78.
	-- Frame actor slightly upper-center so bottom dialogue glass never covers their face!
	if shot == "EstablishWide" then
		return CFrame.lookAt(center + Vector3.new(1.4, 4.8, 8.6), center + Vector3.new(0, 3.8, 0)), 52, 8.5
	elseif shot == "CloseGaze" then
		return CFrame.lookAt(center + Vector3.new(0.45, 4.72, 5.1), center + Vector3.new(0, 4.35, 0.6)), 42, 4.6
	elseif shot == "WhisperMacro" then
		return CFrame.lookAt(center + Vector3.new(0.22, 4.78, 3.85), center + Vector3.new(0, 4.48, 1.1)), 37, 3.1
	elseif shot == "SkylinePair" then
		return CFrame.lookAt(center + Vector3.new(-0.85, 4.72, 4.85), center + Vector3.new(0, 4.42, 0.8)), 43, 4.2
	end
	-- MediumFocus default
	return CFrame.lookAt(center + Vector3.new(0.75, 4.72, 6.4), center + Vector3.new(0, 4.18, 0.2)), 46, 6.2
end

function ActorAndCameraDirector.stageScene(
	route: CharacterRoute,
	setId: SetId,
	shot: CameraShot,
	stepCloserLevel: number,
	mood: MoodId,
	instant: boolean?
)
	activeSetId = setId
	activeShot = shot
	activeStepCloser = stepCloserLevel
	activeMood = mood

	local center = findSetCenter(setId)
	actorBasePos = center
	targetActorZOffset = math.clamp(stepCloserLevel, 0, 2) * 0.68

	if activeRouteId ~= route.Id or not activeActorModel then
		activeRouteId = route.Id
		currentActorZOffset = targetActorZOffset
		spawnStylizedActor(route)
	else
		applyMoodToFace(mood)
	end

	local nextCamCF, nextFOV, focusDist = computeShotFraming(center, shot)
	if instant then
		baseCamCFrame = nextCamCF
		baseCamFOV = nextFOV
	else
		-- Smoothly tween helper NumberValues or interpolate baseCamCFrame
		local startCF = baseCamCFrame
		local startFOV = baseCamFOV
		task.spawn(function()
			local elapsed = 0
			local dur = 0.75
			while elapsed < dur do
				local dt = RunService.RenderStepped:Wait()
				elapsed += dt
				local alpha = TweenService:GetValue(math.min(1, elapsed / dur), Enum.EasingStyle.Quart, Enum.EasingDirection.Out)
				baseCamCFrame = startCF:Lerp(nextCamCF, alpha)
				baseCamFOV = startFOV + (nextFOV - startFOV) * alpha
			end
			baseCamCFrame = nextCamCF
			baseCamFOV = nextFOV
		end)
	end

	local dof = Lighting:FindFirstChild("VelvetBokehDOF")
	if dof and dof:IsA("DepthOfFieldEffect") then
		TweenService:Create(
			dof,
			TweenInfo.new(0.65, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
			{ FocusDistance = focusDist }
		):Play()
	end
end

function ActorAndCameraDirector.setMood(mood: MoodId)
	activeMood = mood
	applyMoodToFace(mood)
end

function ActorAndCameraDirector.pulsePassionMoment()
	targetActorZOffset = math.min(1.65, targetActorZOffset + 0.36)
	applyMoodToFace("FlushedBreathless")
	if heartEmitter then
		heartEmitter:Emit(14)
	end
end

function ActorAndCameraDirector.init()
	RunService.RenderStepped:Connect(function(dt)
		local cam = workspace.CurrentCamera
		if cam then
			cam.CameraType = Enum.CameraType.Scriptable
			local t = os.clock()
			-- Subtle handheld cinema breathing sway
			local swayX = math.sin(t * 0.85) * 0.045
			local swayY = math.cos(t * 1.15) * 0.032
			cam.CFrame = baseCamCFrame * CFrame.new(swayX, swayY, 0)
			cam.FieldOfView = baseCamFOV
		end

		-- Smoothly glide actor closer & apply lifelike breathing + gentle head sway toward camera!
		currentActorZOffset += (targetActorZOffset - currentActorZOffset) * math.min(1, dt * 5.5)
		local t = os.clock()
		local breathY = math.sin(t * 2.1) * 0.035
		local swayYaw = math.sin(t * 0.9) * math.rad(2.4)
		local actorWorldPos = actorBasePos + Vector3.new(0, breathY, currentActorZOffset)
		local lookTarget = Vector3.new(baseCamCFrame.Position.X, actorWorldPos.Y, baseCamCFrame.Position.Z)
		local rootCF = CFrame.lookAt(actorWorldPos, lookTarget) * CFrame.Angles(0, swayYaw, 0)

		for _, entry in ipairs(actorPartsOffset) do
			if entry.Part.Parent then
				entry.Part.CFrame = rootCF * entry.LocalCF
			end
		end
	end)
end

return ActorAndCameraDirector
