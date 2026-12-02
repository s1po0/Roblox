--!strict
-- Procedurally constructs the Solaris Sky Plaza Lobby overlooking the central Arena (0, 0, 0):
-- - SpawnLocations, Panoramic Glass Observation Balcony, Neon Pillars & Hologram Arch
-- - 3 Physical Map Voting Pads with live SurfaceGui counters
-- - Top Survivors Wall Leaderboard (SurfaceGui)
-- - Lobby Warmup Mini-Obby (+25 Coins reward pad to eliminate early-session bounce!)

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
local onPadVoteCallback: ((voterKey: string, slotIndex: number) -> ())? = nil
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
	sg.Brightness = 1.6
	sg.AlwaysOnTop = false
	sg.Parent = parentPart
	return sg
end

function LobbyBuilderService.getRandomSpawnCFrame(): CFrame
	local o = LobbyBuilderService.Origin
	local angle = math.random() * math.pi * 2
	local radius = 6 + math.random() * 14
	local pos = o + Vector3.new(math.cos(angle) * radius, 4.5, math.sin(angle) * radius)
	-- Face toward +Z (looking out over the glass observation deck toward the Arena at 0,0,0!)
	return CFrame.lookAt(pos, Vector3.new(0, o.Y + 4, -180))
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
			binding.CountLabel.Text = `{count} VOTES`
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
			then Color3.fromRGB(68, 52, 18)
			elseif rankIdx == 2 then Color3.fromRGB(42, 46, 58)
			elseif rankIdx == 3 then Color3.fromRGB(58, 36, 24)
			else Color3.fromRGB(22, 24, 38)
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
			then Color3.fromRGB(255, 215, 58)
			elseif rankIdx == 2 then Color3.fromRGB(210, 222, 240)
			elseif rankIdx == 3 then Color3.fromRGB(242, 152, 88)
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
		nameLbl.TextColor3 = Color3.fromRGB(244, 246, 255)
		nameLbl.TextSize = 21
		nameLbl.Parent = row

		local winsLbl = Instance.new("TextLabel")
		winsLbl.AnchorPoint = Vector2.new(1, 0)
		winsLbl.Position = UDim2.new(1, -14, 0, 0)
		winsLbl.Size = UDim2.fromOffset(115, 44)
		winsLbl.BackgroundTransparency = 1
		winsLbl.Font = Enum.Font.GothamBlack
		winsLbl.TextXAlignment = Enum.TextXAlignment.Right
		winsLbl.Text = `{entry.Wins} 🏆`
		winsLbl.TextColor3 = Color3.fromRGB(255, 206, 62)
		winsLbl.TextSize = 21
		winsLbl.Parent = row
	end
end

function LobbyBuilderService.init()
	-- Remove stock baseplate / default spawn so the sky island & central lava arena look breathtaking
	local oldBaseplate = workspace:FindFirstChild("Baseplate")
	if oldBaseplate then
		oldBaseplate:Destroy()
	end
	local oldSpawn = workspace:FindFirstChild("SpawnLocation")
	if oldSpawn then
		oldSpawn:Destroy()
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

	-- Main Obsidian Plaza Floor (96 x 4 x 84)
	makePart(lobbyFolder, {
		Name = "PlazaMainFloor",
		Size = Vector3.new(96, 4, 84),
		Position = o + Vector3.new(0, -2, 0),
		Color = Color3.fromRGB(22, 24, 36),
		Material = Enum.Material.SmoothPlastic,
	})

	-- Sub-base under-glow trim (inset by 0.02 studs to prevent z-fighting per roblox-building!)
	makePart(lobbyFolder, {
		Name = "PlazaNeonRim",
		Size = Vector3.new(97.5, 0.75, 85.5),
		Position = o + Vector3.new(0, -0.36, 0),
		Color = Color3.fromRGB(255, 142, 42),
		Material = Enum.Material.Neon,
	})

	-- Center Emblem Ring
	makePart(lobbyFolder, {
		Name = "CenterSunDisc",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(0.18, 22, 22),
		CFrame = CFrame.new(o + Vector3.new(0, 0.09, 0)) * CFrame.Angles(0, 0, math.rad(90)),
		Color = Color3.fromRGB(255, 168, 48),
		Material = Enum.Material.Neon,
	})
	makePart(lobbyFolder, {
		Name = "CenterInnerCore",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(0.22, 18.5, 18.5),
		CFrame = CFrame.new(o + Vector3.new(0, 0.12, 0)) * CFrame.Angles(0, 0, math.rad(90)),
		Color = Color3.fromRGB(28, 30, 46),
		Material = Enum.Material.SmoothPlastic,
	})

	-- 4 Clean SpawnLocations around the center disc
	local spawnOffsets = {
		Vector3.new(-10, 0.15, -8),
		Vector3.new(10, 0.15, -8),
		Vector3.new(-10, 0.15, 8),
		Vector3.new(10, 0.15, 8),
	}
	for idx, offset in ipairs(spawnOffsets) do
		local sp = Instance.new("SpawnLocation")
		sp.Name = `LobbySpawn_{idx}`
		sp.Anchored = true
		sp.Neutral = true
		sp.Duration = 0
		sp.Size = Vector3.new(6, 0.3, 6)
		sp.Position = o + offset
		sp.Transparency = 1
		sp.CanCollide = false
		sp.Parent = lobbyFolder
	end

	-- Safety Forcefield Railings around back, left, right, and glass balcony overlooking +Z (toward 0,0,0)
	-- Front Glass Observation Deck (+Z edge facing Arena!)
	makePart(lobbyFolder, {
		Name = "ObservationGlassDeck",
		Size = Vector3.new(56, 1.5, 18),
		Position = o + Vector3.new(0, -0.75, 50),
		Color = Color3.fromRGB(92, 212, 255),
		Material = Enum.Material.Glass,
		Transparency = 0.45,
	})
	makePart(lobbyFolder, {
		Name = "FrontGlassGuard",
		Size = Vector3.new(56, 5.5, 0.75),
		Position = o + Vector3.new(0, 2.75, 58.6),
		Color = Color3.fromRGB(88, 224, 255),
		Material = Enum.Material.Glass,
		Transparency = 0.55,
	})
	-- Invisible high safety barriers so nobody accidentally falls out of the sky lobby while chatting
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

	-- Grand Observation Archway at the front (+Z)
	makePart(lobbyFolder, {
		Name = "ArchLeftPillar",
		Size = Vector3.new(3.5, 20, 3.5),
		Position = o + Vector3.new(-26, 10, 41),
		Color = Color3.fromRGB(30, 32, 48),
		Material = Enum.Material.SmoothPlastic,
	})
	makePart(lobbyFolder, {
		Name = "ArchRightPillar",
		Size = Vector3.new(3.5, 20, 3.5),
		Position = o + Vector3.new(26, 10, 41),
		Color = Color3.fromRGB(30, 32, 48),
		Material = Enum.Material.SmoothPlastic,
	})
	local headerBeam = makePart(lobbyFolder, {
		Name = "ArchHeader",
		Size = Vector3.new(56, 4.5, 3),
		Position = o + Vector3.new(0, 21.5, 41),
		Color = Color3.fromRGB(18, 20, 34),
		Material = Enum.Material.SmoothPlastic,
	})
	local archSg = createSurfaceBoard(headerBeam, Enum.NormalId.Back, Vector2.new(900, 100))
	local archText = Instance.new("TextLabel")
	archText.Size = UDim2.fromScale(1, 1)
	archText.BackgroundTransparency = 1
	archText.Font = Enum.Font.GothamBlack
	archText.Text = "🌋 SOLARIS SURGE — SPECTATE DECK 🌋"
	archText.TextColor3 = Color3.fromRGB(255, 192, 62)
	archText.TextScaled = true
	archText.Parent = archSg

	table.insert(lobbyInterestPoints, o + Vector3.new(0, 2, 52))
	table.insert(lobbyInterestPoints, o + Vector3.new(-14, 2, 50))
	table.insert(lobbyInterestPoints, o + Vector3.new(14, 2, 50))

	-- 3 Physical Map Voting Pads along the front-left plaza
	votePads = {}
	for slot = 1, 3 do
		local xPos = (slot - 2) * 14
		local basePos = o + Vector3.new(xPos, 0.35, 26)

		local pad = makePart(lobbyFolder, {
			Name = `VotePad_{slot}`,
			Size = Vector3.new(10, 0.7, 10),
			Position = basePos,
			Color = Color3.fromRGB(56, 224, 255),
			Material = Enum.Material.Neon,
		})

		local signStand = makePart(lobbyFolder, {
			Name = `VoteSign_{slot}`,
			Size = Vector3.new(10.5, 6.5, 0.8),
			Position = basePos + Vector3.new(0, 5.2, 5.2),
			Color = Color3.fromRGB(18, 20, 32),
			Material = Enum.Material.SmoothPlastic,
		})

		local sg = createSurfaceBoard(signStand, Enum.NormalId.Back, Vector2.new(420, 260))
		local frame = Instance.new("Frame")
		frame.Size = UDim2.fromScale(1, 1)
		frame.BackgroundColor3 = Color3.fromRGB(16, 18, 30)
		frame.BorderSizePixel = 0
		frame.Parent = sg

		local titleLbl = Instance.new("TextLabel")
		titleLbl.Position = UDim2.fromOffset(10, 14)
		titleLbl.Size = UDim2.new(1, -20, 0, 56)
		titleLbl.BackgroundTransparency = 1
		titleLbl.Font = Enum.Font.GothamBlack
		titleLbl.Text = `Arena {slot}`
		titleLbl.TextColor3 = Color3.fromRGB(68, 232, 255)
		titleLbl.TextScaled = true
		titleLbl.Parent = frame

		local subLbl = Instance.new("TextLabel")
		subLbl.Position = UDim2.fromOffset(10, 74)
		subLbl.Size = UDim2.new(1, -20, 0, 44)
		subLbl.BackgroundTransparency = 1
		subLbl.Font = Enum.Font.GothamBold
		subLbl.Text = ""
		subLbl.TextColor3 = Color3.fromRGB(215, 224, 248)
		subLbl.TextScaled = true
		subLbl.Parent = frame

		local countLbl = Instance.new("TextLabel")
		countLbl.Position = UDim2.fromOffset(10, 150)
		countLbl.Size = UDim2.new(1, -20, 0, 82)
		countLbl.BackgroundTransparency = 1
		countLbl.Font = Enum.Font.GothamBlack
		countLbl.Text = "0 VOTES"
		countLbl.TextColor3 = Color3.fromRGB(255, 214, 58)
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

	-- Grand Top Survivors Leaderboard Wall at the Back (-Z)
	local boardWall = makePart(lobbyFolder, {
		Name = "ChampionsBoardWall",
		Size = Vector3.new(26, 17, 1.5),
		Position = o + Vector3.new(0, 9.5, -38),
		Color = Color3.fromRGB(16, 18, 30),
		Material = Enum.Material.SmoothPlastic,
	})
	makePart(lobbyFolder, {
		Name = "ChampionsBoardFrame",
		Size = Vector3.new(27, 18, 1.1),
		Position = o + Vector3.new(0, 9.5, -38.3),
		Color = Color3.fromRGB(255, 188, 48),
		Material = Enum.Material.Neon,
	})

	local boardSg = createSurfaceBoard(boardWall, Enum.NormalId.Back, Vector2.new(680, 460))
	-- Wait: NormalId.Front faces -Z on unrotated Part; players stand at Z > -38 looking toward -38, so face is Back (+Z)!
	boardSg.Face = Enum.NormalId.Back

	local boardRoot = Instance.new("Frame")
	boardRoot.Size = UDim2.fromScale(1, 1)
	boardRoot.BackgroundColor3 = Color3.fromRGB(14, 15, 26)
	boardRoot.BorderSizePixel = 0
	boardRoot.Parent = boardSg

	local boardHeader = Instance.new("TextLabel")
	boardHeader.Position = UDim2.fromOffset(0, 10)
	boardHeader.Size = UDim2.new(1, 0, 0, 52)
	boardHeader.BackgroundTransparency = 1
	boardHeader.Font = Enum.Font.GothamBlack
	boardHeader.Text = "🏆 TOP SURVIVORS / پاڵەوانەکان 🏆"
	boardHeader.TextColor3 = Color3.fromRGB(255, 208, 58)
	boardHeader.TextSize = 30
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
	table.insert(lobbyInterestPoints, o + Vector3.new(0, 2, -28))

	-- Lobby Warmup Mini-Obby on the East Wing (+X) -> awards +25 Coins!
	local obbySteps = {
		Vector3.new(26, 2.0, -22),
		Vector3.new(33, 4.2, -14),
		Vector3.new(28, 6.5, -5),
		Vector3.new(36, 9.0, 4),
		Vector3.new(29, 11.5, 13),
		Vector3.new(37, 14.0, 22),
	}
	for idx, relPos in ipairs(obbySteps) do
		makePart(lobbyFolder, {
			Name = `WarmupStep_{idx}`,
			Size = Vector3.new(6.5, 1.0, 6.5),
			Position = o + relPos,
			Color = Color3.fromHSV((idx * 0.12) % 1, 0.78, 1),
			Material = Enum.Material.Neon,
		})
	end

	local rewardPlatform = makePart(lobbyFolder, {
		Name = "WarmupFinishPad",
		Size = Vector3.new(9, 1.2, 9),
		Position = o + Vector3.new(36, 16.2, 32),
		Color = Color3.fromRGB(255, 212, 48),
		Material = Enum.Material.Neon,
	})
	table.insert(lobbyInterestPoints, o + Vector3.new(26, 2, -24))

	local chestBill = Instance.new("BillboardGui")
	chestBill.Size = UDim2.fromScale(7, 2.2)
	chestBill.StudsOffset = Vector3.new(0, 3.8, 0)
	chestBill.AlwaysOnTop = false
	chestBill.Parent = rewardPlatform

	local chestText = Instance.new("TextLabel")
	chestText.Size = UDim2.fromScale(1, 1)
	chestText.BackgroundTransparency = 1
	chestText.Font = Enum.Font.GothamBlack
	chestText.Text = "✨ WARMUP BONUS: +25 COINS! ✨"
	chestText.TextColor3 = Color3.fromRGB(255, 228, 76)
	chestText.TextStrokeTransparency = 0.2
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

	-- West Wing (-X) Cosmetic Showcase Pedestals
	local showcasePedestals = {
		{ Pos = Vector3.new(-32, 1.5, -18), Color = Color3.fromRGB(56, 228, 255), Title = "⚡ GEARS & COILS" },
		{ Pos = Vector3.new(-32, 1.5, -4), Color = Color3.fromRGB(186, 68, 255), Title = "✨ AURAS & TRAILS" },
		{ Pos = Vector3.new(-32, 1.5, 10), Color = Color3.fromRGB(255, 198, 52), Title = "🐉 ORBITING PETS" },
	}
	for idx, ped in ipairs(showcasePedestals) do
		local cyl = makePart(lobbyFolder, {
			Name = `ShowcasePedestal_{idx}`,
			Shape = Enum.PartType.Cylinder,
			Size = Vector3.new(3, 7, 7),
			CFrame = CFrame.new(o + ped.Pos) * CFrame.Angles(0, 0, math.rad(90)),
			Color = ped.Color,
			Material = Enum.Material.Neon,
		})
		local bb = Instance.new("BillboardGui")
		bb.Size = UDim2.fromScale(6.5, 1.8)
		bb.StudsOffset = Vector3.new(0, 4.5, 0)
		bb.Parent = cyl

		local lbl = Instance.new("TextLabel")
		lbl.Size = UDim2.fromScale(1, 1)
		lbl.BackgroundTransparency = 1
		lbl.Font = Enum.Font.GothamBlack
		lbl.Text = ped.Title
		lbl.TextColor3 = ped.Color
		lbl.TextStrokeTransparency = 0.2
		lbl.TextScaled = true
		lbl.Parent = bb

		table.insert(lobbyInterestPoints, o + ped.Pos + Vector3.new(6, 1, 0))
	end
end

return LobbyBuilderService
