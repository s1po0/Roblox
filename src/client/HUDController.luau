--!strict
-- Sleek, responsive, zero-overlap Mobile & Desktop HUD for Solaris Surge.
-- Features:
-- - Automatic UIScale adapted to phone/tablet/PC ViewportSize so top widgets NEVER collide
-- - Clean vector coin & trophy badges (zero missing Android Unicode glyph boxes!)
-- - Context-aware Lobby vs Arena state: shows an instant "⚡ PLAY NOW / چوونە ناو یاری" button
--   when a round is active while the player is in the Lobby, and only shows ColorRoyale callouts inside the Arena
-- - Welcoming slide-in greeting banner on initial join

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared:WaitForChild("GameConfig"))
local Remotes = require(Shared:WaitForChild("Remotes"))
local VFXCatalog = require(Shared:WaitForChild("VFXCatalog"))

local CameraAndJuiceController = require(script.Parent:WaitForChild("CameraAndJuiceController"))
local SoundController = require(script.Parent:WaitForChild("SoundController"))

local HUDController = {}

local localPlayer = Players.LocalPlayer
local currentLang: "KU" | "EN" = "KU"
local latestPlayerData: any = nil
local latestRoundState: any = nil
local activeModalName: string? = nil
local modalToken = 0
local isSpinning = false

local function tr(key: string): string
	local dict: any = GameConfig.Strings[currentLang] or GameConfig.Strings.EN
	return dict[key] or (GameConfig.Strings.EN :: any)[key] or key
end

local function addCorner(inst: GuiObject, radius: number)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, radius)
	c.Parent = inst
end

local function addStroke(inst: GuiObject, color: Color3, thickness: number, transparency: number?)
	local s = Instance.new("UIStroke")
	s.Color = color
	s.Thickness = thickness
	s.Transparency = transparency or 0.3
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Parent = inst
	return s
end

local function styleButton(btn: TextButton, bgColor: Color3)
	btn.BackgroundColor3 = bgColor
	btn.AutoButtonColor = true
	btn.BorderSizePixel = 0
	btn.Font = Enum.Font.GothamBold
	btn.TextColor3 = Color3.fromRGB(246, 249, 255)
	addCorner(btn, 9)
	btn.MouseEnter:Connect(function()
		SoundController.hover()
	end)
end

local function isPlayerInLobby(): boolean
	local char = localPlayer.Character
	local root = if char then char:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
	if not root then
		return true
	end
	-- Sky Lobby is around Z = -245; Central Arena is around Z = 0
	return root.Position.Z < -145
end

function HUDController.init()
	local playerGui = localPlayer:WaitForChild("PlayerGui", 15) :: PlayerGui
	playerGui.ScreenOrientation = Enum.ScreenOrientation.LandscapeSensor

	local old = playerGui:FindFirstChild("SolarisHUD")
	if old then
		old:Destroy()
	end

	local screenGui = Instance.new("ScreenGui")
	screenGui.Name = "SolarisHUD"
	screenGui.ResetOnSpawn = false
	screenGui.IgnoreGuiInset = false
	screenGui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
	screenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	screenGui.Parent = playerGui

	-- Automatic viewport UIScale so phones, tablets & desktop monitors all get crisp non-overlapping spacing!
	local uiScale = Instance.new("UIScale")
	uiScale.Parent = screenGui

	local function updateResponsiveScale()
		local cam = workspace.CurrentCamera
		if not cam then
			return
		end
		local vp = cam.ViewportSize
		if vp.X > 0 and vp.Y > 0 then
			local scaleX = vp.X / 940
			local scaleY = vp.Y / 480
			uiScale.Scale = math.clamp(math.min(scaleX, scaleY), 0.68, 1.0)
		end
	end
	updateResponsiveScale()
	if workspace.CurrentCamera then
		workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(updateResponsiveScale)
	end
	workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(function()
		if workspace.CurrentCamera then
			updateResponsiveScale()
			workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(updateResponsiveScale)
		end
	end)

	-- 1. TOP-CENTER ROUND BANNER (Compact 296x56 — completely clear of left & right HUD!)
	local topBanner = Instance.new("Frame")
	topBanner.Name = "TopRoundBanner"
	topBanner.AnchorPoint = Vector2.new(0.5, 0)
	topBanner.Position = UDim2.new(0.5, 0, 0, 6)
	topBanner.Size = UDim2.fromOffset(296, 56)
	topBanner.BackgroundColor3 = Color3.fromRGB(16, 20, 34)
	topBanner.BackgroundTransparency = 0.08
	topBanner.BorderSizePixel = 0
	topBanner.Parent = screenGui
	addCorner(topBanner, 12)
	local topStroke = addStroke(topBanner, Color3.fromRGB(78, 192, 255), 1.6, 0.25)

	local phaseTitle = Instance.new("TextLabel")
	phaseTitle.Position = UDim2.fromOffset(12, 6)
	phaseTitle.Size = UDim2.new(1, -76, 0, 23)
	phaseTitle.BackgroundTransparency = 1
	phaseTitle.Font = Enum.Font.GothamBlack
	phaseTitle.TextXAlignment = Enum.TextXAlignment.Left
	phaseTitle.Text = "SOLARIS SURGE"
	phaseTitle.TextColor3 = Color3.fromRGB(110, 218, 255)
	phaseTitle.TextScaled = true
	phaseTitle.Parent = topBanner

	local subStatus = Instance.new("TextLabel")
	subStatus.Position = UDim2.fromOffset(12, 30)
	subStatus.Size = UDim2.new(1, -76, 0, 19)
	subStatus.BackgroundTransparency = 1
	subStatus.Font = Enum.Font.GothamMedium
	subStatus.TextXAlignment = Enum.TextXAlignment.Left
	subStatus.Text = "ئامادەبە بۆ سەرکەوتن..."
	subStatus.TextColor3 = Color3.fromRGB(196, 208, 236)
	subStatus.TextScaled = true
	subStatus.Parent = topBanner

	local timerBadge = Instance.new("TextLabel")
	timerBadge.AnchorPoint = Vector2.new(1, 0.5)
	timerBadge.Position = UDim2.new(1, -8, 0.5, 0)
	timerBadge.Size = UDim2.fromOffset(54, 40)
	timerBadge.BackgroundColor3 = Color3.fromRGB(26, 32, 52)
	timerBadge.Font = Enum.Font.GothamBlack
	timerBadge.Text = "--"
	timerBadge.TextColor3 = Color3.fromRGB(255, 255, 255)
	timerBadge.TextSize = 20
	timerBadge.Parent = topBanner
	addCorner(timerBadge, 9)

	-- Instant "PLAY NOW / چوونە ناو یاری" CTA Button (Shown when player is in Lobby during an active round!)
	local joinNowBtn = Instance.new("TextButton")
	joinNowBtn.Name = "JoinActiveRoundBtn"
	joinNowBtn.AnchorPoint = Vector2.new(0.5, 0)
	joinNowBtn.Position = UDim2.new(0.5, 0, 0, 68)
	joinNowBtn.Size = UDim2.fromOffset(224, 40)
	joinNowBtn.Text = "⚡ چوونە ناو یاری  •  PLAY NOW"
	joinNowBtn.TextSize = 15
	styleButton(joinNowBtn, Color3.fromRGB(32, 168, 108))
	addStroke(joinNowBtn, Color3.fromRGB(132, 255, 196), 1.8, 0.2)
	joinNowBtn.Visible = false
	joinNowBtn.Parent = screenGui

	joinNowBtn.Activated:Connect(function()
		SoundController.click()
		Remotes.get().JoinRoundEvent:FireServer()
	end)

	-- Target Color Callout Card (Shown ONLY when player is inside the ColorRoyale Arena!)
	local colorCallout = Instance.new("Frame")
	colorCallout.Name = "ColorRoyaleCallout"
	colorCallout.AnchorPoint = Vector2.new(0.5, 0)
	colorCallout.Position = UDim2.new(0.5, 0, 0, 68)
	colorCallout.Size = UDim2.fromOffset(248, 42)
	colorCallout.BackgroundColor3 = Color3.fromRGB(245, 54, 68)
	colorCallout.Visible = false
	colorCallout.Parent = screenGui
	addCorner(colorCallout, 10)
	addStroke(colorCallout, Color3.new(1, 1, 1), 2, 0.15)

	local colorCalloutText = Instance.new("TextLabel")
	colorCalloutText.AnchorPoint = Vector2.new(0.5, 0.5)
	colorCalloutText.Position = UDim2.fromScale(0.5, 0.5)
	colorCalloutText.Size = UDim2.new(1, -16, 0.78, 0)
	colorCalloutText.BackgroundTransparency = 1
	colorCalloutText.Font = Enum.Font.GothamBlack
	colorCalloutText.TextColor3 = Color3.fromRGB(16, 18, 26)
	colorCalloutText.TextScaled = true
	colorCalloutText.Parent = colorCallout

	-- 2. LEFT STATS CARD (Placed safely at Y=48 below Roblox Unibar, well above thumbstick, with vector badges!)
	local statsPill = Instance.new("Frame")
	statsPill.Name = "StatsPill"
	statsPill.Position = UDim2.fromOffset(10, 48)
	statsPill.Size = UDim2.fromOffset(168, 56)
	statsPill.BackgroundColor3 = Color3.fromRGB(16, 20, 34)
	statsPill.BackgroundTransparency = 0.1
	statsPill.BorderSizePixel = 0
	statsPill.Parent = screenGui
	addCorner(statsPill, 11)
	addStroke(statsPill, Color3.fromRGB(68, 178, 240), 1.4, 0.45)

	-- Crisp Vector Gold Coin Icon (never renders as missing glyph box on Android!)
	local coinDot = Instance.new("TextLabel")
	coinDot.Position = UDim2.fromOffset(9, 7)
	coinDot.Size = UDim2.fromOffset(20, 20)
	coinDot.BackgroundColor3 = Color3.fromRGB(245, 192, 42)
	coinDot.Font = Enum.Font.GothamBlack
	coinDot.Text = "$"
	coinDot.TextColor3 = Color3.fromRGB(36, 24, 6)
	coinDot.TextSize = 13
	coinDot.Parent = statsPill
	addCorner(coinDot, 10)

	local coinsLabel = Instance.new("TextLabel")
	coinsLabel.Position = UDim2.fromOffset(33, 6)
	coinsLabel.Size = UDim2.fromOffset(66, 22)
	coinsLabel.BackgroundTransparency = 1
	coinsLabel.Font = Enum.Font.GothamBlack
	coinsLabel.TextXAlignment = Enum.TextXAlignment.Left
	coinsLabel.Text = "150"
	coinsLabel.TextColor3 = Color3.fromRGB(255, 214, 68)
	coinsLabel.TextSize = 16
	coinsLabel.Parent = statsPill

	local winsLabel = Instance.new("TextLabel")
	winsLabel.Position = UDim2.fromOffset(100, 6)
	winsLabel.Size = UDim2.fromOffset(58, 22)
	winsLabel.BackgroundTransparency = 1
	winsLabel.Font = Enum.Font.GothamBlack
	winsLabel.TextXAlignment = Enum.TextXAlignment.Right
	winsLabel.Text = "★ 0"
	winsLabel.TextColor3 = Color3.fromRGB(98, 238, 162)
	winsLabel.TextSize = 15
	winsLabel.Parent = statsPill

	local rankLabel = Instance.new("TextLabel")
	rankLabel.Position = UDim2.fromOffset(10, 31)
	rankLabel.Size = UDim2.new(1, -20, 0, 19)
	rankLabel.BackgroundTransparency = 1
	rankLabel.Font = Enum.Font.GothamBold
	rankLabel.TextXAlignment = Enum.TextXAlignment.Left
	rankLabel.Text = "Lv.1 • تازەکار"
	rankLabel.TextColor3 = Color3.fromRGB(178, 194, 232)
	rankLabel.TextScaled = true
	rankLabel.Parent = statsPill

	-- 3. TOP-RIGHT COMPACT 2x3 QUICK DOCK (Only 148px wide — zero overlap with center banner!)
	local quickStrip = Instance.new("Frame")
	quickStrip.Name = "QuickStrip"
	quickStrip.AnchorPoint = Vector2.new(1, 0)
	quickStrip.Position = UDim2.new(1, -10, 0, 6)
	quickStrip.Size = UDim2.fromOffset(148, 104)
	quickStrip.BackgroundTransparency = 1
	quickStrip.Parent = screenGui

	local stripGrid = Instance.new("UIGridLayout")
	stripGrid.CellSize = UDim2.fromOffset(71, 31)
	stripGrid.CellPadding = UDim2.fromOffset(5, 5)
	stripGrid.FillDirectionMaxCells = 2
	stripGrid.HorizontalAlignment = Enum.HorizontalAlignment.Right
	stripGrid.SortOrder = Enum.SortOrder.LayoutOrder
	stripGrid.Parent = quickStrip

	local function makeQuickBtn(order: number, label: string, color: Color3): TextButton
		local b = Instance.new("TextButton")
		b.LayoutOrder = order
		b.Text = label
		b.TextScaled = true
		styleButton(b, color)
		b.Parent = quickStrip
		local pad = Instance.new("UIPadding")
		pad.PaddingLeft = UDim.new(0, 5)
		pad.PaddingRight = UDim.new(0, 5)
		pad.PaddingTop = UDim.new(0, 4)
		pad.PaddingBottom = UDim.new(0, 4)
		pad.Parent = b
		return b
	end

	local btnShop = makeQuickBtn(1, "فرۆشگا", Color3.fromRGB(34, 118, 214))
	local btnCosmetics = makeQuickBtn(2, "ئۆرا", Color3.fromRGB(122, 62, 204))
	local btnSpin = makeQuickBtn(3, "بەخت", Color3.fromRGB(208, 114, 34))
	local btnDaily = makeQuickBtn(4, "ڕۆژانە", Color3.fromRGB(34, 154, 98))
	local btnSpectate = makeQuickBtn(5, "سەیر", Color3.fromRGB(46, 58, 88))
	local btnLang = makeQuickBtn(6, "EN", Color3.fromRGB(38, 44, 68))

	-- Spectate Controls Pill
	local spectateBar = Instance.new("Frame")
	spectateBar.AnchorPoint = Vector2.new(0.5, 1)
	spectateBar.Position = UDim2.new(0.5, 0, 1, -14)
	spectateBar.Size = UDim2.fromOffset(264, 42)
	spectateBar.BackgroundColor3 = Color3.fromRGB(16, 20, 34)
	spectateBar.Visible = false
	spectateBar.Parent = screenGui
	addCorner(spectateBar, 11)
	addStroke(spectateBar, Color3.fromRGB(88, 206, 255), 1.4, 0.3)

	local specPrev = Instance.new("TextButton")
	specPrev.Position = UDim2.fromOffset(6, 5)
	specPrev.Size = UDim2.fromOffset(40, 32)
	specPrev.Text = "◀"
	specPrev.TextSize = 17
	styleButton(specPrev, Color3.fromRGB(36, 42, 66))
	specPrev.Parent = spectateBar

	local specNext = Instance.new("TextButton")
	specNext.AnchorPoint = Vector2.new(1, 0)
	specNext.Position = UDim2.new(1, -6, 0, 5)
	specNext.Size = UDim2.fromOffset(40, 32)
	specNext.Text = "▶"
	specNext.TextSize = 17
	styleButton(specNext, Color3.fromRGB(36, 42, 66))
	specNext.Parent = spectateBar

	local specNameLbl = Instance.new("TextLabel")
	specNameLbl.Position = UDim2.fromOffset(52, 0)
	specNameLbl.Size = UDim2.new(1, -104, 1, 0)
	specNameLbl.BackgroundTransparency = 1
	specNameLbl.Font = Enum.Font.GothamBold
	specNameLbl.Text = "Spectating..."
	specNameLbl.TextColor3 = Color3.fromRGB(238, 244, 255)
	specNameLbl.TextScaled = true
	specNameLbl.Parent = spectateBar

	-- 4. MAP VOTE OVERLAY (Appears cleanly below TopRoundBanner during MapVote!)
	local voteOverlay = Instance.new("Frame")
	voteOverlay.Name = "MapVotePanel"
	voteOverlay.AnchorPoint = Vector2.new(0.5, 0)
	voteOverlay.Position = UDim2.new(0.5, 0, 0, 68)
	voteOverlay.Size = UDim2.fromOffset(416, 84)
	voteOverlay.BackgroundTransparency = 1
	voteOverlay.Visible = false
	voteOverlay.Parent = screenGui

	local voteList = Instance.new("UIListLayout")
	voteList.FillDirection = Enum.FillDirection.Horizontal
	voteList.HorizontalAlignment = Enum.HorizontalAlignment.Center
	voteList.Padding = UDim.new(0, 7)
	voteList.Parent = voteOverlay

	local voteCards: { { Button: TextButton, Title: TextLabel, Count: TextLabel } } = {}
	for slot = 1, 3 do
		local card = Instance.new("TextButton")
		card.Name = `VoteCard_{slot}`
		card.Size = UDim2.fromOffset(132, 82)
		card.Text = ""
		styleButton(card, Color3.fromRGB(20, 25, 42))
		addStroke(card, Color3.fromRGB(72, 198, 255), 1.5, 0.3)
		card.Parent = voteOverlay

		local tLbl = Instance.new("TextLabel")
		tLbl.Position = UDim2.fromOffset(6, 7)
		tLbl.Size = UDim2.new(1, -12, 0, 40)
		tLbl.BackgroundTransparency = 1
		tLbl.Font = Enum.Font.GothamBlack
		tLbl.Text = "Arena"
		tLbl.TextColor3 = Color3.fromRGB(240, 246, 255)
		tLbl.TextScaled = true
		tLbl.Parent = card

		local cLbl = Instance.new("TextLabel")
		cLbl.Position = UDim2.fromOffset(6, 50)
		cLbl.Size = UDim2.new(1, -12, 0, 24)
		cLbl.BackgroundTransparency = 1
		cLbl.Font = Enum.Font.GothamBold
		cLbl.Text = "0 ⭐"
		cLbl.TextColor3 = Color3.fromRGB(255, 208, 68)
		cLbl.TextScaled = true
		cLbl.Parent = card

		card.Activated:Connect(function()
			SoundController.click()
			Remotes.get().VoteMapEvent:FireServer(slot)
		end)

		table.insert(voteCards, { Button = card, Title = tLbl, Count = cLbl })
	end

	-- 5. TOAST / WELCOME NOTIFICATION CARD
	local toastLabel = Instance.new("TextLabel")
	toastLabel.AnchorPoint = Vector2.new(0.5, 1)
	toastLabel.Position = UDim2.new(0.5, 0, 1, -18)
	toastLabel.Size = UDim2.fromOffset(340, 38)
	toastLabel.BackgroundColor3 = Color3.fromRGB(18, 23, 38)
	toastLabel.BackgroundTransparency = 0.06
	toastLabel.Font = Enum.Font.GothamBold
	toastLabel.TextColor3 = Color3.fromRGB(122, 228, 255)
	toastLabel.TextSize = 15
	toastLabel.Visible = false
	toastLabel.Parent = screenGui
	addCorner(toastLabel, 10)
	addStroke(toastLabel, Color3.fromRGB(82, 198, 255), 1.4, 0.25)

	local toastSeq = 0
	local function showToast(msg: string, color: Color3?)
		toastSeq += 1
		local mySeq = toastSeq
		toastLabel.Text = msg
		toastLabel.TextColor3 = color or Color3.fromRGB(255, 216, 78)
		toastLabel.Visible = true
		toastLabel.Position = UDim2.new(0.5, 0, 1, -4)
		TweenService:Create(toastLabel, TweenInfo.new(0.24, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
			Position = UDim2.new(0.5, 0, 1, -20),
		}):Play()
		task.delay(3.2, function()
			if toastSeq == mySeq then
				toastLabel.Visible = false
			end
		end)
	end

	-- Warm Welcome Greeting 1.2s after entering!
	task.delay(1.2, function()
		showToast(
			if currentLang == "KU"
				then "بەخێربێیت بۆ سۆلاریس! خۆت ئامادە بکە بۆ سەرکەوتن ✨"
				else "Welcome to Solaris Surge! Get ready to climb ✨",
			Color3.fromRGB(118, 232, 255)
		)
	end)

	-- 6. SINGLE-OWNER MODAL WINDOW
	local modalFrame = Instance.new("Frame")
	modalFrame.Name = "ModalWindow"
	modalFrame.AnchorPoint = Vector2.new(0.5, 0.5)
	modalFrame.Position = UDim2.fromScale(0.5, 0.54)
	modalFrame.Size = UDim2.fromOffset(456, 276)
	modalFrame.BackgroundColor3 = Color3.fromRGB(16, 20, 34)
	modalFrame.Active = true
	modalFrame.Visible = false
	modalFrame.SelectionGroup = true
	modalFrame.Parent = screenGui
	addCorner(modalFrame, 14)
	addStroke(modalFrame, Color3.fromRGB(78, 192, 255), 1.8, 0.25)

	local modalTitle = Instance.new("TextLabel")
	modalTitle.Position = UDim2.fromOffset(16, 9)
	modalTitle.Size = UDim2.new(1, -68, 0, 30)
	modalTitle.BackgroundTransparency = 1
	modalTitle.Font = Enum.Font.GothamBlack
	modalTitle.TextXAlignment = Enum.TextXAlignment.Left
	modalTitle.Text = "SHOP"
	modalTitle.TextColor3 = Color3.fromRGB(255, 208, 68)
	modalTitle.TextSize = 20
	modalTitle.Parent = modalFrame

	local closeBtn = Instance.new("TextButton")
	closeBtn.AnchorPoint = Vector2.new(1, 0)
	closeBtn.Position = UDim2.new(1, -10, 0, 8)
	closeBtn.Size = UDim2.fromOffset(34, 32)
	closeBtn.Text = "✕"
	closeBtn.TextSize = 17
	styleButton(closeBtn, Color3.fromRGB(186, 52, 68))
	closeBtn.Parent = modalFrame

	local modalBody = Instance.new("ScrollingFrame")
	modalBody.Position = UDim2.fromOffset(12, 46)
	modalBody.Size = UDim2.new(1, -24, 1, -56)
	modalBody.BackgroundTransparency = 1
	modalBody.BorderSizePixel = 0
	modalBody.ScrollBarThickness = 5
	modalBody.AutomaticCanvasSize = Enum.AutomaticSize.Y
	modalBody.CanvasSize = UDim2.fromOffset(0, 0)
	modalBody.Parent = modalFrame

	local function closeModal()
		modalToken += 1
		activeModalName = nil
		modalFrame.Visible = false
		GuiService.SelectedObject = nil
	end

	closeBtn.Activated:Connect(function()
		SoundController.click()
		closeModal()
	end)

	local function clearModalBody()
		for _, child in ipairs(modalBody:GetChildren()) do
			child:Destroy()
		end
		modalBody.CanvasPosition = Vector2.zero
	end

	local function populateItemsModal(categories: { string }, headerText: string)
		clearModalBody()
		modalTitle.Text = headerText

		local list = Instance.new("UIListLayout")
		list.Padding = UDim.new(0, 7)
		list.SortOrder = Enum.SortOrder.LayoutOrder
		list.VerticalAlignment = Enum.VerticalAlignment.Top
		list.Parent = modalBody

		local prof = if latestPlayerData then latestPlayerData.Profile else nil
		local owned = if prof then prof.OwnedItems else {}

		local order = 0
		for _, item in ipairs(GameConfig.ShopItems) do
			if table.find(categories, item.Category) then
				order += 1
				local row = Instance.new("Frame")
				row.LayoutOrder = order
				row.Size = UDim2.new(1, -10, 0, 58)
				row.BackgroundColor3 = Color3.fromRGB(24, 29, 46)
				row.BorderSizePixel = 0
				row.Parent = modalBody
				addCorner(row, 10)

				local swatch = Instance.new("Frame")
				swatch.Position = UDim2.fromOffset(8, 8)
				swatch.Size = UDim2.fromOffset(42, 42)
				swatch.BackgroundColor3 = item.Color
				swatch.Parent = row
				addCorner(swatch, 8)

				local itemName = Instance.new("TextLabel")
				itemName.Position = UDim2.fromOffset(58, 6)
				itemName.Size = UDim2.new(1, -176, 0, 22)
				itemName.BackgroundTransparency = 1
				itemName.Font = Enum.Font.GothamBlack
				itemName.TextXAlignment = Enum.TextXAlignment.Left
				itemName.Text = if currentLang == "KU" then item.NameKU else item.NameEN
				itemName.TextColor3 = Color3.fromRGB(242, 246, 255)
				itemName.TextScaled = true
				itemName.Parent = row

				local itemDesc = Instance.new("TextLabel")
				itemDesc.Position = UDim2.fromOffset(58, 30)
				itemDesc.Size = UDim2.new(1, -176, 0, 20)
				itemDesc.BackgroundTransparency = 1
				itemDesc.Font = Enum.Font.GothamMedium
				itemDesc.TextXAlignment = Enum.TextXAlignment.Left
				itemDesc.Text = if currentLang == "KU" then item.DescKU else item.DescEN
				itemDesc.TextColor3 = Color3.fromRGB(168, 182, 215)
				itemDesc.TextScaled = true
				itemDesc.Parent = row

				local isOwned = owned[item.Id] == true
				local isEquipped = prof
					and (prof.EquippedGear == item.Id or prof.EquippedTrail == item.Id or prof.EquippedPet == item.Id)

				local actionBtn = Instance.new("TextButton")
				actionBtn.AnchorPoint = Vector2.new(1, 0.5)
				actionBtn.Position = UDim2.new(1, -8, 0.5, 0)
				actionBtn.Size = UDim2.fromOffset(102, 38)
				if isEquipped then
					actionBtn.Text = tr("Equipped")
					styleButton(actionBtn, Color3.fromRGB(42, 162, 96))
				elseif isOwned then
					actionBtn.Text = tr("Equip")
					styleButton(actionBtn, Color3.fromRGB(48, 114, 218))
				else
					actionBtn.Text = `$ {item.Price}`
					styleButton(actionBtn, Color3.fromRGB(208, 126, 34))
				end
				actionBtn.TextSize = 14
				actionBtn.Parent = row

				actionBtn.Activated:Connect(function()
					SoundController.click()
					local targetId = if isEquipped
						then (if item.Category == "Gear"
							then "gear_none"
							elseif item.Category == "Trail" then "trail_none"
							else "pet_none")
						else item.Id

					local res = Remotes.get().ShopActionFunction:InvokeServer("BuyOrEquip", targetId)
					if type(res) == "table" and res.Ok then
						SoundController.play2D(VFXCatalog.Sounds.PurchaseSuccess, 0.55, 0.03)
						populateItemsModal(categories, headerText)
					elseif type(res) == "table" and res.Error == "NotEnoughCoins" then
						showToast(
							if currentLang == "KU" then "کۆینی پێویستت نییە!" else "Not enough Coins!",
							Color3.fromRGB(255, 92, 92)
						)
					end
				end)
			end
		end
	end

	local function populateSpinModal()
		clearModalBody()
		modalTitle.Text = if currentLang == "KU" then "خولاندنی بەخت" else "LUCKY SPIN WHEEL"

		local prof = if latestPlayerData then latestPlayerData.Profile else nil
		local freeSpins = if prof then prof.FreeSpins else 0

		local grid = Instance.new("UIGridLayout")
		grid.CellSize = UDim2.fromOffset(134, 62)
		grid.CellPadding = UDim2.fromOffset(7, 7)
		grid.FillDirectionMaxCells = 3
		grid.HorizontalAlignment = Enum.HorizontalAlignment.Center
		grid.Parent = modalBody

		local sliceFrames: { Frame } = {}
		for idx, slice in ipairs(GameConfig.SpinWheelRewards) do
			local card = Instance.new("Frame")
			card.LayoutOrder = idx
			card.BackgroundColor3 = Color3.fromRGB(24, 29, 46)
			card.Parent = modalBody
			addCorner(card, 10)
			addStroke(card, slice.Color, 1.6, 0.3)

			local lbl = Instance.new("TextLabel")
			lbl.AnchorPoint = Vector2.new(0.5, 0.5)
			lbl.Position = UDim2.fromScale(0.5, 0.5)
			lbl.Size = UDim2.new(1, -12, 0.72, 0)
			lbl.BackgroundTransparency = 1
			lbl.Font = Enum.Font.GothamBlack
			lbl.Text = if currentLang == "KU" then slice.LabelKU else slice.LabelEN
			lbl.TextColor3 = slice.Color
			lbl.TextScaled = true
			lbl.Parent = card

			table.insert(sliceFrames, card)
		end

		local spinBtn = Instance.new("TextButton")
		spinBtn.LayoutOrder = 99
		spinBtn.Text = if freeSpins > 0
			then (if currentLang == "KU" then `خۆڕایی ({freeSpins})` else `FREE SPIN ({freeSpins})`)
			else "SPIN • $ 200"
		spinBtn.TextScaled = true
		styleButton(spinBtn, Color3.fromRGB(224, 132, 36))
		spinBtn.Parent = modalBody

		spinBtn.Activated:Connect(function()
			if isSpinning then
				return
			end
			SoundController.click()
			isSpinning = true
			local res = Remotes.get().ShopActionFunction:InvokeServer("SpinWheel", nil)
			if type(res) == "table" and res.Ok then
				local targetIdx = tonumber(res.SliceIndex) or 1
				local totalSteps = 12 + targetIdx
				for step = 1, totalSteps do
					local highlightIdx = ((step - 1) % #sliceFrames) + 1
					for i, fr in ipairs(sliceFrames) do
						fr.BackgroundColor3 = if i == highlightIdx
							then Color3.fromRGB(68, 82, 132)
							else Color3.fromRGB(24, 29, 46)
					end
					SoundController.play2D(VFXCatalog.Sounds.SpinTick, 0.35, 0.08)
					task.wait(0.05 + step * 0.01)
				end
				SoundController.play2D(VFXCatalog.Sounds.VictoryFanfare, 0.55, 0.02)
				showToast(if currentLang == "KU" then tostring(res.LabelKU) else tostring(res.LabelEN))
				isSpinning = false
				if activeModalName == "Spin" then
					populateSpinModal()
				end
			else
				isSpinning = false
				showToast(
					if currentLang == "KU" then "٢٠٠ کۆینت پێویستە بۆ خولاندن!" else "Need 200 Coins to Spin!",
					Color3.fromRGB(255, 92, 92)
				)
			end
		end)
	end

	local function populateDailyModal()
		clearModalBody()
		modalTitle.Text = if currentLang == "KU" then "پاداشتی ڕۆژانە" else "7-DAY STREAK REWARDS"

		local daily = if latestPlayerData then latestPlayerData.Daily else { CanClaim = true, NextStreak = 1 }

		local grid = Instance.new("UIGridLayout")
		grid.CellSize = UDim2.fromOffset(98, 80)
		grid.CellPadding = UDim2.fromOffset(7, 7)
		grid.FillDirectionMaxCells = 4
		grid.HorizontalAlignment = Enum.HorizontalAlignment.Center
		grid.Parent = modalBody

		for _, rw in ipairs(GameConfig.DailyRewards) do
			local isCurrent = (rw.Day == daily.NextStreak)
			local card = Instance.new("Frame")
			card.LayoutOrder = rw.Day
			card.BackgroundColor3 = if isCurrent then Color3.fromRGB(38, 58, 48) else Color3.fromRGB(24, 29, 46)
			card.Parent = modalBody
			addCorner(card, 10)
			addStroke(
				card,
				if isCurrent then Color3.fromRGB(82, 232, 142) else Color3.fromRGB(62, 72, 106),
				if isCurrent then 2.0 else 1.2,
				0.25
			)

			local dayLbl = Instance.new("TextLabel")
			dayLbl.Position = UDim2.fromOffset(4, 5)
			dayLbl.Size = UDim2.new(1, -8, 0, 20)
			dayLbl.BackgroundTransparency = 1
			dayLbl.Font = Enum.Font.GothamBlack
			dayLbl.Text = if currentLang == "KU" then `ڕۆژی {rw.Day}` else `DAY {rw.Day}`
			dayLbl.TextColor3 = Color3.fromRGB(255, 208, 68)
			dayLbl.TextScaled = true
			dayLbl.Parent = card

			local amtLbl = Instance.new("TextLabel")
			amtLbl.Position = UDim2.fromOffset(4, 28)
			amtLbl.Size = UDim2.new(1, -8, 0, 44)
			amtLbl.BackgroundTransparency = 1
			amtLbl.Font = Enum.Font.GothamBold
			amtLbl.Text = `$ +{rw.Coins}\nSpin +{rw.Spins}`
			amtLbl.TextColor3 = Color3.fromRGB(232, 240, 255)
			amtLbl.TextScaled = true
			amtLbl.Parent = card
		end

		local claimBtn = Instance.new("TextButton")
		claimBtn.LayoutOrder = 99
		claimBtn.Text = if daily.CanClaim then tr("Claim") else tr("Claimed")
		claimBtn.TextScaled = true
		styleButton(
			claimBtn,
			if daily.CanClaim then Color3.fromRGB(40, 176, 102) else Color3.fromRGB(58, 64, 84)
		)
		claimBtn.Parent = modalBody

		claimBtn.Activated:Connect(function()
			if not daily.CanClaim then
				return
			end
			SoundController.click()
			local res = Remotes.get().ShopActionFunction:InvokeServer("ClaimDaily", nil)
			if type(res) == "table" and res.Ok then
				SoundController.play2D(VFXCatalog.Sounds.VictoryFanfare, 0.55, 0.02)
				showToast(
					if currentLang == "KU"
						then `+{res.Coins} کۆین و +{res.Spins} خولاندن وەرگیرا!`
						else `Claimed +{res.Coins} Coins & +{res.Spins} Spin!`
				)
				populateDailyModal()
			end
		end)
	end

	local function openOrToggleModal(name: string)
		if activeModalName == name and modalFrame.Visible then
			closeModal()
			return
		end
		modalToken += 1
		local myToken = modalToken
		activeModalName = name
		modalFrame.Visible = true
		modalFrame.Position = UDim2.fromScale(0.5, 0.58)
		TweenService:Create(modalFrame, TweenInfo.new(0.2, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
			Position = UDim2.fromScale(0.5, 0.53),
		}):Play()

		if myToken ~= modalToken then
			return
		end
		if name == "Shop" then
			populateItemsModal({ "Gear" }, if currentLang == "KU" then "فرۆشگای ئامێرەکان" else "GEAR & ABILITY SHOP")
		elseif name == "Cosmetics" then
			populateItemsModal({ "Trail", "Pet" }, if currentLang == "KU" then "ئۆرا و یاوەرەکان" else "AURAS, TRAILS & PETS")
		elseif name == "Spin" then
			populateSpinModal()
		elseif name == "Daily" then
			populateDailyModal()
		end
	end

	local function refreshRoundBannerFromState(state: any)
		if type(state) ~= "table" then
			return
		end
		local phase = state.Phase
		local inLobby = isPlayerInLobby()

		timerBadge.Text = tostring(state.TimeLeft or "--")
		voteOverlay.Visible = (phase == "MapVote")
		colorCallout.Visible = (phase == "ActiveColorRoyale" and not inLobby)
		joinNowBtn.Visible = ((phase == "ActiveTower" or phase == "ActiveColorRoyale") and inLobby)

		if joinNowBtn.Visible then
			joinNowBtn.Text = if currentLang == "KU"
				then "⚡ چوونە ناو یاری  •  PLAY NOW"
				else "⚡ PLAY NOW  •  JOIN ROUND"
		end

		if phase == "Intermission" then
			phaseTitle.Text = tr("Intermission")
			subStatus.Text = if currentLang == "KU"
				then "مەشق بکە یان ئامێر هەڵبژێرە!"
				else "Warm up or pick your gear!"
			topStroke.Color = Color3.fromRGB(78, 192, 255)
		elseif phase == "MapVote" then
			phaseTitle.Text = tr("VotePrompt")
			subStatus.Text = if currentLang == "KU"
				then "مەپی دڵخوازت هەڵبژێرە"
				else "Pick the next arena!"
			topStroke.Color = Color3.fromRGB(162, 98, 255)

			if type(state.VoteOptions) == "table" then
				for idx, opt in ipairs(state.VoteOptions) do
					local card = voteCards[idx]
					if card and opt then
						card.Title.Text = if currentLang == "KU" then opt.NameKU else opt.NameEN
						card.Count.Text = `{opt.Votes} ⭐`
					end
				end
			end
		elseif phase == "Countdown" then
			CameraAndJuiceController.stopSpectating()
			spectateBar.Visible = false
			closeModal()

			phaseTitle.Text = tr("GetReady")
			local mName = if currentLang == "KU" then state.MapNameKU else state.MapNameEN
			local cName = if currentLang == "KU" then state.ChaosNameKU else state.ChaosNameEN
			subStatus.Text = `{mName} • {cName}`
			topStroke.Color = Color3.fromRGB(255, 204, 68)
		elseif phase == "ActiveTower" then
			if inLobby then
				phaseTitle.Text = if currentLang == "KU" then "خولێک لە ئارادایە!" else "ROUND IN PROGRESS"
				subStatus.Text = if currentLang == "KU"
					then `زیندوو: {state.AliveCount} • کلیک لە دوگمەی سەوز بکە!`
					else `Alive: {state.AliveCount} • Tap PLAY NOW below!`
				topStroke.Color = Color3.fromRGB(58, 214, 142)
			else
				phaseTitle.Text = if currentLang == "KU" then state.ChaosNameKU else state.ChaosNameEN
				subStatus.Text = if currentLang == "KU"
					then `لاڤا: {state.LavaHeight}m / {state.SummitHeight}m • زیندوو: {state.AliveCount}`
					else `Lava: {state.LavaHeight}m / {state.SummitHeight}m • Alive: {state.AliveCount}`
				topStroke.Color = Color3.fromRGB(245, 96, 56)
			end
		elseif phase == "ActiveColorRoyale" then
			if inLobby then
				phaseTitle.Text = if currentLang == "KU" then `شەپۆلی {state.Wave}/{state.TotalWaves}` else `WAVE {state.Wave}/{state.TotalWaves}`
				subStatus.Text = if currentLang == "KU"
					then `زیندوو: {state.AliveCount} • کلیک بکە بۆ بەشداریکردن!`
					else `Alive: {state.AliveCount} • Tap PLAY NOW to join!`
				topStroke.Color = Color3.fromRGB(58, 214, 142)
			else
				phaseTitle.Text = `WAVE {state.Wave}/{state.TotalWaves}`
				subStatus.Text = if currentLang == "KU"
					then `زیندوو: {state.AliveCount}`
					else `Survivors: {state.AliveCount}`
				local rgb = state.TargetColorRGB or { 255, 80, 80 }
				colorCallout.BackgroundColor3 = Color3.fromRGB(rgb[1], rgb[2], rgb[3])
				local cLabel = if currentLang == "KU" then state.TargetColorKU else state.TargetColorEN
				colorCalloutText.Text = `{tr("ColorStandOn")} {cLabel}!`
			end
		elseif phase == "Celebration" then
			CameraAndJuiceController.stopSpectating()
			spectateBar.Visible = false
			local winners = if type(state.WinnerNames) == "table" then state.WinnerNames else {}
			if #winners > 0 then
				phaseTitle.Text = `★ {tr("VictoryTitle")}`
				subStatus.Text = table.concat(winners, ", ")
				topStroke.Color = Color3.fromRGB(255, 212, 68)
			else
				phaseTitle.Text = tr("NoSurvivors")
				subStatus.Text = if currentLang == "KU" then "خولی داهاتوو دەست پێ دەکات..." else "Next round starting soon..."
				topStroke.Color = Color3.fromRGB(242, 82, 82)
			end
		end
	end

	local function refreshLanguageButtons()
		btnShop.Text = tr("ShopBtn")
		btnCosmetics.Text = if currentLang == "KU" then "ئۆرا" else "Auras"
		btnSpin.Text = tr("SpinBtn")
		btnDaily.Text = tr("DailyBtn")
		btnSpectate.Text = if currentLang == "KU" then "سەیر" else "Watch"
		btnLang.Text = if currentLang == "KU" then "EN" else "کوردی"

		if latestPlayerData then
			local rankText = if currentLang == "KU" then latestPlayerData.RankKU else latestPlayerData.RankEN
			rankLabel.Text = `Lv.{latestPlayerData.Level} • {rankText}`
		end
		if latestRoundState then
			refreshRoundBannerFromState(latestRoundState)
		end
	end

	btnShop.Activated:Connect(function()
		SoundController.click()
		openOrToggleModal("Shop")
	end)
	btnCosmetics.Activated:Connect(function()
		SoundController.click()
		openOrToggleModal("Cosmetics")
	end)
	btnSpin.Activated:Connect(function()
		SoundController.click()
		openOrToggleModal("Spin")
	end)
	btnDaily.Activated:Connect(function()
		SoundController.click()
		openOrToggleModal("Daily")
	end)

	btnSpectate.Activated:Connect(function()
		SoundController.click()
		if CameraAndJuiceController.isSpectating() then
			CameraAndJuiceController.stopSpectating()
			spectateBar.Visible = false
		else
			local name = CameraAndJuiceController.cycleSpectate(0)
			if name then
				spectateBar.Visible = true
				specNameLbl.Text = `👁 {name}`
			else
				showToast(
					if currentLang == "KU" then "کەس لە ناو گۆڕەپان نییە!" else "No active climbers right now!",
					Color3.fromRGB(168, 198, 255)
				)
			end
		end
	end)

	specPrev.Activated:Connect(function()
		SoundController.click()
		local name = CameraAndJuiceController.cycleSpectate(-1)
		if name then
			specNameLbl.Text = `👁 {name}`
		end
	end)
	specNext.Activated:Connect(function()
		SoundController.click()
		local name = CameraAndJuiceController.cycleSpectate(1)
		if name then
			specNameLbl.Text = `👁 {name}`
		end
	end)

	btnLang.Activated:Connect(function()
		SoundController.click()
		currentLang = if currentLang == "KU" then "EN" else "KU"
		Remotes.get().LanguageEvent:FireServer(currentLang)
		refreshLanguageButtons()
		if activeModalName then
			local reopen = activeModalName
			activeModalName = nil
			openOrToggleModal(reopen)
		end
	end)

	-- Re-check Lobby vs Arena position every 0.4s so Join button / Color banner update instantly upon teleporting!
	local posAccum = 0
	RunService.Heartbeat:Connect(function(dt)
		posAccum += dt
		if posAccum >= 0.4 then
			posAccum = 0
			if latestRoundState then
				refreshRoundBannerFromState(latestRoundState)
			end
		end
	end)

	local remotes = Remotes.get()

	remotes.PlayerDataEvent.OnClientEvent:Connect(function(data: any)
		if type(data) ~= "table" or type(data.Profile) ~= "table" then
			return
		end
		latestPlayerData = data
		local prof = data.Profile
		if prof.Language == "KU" or prof.Language == "EN" then
			currentLang = prof.Language
		end
		coinsLabel.Text = tostring(prof.Coins)
		winsLabel.Text = `★ {prof.Wins}`
		refreshLanguageButtons()
	end)

	remotes.ToastNotifyEvent.OnClientEvent:Connect(function(payload: any)
		if type(payload) ~= "table" then
			return
		end
		local msg = if currentLang == "KU" then tostring(payload.TextKU or payload.TextEN) else tostring(payload.TextEN)
		showToast(msg)
	end)

	remotes.RoundStateEvent.OnClientEvent:Connect(function(state: any)
		if type(state) ~= "table" then
			return
		end
		local prevPhase = if latestRoundState then latestRoundState.Phase else nil
		latestRoundState = state

		if state.Phase == "Countdown" then
			SoundController.play2D(VFXCatalog.Sounds.CountdownTick, 0.35, 0.02)
			if state.TimeLeft == 1 then
				task.delay(0.95, function()
					SoundController.play2D(VFXCatalog.Sounds.RoundStartHorn, 0.5, 0.01)
				end)
			end
		elseif state.Phase == "ActiveColorRoyale" and not isPlayerInLobby() and prevPhase ~= "ActiveColorRoyale" then
			SoundController.play2D(VFXCatalog.Sounds.TileWarning, 0.25, 0.04)
		end

		refreshRoundBannerFromState(state)
	end)

	refreshLanguageButtons()
end

return HUDController
