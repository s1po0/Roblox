--!strict
-- Procedurally constructs the sleek, eye-friendly Solaris Sky Oasis Lobby at (0, 175, -245):
-- - Spawns facing +Z directly toward the 3 Map Vote Boards, Arena Portal & Central Tower!
-- - Zero blinding Neon slabs: uses rich SmoothPlastic, Metal, Glass & Foil accents
-- - 3 Physical Map Voting Pads with crisp front-facing SurfaceGui displays
-- - Live Join-Round Portal Arch so late-joining players can jump straight into active matches
-- - Top Survivors Wall Leaderboard + East-Wing Warmup Mini-Obby (+25 Coins)

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared:WaitForChild("GameConfig"))
local Remotes = require(Shared:WaitForChild("Remotes"))

local DataService = require(script.Parent:WaitForChild("DataService"))

local LobbyBuilderService = {}

LobbyBuilderService.Origin = Vector3.new(0, 175, -245)

export type VotePadBinding = {
	SlotIndex: number,
	PadPart: Part,
	TitleLabel: TextLabel,
	SubLabel: TextLabel,
	CountLabel: TextLabel,
	AssignedMapId: string,
}

local votePads: { VotePadBinding } = {}
local leaderboardRowsFrame: Frame? = nil
local warmupCooldowns: { [number]: number } = {}
local portalCooldowns: { [number]: number } = {}
local onPadVoteCallback: ((voterKey: string, slotIndex: number) -> ())? = nil
local onPortalJoinCallback: ((player: Player) -> ())? = nil
local portalStatusLabel: TextLabel? = nil
local lobbyInterestPoints: { Vector3 } = {}

local function makePart(parent: Instance, props: { [string]: any }): Part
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

local function createSurfaceBoard(parentPart: BasePart, face: Enum.NormalId, canvasSize: Vector2): SurfaceGui
	local sg = Instance.new("SurfaceGui")
	sg.Face = face
	sg.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
	sg.CanvasSize = canvasSize
	sg.LightInfluence = 0
	sg.Brightness = 1.0
	sg.AlwaysOnTop = false
	sg.Parent = parentPart
	return sg
end

function LobbyBuilderService.getRandomSpawnCFrame(): CFrame
	local o = LobbyBuilderService.Origin
	local offsetX = (math.random() - 0.5) * 18
	local offsetZ = -14 + (math.random() - 0.5) * 8
	local pos = o + Vector3.new(offsetX, 3.8, offsetZ)
	-- Face straight +Z toward the 3 Map Vote Pads, Portal & Central Arena!
	return CFrame.lookAt(pos, Vector3.new(pos.X * 0.4, o.Y + 3.8, 0))
end

function LobbyBuilderService.getInterestPoints(): { Vector3 }
	return lobbyInterestPoints
end

function LobbyBuilderService.getVotePadPositions(): { { Slot: number, Position: Vector3 } }
	local out = {}
	for _, vp in ipairs(votePads) do
		table.insert(out, { Slot = vp.SlotIndex, Position = vp.PadPart.Position + Vector3.new(0, 3, 0) })
	end
	return out
end

function LobbyBuilderService.setVoteHandler(handler: (voterKey: string, slotIndex: number) -> ())
	onPadVoteCallback = handler
end

function LobbyBuilderService.setPortalJoinHandler(handler: (player: Player) -> ())
	onPortalJoinCallback = handler
end

function LobbyBuilderService.setPortalStatusText(text: string, accentColor: Color3)
	if portalStatusLabel then
		portalStatusLabel.Text = text
		portalStatusLabel.TextColor3 = accentColor
	end
end

function LobbyBuilderService.updateVoteDisplay(
	options: { GameConfig.MapDef },
	voteCounts: { number }
)
	for i, binding in ipairs(votePads) do
		local mapDef = options[i]
		if mapDef then
			binding.AssignedMapId = mapDef.Id
			binding.PadPart.Color = mapDef.AccentColor
			binding.TitleLabel.Text = mapDef.NameEN
			binding.TitleLabel.TextColor3 = mapDef.AccentColor
			binding.SubLabel.Text = mapDef.NameKU
			local count = voteCounts[i] or 0
			binding.CountLabel.Text = `{count} ⭐`
		end
	end
end

function LobbyBuilderService.refreshLeaderboard(entries: { { Name: string, Wins: number } })
	local container = leaderboardRowsFrame
	if not container then
		return
	end
	for _, child in ipairs(container:GetChildren()) do
		if child:IsA("Frame") then
			child:Destroy()
		end
	end

	for rankIdx = 1, math.min(8, #entries) do
		local entry = entries[rankIdx]
		local row = Instance.new("Frame")
		row.Name = `Row_{rankIdx}`
		row.Size = UDim2.new(1, -16, 0, 44)
		row.BackgroundColor3 = if rankIdx == 1
			then Color3.fromRGB(54, 44, 20)
			elseif rankIdx == 2 then Color3.fromRGB(36, 42, 56)
			elseif rankIdx == 3 then Color3.fromRGB(52, 34, 24)
			else Color3.fromRGB(22, 26, 40)
		row.BorderSizePixel = 0
		row.LayoutOrder = rankIdx
		row.Parent = container

		local rc = Instance.new("UICorner")
		rc.CornerRadius = UDim.new(0, 8)
		rc.Parent = row

		local rankLbl = Instance.new("TextLabel")
		rankLbl.Size = UDim2.fromOffset(58, 44)
		rankLbl.BackgroundTransparency = 1
		rankLbl.Font = Enum.Font.GothamBlack
		rankLbl.Text = `#{rankIdx}`
		rankLbl.TextColor3 = if rankIdx == 1
			then Color3.fromRGB(255, 210, 68)
			elseif rankIdx == 2 then Color3.fromRGB(205, 218, 238)
			elseif rankIdx == 3 then Color3.fromRGB(232, 152, 92)
			else Color3.fromRGB(148, 162, 198)
		rankLbl.TextSize = 22
		rankLbl.Parent = row

		local nameLbl = Instance.new("TextLabel")
		nameLbl.Position = UDim2.fromOffset(64, 0)
		nameLbl.Size = UDim2.new(1, -190, 1, 0)
		nameLbl.BackgroundTransparency = 1
		nameLbl.Font = Enum.Font.GothamBold
		nameLbl.TextXAlignment = Enum.TextXAlignment.Left
		nameLbl.Text = entry.Name
		nameLbl.TextColor3 = Color3.fromRGB(240, 244, 255)
		nameLbl.TextSize = 21
		nameLbl.Parent = row

		local winsLbl = Instance.new("TextLabel")
		winsLbl.AnchorPoint = Vector2.new(1, 0)
		winsLbl.Position = UDim2.new(1, -14, 0, 0)
		winsLbl.Size = UDim2.fromOffset(115, 44)
		winsLbl.BackgroundTransparency = 1
		winsLbl.Font = Enum.Font.GothamBlack
		winsLbl.TextXAlignment = Enum.TextXAlignment.Right
		winsLbl.Text = `{entry.Wins} W`
		winsLbl.TextColor3 = Color3.fromRGB(255, 204, 68)
		winsLbl.TextSize = 21
		winsLbl.Parent = row
	end
end

function LobbyBuilderService.init()
	local oldBaseplate = workspace:FindFirstChild("Baseplate")
	if oldBaseplate then
		oldBaseplate:Destroy()
	end
	local oldSpawn = workspace:FindFirstChild("SpawnLocation")
	if oldSpawn then
		oldSpawn:Destroy()
	end
	local staticSpawn = workspace:FindFirstChild("LobbyPrimarySpawn")
	if staticSpawn then
		staticSpawn:Destroy()
	end

	local existingLobby = workspace:FindFirstChild("SolarisLobby")
	if existingLobby then
		existingLobby:Destroy()
	end

	local lobbyFolder = Instance.new("Folder")
	lobbyFolder.Name = "SolarisLobby"
	lobbyFolder.Parent = workspace

	local o = LobbyBuilderService.Origin
	lobbyInterestPoints = {}

	-- Main Deep-Slate Plaza Floor (Zero glare!)
	makePart(lobbyFolder, {
		Name = "PlazaMainFloor",
		Size = Vector3.new(96, 4, 84),
		Position = o + Vector3.new(0, -2, 0),
		Color = Color3.fromRGB(24, 28, 42),
		Material = Enum.Material.SmoothPlastic,
	})

	-- Brushed metallic outer trim (no blinding Neon!)
	makePart(lobbyFolder, {
		Name = "PlazaTrimBorder",
		Size = Vector3.new(97.2, 0.8, 85.2),
		Position = o + Vector3.new(0, -0.45, 0),
		Color = Color3.fromRGB(48, 88, 138),
		Material = Enum.Material.Metal,
	})

	-- Sleek Dark-Teal & Bronze Center Medallion
	makePart(lobbyFolder, {
		Name = "CenterMedallionOuter",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(0.14, 20, 20),
		CFrame = CFrame.new(o + Vector3.new(0, 0.07, -8)) * CFrame.Angles(0, 0, math.rad(90)),
		Color = Color3.fromRGB(52, 96, 146),
		Material = Enum.Material.Metal,
	})
	makePart(lobbyFolder, {
		Name = "CenterMedallionInner",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(0.18, 17.5, 17.5),
		CFrame = CFrame.new(o + Vector3.new(0, 0.09, -8)) * CFrame.Angles(0, 0, math.rad(90)),
		Color = Color3.fromRGB(30, 35, 52),
		Material = Enum.Material.SmoothPlastic,
	})

	-- 4 SpawnLocations rotated 180° around Y so players spawn facing +Z (straight at Vote Pads & Arena!)
	local spawnOffsets = {
		Vector3.new(-8, 0.15, -14),
		Vector3.new(8, 0.15, -14),
		Vector3.new(-4, 0.15, -10),
		Vector3.new(4, 0.15, -10),
	}
	for idx, offset in ipairs(spawnOffsets) do
		local sp = Instance.new("SpawnLocation")
		sp.Name = `LobbySpawn_{idx}`
		sp.Anchored = true
		sp.Neutral = true
		sp.Duration = 0
		sp.Size = Vector3.new(5, 0.3, 5)
		sp.CFrame = CFrame.new(o + offset) * CFrame.Angles(0, math.pi, 0)
		sp.Transparency = 1
		sp.CanCollide = false
		sp.Parent = lobbyFolder
	end

	-- Front Glass Observation Deck (+Z edge overlooking Central Arena at 0,0,0)
	makePart(lobbyFolder, {
		Name = "ObservationGlassDeck",
		Size = Vector3.new(56, 1.5, 18),
		Position = o + Vector3.new(0, -0.75, 50),
		Color = Color3.fromRGB(46, 98, 142),
		Material = Enum.Material.Glass,
		Transparency = 0.45,
	})
	makePart(lobbyFolder, {
		Name = "FrontGlassGuard",
		Size = Vector3.new(56, 4.8, 0.7),
		Position = o + Vector3.new(0, 2.4, 58.6),
		Color = Color3.fromRGB(64, 138, 188),
		Material = Enum.Material.Glass,
		Transparency = 0.6,
	})

	-- Invisible perimeter safety barriers
	local barrierDefs = {
		{ Size = Vector3.new(98, 24, 1.5), Pos = Vector3.new(0, 12, -42.5) },
		{ Size = Vector3.new(1.5, 24, 86), Pos = Vector3.new(-48.5, 12, 0) },
		{ Size = Vector3.new(1.5, 24, 86), Pos = Vector3.new(48.5, 12, 0) },
		{ Size = Vector3.new(22, 24, 1.5), Pos = Vector3.new(-37, 12, 42) },
		{ Size = Vector3.new(22, 24, 1.5), Pos = Vector3.new(37, 12, 42) },
		{ Size = Vector3.new(58, 24, 1.5), Pos = Vector3.new(0, 12, 59.2) },
		{ Size = Vector3.new(1.5, 24, 18), Pos = Vector3.new(-28.2, 12, 50) },
		{ Size = Vector3.new(1.5, 24, 18), Pos = Vector3.new(28.2, 12, 50) },
	}
	for i, b in ipairs(barrierDefs) do
		makePart(lobbyFolder, {
			Name = `SafetyWall_{i}`,
			Size = b.Size,
			Position = o + b.Pos,
			Transparency = 1,
			CanCollide = true,
		})
	end

	-- Grand Welcome Archway facing players at the front (+Z)
	makePart(lobbyFolder, {
		Name = "ArchLeftPillar",
		Size = Vector3.new(3.2, 19, 3.2),
		Position = o + Vector3.new(-26, 9.5, 41),
		Color = Color3.fromRGB(32, 38, 56),
		Material = Enum.Material.SmoothPlastic,
	})
	makePart(lobbyFolder, {
		Name = "ArchRightPillar",
		Size = Vector3.new(3.2, 19, 3.2),
		Position = o + Vector3.new(26, 9.5, 41),
		Color = Color3.fromRGB(32, 38, 56),
		Material = Enum.Material.SmoothPlastic,
	})
	local headerBeam = makePart(lobbyFolder, {
		Name = "ArchHeader",
		Size = Vector3.new(56, 4.4, 2.8),
		Position = o + Vector3.new(0, 20.5, 41),
		Color = Color3.fromRGB(20, 24, 38),
		Material = Enum.Material.SmoothPlastic,
	})

	-- NormalId.Front faces -Z (toward players standing inside the Lobby Plaza!)
	for _, face in ipairs({ Enum.NormalId.Front, Enum.NormalId.Back }) do
		local archSg = createSurfaceBoard(headerBeam, face, Vector2.new(900, 96))
		local archBg = Instance.new("Frame")
		archBg.Size = UDim2.fromScale(1, 1)
		archBg.BackgroundColor3 = Color3.fromRGB(16, 20, 34)
		archBg.BorderSizePixel = 0
		archBg.Parent = archSg

		local archText = Instance.new("TextLabel")
		archText.Size = UDim2.fromScale(1, 1)
		archText.BackgroundTransparency = 1
		archText.Font = Enum.Font.GothamBlack
		archText.Text = "SOLARIS SURGE  •  سۆلاریس سێرج"
		archText.TextColor3 = Color3.fromRGB(98, 214, 255)
		archText.TextSize = 36
		archText.Parent = archBg
	end

	-- Live Arena Join Portal Pad at center-front (o + (0, 0.3, 44))
	local portalPad = makePart(lobbyFolder, {
		Name = "LiveJoinPortalPad",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(0.5, 9, 9),
		CFrame = CFrame.new(o + Vector3.new(0, 0.25, 44)) * CFrame.Angles(0, 0, math.rad(90)),
		Color = Color3.fromRGB(44, 178, 138),
		Material = Enum.Material.SmoothPlastic,
	})
	local portalBB = Instance.new("BillboardGui")
	portalBB.Size = UDim2.fromScale(8.5, 2.2)
	portalBB.StudsOffset = Vector3.new(0, 4.2, 0)
	portalBB.AlwaysOnTop = false
	portalBB.Parent = portalPad

	local pLbl = Instance.new("TextLabel")
	pLbl.Size = UDim2.fromScale(1, 1)
	pLbl.BackgroundTransparency = 1
	pLbl.Font = Enum.Font.GothamBlack
	pLbl.Text = "⚡ چوونە ناو یاری / ARENA PORTAL ⚡"
	pLbl.TextColor3 = Color3.fromRGB(98, 242, 178)
	pLbl.TextStrokeTransparency = 0.25
	pLbl.TextScaled = true
	pLbl.Parent = portalBB
	portalStatusLabel = pLbl

	portalPad.Touched:Connect(function(hit)
		local character = hit:FindFirstAncestorOfClass("Model")
		if not character then
			return
		end
		local plr = Players:GetPlayerFromCharacter(character)
		if not plr then
			return
		end
		local now = os.clock()
		if (portalCooldowns[plr.UserId] or 0) > now then
			return
		end
		portalCooldowns[plr.UserId] = now + 2.5
		if onPortalJoinCallback then
			onPortalJoinCallback(plr)
		end
	end)

	table.insert(lobbyInterestPoints, o + Vector3.new(0, 2, 50))
	table.insert(lobbyInterestPoints, o + Vector3.new(-14, 2, 48))
	table.insert(lobbyInterestPoints, o + Vector3.new(14, 2, 48))

	-- 3 Physical Map Voting Pads directly ahead of Spawn (+Z = 18) with Front-facing signs!
	votePads = {}
	for slot = 1, 3 do
		local xPos = (slot - 2) * 14
		local basePos = o + Vector3.new(xPos, 0.28, 18)

		makePart(lobbyFolder, {
			Name = `VotePadBase_{slot}`,
			Size = Vector3.new(10.6, 0.4, 10.6),
			Position = basePos - Vector3.new(0, 0.1, 0),
			Color = Color3.fromRGB(34, 40, 58),
			Material = Enum.Material.Metal,
		})

		local pad = makePart(lobbyFolder, {
			Name = `VotePad_{slot}`,
			Size = Vector3.new(9.4, 0.5, 9.4),
			Position = basePos + Vector3.new(0, 0.1, 0),
			Color = Color3.fromRGB(48, 152, 212),
			Material = Enum.Material.SmoothPlastic,
		})

		local signStand = makePart(lobbyFolder, {
			Name = `VoteSign_{slot}`,
			Size = Vector3.new(10.5, 6.2, 0.8),
			Position = basePos + Vector3.new(0, 4.8, 5.2),
			Color = Color3.fromRGB(20, 24, 38),
			Material = Enum.Material.SmoothPlastic,
		})

		-- NormalId.Front (-Z) faces straight toward players standing at Spawn (Z = -14)!
		local sg = createSurfaceBoard(signStand, Enum.NormalId.Front, Vector2.new(420, 250))
		local frame = Instance.new("Frame")
		frame.Size = UDim2.fromScale(1, 1)
		frame.BackgroundColor3 = Color3.fromRGB(16, 20, 34)
		frame.BorderSizePixel = 0
		frame.Parent = sg

		local topBar = Instance.new("Frame")
		topBar.Size = UDim2.new(1, 0, 0, 8)
		topBar.BackgroundColor3 = Color3.fromRGB(72, 198, 255)
		topBar.BorderSizePixel = 0
		topBar.Parent = frame

		local titleLbl = Instance.new("TextLabel")
		titleLbl.Position = UDim2.fromOffset(12, 18)
		titleLbl.Size = UDim2.new(1, -24, 0, 54)
		titleLbl.BackgroundTransparency = 1
		titleLbl.Font = Enum.Font.GothamBlack
		titleLbl.Text = GameConfig.Maps[slot].NameEN
		titleLbl.TextColor3 = Color3.fromRGB(110, 218, 255)
		titleLbl.TextScaled = true
		titleLbl.Parent = frame

		local subLbl = Instance.new("TextLabel")
		subLbl.Position = UDim2.fromOffset(12, 76)
		subLbl.Size = UDim2.new(1, -24, 0, 44)
		subLbl.BackgroundTransparency = 1
		subLbl.Font = Enum.Font.GothamBold
		subLbl.Text = GameConfig.Maps[slot].NameKU
		subLbl.TextColor3 = Color3.fromRGB(210, 220, 244)
		subLbl.TextScaled = true
		subLbl.Parent = frame

		local countLbl = Instance.new("TextLabel")
		countLbl.Position = UDim2.fromOffset(12, 148)
		countLbl.Size = UDim2.new(1, -24, 0, 76)
		countLbl.BackgroundTransparency = 1
		countLbl.Font = Enum.Font.GothamBlack
		countLbl.Text = "0 ⭐"
		countLbl.TextColor3 = Color3.fromRGB(255, 208, 68)
		countLbl.TextScaled = true
		countLbl.Parent = frame

		pad.Touched:Connect(function(hit)
			local model = hit:FindFirstAncestorOfClass("Model")
			if not model or not model:FindFirstChildOfClass("Humanoid") then
				return
			end
			local plr = Players:GetPlayerFromCharacter(model)
			if plr then
				if Remotes.allowAction(plr.UserId, "pad_vote", 2, 1.0) and onPadVoteCallback then
					onPadVoteCallback(`plr_{plr.UserId}`, slot)
					Remotes.get().VFXEvent:FireAllClients("CheckpointPulse", CFrame.new(pad.Position + Vector3.new(0, 1, 0)))
				end
			elseif model:GetAttribute("IsSolarisAgent") and onPadVoteCallback then
				onPadVoteCallback(`bot_{model.Name}`, slot)
			end
		end)

		table.insert(votePads, {
			SlotIndex = slot,
			PadPart = pad,
			TitleLabel = titleLbl,
			SubLabel = subLbl,
			CountLabel = countLbl,
			AssignedMapId = GameConfig.Maps[slot].Id,
		})
		table.insert(lobbyInterestPoints, basePos + Vector3.new(0, 2, 0))
	end

	-- Top Survivors Leaderboard Wall at Back (-Z = -38), brushed bronze frame (zero Neon glare!)
	local boardWall = makePart(lobbyFolder, {
		Name = "ChampionsBoardWall",
		Size = Vector3.new(26, 17, 1.4),
		Position = o + Vector3.new(0, 9.5, -38),
		Color = Color3.fromRGB(18, 22, 36),
		Material = Enum.Material.SmoothPlastic,
	})
	makePart(lobbyFolder, {
		Name = "ChampionsBoardFrame",
		Size = Vector3.new(27, 18, 1.0),
		Position = o + Vector3.new(0, 9.5, -38.3),
		Color = Color3.fromRGB(158, 122, 48),
		Material = Enum.Material.Metal,
	})

	local boardSg = createSurfaceBoard(boardWall, Enum.NormalId.Back, Vector2.new(680, 460))
	local boardRoot = Instance.new("Frame")
	boardRoot.Size = UDim2.fromScale(1, 1)
	boardRoot.BackgroundColor3 = Color3.fromRGB(14, 17, 28)
	boardRoot.BorderSizePixel = 0
	boardRoot.Parent = boardSg

	local boardHeader = Instance.new("TextLabel")
	boardHeader.Position = UDim2.fromOffset(0, 10)
	boardHeader.Size = UDim2.new(1, 0, 0, 52)
	boardHeader.BackgroundTransparency = 1
	boardHeader.Font = Enum.Font.GothamBlack
	boardHeader.Text = "TOP SURVIVORS  •  پاڵەوانەکان"
	boardHeader.TextColor3 = Color3.fromRGB(255, 204, 68)
	boardHeader.TextSize = 28
	boardHeader.Parent = boardRoot

	local rowsHolder = Instance.new("Frame")
	rowsHolder.Position = UDim2.fromOffset(14, 72)
	rowsHolder.Size = UDim2.new(1, -28, 1, -82)
	rowsHolder.BackgroundTransparency = 1
	rowsHolder.Parent = boardRoot

	local listLayout = Instance.new("UIListLayout")
	listLayout.Padding = UDim.new(0, 4)
	listLayout.SortOrder = Enum.SortOrder.LayoutOrder
	listLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	listLayout.VerticalAlignment = Enum.VerticalAlignment.Top
	listLayout.Parent = rowsHolder

	leaderboardRowsFrame = rowsHolder
	table.insert(lobbyInterestPoints, o + Vector3.new(0, 2, -26))

	-- East-Wing (+X) Practice Obby (+25 Coins) — SmoothPlastic pads with rich jewel tones
	local obbySteps = {
		Vector3.new(28, 2.0, -22),
		Vector3.new(34, 4.2, -14),
		Vector3.new(29, 6.5, -5),
		Vector3.new(36, 9.0, 4),
		Vector3.new(30, 11.5, 13),
		Vector3.new(37, 14.0, 22),
	}
	for idx, relPos in ipairs(obbySteps) do
		makePart(lobbyFolder, {
			Name = `WarmupStep_{idx}`,
			Size = Vector3.new(6.5, 1.0, 6.5),
			Position = o + relPos,
			Color = Color3.fromHSV((idx * 0.11 + 0.52) % 1, 0.65, 0.82),
			Material = Enum.Material.SmoothPlastic,
		})
	end

	local rewardPlatform = makePart(lobbyFolder, {
		Name = "WarmupFinishPad",
		Size = Vector3.new(9, 1.2, 9),
		Position = o + Vector3.new(36, 16.2, 32),
		Color = Color3.fromRGB(214, 164, 46),
		Material = Enum.Material.Foil,
	})
	table.insert(lobbyInterestPoints, o + Vector3.new(28, 2, -24))

	local chestBill = Instance.new("BillboardGui")
	chestBill.Size = UDim2.fromScale(7, 2.0)
	chestBill.StudsOffset = Vector3.new(0, 3.6, 0)
	chestBill.AlwaysOnTop = false
	chestBill.Parent = rewardPlatform

	local chestText = Instance.new("TextLabel")
	chestText.Size = UDim2.fromScale(1, 1)
	chestText.BackgroundTransparency = 1
	chestText.Font = Enum.Font.GothamBlack
	chestText.Text = "+25 COINS  •  مەشقکردن"
	chestText.TextColor3 = Color3.fromRGB(255, 218, 78)
	chestText.TextStrokeTransparency = 0.25
	chestText.TextScaled = true
	chestText.Parent = chestBill

	rewardPlatform.Touched:Connect(function(hit)
		local character = hit:FindFirstAncestorOfClass("Model")
		if not character then
			return
		end
		local plr = Players:GetPlayerFromCharacter(character)
		if not plr then
			return
		end
		local now = os.clock()
		if (warmupCooldowns[plr.UserId] or 0) > now then
			return
		end
		warmupCooldowns[plr.UserId] = now + 20
		local earned = DataService.addCoins(plr, 25, true)
		Remotes.get().VFXEvent:FireAllClients("CoinBurst", CFrame.new(rewardPlatform.Position + Vector3.new(0, 2, 0)))
		Remotes.get().ToastNotifyEvent:FireClient(plr, {
			Kind = "WarmupBonus",
			TextEN = `+{earned} Warmup Coins!`,
			TextKU = `+{earned} کۆینی مەشقکردن!`,
		})
	end)

	-- West-Wing (-X) Sleek Metallic Showcase Pedestals
	local showcasePedestals = {
		{ Pos = Vector3.new(-32, 1.4, -14), Color = Color3.fromRGB(52, 148, 208), Title = "⚡ GEARS & COILS" },
		{ Pos = Vector3.new(-32, 1.4, 0), Color = Color3.fromRGB(138, 78, 208), Title = "✨ AURAS & TRAILS" },
		{ Pos = Vector3.new(-32, 1.4, 14), Color = Color3.fromRGB(204, 152, 52), Title = "🐉 ORBITING PETS" },
	}
	for idx, ped in ipairs(showcasePedestals) do
		local cyl = makePart(lobbyFolder, {
			Name = `ShowcasePedestal_{idx}`,
			Shape = Enum.PartType.Cylinder,
			Size = Vector3.new(2.6, 6.6, 6.6),
			CFrame = CFrame.new(o + ped.Pos) * CFrame.Angles(0, 0, math.rad(90)),
			Color = ped.Color,
			Material = Enum.Material.Metal,
		})
		local bb = Instance.new("BillboardGui")
		bb.Size = UDim2.fromScale(6.2, 1.6)
		bb.StudsOffset = Vector3.new(0, 4.2, 0)
		bb.Parent = cyl

		local lbl = Instance.new("TextLabel")
		lbl.Size = UDim2.fromScale(1, 1)
		lbl.BackgroundTransparency = 1
		lbl.Font = Enum.Font.GothamBlack
		lbl.Text = ped.Title
		lbl.TextColor3 = Color3.fromRGB(234, 240, 255)
		lbl.TextStrokeTransparency = 0.25
		lbl.TextScaled = true
		lbl.Parent = bb

		table.insert(lobbyInterestPoints, o + ped.Pos + Vector3.new(6, 1, 0))
	end
end

return LobbyBuilderService
