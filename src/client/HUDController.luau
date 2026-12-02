--!strict
-- Mobile-safe, Gamepad-clean, Bilingual (Kurdish KU + English EN) Neon HUD & Modal Controller.
-- Follows roblox-ui rules:
-- - CoreUISafeInsets ScreenGui with plain Frame roots (zero blurry permanent CanvasGroup)
-- - Avoids mobile lower-left thumbstick & lower-right jump button zones completely
-- - Single modal window owner with cancellation token & GuiService.SelectedObject cleanup on close

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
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
	s.Transparency = transparency or 0.25
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Parent = inst
	return s
end

local function styleButton(btn: TextButton, bgColor: Color3)
	btn.BackgroundColor3 = bgColor
	btn.AutoButtonColor = true
	btn.BorderSizePixel = 0
	btn.Font = Enum.Font.GothamBold
	btn.TextColor3 = Color3.fromRGB(248, 250, 255)
	addCorner(btn, 10)
	btn.MouseEnter:Connect(function()
		SoundController.hover()
	end)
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

	-- 1. TOP-CENTER ROUND BANNER (Safe on mobile, tablet, PC & console!)
	local topBanner = Instance.new("Frame")
	topBanner.Name = "TopRoundBanner"
	topBanner.AnchorPoint = Vector2.new(0.5, 0)
	topBanner.Position = UDim2.new(0.5, 0, 0, 6)
	topBanner.Size = UDim2.fromOffset(340, 66)
	topBanner.BackgroundColor3 = Color3.fromRGB(16, 18, 30)
	topBanner.BackgroundTransparency = 0.1
	topBanner.BorderSizePixel = 0
	topBanner.Parent = screenGui
	addCorner(topBanner, 14)
	local topStroke = addStroke(topBanner, Color3.fromRGB(255, 162, 48), 2, 0.2)

	local phaseTitle = Instance.new("TextLabel")
	phaseTitle.Position = UDim2.fromOffset(12, 6)
	phaseTitle.Size = UDim2.new(1, -88, 0, 26)
	phaseTitle.BackgroundTransparency = 1
	phaseTitle.Font = Enum.Font.GothamBlack
	phaseTitle.TextXAlignment = Enum.TextXAlignment.Left
	phaseTitle.Text = "SOLARIS SURGE"
	phaseTitle.TextColor3 = Color3.fromRGB(255, 198, 64)
	phaseTitle.TextScaled = true
	phaseTitle.Parent = topBanner

	local subStatus = Instance.new("TextLabel")
	subStatus.Position = UDim2.fromOffset(12, 34)
	subStatus.Size = UDim2.new(1, -88, 0, 22)
	subStatus.BackgroundTransparency = 1
	subStatus.Font = Enum.Font.GothamMedium
	subStatus.TextXAlignment = Enum.TextXAlignment.Left
	subStatus.Text = "Waiting for players..."
	subStatus.TextColor3 = Color3.fromRGB(198, 210, 240)
	subStatus.TextScaled = true
	subStatus.Parent = topBanner

	local timerBadge = Instance.new("TextLabel")
	timerBadge.AnchorPoint = Vector2.new(1, 0.5)
	timerBadge.Position = UDim2.new(1, -10, 0.5, 0)
	timerBadge.Size = UDim2.fromOffset(66, 46)
	timerBadge.BackgroundColor3 = Color3.fromRGB(28, 32, 52)
	timerBadge.Font = Enum.Font.GothamBlack
	timerBadge.Text = "--"
	timerBadge.TextColor3 = Color3.fromRGB(255, 255, 255)
	timerBadge.TextSize = 22
	timerBadge.Parent = topBanner
	addCorner(timerBadge, 10)

	-- Giant Target Color Callout Card (Visible only during Hyper Color-Block Royale!)
	local colorCallout = Instance.new("Frame")
	colorCallout.Name = "ColorRoyaleCallout"
	colorCallout.AnchorPoint = Vector2.new(0.5, 0)
	colorCallout.Position = UDim2.new(0.5, 0, 0, 78)
	colorCallout.Size = UDim2.fromOffset(270, 48)
	colorCallout.BackgroundColor3 = Color3.fromRGB(245, 54, 68)
	colorCallout.Visible = false
	colorCallout.Parent = screenGui
	addCorner(colorCallout, 12)
	addStroke(colorCallout, Color3.new(1, 1, 1), 2.5, 0.1)

	local colorCalloutText = Instance.new("TextLabel")
	colorCalloutText.Size = UDim2.fromScale(1, 1)
	colorCalloutText.BackgroundTransparency = 1
	colorCalloutText.Font = Enum.Font.GothamBlack
	colorCalloutText.TextColor3 = Color3.fromRGB(16, 16, 24)
	colorCalloutText.TextScaled = true
	colorCalloutText.Parent = colorCallout

	-- 2. TOP-LEFT STATS & TOP-RIGHT ACTION BAR (Completely clear of mobile thumbstick & jump button!)
	local statsPill = Instance.new("Frame")
	statsPill.Name = "StatsPill"
	statsPill.Position = UDim2.fromOffset(8, 6)
	statsPill.Size = UDim2.fromOffset(195, 62)
	statsPill.BackgroundColor3 = Color3.fromRGB(16, 18, 30)
	statsPill.BackgroundTransparency = 0.12
	statsPill.BorderSizePixel = 0
	statsPill.Parent = screenGui
	addCorner(statsPill, 12)
	addStroke(statsPill, Color3.fromRGB(72, 198, 255), 1.5, 0.4)

	local coinsLabel = Instance.new("TextLabel")
	coinsLabel.Position = UDim2.fromOffset(10, 6)
	coinsLabel.Size = UDim2.fromOffset(92, 24)
	coinsLabel.BackgroundTransparency = 1
	coinsLabel.Font = Enum.Font.GothamBlack
	coinsLabel.TextXAlignment = Enum.TextXAlignment.Left
	coinsLabel.Text = "🪙 150"
	coinsLabel.TextColor3 = Color3.fromRGB(255, 214, 58)
	coinsLabel.TextScaled = true
	coinsLabel.Parent = statsPill

	local winsLabel = Instance.new("TextLabel")
	winsLabel.Position = UDim2.fromOffset(106, 6)
	winsLabel.Size = UDim2.fromOffset(80, 24)
	winsLabel.BackgroundTransparency = 1
	winsLabel.Font = Enum.Font.GothamBlack
	winsLabel.TextXAlignment = Enum.TextXAlignment.Right
	winsLabel.Text = "🏆 0"
	winsLabel.TextColor3 = Color3.fromRGB(98, 245, 162)
	winsLabel.TextScaled = true
	winsLabel.Parent = statsPill

	local rankLabel = Instance.new("TextLabel")
	rankLabel.Position = UDim2.fromOffset(10, 32)
	rankLabel.Size = UDim2.new(1, -20, 0, 22)
	rankLabel.BackgroundTransparency = 1
	rankLabel.Font = Enum.Font.GothamBold
	rankLabel.TextXAlignment = Enum.TextXAlignment.Left
	rankLabel.Text = "Lv.1 • Solar Rookie"
	rankLabel.TextColor3 = Color3.fromRGB(184, 198, 236)
	rankLabel.TextScaled = true
	rankLabel.Parent = statsPill

	-- Top-Right Compact Button Strip (Safe above jump button on phones!)
	local quickStrip = Instance.new("Frame")
	quickStrip.Name = "QuickStrip"
	quickStrip.AnchorPoint = Vector2.new(1, 0)
	quickStrip.Position = UDim2.new(1, -8, 0, 6)
	quickStrip.Size = UDim2.fromOffset(238, 72)
	quickStrip.BackgroundTransparency = 1
	quickStrip.Parent = screenGui

	local stripGrid = Instance.new("UIGridLayout")
	stripGrid.CellSize = UDim2.fromOffset(75, 33)
	stripGrid.CellPadding = UDim2.fromOffset(5, 5)
	stripGrid.FillDirectionMaxCells = 3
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

	local btnShop = makeQuickBtn(1, "🛒 فرۆشگا", Color3.fromRGB(36, 128, 235))
	local btnCosmetics = makeQuickBtn(2, "✨ ئۆرا", Color3.fromRGB(142, 62, 232))
	local btnSpin = makeQuickBtn(3, "🎡 بەخت", Color3.fromRGB(228, 122, 34))
	local btnDaily = makeQuickBtn(4, "🎁 ڕۆژانە", Color3.fromRGB(34, 168, 108))
	local btnSpectate = makeQuickBtn(5, "👁️ سەیر", Color3.fromRGB(52, 64, 96))
	local btnLang = makeQuickBtn(6, "🌐 EN", Color3.fromRGB(44, 48, 72))

	-- Spectate Controls Pill (shown when spectating)
	local spectateBar = Instance.new("Frame")
	spectateBar.AnchorPoint = Vector2.new(0.5, 1)
	spectateBar.Position = UDim2.new(0.5, 0, 1, -14)
	spectateBar.Size = UDim2.fromOffset(280, 44)
	spectateBar.BackgroundColor3 = Color3.fromRGB(18, 20, 34)
	spectateBar.Visible = false
	spectateBar.Parent = screenGui
	addCorner(spectateBar, 12)
	addStroke(spectateBar, Color3.fromRGB(88, 214, 255), 1.5, 0.25)

	local specPrev = Instance.new("TextButton")
	specPrev.Position = UDim2.fromOffset(6, 5)
	specPrev.Size = UDim2.fromOffset(42, 34)
	specPrev.Text = "◀"
	specPrev.TextSize = 18
	styleButton(specPrev, Color3.fromRGB(38, 44, 68))
	specPrev.Parent = spectateBar

	local specNext = Instance.new("TextButton")
	specNext.AnchorPoint = Vector2.new(1, 0)
	specNext.Position = UDim2.new(1, -6, 0, 5)
	specNext.Size = UDim2.fromOffset(42, 34)
	specNext.Text = "▶"
	specNext.TextSize = 18
	styleButton(specNext, Color3.fromRGB(38, 44, 68))
	specNext.Parent = spectateBar

	local specNameLbl = Instance.new("TextLabel")
	specNameLbl.Position = UDim2.fromOffset(54, 0)
	specNameLbl.Size = UDim2.new(1, -108, 1, 0)
	specNameLbl.BackgroundTransparency = 1
	specNameLbl.Font = Enum.Font.GothamBold
	specNameLbl.Text = "Spectating..."
	specNameLbl.TextColor3 = Color3.fromRGB(240, 246, 255)
	specNameLbl.TextScaled = true
	specNameLbl.Parent = spectateBar

	-- 3. MAP VOTE OVERLAY (Appears center-top during MapVote phase!)
	local voteOverlay = Instance.new("Frame")
	voteOverlay.Name = "MapVotePanel"
	voteOverlay.AnchorPoint = Vector2.new(0.5, 0)
	voteOverlay.Position = UDim2.new(0.5, 0, 0, 80)
	voteOverlay.Size = UDim2.fromOffset(450, 96)
	voteOverlay.BackgroundTransparency = 1
	voteOverlay.Visible = false
	voteOverlay.Parent = screenGui

	local voteList = Instance.new("UIListLayout")
	voteList.FillDirection = Enum.FillDirection.Horizontal
	voteList.HorizontalAlignment = Enum.HorizontalAlignment.Center
	voteList.Padding = UDim.new(0, 8)
	voteList.Parent = voteOverlay

	local voteCards: { { Button: TextButton, Title: TextLabel, Count: TextLabel } } = {}
	for slot = 1, 3 do
		local card = Instance.new("TextButton")
		card.Name = `VoteCard_{slot}`
		card.Size = UDim2.fromOffset(142, 92)
		card.Text = ""
		styleButton(card, Color3.fromRGB(20, 24, 40))
		addStroke(card, Color3.fromRGB(68, 212, 255), 1.8, 0.25)
		card.Parent = voteOverlay

		local tLbl = Instance.new("TextLabel")
		tLbl.Position = UDim2.fromOffset(6, 8)
		tLbl.Size = UDim2.new(1, -12, 0, 44)
		tLbl.BackgroundTransparency = 1
		tLbl.Font = Enum.Font.GothamBlack
		tLbl.Text = "Arena"
		tLbl.TextColor3 = Color3.fromRGB(244, 248, 255)
		tLbl.TextScaled = true
		tLbl.Parent = card

		local cLbl = Instance.new("TextLabel")
		cLbl.Position = UDim2.fromOffset(6, 56)
		cLbl.Size = UDim2.new(1, -12, 0, 28)
		cLbl.BackgroundTransparency = 1
		cLbl.Font = Enum.Font.GothamBold
		cLbl.Text = "0 Votes"
		cLbl.TextColor3 = Color3.fromRGB(255, 212, 58)
		cLbl.TextScaled = true
		cLbl.Parent = card

		card.Activated:Connect(function()
			SoundController.click()
			Remotes.get().VoteMapEvent:FireServer(slot)
		end)

		table.insert(voteCards, { Button = card, Title = tLbl, Count = cLbl })
	end

	-- 4. TOAST NOTIFICATION CONTAINER
	local toastLabel = Instance.new("TextLabel")
	toastLabel.AnchorPoint = Vector2.new(0.5, 0)
	toastLabel.Position = UDim2.new(0.5, 0, 0, 132)
	toastLabel.Size = UDim2.fromOffset(360, 40)
	toastLabel.BackgroundColor3 = Color3.fromRGB(22, 26, 44)
	toastLabel.BackgroundTransparency = 0.08
	toastLabel.Font = Enum.Font.GothamBlack
	toastLabel.TextColor3 = Color3.fromRGB(255, 224, 72)
	toastLabel.TextScaled = true
	toastLabel.Visible = false
	toastLabel.Parent = screenGui
	addCorner(toastLabel, 10)
	addStroke(toastLabel, Color3.fromRGB(255, 206, 56), 1.5, 0.2)

	local toastSeq = 0
	local function showToast(msg: string, color: Color3?)
		toastSeq += 1
		local mySeq = toastSeq
		toastLabel.Text = msg
		toastLabel.TextColor3 = color or Color3.fromRGB(255, 224, 72)
		toastLabel.Visible = true
		toastLabel.Position = UDim2.new(0.5, 0, 0, 146)
		TweenService:Create(toastLabel, TweenInfo.new(0.22, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
			Position = UDim2.new(0.5, 0, 0, 130),
		}):Play()
		task.delay(2.8, function()
			if toastSeq == mySeq then
				toastLabel.Visible = false
			end
		end)
	end

	-- 5. SINGLE-OWNER MODAL WINDOW (Shop / Trails & Pets / Spin Wheel / Daily Rewards)
	local modalFrame = Instance.new("Frame")
	modalFrame.Name = "ModalWindow"
	modalFrame.AnchorPoint = Vector2.new(0.5, 0.5)
	modalFrame.Position = UDim2.fromScale(0.5, 0.54)
	modalFrame.Size = UDim2.fromOffset(480, 290)
	modalFrame.BackgroundColor3 = Color3.fromRGB(16, 18, 32)
	modalFrame.Active = true -- Prevents clicks passing through per roblox-ui!
	modalFrame.Visible = false
	modalFrame.SelectionGroup = true
	modalFrame.Parent = screenGui
	addCorner(modalFrame, 16)
	addStroke(modalFrame, Color3.fromRGB(88, 198, 255), 2, 0.2)

	local modalTitle = Instance.new("TextLabel")
	modalTitle.Position = UDim2.fromOffset(18, 10)
	modalTitle.Size = UDim2.new(1, -70, 0, 32)
	modalTitle.BackgroundTransparency = 1
	modalTitle.Font = Enum.Font.GothamBlack
	modalTitle.TextXAlignment = Enum.TextXAlignment.Left
	modalTitle.Text = "SHOP"
	modalTitle.TextColor3 = Color3.fromRGB(255, 208, 62)
	modalTitle.TextSize = 22
	modalTitle.Parent = modalFrame

	local closeBtn = Instance.new("TextButton")
	closeBtn.AnchorPoint = Vector2.new(1, 0)
	closeBtn.Position = UDim2.new(1, -10, 0, 8)
	closeBtn.Size = UDim2.fromOffset(36, 34)
	closeBtn.Text = "✕"
	closeBtn.TextSize = 18
	styleButton(closeBtn, Color3.fromRGB(196, 52, 68))
	closeBtn.Parent = modalFrame

	local modalBody = Instance.new("ScrollingFrame")
	modalBody.Position = UDim2.fromOffset(14, 50)
	modalBody.Size = UDim2.new(1, -28, 1, -62)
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
		GuiService.SelectedObject = nil -- Crucial gamepad fix per roblox-ui!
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
		list.Padding = UDim.new(0, 8)
		list.SortOrder = Enum.SortOrder.LayoutOrder
		list.VerticalAlignment = Enum.VerticalAlignment.Top -- Never Center in ScrollingFrame per roblox-ui!
		list.Parent = modalBody

		local prof = if latestPlayerData then latestPlayerData.Profile else nil
		local owned = if prof then prof.OwnedItems else {}

		local order = 0
		for _, item in ipairs(GameConfig.ShopItems) do
			if table.find(categories, item.Category) then
				order += 1
				local row = Instance.new("Frame")
				row.LayoutOrder = order
				row.Size = UDim2.new(1, -10, 0, 62)
				row.BackgroundColor3 = Color3.fromRGB(24, 28, 46)
				row.BorderSizePixel = 0
				row.Parent = modalBody
				addCorner(row, 10)

				local swatch = Instance.new("Frame")
				swatch.Position = UDim2.fromOffset(8, 8)
				swatch.Size = UDim2.fromOffset(46, 46)
				swatch.BackgroundColor3 = item.Color
				swatch.Parent = row
				addCorner(swatch, 8)

				local itemName = Instance.new("TextLabel")
				itemName.Position = UDim2.fromOffset(64, 7)
				itemName.Size = UDim2.new(1, -186, 0, 24)
				itemName.BackgroundTransparency = 1
				itemName.Font = Enum.Font.GothamBlack
				itemName.TextXAlignment = Enum.TextXAlignment.Left
				itemName.Text = if currentLang == "KU" then item.NameKU else item.NameEN
				itemName.TextColor3 = Color3.fromRGB(244, 248, 255)
				itemName.TextScaled = true
				itemName.Parent = row

				local itemDesc = Instance.new("TextLabel")
				itemDesc.Position = UDim2.fromOffset(64, 32)
				itemDesc.Size = UDim2.new(1, -186, 0, 22)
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
				actionBtn.Position = UDim2.new(1, -10, 0.5, 0)
				actionBtn.Size = UDim2.fromOffset(108, 40)
				if isEquipped then
					actionBtn.Text = tr("Equipped")
					styleButton(actionBtn, Color3.fromRGB(46, 168, 96))
				elseif isOwned then
					actionBtn.Text = tr("Equip")
					styleButton(actionBtn, Color3.fromRGB(52, 118, 228))
				else
					actionBtn.Text = `🪙 {item.Price}`
					styleButton(actionBtn, Color3.fromRGB(218, 132, 34))
				end
				actionBtn.TextSize = 15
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
							Color3.fromRGB(255, 86, 86)
						)
					end
				end)
			end
		end
	end

	local function populateSpinModal()
		clearModalBody()
		modalTitle.Text = if currentLang == "KU" then "🎡 خولاندنی بەخت" else "🎡 LUCKY SPIN WHEEL"

		local prof = if latestPlayerData then latestPlayerData.Profile else nil
		local freeSpins = if prof then prof.FreeSpins else 0

		local grid = Instance.new("UIGridLayout")
		grid.CellSize = UDim2.fromOffset(142, 68)
		grid.CellPadding = UDim2.fromOffset(8, 8)
		grid.FillDirectionMaxCells = 3
		grid.HorizontalAlignment = Enum.HorizontalAlignment.Center
		grid.Parent = modalBody

		local sliceFrames: { Frame } = {}
		for idx, slice in ipairs(GameConfig.SpinWheelRewards) do
			local card = Instance.new("Frame")
			card.LayoutOrder = idx
			card.BackgroundColor3 = Color3.fromRGB(26, 30, 48)
			card.Parent = modalBody
			addCorner(card, 10)
			addStroke(card, slice.Color, 2, 0.25)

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
			else "SPIN • 🪙 200"
		spinBtn.TextScaled = true
		styleButton(spinBtn, Color3.fromRGB(238, 138, 36))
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
							then Color3.fromRGB(78, 88, 138)
							else Color3.fromRGB(26, 30, 48)
					end
					SoundController.play2D(VFXCatalog.Sounds.SpinTick, 0.35, 0.08)
					task.wait(0.05 + step * 0.01)
				end
				SoundController.play2D(VFXCatalog.Sounds.VictoryFanfare, 0.6, 0.02)
				showToast(if currentLang == "KU" then tostring(res.LabelKU) else tostring(res.LabelEN))
				isSpinning = false
				if activeModalName == "Spin" then
					populateSpinModal()
				end
			else
				isSpinning = false
				showToast(
					if currentLang == "KU" then "٢٠٠ کۆینت پێویستە بۆ خولاندن!" else "Need 200 Coins to Spin!",
					Color3.fromRGB(255, 86, 86)
				)
			end
		end)
	end

	local function populateDailyModal()
		clearModalBody()
		modalTitle.Text = if currentLang == "KU" then "🎁 پاداشتی ڕۆژانە" else "🎁 7-DAY STREAK REWARDS"

		local daily = if latestPlayerData then latestPlayerData.Daily else { CanClaim = true, NextStreak = 1 }

		local grid = Instance.new("UIGridLayout")
		grid.CellSize = UDim2.fromOffset(104, 86)
		grid.CellPadding = UDim2.fromOffset(8, 8)
		grid.FillDirectionMaxCells = 4
		grid.HorizontalAlignment = Enum.HorizontalAlignment.Center
		grid.Parent = modalBody

		for _, rw in ipairs(GameConfig.DailyRewards) do
			local isCurrent = (rw.Day == daily.NextStreak)
			local card = Instance.new("Frame")
			card.LayoutOrder = rw.Day
			card.BackgroundColor3 = if isCurrent then Color3.fromRGB(44, 62, 48) else Color3.fromRGB(24, 28, 46)
			card.Parent = modalBody
			addCorner(card, 10)
			addStroke(
				card,
				if isCurrent then Color3.fromRGB(82, 245, 142) else Color3.fromRGB(64, 72, 108),
				if isCurrent then 2.2 else 1.2,
				0.2
			)

			local dayLbl = Instance.new("TextLabel")
			dayLbl.Position = UDim2.fromOffset(4, 6)
			dayLbl.Size = UDim2.new(1, -8, 0, 22)
			dayLbl.BackgroundTransparency = 1
			dayLbl.Font = Enum.Font.GothamBlack
			dayLbl.Text = if currentLang == "KU" then `ڕۆژی {rw.Day}` else `DAY {rw.Day}`
			dayLbl.TextColor3 = Color3.fromRGB(255, 212, 64)
			dayLbl.TextScaled = true
			dayLbl.Parent = card

			local amtLbl = Instance.new("TextLabel")
			amtLbl.Position = UDim2.fromOffset(4, 32)
			amtLbl.Size = UDim2.new(1, -8, 0, 44)
			amtLbl.BackgroundTransparency = 1
			amtLbl.Font = Enum.Font.GothamBold
			amtLbl.Text = `🪙 +{rw.Coins}\n🎡 +{rw.Spins}`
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
			if daily.CanClaim then Color3.fromRGB(42, 188, 104) else Color3.fromRGB(62, 68, 88)
		)
		claimBtn.Parent = modalBody

		claimBtn.Activated:Connect(function()
			if not daily.CanClaim then
				return
			end
			SoundController.click()
			local res = Remotes.get().ShopActionFunction:InvokeServer("ClaimDaily", nil)
			if type(res) == "table" and res.Ok then
				SoundController.play2D(VFXCatalog.Sounds.VictoryFanfare, 0.65, 0.02)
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
			populateItemsModal({ "Gear" }, if currentLang == "KU" then "🛒 فرۆشگای ئامێرەکان" else "🛒 GEAR & ABILITY SHOP")
		elseif name == "Cosmetics" then
			populateItemsModal({ "Trail", "Pet" }, if currentLang == "KU" then "✨ ئۆرا و یاوەرەکان" else "✨ AURAS, TRAILS & PETS")
		elseif name == "Spin" then
			populateSpinModal()
		elseif name == "Daily" then
			populateDailyModal()
		end
	end

	local function refreshLanguageButtons()
		btnShop.Text = `🛒 {tr("ShopBtn")}`
		btnCosmetics.Text = `✨ {if currentLang == "KU" then "ئۆرا" else "Auras"}`
		btnSpin.Text = `🎡 {tr("SpinBtn")}`
		btnDaily.Text = `🎁 {tr("DailyBtn")}`
		btnSpectate.Text = `👁️ {if currentLang == "KU" then "سەیر" else "Watch"}`
		btnLang.Text = if currentLang == "KU" then "🌐 EN" else "🌐 کوردی"

		if latestPlayerData then
			local rankText = if currentLang == "KU" then latestPlayerData.RankKU else latestPlayerData.RankEN
			rankLabel.Text = `Lv.{latestPlayerData.Level} • {rankText}`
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
				specNameLbl.Text = `👁️ {name}`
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
			specNameLbl.Text = `👁️ {name}`
		end
	end)
	specNext.Activated:Connect(function()
		SoundController.click()
		local name = CameraAndJuiceController.cycleSpectate(1)
		if name then
			specNameLbl.Text = `👁️ {name}`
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

	-- Wire server events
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
		coinsLabel.Text = `🪙 {prof.Coins}`
		winsLabel.Text = `🏆 {prof.Wins}`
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
		latestRoundState = state
		local phase = state.Phase

		timerBadge.Text = tostring(state.TimeLeft or "--")
		voteOverlay.Visible = (phase == "MapVote")
		colorCallout.Visible = (phase == "ActiveColorRoyale")

		if phase == "Intermission" then
			phaseTitle.Text = tr("Intermission")
			subStatus.Text = if currentLang == "KU"
				then "مەشق بکە یان ئامێر بکڕە لە فرۆشگا!"
				else "Warm up on the Sky Obby or gear up!"
			topStroke.Color = Color3.fromRGB(88, 198, 255)
		elseif phase == "MapVote" then
			phaseTitle.Text = tr("VotePrompt")
			subStatus.Text = if currentLang == "KU"
				then "کلیک لە مەپێک بکە یان بچۆ سەر سەکۆی دەنگدان"
				else "Tap a card or step onto a glowing Vote Pad!"
			topStroke.Color = Color3.fromRGB(186, 98, 255)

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
			topStroke.Color = Color3.fromRGB(255, 206, 56)
			SoundController.play2D(VFXCatalog.Sounds.CountdownTick, 0.4, 0.02)
			if state.TimeLeft == 1 then
				task.delay(0.95, function()
					SoundController.play2D(VFXCatalog.Sounds.RoundStartHorn, 0.55, 0.01)
				end)
			end
		elseif phase == "ActiveTower" then
			phaseTitle.Text = if currentLang == "KU" then state.ChaosNameKU else state.ChaosNameEN
			subStatus.Text = if currentLang == "KU"
				then `لاڤا: {state.LavaHeight}m / {state.SummitHeight}m • زیندوو: {state.AliveCount}`
				else `Lava: {state.LavaHeight}m / {state.SummitHeight}m • Alive: {state.AliveCount}`
			topStroke.Color = Color3.fromRGB(255, 84, 48)
		elseif phase == "ActiveColorRoyale" then
			phaseTitle.Text = `⚡ WAVE {state.Wave}/{state.TotalWaves} ⚡`
			subStatus.Text = if currentLang == "KU"
				then `زیندوو: {state.AliveCount}`
				else `Survivors Alive: {state.AliveCount}`
			local rgb = state.TargetColorRGB or { 255, 80, 80 }
			colorCallout.BackgroundColor3 = Color3.fromRGB(rgb[1], rgb[2], rgb[3])
			local cLabel = if currentLang == "KU" then state.TargetColorKU else state.TargetColorEN
			colorCalloutText.Text = `{tr("ColorStandOn")} {cLabel}!`
			SoundController.play2D(VFXCatalog.Sounds.TileWarning, 0.28, 0.04)
		elseif phase == "Celebration" then
			CameraAndJuiceController.stopSpectating()
			spectateBar.Visible = false
			local winners = if type(state.WinnerNames) == "table" then state.WinnerNames else {}
			if #winners > 0 then
				phaseTitle.Text = `🏆 {tr("VictoryTitle")}`
				subStatus.Text = table.concat(winners, ", ")
				topStroke.Color = Color3.fromRGB(255, 216, 58)
			else
				phaseTitle.Text = tr("NoSurvivors")
				subStatus.Text = if currentLang == "KU" then "خولی داهاتوو دەست پێ دەکات..." else "Next round starting soon..."
				topStroke.Color = Color3.fromRGB(255, 76, 76)
			end
		end
	end)

	refreshLanguageButtons()
end

return HUDController
