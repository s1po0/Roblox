--!strict
--[[
	RomanceAudioController.luau
	Tactile romance audio: ambient midnight jazz/velvet pad, rhythmic low heartbeat
	synced to current BPM during high-tension moments, typewriter ticks, and choice chimes.
]]

local SoundService = game:GetService("SoundService")

local RomanceAudioController = {}

local muted = false
local currentBPM = 84
local ambientSound: Sound? = nil
local tickSound: Sound? = nil
local tapSound: Sound? = nil
local heartLub: Sound? = nil
local heartDub: Sound? = nil
local chimeSound: Sound? = nil

local function makeSound(name: string, soundId: string, volume: number, speed: number, looped: boolean): Sound
	local s = Instance.new("Sound")
	s.Name = name
	s.SoundId = soundId
	s.Volume = volume
	s.PlaybackSpeed = speed
	s.Looped = looped
	s.Parent = SoundService
	return s
end

function RomanceAudioController.init()
	-- Smooth lounge/piano background track (wrapped safely)
	ambientSound = makeSound("VelvetLoungeBGM", "rbxassetid://1848354536", 0.22, 0.92, true)
	pcall(function()
		if ambientSound then
			ambientSound:Play()
		end
	end)

	tickSound = makeSound("VNTextTick", "rbxasset://sounds/clickfast.wav", 0.08, 1.35, false)
	tapSound = makeSound("VNTap", "rbxasset://sounds/clickfast.wav", 0.22, 0.95, false)
	chimeSound = makeSound("VNChoiceChime", "rbxasset://sounds/electronicpingshort.wav", 0.24, 0.88, false)
	heartLub = makeSound("VNHeartLub", "rbxasset://sounds/action_footsteps_plastic.mp3", 0.26, 0.42, false)
	heartDub = makeSound("VNHeartDub", "rbxasset://sounds/action_footsteps_plastic.mp3", 0.18, 0.36, false)

	-- Gentle heartbeat loop when romantic tension rises (BPM >= 98)
	task.spawn(function()
		while true do
			local bpm = math.clamp(currentBPM, 72, 150)
			local beatInterval = 60 / bpm
			if not muted and bpm >= 98 then
				local intensity = math.clamp((bpm - 95) / 50, 0.15, 1)
				if heartLub and heartDub then
					heartLub.Volume = 0.12 + 0.22 * intensity
					heartDub.Volume = 0.08 + 0.16 * intensity
					heartLub:Play()
					task.wait(0.16)
					heartDub:Play()
					task.wait(math.max(0.22, beatInterval - 0.16))
				else
					task.wait(beatInterval)
				end
			else
				task.wait(0.45)
			end
		end
	end)
end

function RomanceAudioController.setBPM(bpm: number)
	currentBPM = bpm
end

function RomanceAudioController.playTypeTick()
	if muted or not tickSound then
		return
	end
	tickSound.PlaybackSpeed = 1.28 + (math.random() * 0.14)
	tickSound:Play()
end

function RomanceAudioController.playTap()
	if muted or not tapSound then
		return
	end
	tapSound:Play()
end

function RomanceAudioController.playPassionChime(isHotVIP: boolean)
	if muted or not chimeSound then
		return
	end
	chimeSound.PlaybackSpeed = if isHotVIP then 1.08 else 0.86
	chimeSound.Volume = if isHotVIP then 0.32 else 0.22
	chimeSound:Play()
end

function RomanceAudioController.toggleMute(): boolean
	muted = not muted
	if ambientSound then
		ambientSound.Volume = if muted then 0 else 0.22
	end
	return muted
end

return RomanceAudioController
