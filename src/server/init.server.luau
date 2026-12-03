--!strict
--[[
	init.server.luau
	Server bootstrap for "شەوی مەخمەلی • Velvet Midnight: Interactive Romance Novel".
	Builds the 4 atmospheric 3D Romantic Sets, disables mobile thumbstick/jump clutter,
	and keeps player Roblox avatars quietly invisible in the hidden greenroom.
]]

local Players = game:GetService("Players")
local StarterPlayer = game:GetService("StarterPlayer")

local LightingAndStageService = require(script:WaitForChild("LightingAndStageService"))
local SaveProfileService = require(script:WaitForChild("SaveProfileService"))

-- Disable default movement thumbstick/keyboard controls so the Visual Novel UI owns 100% of the screen
StarterPlayer.AutoJumpEnabled = false
StarterPlayer.DevTouchMovementMode = Enum.DevTouchMovementMode.Scriptable
StarterPlayer.DevComputerMovementMode = Enum.DevComputerMovementMode.Scriptable

local function quietHideCharacter(character: Model)
	task.defer(function()
		local root = character:WaitForChild("HumanoidRootPart", 5) :: BasePart?
		local hum = character:FindFirstChildOfClass("Humanoid")
		if hum then
			hum.WalkSpeed = 0
			hum.JumpPower = 0
			hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
		end
		if root then
			root.Anchored = true
			root.CFrame = CFrame.new(0, -41, -600)
		end
		for _, desc in ipairs(character:GetDescendants()) do
			if desc:IsA("BasePart") then
				desc.Transparency = 1
				desc.CanCollide = false
				desc.CastShadow = false
			elseif desc:IsA("Decal") or desc:IsA("Texture") then
				desc.Transparency = 1
			end
		end
	end)
end

local function setupPlayer(plr: Player)
	plr.AutoJumpEnabled = false
	plr.DevTouchMovementMode = Enum.DevTouchMovementMode.Scriptable
	plr.DevComputerMovementMode = Enum.DevComputerMovementMode.Scriptable
	if plr.Character then
		quietHideCharacter(plr.Character)
	end
	plr.CharacterAdded:Connect(quietHideCharacter)
end

LightingAndStageService.init()
SaveProfileService.init()

for _, plr in ipairs(Players:GetPlayers()) do
	setupPlayer(plr)
end
Players.PlayerAdded:Connect(setupPlayer)
