--!strict
--[[
	BootLoading.client.luau
	Silky crimson-velvet opening curtain for "شەوی مەخمەلی • Velvet Midnight".
	Zero glare, instant mobile readiness, smooth fade into the Romance Visual Novel.
]]

local Players = game:GetService("Players")
local ReplicatedFirst = game:GetService("ReplicatedFirst")
local TweenService = game:GetService("TweenService")

ReplicatedFirst:RemoveDefaultLoadingScreen()

local player = Players.LocalPlayer
if not player then
	return
end
local playerGui = player:WaitForChild("PlayerGui")

local bootGui = Instance.new("ScreenGui")
bootGui.Name = "VelvetBootCurtain"
bootGui.IgnoreGuiInset = true
bootGui.DisplayOrder = 950
bootGui.ResetOnSpawn = false
bootGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
bootGui.Parent = playerGui

local bg = Instance.new("Frame")
bg.Name = "Backdrop"
bg.Size = UDim2.fromScale(1, 1)
bg.BackgroundColor3 = Color3.fromRGB(16, 7, 15)
bg.BorderSizePixel = 0
bg.Parent = bootGui

local grad = Instance.new("UIGradient")
grad.Rotation = 45
grad.Color = ColorSequence.new({
	ColorSequenceKeypoint.new(0, Color3.fromRGB(12, 6, 14)),
	ColorSequenceKeypoint.new(0.55, Color3.fromRGB(34, 10, 24)),
	ColorSequenceKeypoint.new(1, Color3.fromRGB(14, 7, 16)),
})
grad.Parent = bg

local card = Instance.new("Frame")
card.AnchorPoint = Vector2.new(0.5, 0.5)
card.Position = UDim2.fromScale(0.5, 0.5)
card.Size = UDim2.fromOffset(320, 150)
card.BackgroundTransparency = 1
card.Parent = bg

local roseBadge = Instance.new("TextLabel")
roseBadge.AnchorPoint = Vector2.new(0.5, 0)
roseBadge.Position = UDim2.fromScale(0.5, 0)
roseBadge.Size = UDim2.fromOffset(260, 28)
roseBadge.BackgroundTransparency = 1
roseBadge.Font = Enum.Font.GothamBold
roseBadge.Text = "✦  INTERACTIVE ROMANCE NOVEL  ✦"
roseBadge.TextColor3 = Color3.fromRGB(242, 198, 128)
roseBadge.TextSize = 12
roseBadge.Parent = card

local titleKu = Instance.new("TextLabel")
titleKu.AnchorPoint = Vector2.new(0.5, 0)
titleKu.Position = UDim2.new(0.5, 0, 0, 32)
titleKu.Size = UDim2.fromOffset(310, 44)
titleKu.BackgroundTransparency = 1
titleKu.Font = Enum.Font.GothamBlack
titleKu.Text = "شەوی مەخمەلی"
titleKu.TextColor3 = Color3.fromRGB(255, 242, 246)
titleKu.TextSize = 34
titleKu.Parent = card

local subTitle = Instance.new("TextLabel")
subTitle.AnchorPoint = Vector2.new(0.5, 0)
subTitle.Position = UDim2.new(0.5, 0, 0, 78)
subTitle.Size = UDim2.fromOffset(310, 24)
subTitle.BackgroundTransparency = 1
subTitle.Font = Enum.Font.GothamMedium
subTitle.Text = "VELVET MIDNIGHT  •  چیرۆکێکی پڕ هەست و ئەوین"
subTitle.TextColor3 = Color3.fromRGB(255, 130, 168)
subTitle.TextSize = 13
subTitle.Parent = card

local barTrack = Instance.new("Frame")
barTrack.AnchorPoint = Vector2.new(0.5, 0)
barTrack.Position = UDim2.new(0.5, 0, 0, 118)
barTrack.Size = UDim2.fromOffset(210, 5)
barTrack.BackgroundColor3 = Color3.fromRGB(48, 20, 36)
barTrack.BorderSizePixel = 0
barTrack.Parent = card

local trackCorner = Instance.new("UICorner")
trackCorner.CornerRadius = UDim.new(1, 0)
trackCorner.Parent = barTrack

local barFill = Instance.new("Frame")
barFill.Size = UDim2.fromScale(0.15, 1)
barFill.BackgroundColor3 = Color3.fromRGB(238, 72, 122)
barFill.BorderSizePixel = 0
barFill.Parent = barTrack

local fillCorner = Instance.new("UICorner")
fillCorner.CornerRadius = UDim.new(1, 0)
fillCorner.Parent = barFill

TweenService:Create(
	barFill,
	TweenInfo.new(1.1, Enum.EasingStyle.Quart, Enum.EasingDirection.Out),
	{ Size = UDim2.fromScale(1, 1) }
):Play()

task.spawn(function()
	if not game:IsLoaded() then
		game.Loaded:Wait()
	end
	task.wait(0.85)
	local fadeInfo = TweenInfo.new(0.65, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	TweenService:Create(bg, fadeInfo, { BackgroundTransparency = 1 }):Play()
	for _, desc in ipairs(card:GetDescendants()) do
		if desc:IsA("TextLabel") then
			TweenService:Create(desc, fadeInfo, { TextTransparency = 1 }):Play()
		elseif desc:IsA("Frame") then
			TweenService:Create(desc, fadeInfo, { BackgroundTransparency = 1 }):Play()
		end
	end
	task.wait(0.7)
	bootGui:Destroy()
end)
