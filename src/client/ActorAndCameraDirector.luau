--!strict
--[[
	ActorAndCameraDirector.luau
	Pure 3D Cinema Set & Bokeh Camera Director for "شەوی مەخمەلی • Velvet Midnight".
	Zero blocky 3D Roblox mannequins — frames the 6 live atmospheric 3D Webtoon
	backgrounds (falling rain, candlelight, steaming infinity pool, silk canopy bed)
	behind the 2D Korean Manhwa portraits!
]]

local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local StoryCatalog = require(Shared:WaitForChild("StoryCatalog"))

type CameraShot = StoryCatalog.CameraShot
type SetId = StoryCatalog.SetId

local ActorAndCameraDirector = {}

local baseCamCFrame = CFrame.new(-140, 124.8, 7.5)
local baseCamFOV = 48

local function findSetCenter(setId: SetId): Vector3
	local setsFolder = workspace:FindFirstChild("VelvetCinemaSets")
	if setsFolder then
		local setModel = setsFolder:FindFirstChild(setId)
		if setModel then
			local origin = setModel:FindFirstChild("StageOrigin")
			if origin and origin:IsA("BasePart") then
				return origin.Position
			end
		end
	end
	if setId == "InfinityPool" then
		return Vector3.new(-140, 120, 0)
	elseif setId == "CrimsonLounge" then
		return Vector3.new(140, 120, 0)
	elseif setId == "SecretLibrary" then
		return Vector3.new(280, 120, 0)
	elseif setId == "MoonlitRooftop" then
		return Vector3.new(420, 120, 0)
	elseif setId == "VelvetBedroom" then
		return Vector3.new(560, 120, 0)
	end
	return Vector3.new(0, 120, 0)
end

local function computeSetFraming(center: Vector3, shot: CameraShot): (CFrame, number, number)
	if shot == "EstablishWide" then
		return CFrame.lookAt(center + Vector3.new(1.6, 4.9, 9.2), center + Vector3.new(0, 3.8, -3)), 54, 9.5
	elseif shot == "CloseGaze" then
		return CFrame.lookAt(center + Vector3.new(0.5, 4.7, 5.8), center + Vector3.new(0, 4.2, -3)), 44, 4.2
	elseif shot == "WhisperMacro" then
		return CFrame.lookAt(center + Vector3.new(0.25, 4.75, 4.4), center + Vector3.new(0, 4.3, -3)), 39, 3.0
	elseif shot == "SkylinePair" then
		return CFrame.lookAt(center + Vector3.new(-0.9, 4.8, 5.6), center + Vector3.new(0, 4.3, -3)), 45, 4.5
	end
	return CFrame.lookAt(center + Vector3.new(0.8, 4.8, 7.0), center + Vector3.new(0, 4.1, -3)), 48, 6.0
end

function ActorAndCameraDirector.stageSet(setId: SetId, shot: CameraShot, instant: boolean?)
	local center = findSetCenter(setId)
	local nextCamCF, nextFOV, focusDist = computeSetFraming(center, shot)

	if instant then
		baseCamCFrame = nextCamCF
		baseCamFOV = nextFOV
	else
		local startCF = baseCamCFrame
		local startFOV = baseCamFOV
		task.spawn(function()
			local elapsed = 0
			local dur = 0.65
			while elapsed < dur do
				local dt = RunService.RenderStepped:Wait()
				elapsed += dt
				local alpha = TweenService:GetValue(
					math.min(1, elapsed / dur),
					Enum.EasingStyle.Quart,
					Enum.EasingDirection.Out
				)
				baseCamCFrame = startCF:Lerp(nextCamCF, alpha)
				baseCamFOV = startFOV + (nextFOV - startFOV) * alpha
			end
			baseCamCFrame = nextCamCF
			baseCamFOV = nextFOV
		end)
	end

	local dof = Lighting:FindFirstChild("VelvetBokehDOF")
	if dof and dof:IsA("DepthOfFieldEffect") then
		TweenService:Create(
			dof,
			TweenInfo.new(0.6, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
			{ FocusDistance = focusDist }
		):Play()
	end
end

function ActorAndCameraDirector.init()
	RunService.RenderStepped:Connect(function()
		local cam = workspace.CurrentCamera
		if cam then
			cam.CameraType = Enum.CameraType.Scriptable
			local t = os.clock()
			local swayX = math.sin(t * 0.65) * 0.08
			local swayY = math.cos(t * 0.9) * 0.04
			cam.CFrame = baseCamCFrame * CFrame.new(swayX, swayY, 0)
			cam.FieldOfView = baseCamFOV
		end
	end)
end

return ActorAndCameraDirector
