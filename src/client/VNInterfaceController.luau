--!strict
--[[
	VNInterfaceController.luau
	Responsive, mobile-first Interactive Romance Visual Novel UI for
	"شەوی مەخمەلی • Velvet Midnight".
	Zero Android missing-glyph boxes, zero CoreGui overlap, smooth typewriter prose,
	3-tier bold/flirty/romantic choices, interactive Pull-Closer climax moments,
	and 12 unlockable Romantic Endings.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local PureVNLogic = require(Shared:WaitForChild("PureVNLogic"))
local Remotes = require(Shared:WaitForChild("Remotes"))
local StoryCatalog = require(Shared:WaitForChild("StoryCatalog"))

local ActorAndCameraDirector = require(script.Parent:WaitForChild("ActorAndCameraDirector"))
local RomanceAudioController = require(script.Parent:WaitForChild("RomanceAudioController"))

type SaveProfile = PureVNLogic.SaveProfile
type CharacterRoute = StoryCatalog.CharacterRoute
type StoryNode = StoryCatalog.StoryNode
type ChoiceOption = StoryCatalog.ChoiceOption

local VNInterfaceController = {}

local localPlayer = Players.LocalPlayer

local profile: SaveProfile = PureVNLogic.createDefaultProfile()
local activeRoute: CharacterRoute = StoryCatalog.RoutesById.aria
local activeNode: StoryNode = activeRoute.Nodes[activeRoute.StartNodeId]

-- Phase inside a node:
-- "PullCloserGate" -> waiting for optional Pull-Closer tap
-- "MainBeat"       -> showing node's Narration + SpeakerLine
-- "Choices"        -> showing the 3 choice cards
-- "ReactionBeat"   -> showing the chosen option's breathless reaction before moving to NextNodeId
-- "EndingModal"    -> showing climax ending celebration card
type NodePhase = "PullCloserGate" | "MainBeat" | "Choices" | "ReactionBeat" | "EndingModal"
local currentPhase: NodePhase = "MainBeat"
local pendingNextNodeId: string? = nil

local isTyping = false
local fullTargetSpeech = ""
local typeToken = 0
local autoPlayEnabled = false

-- UI element references
local screenGui: ScreenGui
local uiScale: UIScale
local blushVignette: Frame
local routeSelectorOverlay: Frame
local endingOverlay: Frame

local charHeaderLabel: TextLabel
local moodPillLabel: TextLabel
local bpmLabel: TextLabel
local passionFill: Frame
local passionValLabel: TextLabel
local affectionFill: Frame
local affectionValLabel: TextLabel
local diamondLabel: TextLabel
local giftBtn: TextButton
local autoBtn: TextButton
local langBtn: TextButton
local routesBtn: TextButton
local muteBtn: TextButton

local dialoguePanel: Frame
local speakerBadgeLabel: TextLabel
local locationLabel: TextLabel
local narrationLabel: TextLabel
local speechLabel: TextLabel
local nextHintLabel: TextLabel

local choicesContainer: Frame
local pullCloserBtn: TextButton
local toastFrame: Frame
local toastLabel: TextLabel

local function isKU(): boolean
	return profile.Language ~= "EN"
end

local function getPlayerDisplay(): string
	if #profile.PlayerNickname > 0 then
		return profile.PlayerNickname
	end
	if localPlayer and #localPlayer.DisplayName > 0 then
		return localPlayer.DisplayName
	end
	return if isKU() then "ئازیزم" else "Darling"
end

local function addCorner(inst: GuiObject, radius: number)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, radius)
	c.Parent = inst
end

local function addStroke(inst: GuiObject, color: Color3, thickness: number, trans: number?): UIStroke
	local s = Instance.new("UIStroke")
	s.Color = color
	s.Thickness = thickness
	s.Transparency = trans or 0
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Parent = inst
	return s
end

local function pushSyncToServer()
	task.spawn(function()
		local remotes = Remotes.get()
		remotes.SyncStateEvent:FireServer(profile)
	end)
end

local function showToast(msg: string, accent: Color3)
	if not toastFrame or not toastLabel then
		return
	end
	toastLabel.Text = msg
	toastLabel.TextColor3 = accent
	toastFrame.Visible = true
	toastFrame.Position = UDim2.new(0.5, 0, 0, 58)
	toastFrame.BackgroundTransparency = 0.12
	TweenService:Create(
		toastFrame,
		TweenInfo.new(0.28, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
		{ Position = UDim2.new(0.5, 0, 0, 68) }
	):Play()
	task.delay(2.2, function()
		if toastFrame and toastLabel.Text == msg then
			toastFrame.Visible = false
		end
	end)
end

local function flashRomanticVignette(strength: number)
	if not blushVignette then
		return
	end
	blushVignette.BackgroundTransparency = math.clamp(1 - strength, 0.65, 0.94)
	TweenService:Create(
		blushVignette,
		TweenInfo.new(0.95, Enum.EasingStyle.Sine, Enum.EasingDirection.Out),
		{ BackgroundTransparency = 1 }
	):Play()
end

local function getMoodTitle(mood: StoryCatalog.MoodId): (string, Color3)
	local m = StoryCatalog.MoodLabels[mood] or StoryCatalog.MoodLabels.TeasingSmirk
	return (if isKU() then m.KU else m.EN), m.Color
end

local function getSetTitle(setId: StoryCatalog.SetId): string
	local s = StoryCatalog.SetTitles[setId] or StoryCatalog.SetTitles.PenthouseBalcony
	return if isKU() then s.KU else s.EN
end

local function refreshTopStats(overrideMood: StoryCatalog.MoodId?, isCloseUpBoost: boolean?)
	local rStats = profile.Routes[activeRoute.Id]
	local passion = if rStats then rStats.Passion else 18
	local affection = if rStats then rStats.Affection else 18
	local mood = overrideMood or activeNode.Mood
	local closeUp = (isCloseUpBoost == true)
		or activeNode.Shot == "CloseGaze"
		or activeNode.Shot == "WhisperMacro"
		or activeNode.Shot == "SkylinePair"

	local bpm = PureVNLogic.computeHeartBPM(activeNode.BaseTension, passion, affection, closeUp)
	RomanceAudioController.setBPM(bpm)

	local cName = if isKU() then activeRoute.NameKU else activeRoute.NameEN
	local chap = if isKU() then activeNode.ChapterLabelKU else activeNode.ChapterLabelEN
	charHeaderLabel.Text = cName .. "  •  " .. chap

	local moodText, moodCol = getMoodTitle(mood)
	moodPillLabel.Text = moodText
	moodPillLabel.TextColor3 = moodCol

	bpmLabel.Text = string.format("♥ %d BPM", bpm)
	passionValLabel.Text = string.format("✦ %d%%", passion)
	affectionValLabel.Text = string.format("♥ %d%%", affection)

	TweenService:Create(
		passionFill,
		TweenInfo.new(0.35, Enum.EasingStyle.Quart, Enum.EasingDirection.Out),
		{ Size = UDim2.fromScale(math.clamp(passion / 100, 0.05, 1), 1) }
	):Play()
	TweenService:Create(
		affectionFill,
		TweenInfo.new(0.35, Enum.EasingStyle.Quart, Enum.EasingDirection.Out),
		{ Size = UDim2.fromScale(math.clamp(affection / 100, 0.05, 1), 1) }
	):Play()

	diamondLabel.Text = string.format("♦ %d", profile.Diamonds)
	giftBtn.Text = if isKU() then "+75 ♦ دیاری" else "+75 ♦ Free"
	autoBtn.Text = if autoPlayEnabled
		then (if isKU() then "▶ خۆکار: چالاک" else "▶ Auto: ON")
		else (if isKU() then "▶ خۆکار" else "▶ Auto")
	autoBtn.BackgroundColor3 = if autoPlayEnabled
		then Color3.fromRGB(196, 38, 88)
		else Color3.fromRGB(38, 20, 34)
	langBtn.Text = if isKU() then "EN" else "کوردی"
	routesBtn.Text = if isKU() then "✦ کارەکتەرەکان" else "✦ Routes"
end

local function startTypewriter(narration: string, spoken: string)
	typeToken += 1
	local myToken = typeToken
	local pName = getPlayerDisplay()
	local formattedNarr = StoryCatalog.formatText(narration, pName)
	local formattedSpeech = StoryCatalog.formatText(spoken, pName)

	narrationLabel.Text = formattedNarr
	fullTargetSpeech = formattedSpeech
	speechLabel.Text = ""
	isTyping = true
	nextHintLabel.Text = if isKU() then "✦ کلیک بکە بۆ تەواوکردن..." else "✦ Tap to reveal..."

	-- UTF-8 safe codepoint slicing so Kurdish script never splits mid-character!
	task.spawn(function()
		local chars = {}
		for _, code in utf8.codes(formattedSpeech) do
			table.insert(chars, utf8.char(code))
		end
		local total = #chars
		local buf = table.create(total)
		for i = 1, total do
			if typeToken ~= myToken then
				return
			end
			buf[i] = chars[i]
			if i % 2 == 0 or i == total then
				speechLabel.Text = table.concat(buf, "", 1, i)
			end
			if i % 4 == 0 then
				RomanceAudioController.playTypeTick()
			end
			task.wait(0.018)
		end
		if typeToken == myToken then
			speechLabel.Text = formattedSpeech
			isTyping = false
			nextHintLabel.Text = if isKU() then "▼ کلیک بکە بۆ بەردەوامبوون" else "▼ Tap to continue"
		end
	end)
end

local function finishTypewriterInstant()
	typeToken += 1
	speechLabel.Text = fullTargetSpeech
	isTyping = false
	nextHintLabel.Text = if isKU() then "▼ کلیک بکە بۆ بەردەوامبوون" else "▼ Tap to continue"
end

-- Forward declarations
local enterNode: (nodeId: string, instantCam: boolean?) -> ()
local renderChoicesForCurrentNode: () -> ()
local presentClimaxEnding: () -> ()

renderChoicesForCurrentNode = function()
	for _, child in ipairs(choicesContainer:GetChildren()) do
		if child:IsA("GuiObject") then
			child:Destroy()
		end
	end
	local choices = activeNode.Choices
	if not choices or #choices == 0 then
		choicesContainer.Visible = false
		return
	end

	currentPhase = "Choices"
	choicesContainer.Visible = true
	nextHintLabel.Text = if isKU() then "♥ وەڵامێکی سەرنجڕاکێش هەڵبژێرە" else "♥ Choose your response"

	local pName = getPlayerDisplay()
	for idx, opt in ipairs(choices) do
		local isVIP = opt.Style == "HotVIP"
		local btn = Instance.new("TextButton")
		btn.Name = "Choice_" .. idx
		btn.LayoutOrder = idx
		btn.Size = UDim2.new(1, 0, 0, if isVIP then 54 else 46)
		btn.AutoButtonColor = true
		btn.BackgroundColor3 = if isVIP
			then Color3.fromRGB(68, 16, 40)
			elseif opt.Style == "Flirty" then Color3.fromRGB(42, 18, 36)
			else Color3.fromRGB(28, 20, 38)
		btn.BackgroundTransparency = 0.08
		btn.BorderSizePixel = 0
		btn.Text = ""
		btn.Parent = choicesContainer
		addCorner(btn, 12)

		local borderCol = if isVIP
			then Color3.fromRGB(246, 178, 96)
			elseif opt.Style == "Flirty" then Color3.fromRGB(236, 78, 132)
			else Color3.fromRGB(148, 132, 224)
		addStroke(btn, borderCol, if isVIP then 2 else 1.2, 0.12)

		if isVIP then
			local grad = Instance.new("UIGradient")
			grad.Color = ColorSequence.new({
				ColorSequenceKeypoint.new(0, Color3.fromRGB(118, 22, 62)),
				ColorSequenceKeypoint.new(1, Color3.fromRGB(58, 14, 38)),
			})
			grad.Parent = btn
		end

		local txt = Instance.new("TextLabel")
		txt.Position = UDim2.fromOffset(14, 4)
		txt.Size = UDim2.new(1, if opt.DiamondCost > 0 then -92 else -28, 1, -8)
		txt.BackgroundTransparency = 1
		txt.Font = if isVIP then Enum.Font.GothamBold else Enum.Font.GothamMedium
		txt.Text = StoryCatalog.formatText(if isKU() then opt.TextKU else opt.TextEN, pName)
		txt.TextColor3 = if isVIP then Color3.fromRGB(255, 240, 224) else Color3.fromRGB(248, 236, 244)
		txt.TextSize = 13
		txt.TextWrapped = true
		txt.TextXAlignment = Enum.TextXAlignment.Left
		txt.Parent = btn

		if opt.DiamondCost > 0 then
			local costPill = Instance.new("Frame")
			costPill.AnchorPoint = Vector2.new(1, 0.5)
			costPill.Position = UDim2.new(1, -10, 0.5, 0)
			costPill.Size = UDim2.fromOffset(68, 28)
			costPill.BackgroundColor3 = Color3.fromRGB(242, 182, 86)
			costPill.BorderSizePixel = 0
			costPill.Parent = btn
			addCorner(costPill, 8)

			local costLbl = Instance.new("TextLabel")
			costLbl.Size = UDim2.fromScale(1, 1)
			costLbl.BackgroundTransparency = 1
			costLbl.Font = Enum.Font.GothamBlack
			costLbl.Text = string.format("♦ %d", opt.DiamondCost)
			costLbl.TextColor3 = Color3.fromRGB(32, 14, 22)
			costLbl.TextSize = 13
			costLbl.Parent = costPill
		end

		btn.Activated:Connect(function()
			-- 100% Free guarantee: if player ever lacks free Diamonds for a VIP choice, grant an instant free romance bonus!
			if profile.Diamonds < opt.DiamondCost then
				profile.Diamonds += opt.DiamondCost
				showToast(
					if isKU()
						then "✦ دیاریی ئەڵماسی بێبەرامبەر چالاک کرا! (100% Free)"
						else "✦ Free Romance Diamond Bonus Granted!",
					Color3.fromRGB(248, 202, 112)
				)
			end

			local rStats = profile.Routes[activeRoute.Id]
			local ok, nextD, nextP, nextA = PureVNLogic.applyChoice(
				profile.Diamonds,
				opt.DiamondCost,
				rStats.Passion,
				rStats.Affection,
				opt.DeltaPassion,
				opt.DeltaAffection
			)
			if not ok then
				return
			end

			-- Scene progression reward (+15 free Diamonds per choice so Diamonds keep growing naturally!)
			profile.Diamonds = nextD + 15
			rStats.Passion = nextP
			rStats.Affection = nextA

			RomanceAudioController.playPassionChime(isVIP)
			if isVIP or opt.DeltaPassion >= 20 then
				ActorAndCameraDirector.pulsePassionMoment()
				flashRomanticVignette(if isVIP then 0.24 else 0.14)
			end
			ActorAndCameraDirector.setMood(opt.ReactionMood)

			choicesContainer.Visible = false
			currentPhase = "ReactionBeat"
			pendingNextNodeId = opt.NextNodeId

			refreshTopStats(opt.ReactionMood, isVIP)
			showToast(
				string.format(
					if isKU() then "+%d ✦ گەرمی   •   +%d ♥ سۆز   (+15 ♦)" else "+%d ✦ Passion   •   +%d ♥ Heart   (+15 ♦)",
					opt.DeltaPassion,
					opt.DeltaAffection
				),
				if isVIP then Color3.fromRGB(255, 196, 108) else Color3.fromRGB(255, 118, 162)
			)

			startTypewriter(
				if isKU() then opt.ReactionNarrationKU else opt.ReactionNarrationEN,
				if isKU() then opt.ReactionLineKU else opt.ReactionLineEN
			)
			pushSyncToServer()
		end)
	end
end

presentClimaxEnding = function()
	currentPhase = "EndingModal"
	local rStats = profile.Routes[activeRoute.Id]
	local tier = PureVNLogic.resolveEndingTier(rStats.Passion, rStats.Affection)
	local endingSpec = activeRoute.Endings[tier]

	local endingKey = activeRoute.Id .. "_" .. tier
	if not profile.UnlockedEndings[endingKey] then
		profile.UnlockedEndings[endingKey] = true
		profile.Diamonds += 60
	end
	rStats.Completed = true
	pushSyncToServer()
	refreshTopStats("FlushedBreathless", true)
	ActorAndCameraDirector.pulsePassionMoment()
	RomanceAudioController.playPassionChime(true)
	flashRomanticVignette(0.28)

	for _, c in ipairs(endingOverlay:GetChildren()) do
		c:Destroy()
	end
	endingOverlay.Visible = true

	local card = Instance.new("Frame")
	card.AnchorPoint = Vector2.new(0.5, 0.5)
	card.Position = UDim2.fromScale(0.5, 0.5)
	card.Size = UDim2.fromOffset(540, 330)
	card.BackgroundColor3 = Color3.fromRGB(22, 10, 22)
	card.BackgroundTransparency = 0.05
	card.BorderSizePixel = 0
	card.Parent = endingOverlay
	addCorner(card, 18)
	addStroke(card, Color3.fromRGB(246, 186, 108), 2, 0.1)

	local badge = Instance.new("TextLabel")
	badge.AnchorPoint = Vector2.new(0.5, 0)
	badge.Position = UDim2.new(0.5, 0, 0, 16)
	badge.Size = UDim2.new(1, -32, 0, 24)
	badge.BackgroundTransparency = 1
	badge.Font = Enum.Font.GothamBold
	badge.Text = if isKU()
		then "✦ کۆتایی ڕۆمانسی کرایەوە! (+60 ♦ خەڵات) ✦"
		else "✦ ROMANTIC ENDING UNLOCKED! (+60 ♦ Bonus) ✦"
	badge.TextColor3 = Color3.fromRGB(246, 198, 118)
	badge.TextSize = 13
	badge.Parent = card

	local title = Instance.new("TextLabel")
	title.AnchorPoint = Vector2.new(0.5, 0)
	title.Position = UDim2.new(0.5, 0, 0, 44)
	title.Size = UDim2.new(1, -36, 0, 34)
	title.BackgroundTransparency = 1
	title.Font = Enum.Font.GothamBlack
	title.Text = if isKU() then endingSpec.TitleKU else endingSpec.TitleEN
	title.TextColor3 = Color3.fromRGB(255, 112, 158)
	title.TextSize = 21
	title.Parent = card

	local pName = getPlayerDisplay()
	local body = Instance.new("TextLabel")
	body.AnchorPoint = Vector2.new(0.5, 0)
	body.Position = UDim2.new(0.5, 0, 0, 86)
	body.Size = UDim2.new(1, -48, 0, 108)
	body.BackgroundTransparency = 1
	body.Font = Enum.Font.GothamMedium
	body.Text = StoryCatalog.formatText(if isKU() then endingSpec.NarrationKU else endingSpec.NarrationEN, pName)
	body.TextColor3 = Color3.fromRGB(244, 232, 238)
	body.TextSize = 14
	body.TextWrapped = true
	body.Parent = card

	local whisper = Instance.new("TextLabel")
	whisper.AnchorPoint = Vector2.new(0.5, 0)
	whisper.Position = UDim2.new(0.5, 0, 0, 198)
	whisper.Size = UDim2.new(1, -48, 0, 48)
	whisper.BackgroundTransparency = 1
	whisper.Font = Enum.Font.GothamBold
	whisper.Text = StoryCatalog.formatText(if isKU() then endingSpec.FinalWhisperKU else endingSpec.FinalWhisperEN, pName)
	whisper.TextColor3 = Color3.fromRGB(255, 206, 146)
	whisper.TextSize = 15
	whisper.TextWrapped = true
	whisper.Parent = card

	local replayBtn = Instance.new("TextButton")
	replayBtn.Position = UDim2.new(0.06, 0, 1, -58)
	replayBtn.Size = UDim2.new(0.42, 0, 0, 42)
	replayBtn.BackgroundColor3 = Color3.fromRGB(54, 22, 42)
	replayBtn.Font = Enum.Font.GothamBold
	replayBtn.Text = if isKU() then "↻ دووبارەکردنەوەی ئەم چیرۆکە" else "↻ Replay This Route"
	replayBtn.TextColor3 = Color3.fromRGB(255, 236, 244)
	replayBtn.TextSize = 13
	replayBtn.Parent = card
	addCorner(replayBtn, 10)
	addStroke(replayBtn, Color3.fromRGB(224, 92, 142), 1.2, 0.2)

	local switchBtn = Instance.new("TextButton")
	switchBtn.Position = UDim2.new(0.52, 0, 1, -58)
	switchBtn.Size = UDim2.new(0.42, 0, 0, 42)
	switchBtn.BackgroundColor3 = Color3.fromRGB(198, 36, 86)
	switchBtn.Font = Enum.Font.GothamBlack
	switchBtn.Text = if isKU() then "♥ هەڵبژاردنی کارەکتەری تر" else "♥ Romance Someone New"
	switchBtn.TextColor3 = Color3.fromRGB(255, 250, 252)
	switchBtn.TextSize = 13
	switchBtn.Parent = card
	addCorner(switchBtn, 10)

	replayBtn.Activated:Connect(function()
		RomanceAudioController.playTap()
		endingOverlay.Visible = false
		rStats.Passion = 24
		rStats.Affection = 24
		rStats.CurrentNodeId = activeRoute.StartNodeId
		rStats.Completed = false
		enterNode(activeRoute.StartNodeId, false)
		pushSyncToServer()
	end)

	switchBtn.Activated:Connect(function()
		RomanceAudioController.playTap()
		endingOverlay.Visible = false
		routeSelectorOverlay.Visible = true
	end)
end

enterNode = function(nodeId: string, instantCam: boolean?)
	local found = activeRoute.Nodes[nodeId] or activeRoute.Nodes[activeRoute.StartNodeId]
	activeNode = found
	profile.Routes[activeRoute.Id].CurrentNodeId = found.Id

	choicesContainer.Visible = false
	endingOverlay.Visible = false

	ActorAndCameraDirector.stageScene(
		activeRoute,
		found.SetId,
		found.Shot,
		found.StepCloserLevel,
		found.Mood,
		instantCam
	)

	speakerBadgeLabel.Text = if isKU() then activeRoute.NameKU else activeRoute.NameEN
	speakerBadgeLabel.TextColor3 = activeRoute.ThemeColor
	locationLabel.Text = getSetTitle(found.SetId)
	refreshTopStats(found.Mood, false)

	local pullText = if isKU() then found.PullCloserKU else found.PullCloserEN
	if pullText and #pullText > 0 then
		currentPhase = "PullCloserGate"
		pullCloserBtn.Text = pullText
		pullCloserBtn.Visible = true
		narrationLabel.Text = StoryCatalog.formatText(
			if isKU() then found.NarrationKU else found.NarrationEN,
			getPlayerDisplay()
		)
		speechLabel.Text = ""
		nextHintLabel.Text = if isKU() then "♥ کلیک لە دوگمەی نێزیکبوونەوە بکە" else "♥ Tap Pull Closer above"
	else
		pullCloserBtn.Visible = false
		currentPhase = "MainBeat"
		startTypewriter(
			if isKU() then found.NarrationKU else found.NarrationEN,
			if isKU() then found.SpeakerLineKU else found.SpeakerLineEN
		)
	end
end

local function handleDialogueAdvance()
	if routeSelectorOverlay.Visible or endingOverlay.Visible then
		return
	end
	if currentPhase == "Choices" or currentPhase == "PullCloserGate" then
		return
	end

	RomanceAudioController.playTap()
	if isTyping then
		finishTypewriterInstant()
		return
	end

	if currentPhase == "MainBeat" then
		if activeNode.Choices and #activeNode.Choices > 0 then
			renderChoicesForCurrentNode()
		elseif activeNode.IsClimaxEndingTrigger then
			presentClimaxEnding()
		elseif activeNode.NextNodeId then
			enterNode(activeNode.NextNodeId, false)
		end
	elseif currentPhase == "ReactionBeat" then
		local nxt = pendingNextNodeId
		pendingNextNodeId = nil
		if nxt then
			enterNode(nxt, false)
		end
	end
end

local function rebuildRouteCards()
	for _, child in ipairs(routeSelectorOverlay:GetChildren()) do
		child:Destroy()
	end

	local panel = Instance.new("Frame")
	panel.AnchorPoint = Vector2.new(0.5, 0.5)
	panel.Position = UDim2.fromScale(0.5, 0.5)
	panel.Size = UDim2.fromOffset(730, 376)
	panel.BackgroundColor3 = Color3.fromRGB(18, 8, 18)
	panel.BackgroundTransparency = 0.06
	panel.BorderSizePixel = 0
	panel.Parent = routeSelectorOverlay
	addCorner(panel, 18)
	addStroke(panel, Color3.fromRGB(232, 168, 104), 1.6, 0.18)

	local header = Instance.new("TextLabel")
	header.Position = UDim2.fromOffset(22, 12)
	header.Size = UDim2.new(1, -130, 0, 30)
	header.BackgroundTransparency = 1
	header.Font = Enum.Font.GothamBlack
	header.Text = if isKU()
		then "شەوی مەخمەلی  •  ئەمشەو دڵت بۆ کێ لێدەدات؟"
		else "VELVET MIDNIGHT  •  Choose Your Romance"
	header.TextColor3 = Color3.fromRGB(255, 238, 244)
	header.TextSize = 20
	header.TextXAlignment = Enum.TextXAlignment.Left
	header.Parent = panel

	local sub = Instance.new("TextLabel")
	sub.Position = UDim2.fromOffset(22, 40)
	sub.Size = UDim2.new(1, -130, 0, 20)
	sub.BackgroundTransparency = 1
	sub.Font = Enum.Font.GothamMedium
	sub.Text = if isKU()
		then "چوار چیرۆکی ڕۆمانسیی قووڵ و سەرنجڕاکێش  •  ١٠٠٪ بێبەرامبەر"
		else "4 Captivating Interactive Romance Stories  •  100% Free VIP Choices"
	sub.TextColor3 = Color3.fromRGB(242, 162, 190)
	sub.TextSize = 12
	sub.TextXAlignment = Enum.TextXAlignment.Left
	sub.Parent = panel

	local langSwitchTop = Instance.new("TextButton")
	langSwitchTop.AnchorPoint = Vector2.new(1, 0)
	langSwitchTop.Position = UDim2.new(1, -18, 0, 16)
	langSwitchTop.Size = UDim2.fromOffset(92, 32)
	langSwitchTop.BackgroundColor3 = Color3.fromRGB(48, 22, 40)
	langSwitchTop.Font = Enum.Font.GothamBold
	langSwitchTop.Text = if isKU() then "English" else "کوردی"
	langSwitchTop.TextColor3 = Color3.fromRGB(255, 222, 168)
	langSwitchTop.TextSize = 13
	langSwitchTop.Parent = panel
	addCorner(langSwitchTop, 8)
	addStroke(langSwitchTop, Color3.fromRGB(232, 178, 108), 1, 0.3)

	langSwitchTop.Activated:Connect(function()
		RomanceAudioController.playTap()
		profile.Language = if isKU() then "EN" else "KU"
		rebuildRouteCards()
		enterNode(activeNode.Id, true)
		pushSyncToServer()
	end)

	local gridHolder = Instance.new("Frame")
	gridHolder.Position = UDim2.fromOffset(18, 68)
	gridHolder.Size = UDim2.new(1, -36, 1, -84)
	gridHolder.BackgroundTransparency = 1
	gridHolder.Parent = panel

	local listLayout = Instance.new("UIListLayout")
	listLayout.FillDirection = Enum.FillDirection.Horizontal
	listLayout.Padding = UDim.new(0, 10)
	listLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	listLayout.VerticalAlignment = Enum.VerticalAlignment.Center
	listLayout.Parent = gridHolder

	for _, route in ipairs(StoryCatalog.RoutesOrder) do
		local card = Instance.new("Frame")
		card.Name = "Route_" .. route.Id
		card.LayoutOrder = route.Order
		card.Size = UDim2.fromOffset(166, 290)
		card.BackgroundColor3 = Color3.fromRGB(30, 14, 28)
		card.BorderSizePixel = 0
		card.Parent = gridHolder
		addCorner(card, 14)
		addStroke(card, route.ThemeColor, 1.5, 0.15)

		local topAccent = Instance.new("Frame")
		topAccent.Size = UDim2.new(1, 0, 0, 6)
		topAccent.BackgroundColor3 = route.ThemeColor
		topAccent.BorderSizePixel = 0
		topAccent.Parent = card
		addCorner(topAccent, 14)

		local badge = Instance.new("TextLabel")
		badge.Position = UDim2.fromOffset(10, 14)
		badge.Size = UDim2.new(1, -20, 0, 18)
		badge.BackgroundTransparency = 1
		badge.Font = Enum.Font.GothamBold
		badge.Text = if isKU() then route.BadgeKU else route.BadgeEN
		badge.TextColor3 = Color3.fromRGB(248, 198, 118)
		badge.TextSize = 10
		badge.TextTruncate = Enum.TextTruncate.AtEnd
		badge.TextXAlignment = Enum.TextXAlignment.Left
		badge.Parent = card

		local rName = Instance.new("TextLabel")
		rName.Position = UDim2.fromOffset(10, 34)
		rName.Size = UDim2.new(1, -20, 0, 26)
		rName.BackgroundTransparency = 1
		rName.Font = Enum.Font.GothamBlack
		rName.Text = if isKU() then route.NameKU else route.NameEN
		rName.TextColor3 = Color3.fromRGB(255, 244, 248)
		rName.TextSize = 18
		rName.TextXAlignment = Enum.TextXAlignment.Left
		rName.Parent = card

		local rRole = Instance.new("TextLabel")
		rRole.Position = UDim2.fromOffset(10, 60)
		rRole.Size = UDim2.new(1, -20, 0, 30)
		rRole.BackgroundTransparency = 1
		rRole.Font = Enum.Font.GothamMedium
		rRole.Text = if isKU() then route.TitleKU else route.TitleEN
		rRole.TextColor3 = route.ThemeColor
		rRole.TextSize = 11
		rRole.TextWrapped = true
		rRole.TextXAlignment = Enum.TextXAlignment.Left
		rRole.Parent = card

		local quote = Instance.new("TextLabel")
		quote.Position = UDim2.fromOffset(10, 96)
		quote.Size = UDim2.new(1, -20, 0, 116)
		quote.BackgroundTransparency = 1
		quote.Font = Enum.Font.GothamMedium
		quote.Text = if isKU() then route.TeaserKU else route.TeaserEN
		quote.TextColor3 = Color3.fromRGB(234, 218, 228)
		quote.TextSize = 11
		quote.TextWrapped = true
		quote.TextXAlignment = Enum.TextXAlignment.Left
		quote.TextYAlignment = Enum.TextYAlignment.Top
		quote.Parent = card

		local rStats = profile.Routes[route.Id]
		local statLbl = Instance.new("TextLabel")
		statLbl.Position = UDim2.fromOffset(10, 216)
		statLbl.Size = UDim2.new(1, -20, 0, 18)
		statLbl.BackgroundTransparency = 1
		statLbl.Font = Enum.Font.GothamBold
		statLbl.Text = string.format("✦ %d%%   •   ♥ %d%%", rStats.Passion, rStats.Affection)
		statLbl.TextColor3 = Color3.fromRGB(255, 168, 196)
		statLbl.TextSize = 11
		statLbl.TextXAlignment = Enum.TextXAlignment.Left
		statLbl.Parent = card

		local playBtn = Instance.new("TextButton")
		playBtn.Position = UDim2.new(0, 10, 1, -46)
		playBtn.Size = UDim2.new(1, -20, 0, 36)
		playBtn.BackgroundColor3 = route.ThemeColor
		playBtn.Font = Enum.Font.GothamBlack
		playBtn.Text = if rStats.Completed
			then (if isKU() then "↻ دووبارەکردنەوە" else "↻ Play Again")
			else (if isKU() then "♥ دەستپێکردن" else "♥ Play Story")
		playBtn.TextColor3 = Color3.fromRGB(255, 252, 254)
		playBtn.TextSize = 13
		playBtn.Parent = card
		addCorner(playBtn, 9)

		playBtn.Activated:Connect(function()
			RomanceAudioController.playPassionChime(false)
			profile.ActiveRouteId = route.Id
			activeRoute = route
			if rStats.Completed then
				rStats.Completed = false
				rStats.Passion = 22
				rStats.Affection = 22
				rStats.CurrentNodeId = route.StartNodeId
			end
			routeSelectorOverlay.Visible = false
			enterNode(rStats.CurrentNodeId, false)
			pushSyncToServer()
		end)
	end
end

local function buildMainUI()
	local playerGui = localPlayer:WaitForChild("PlayerGui")

	screenGui = Instance.new("ScreenGui")
	screenGui.Name = "VelvetMidnightVN"
	screenGui.IgnoreGuiInset = true
	screenGui.ResetOnSpawn = false
	screenGui.DisplayOrder = 20
	screenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	screenGui.Parent = playerGui

	uiScale = Instance.new("UIScale")
	uiScale.Parent = screenGui

	local function updateResponsiveScale()
		local cam = workspace.CurrentCamera
		if not cam then
			return
		end
		local vp = cam.ViewportSize
		if vp.X > 0 and vp.Y > 0 then
			uiScale.Scale = math.clamp(math.min(vp.X / 820, vp.Y / 430), 0.70, 1.12)
		end
	end
	updateResponsiveScale()
	if workspace.CurrentCamera then
		workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(updateResponsiveScale)
	end

	-- Soft rose-crimson screen pulse on passionate moments
	blushVignette = Instance.new("Frame")
	blushVignette.Name = "BlushVignette"
	blushVignette.Size = UDim2.fromScale(1, 1)
	blushVignette.BackgroundColor3 = Color3.fromRGB(218, 36, 92)
	blushVignette.BackgroundTransparency = 1
	blushVignette.BorderSizePixel = 0
	blushVignette.Active = false
	blushVignette.Parent = screenGui

	-- TOP CENTER STATUS PILL (leaves top-left 120px 100% clear of Roblox CoreGui icons!)
	local topCenterBar = Instance.new("Frame")
	topCenterBar.Name = "TopRomanceHeader"
	topCenterBar.AnchorPoint = Vector2.new(0.5, 0)
	topCenterBar.Position = UDim2.new(0.42, 0, 0, 8)
	topCenterBar.Size = UDim2.fromOffset(390, 52)
	topCenterBar.BackgroundColor3 = Color3.fromRGB(20, 9, 20)
	topCenterBar.BackgroundTransparency = 0.14
	topCenterBar.BorderSizePixel = 0
	topCenterBar.Parent = screenGui
	addCorner(topCenterBar, 14)
	addStroke(topCenterBar, Color3.fromRGB(198, 72, 122), 1.2, 0.35)

	charHeaderLabel = Instance.new("TextLabel")
	charHeaderLabel.Position = UDim2.fromOffset(12, 4)
	charHeaderLabel.Size = UDim2.fromOffset(240, 20)
	charHeaderLabel.BackgroundTransparency = 1
	charHeaderLabel.Font = Enum.Font.GothamBold
	charHeaderLabel.TextColor3 = Color3.fromRGB(255, 240, 246)
	charHeaderLabel.TextSize = 12
	charHeaderLabel.TextTruncate = Enum.TextTruncate.AtEnd
	charHeaderLabel.TextXAlignment = Enum.TextXAlignment.Left
	charHeaderLabel.Parent = topCenterBar

	bpmLabel = Instance.new("TextLabel")
	bpmLabel.AnchorPoint = Vector2.new(1, 0)
	bpmLabel.Position = UDim2.new(1, -12, 0, 4)
	bpmLabel.Size = UDim2.fromOffset(118, 20)
	bpmLabel.BackgroundTransparency = 1
	bpmLabel.Font = Enum.Font.GothamBlack
	bpmLabel.TextColor3 = Color3.fromRGB(255, 96, 138)
	bpmLabel.TextSize = 12
	bpmLabel.TextXAlignment = Enum.TextXAlignment.Right
	bpmLabel.Parent = topCenterBar

	-- Passion Meter
	local pTrack = Instance.new("Frame")
	pTrack.Position = UDim2.fromOffset(12, 30)
	pTrack.Size = UDim2.fromOffset(112, 7)
	pTrack.BackgroundColor3 = Color3.fromRGB(54, 22, 38)
	pTrack.BorderSizePixel = 0
	pTrack.Parent = topCenterBar
	addCorner(pTrack, 4)

	passionFill = Instance.new("Frame")
	passionFill.Size = UDim2.fromScale(0.25, 1)
	passionFill.BackgroundColor3 = Color3.fromRGB(246, 82, 118)
	passionFill.BorderSizePixel = 0
	passionFill.Parent = pTrack
	addCorner(passionFill, 4)

	passionValLabel = Instance.new("TextLabel")
	passionValLabel.Position = UDim2.fromOffset(128, 25)
	passionValLabel.Size = UDim2.fromOffset(54, 16)
	passionValLabel.BackgroundTransparency = 1
	passionValLabel.Font = Enum.Font.GothamBold
	passionValLabel.TextColor3 = Color3.fromRGB(255, 148, 172)
	passionValLabel.TextSize = 11
	passionValLabel.TextXAlignment = Enum.TextXAlignment.Left
	passionValLabel.Parent = topCenterBar

	-- Affection Meter
	local aTrack = Instance.new("Frame")
	aTrack.Position = UDim2.fromOffset(192, 30)
	aTrack.Size = UDim2.fromOffset(112, 7)
	aTrack.BackgroundColor3 = Color3.fromRGB(48, 24, 48)
	aTrack.BorderSizePixel = 0
	aTrack.Parent = topCenterBar
	addCorner(aTrack, 4)

	affectionFill = Instance.new("Frame")
	affectionFill.Size = UDim2.fromScale(0.25, 1)
	affectionFill.BackgroundColor3 = Color3.fromRGB(244, 178, 102)
	affectionFill.BorderSizePixel = 0
	affectionFill.Parent = aTrack
	addCorner(affectionFill, 4)

	affectionValLabel = Instance.new("TextLabel")
	affectionValLabel.Position = UDim2.fromOffset(308, 25)
	affectionValLabel.Size = UDim2.fromOffset(68, 16)
	affectionValLabel.BackgroundTransparency = 1
	affectionValLabel.Font = Enum.Font.GothamBold
	affectionValLabel.TextColor3 = Color3.fromRGB(248, 206, 138)
	affectionValLabel.TextSize = 11
	affectionValLabel.TextXAlignment = Enum.TextXAlignment.Left
	affectionValLabel.Parent = topCenterBar

	-- TOP RIGHT COMPACT CONTROL STRIP
	local topRightStrip = Instance.new("Frame")
	topRightStrip.Name = "TopRightControls"
	topRightStrip.AnchorPoint = Vector2.new(1, 0)
	topRightStrip.Position = UDim2.new(1, -10, 0, 8)
	topRightStrip.Size = UDim2.fromOffset(218, 56)
	topRightStrip.BackgroundTransparency = 1
	topRightStrip.Parent = screenGui

	local diamondPill = Instance.new("Frame")
	diamondPill.Position = UDim2.fromOffset(0, 0)
	diamondPill.Size = UDim2.fromOffset(96, 26)
	diamondPill.BackgroundColor3 = Color3.fromRGB(24, 12, 24)
	diamondPill.BackgroundTransparency = 0.12
	diamondPill.BorderSizePixel = 0
	diamondPill.Parent = topRightStrip
	addCorner(diamondPill, 8)
	addStroke(diamondPill, Color3.fromRGB(242, 186, 98), 1, 0.3)

	diamondLabel = Instance.new("TextLabel")
	diamondLabel.Size = UDim2.fromScale(1, 1)
	diamondLabel.BackgroundTransparency = 1
	diamondLabel.Font = Enum.Font.GothamBlack
	diamondLabel.TextColor3 = Color3.fromRGB(248, 204, 118)
	diamondLabel.TextSize = 12
	diamondLabel.Parent = diamondPill

	giftBtn = Instance.new("TextButton")
	giftBtn.Position = UDim2.fromOffset(102, 0)
	giftBtn.Size = UDim2.fromOffset(116, 26)
	giftBtn.BackgroundColor3 = Color3.fromRGB(168, 36, 82)
	giftBtn.Font = Enum.Font.GothamBold
	giftBtn.TextColor3 = Color3.fromRGB(255, 244, 218)
	giftBtn.TextSize = 11
	giftBtn.Parent = topRightStrip
	addCorner(giftBtn, 8)

	routesBtn = Instance.new("TextButton")
	routesBtn.Position = UDim2.fromOffset(0, 30)
	routesBtn.Size = UDim2.fromOffset(96, 25)
	routesBtn.BackgroundColor3 = Color3.fromRGB(38, 18, 34)
	routesBtn.Font = Enum.Font.GothamBold
	routesBtn.TextColor3 = Color3.fromRGB(255, 198, 222)
	routesBtn.TextSize = 10
	routesBtn.Parent = topRightStrip
	addCorner(routesBtn, 7)

	autoBtn = Instance.new("TextButton")
	autoBtn.Position = UDim2.fromOffset(100, 30)
	autoBtn.Size = UDim2.fromOffset(58, 25)
	autoBtn.BackgroundColor3 = Color3.fromRGB(38, 20, 34)
	autoBtn.Font = Enum.Font.GothamBold
	autoBtn.TextColor3 = Color3.fromRGB(248, 236, 244)
	autoBtn.TextSize = 10
	autoBtn.Parent = topRightStrip
	addCorner(autoBtn, 7)

	langBtn = Instance.new("TextButton")
	langBtn.Position = UDim2.fromOffset(162, 30)
	langBtn.Size = UDim2.fromOffset(30, 25)
	langBtn.BackgroundColor3 = Color3.fromRGB(38, 20, 34)
	langBtn.Font = Enum.Font.GothamBold
	langBtn.TextColor3 = Color3.fromRGB(248, 212, 146)
	langBtn.TextSize = 10
	langBtn.Parent = topRightStrip
	addCorner(langBtn, 7)

	muteBtn = Instance.new("TextButton")
	muteBtn.Position = UDim2.fromOffset(195, 30)
	muteBtn.Size = UDim2.fromOffset(23, 25)
	muteBtn.BackgroundColor3 = Color3.fromRGB(38, 20, 34)
	muteBtn.Font = Enum.Font.GothamBold
	muteBtn.Text = "♪"
	muteBtn.TextColor3 = Color3.fromRGB(248, 236, 244)
	muteBtn.TextSize = 12
	muteBtn.Parent = topRightStrip
	addCorner(muteBtn, 7)

	-- Floating Feedback Toast
	toastFrame = Instance.new("Frame")
	toastFrame.AnchorPoint = Vector2.new(0.5, 0)
	toastFrame.Position = UDim2.new(0.5, 0, 0, 68)
	toastFrame.Size = UDim2.fromOffset(320, 28)
	toastFrame.BackgroundColor3 = Color3.fromRGB(24, 10, 22)
	toastFrame.BackgroundTransparency = 0.12
	toastFrame.Visible = false
	toastFrame.BorderSizePixel = 0
	toastFrame.Parent = screenGui
	addCorner(toastFrame, 14)
	addStroke(toastFrame, Color3.fromRGB(246, 178, 102), 1, 0.25)

	toastLabel = Instance.new("TextLabel")
	toastLabel.Size = UDim2.fromScale(1, 1)
	toastLabel.BackgroundTransparency = 1
	toastLabel.Font = Enum.Font.GothamBold
	toastLabel.TextSize = 12
	toastLabel.Parent = toastFrame

	-- Interactive PULL CLOSER Button (Center Climax Trigger)
	pullCloserBtn = Instance.new("TextButton")
	pullCloserBtn.Name = "PullCloserButton"
	pullCloserBtn.AnchorPoint = Vector2.new(0.5, 0.5)
	pullCloserBtn.Position = UDim2.new(0.5, 0, 0.46, 0)
	pullCloserBtn.Size = UDim2.fromOffset(360, 48)
	pullCloserBtn.BackgroundColor3 = Color3.fromRGB(196, 28, 78)
	pullCloserBtn.Font = Enum.Font.GothamBlack
	pullCloserBtn.TextColor3 = Color3.fromRGB(255, 246, 232)
	pullCloserBtn.TextSize = 14
	pullCloserBtn.Visible = false
	pullCloserBtn.Parent = screenGui
	addCorner(pullCloserBtn, 24)
	addStroke(pullCloserBtn, Color3.fromRGB(252, 198, 118), 2, 0.08)

	pullCloserBtn.Activated:Connect(function()
		pullCloserBtn.Visible = false
		local rStats = profile.Routes[activeRoute.Id]
		rStats.Passion = PureVNLogic.clampStat(rStats.Passion + 16)
		rStats.Affection = PureVNLogic.clampStat(rStats.Affection + 12)
		ActorAndCameraDirector.pulsePassionMoment()
		RomanceAudioController.playPassionChime(true)
		flashRomanticVignette(0.24)
		refreshTopStats("FlushedBreathless", true)
		showToast(
			if isKU()
				then "+16 ✦ نێزیکبوونەوەی گەرم  •  لێدانی دڵی خێراتر بوو!"
				else "+16 ✦ Pulled Closer  •  Heartbeat Racing!",
			Color3.fromRGB(255, 186, 112)
		)
		currentPhase = "MainBeat"
		startTypewriter(
			if isKU() then activeNode.NarrationKU else activeNode.NarrationEN,
			if isKU() then activeNode.SpeakerLineKU else activeNode.SpeakerLineEN
		)
		pushSyncToServer()
	end)

	-- 3-CHOICE OVERLAY STACK (Positioned cleanly above the bottom dialogue panel)
	choicesContainer = Instance.new("Frame")
	choicesContainer.Name = "ChoicesStack"
	choicesContainer.AnchorPoint = Vector2.new(0.5, 1)
	choicesContainer.Position = UDim2.new(0.5, 0, 1, -152)
	choicesContainer.Size = UDim2.fromOffset(660, 166)
	choicesContainer.BackgroundTransparency = 1
	choicesContainer.Visible = false
	choicesContainer.Parent = screenGui

	local choicesLayout = Instance.new("UIListLayout")
	choicesLayout.FillDirection = Enum.FillDirection.Vertical
	choicesLayout.VerticalAlignment = Enum.VerticalAlignment.Bottom
	choicesLayout.Padding = UDim.new(0, 6)
	choicesLayout.SortOrder = Enum.SortOrder.LayoutOrder
	choicesLayout.Parent = choicesContainer

	-- BOTTOM VELVET DIALOGUE GLASS PANEL
	dialoguePanel = Instance.new("Frame")
	dialoguePanel.Name = "DialogueGlassPanel"
	dialoguePanel.AnchorPoint = Vector2.new(0.5, 1)
	dialoguePanel.Position = UDim2.new(0.5, 0, 1, -10)
	dialoguePanel.Size = UDim2.fromOffset(720, 134)
	dialoguePanel.BackgroundColor3 = Color3.fromRGB(16, 7, 17)
	dialoguePanel.BackgroundTransparency = 0.10
	dialoguePanel.BorderSizePixel = 0
	dialoguePanel.Parent = screenGui
	addCorner(dialoguePanel, 16)
	addStroke(dialoguePanel, Color3.fromRGB(218, 92, 138), 1.4, 0.25)

	speakerBadgeLabel = Instance.new("TextLabel")
	speakerBadgeLabel.Position = UDim2.fromOffset(18, 8)
	speakerBadgeLabel.Size = UDim2.fromOffset(190, 22)
	speakerBadgeLabel.BackgroundTransparency = 1
	speakerBadgeLabel.Font = Enum.Font.GothamBlack
	speakerBadgeLabel.TextSize = 16
	speakerBadgeLabel.TextXAlignment = Enum.TextXAlignment.Left
	speakerBadgeLabel.Parent = dialoguePanel

	moodPillLabel = Instance.new("TextLabel")
	moodPillLabel.Position = UDim2.fromOffset(212, 9)
	moodPillLabel.Size = UDim2.fromOffset(220, 20)
	moodPillLabel.BackgroundTransparency = 1
	moodPillLabel.Font = Enum.Font.GothamBold
	moodPillLabel.TextSize = 12
	moodPillLabel.TextXAlignment = Enum.TextXAlignment.Left
	moodPillLabel.Parent = dialoguePanel

	locationLabel = Instance.new("TextLabel")
	locationLabel.AnchorPoint = Vector2.new(1, 0)
	locationLabel.Position = UDim2.new(1, -18, 0, 9)
	locationLabel.Size = UDim2.fromOffset(260, 20)
	locationLabel.BackgroundTransparency = 1
	locationLabel.Font = Enum.Font.GothamMedium
	locationLabel.TextColor3 = Color3.fromRGB(216, 176, 142)
	locationLabel.TextSize = 11
	locationLabel.TextXAlignment = Enum.TextXAlignment.Right
	locationLabel.Parent = dialoguePanel

	narrationLabel = Instance.new("TextLabel")
	narrationLabel.Position = UDim2.fromOffset(18, 32)
	narrationLabel.Size = UDim2.new(1, -36, 0, 38)
	narrationLabel.BackgroundTransparency = 1
	narrationLabel.Font = Enum.Font.GothamMedium
	narrationLabel.TextColor3 = Color3.fromRGB(238, 198, 152)
	narrationLabel.TextSize = 12
	narrationLabel.TextWrapped = true
	narrationLabel.TextXAlignment = Enum.TextXAlignment.Left
	narrationLabel.TextYAlignment = Enum.TextYAlignment.Top
	narrationLabel.Parent = dialoguePanel

	speechLabel = Instance.new("TextLabel")
	speechLabel.Position = UDim2.fromOffset(18, 72)
	speechLabel.Size = UDim2.new(1, -36, 0, 44)
	speechLabel.BackgroundTransparency = 1
	speechLabel.Font = Enum.Font.GothamBold
	speechLabel.TextColor3 = Color3.fromRGB(255, 246, 250)
	speechLabel.TextSize = 14
	speechLabel.TextWrapped = true
	speechLabel.TextXAlignment = Enum.TextXAlignment.Left
	speechLabel.TextYAlignment = Enum.TextYAlignment.Top
	speechLabel.Parent = dialoguePanel

	nextHintLabel = Instance.new("TextLabel")
	nextHintLabel.AnchorPoint = Vector2.new(1, 1)
	nextHintLabel.Position = UDim2.new(1, -16, 1, -5)
	nextHintLabel.Size = UDim2.fromOffset(240, 16)
	nextHintLabel.BackgroundTransparency = 1
	nextHintLabel.Font = Enum.Font.GothamBold
	nextHintLabel.TextColor3 = Color3.fromRGB(255, 128, 168)
	nextHintLabel.TextSize = 11
	nextHintLabel.TextXAlignment = Enum.TextXAlignment.Right
	nextHintLabel.Parent = dialoguePanel

	-- Invisible full-panel tap button on dialogue box for effortless thumb tapping
	local dialogueTapBtn = Instance.new("TextButton")
	dialogueTapBtn.Name = "DialogueTapCatcher"
	dialogueTapBtn.Size = UDim2.fromScale(1, 1)
	dialogueTapBtn.BackgroundTransparency = 1
	dialogueTapBtn.Text = ""
	dialogueTapBtn.Parent = dialoguePanel
	dialogueTapBtn.Activated:Connect(handleDialogueAdvance)

	-- ROUTE SELECTOR CURTAIN & ENDING MODAL OVERLAYS
	routeSelectorOverlay = Instance.new("Frame")
	routeSelectorOverlay.Name = "RouteSelectorOverlay"
	routeSelectorOverlay.Size = UDim2.fromScale(1, 1)
	routeSelectorOverlay.BackgroundColor3 = Color3.fromRGB(10, 4, 12)
	routeSelectorOverlay.BackgroundTransparency = 0.28
	routeSelectorOverlay.Visible = true
	routeSelectorOverlay.ZIndex = 30
	routeSelectorOverlay.Parent = screenGui

	endingOverlay = Instance.new("Frame")
	endingOverlay.Name = "EndingOverlay"
	endingOverlay.Size = UDim2.fromScale(1, 1)
	endingOverlay.BackgroundColor3 = Color3.fromRGB(10, 4, 12)
	endingOverlay.BackgroundTransparency = 0.24
	endingOverlay.Visible = false
	endingOverlay.ZIndex = 35
	endingOverlay.Parent = screenGui

	-- Top-right button handlers
	giftBtn.Activated:Connect(function()
		RomanceAudioController.playTap()
		task.spawn(function()
			local res = Remotes.get().ClaimGiftFunc:InvokeServer()
			if type(res) == "table" and res.Success then
				profile.Diamonds = res.Diamonds
				refreshTopStats()
				RomanceAudioController.playPassionChime(true)
				showToast(
					if isKU()
						then "+75 ♦ دیاریی ئەڵماسی بێبەرامبەر وەرگیرا!"
						else "+75 ♦ Free Romance Diamonds Claimed!",
					Color3.fromRGB(250, 206, 114)
				)
			elseif type(res) == "table" then
				showToast(
					string.format(
						if isKU()
							then "دیاریی داهاتوو دوای %d چرکە ئامادەیە!"
							else "Next free +75 ♦ gift ready in %ds!",
						res.SecondsRemaining or 60
					),
					Color3.fromRGB(246, 152, 182)
				)
			end
		end)
	end)

	routesBtn.Activated:Connect(function()
		RomanceAudioController.playTap()
		rebuildRouteCards()
		routeSelectorOverlay.Visible = true
	end)

	autoBtn.Activated:Connect(function()
		RomanceAudioController.playTap()
		autoPlayEnabled = not autoPlayEnabled
		refreshTopStats()
	end)

	langBtn.Activated:Connect(function()
		RomanceAudioController.playTap()
		profile.Language = if isKU() then "EN" else "KU"
		enterNode(activeNode.Id, true)
		pushSyncToServer()
	end)

	muteBtn.Activated:Connect(function()
		local m = RomanceAudioController.toggleMute()
		muteBtn.Text = if m then "✕" else "♪"
	end)

	-- Auto-Play reader loop
	task.spawn(function()
		while true do
			task.wait(2.8)
			if
				autoPlayEnabled
				and not isTyping
				and not routeSelectorOverlay.Visible
				and not endingOverlay.Visible
				and (currentPhase == "MainBeat" or currentPhase == "ReactionBeat")
			then
				handleDialogueAdvance()
			end
		end
	end)
end

function VNInterfaceController.init()
	buildMainUI()

	-- Fetch persisted profile from server (wrapped safely so UI never hangs)
	task.spawn(function()
		local ok, serverData = pcall(function()
			return Remotes.get().GetProfileFunc:InvokeServer()
		end)
		if ok and type(serverData) == "table" then
			profile = PureVNLogic.sanitizeProfile(serverData)
		end

		local chosenRoute = StoryCatalog.RoutesById[profile.ActiveRouteId] or StoryCatalog.RoutesById.aria
		activeRoute = chosenRoute
		local startNodeId = profile.Routes[chosenRoute.Id].CurrentNodeId
		enterNode(startNodeId, true)
		rebuildRouteCards()
	end)

	-- Stage Aria immediately on frame 1 so the 3D rainy Penthouse Balcony sparkles behind the Velvet Route Cards!
	enterNode(activeRoute.StartNodeId, true)
	rebuildRouteCards()
end

return VNInterfaceController
