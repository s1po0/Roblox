--!strict
-- Procedurally generates the 4 playable 3D Arenas at (0, 0, 0) with:
-- - Exact AI Navigation Waypoints (center + left/right lane offsets, jump flags)
-- - Dynamic Hazards (Spinning Laser Beams, Oscillating Bridges, Fading Glass Tiles, Jump Pads)
-- - Collectible Floating Coin Orbs with server-validated pickup & VFX
-- - 6x6 Hyper Color-Block Royale Grid with synchronized color waves

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared:WaitForChild("GameConfig"))
local PureLogic = require(Shared:WaitForChild("PureLogic"))
local Remotes = require(Shared:WaitForChild("Remotes"))

local DataService = require(script.Parent:WaitForChild("DataService"))

local MapGeneratorService = {}

export type StageWaypoint = {
	Index: number,
	Position: Vector3,
	LeftLane: Vector3,
	RightLane: Vector3,
	RequiresJump: boolean,
	IsSummit: boolean,
}

export type ColorTileRecord = {
	Part: Part,
	GridX: number,
	GridZ: number,
	ColorId: string,
	Active: boolean,
}

export type BuiltArena = {
	MapDef: GameConfig.MapDef,
	Folder: Folder,
	SpawnCFrames: { CFrame },
	Waypoints: { StageWaypoint },
	ColorTiles: { ColorTileRecord },
	Cleanup: () -> (),
}

local currentArena: BuiltArena? = nil

local function createPart(parent: Instance, props: { [string]: any }): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	for k, v in pairs(props) do
		(p :: any)[k] = v
	end
	p.Parent = parent
	return p
end

local function spawnCoinOrb(
	parent: Instance,
	pos: Vector3,
	coinMult: number,
	onPlayerCoinCollected: ((Player) -> ())?
): Part
	local orb = createPart(parent, {
		Name = "SolarisCoinOrb",
		Shape = Enum.PartType.Ball,
		Size = Vector3.new(2.2, 2.2, 2.2),
		Position = pos,
		Color = Color3.fromRGB(255, 212, 48),
		Material = Enum.Material.Neon,
		CanCollide = false,
	})

	local collected = false
	orb.Touched:Connect(function(hit)
		if collected or not orb.Parent then
			return
		end
		local model = hit:FindFirstAncestorOfClass("Model")
		if not model or not model:FindFirstChildOfClass("Humanoid") then
			return
		end
		local plr = Players:GetPlayerFromCharacter(model)
		if plr then
			collected = true
			local amount = 12 * math.max(1, coinMult)
			DataService.addCoins(plr, amount, true)
			if onPlayerCoinCollected then
				onPlayerCoinCollected(plr)
			end
			Remotes.get().VFXEvent:FireAllClients("CoinBurst", CFrame.new(orb.Position))
			orb:Destroy()
		elseif model:GetAttribute("IsSolarisAgent") then
			collected = true
			Remotes.get().VFXEvent:FireAllClients("CoinBurst", CFrame.new(orb.Position))
			orb:Destroy()
		end
	end)

	return orb
end

local function attachJumpPad(parent: Instance, pos: Vector3, launchVelocityY: number, color: Color3)
	local pad = createPart(parent, {
		Name = "HyperJumpPad",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(0.8, 6.5, 6.5),
		CFrame = CFrame.new(pos) * CFrame.Angles(0, 0, math.rad(90)),
		Color = color,
		Material = Enum.Material.Neon,
	})

	local cooldownByModel: { [Model]: number } = {}
	pad.Touched:Connect(function(hit)
		local model = hit:FindFirstAncestorOfClass("Model")
		if not model then
			return
		end
		local root = model:FindFirstChild("HumanoidRootPart") :: BasePart?
		local hum = model:FindFirstChildOfClass("Humanoid")
		if not root or not hum or hum.Health <= 0 then
			return
		end
		local now = os.clock()
		if (cooldownByModel[model] or 0) > now then
			return
		end
		cooldownByModel[model] = now + 0.65

		local currentVel = root.AssemblyLinearVelocity
		root.AssemblyLinearVelocity = Vector3.new(currentVel.X, launchVelocityY, currentVel.Z)
		Remotes.get().VFXEvent:FireAllClients("JumpPadLaunch", CFrame.new(pos + Vector3.new(0, 0.6, 0)))
	end)
end

local function buildTowerArena(
	mapDef: GameConfig.MapDef,
	folder: Folder,
	coinMult: number,
	onPlayerCoinCollected: ((Player) -> ())?
): ({ CFrame }, { StageWaypoint }, () -> ())
	local spawns: { CFrame } = {}
	local waypoints: { StageWaypoint } = {}
	local spinners: { { Part: Part, Speed: number, Origin: CFrame } } = {}
	local movers: { { Part: Part, Origin: Vector3, Axis: Vector3, Speed: number, Phase: number } } = {}
	local coinOrbs: { { Part: Part, BaseY: number, Phase: number } } = {}

	local baseMat = if mapDef.Id == "volcano_temple"
		then Enum.Material.Basalt
		elseif mapDef.Id == "crystal_citadel" then Enum.Material.Glass
		else Enum.Material.SmoothPlastic

	local baseColor = if mapDef.Id == "volcano_temple"
		then Color3.fromRGB(42, 34, 34)
		elseif mapDef.Id == "crystal_citadel" then Color3.fromRGB(46, 36, 78)
		else Color3.fromRGB(24, 28, 46)

	-- Starting Island Plaza (Y = 8)
	createPart(folder, {
		Name = "ArenaStartBase",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(6, 56, 56),
		CFrame = CFrame.new(0, 5, 0) * CFrame.Angles(0, 0, math.rad(90)),
		Color = baseColor,
		Material = baseMat,
	})
	createPart(folder, {
		Name = "ArenaStartTrim",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(0.6, 57.2, 57.2),
		CFrame = CFrame.new(0, 7.72, 0) * CFrame.Angles(0, 0, math.rad(90)),
		Color = mapDef.AccentColor,
		Material = Enum.Material.Metal,
	})

	for i = 1, 12 do
		local ang = (i / 12) * math.pi * 2
		local spPos = Vector3.new(math.cos(ang) * 18, 11.5, math.sin(ang) * 18)
		table.insert(spawns, CFrame.lookAt(spPos, Vector3.new(0, 11.5, 0)))
	end

	-- Central Structural Spire Core for dramatic silhouette & depth perception
	createPart(folder, {
		Name = "CentralSpirePillar",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(mapDef.SummitHeight - 10, 14, 14),
		CFrame = CFrame.new(0, (mapDef.SummitHeight / 2) + 2, 0) * CFrame.Angles(0, 0, math.rad(90)),
		Color = Color3.fromRGB(18, 20, 34),
		Material = Enum.Material.SmoothPlastic,
	})
	for ringIdx = 1, 5 do
		local ry = ringIdx * 24
		createPart(folder, {
			Name = `CoreNeonRing_{ringIdx}`,
			Shape = Enum.PartType.Cylinder,
			Size = Vector3.new(0.8, 15.2, 15.2),
			CFrame = CFrame.new(0, ry, 0) * CFrame.Angles(0, 0, math.rad(90)),
			Color = if ringIdx % 2 == 0 then mapDef.SecondaryColor else mapDef.AccentColor,
			Material = Enum.Material.Neon,
		})
	end

	-- Spiral ascending platforms around the central spire (radius 25 -> 19, 24 steps up to SummitHeight!)
	local totalSteps = 24
	local startY = 12.5
	local heightPerStep = (mapDef.SummitHeight - startY - 6) / totalSteps
	local currentAngle = 0

	for step = 1, totalSteps do
		currentAngle += 0.44 -- ~10.8 studs chord distance at r=24.5 -> super fun, reliable jumps!
		local radius = PureLogic.lerp(25.5, 20.5, step / totalSteps)
		local py = startY + (step - 1) * heightPerStep
		local centerPos = Vector3.new(math.cos(currentAngle) * radius, py, math.sin(currentAngle) * radius)
		local tangent = Vector3.new(-math.sin(currentAngle), 0, math.cos(currentAngle)).Unit
		local radialOut = Vector3.new(math.cos(currentAngle), 0, math.sin(currentAngle)).Unit

		local isCheckpointLanding = (step % 6 == 0)
		local platSize = if isCheckpointLanding
			then Vector3.new(15, 2.0, 15)
			else Vector3.new(11.5, 1.5, 11.5)

		local platCF = CFrame.lookAt(centerPos, centerPos + tangent)
		local plat = createPart(folder, {
			Name = `TowerStep_{step}`,
			Size = platSize,
			CFrame = platCF,
			Color = if isCheckpointLanding then mapDef.SecondaryColor else baseColor,
			Material = if isCheckpointLanding then Enum.Material.Foil else baseMat,
			Transparency = if mapDef.Id == "crystal_citadel" and not isCheckpointLanding then 0.2 else 0,
		})

		-- Crisp colored edge trim (SmoothPlastic instead of blinding Neon!)
		if not isCheckpointLanding then
			createPart(folder, {
				Name = `StepRim_{step}`,
				Size = platSize + Vector3.new(0.3, -0.92, 0.3),
				CFrame = platCF * CFrame.new(0, 0.28, 0),
				Color = if step % 2 == 0 then mapDef.AccentColor else mapDef.SecondaryColor,
				Material = Enum.Material.SmoothPlastic,
			})
		end

		-- Special interactive mechanics on specific steps
		if step == 7 or step == 16 then
			-- Jump Pad shortcut boost!
			attachJumpPad(folder, centerPos + Vector3.new(0, 1.1, 0), 76, mapDef.AccentColor)
		elseif isCheckpointLanding and step < totalSteps then
			-- Low rotating plasma sweeper bar to jump over on big landings!
			local bar = createPart(folder, {
				Name = `LaserSweeper_{step}`,
				Size = Vector3.new(13, 0.75, 0.75),
				CFrame = CFrame.new(centerPos + Vector3.new(0, 2.2, 0)),
				Color = Color3.fromRGB(255, 58, 92),
				Material = Enum.Material.Neon,
				CanCollide = false,
			})
			bar.Touched:Connect(function(hit)
				local model = hit:FindFirstAncestorOfClass("Model")
				local root = if model then model:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
				if root then
					root.AssemblyLinearVelocity = radialOut * 34 + Vector3.new(0, 22, 0)
				end
			end)
			table.insert(spinners, {
				Part = bar,
				Speed = if step == 12 then -2.1 else 1.85,
				Origin = CFrame.new(centerPos + Vector3.new(0, 2.2, 0)),
			})
		elseif step == 10 or step == 19 then
			-- Subtle gently swaying platform
			table.insert(movers, {
				Part = plat,
				Origin = centerPos,
				Axis = radialOut * 2.2,
				Speed = 1.6,
				Phase = step,
			})
		end

		-- Spawn floating Coin Orbs every 2 steps (more during Coin Fever!)
		if step % 2 == 1 or coinMult > 1 then
			local orbPos = centerPos + Vector3.new(0, 3.6, 0)
			local orb = spawnCoinOrb(folder, orbPos, coinMult, onPlayerCoinCollected)
			table.insert(coinOrbs, { Part = orb, BaseY = orbPos.Y, Phase = step * 0.7 })
		end

		local topCenter = centerPos + Vector3.new(0, platSize.Y * 0.5 + 2.8, 0)
		table.insert(waypoints, {
			Index = step,
			Position = topCenter,
			LeftLane = topCenter - radialOut * 2.6,
			RightLane = topCenter + radialOut * 2.6,
			RequiresJump = true,
			IsSummit = false,
		})
	end

	-- Grand Summit Sanctuary Platform at top of the spire!
	local summitY = mapDef.SummitHeight
	createPart(folder, {
		Name = "SummitSanctuary",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(3.0, 38, 38),
		CFrame = CFrame.new(0, summitY, 0) * CFrame.Angles(0, 0, math.rad(90)),
		Color = Color3.fromRGB(28, 30, 48),
		Material = Enum.Material.SmoothPlastic,
	})
	createPart(folder, {
		Name = "SummitGoldCrownRim",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(0.7, 39.2, 39.2),
		CFrame = CFrame.new(0, summitY + 1.18, 0) * CFrame.Angles(0, 0, math.rad(90)),
		Color = Color3.fromRGB(214, 168, 52),
		Material = Enum.Material.Foil,
	})

	-- Bridge from final spiral step into Summit Sanctuary
	local lastWp = waypoints[#waypoints]
	if lastWp then
		local bridgeMid = (lastWp.Position + Vector3.new(0, summitY + 1.5, 0)) * 0.5
		local span = (Vector3.new(0, summitY + 1.5, 0) - lastWp.Position)
		createPart(folder, {
			Name = "SummitSkyBridge",
			Size = Vector3.new(8, 1.2, span.Magnitude + 4),
			CFrame = CFrame.lookAt(bridgeMid - Vector3.new(0, 2.2, 0), Vector3.new(0, summitY + 0.8, 0)),
			Color = mapDef.AccentColor,
			Material = Enum.Material.SmoothPlastic,
		})
	end

	-- Floating Solaris Crown Beacon at Summit Center
	local beacon = createPart(folder, {
		Name = "SummitBeaconStar",
		Size = Vector3.new(4.2, 4.2, 4.2),
		CFrame = CFrame.new(0, summitY + 7.5, 0) * CFrame.Angles(math.rad(45), math.rad(45), 0),
		Color = Color3.fromRGB(238, 192, 58),
		Material = Enum.Material.Foil,
		CanCollide = false,
	})
	table.insert(spinners, {
		Part = beacon,
		Speed = 1.4,
		Origin = CFrame.new(0, summitY + 7.5, 0) * CFrame.Angles(math.rad(35), 0, math.rad(35)),
	})

	local summitBill = Instance.new("BillboardGui")
	summitBill.Size = UDim2.fromScale(12, 3)
	summitBill.StudsOffset = Vector3.new(0, 5.5, 0)
	summitBill.Parent = beacon

	local summitLbl = Instance.new("TextLabel")
	summitLbl.Size = UDim2.fromScale(1, 1)
	summitLbl.BackgroundTransparency = 1
	summitLbl.Font = Enum.Font.GothamBlack
	summitLbl.Text = "👑 SAFE SUMMIT SANCTUARY 👑"
	summitLbl.TextColor3 = Color3.fromRGB(255, 224, 72)
	summitLbl.TextStrokeTransparency = 0.15
	summitLbl.TextScaled = true
	summitLbl.Parent = summitBill

	table.insert(waypoints, {
		Index = totalSteps + 1,
		Position = Vector3.new(0, summitY + 4.2, 0),
		LeftLane = Vector3.new(-7, summitY + 4.2, 5),
		RightLane = Vector3.new(7, summitY + 4.2, -5),
		RequiresJump = true,
		IsSummit = true,
	})

	local hbConn = RunService.Heartbeat:Connect(function(_dt)
		local t = os.clock()
		local parts: { BasePart } = {}
		local cfs: { CFrame } = {}

		for _, sp in ipairs(spinners) do
			if sp.Part.Parent then
				table.insert(parts, sp.Part)
				table.insert(cfs, sp.Origin * CFrame.Angles(0, t * sp.Speed, 0))
			end
		end
		for _, mv in ipairs(movers) do
			if mv.Part.Parent then
				local offset = mv.Axis * math.sin(t * mv.Speed + mv.Phase)
				table.insert(parts, mv.Part)
				table.insert(cfs, CFrame.new(mv.Origin + offset))
			end
		end
		for _, co in ipairs(coinOrbs) do
			if co.Part.Parent then
				local p = co.Part.Position
				table.insert(parts, co.Part)
				table.insert(cfs, CFrame.new(p.X, co.BaseY + math.sin(t * 3.4 + co.Phase) * 0.65, p.Z))
			end
		end

		if #parts > 0 then
			workspace:BulkMoveTo(parts, cfs, Enum.BulkMoveMode.FireCFrameChanged)
		end
	end)

	local function cleanup()
		hbConn:Disconnect()
	end

	return spawns, waypoints, cleanup
end

local function buildColorRoyaleArena(
	_mapDef: GameConfig.MapDef,
	folder: Folder
): ({ CFrame }, { ColorTileRecord }, () -> ())
	local spawns: { CFrame } = {}
	local tiles: { ColorTileRecord } = {}

	local gridCount = 6
	local tileSize = 11.5
	local gap = 0.5
	local step = tileSize + gap
	local halfSpan = ((gridCount - 1) * step) * 0.5
	local deckY = 38

	local palette = GameConfig.ColorRoyalePalette

	for gx = 1, gridCount do
		for gz = 1, gridCount do
			local colorEntry = palette[((gx * 3 + gz * 5) % #palette) + 1]
			local worldPos = Vector3.new((gx - 1) * step - halfSpan, deckY, (gz - 1) * step - halfSpan)

			local tilePart = createPart(folder, {
				Name = `ColorTile_{gx}_{gz}`,
				Size = Vector3.new(tileSize, 2.2, tileSize),
				Position = worldPos,
				Color = colorEntry.Color,
				Material = Enum.Material.SmoothPlastic,
			})

			table.insert(tiles, {
				Part = tilePart,
				GridX = gx,
				GridZ = gz,
				ColorId = colorEntry.Id,
				Active = true,
			})

			if gx >= 2 and gx <= 5 and gz >= 2 and gz <= 5 then
				table.insert(spawns, CFrame.new(worldPos + Vector3.new(0, 4.5, 0)))
			end
		end
	end

	-- Outer decorative cyber frame around the 6x6 arena
	local frameOffset = halfSpan + 10
	for i = 1, 4 do
		local ang = (i / 4) * math.pi * 2 + math.pi * 0.25
		local towerPos = Vector3.new(math.cos(ang) * (frameOffset * 1.28), deckY + 8, math.sin(ang) * (frameOffset * 1.28))
		createPart(folder, {
			Name = `CornerPylon_{i}`,
			Size = Vector3.new(4, 26, 4),
			Position = towerPos,
			Color = Color3.fromRGB(24, 26, 42),
			Material = Enum.Material.SmoothPlastic,
		})
		createPart(folder, {
			Name = `CornerBeacon_{i}`,
			Shape = Enum.PartType.Ball,
			Size = Vector3.new(5, 5, 5),
			Position = towerPos + Vector3.new(0, 15, 0),
			Color = Color3.fromRGB(255, 208, 56),
			Material = Enum.Material.Neon,
		})
	end

	return spawns, tiles, function() end
end

function MapGeneratorService.randomizeColorRoyaleBoard(
	tiles: { ColorTileRecord }
): typeof(GameConfig.ColorRoyalePalette[1])?
	local palette = GameConfig.ColorRoyalePalette
	if #tiles == 0 then
		return nil
	end

	local targetColor = palette[math.random(1, #palette)]

	-- Guarantee at least 6 tiles carry the target color so players + smart bots always have fair targets!
	for idx, tile in ipairs(tiles) do
		local chosen = palette[math.random(1, #palette)]
		if idx % 6 == 1 then
			chosen = targetColor
		end
		tile.ColorId = chosen.Id
		tile.Active = true
		tile.Part.CanCollide = true
		tile.Part.Transparency = 0
		tile.Part.Material = Enum.Material.SmoothPlastic
		tile.Part.Color = chosen.Color
	end

	return targetColor :: any
end

function MapGeneratorService.dropNonMatchingTiles(tiles: { ColorTileRecord }, safeColorId: string)
	for _, tile in ipairs(tiles) do
		if tile.ColorId ~= safeColorId then
			tile.Active = false
			-- Flash warning then drop smoothly
			TweenService:Create(tile.Part, TweenInfo.new(0.22, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
				Transparency = 0.85,
				Color = Color3.fromRGB(25, 22, 34),
			}):Play()
			task.delay(0.18, function()
				if tile.Part.Parent then
					tile.Part.CanCollide = false
					tile.Part.Transparency = 1
					Remotes.get().VFXEvent:FireAllClients("TileCollapse", CFrame.new(tile.Part.Position))
				end
			end)
		end
	end
end

function MapGeneratorService.clearArena()
	if currentArena then
		currentArena.Cleanup()
		if currentArena.Folder.Parent then
			currentArena.Folder:Destroy()
		end
		currentArena = nil
	end
end

function MapGeneratorService.buildArena(
	mapId: string,
	coinMult: number,
	onPlayerCoinCollected: ((Player) -> ())?
): BuiltArena
	MapGeneratorService.clearArena()

	local mapDef = GameConfig.findMap(mapId)
	local folder = Instance.new("Folder")
	folder.Name = `SolarisArena_{mapDef.Id}`
	folder.Parent = workspace

	if mapDef.Mode == "ColorRoyale" then
		local spawns, colorTiles, cleanup = buildColorRoyaleArena(mapDef, folder)
		local built: BuiltArena = {
			MapDef = mapDef,
			Folder = folder,
			SpawnCFrames = spawns,
			Waypoints = {},
			ColorTiles = colorTiles,
			Cleanup = cleanup,
		}
		currentArena = built
		return built
	else
		local spawns, waypoints, cleanup = buildTowerArena(mapDef, folder, coinMult, onPlayerCoinCollected)
		local built: BuiltArena = {
			MapDef = mapDef,
			Folder = folder,
			SpawnCFrames = spawns,
			Waypoints = waypoints,
			ColorTiles = {},
			Cleanup = cleanup,
		}
		currentArena = built
		return built
	end
end

function MapGeneratorService.getCurrentArena(): BuiltArena?
	return currentArena
end

return MapGeneratorService
