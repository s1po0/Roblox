--!strict
-- Layered 2D UI & spatial 3D sound controller with natural pitch variation and mute toggle.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local VFXCatalog = require(Shared:WaitForChild("VFXCatalog"))

local SoundController = {}

local muted = false
local uiSoundCache: { [string]: Sound } = {}

function SoundController.setMuted(isMuted: boolean)
	muted = isMuted
end

function SoundController.isMuted(): boolean
	return muted
end

function SoundController.play2D(soundId: string, volume: number?, pitchVariance: number?)
	if muted or soundId == "" then
		return
	end
	local snd = uiSoundCache[soundId]
	if not snd or not snd.Parent then
		snd = Instance.new("Sound")
		snd.SoundId = soundId
		snd.Parent = SoundService
		uiSoundCache[soundId] = snd
	end
	snd.Volume = volume or 0.45
	local variance = pitchVariance or 0.05
	snd.PlaybackSpeed = 1 + (math.random() * 2 - 1) * variance
	snd:Play()
end

function SoundController.play3D(soundId: string, worldPos: Vector3, volume: number?, rollOffMax: number?)
	if muted or soundId == "" then
		return
	end
	local cam = workspace.CurrentCamera
	if cam and (cam.CFrame.Position - worldPos).Magnitude > (rollOffMax or 190) then
		return
	end

	-- Attach to workspace.Terrain so spatial sound never cuts off if a host part is destroyed!
	local att = Instance.new("Attachment")
	att.WorldPosition = worldPos
	att.Parent = workspace.Terrain

	local snd = Instance.new("Sound")
	snd.SoundId = soundId
	snd.Volume = volume or 0.65
	snd.RollOffMode = Enum.RollOffMode.InverseTapered
	snd.RollOffMinDistance = 12
	snd.RollOffMaxDistance = rollOffMax or 175
	snd.PlaybackSpeed = 0.94 + math.random() * 0.14
	snd.Parent = att
	snd:Play()

	task.delay(4.5, function()
		if att.Parent then
			att:Destroy()
		end
	end)
end

function SoundController.click()
	SoundController.play2D(VFXCatalog.Sounds.UIClick, 0.4, 0.04)
end

function SoundController.hover()
	SoundController.play2D(VFXCatalog.Sounds.UIHover, 0.22, 0.03)
end

return SoundController
