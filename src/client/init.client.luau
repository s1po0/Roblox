--!strict
--[[
	init.client.luau
	Client bootstrap for "شەوی مەخمەلی • Velvet Midnight: Interactive Romance Novel".
	Hides default Roblox Backpack/Health/PlayerList/Emotes clutter and launches
	the 3D Cinema Romance Stage, Audio Heartbeat Engine, and Visual Novel Interface.
]]

local StarterGui = game:GetService("StarterGui")

local ActorAndCameraDirector = require(script:WaitForChild("ActorAndCameraDirector"))
local RomanceAudioController = require(script:WaitForChild("RomanceAudioController"))
local VNInterfaceController = require(script:WaitForChild("VNInterfaceController"))

task.spawn(function()
	for _ = 1, 6 do
		pcall(function()
			StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Backpack, false)
			StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Health, false)
			StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.PlayerList, false)
			StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.EmotesMenu, false)
		end)
		task.wait(0.5)
	end
end)

RomanceAudioController.init()
ActorAndCameraDirector.init()
VNInterfaceController.init()
