--!strict
--[[
	LightingAndStageService.luau
	Constructs the velvet midnight lighting + bokeh DepthOfField and the 4 atmospheric
	3D Romantic Cinema Sets:
	  1. PenthouseBalcony  (X = 0,   Y = 120, Z = 0)
	  2. CrimsonLounge     (X = 140, Y = 120, Z = 0)
	  3. SecretLibrary     (X = 280, Y = 120, Z = 0)
	  4. MoonlitRooftop    (X = 420, Y = 120, Z = 0)
	Each set exposes an invisible `StageOrigin` Part facing -Z (actor stands at StageOrigin,
	facing +Z toward the cinema camera!).
]]

local Lighting = game:GetService("Lighting")

local LightingAndStageService = {}

local function makePart(props: {
	Name: string,
	Size: Vector3,
	CFrame: CFrame,
	Color: Color3,
	Material: Enum.Material?,
	Transparency: number?,
	Shape: Enum.PartType?,
	Parent: Instance,
}): Part
	local p = Instance.new("Part")
	p.Name = props.Name
	p.Anchored = true
	p.CanCollide = false
	p.CastShadow = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Size = props.Size
	p.CFrame = props.CFrame
	p.Color = props.Color
	p.Material = props.Material or Enum.Material.SmoothPlastic
	p.Transparency = props.Transparency or 0
	if props.Shape then
		p.Shape = props.Shape
	end
	p.Parent = props.Parent
	return p
end

local function addWarmLight(parent: Instance, color: Color3, brightness: number, range: number)
	local pl = Instance.new("PointLight")
	pl.Color = color
	pl.Brightness = brightness
	pl.Range = range
	pl.Shadows = true
	pl.Parent = parent
end

local function buildCandleCluster(parent: Instance, basePos: Vector3)
	local offsets = {
		{ Pos = Vector3.new(0, 0, 0), H = 1.1 },
		{ Pos = Vector3.new(0.45, 0, 0.25), H = 0.78 },
		{ Pos = Vector3.new(-0.4, 0, 0.2), H = 0.62 },
	}
	for idx, c in ipairs(offsets) do
		local body = makePart({
			Name = "Candle_" .. idx,
			Size = Vector3.new(0.28, c.H, 0.28),
			CFrame = CFrame.new(basePos + c.Pos + Vector3.new(0, c.H * 0.5, 0)),
			Color = Color3.fromRGB(246, 234, 218),
			Material = Enum.Material.SmoothPlastic,
			Shape = Enum.PartType.Cylinder,
			Parent = parent,
		})
		body.Orientation = Vector3.new(0, 0, 90)
		-- Cylinder X axis is length when rotated 90 Z, so adjust size cleanly using regular block cylinder look:
		body.Shape = Enum.PartType.Block
		body.Orientation = Vector3.new(0, 0, 0)
		local corner = makePart({
			Name = "Flame_" .. idx,
			Size = Vector3.new(0.12, 0.2, 0.12),
			CFrame = CFrame.new(basePos + c.Pos + Vector3.new(0, c.H + 0.12, 0)),
			Color = Color3.fromRGB(242, 178, 92),
			Material = Enum.Material.Foil,
			Shape = Enum.PartType.Ball,
			Parent = parent,
		})
		if idx == 1 then
			addWarmLight(corner, Color3.fromRGB(255, 188, 118), 0.95, 16)
		end
	end
end

local function createSetFolder(root: Instance, name: string, center: Vector3): (Model, Part)
	local model = Instance.new("Model")
	model.Name = name
	model.Parent = root

	local origin = makePart({
		Name = "StageOrigin",
		Size = Vector3.new(1, 1, 1),
		CFrame = CFrame.new(center),
		Color = Color3.fromRGB(255, 255, 255),
		Transparency = 1,
		Parent = model,
	})

	-- Key & rim cinema lights around the actor so their face/outfit looks sculpted & warm without glare
	local keyAnchor = makePart({
		Name = "KeyLightAnchor",
		Size = Vector3.new(0.5, 0.5, 0.5),
		CFrame = CFrame.new(center + Vector3.new(2.8, 5.2, 5.5)),
		Color = Color3.new(1, 1, 1),
		Transparency = 1,
		Parent = model,
	})
	addWarmLight(keyAnchor, Color3.fromRGB(255, 216, 198), 1.15, 22)

	local rimAnchor = makePart({
		Name = "RimLightAnchor",
		Size = Vector3.new(0.5, 0.5, 0.5),
		CFrame = CFrame.new(center + Vector3.new(-3.2, 5.5, -3.5)),
		Color = Color3.new(1, 1, 1),
		Transparency = 1,
		Parent = model,
	})
	addWarmLight(rimAnchor, Color3.fromRGB(232, 112, 168), 0.85, 18)

	return model, origin
end

-- 1. PENTHOUSE BALCONY (Midnight Rain & City Skyline)
local function buildPenthouseBalcony(root: Instance, center: Vector3)
	local setModel = createSetFolder(root, "PenthouseBalcony", center)

	-- Dark marble terrace floor + gold inlay border
	makePart({
		Name = "MarbleFloor",
		Size = Vector3.new(34, 1.2, 26),
		CFrame = CFrame.new(center + Vector3.new(0, -0.6, 2)),
		Color = Color3.fromRGB(24, 18, 28),
		Material = Enum.Material.Marble,
		Parent = setModel,
	})
	makePart({
		Name = "GoldTrim",
		Size = Vector3.new(30, 0.08, 0.25),
		CFrame = CFrame.new(center + Vector3.new(0, 0.02, -3.6)),
		Color = Color3.fromRGB(196, 154, 92),
		Material = Enum.Material.Foil,
		Parent = setModel,
	})

	-- Glass & wrought-iron balcony railing behind actor (-Z)
	makePart({
		Name = "BalconyGlass",
		Size = Vector3.new(30, 3.6, 0.18),
		CFrame = CFrame.new(center + Vector3.new(0, 1.8, -4.2)),
		Color = Color3.fromRGB(78, 92, 128),
		Material = Enum.Material.Glass,
		Transparency = 0.58,
		Parent = setModel,
	})
	makePart({
		Name = "BalconyTopRail",
		Size = Vector3.new(31, 0.22, 0.36),
		CFrame = CFrame.new(center + Vector3.new(0, 3.65, -4.2)),
		Color = Color3.fromRGB(186, 146, 88),
		Material = Enum.Material.Metal,
		Parent = setModel,
	})

	-- Side luxury columns & warm sconces
	for _, side in ipairs({ -1, 1 }) do
		makePart({
			Name = "Pillar_" .. side,
			Size = Vector3.new(2.2, 14, 2.2),
			CFrame = CFrame.new(center + Vector3.new(side * 11, 7, -3.8)),
			Color = Color3.fromRGB(32, 22, 34),
			Material = Enum.Material.Slate,
			Parent = setModel,
		})
		buildCandleCluster(setModel, center + Vector3.new(side * 5.2, 3.7, -4.15))
	end

	-- Bistro table with crimson rose & goblets to the side
	makePart({
		Name = "BistroTop",
		Size = Vector3.new(2.6, 0.16, 2.6),
		CFrame = CFrame.new(center + Vector3.new(-3.8, 2.9, -1.2)),
		Color = Color3.fromRGB(34, 20, 30),
		Material = Enum.Material.Marble,
		Parent = setModel,
	})
	makePart({
		Name = "BistroLeg",
		Size = Vector3.new(0.28, 2.9, 0.28),
		CFrame = CFrame.new(center + Vector3.new(-3.8, 1.45, -1.2)),
		Color = Color3.fromRGB(178, 138, 82),
		Material = Enum.Material.Metal,
		Parent = setModel,
	})
	buildCandleCluster(setModel, center + Vector3.new(-3.8, 2.98, -1.2))

	-- Distant bokeh city skyline silhouettes behind the balcony (-Z)
	local towerSpecs = {
		{ X = -26, Z = -46, W = 9, H = 42 },
		{ X = -14, Z = -38, W = 7.5, H = 34 },
		{ X = -3, Z = -52, W = 10, H = 54 },
		{ X = 9, Z = -42, W = 8, H = 39 },
		{ X = 22, Z = -48, W = 9.5, H = 46 },
	}
	for idx, t in ipairs(towerSpecs) do
		makePart({
			Name = "Skyscraper_" .. idx,
			Size = Vector3.new(t.W, t.H, 6),
			CFrame = CFrame.new(center + Vector3.new(t.X, t.H * 0.35 - 8, t.Z)),
			Color = Color3.fromRGB(16, 14, 26),
			Material = Enum.Material.SmoothPlastic,
			Parent = setModel,
		})
		-- Soft warm distant window dots (Foil, NOT Neon, so bokeh blurs softly with zero glare!)
		for row = 1, 6 do
			for col = -1, 1 do
				makePart({
					Name = string.format("Win_%d_%d_%d", idx, row, col),
					Size = Vector3.new(0.75, 0.45, 0.1),
					CFrame = CFrame.new(
						center + Vector3.new(t.X + col * 2.1, -2 + row * 4.2, t.Z + 3.05)
					),
					Color = if (row + col + idx) % 2 == 0
						then Color3.fromRGB(232, 182, 112)
						else Color3.fromRGB(198, 112, 152),
					Material = Enum.Material.Foil,
					Parent = setModel,
				})
			end
		end
	end

	-- Gentle midnight rain emitter beyond the railing
	local rainEmitterPart = makePart({
		Name = "RainCanopy",
		Size = Vector3.new(28, 0.5, 8),
		CFrame = CFrame.new(center + Vector3.new(0, 13, -7)),
		Color = Color3.new(1, 1, 1),
		Transparency = 1,
		Parent = setModel,
	})
	local rain = Instance.new("ParticleEmitter")
	rain.Texture = "rbxassetid://241685484"
	rain.Color = ColorSequence.new(Color3.fromRGB(175, 198, 235))
	rain.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.82),
		NumberSequenceKeypoint.new(0.5, 0.62),
		NumberSequenceKeypoint.new(1, 1),
	})
	rain.Size = NumberSequence.new(0.16)
	rain.Lifetime = NumberRange.new(0.9, 1.2)
	rain.Rate = 42
	rain.Speed = NumberRange.new(22, 28)
	rain.EmissionDirection = Enum.NormalId.Bottom
	rain.LightInfluence = 0.6
	rain.Parent = rainEmitterPart
end

-- 2. CRIMSON CANDLELIT PIANO LOUNGE
local function buildCrimsonLounge(root: Instance, center: Vector3)
	local setModel = createSetFolder(root, "CrimsonLounge", center)

	makePart({
		Name = "LoungeFloor",
		Size = Vector3.new(32, 1.2, 26),
		CFrame = CFrame.new(center + Vector3.new(0, -0.6, 2)),
		Color = Color3.fromRGB(36, 16, 24),
		Material = Enum.Material.WoodPlanks,
		Parent = setModel,
	})
	makePart({
		Name = "VelvetRug",
		Size = Vector3.new(16, 0.08, 12),
		CFrame = CFrame.new(center + Vector3.new(0, 0.04, 1)),
		Color = Color3.fromRGB(112, 18, 44),
		Material = Enum.Material.Fabric,
		Parent = setModel,
	})

	-- Back wall & lush crimson velvet curtains
	makePart({
		Name = "BackWall",
		Size = Vector3.new(32, 15, 1),
		CFrame = CFrame.new(center + Vector3.new(0, 7.2, -6.5)),
		Color = Color3.fromRGB(24, 12, 20),
		Material = Enum.Material.SmoothPlastic,
		Parent = setModel,
	})
	for i = -5, 5 do
		if math.abs(i) >= 2 then
			makePart({
				Name = "Drape_" .. i,
				Size = Vector3.new(1.6, 13.5, 0.7),
				CFrame = CFrame.new(center + Vector3.new(i * 2.1, 6.7, -5.8)),
				Color = Color3.fromRGB(128, 18, 48),
				Material = Enum.Material.Fabric,
				Parent = setModel,
			})
		end
	end

	-- Arched golden mirror/window frame behind actor
	makePart({
		Name = "GoldBackdropPanel",
		Size = Vector3.new(6.8, 10.5, 0.25),
		CFrame = CFrame.new(center + Vector3.new(0, 5.5, -5.9)),
		Color = Color3.fromRGB(48, 22, 36),
		Material = Enum.Material.Marble,
		Parent = setModel,
	})
	makePart({
		Name = "GoldFrameLeft",
		Size = Vector3.new(0.24, 10.6, 0.35),
		CFrame = CFrame.new(center + Vector3.new(-3.4, 5.5, -5.8)),
		Color = Color3.fromRGB(204, 162, 96),
		Material = Enum.Material.Foil,
		Parent = setModel,
	})
	makePart({
		Name = "GoldFrameRight",
		Size = Vector3.new(0.24, 10.6, 0.35),
		CFrame = CFrame.new(center + Vector3.new(3.4, 5.5, -5.8)),
		Color = Color3.fromRGB(204, 162, 96),
		Material = Enum.Material.Foil,
		Parent = setModel,
	})

	-- Burgundy Velvet Sofa & Grand Piano silhouette
	makePart({
		Name = "SofaSeat",
		Size = Vector3.new(7.5, 1.3, 2.8),
		CFrame = CFrame.new(center + Vector3.new(-4.6, 0.65, -2.6)) * CFrame.Angles(0, math.rad(18), 0),
		Color = Color3.fromRGB(136, 22, 54),
		Material = Enum.Material.Fabric,
		Parent = setModel,
	})
	makePart({
		Name = "SofaBack",
		Size = Vector3.new(7.5, 2.8, 0.7),
		CFrame = CFrame.new(center + Vector3.new(-4.9, 1.8, -3.7)) * CFrame.Angles(0, math.rad(18), 0),
		Color = Color3.fromRGB(116, 18, 46),
		Material = Enum.Material.Fabric,
		Parent = setModel,
	})

	-- Sleek Grand Piano to the right
	makePart({
		Name = "PianoBody",
		Size = Vector3.new(5.2, 1.1, 4.4),
		CFrame = CFrame.new(center + Vector3.new(5.4, 2.8, -2.5)) * CFrame.Angles(0, math.rad(-24), 0),
		Color = Color3.fromRGB(16, 14, 20),
		Material = Enum.Material.SmoothPlastic,
		Parent = setModel,
	})
	makePart({
		Name = "PianoKeys",
		Size = Vector3.new(3.8, 0.18, 0.65),
		CFrame = CFrame.new(center + Vector3.new(4.6, 2.65, -0.7)) * CFrame.Angles(0, math.rad(-24), 0),
		Color = Color3.fromRGB(244, 238, 228),
		Material = Enum.Material.SmoothPlastic,
		Parent = setModel,
	})

	buildCandleCluster(setModel, center + Vector3.new(4.8, 3.36, -2.4))
	buildCandleCluster(setModel, center + Vector3.new(-3.2, 0.1, -3.8))
end

-- 3. SECRET MIDNIGHT LIBRARY (Mahogany Bookcases & Warm Hearth)
local function buildSecretLibrary(root: Instance, center: Vector3)
	local setModel = createSetFolder(root, "SecretLibrary", center)

	makePart({
		Name = "LibraryFloor",
		Size = Vector3.new(30, 1.2, 24),
		CFrame = CFrame.new(center + Vector3.new(0, -0.6, 2)),
		Color = Color3.fromRGB(44, 26, 20),
		Material = Enum.Material.WoodPlanks,
		Parent = setModel,
	})

	-- Tall mahogany bookshelves directly behind actor (-Z = -3.4) for intimate "backed against the shelf" framing
	makePart({
		Name = "BookcaseWall",
		Size = Vector3.new(26, 14, 1.4),
		CFrame = CFrame.new(center + Vector3.new(0, 7, -4.2)),
		Color = Color3.fromRGB(46, 24, 18),
		Material = Enum.Material.Wood,
		Parent = setModel,
	})

	local bookColors = {
		Color3.fromRGB(138, 28, 46),
		Color3.fromRGB(32, 54, 92),
		Color3.fromRGB(168, 122, 58),
		Color3.fromRGB(42, 78, 58),
		Color3.fromRGB(92, 34, 68),
	}
	for shelf = 1, 5 do
		local y = shelf * 2.2
		makePart({
			Name = "ShelfPlank_" .. shelf,
			Size = Vector3.new(24, 0.22, 1.7),
			CFrame = CFrame.new(center + Vector3.new(0, y, -3.5)),
			Color = Color3.fromRGB(62, 34, 24),
			Material = Enum.Material.Wood,
			Parent = setModel,
		})
		for b = -10, 10 do
			local col = bookColors[((math.abs(b) + shelf) % #bookColors) + 1]
			makePart({
				Name = string.format("Book_%d_%d", shelf, b),
				Size = Vector3.new(0.75, 1.45 + ((b % 3) * 0.14), 0.95),
				CFrame = CFrame.new(center + Vector3.new(b * 0.92, y + 0.85, -3.45)),
				Color = col,
				Material = Enum.Material.SmoothPlastic,
				Parent = setModel,
			})
		end
	end

	-- Warm stone hearth on the right casting amber glow
	makePart({
		Name = "FireplaceMantel",
		Size = Vector3.new(1.8, 5.2, 6.4),
		CFrame = CFrame.new(center + Vector3.new(7.5, 2.6, -0.5)),
		Color = Color3.fromRGB(54, 42, 46),
		Material = Enum.Material.Slate,
		Parent = setModel,
	})
	local hearthGlow = makePart({
		Name = "HearthEmbers",
		Size = Vector3.new(0.8, 1.4, 2.8),
		CFrame = CFrame.new(center + Vector3.new(6.8, 1.1, -0.5)),
		Color = Color3.fromRGB(224, 112, 48),
		Material = Enum.Material.Foil,
		Parent = setModel,
	})
	addWarmLight(hearthGlow, Color3.fromRGB(255, 156, 86), 1.25, 20)
	buildCandleCluster(setModel, center + Vector3.new(-4.8, 2.35, -3.1))
end

-- 4. MOONLIT ROSE ROOFTOP GARDEN (Climax & Romantic Endings)
local function buildMoonlitRooftop(root: Instance, center: Vector3)
	local setModel = createSetFolder(root, "MoonlitRooftop", center)

	makePart({
		Name = "GardenMarble",
		Size = Vector3.new(34, 1.2, 28),
		CFrame = CFrame.new(center + Vector3.new(0, -0.6, 2)),
		Color = Color3.fromRGB(36, 28, 38),
		Material = Enum.Material.Marble,
		Parent = setModel,
	})

	-- White marble pergola columns & overhead beams
	for _, x in ipairs({ -6.5, 6.5 }) do
		for _, z in ipairs({ -4.5, 3.5 }) do
			makePart({
				Name = string.format("PergolaCol_%d_%d", x, z),
				Size = Vector3.new(1.1, 10.5, 1.1),
				CFrame = CFrame.new(center + Vector3.new(x, 5.25, z)),
				Color = Color3.fromRGB(228, 218, 224),
				Material = Enum.Material.Marble,
				Parent = setModel,
			})
		end
	end
	for b = -4, 3, 2 do
		makePart({
			Name = "PergolaBeam_" .. b,
			Size = Vector3.new(15, 0.45, 0.55),
			CFrame = CFrame.new(center + Vector3.new(0, 10.6, b)),
			Color = Color3.fromRGB(228, 218, 224),
			Material = Enum.Material.Marble,
			Parent = setModel,
		})
	end

	-- Lush crimson rose hedges flanking the romantic archway
	for _, side in ipairs({ -1, 1 }) do
		local hedge = makePart({
			Name = "RoseBush_" .. side,
			Size = Vector3.new(4.4, 3.2, 3.4),
			CFrame = CFrame.new(center + Vector3.new(side * 5.2, 1.6, -4.2)),
			Color = Color3.fromRGB(32, 64, 46),
			Material = Enum.Material.Grass,
			Parent = setModel,
		})
		for r = 1, 8 do
			makePart({
				Name = string.format("RoseBloom_%d_%d", side, r),
				Size = Vector3.new(0.55, 0.55, 0.55),
				CFrame = CFrame.new(
					hedge.Position + Vector3.new((r % 3 - 1) * 1.1, 0.9 + (r % 2) * 0.6, 1.2 - (r % 3) * 0.5)
				),
				Color = if r % 2 == 0 then Color3.fromRGB(214, 32, 74) else Color3.fromRGB(246, 98, 138),
				Material = Enum.Material.SmoothPlastic,
				Shape = Enum.PartType.Ball,
				Parent = setModel,
			})
		end
	end

	-- Soft drifting crimson & blush rose petals overhead (low brightness, zero glare!)
	local petalCanopy = makePart({
		Name = "PetalCanopy",
		Size = Vector3.new(16, 0.5, 12),
		CFrame = CFrame.new(center + Vector3.new(0, 11.2, -0.5)),
		Color = Color3.new(1, 1, 1),
		Transparency = 1,
		Parent = setModel,
	})
	local petals = Instance.new("ParticleEmitter")
	petals.Texture = "rbxassetid://241685484"
	petals.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(238, 58, 104)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 152, 184)),
	})
	petals.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.35),
		NumberSequenceKeypoint.new(0.8, 0.45),
		NumberSequenceKeypoint.new(1, 1),
	})
	petals.Size = NumberSequence.new(0.24)
	petals.Lifetime = NumberRange.new(4.5, 6.5)
	petals.Rate = 14
	petals.Speed = NumberRange.new(1.4, 2.4)
	petals.RotSpeed = NumberRange.new(-65, 65)
	petals.SpreadAngle = Vector2.new(35, 35)
	petals.EmissionDirection = Enum.NormalId.Bottom
	petals.LightInfluence = 0.5
	petals.Parent = petalCanopy

	buildCandleCluster(setModel, center + Vector3.new(-3.4, 0.05, -2.8))
	buildCandleCluster(setModel, center + Vector3.new(3.4, 0.05, -2.8))
end

function LightingAndStageService.init()
	-- Clean existing post-processing effects
	for _, child in ipairs(Lighting:GetChildren()) do
		if
			child:IsA("PostEffect")
			or child:IsA("Sky")
			or child:IsA("Atmosphere")
		then
			child:Destroy()
		end
	end

	-- Calm, romantic starry midnight lighting with ZERO harsh glare
	Lighting.ClockTime = 20.4
	Lighting.Brightness = 1.15
	Lighting.ExposureCompensation = -0.08
	Lighting.Ambient = Color3.fromRGB(52, 32, 46)
	Lighting.OutdoorAmbient = Color3.fromRGB(58, 38, 56)
	Lighting.ColorShift_Top = Color3.fromRGB(255, 214, 228)
	Lighting.ColorShift_Bottom = Color3.fromRGB(36, 20, 34)
	Lighting.EnvironmentDiffuseScale = 0.42
	Lighting.EnvironmentSpecularScale = 0.34
	Lighting.GlobalShadows = true

	local sky = Instance.new("Sky")
	sky.StarCount = 3600
	sky.CelestialBodiesShown = true
	sky.MoonAngularSize = 14
	sky.Parent = Lighting

	local atmo = Instance.new("Atmosphere")
	atmo.Density = 0.28
	atmo.Offset = 0.1
	atmo.Color = Color3.fromRGB(48, 28, 48)
	atmo.Decay = Color3.fromRGB(28, 16, 32)
	atmo.Glare = 0
	atmo.Haze = 0.8
	atmo.Parent = Lighting

	local bloom = Instance.new("BloomEffect")
	bloom.Name = "VelvetSubtleBloom"
	bloom.Threshold = 2.4
	bloom.Intensity = 0.16
	bloom.Size = 14
	bloom.Parent = Lighting

	local cc = Instance.new("ColorCorrectionEffect")
	cc.Name = "VelvetColorGrade"
	cc.Brightness = 0.0
	cc.Contrast = 0.08
	cc.Saturation = 0.1
	cc.TintColor = Color3.fromRGB(255, 240, 245)
	cc.Parent = Lighting

	local dof = Instance.new("DepthOfFieldEffect")
	dof.Name = "VelvetBokehDOF"
	dof.FarIntensity = 0.52
	dof.FocusDistance = 7.5
	dof.InFocusRadius = 8.5
	dof.NearIntensity = 0.1
	dof.Parent = Lighting

	local existingSets = workspace:FindFirstChild("VelvetCinemaSets")
	if existingSets then
		existingSets:Destroy()
	end

	local setsRoot = Instance.new("Folder")
	setsRoot.Name = "VelvetCinemaSets"
	setsRoot.Parent = workspace

	buildPenthouseBalcony(setsRoot, Vector3.new(0, 120, 0))
	buildCrimsonLounge(setsRoot, Vector3.new(140, 120, 0))
	buildSecretLibrary(setsRoot, Vector3.new(280, 120, 0))
	buildMoonlitRooftop(setsRoot, Vector3.new(420, 120, 0))
end

return LightingAndStageService
