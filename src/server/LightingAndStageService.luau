--!strict
--[[
	LightingAndStageService.luau
	Constructs the velvet midnight lighting + bokeh DepthOfField and the 6 atmospheric
	3D Romantic Cinema Sets for "شەوی مەخمەلی: ڤێلای قەدەغەکراو • Velvet Midnight":
	  0. InfinityPool      (X = -140, Y = 120, Z = 0)  -- Opening Poolside Party & Submerged Tease
	  1. PenthouseBalcony  (X = 0,    Y = 120, Z = 0)  -- Midnight Rain & Strawberries
	  2. CrimsonLounge     (X = 140,  Y = 120, Z = 0)  -- Truth or Dare & Candlelit Lounge
	  3. SecretLibrary     (X = 280,  Y = 120, Z = 0)  -- Private Dressing Alcove / Fireside Library
	  4. MoonlitRooftop    (X = 420,  Y = 120, Z = 0)  -- Starlit Rose Pergola & Dawn Horizon
	  5. VelvetBedroom     (X = 560,  Y = 120, Z = 0)  -- Royal Silk Canopy Suite (2:00 AM Rule-Break)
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
		{ Pos = Vector3.new(0, 0, 0), H = 1.05 },
		{ Pos = Vector3.new(0.42, 0, 0.24), H = 0.74 },
		{ Pos = Vector3.new(-0.38, 0, 0.18), H = 0.58 },
	}
	for idx, c in ipairs(offsets) do
		makePart({
			Name = "Candle_" .. idx,
			Size = Vector3.new(0.26, c.H, 0.26),
			CFrame = CFrame.new(basePos + c.Pos + Vector3.new(0, c.H * 0.5, 0)),
			Color = Color3.fromRGB(246, 234, 218),
			Material = Enum.Material.SmoothPlastic,
			Parent = parent,
		})
		local flame = makePart({
			Name = "Flame_" .. idx,
			Size = Vector3.new(0.12, 0.2, 0.12),
			CFrame = CFrame.new(basePos + c.Pos + Vector3.new(0, c.H + 0.12, 0)),
			Color = Color3.fromRGB(242, 178, 92),
			Material = Enum.Material.Foil,
			Shape = Enum.PartType.Ball,
			Parent = parent,
		})
		if idx == 1 then
			addWarmLight(flame, Color3.fromRGB(255, 188, 118), 0.95, 16)
		end
	end
end

local function createSetFolder(root: Instance, name: string, center: Vector3): Model
	local model = Instance.new("Model")
	model.Name = name
	model.Parent = root

	makePart({
		Name = "StageOrigin",
		Size = Vector3.new(1, 1, 1),
		CFrame = CFrame.new(center),
		Color = Color3.fromRGB(255, 255, 255),
		Transparency = 1,
		Parent = model,
	})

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

	return model
end

-- 0. INFINITY POOL TERRACE (Villa Arrival & Midnight Pool Temptation)
local function buildInfinityPool(root: Instance, center: Vector3)
	local setModel = createSetFolder(root, "InfinityPool", center)

	-- Warm travertine marble deck where actor stands at poolside edge
	makePart({
		Name = "PoolDeck",
		Size = Vector3.new(36, 1.2, 14),
		CFrame = CFrame.new(center + Vector3.new(0, -0.6, 4.5)),
		Color = Color3.fromRGB(44, 34, 42),
		Material = Enum.Material.Marble,
		Parent = setModel,
	})
	makePart({
		Name = "GoldCopingEdge",
		Size = Vector3.new(34, 0.14, 0.45),
		CFrame = CFrame.new(center + Vector3.new(0, 0.04, -2.3)),
		Color = Color3.fromRGB(208, 166, 102),
		Material = Enum.Material.Foil,
		Parent = setModel,
	})

	-- Shimmering turquoise-sapphire infinity pool water behind actor (-Z)
	local water = makePart({
		Name = "InfinityWater",
		Size = Vector3.new(34, 0.9, 16),
		CFrame = CFrame.new(center + Vector3.new(0, -0.42, -10.4)),
		Color = Color3.fromRGB(28, 138, 168),
		Material = Enum.Material.Glass,
		Transparency = 0.25,
		Parent = setModel,
	})
	addWarmLight(water, Color3.fromRGB(64, 196, 224), 0.95, 22)

	makePart({
		Name = "PoolBasinFloor",
		Size = Vector3.new(34, 0.6, 16.4),
		CFrame = CFrame.new(center + Vector3.new(0, -1.2, -10.4)),
		Color = Color3.fromRGB(16, 56, 78),
		Material = Enum.Material.Slate,
		Parent = setModel,
	})

	-- Luxury Cabana Arch & Sheer Drapes flanking the pool
	for _, side in ipairs({ -1, 1 }) do
		makePart({
			Name = "CabanaPost_" .. side,
			Size = Vector3.new(0.9, 10.5, 0.9),
			CFrame = CFrame.new(center + Vector3.new(side * 7.8, 5.2, -2.2)),
			Color = Color3.fromRGB(52, 34, 40),
			Material = Enum.Material.Wood,
			Parent = setModel,
		})
		makePart({
			Name = "SheerCurtain_" .. side,
			Size = Vector3.new(2.2, 9.6, 0.35),
			CFrame = CFrame.new(center + Vector3.new(side * 6.6, 4.8, -2.1)),
			Color = Color3.fromRGB(238, 214, 224),
			Material = Enum.Material.Fabric,
			Transparency = 0.32,
			Parent = setModel,
		})
		buildCandleCluster(setModel, center + Vector3.new(side * 4.6, 0.08, -2.1))
	end
	makePart({
		Name = "CabanaTopBeam",
		Size = Vector3.new(17.5, 0.55, 0.9),
		CFrame = CFrame.new(center + Vector3.new(0, 10.5, -2.2)),
		Color = Color3.fromRGB(52, 34, 40),
		Material = Enum.Material.Wood,
		Parent = setModel,
	})

	-- Soft rising warm pool mist / fireflies
	local mistPart = makePart({
		Name = "PoolMist",
		Size = Vector3.new(22, 0.4, 10),
		CFrame = CFrame.new(center + Vector3.new(0, 0.2, -6.5)),
		Color = Color3.new(1, 1, 1),
		Transparency = 1,
		Parent = setModel,
	})
	local fireflies = Instance.new("ParticleEmitter")
	fireflies.Texture = "rbxassetid://241685484"
	fireflies.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(118, 226, 246)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(252, 188, 128)),
	})
	fireflies.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.55),
		NumberSequenceKeypoint.new(0.5, 0.35),
		NumberSequenceKeypoint.new(1, 1),
	})
	fireflies.Size = NumberSequence.new(0.18)
	fireflies.Lifetime = NumberRange.new(3.5, 5.5)
	fireflies.Rate = 12
	fireflies.Speed = NumberRange.new(0.6, 1.3)
	fireflies.EmissionDirection = Enum.NormalId.Top
	fireflies.LightInfluence = 0.3
	fireflies.Brightness = 1.15
	fireflies.Parent = mistPart
end

-- 1. PENTHOUSE BALCONY (Midnight Rain & Skyline)
local function buildPenthouseBalcony(root: Instance, center: Vector3)
	local setModel = createSetFolder(root, "PenthouseBalcony", center)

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

	local towerSpecs = {
		{ X = -24, Z = -46, W = 9, H = 42 },
		{ X = -12, Z = -38, W = 7.5, H = 34 },
		{ X = 0, Z = -52, W = 10, H = 54 },
		{ X = 12, Z = -42, W = 8, H = 39 },
		{ X = 24, Z = -48, W = 9.5, H = 46 },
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
		for row = 1, 5 do
			for col = -1, 1 do
				makePart({
					Name = string.format("Win_%d_%d_%d", idx, row, col),
					Size = Vector3.new(0.75, 0.45, 0.1),
					CFrame = CFrame.new(center + Vector3.new(t.X + col * 2.1, -1 + row * 4.5, t.Z + 3.05)),
					Color = if (row + col + idx) % 2 == 0
						then Color3.fromRGB(232, 182, 112)
						else Color3.fromRGB(198, 112, 152),
					Material = Enum.Material.Foil,
					Parent = setModel,
				})
			end
		end
	end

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
	rain.Rate = 40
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
	makePart({
		Name = "PianoBody",
		Size = Vector3.new(5.2, 1.1, 4.4),
		CFrame = CFrame.new(center + Vector3.new(5.4, 2.8, -2.5)) * CFrame.Angles(0, math.rad(-24), 0),
		Color = Color3.fromRGB(16, 14, 20),
		Material = Enum.Material.SmoothPlastic,
		Parent = setModel,
	})
	buildCandleCluster(setModel, center + Vector3.new(4.8, 3.36, -2.4))
	buildCandleCluster(setModel, center + Vector3.new(-3.2, 0.1, -3.8))
end

-- 3. SECRET LIBRARY & DRESSING ALCOVE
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
	for shelf = 1, 4 do
		local y = shelf * 2.4
		makePart({
			Name = "ShelfPlank_" .. shelf,
			Size = Vector3.new(22, 0.22, 1.7),
			CFrame = CFrame.new(center + Vector3.new(0, y, -3.5)),
			Color = Color3.fromRGB(62, 34, 24),
			Material = Enum.Material.Wood,
			Parent = setModel,
		})
		for b = -8, 8 do
			local col = bookColors[((math.abs(b) + shelf) % #bookColors) + 1]
			makePart({
				Name = string.format("Book_%d_%d", shelf, b),
				Size = Vector3.new(0.82, 1.5, 0.95),
				CFrame = CFrame.new(center + Vector3.new(b * 1.05, y + 0.85, -3.45)),
				Color = col,
				Material = Enum.Material.SmoothPlastic,
				Parent = setModel,
			})
		end
	end

	local hearthGlow = makePart({
		Name = "HearthEmbers",
		Size = Vector3.new(0.8, 1.4, 2.8),
		CFrame = CFrame.new(center + Vector3.new(6.8, 1.1, -0.5)),
		Color = Color3.fromRGB(224, 112, 48),
		Material = Enum.Material.Foil,
		Parent = setModel,
	})
	addWarmLight(hearthGlow, Color3.fromRGB(255, 156, 86), 1.25, 20)
	buildCandleCluster(setModel, center + Vector3.new(-4.8, 2.52, -3.1))
end

-- 4. MOONLIT ROSE ROOFTOP GARDEN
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

	for _, side in ipairs({ -1, 1 }) do
		local hedge = makePart({
			Name = "RoseBush_" .. side,
			Size = Vector3.new(4.4, 3.2, 3.4),
			CFrame = CFrame.new(center + Vector3.new(side * 5.2, 1.6, -4.2)),
			Color = Color3.fromRGB(32, 64, 46),
			Material = Enum.Material.Grass,
			Parent = setModel,
		})
		for r = 1, 6 do
			makePart({
				Name = string.format("RoseBloom_%d_%d", side, r),
				Size = Vector3.new(0.55, 0.55, 0.55),
				CFrame = CFrame.new(hedge.Position + Vector3.new((r % 3 - 1) * 1.1, 0.9 + (r % 2) * 0.6, 1.1)),
				Color = if r % 2 == 0 then Color3.fromRGB(214, 32, 74) else Color3.fromRGB(246, 98, 138),
				Material = Enum.Material.SmoothPlastic,
				Shape = Enum.PartType.Ball,
				Parent = setModel,
			})
		end
	end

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
end

-- 5. ROYAL VELVET CANOPY BEDROOM SUITE (2:00 AM Forbidden Temptation)
local function buildVelvetBedroom(root: Instance, center: Vector3)
	local setModel = createSetFolder(root, "VelvetBedroom", center)

	makePart({
		Name = "SuiteFloor",
		Size = Vector3.new(32, 1.2, 26),
		CFrame = CFrame.new(center + Vector3.new(0, -0.6, 2)),
		Color = Color3.fromRGB(32, 14, 24),
		Material = Enum.Material.WoodPlanks,
		Parent = setModel,
	})
	makePart({
		Name = "PlushSilkCarpet",
		Size = Vector3.new(18, 0.1, 14),
		CFrame = CFrame.new(center + Vector3.new(0, 0.05, -0.5)),
		Color = Color3.fromRGB(88, 16, 42),
		Material = Enum.Material.Fabric,
		Parent = setModel,
	})

	-- King-sized Four-Poster Canopy Bed behind actor (-Z = -3.8)
	makePart({
		Name = "BedFrameBase",
		Size = Vector3.new(8.8, 1.1, 6.8),
		CFrame = CFrame.new(center + Vector3.new(0, 0.55, -4.4)),
		Color = Color3.fromRGB(44, 22, 32),
		Material = Enum.Material.Wood,
		Parent = setModel,
	})
	makePart({
		Name = "SilkMattress",
		Size = Vector3.new(8.2, 0.85, 6.4),
		CFrame = CFrame.new(center + Vector3.new(0, 1.45, -4.4)),
		Color = Color3.fromRGB(154, 22, 58),
		Material = Enum.Material.Fabric,
		Parent = setModel,
	})
	makePart({
		Name = "TuftedHeadboard",
		Size = Vector3.new(8.8, 5.2, 0.65),
		CFrame = CFrame.new(center + Vector3.new(0, 3.2, -7.5)),
		Color = Color3.fromRGB(118, 16, 46),
		Material = Enum.Material.Fabric,
		Parent = setModel,
	})

	-- Silk pillows & scattered rose petals
	for _, px in ipairs({ -2.1, 2.1 }) do
		makePart({
			Name = "SilkPillow_" .. px,
			Size = Vector3.new(2.8, 0.65, 1.4),
			CFrame = CFrame.new(center + Vector3.new(px, 2.1, -6.5)) * CFrame.Angles(math.rad(18), 0, 0),
			Color = Color3.fromRGB(244, 218, 228),
			Material = Enum.Material.Fabric,
			Parent = setModel,
		})
	end

	-- Four Golden Canopy Posts & Draped Burgundy Silk Curtains
	for _, px in ipairs({ -4.2, 4.2 }) do
		for _, pz in ipairs({ -7.5, -1.3 }) do
			makePart({
				Name = string.format("CanopyPost_%d_%d", px, pz),
				Size = Vector3.new(0.32, 9.2, 0.32),
				CFrame = CFrame.new(center + Vector3.new(px, 4.6, pz)),
				Color = Color3.fromRGB(206, 164, 98),
				Material = Enum.Material.Metal,
				Parent = setModel,
			})
		end
		makePart({
			Name = "SideSheerDrape_" .. px,
			Size = Vector3.new(0.25, 8.2, 2.4),
			CFrame = CFrame.new(center + Vector3.new(px, 4.4, -6.2)),
			Color = Color3.fromRGB(186, 28, 72),
			Material = Enum.Material.Fabric,
			Transparency = 0.28,
			Parent = setModel,
		})
	end

	-- Nightstands & warm rose-amber bedside lamps
	for _, side in ipairs({ -1, 1 }) do
		makePart({
			Name = "Nightstand_" .. side,
			Size = Vector3.new(2.1, 2.1, 1.8),
			CFrame = CFrame.new(center + Vector3.new(side * 6.2, 1.05, -6.4)),
			Color = Color3.fromRGB(38, 20, 30),
			Material = Enum.Material.Wood,
			Parent = setModel,
		})
		buildCandleCluster(setModel, center + Vector3.new(side * 6.2, 2.12, -6.4))
	end
end

function LightingAndStageService.init()
	for _, child in ipairs(Lighting:GetChildren()) do
		if child:IsA("PostEffect") or child:IsA("Sky") or child:IsA("Atmosphere") then
			child:Destroy()
		end
	end

	Lighting.ClockTime = 20.4
	Lighting.Brightness = 1.15
	Lighting.ExposureCompensation = -0.08
	Lighting.Ambient = Color3.fromRGB(54, 32, 48)
	Lighting.OutdoorAmbient = Color3.fromRGB(60, 38, 56)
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
	cc.Saturation = 0.12
	cc.TintColor = Color3.fromRGB(255, 238, 244)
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

	buildInfinityPool(setsRoot, Vector3.new(-140, 120, 0))
	buildPenthouseBalcony(setsRoot, Vector3.new(0, 120, 0))
	buildCrimsonLounge(setsRoot, Vector3.new(140, 120, 0))
	buildSecretLibrary(setsRoot, Vector3.new(280, 120, 0))
	buildMoonlitRooftop(setsRoot, Vector3.new(420, 120, 0))
	buildVelvetBedroom(setsRoot, Vector3.new(560, 120, 0))
end

return LightingAndStageService
