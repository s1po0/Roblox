--!strict
--[[
	ManhwaPortraitRenderer.luau
	Decodes and renders the 4 ultra-detailed 2D Korean Manhwa character illustrations
	(Aria, Layla, Selin, Darian) into GPU-cached CanvasGroups with zero external assets,
	driving smooth breathing, speaker focus, blush aura, and intimate close-up zoom.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local PortraitsFolder = Shared:WaitForChild("portraits")

local RawDataById: { [string]: string } = {
	aria = require(PortraitsFolder:WaitForChild("PortraitAria")),
	layla = require(PortraitsFolder:WaitForChild("PortraitLayla")),
	selin = require(PortraitsFolder:WaitForChild("PortraitSelin")),
	darian = require(PortraitsFolder:WaitForChild("PortraitDarian")),
}

local ManhwaPortraitRenderer = {}

local B64_ALPHABET = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
local b64Lookup: { [number]: number } = {}
for i = 1, #B64_ALPHABET do
	b64Lookup[string.byte(B64_ALPHABET, i)] = i - 1
end

function ManhwaPortraitRenderer.decodeBase64(b64: string): { number }
	local len = #b64
	local out = table.create(math.floor(len * 3 / 4))
	local outIdx = 0
	local i = 1
	while i <= len do
		local c1 = b64Lookup[string.byte(b64, i)] or 0
		local c2 = b64Lookup[string.byte(b64, i + 1)] or 0
		local b3Byte = string.byte(b64, i + 2)
		local b4Byte = string.byte(b64, i + 3)
		local c3 = if b3Byte and b3Byte ~= 61 then (b64Lookup[b3Byte] or 0) else 0
		local c4 = if b4Byte and b4Byte ~= 61 then (b64Lookup[b4Byte] or 0) else 0

		local triple = c1 * 262144 + c2 * 4096 + c3 * 64 + c4
		local byte1 = math.floor(triple / 65536) % 256
		local byte2 = math.floor(triple / 256) % 256
		local byte3 = triple % 256

		outIdx += 1
		out[outIdx] = byte1
		if b3Byte and b3Byte ~= 61 then
			outIdx += 1
			out[outIdx] = byte2
		end
		if b4Byte and b4Byte ~= 61 then
			outIdx += 1
			out[outIdx] = byte3
		end
		i += 4
	end
	return out
end

local templateCache: { [string]: CanvasGroup } = {}

local function getOrBuildTemplate(charId: string): CanvasGroup
	local cleanId = if RawDataById[charId] then charId else "aria"
	local existing = templateCache[cleanId]
	if existing then
		return existing
	end

	local bytes = ManhwaPortraitRenderer.decodeBase64(RawDataById[cleanId])
	local w = bytes[1]
	local h = bytes[2]
	local numStrips = bytes[3] * 256 + bytes[4]
	local pxScale = 2

	local group = Instance.new("CanvasGroup")
	group.Name = "ManhwaPortrait_" .. cleanId
	group.Size = UDim2.fromOffset(w * pxScale, h * pxScale)
	group.BackgroundTransparency = 1
	group.BorderSizePixel = 0

	local pos = 5
	for _ = 1, numStrips do
		local sx = bytes[pos]
		local sy = bytes[pos + 1]
		local sw = bytes[pos + 2]
		local sh = bytes[pos + 3]
		local nKp = bytes[pos + 4]
		pos += 5

		local strip = Instance.new("Frame")
		strip.Position = UDim2.fromOffset(sx * pxScale, sy * pxScale)
		-- +1px vertical overlap eliminates subpixel gaps inside CanvasGroup
		strip.Size = UDim2.fromOffset(sw * pxScale, sh * pxScale + 1)
		strip.BorderSizePixel = 0

		if nKp == 1 then
			local r = bytes[pos + 1]
			local g = bytes[pos + 2]
			local b = bytes[pos + 3]
			pos += 4
			strip.BackgroundColor3 = Color3.fromRGB(r, g, b)
		elseif nKp == 2 then
			local r1, g1, b1 = bytes[pos + 1], bytes[pos + 2], bytes[pos + 3]
			local r2, g2, b2 = bytes[pos + 5], bytes[pos + 6], bytes[pos + 7]
			pos += 8
			strip.BackgroundColor3 = Color3.new(1, 1, 1)
			local grad = Instance.new("UIGradient")
			grad.Color = ColorSequence.new(Color3.fromRGB(r1, g1, b1), Color3.fromRGB(r2, g2, b2))
			grad.Parent = strip
		else
			strip.BackgroundColor3 = Color3.new(1, 1, 1)
			local denom = math.max(1, sw - 1)
			local kps = table.create(nKp)
			for k = 1, nKp do
				local idx = bytes[pos]
				local r = bytes[pos + 1]
				local g = bytes[pos + 2]
				local b = bytes[pos + 3]
				pos += 4
				local t = if k == 1 then 0 elseif k == nKp then 1 else math.clamp(idx / denom, 0.0001 * k, 0.9999)
				kps[k] = ColorSequenceKeypoint.new(t, Color3.fromRGB(r, g, b))
			end
			local grad = Instance.new("UIGradient")
			grad.Color = ColorSequence.new(kps)
			grad.Parent = strip
		end

		strip.Parent = group
	end

	templateCache[cleanId] = group
	return group
end

-- Live stage state
local stageHost: Frame? = nil
local activePortrait: CanvasGroup? = nil
local activeScaleInst: UIScale? = nil
local activeCharId = ""
local auraGlow: Frame? = nil

local targetZoom = 0.96
local currentZoom = 0.96
local targetYOffset = 0
local currentYOffset = 0
local speakBounce = 0

function ManhwaPortraitRenderer.mountStage(parentGui: ScreenGui)
	local host = Instance.new("Frame")
	host.Name = "ManhwaStageLayer"
	host.AnchorPoint = Vector2.new(0.5, 1)
	host.Position = UDim2.new(0.5, 0, 1, 0)
	host.Size = UDim2.fromScale(1, 1)
	host.BackgroundTransparency = 1
	host.ZIndex = 2
	host.Active = false
	host.Parent = parentGui
	stageHost = host

	-- Soft sultry rim-glow aura behind the Manhwa character!
	local glow = Instance.new("Frame")
	glow.Name = "RomanticBackGlow"
	glow.AnchorPoint = Vector2.new(0.5, 0.5)
	glow.Position = UDim2.new(0.5, 0, 0.46, 0)
	glow.Size = UDim2.fromOffset(310, 310)
	glow.BackgroundColor3 = Color3.fromRGB(238, 56, 112)
	glow.BackgroundTransparency = 0.84
	glow.BorderSizePixel = 0
	glow.Parent = host
	local gc = Instance.new("UICorner")
	gc.CornerRadius = UDim.new(1, 0)
	gc.Parent = glow
	auraGlow = glow

	RunService.RenderStepped:Connect(function(dt)
		if not activePortrait or not activeScaleInst then
			return
		end
		currentZoom += (targetZoom - currentZoom) * math.min(1, dt * 6.5)
		currentYOffset += (targetYOffset - currentYOffset) * math.min(1, dt * 6.5)
		speakBounce = math.max(0, speakBounce - dt * 3.2)

		local t = os.clock()
		local breathY = math.sin(t * 2.05) * 3.5
		local breathScale = math.sin(t * 2.05) * 0.007

		activeScaleInst.Scale = currentZoom + breathScale + speakBounce * 0.024
		activePortrait.Position = UDim2.new(0.5, 0, 1, math.floor(currentYOffset + breathY))
	end)
end

function ManhwaPortraitRenderer.createCardThumbnail(charId: string, parent: GuiObject)
	local thumbWrap = Instance.new("Frame")
	thumbWrap.Name = "ManhwaCardThumb"
	thumbWrap.Size = UDim2.new(1, -12, 0, 128)
	thumbWrap.Position = UDim2.fromOffset(6, 86)
	thumbWrap.BackgroundColor3 = Color3.fromRGB(20, 9, 22)
	thumbWrap.BorderSizePixel = 0
	thumbWrap.ClipsDescendants = true
	thumbWrap.Parent = parent
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, 10)
	c.Parent = thumbWrap

	task.defer(function()
		local tpl = getOrBuildTemplate(charId)
		local clone = tpl:Clone()
		clone.AnchorPoint = Vector2.new(0.5, 0)
		clone.Position = UDim2.new(0.5, 0, 0, -6)
		local sc = Instance.new("UIScale")
		sc.Scale = 0.42
		sc.Parent = clone
		clone.Parent = thumbWrap
	end)
end

function ManhwaPortraitRenderer.presentCharacter(
	charId: string,
	stepCloserLevel: number,
	isCloseShot: boolean,
	isPlayerSpeaking: boolean,
	accentColor: Color3
)
	local host = stageHost
	if not host then
		return
	end

	local cleanId = if RawDataById[charId] then charId else "aria"
	if activeCharId ~= cleanId or not activePortrait then
		if activePortrait then
			activePortrait:Destroy()
			activePortrait = nil
		end
		activeCharId = cleanId
		local tpl = getOrBuildTemplate(cleanId)
		local inst = tpl:Clone()
		inst.AnchorPoint = Vector2.new(0.5, 1)
		inst.Position = UDim2.new(0.5, 0, 1, 45)
		inst.GroupTransparency = 0.25
		local sc = Instance.new("UIScale")
		sc.Scale = 0.86
		sc.Parent = inst
		inst.Parent = host
		activePortrait = inst
		activeScaleInst = sc

		TweenService:Create(
			inst,
			TweenInfo.new(0.32, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
			{ GroupTransparency = 0 }
		):Play()
	end

	-- Compute zoom & vertical framing so intimate close-ups bring their eyes & lips right to the lens!
	if stepCloserLevel >= 2 or isCloseShot then
		targetZoom = 0.96
		targetYOffset = 82
	elseif stepCloserLevel == 1 then
		targetZoom = 0.86
		targetYOffset = 46
	else
		targetZoom = 0.78
		targetYOffset = 22
	end

	if activePortrait then
		local focusTint = if isPlayerSpeaking
			then Color3.fromRGB(205, 194, 208)
			else Color3.fromRGB(255, 255, 255)
		TweenService:Create(
			activePortrait,
			TweenInfo.new(0.22, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
			{ GroupColor3 = focusTint }
		):Play()
		if not isPlayerSpeaking then
			speakBounce = 1
		end
	end

	if auraGlow then
		TweenService:Create(
			auraGlow,
			TweenInfo.new(0.4, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
			{
				BackgroundColor3 = accentColor,
				BackgroundTransparency = if stepCloserLevel >= 2 then 0.74 else 0.86,
			}
		):Play()
	end
end

function ManhwaPortraitRenderer.pulseCloseness()
	targetZoom = math.min(1.06, targetZoom + 0.09)
	targetYOffset = math.min(108, targetYOffset + 22)
	speakBounce = 1.2
	if auraGlow then
		auraGlow.BackgroundTransparency = 0.62
		TweenService:Create(
			auraGlow,
			TweenInfo.new(0.85, Enum.EasingStyle.Sine, Enum.EasingDirection.Out),
			{ BackgroundTransparency = 0.76 }
		):Play()
	end
end

return ManhwaPortraitRenderer
