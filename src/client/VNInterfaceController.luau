--!strict
--[[
	VNInterfaceController.luau
	Responsive, mobile-first Interactive Romance Visual Novel UI for
	"شەوی مەخمەلی: ڤێلای قەدەغەکراو • Velvet Midnight: Forbidden Villa".
	Features:
	- Live HD 2D Korean Manhwa character stage + Manhwa card thumbnails
	- Exciting Forbidden Villa Episode 1 opening + 4 full 7-chapter spicy routes (32 chapters)
	- Multi-beat back-and-forth flirtatious dialogue progression (Beats[1..N])
	- Dynamic 3-or-4 choice stack + NextRouteId transitions + Chapter Selector modal
	- 100% Free VIP choices, BPM heartbeat sync, Pull-Closer zoom, and 12 Endings
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local PureVNLogic = require(Shared:WaitForChild("PureVNLogic"))
local Remotes = require(Shared:WaitForChild("Remotes"))
local StoryCatalog = require(Shared:WaitForChild("StoryCatalog"))

local ActorAndCameraDirector = require(script.Parent:WaitForChild("ActorAndCameraDirector"))
local ManhwaPortraitRenderer = require(script.Parent:WaitForChild("ManhwaPortraitRenderer"))
local RomanceAudioController = require(script.Parent:WaitForChild("RomanceAudioController"))

type SaveProfile = PureVNLogic.SaveProfile
type CharacterRoute = StoryCatalog.CharacterRoute
type StoryNode = StoryCatalog.StoryNode
type DialogueBeat = StoryCatalog.DialogueBeat
type ChoiceOption = StoryCatalog.ChoiceOption

local VNInterfaceController = {}

local localPlayer = Players.LocalPlayer

local profile: SaveProfile = PureVNLogic.createDefaultProfile()
local activeRoute: CharacterRoute = StoryCatalog.PrologueRoute
local activeNode: StoryNode = activeRoute.Nodes[activeRoute.StartNodeId]
local activeBeatIndex = 1
local currentActorId = "aria"

type NodePhase = "PullCloserGate" | "BeatReading" | "Choices" | "ReactionBeat" | "EndingModal"
local currentPhase: NodePhase = "BeatReading"
local pendingNextRouteId: string? = nil
local pendingNextNodeId: string? = nil

local isTyping = false
local fullTargetSpeech = ""
local typeToken = 0
local autoPlayEnabled = false

-- UI element references
local screenGui: ScreenGui
local uiScale: UIScale
local blushVignette: Frame
local chapterOverlay: Frame
local routeSelectorOverlay: Frame
local endingOverlay: Frame

local charHeaderLabel: TextLabel
local moodPillLabel: TextLabel
local beatCounterLabel: TextLabel
local bpmLabel: TextLabel
local passionFill: Frame
local passionValLabel: TextLabel
local affectionFill: Frame
local affectionValLabel: TextLabel
local diamondLabel: TextLabel
local giftBtn: TextButton
local chaptersBtn: TextButton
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
local quickKissZoomBtn: TextButton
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
	toastFrame.BackgroundTransparency = 0.10
	TweenService:Create(
		toastFrame,
		TweenInfo.new(0.28, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
		{ Position = UDim2.new(0.5, 0, 0, 68) }
	):Play()
	task.delay(2.3, function()
		if toastFrame and toastLabel.Text == msg then
			toastFrame.Visible = false
		end
	end)
end

local function flashRomanticVignette(strength: number)
	if not blushVignette then
		return
	end
	blushVignette.BackgroundTransparency = math.clamp(1 - strength, 0.64, 0.94)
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
	local s = StoryCatalog.SetTitles[setId] or StoryCatalog.SetTitles.InfinityPool
	return if isKU() then s.KU else s.EN
end

local function resolvePortraitActorId(beat: DialogueBeat?): string
	if beat and beat.ActorId and StoryCatalog.RoutesById[beat.ActorId] and beat.ActorId ~= "prologue" then
		return beat.ActorId
	end
	if activeRoute.Id ~= "prologue" then
		return activeRoute.Id
	end
	return if currentActorId ~= "" then currentActorId else "aria"
end

local function getActorThemeColor(actorId: string): Color3
	local r = StoryCatalog.RoutesById[actorId]
	if r then
		return r.ThemeColor
	end
	return activeRoute.ThemeColor
end

local function refreshTopStats(overrideMood: StoryCatalog.MoodId?, isCloseUpBoost: boolean?)
	local rStats = profile.Routes[activeRoute.Id] or profile.Routes.prologue
	local passion = if rStats then rStats.Passion else 20
	local affection = if rStats then rStats.Affection else 20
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
	passionValLabel.Text = string.format("🔥 %d%%", passion)
	affectionValLabel.Text = string.format("💋 %d%%", affection)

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
	chaptersBtn.Text = if isKU()
		then string.format("بەش %d/%d", activeNode.ChapterNumber, activeNode.TotalChapters)
		else string.format("Ch %d/%d", activeNode.ChapterNumber, activeNode.TotalChapters)
	autoBtn.Text = if autoPlayEnabled
		then (if isKU() then "▶ خۆکار: ON" else "▶ Auto: ON")
		else (if isKU() then "▶ خۆکار" else "▶ Auto")
	autoBtn.BackgroundColor3 = if autoPlayEnabled
		then Color3.fromRGB(196, 38, 88)
		else Color3.fromRGB(38, 20, 34)
	langBtn.Text = if isKU() then "EN" else "KU"
	routesBtn.Text = if isKU() then "♥ چیرۆکەکان" else "♥ Stories"
	if quickKissZoomBtn then
		quickKissZoomBtn.Text = if isKU() then "💋 نێزیکبەرەوە" else "💋 Lean Closer"
	end
end

local function startTypewriter(narration: string, spoken: string, isPlayerVoice: boolean?)
	typeToken += 1
	local myToken = typeToken
	local pName = getPlayerDisplay()
	local formattedNarr = StoryCatalog.formatText(narration, pName)
	local formattedSpeech = StoryCatalog.formatText(spoken, pName)

	narrationLabel.Text = formattedNarr
	fullTargetSpeech = formattedSpeech
	speechLabel.Text = ""
	speechLabel.TextColor3 = if isPlayerVoice
		then Color3.fromRGB(255, 224, 168)
		else Color3.fromRGB(255, 246, 250)
	isTyping = true
	nextHintLabel.Text = if isKU() then "✦ کلیک بکە بۆ تەواوکردن..." else "✦ Tap to reveal..."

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
			if i % 5 == 0 then
				RomanceAudioController.playTypeTick()
			end
			task.wait(0.015)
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
local presentBeat: (beatIdx: number, instantCam: boolean?) -> ()
local renderChoicesForCurrentNode: () -> ()
local presentClimaxEnding: () -> ()
local rebuildRouteCards: () -> ()
local rebuildChapterModal: () -> ()

presentBeat = function(beatIdx: number, instantCam: boolean?)
	local beats = activeNode.Beats
	local totalBeats = #beats
	local clampedIdx = math.clamp(beatIdx, 1, math.max(1, totalBeats))
	activeBeatIndex = clampedIdx
	currentPhase = "BeatReading"

	local beat = beats[clampedIdx]
	if not beat then
		return
	end

	local shot = beat.Shot or activeNode.Shot
	local stepCloser = if beat.StepCloserLevel ~= nil then beat.StepCloserLevel else activeNode.StepCloserLevel
	local mood = beat.Mood or activeNode.Mood
	local isPlayer = beat.IsPlayerVoice == true
	local actorId = resolvePortraitActorId(beat)
	currentActorId = actorId

	local isCloseShot = (shot == "CloseGaze" or shot == "WhisperMacro" or shot == "SkylinePair")
	ActorAndCameraDirector.stageSet(activeNode.SetId, shot, instantCam)
	ManhwaPortraitRenderer.presentCharacter(
		actorId,
		stepCloser,
		isCloseShot,
		isPlayer,
		getActorThemeColor(actorId)
	)

	if isPlayer then
		speakerBadgeLabel.Text = (if isKU() then "تۆ • " else "You • ") .. getPlayerDisplay()
		speakerBadgeLabel.TextColor3 = Color3.fromRGB(255, 208, 128)
	else
		speakerBadgeLabel.Text = if isKU() then beat.SpeakerKU else beat.SpeakerEN
		speakerBadgeLabel.TextColor3 = getActorThemeColor(actorId)
	end

	beatCounterLabel.Text = string.format("%d / %d", clampedIdx, totalBeats)
	locationLabel.Text = getSetTitle(activeNode.SetId)
	refreshTopStats(mood, isCloseShot)

	startTypewriter(
		if isKU() then beat.NarrationKU else beat.NarrationEN,
		if isKU() then beat.LineKU else beat.LineEN,
		isPlayer
	)
end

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
	nextHintLabel.Text = if isKU() then "🔥 وەڵامێکی بوێر و سەرنجڕاکێش هەڵبژێرە" else "🔥 Choose your bold move"

	local numChoices = #choices
	local pName = getPlayerDisplay()
	for idx, opt in ipairs(choices) do
		local isVIP = opt.Style == "HotVIP"
		local btnHeight = if numChoices >= 4 then 43 elseif isVIP then 52 else 45

		local btn = Instance.new("TextButton")
		btn.Name = "Choice_" .. idx
		btn.LayoutOrder = idx
		btn.Size = UDim2.new(1, 0, 0, btnHeight)
		btn.AutoButtonColor = true
		btn.BackgroundColor3 = if isVIP
			then Color3.fromRGB(78, 14, 42)
			elseif opt.Style == "Flirty" then Color3.fromRGB(46, 16, 38)
			else Color3.fromRGB(28, 20, 38)
		btn.BackgroundTransparency = 0.06
		btn.BorderSizePixel = 0
		btn.Text = ""
		btn.ZIndex = 13
		btn.Parent = choicesContainer
		addCorner(btn, 11)

		local borderCol = if isVIP
			then Color3.fromRGB(252, 186, 98)
			elseif opt.Style == "Flirty" then Color3.fromRGB(244, 78, 134)
			else Color3.fromRGB(156, 136, 228)
		addStroke(btn, borderCol, if isVIP then 2 else 1.2, 0.10)

		if isVIP then
			local grad = Instance.new("UIGradient")
			grad.Color = ColorSequence.new({
				ColorSequenceKeypoint.new(0, Color3.fromRGB(132, 20, 68)),
				ColorSequenceKeypoint.new(1, Color3.fromRGB(62, 12, 38)),
			})
			grad.Parent = btn
		end

		local txt = Instance.new("TextLabel")
		txt.Position = UDim2.fromOffset(14, 3)
		txt.Size = UDim2.new(1, if opt.DiamondCost > 0 then -88 else -26, 1, -6)
		txt.BackgroundTransparency = 1
		txt.Font = if isVIP then Enum.Font.GothamBold else Enum.Font.GothamMedium
		txt.Text = StoryCatalog.formatText(if isKU() then opt.TextKU else opt.TextEN, pName)
		txt.TextColor3 = if isVIP then Color3.fromRGB(255, 242, 222) else Color3.fromRGB(248, 236, 244)
		txt.TextSize = if numChoices >= 4 then 12 else 13
		txt.TextWrapped = true
		txt.TextXAlignment = Enum.TextXAlignment.Left
		txt.ZIndex = 14
		txt.Parent = btn

		if opt.DiamondCost > 0 then
			local costPill = Instance.new("Frame")
			costPill.AnchorPoint = Vector2.new(1, 0.5)
			costPill.Position = UDim2.new(1, -9, 0.5, 0)
			costPill.Size = UDim2.fromOffset(64, 26)
			costPill.BackgroundColor3 = Color3.fromRGB(246, 186, 86)
			costPill.BorderSizePixel = 0
			costPill.ZIndex = 14
			costPill.Parent = btn
			addCorner(costPill, 8)

			local costLbl = Instance.new("TextLabel")
			costLbl.Size = UDim2.fromScale(1, 1)
			costLbl.BackgroundTransparency = 1
			costLbl.Font = Enum.Font.GothamBlack
			costLbl.Text = string.format("♦ %d", opt.DiamondCost)
			costLbl.TextColor3 = Color3.fromRGB(32, 14, 22)
			costLbl.TextSize = 12
			costLbl.ZIndex = 15
			costLbl.Parent = costPill
		end

		btn.Activated:Connect(function()
			-- 100% Free guarantee: automatically gift free bonus Diamonds if ever needed!
			if profile.Diamonds < opt.DiamondCost then
				profile.Diamonds += opt.DiamondCost
				showToast(
					if isKU()
						then "✦ دیاریی ئەڵماسی بێبەرامبەر چالاک کرا! (100% Free)"
						else "✦ Free VIP Diamond Bonus Granted!",
					Color3.fromRGB(248, 202, 112)
				)
			end

			local targetRouteId = opt.NextRouteId or activeRoute.Id
			local rStats = profile.Routes[targetRouteId] or profile.Routes[activeRoute.Id]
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

			profile.Diamonds = nextD + 18
			rStats.Passion = nextP
			rStats.Affection = nextA
			if activeRoute.Id == "prologue" and targetRouteId ~= "prologue" then
				-- Also carry prologue heat boost into the chosen character's route!
				local pStats = profile.Routes.prologue
				rStats.Passion = PureVNLogic.clampStat(math.max(rStats.Passion, math.floor(pStats.Passion * 0.65) + opt.DeltaPassion))
				rStats.Affection = PureVNLogic.clampStat(math.max(rStats.Affection, math.floor(pStats.Affection * 0.65) + opt.DeltaAffection))
				currentActorId = targetRouteId
			end

			RomanceAudioController.playPassionChime(isVIP)
			if isVIP or opt.DeltaPassion >= 18 then
				ManhwaPortraitRenderer.pulseCloseness()
				flashRomanticVignette(if isVIP then 0.25 else 0.15)
			end

			local reactActor = if opt.NextRouteId and opt.NextRouteId ~= "prologue"
				then opt.NextRouteId
				else currentActorId
			ManhwaPortraitRenderer.presentCharacter(
				reactActor,
				2,
				true,
				false,
				getActorThemeColor(reactActor)
			)
			local actorRoute = StoryCatalog.RoutesById[reactActor]
			if actorRoute and actorRoute.Id ~= "prologue" then
				speakerBadgeLabel.Text = if isKU() then actorRoute.NameKU else actorRoute.NameEN
				speakerBadgeLabel.TextColor3 = actorRoute.ThemeColor
			end

			choicesContainer.Visible = false
			currentPhase = "ReactionBeat"
			pendingNextRouteId = opt.NextRouteId
			pendingNextNodeId = opt.NextNodeId

			refreshTopStats(opt.ReactionMood, true)
			showToast(
				string.format(
					if isKU() then "+%d 🔥 گەرمی   •   +%d 💋 سۆز   (+18 ♦)" else "+%d 🔥 Temptation   •   +%d 💋 Chemistry   (+18 ♦)",
					opt.DeltaPassion,
					opt.DeltaAffection
				),
				if isVIP then Color3.fromRGB(255, 196, 108) else Color3.fromRGB(255, 118, 162)
			)

			startTypewriter(
				if isKU() then opt.ReactionNarrationKU else opt.ReactionNarrationEN,
				if isKU() then opt.ReactionLineKU else opt.ReactionLineEN,
				false
			)
			pushSyncToServer()
		end)
	end
end

presentClimaxEnding = function()
	local endings = activeRoute.Endings
	if not endings then
		rebuildRouteCards()
		routeSelectorOverlay.Visible = true
		return
	end

	currentPhase = "EndingModal"
	local rStats = profile.Routes[activeRoute.Id]
	local tier = PureVNLogic.resolveEndingTier(rStats.Passion, rStats.Affection)
	local endingSpec = endings[tier]

	local endingKey = activeRoute.Id .. "_" .. tier
	if not profile.UnlockedEndings[endingKey] then
		profile.UnlockedEndings[endingKey] = true
		profile.Diamonds += 80
	end
	rStats.Completed = true
	pushSyncToServer()
	refreshTopStats("FlushedBreathless", true)
	ManhwaPortraitRenderer.pulseCloseness()
	RomanceAudioController.playPassionChime(true)
	flashRomanticVignette(0.30)

	for _, c in ipairs(endingOverlay:GetChildren()) do
		c:Destroy()
	end
	endingOverlay.Visible = true

	local card = Instance.new("Frame")
	card.AnchorPoint = Vector2.new(0.5, 0.5)
	card.Position = UDim2.fromScale(0.5, 0.5)
	card.Size = UDim2.fromOffset(560, 340)
	card.BackgroundColor3 = Color3.fromRGB(22, 9, 22)
	card.BackgroundTransparency = 0.04
	card.BorderSizePixel = 0
	card.ZIndex = 36
	card.Parent = endingOverlay
	addCorner(card, 18)
	addStroke(card, Color3.fromRGB(246, 186, 108), 2, 0.1)

	local badge = Instance.new("TextLabel")
	badge.AnchorPoint = Vector2.new(0.5, 0)
	badge.Position = UDim2.new(0.5, 0, 0, 14)
	badge.Size = UDim2.new(1, -32, 0, 24)
	badge.BackgroundTransparency = 1
	badge.Font = Enum.Font.GothamBold
	badge.Text = if isKU()
		then "🔥 کۆتایی ڕۆمانسیی تایبەت کرایەوە! (+80 ♦ خەڵات) 🔥"
		else "🔥 EXCLUSIVE ROMANTIC ENDING UNLOCKED! (+80 ♦ Bonus) 🔥"
	badge.TextColor3 = Color3.fromRGB(246, 198, 118)
	badge.TextSize = 13
	badge.ZIndex = 37
	badge.Parent = card

	local title = Instance.new("TextLabel")
	title.AnchorPoint = Vector2.new(0.5, 0)
	title.Position = UDim2.new(0.5, 0, 0, 42)
	title.Size = UDim2.new(1, -36, 0, 34)
	title.BackgroundTransparency = 1
	title.Font = Enum.Font.GothamBlack
	title.Text = if isKU() then endingSpec.TitleKU else endingSpec.TitleEN
	title.TextColor3 = Color3.fromRGB(255, 112, 158)
	title.TextSize = 20
	title.ZIndex = 37
	title.Parent = card

	local pName = getPlayerDisplay()
	local body = Instance.new("TextLabel")
	body.AnchorPoint = Vector2.new(0.5, 0)
	body.Position = UDim2.new(0.5, 0, 0, 84)
	body.Size = UDim2.new(1, -48, 0, 112)
	body.BackgroundTransparency = 1
	body.Font = Enum.Font.GothamMedium
	body.Text = StoryCatalog.formatText(if isKU() then endingSpec.NarrationKU else endingSpec.NarrationEN, pName)
	body.TextColor3 = Color3.fromRGB(244, 232, 238)
	body.TextSize = 13
	body.TextWrapped = true
	body.ZIndex = 37
	body.Parent = card

	local whisper = Instance.new("TextLabel")
	whisper.AnchorPoint = Vector2.new(0.5, 0)
	whisper.Position = UDim2.new(0.5, 0, 0, 200)
	whisper.Size = UDim2.new(1, -48, 0, 56)
	whisper.BackgroundTransparency = 1
	whisper.Font = Enum.Font.GothamBold
	whisper.Text = StoryCatalog.formatText(if isKU() then endingSpec.FinalWhisperKU else endingSpec.FinalWhisperEN, pName)
	whisper.TextColor3 = Color3.fromRGB(255, 206, 146)
	whisper.TextSize = 14
	whisper.TextWrapped = true
	whisper.ZIndex = 37
	whisper.Parent = card

	local replayBtn = Instance.new("TextButton")
	replayBtn.Position = UDim2.new(0.06, 0, 1, -56)
	replayBtn.Size = UDim2.new(0.42, 0, 0, 40)
	replayBtn.BackgroundColor3 = Color3.fromRGB(54, 22, 42)
	replayBtn.Font = Enum.Font.GothamBold
	replayBtn.Text = if isKU() then "↻ دووبارەکردنەوەی چیرۆک" else "↻ Replay This Route"
	replayBtn.TextColor3 = Color3.fromRGB(255, 236, 244)
	replayBtn.TextSize = 13
	replayBtn.ZIndex = 37
	replayBtn.Parent = card
	addCorner(replayBtn, 10)
	addStroke(replayBtn, Color3.fromRGB(224, 92, 142), 1.2, 0.2)

	local switchBtn = Instance.new("TextButton")
	switchBtn.Position = UDim2.new(0.52, 0, 1, -56)
	switchBtn.Size = UDim2.new(0.42, 0, 0, 40)
	switchBtn.BackgroundColor3 = Color3.fromRGB(198, 36, 86)
	switchBtn.Font = Enum.Font.GothamBlack
	switchBtn.Text = if isKU() then "♥ کارەکتەرێکی نوێ تاقیبکەرەوە" else "♥ Romance Someone New"
	switchBtn.TextColor3 = Color3.fromRGB(255, 250, 252)
	switchBtn.TextSize = 13
	switchBtn.ZIndex = 37
	switchBtn.Parent = card
	addCorner(switchBtn, 10)

	replayBtn.Activated:Connect(function()
		RomanceAudioController.playTap()
		endingOverlay.Visible = false
		rStats.Passion = 22
		rStats.Affection = 22
		rStats.CurrentNodeId = activeRoute.StartNodeId
		rStats.Completed = false
		enterNode(activeRoute.StartNodeId, false)
		pushSyncToServer()
	end)

	switchBtn.Activated:Connect(function()
		RomanceAudioController.playTap()
		endingOverlay.Visible = false
		rebuildRouteCards()
		routeSelectorOverlay.Visible = true
	end)
end

enterNode = function(nodeId: string, instantCam: boolean?)
	local found = activeRoute.Nodes[nodeId] or activeRoute.Nodes[activeRoute.StartNodeId]
	activeNode = found

	local rStats = profile.Routes[activeRoute.Id]
	if rStats then
		rStats.CurrentNodeId = found.Id
		if found.ChapterNumber > rStats.HighestChapter then
			rStats.HighestChapter = found.ChapterNumber
		end
	end

	choicesContainer.Visible = false
	endingOverlay.Visible = false
	chapterOverlay.Visible = false

	local firstBeat = found.Beats[1]
	local actorId = resolvePortraitActorId(firstBeat)
	currentActorId = actorId

	local pullText = if isKU() then found.PullCloserKU else found.PullCloserEN
	if pullText and #pullText > 0 then
		ActorAndCameraDirector.stageSet(found.SetId, found.Shot, instantCam)
		ManhwaPortraitRenderer.presentCharacter(
			actorId,
			found.StepCloserLevel,
			found.Shot == "CloseGaze" or found.Shot == "WhisperMacro",
			false,
			getActorThemeColor(actorId)
		)
		currentPhase = "PullCloserGate"
		pullCloserBtn.Text = pullText
		pullCloserBtn.Visible = true
		speakerBadgeLabel.Text = if firstBeat
			then (if isKU() then firstBeat.SpeakerKU else firstBeat.SpeakerEN)
			else (if isKU() then activeRoute.NameKU else activeRoute.NameEN)
		speakerBadgeLabel.TextColor3 = getActorThemeColor(actorId)
		beatCounterLabel.Text = string.format("1 / %d", math.max(1, #found.Beats))
		locationLabel.Text = getSetTitle(found.SetId)
		narrationLabel.Text = StoryCatalog.formatText(
			if firstBeat then (if isKU() then firstBeat.NarrationKU else firstBeat.NarrationEN) else "",
			getPlayerDisplay()
		)
		speechLabel.Text = ""
		refreshTopStats(found.Mood, false)
		nextHintLabel.Text = if isKU() then "💋 کلیک لە دوگمەی نێزیکبوونەوە بکە" else "💋 Tap Pull Closer above"
	else
		pullCloserBtn.Visible = false
		presentBeat(1, instantCam)
	end
end

local function handleDialogueAdvance()
	if routeSelectorOverlay.Visible or endingOverlay.Visible or chapterOverlay.Visible then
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

	if currentPhase == "BeatReading" then
		if activeBeatIndex < #activeNode.Beats then
			presentBeat(activeBeatIndex + 1, false)
		elseif activeNode.Choices and #activeNode.Choices > 0 then
			renderChoicesForCurrentNode()
		elseif activeNode.IsClimaxEndingTrigger then
			presentClimaxEnding()
		elseif activeNode.NextNodeId then
			enterNode(activeNode.NextNodeId, false)
		end
	elseif currentPhase == "ReactionBeat" then
		local nextRouteKey = pendingNextRouteId
		local nxt = pendingNextNodeId
		pendingNextRouteId = nil
		pendingNextNodeId = nil

		if nextRouteKey and StoryCatalog.RoutesById[nextRouteKey] then
			activeRoute = StoryCatalog.RoutesById[nextRouteKey]
			profile.ActiveRouteId = nextRouteKey
			profile.HasStartedStory = true
		end
		if nxt then
			enterNode(nxt, false)
			pushSyncToServer()
		end
	end
end

rebuildChapterModal = function()
	for _, c in ipairs(chapterOverlay:GetChildren()) do
		c:Destroy()
	end

	local card = Instance.new("Frame")
	card.AnchorPoint = Vector2.new(0.5, 0.5)
	card.Position = UDim2.fromScale(0.5, 0.5)
	card.Size = UDim2.fromOffset(520, 340)
	card.BackgroundColor3 = Color3.fromRGB(20, 8, 20)
	card.BackgroundTransparency = 0.05
	card.BorderSizePixel = 0
	card.ZIndex = 29
	card.Parent = chapterOverlay
	addCorner(card, 16)
	addStroke(card, activeRoute.ThemeColor, 1.6, 0.15)

	local title = Instance.new("TextLabel")
	title.Position = UDim2.fromOffset(18, 12)
	title.Size = UDim2.new(1, -110, 0, 28)
	title.BackgroundTransparency = 1
	title.Font = Enum.Font.GothamBlack
	title.Text = (if isKU() then "هەڵبژاردنی بەش • " else "Select Chapter • ")
		.. (if isKU() then activeRoute.NameKU else activeRoute.NameEN)
	title.TextColor3 = Color3.fromRGB(255, 240, 246)
	title.TextSize = 16
	title.TextXAlignment = Enum.TextXAlignment.Left
	title.ZIndex = 29
	title.Parent = card

	local closeBtn = Instance.new("TextButton")
	closeBtn.AnchorPoint = Vector2.new(1, 0)
	closeBtn.Position = UDim2.new(1, -14, 0, 10)
	closeBtn.Size = UDim2.fromOffset(76, 28)
	closeBtn.BackgroundColor3 = Color3.fromRGB(58, 22, 42)
	closeBtn.Font = Enum.Font.GothamBold
	closeBtn.Text = if isKU() then "داخستن ✕" else "Close ✕"
	closeBtn.TextColor3 = Color3.fromRGB(255, 228, 238)
	closeBtn.TextSize = 12
	closeBtn.ZIndex = 29
	closeBtn.Parent = card
	addCorner(closeBtn, 8)
	closeBtn.Activated:Connect(function()
		RomanceAudioController.playTap()
		chapterOverlay.Visible = false
	end)

	local listFrame = Instance.new("ScrollingFrame")
	listFrame.Position = UDim2.fromOffset(16, 48)
	listFrame.Size = UDim2.new(1, -32, 1, -62)
	listFrame.BackgroundTransparency = 1
	listFrame.BorderSizePixel = 0
	listFrame.ScrollBarThickness = 5
	listFrame.ScrollBarImageColor3 = activeRoute.ThemeColor
	listFrame.CanvasSize = UDim2.fromOffset(0, #activeRoute.ChapterOrder * 44)
	listFrame.ZIndex = 29
	listFrame.Parent = card

	local ll = Instance.new("UIListLayout")
	ll.Padding = UDim.new(0, 6)
	ll.SortOrder = Enum.SortOrder.LayoutOrder
	ll.Parent = listFrame

	for idx, chapNodeId in ipairs(activeRoute.ChapterOrder) do
		local nodeSpec = activeRoute.Nodes[chapNodeId]
		if nodeSpec then
			local isCurrent = (nodeSpec.Id == activeNode.Id)
			local row = Instance.new("TextButton")
			row.LayoutOrder = idx
			row.Size = UDim2.new(1, -8, 0, 38)
			row.BackgroundColor3 = if isCurrent
				then Color3.fromRGB(118, 24, 64)
				else Color3.fromRGB(34, 15, 32)
			row.Font = Enum.Font.GothamBold
			row.Text = "   " .. (if isKU() then nodeSpec.ChapterLabelKU else nodeSpec.ChapterLabelEN)
			row.TextColor3 = if isCurrent
				then Color3.fromRGB(255, 232, 178)
				else Color3.fromRGB(246, 228, 238)
			row.TextSize = 12
			row.TextXAlignment = Enum.TextXAlignment.Left
			row.ZIndex = 29
			row.Parent = listFrame
			addCorner(row, 9)
			addStroke(row, activeRoute.ThemeColor, 1, if isCurrent then 0.05 else 0.55)

			row.Activated:Connect(function()
				RomanceAudioController.playPassionChime(false)
				chapterOverlay.Visible = false
				enterNode(nodeSpec.Id, false)
				pushSyncToServer()
			end)
		end
	end
end

rebuildRouteCards = function()
	for _, child in ipairs(routeSelectorOverlay:GetChildren()) do
		child:Destroy()
	end

	local panel = Instance.new("Frame")
	panel.AnchorPoint = Vector2.new(0.5, 0.5)
	panel.Position = UDim2.fromScale(0.5, 0.5)
	panel.Size = UDim2.fromOffset(756, 408)
	panel.BackgroundColor3 = Color3.fromRGB(15, 6, 17)
	panel.BackgroundTransparency = 0.05
	panel.BorderSizePixel = 0
	panel.ZIndex = 31
	panel.Parent = routeSelectorOverlay
	addCorner(panel, 18)
	addStroke(panel, Color3.fromRGB(242, 176, 108), 1.6, 0.16)

	local header = Instance.new("TextLabel")
	header.Position = UDim2.fromOffset(20, 8)
	header.Size = UDim2.new(1, -210, 0, 26)
	header.BackgroundTransparency = 1
	header.Font = Enum.Font.GothamBlack
	header.Text = if isKU()
		then "شەوی مەخمەلی  •  ڤێلای قەدەغەکراو (٣٢ بەشی وروژێنەر)"
		else "VELVET MIDNIGHT  •  Forbidden Villa (32 Spicy Chapters)"
	header.TextColor3 = Color3.fromRGB(255, 240, 246)
	header.TextSize = 18
	header.TextXAlignment = Enum.TextXAlignment.Left
	header.ZIndex = 32
	header.Parent = panel

	local langSwitchTop = Instance.new("TextButton")
	langSwitchTop.AnchorPoint = Vector2.new(1, 0)
	langSwitchTop.Position = UDim2.new(1, -98, 0, 8)
	langSwitchTop.Size = UDim2.fromOffset(82, 28)
	langSwitchTop.BackgroundColor3 = Color3.fromRGB(48, 22, 40)
	langSwitchTop.Font = Enum.Font.GothamBold
	langSwitchTop.Text = if isKU() then "English" else "کوردی"
	langSwitchTop.TextColor3 = Color3.fromRGB(255, 222, 168)
	langSwitchTop.TextSize = 12
	langSwitchTop.ZIndex = 32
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

	local resumeBtn = Instance.new("TextButton")
	resumeBtn.AnchorPoint = Vector2.new(1, 0)
	resumeBtn.Position = UDim2.new(1, -14, 0, 8)
	resumeBtn.Size = UDim2.fromOffset(78, 28)
	resumeBtn.BackgroundColor3 = Color3.fromRGB(64, 24, 48)
	resumeBtn.Font = Enum.Font.GothamBold
	resumeBtn.Text = if isKU() then "گەڕانەوە ✕" else "Resume ✕"
	resumeBtn.TextColor3 = Color3.fromRGB(255, 232, 242)
	resumeBtn.TextSize = 11
	resumeBtn.ZIndex = 32
	resumeBtn.Parent = panel
	addCorner(resumeBtn, 8)
	resumeBtn.Activated:Connect(function()
		RomanceAudioController.playTap()
		routeSelectorOverlay.Visible = false
	end)

	-- EXCITING OPENING EPISODE HERO BANNER (Prologue 1-4: Midnight Pool Party & Truth-or-Dare!)
	local prologueBanner = Instance.new("TextButton")
	prologueBanner.Name = "PrologueHeroCTA"
	prologueBanner.Position = UDim2.fromOffset(18, 40)
	prologueBanner.Size = UDim2.new(1, -36, 0, 56)
	prologueBanner.BackgroundColor3 = Color3.fromRGB(142, 20, 68)
	prologueBanner.Text = ""
	prologueBanner.AutoButtonColor = true
	prologueBanner.ZIndex = 32
	prologueBanner.Parent = panel
	addCorner(prologueBanner, 12)
	addStroke(prologueBanner, Color3.fromRGB(255, 202, 112), 2, 0.06)

	local pGrad = Instance.new("UIGradient")
	pGrad.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(178, 24, 82)),
		ColorSequenceKeypoint.new(0.5, Color3.fromRGB(112, 18, 62)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(168, 32, 74)),
	})
	pGrad.Parent = prologueBanner

	local pTitle = Instance.new("TextLabel")
	pTitle.Position = UDim2.fromOffset(14, 5)
	pTitle.Size = UDim2.new(1, -170, 0, 22)
	pTitle.BackgroundTransparency = 1
	pTitle.Font = Enum.Font.GothamBlack
	pTitle.Text = if isKU()
		then "🔥 لێرەوە دەست پێ بکە: شەوی یەکەم لە مەلەوانگەی ڤێلای قەدەغەکراو (یاسای $1,000,000)"
		else "🔥 START EPISODE 1: Forbidden Villa Midnight Pool Party & Wicked Truth-or-Dare ($1M Rule)"
	pTitle.TextColor3 = Color3.fromRGB(255, 244, 214)
	pTitle.TextSize = 13
	pTitle.TextTruncate = Enum.TextTruncate.AtEnd
	pTitle.TextXAlignment = Enum.TextXAlignment.Left
	pTitle.ZIndex = 33
	pTitle.Parent = prologueBanner

	local pSub = Instance.new("TextLabel")
	pSub.Position = UDim2.fromOffset(14, 28)
	pSub.Size = UDim2.new(1, -170, 0, 22)
	pSub.BackgroundTransparency = 1
	pSub.Font = Enum.Font.GothamMedium
	pSub.Text = if isKU()
		then "هەر چوار کارەکتەرە سەرنجڕاکێشەکە لە دەورت کۆدەبنەوە و شەڕ لەسەر سەرنجی تۆ دەکەن پێش ئەوەی ڕێگەی خۆت هەڵبژێریت!"
		else "All 4 breathtaking Manhwa characters compete shamelessly for your attention before you claim one after midnight!"
	pSub.TextColor3 = Color3.fromRGB(255, 214, 232)
	pSub.TextSize = 11
	pSub.TextTruncate = Enum.TextTruncate.AtEnd
	pSub.TextXAlignment = Enum.TextXAlignment.Left
	pSub.ZIndex = 33
	pSub.Parent = prologueBanner

	local pStartPill = Instance.new("Frame")
	pStartPill.AnchorPoint = Vector2.new(1, 0.5)
	pStartPill.Position = UDim2.new(1, -12, 0.5, 0)
	pStartPill.Size = UDim2.fromOffset(142, 36)
	pStartPill.BackgroundColor3 = Color3.fromRGB(252, 196, 98)
	pStartPill.BorderSizePixel = 0
	pStartPill.ZIndex = 33
	pStartPill.Parent = prologueBanner
	addCorner(pStartPill, 9)

	local pStartLbl = Instance.new("TextLabel")
	pStartLbl.Size = UDim2.fromScale(1, 1)
	pStartLbl.BackgroundTransparency = 1
	pStartLbl.Font = Enum.Font.GothamBlack
	pStartLbl.Text = if isKU() then "▶ دەستپێکردن!" else "▶ PLAY OPENING!"
	pStartLbl.TextColor3 = Color3.fromRGB(34, 10, 22)
	pStartLbl.TextSize = 13
	pStartLbl.ZIndex = 34
	pStartLbl.Parent = pStartPill

	prologueBanner.Activated:Connect(function()
		RomanceAudioController.playPassionChime(true)
		profile.ActiveRouteId = "prologue"
		profile.HasStartedStory = true
		activeRoute = StoryCatalog.PrologueRoute
		local pStats = profile.Routes.prologue
		local nodeToOpen = if pStats.CurrentNodeId and activeRoute.Nodes[pStats.CurrentNodeId]
			then pStats.CurrentNodeId
			else "prologue_1"
		routeSelectorOverlay.Visible = false
		enterNode(nodeToOpen, false)
		pushSyncToServer()
	end)

	-- 4 KOREAN MANHWA CHARACTER ROUTE CARDS WITH REAL PORTRAIT THUMBNAILS!
	local gridHolder = Instance.new("Frame")
	gridHolder.Position = UDim2.fromOffset(18, 104)
	gridHolder.Size = UDim2.new(1, -36, 1, -114)
	gridHolder.BackgroundTransparency = 1
	gridHolder.ZIndex = 32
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
		card.Size = UDim2.fromOffset(172, 290)
		card.BackgroundColor3 = Color3.fromRGB(28, 12, 28)
		card.BorderSizePixel = 0
		card.ZIndex = 32
		card.Parent = gridHolder
		addCorner(card, 14)
		addStroke(card, route.ThemeColor, 1.5, 0.14)

		local topAccent = Instance.new("Frame")
		topAccent.Size = UDim2.new(1, 0, 0, 5)
		topAccent.BackgroundColor3 = route.ThemeColor
		topAccent.BorderSizePixel = 0
		topAccent.ZIndex = 33
		topAccent.Parent = card
		addCorner(topAccent, 14)

		local badge = Instance.new("TextLabel")
		badge.Position = UDim2.fromOffset(8, 10)
		badge.Size = UDim2.new(1, -16, 0, 16)
		badge.BackgroundTransparency = 1
		badge.Font = Enum.Font.GothamBold
		badge.Text = if isKU() then route.BadgeKU else route.BadgeEN
		badge.TextColor3 = Color3.fromRGB(248, 198, 118)
		badge.TextSize = 10
		badge.TextTruncate = Enum.TextTruncate.AtEnd
		badge.TextXAlignment = Enum.TextXAlignment.Left
		badge.ZIndex = 33
		badge.Parent = card

		local rName = Instance.new("TextLabel")
		rName.Position = UDim2.fromOffset(8, 27)
		rName.Size = UDim2.new(1, -16, 0, 22)
		rName.BackgroundTransparency = 1
		rName.Font = Enum.Font.GothamBlack
		rName.Text = if isKU() then route.NameKU else route.NameEN
		rName.TextColor3 = Color3.fromRGB(255, 244, 248)
		rName.TextSize = 16
		rName.TextXAlignment = Enum.TextXAlignment.Left
		rName.ZIndex = 33
		rName.Parent = card

		local rRole = Instance.new("TextLabel")
		rRole.Position = UDim2.fromOffset(8, 49)
		rRole.Size = UDim2.new(1, -16, 0, 32)
		rRole.BackgroundTransparency = 1
		rRole.Font = Enum.Font.GothamMedium
		rRole.Text = if isKU() then route.TitleKU else route.TitleEN
		rRole.TextColor3 = route.ThemeColor
		rRole.TextSize = 10
		rRole.TextWrapped = true
		rRole.TextXAlignment = Enum.TextXAlignment.Left
		rRole.ZIndex = 33
		rRole.Parent = card

		-- Real HD Korean Manhwa Character Portrait inside the card!
		ManhwaPortraitRenderer.createCardThumbnail(route.Id, card)

		local rStats = profile.Routes[route.Id]
		local statLbl = Instance.new("TextLabel")
		statLbl.Position = UDim2.fromOffset(8, 220)
		statLbl.Size = UDim2.new(1, -16, 0, 20)
		statLbl.BackgroundTransparency = 1
		statLbl.Font = Enum.Font.GothamBold
		statLbl.Text = string.format(
			"🔥 %d%%  •  💋 %d%%  •  %d/7",
			rStats.Passion,
			rStats.Affection,
			rStats.HighestChapter
		)
		statLbl.TextColor3 = Color3.fromRGB(255, 174, 202)
		statLbl.TextSize = 10
		statLbl.TextXAlignment = Enum.TextXAlignment.Center
		statLbl.ZIndex = 33
		statLbl.Parent = card

		local playBtn = Instance.new("TextButton")
		playBtn.Position = UDim2.new(0, 8, 1, -42)
		playBtn.Size = UDim2.new(1, -16, 0, 34)
		playBtn.BackgroundColor3 = route.ThemeColor
		playBtn.Font = Enum.Font.GothamBlack
		playBtn.Text = if rStats.Completed
			then (if isKU() then "↻ دووبارەکردنەوە" else "↻ Replay Route")
			else (if isKU() then "♥ چیرۆکی تایبەت (٧ بەش)" else "♥ Full Route (7 Ch)")
		playBtn.TextColor3 = Color3.fromRGB(255, 252, 254)
		playBtn.TextSize = 11
		playBtn.ZIndex = 33
		playBtn.Parent = card
		addCorner(playBtn, 9)

		playBtn.Activated:Connect(function()
			RomanceAudioController.playPassionChime(false)
			profile.ActiveRouteId = route.Id
			profile.HasStartedStory = true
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
	screenGui.ZIndexBehavior = Enum.ZIndexBehavior.Global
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
			uiScale.Scale = math.clamp(math.min(vp.X / 820, vp.Y / 435), 0.68, 1.12)
		end
	end
	updateResponsiveScale()
	if workspace.CurrentCamera then
		workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(updateResponsiveScale)
	end

	-- Layer 1: Soft rose-crimson blush pulse
	blushVignette = Instance.new("Frame")
	blushVignette.Name = "BlushVignette"
	blushVignette.Size = UDim2.fromScale(1, 1)
	blushVignette.BackgroundColor3 = Color3.fromRGB(218, 36, 92)
	blushVignette.BackgroundTransparency = 1
	blushVignette.BorderSizePixel = 0
	blushVignette.ZIndex = 1
	blushVignette.Active = false
	blushVignette.Parent = screenGui

	-- Layer 2: Live 2D Korean Manhwa Character Portrait Stage!
	ManhwaPortraitRenderer.mountStage(screenGui)

	-- TOP CENTER STATUS PILL (leaves top-left 120px 100% clear of Roblox CoreGui icons!)
	local topCenterBar = Instance.new("Frame")
	topCenterBar.Name = "TopRomanceHeader"
	topCenterBar.AnchorPoint = Vector2.new(0.5, 0)
	topCenterBar.Position = UDim2.new(0.39, 0, 0, 8)
	topCenterBar.Size = UDim2.fromOffset(396, 52)
	topCenterBar.BackgroundColor3 = Color3.fromRGB(18, 8, 19)
	topCenterBar.BackgroundTransparency = 0.14
	topCenterBar.BorderSizePixel = 0
	topCenterBar.ZIndex = 10
	topCenterBar.Parent = screenGui
	addCorner(topCenterBar, 14)
	addStroke(topCenterBar, Color3.fromRGB(198, 72, 122), 1.2, 0.35)

	charHeaderLabel = Instance.new("TextLabel")
	charHeaderLabel.Position = UDim2.fromOffset(12, 4)
	charHeaderLabel.Size = UDim2.fromOffset(258, 20)
	charHeaderLabel.BackgroundTransparency = 1
	charHeaderLabel.Font = Enum.Font.GothamBold
	charHeaderLabel.TextColor3 = Color3.fromRGB(255, 240, 246)
	charHeaderLabel.TextSize = 11
	charHeaderLabel.TextTruncate = Enum.TextTruncate.AtEnd
	charHeaderLabel.TextXAlignment = Enum.TextXAlignment.Left
	charHeaderLabel.ZIndex = 11
	charHeaderLabel.Parent = topCenterBar

	bpmLabel = Instance.new("TextLabel")
	bpmLabel.AnchorPoint = Vector2.new(1, 0)
	bpmLabel.Position = UDim2.new(1, -12, 0, 4)
	bpmLabel.Size = UDim2.fromOffset(108, 20)
	bpmLabel.BackgroundTransparency = 1
	bpmLabel.Font = Enum.Font.GothamBlack
	bpmLabel.TextColor3 = Color3.fromRGB(255, 96, 138)
	bpmLabel.TextSize = 12
	bpmLabel.TextXAlignment = Enum.TextXAlignment.Right
	bpmLabel.ZIndex = 11
	bpmLabel.Parent = topCenterBar

	-- Temptation Meter (🔥)
	local pTrack = Instance.new("Frame")
	pTrack.Position = UDim2.fromOffset(12, 30)
	pTrack.Size = UDim2.fromOffset(108, 7)
	pTrack.BackgroundColor3 = Color3.fromRGB(54, 22, 38)
	pTrack.BorderSizePixel = 0
	pTrack.ZIndex = 11
	pTrack.Parent = topCenterBar
	addCorner(pTrack, 4)

	passionFill = Instance.new("Frame")
	passionFill.Size = UDim2.fromScale(0.25, 1)
	passionFill.BackgroundColor3 = Color3.fromRGB(246, 82, 118)
	passionFill.BorderSizePixel = 0
	passionFill.ZIndex = 12
	passionFill.Parent = pTrack
	addCorner(passionFill, 4)

	passionValLabel = Instance.new("TextLabel")
	passionValLabel.Position = UDim2.fromOffset(124, 25)
	passionValLabel.Size = UDim2.fromOffset(62, 16)
	passionValLabel.BackgroundTransparency = 1
	passionValLabel.Font = Enum.Font.GothamBold
	passionValLabel.TextColor3 = Color3.fromRGB(255, 148, 172)
	passionValLabel.TextSize = 11
	passionValLabel.TextXAlignment = Enum.TextXAlignment.Left
	passionValLabel.ZIndex = 11
	passionValLabel.Parent = topCenterBar

	-- Chemistry Meter (💋)
	local aTrack = Instance.new("Frame")
	aTrack.Position = UDim2.fromOffset(194, 30)
	aTrack.Size = UDim2.fromOffset(108, 7)
	aTrack.BackgroundColor3 = Color3.fromRGB(48, 24, 48)
	aTrack.BorderSizePixel = 0
	aTrack.ZIndex = 11
	aTrack.Parent = topCenterBar
	addCorner(aTrack, 4)

	affectionFill = Instance.new("Frame")
	affectionFill.Size = UDim2.fromScale(0.25, 1)
	affectionFill.BackgroundColor3 = Color3.fromRGB(244, 178, 102)
	affectionFill.BorderSizePixel = 0
	affectionFill.ZIndex = 12
	affectionFill.Parent = aTrack
	addCorner(affectionFill, 4)

	affectionValLabel = Instance.new("TextLabel")
	affectionValLabel.Position = UDim2.fromOffset(306, 25)
	affectionValLabel.Size = UDim2.fromOffset(78, 16)
	affectionValLabel.BackgroundTransparency = 1
	affectionValLabel.Font = Enum.Font.GothamBold
	affectionValLabel.TextColor3 = Color3.fromRGB(248, 206, 138)
	affectionValLabel.TextSize = 11
	affectionValLabel.TextXAlignment = Enum.TextXAlignment.Left
	affectionValLabel.ZIndex = 11
	affectionValLabel.Parent = topCenterBar

	-- TOP RIGHT COMPACT CONTROL STRIP
	local topRightStrip = Instance.new("Frame")
	topRightStrip.Name = "TopRightControls"
	topRightStrip.AnchorPoint = Vector2.new(1, 0)
	topRightStrip.Position = UDim2.new(1, -10, 0, 8)
	topRightStrip.Size = UDim2.fromOffset(252, 56)
	topRightStrip.BackgroundTransparency = 1
	topRightStrip.ZIndex = 10
	topRightStrip.Parent = screenGui

	local diamondPill = Instance.new("Frame")
	diamondPill.Position = UDim2.fromOffset(0, 0)
	diamondPill.Size = UDim2.fromOffset(78, 25)
	diamondPill.BackgroundColor3 = Color3.fromRGB(24, 12, 24)
	diamondPill.BackgroundTransparency = 0.12
	diamondPill.BorderSizePixel = 0
	diamondPill.ZIndex = 11
	diamondPill.Parent = topRightStrip
	addCorner(diamondPill, 8)
	addStroke(diamondPill, Color3.fromRGB(242, 186, 98), 1, 0.3)

	diamondLabel = Instance.new("TextLabel")
	diamondLabel.Size = UDim2.fromScale(1, 1)
	diamondLabel.BackgroundTransparency = 1
	diamondLabel.Font = Enum.Font.GothamBlack
	diamondLabel.TextColor3 = Color3.fromRGB(248, 204, 118)
	diamondLabel.TextSize = 12
	diamondLabel.ZIndex = 12
	diamondLabel.Parent = diamondPill

	giftBtn = Instance.new("TextButton")
	giftBtn.Position = UDim2.fromOffset(82, 0)
	giftBtn.Size = UDim2.fromOffset(92, 25)
	giftBtn.BackgroundColor3 = Color3.fromRGB(168, 36, 82)
	giftBtn.Font = Enum.Font.GothamBold
	giftBtn.TextColor3 = Color3.fromRGB(255, 244, 218)
	giftBtn.TextSize = 10
	giftBtn.ZIndex = 11
	giftBtn.Parent = topRightStrip
	addCorner(giftBtn, 8)

	chaptersBtn = Instance.new("TextButton")
	chaptersBtn.Position = UDim2.fromOffset(178, 0)
	chaptersBtn.Size = UDim2.fromOffset(74, 25)
	chaptersBtn.BackgroundColor3 = Color3.fromRGB(48, 20, 42)
	chaptersBtn.Font = Enum.Font.GothamBold
	chaptersBtn.TextColor3 = Color3.fromRGB(255, 216, 152)
	chaptersBtn.TextSize = 10
	chaptersBtn.ZIndex = 11
	chaptersBtn.Parent = topRightStrip
	addCorner(chaptersBtn, 8)

	routesBtn = Instance.new("TextButton")
	routesBtn.Position = UDim2.fromOffset(0, 30)
	routesBtn.Size = UDim2.fromOffset(96, 25)
	routesBtn.BackgroundColor3 = Color3.fromRGB(38, 18, 34)
	routesBtn.Font = Enum.Font.GothamBold
	routesBtn.TextColor3 = Color3.fromRGB(255, 198, 222)
	routesBtn.TextSize = 10
	routesBtn.ZIndex = 11
	routesBtn.Parent = topRightStrip
	addCorner(routesBtn, 7)

	autoBtn = Instance.new("TextButton")
	autoBtn.Position = UDim2.fromOffset(100, 30)
	autoBtn.Size = UDim2.fromOffset(88, 25)
	autoBtn.BackgroundColor3 = Color3.fromRGB(38, 20, 34)
	autoBtn.Font = Enum.Font.GothamBold
	autoBtn.TextColor3 = Color3.fromRGB(248, 236, 244)
	autoBtn.TextSize = 10
	autoBtn.ZIndex = 11
	autoBtn.Parent = topRightStrip
	addCorner(autoBtn, 7)

	langBtn = Instance.new("TextButton")
	langBtn.Position = UDim2.fromOffset(192, 30)
	langBtn.Size = UDim2.fromOffset(32, 25)
	langBtn.BackgroundColor3 = Color3.fromRGB(38, 20, 34)
	langBtn.Font = Enum.Font.GothamBold
	langBtn.TextColor3 = Color3.fromRGB(248, 212, 146)
	langBtn.TextSize = 10
	langBtn.ZIndex = 11
	langBtn.Parent = topRightStrip
	addCorner(langBtn, 7)

	muteBtn = Instance.new("TextButton")
	muteBtn.Position = UDim2.fromOffset(228, 30)
	muteBtn.Size = UDim2.fromOffset(24, 25)
	muteBtn.BackgroundColor3 = Color3.fromRGB(38, 20, 34)
	muteBtn.Font = Enum.Font.GothamBold
	muteBtn.Text = "♪"
	muteBtn.TextColor3 = Color3.fromRGB(248, 236, 244)
	muteBtn.TextSize = 12
	muteBtn.ZIndex = 11
	muteBtn.Parent = topRightStrip
	addCorner(muteBtn, 7)

	-- Subtle anytime "Lean Closer" button on left edge of dialogue panel!
	quickKissZoomBtn = Instance.new("TextButton")
	quickKissZoomBtn.AnchorPoint = Vector2.new(1, 1)
	quickKissZoomBtn.Position = UDim2.new(1, -14, 1, -150)
	quickKissZoomBtn.Size = UDim2.fromOffset(118, 28)
	quickKissZoomBtn.BackgroundColor3 = Color3.fromRGB(98, 18, 52)
	quickKissZoomBtn.BackgroundTransparency = 0.14
	quickKissZoomBtn.Font = Enum.Font.GothamBold
	quickKissZoomBtn.TextColor3 = Color3.fromRGB(255, 224, 236)
	quickKissZoomBtn.TextSize = 11
	quickKissZoomBtn.ZIndex = 11
	quickKissZoomBtn.Parent = screenGui
	addCorner(quickKissZoomBtn, 14)
	addStroke(quickKissZoomBtn, Color3.fromRGB(246, 118, 162), 1, 0.25)

	quickKissZoomBtn.Activated:Connect(function()
		local rStats = profile.Routes[activeRoute.Id]
		if rStats then
			rStats.Passion = PureVNLogic.clampStat(rStats.Passion + 3)
		end
		ManhwaPortraitRenderer.pulseCloseness()
		RomanceAudioController.playPassionChime(false)
		flashRomanticVignette(0.14)
		refreshTopStats("BitingLip", true)
	end)

	-- Floating Feedback Toast
	toastFrame = Instance.new("Frame")
	toastFrame.AnchorPoint = Vector2.new(0.5, 0)
	toastFrame.Position = UDim2.new(0.5, 0, 0, 68)
	toastFrame.Size = UDim2.fromOffset(360, 28)
	toastFrame.BackgroundColor3 = Color3.fromRGB(24, 10, 22)
	toastFrame.BackgroundTransparency = 0.10
	toastFrame.Visible = false
	toastFrame.BorderSizePixel = 0
	toastFrame.ZIndex = 22
	toastFrame.Parent = screenGui
	addCorner(toastFrame, 14)
	addStroke(toastFrame, Color3.fromRGB(246, 178, 102), 1, 0.25)

	toastLabel = Instance.new("TextLabel")
	toastLabel.Size = UDim2.fromScale(1, 1)
	toastLabel.BackgroundTransparency = 1
	toastLabel.Font = Enum.Font.GothamBold
	toastLabel.TextSize = 12
	toastLabel.ZIndex = 23
	toastLabel.Parent = toastFrame

	-- Interactive PULL CLOSER Button (Climax Trigger)
	pullCloserBtn = Instance.new("TextButton")
	pullCloserBtn.Name = "PullCloserButton"
	pullCloserBtn.AnchorPoint = Vector2.new(0.5, 0.5)
	pullCloserBtn.Position = UDim2.new(0.5, 0, 0.52, 0)
	pullCloserBtn.Size = UDim2.fromOffset(380, 48)
	pullCloserBtn.BackgroundColor3 = Color3.fromRGB(196, 28, 78)
	pullCloserBtn.Font = Enum.Font.GothamBlack
	pullCloserBtn.TextColor3 = Color3.fromRGB(255, 246, 232)
	pullCloserBtn.TextSize = 14
	pullCloserBtn.Visible = false
	pullCloserBtn.ZIndex = 15
	pullCloserBtn.Parent = screenGui
	addCorner(pullCloserBtn, 24)
	addStroke(pullCloserBtn, Color3.fromRGB(252, 198, 118), 2, 0.08)

	pullCloserBtn.Activated:Connect(function()
		pullCloserBtn.Visible = false
		local rStats = profile.Routes[activeRoute.Id]
		if rStats then
			rStats.Passion = PureVNLogic.clampStat(rStats.Passion + 16)
			rStats.Affection = PureVNLogic.clampStat(rStats.Affection + 12)
		end
		ManhwaPortraitRenderer.pulseCloseness()
		RomanceAudioController.playPassionChime(true)
		flashRomanticVignette(0.24)
		showToast(
			if isKU()
				then "+16 🔥 نێزیکبوونەوەی گەرم  •  هەناسەکانی لەسەر لێوتە!"
				else "+16 🔥 Pulled Closer  •  Heartbeat Racing!",
			Color3.fromRGB(255, 186, 112)
		)
		presentBeat(1, false)
		pushSyncToServer()
	end)

	-- 3-OR-4 CHOICE OVERLAY STACK
	choicesContainer = Instance.new("Frame")
	choicesContainer.Name = "ChoicesStack"
	choicesContainer.AnchorPoint = Vector2.new(0.5, 1)
	choicesContainer.Position = UDim2.new(0.5, 0, 1, -150)
	choicesContainer.Size = UDim2.fromOffset(668, 196)
	choicesContainer.BackgroundTransparency = 1
	choicesContainer.Visible = false
	choicesContainer.ZIndex = 13
	choicesContainer.Parent = screenGui

	local choicesLayout = Instance.new("UIListLayout")
	choicesLayout.FillDirection = Enum.FillDirection.Vertical
	choicesLayout.VerticalAlignment = Enum.VerticalAlignment.Bottom
	choicesLayout.Padding = UDim.new(0, 5)
	choicesLayout.SortOrder = Enum.SortOrder.LayoutOrder
	choicesLayout.Parent = choicesContainer

	-- BOTTOM VELVET DIALOGUE GLASS PANEL
	dialoguePanel = Instance.new("Frame")
	dialoguePanel.Name = "DialogueGlassPanel"
	dialoguePanel.AnchorPoint = Vector2.new(0.5, 1)
	dialoguePanel.Position = UDim2.new(0.5, 0, 1, -8)
	dialoguePanel.Size = UDim2.fromOffset(736, 136)
	dialoguePanel.BackgroundColor3 = Color3.fromRGB(15, 6, 17)
	dialoguePanel.BackgroundTransparency = 0.11
	dialoguePanel.BorderSizePixel = 0
	dialoguePanel.ZIndex = 14
	dialoguePanel.Parent = screenGui
	addCorner(dialoguePanel, 16)
	addStroke(dialoguePanel, Color3.fromRGB(218, 92, 138), 1.4, 0.24)

	speakerBadgeLabel = Instance.new("TextLabel")
	speakerBadgeLabel.Position = UDim2.fromOffset(18, 7)
	speakerBadgeLabel.Size = UDim2.fromOffset(210, 22)
	speakerBadgeLabel.BackgroundTransparency = 1
	speakerBadgeLabel.Font = Enum.Font.GothamBlack
	speakerBadgeLabel.TextSize = 15
	speakerBadgeLabel.TextTruncate = Enum.TextTruncate.AtEnd
	speakerBadgeLabel.TextXAlignment = Enum.TextXAlignment.Left
	speakerBadgeLabel.ZIndex = 15
	speakerBadgeLabel.Parent = dialoguePanel

	moodPillLabel = Instance.new("TextLabel")
	moodPillLabel.Position = UDim2.fromOffset(232, 8)
	moodPillLabel.Size = UDim2.fromOffset(224, 20)
	moodPillLabel.BackgroundTransparency = 1
	moodPillLabel.Font = Enum.Font.GothamBold
	moodPillLabel.TextSize = 11
	moodPillLabel.TextTruncate = Enum.TextTruncate.AtEnd
	moodPillLabel.TextXAlignment = Enum.TextXAlignment.Left
	moodPillLabel.ZIndex = 15
	moodPillLabel.Parent = dialoguePanel

	locationLabel = Instance.new("TextLabel")
	locationLabel.AnchorPoint = Vector2.new(1, 0)
	locationLabel.Position = UDim2.new(1, -64, 0, 8)
	locationLabel.Size = UDim2.fromOffset(220, 20)
	locationLabel.BackgroundTransparency = 1
	locationLabel.Font = Enum.Font.GothamMedium
	locationLabel.TextColor3 = Color3.fromRGB(216, 176, 142)
	locationLabel.TextSize = 11
	locationLabel.TextTruncate = Enum.TextTruncate.AtEnd
	locationLabel.TextXAlignment = Enum.TextXAlignment.Right
	locationLabel.ZIndex = 15
	locationLabel.Parent = dialoguePanel

	beatCounterLabel = Instance.new("TextLabel")
	beatCounterLabel.AnchorPoint = Vector2.new(1, 0)
	beatCounterLabel.Position = UDim2.new(1, -16, 0, 8)
	beatCounterLabel.Size = UDim2.fromOffset(42, 20)
	beatCounterLabel.BackgroundTransparency = 1
	beatCounterLabel.Font = Enum.Font.GothamBold
	beatCounterLabel.TextColor3 = Color3.fromRGB(255, 152, 188)
	beatCounterLabel.TextSize = 11
	beatCounterLabel.TextXAlignment = Enum.TextXAlignment.Right
	beatCounterLabel.ZIndex = 15
	beatCounterLabel.Parent = dialoguePanel

	narrationLabel = Instance.new("TextLabel")
	narrationLabel.Position = UDim2.fromOffset(18, 30)
	narrationLabel.Size = UDim2.new(1, -36, 0, 38)
	narrationLabel.BackgroundTransparency = 1
	narrationLabel.Font = Enum.Font.GothamMedium
	narrationLabel.TextColor3 = Color3.fromRGB(238, 198, 152)
	narrationLabel.TextSize = 12
	narrationLabel.TextWrapped = true
	narrationLabel.TextXAlignment = Enum.TextXAlignment.Left
	narrationLabel.TextYAlignment = Enum.TextYAlignment.Top
	narrationLabel.ZIndex = 15
	narrationLabel.Parent = dialoguePanel

	speechLabel = Instance.new("TextLabel")
	speechLabel.Position = UDim2.fromOffset(18, 70)
	speechLabel.Size = UDim2.new(1, -36, 0, 46)
	speechLabel.BackgroundTransparency = 1
	speechLabel.Font = Enum.Font.GothamBold
	speechLabel.TextColor3 = Color3.fromRGB(255, 246, 250)
	speechLabel.TextSize = 13
	speechLabel.TextWrapped = true
	speechLabel.TextXAlignment = Enum.TextXAlignment.Left
	speechLabel.TextYAlignment = Enum.TextYAlignment.Top
	speechLabel.ZIndex = 15
	speechLabel.Parent = dialoguePanel

	nextHintLabel = Instance.new("TextLabel")
	nextHintLabel.AnchorPoint = Vector2.new(1, 1)
	nextHintLabel.Position = UDim2.new(1, -16, 1, -5)
	nextHintLabel.Size = UDim2.fromOffset(250, 16)
	nextHintLabel.BackgroundTransparency = 1
	nextHintLabel.Font = Enum.Font.GothamBold
	nextHintLabel.TextColor3 = Color3.fromRGB(255, 128, 168)
	nextHintLabel.TextSize = 11
	nextHintLabel.TextXAlignment = Enum.TextXAlignment.Right
	nextHintLabel.ZIndex = 15
	nextHintLabel.Parent = dialoguePanel

	local dialogueTapBtn = Instance.new("TextButton")
	dialogueTapBtn.Name = "DialogueTapCatcher"
	dialogueTapBtn.Size = UDim2.fromScale(1, 1)
	dialogueTapBtn.BackgroundTransparency = 1
	dialogueTapBtn.Text = ""
	dialogueTapBtn.ZIndex = 16
	dialogueTapBtn.Parent = dialoguePanel
	dialogueTapBtn.Activated:Connect(handleDialogueAdvance)

	-- CHAPTER SELECTOR, ROUTE CURTAIN & ENDING OVERLAYS
	chapterOverlay = Instance.new("Frame")
	chapterOverlay.Name = "ChapterOverlay"
	chapterOverlay.Size = UDim2.fromScale(1, 1)
	chapterOverlay.BackgroundColor3 = Color3.fromRGB(10, 4, 12)
	chapterOverlay.BackgroundTransparency = 0.28
	chapterOverlay.Visible = false
	chapterOverlay.ZIndex = 28
	chapterOverlay.Parent = screenGui

	routeSelectorOverlay = Instance.new("Frame")
	routeSelectorOverlay.Name = "RouteSelectorOverlay"
	routeSelectorOverlay.Size = UDim2.fromScale(1, 1)
	routeSelectorOverlay.BackgroundColor3 = Color3.fromRGB(10, 4, 12)
	routeSelectorOverlay.BackgroundTransparency = 0.26
	routeSelectorOverlay.Visible = true
	routeSelectorOverlay.ZIndex = 30
	routeSelectorOverlay.Parent = screenGui

	endingOverlay = Instance.new("Frame")
	endingOverlay.Name = "EndingOverlay"
	endingOverlay.Size = UDim2.fromScale(1, 1)
	endingOverlay.BackgroundColor3 = Color3.fromRGB(10, 4, 12)
	endingOverlay.BackgroundTransparency = 0.22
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

	chaptersBtn.Activated:Connect(function()
		RomanceAudioController.playTap()
		rebuildChapterModal()
		chapterOverlay.Visible = true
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
		if currentPhase == "Choices" then
			presentBeat(#activeNode.Beats, true)
			renderChoicesForCurrentNode()
		else
			presentBeat(activeBeatIndex, true)
		end
		pushSyncToServer()
	end)

	muteBtn.Activated:Connect(function()
		local m = RomanceAudioController.toggleMute()
		muteBtn.Text = if m then "✕" else "♪"
	end)

	-- Auto-Play reader loop
	task.spawn(function()
		while true do
			task.wait(2.9)
			if
				autoPlayEnabled
				and not isTyping
				and not routeSelectorOverlay.Visible
				and not endingOverlay.Visible
				and not chapterOverlay.Visible
				and (currentPhase == "BeatReading" or currentPhase == "ReactionBeat")
			then
				handleDialogueAdvance()
			end
		end
	end)
end

function VNInterfaceController.init()
	buildMainUI()

	task.spawn(function()
		local ok, serverData = pcall(function()
			return Remotes.get().GetProfileFunc:InvokeServer()
		end)
		if ok and type(serverData) == "table" then
			profile = PureVNLogic.sanitizeProfile(serverData)
		end

		local chosenRoute = StoryCatalog.RoutesById[profile.ActiveRouteId] or StoryCatalog.PrologueRoute
		activeRoute = chosenRoute
		local rStats = profile.Routes[chosenRoute.Id]
		local startNodeId = if rStats and chosenRoute.Nodes[rStats.CurrentNodeId]
			then rStats.CurrentNodeId
			else chosenRoute.StartNodeId
		enterNode(startNodeId, true)
		rebuildRouteCards()
	end)

	enterNode(activeRoute.StartNodeId, true)
	rebuildRouteCards()
end

return VNInterfaceController
