--!strict
-- Sleek instant-boot loading screen in ReplicatedFirst (respects SafeArea & fades cleanly)

local ContentProvider = game:GetService("ContentProvider")
local Players = game:GetService("Players")
local ReplicatedFirst = game:GetService("ReplicatedFirst")
local TweenService = game:GetService("TweenService")

ReplicatedFirst:RemoveDefaultLoadingScreen()

local player = Players.LocalPlayer
if not player then
	return
end

local playerGui = player:WaitForChild("PlayerGui", 10)
if not playerGui then
	return
end

local screenGui = Instance.new("ScreenGui")
screenGui.Name = "SolarisBootScreen"
screenGui.IgnoreGuiInset = true
screenGui.ScreenInsets = Enum.ScreenInsets.None
screenGui.DisplayOrder = 999
screenGui.ResetOnSpawn = false

local bg = Instance.new("Frame")
bg.Name = "Backdrop"
bg.Size = UDim2.fromScale(1, 1)
bg.BackgroundColor3 = Color3.fromRGB(9, 8, 18)
bg.BorderSizePixel = 0
bg.Parent = screenGui

local gradient = Instance.new("UIGradient")
gradient.Color = ColorSequence.new({
	ColorSequenceKeypoint.new(0, Color3.fromRGB(22, 12, 42)),
	ColorSequenceKeypoint.new(0.55, Color3.fromRGB(10, 9, 20)),
	ColorSequenceKeypoint.new(1, Color3.fromRGB(36, 12, 16)),
})
gradient.Rotation = 135
gradient.Parent = bg

local centerCard = Instance.new("Frame")
centerCard.Name = "CenterCard"
centerCard.AnchorPoint = Vector2.new(0.5, 0.5)
centerCard.Position = UDim2.fromScale(0.5, 0.5)
centerCard.Size = UDim2.fromOffset(360, 170)
centerCard.BackgroundTransparency = 1
centerCard.Parent = bg

local title = Instance.new("TextLabel")
title.Size = UDim2.new(1, 0, 0, 52)
title.BackgroundTransparency = 1
title.Font = Enum.Font.GothamBlack
title.Text = "SOLARIS SURGE"
title.TextColor3 = Color3.fromRGB(255, 168, 52)
title.TextScaled = true
title.Parent = centerCard

local subtitle = Instance.new("TextLabel")
subtitle.Position = UDim2.fromOffset(0, 54)
subtitle.Size = UDim2.new(1, 0, 0, 26)
subtitle.BackgroundTransparency = 1
subtitle.Font = Enum.Font.GothamBold
subtitle.Text = "LAVA & CHAOS TOWER SURVIVAL"
subtitle.TextColor3 = Color3.fromRGB(210, 218, 245)
subtitle.TextSize = 15
subtitle.Parent = centerCard

local barTrack = Instance.new("Frame")
barTrack.AnchorPoint = Vector2.new(0.5, 0)
barTrack.Position = UDim2.new(0.5, 0, 0, 104)
barTrack.Size = UDim2.fromOffset(290, 10)
barTrack.BackgroundColor3 = Color3.fromRGB(32, 30, 52)
barTrack.BorderSizePixel = 0
barTrack.Parent = centerCard

local trackCorner = Instance.new("UICorner")
trackCorner.CornerRadius = UDim.new(1, 0)
trackCorner.Parent = barTrack

local barFill = Instance.new("Frame")
barFill.Size = UDim2.fromScale(0.18, 1)
barFill.BackgroundColor3 = Color3.fromRGB(255, 118, 42)
barFill.BorderSizePixel = 0
barFill.Parent = barTrack

local fillCorner = Instance.new("UICorner")
fillCorner.CornerRadius = UDim.new(1, 0)
fillCorner.Parent = barFill

local statusLabel = Instance.new("TextLabel")
statusLabel.Position = UDim2.fromOffset(0, 124)
statusLabel.Size = UDim2.new(1, 0, 0, 22)
statusLabel.BackgroundTransparency = 1
statusLabel.Font = Enum.Font.GothamMedium
statusLabel.Text = "Preparing arena & VFX shaders..."
statusLabel.TextColor3 = Color3.fromRGB(148, 156, 190)
statusLabel.TextSize = 13
statusLabel.Parent = centerCard

screenGui.Parent = playerGui

task.spawn(function()
	TweenService:Create(barFill, TweenInfo.new(0.8, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Size = UDim2.fromScale(0.65, 1),
	}):Play()

	if not game:IsLoaded() then
		game.Loaded:Wait()
	end

	local preloadIds = {
		"rbxassetid://16877839414",
		"rbxassetid://14480839965",
		"rbxassetid://14590086212",
		"rbxassetid://16878181512",
		"rbxassetid://10859315454",
		"rbxassetid://8527116276",
	}
	pcall(function()
		ContentProvider:PreloadAsync(preloadIds)
	end)

	statusLabel.Text = "Entering Solaris Plaza..."
	TweenService:Create(barFill, TweenInfo.new(0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Size = UDim2.fromScale(1, 1),
	}):Play()
	task.wait(0.4)

	local fadeInfo = TweenInfo.new(0.45, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	TweenService:Create(bg, fadeInfo, { BackgroundTransparency = 1 }):Play()
	TweenService:Create(title, fadeInfo, { TextTransparency = 1 }):Play()
	TweenService:Create(subtitle, fadeInfo, { TextTransparency = 1 }):Play()
	TweenService:Create(statusLabel, fadeInfo, { TextTransparency = 1 }):Play()
	TweenService:Create(barTrack, fadeInfo, { BackgroundTransparency = 1 }):Play()
	local finalTween = TweenService:Create(barFill, fadeInfo, { BackgroundTransparency = 1 })
	finalTween:Play()
	finalTween.Completed:Wait()
	screenGui:Destroy()
end)
