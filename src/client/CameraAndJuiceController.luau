--!strict
-- Zero-drift rotational Camera Shake (undo at Camera-1, apply at Camera+1 per vfx-camera-world),
-- FOV speed/impact punches, per-client Camera post-processing flashes, and Spectate camera cycling.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local CameraAndJuiceController = {}

local localPlayer = Players.LocalPlayer
local trauma = 0
local shakeRoughness = 14
local shakeSeed = math.random(1, 10000)
local lastAppliedShakeOffset = CFrame.identity
local baseFOV = 70

local camBlur: BlurEffect? = nil
local camCC: ColorCorrectionEffect? = nil

local isSpectating = false
local spectateIndex = 1

local function ensureCameraEffects(cam: Camera): (BlurEffect, ColorCorrectionEffect)
	if not camBlur or camBlur.Parent ~= cam then
		if camBlur then
			camBlur:Destroy()
		end
		local b = Instance.new("BlurEffect")
		b.Name = "SolarisImpactBlur"
		b.Size = 0
		b.Enabled = false
		b.Parent = cam
		camBlur = b
	end
	if not camCC or camCC.Parent ~= cam then
		if camCC then
			camCC:Destroy()
		end
		local cc = Instance.new("ColorCorrectionEffect")
		cc.Name = "SolarisImpactTint"
		cc.Brightness = 0
		cc.Contrast = 0
		cc.Saturation = 0
		cc.TintColor = Color3.new(1, 1, 1)
		cc.Enabled = false
		cc.Parent = cam
		camCC = cc
	end
	return camBlur :: BlurEffect, camCC :: ColorCorrectionEffect
end

function CameraAndJuiceController.addShakeAtPosition(worldPos: Vector3, maxMagnitude: number, roughness: number, maxDist: number)
	local cam = workspace.CurrentCamera
	if not cam then
		return
	end
	local dist = (cam.CFrame.Position - worldPos).Magnitude
	if dist >= maxDist then
		return
	end
	local falloff = 1 - (dist / maxDist)
	local amount = maxMagnitude * (falloff * falloff)
	trauma = math.clamp(trauma + amount, 0, 4.2)
	shakeRoughness = roughness
end

function CameraAndJuiceController.punchFOV(deltaDegrees: number, inSec: number, outSec: number)
	local cam = workspace.CurrentCamera
	if not cam then
		return
	end
	local punchTween = TweenService:Create(
		cam,
		TweenInfo.new(inSec, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{ FieldOfView = math.clamp(baseFOV + deltaDegrees, 54, 96) }
	)
	punchTween:Play()
	task.delay(inSec, function()
		if cam.Parent then
			TweenService:Create(
				cam,
				TweenInfo.new(outSec, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
				{ FieldOfView = baseFOV }
			):Play()
		end
	end)
end

function CameraAndJuiceController.flashImpactTint(tintColor: Color3, blurPeak: number, duration: number)
	local cam = workspace.CurrentCamera
	if not cam then
		return
	end
	local blur, cc = ensureCameraEffects(cam)
	blur.Enabled = true
	blur.Size = math.min(blurPeak, 4)
	cc.Enabled = true
	cc.Brightness = 0.03
	cc.Contrast = 0.12
	cc.TintColor = tintColor

	local info = TweenInfo.new(duration, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	TweenService:Create(blur, info, { Size = 0 }):Play()
	local ccTween = TweenService:Create(cc, info, {
		Brightness = 0,
		Contrast = 0,
		TintColor = Color3.new(1, 1, 1),
	})
	ccTween:Play()
	task.delay(duration + 0.05, function()
		if blur.Size <= 0.2 then
			blur.Enabled = false
		end
		if math.abs(cc.Brightness) <= 0.02 then
			cc.Enabled = false
		end
	end)
end

local function collectClimberHumanoids(): { { Name: string, Humanoid: Humanoid } }
	local targets: { { Name: string, Humanoid: Humanoid } } = {}

	for _, plr in ipairs(Players:GetPlayers()) do
		if plr ~= localPlayer and plr.Character then
			local hum = plr.Character:FindFirstChildOfClass("Humanoid")
			local root = plr.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
			-- Climbers in central arena have Z > -140 (Lobby is at Z = -245)
			if hum and hum.Health > 0 and root and root.Position.Z > -140 then
				table.insert(targets, { Name = plr.DisplayName, Humanoid = hum })
			end
		end
	end

	local agentsFolder = workspace:FindFirstChild("SolarisAgents")
	if agentsFolder then
		for _, ag in ipairs(agentsFolder:GetChildren()) do
			if ag:IsA("Model") then
				local hum = ag:FindFirstChildOfClass("Humanoid")
				local root = ag:FindFirstChild("HumanoidRootPart") :: BasePart?
				if hum and hum.Health > 0 and root and root.Position.Z > -140 then
					table.insert(targets, { Name = hum.DisplayName, Humanoid = hum })
				end
			end
		end
	end

	return targets
end

function CameraAndJuiceController.stopSpectating()
	isSpectating = false
	local cam = workspace.CurrentCamera
	local myChar = localPlayer.Character
	local myHum = if myChar then myChar:FindFirstChildOfClass("Humanoid") else nil
	if cam and myHum then
		cam.CameraSubject = myHum
	end
end

function CameraAndJuiceController.isSpectating(): boolean
	return isSpectating
end

function CameraAndJuiceController.cycleSpectate(step: number): string?
	local targets = collectClimberHumanoids()
	if #targets == 0 then
		CameraAndJuiceController.stopSpectating()
		return nil
	end
	isSpectating = true
	spectateIndex = ((spectateIndex - 1 + step) % #targets) + 1
	local chosen = targets[spectateIndex]
	local cam = workspace.CurrentCamera
	if cam and chosen then
		cam.CameraSubject = chosen.Humanoid
		return chosen.Name
	end
	return nil
end

function CameraAndJuiceController.init()
	-- Frame the opening vista on initial spawn so the player immediately looks across the Plaza toward the Vote Boards & Arena!
	task.spawn(function()
		local char = localPlayer.Character or localPlayer.CharacterAdded:Wait()
		local root = char:WaitForChild("HumanoidRootPart", 8) :: BasePart?
		task.wait(0.15)
		local cam = workspace.CurrentCamera
		if cam and root and root.Position.Z < -150 then
			cam.CFrame = CFrame.lookAt(
				root.Position + Vector3.new(0, 7.5, -15),
				root.Position + Vector3.new(0, 3.5, 28)
			)
		end
	end)

	-- Step 1: Undo last frame's rotational shake BEFORE Roblox's camera controller evaluates!
	RunService:BindToRenderStep("SolarisShakeUndo", Enum.RenderPriority.Camera.Value - 1, function()
		local cam = workspace.CurrentCamera
		if cam and lastAppliedShakeOffset ~= CFrame.identity then
			cam.CFrame = cam.CFrame * lastAppliedShakeOffset:Inverse()
			lastAppliedShakeOffset = CFrame.identity
		end
	end)

	-- Step 2: Apply current frame's rotational Perlin shake AFTER Roblox's camera controller evaluates!
	RunService:BindToRenderStep("SolarisShakeApply", Enum.RenderPriority.Camera.Value + 1, function(dt)
		local cam = workspace.CurrentCamera
		if not cam then
			return
		end
		local clampedDt = math.min(dt, 0.1)
		if trauma > 0.001 then
			local t = os.clock() * shakeRoughness
			local power = trauma * trauma
			local rx = math.noise(t, shakeSeed, 0.1) * math.rad(power * 1.45)
			local ry = math.noise(shakeSeed, t, 0.2) * math.rad(power * 1.45)
			local rz = math.noise(0.3, shakeSeed, t) * math.rad(power * 1.85)
			local offset = CFrame.Angles(rx, ry, rz)
			cam.CFrame = cam.CFrame * offset
			lastAppliedShakeOffset = offset
			trauma = math.max(0, trauma - clampedDt * 3.1)
		else
			trauma = 0
			lastAppliedShakeOffset = CFrame.identity
		end
	end)

	localPlayer.CharacterAdded:Connect(function(char)
		local hum = char:WaitForChild("Humanoid", 8)
		if hum and not isSpectating then
			local cam = workspace.CurrentCamera
			if cam then
				cam.CameraSubject = hum :: Humanoid
			end
		end
	end)
end

return CameraAndJuiceController
