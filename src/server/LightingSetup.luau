--!strict
-- Configures cinematic Lighting, Atmosphere, Sky, and Bloom calibrated for VFX Brightness values.

local Lighting = game:GetService("Lighting")
local TweenService = game:GetService("TweenService")

local LightingSetup = {}

local function clearPostEffects()
	for _, child in ipairs(Lighting:GetChildren()) do
		if
			child:IsA("BloomEffect")
			or child:IsA("ColorCorrectionEffect")
			or child:IsA("SunRaysEffect")
			or child:IsA("Atmosphere")
			or child:IsA("DepthOfFieldEffect")
		then
			child:Destroy()
		end
	end
end

function LightingSetup.init()
	clearPostEffects()

	Lighting.ClockTime = 17.6
	Lighting.GeographicLatitude = 28
	Lighting.Brightness = 2.35
	Lighting.Ambient = Color3.fromRGB(46, 42, 68)
	Lighting.OutdoorAmbient = Color3.fromRGB(78, 72, 108)
	Lighting.ColorShift_Top = Color3.fromRGB(255, 196, 148)
	Lighting.ColorShift_Bottom = Color3.fromRGB(42, 34, 72)
	Lighting.EnvironmentDiffuseScale = 0.65
	Lighting.EnvironmentSpecularScale = 0.85
	Lighting.GlobalShadows = true
	Lighting.ExposureCompensation = 0.08

	local atmosphere = Instance.new("Atmosphere")
	atmosphere.Name = "SolarisAtmosphere"
	atmosphere.Density = 0.27
	atmosphere.Offset = 0.18
	atmosphere.Color = Color3.fromRGB(196, 142, 214)
	atmosphere.Decay = Color3.fromRGB(68, 46, 98)
	atmosphere.Glare = 0.22
	atmosphere.Haze = 1.35
	atmosphere.Parent = Lighting

	-- Calibrated BloomEffect: Threshold = 1.18 so LightInfluence = 0 emitters at Brightness >= 4 bloom cleanly
	local bloom = Instance.new("BloomEffect")
	bloom.Name = "SolarisBloom"
	bloom.Intensity = 1.15
	bloom.Size = 28
	bloom.Threshold = 1.18
	bloom.Parent = Lighting

	local colorCorrection = Instance.new("ColorCorrectionEffect")
	colorCorrection.Name = "SolarisGrading"
	colorCorrection.Brightness = 0.02
	colorCorrection.Contrast = 0.12
	colorCorrection.Saturation = 0.16
	colorCorrection.TintColor = Color3.fromRGB(255, 248, 244)
	colorCorrection.Parent = Lighting

	local sunRays = Instance.new("SunRaysEffect")
	sunRays.Name = "SolarisSunRays"
	sunRays.Intensity = 0.09
	sunRays.Spread = 0.65
	sunRays.Parent = Lighting
end

function LightingSetup.applyChaosMood(chaosId: string)
	local atmosphere = Lighting:FindFirstChild("SolarisAtmosphere") :: Atmosphere?
	local grading = Lighting:FindFirstChild("SolarisGrading") :: ColorCorrectionEffect?
	if not atmosphere or not grading then
		return
	end

	local targetClock = 17.6
	local targetAtmoColor = Color3.fromRGB(196, 142, 214)
	local targetTint = Color3.fromRGB(255, 248, 244)

	if chaosId == "meteor_storm" then
		targetClock = 18.4
		targetAtmoColor = Color3.fromRGB(235, 98, 72)
		targetTint = Color3.fromRGB(255, 232, 224)
	elseif chaosId == "low_gravity" then
		targetClock = 20.2
		targetAtmoColor = Color3.fromRGB(78, 152, 245)
		targetTint = Color3.fromRGB(232, 244, 255)
	elseif chaosId == "acid_tsunami" then
		targetClock = 18.8
		targetAtmoColor = Color3.fromRGB(84, 218, 136)
		targetTint = Color3.fromRGB(236, 255, 242)
	elseif chaosId == "coin_fever" then
		targetClock = 16.9
		targetAtmoColor = Color3.fromRGB(255, 198, 96)
		targetTint = Color3.fromRGB(255, 250, 234)
	end

	local info = TweenInfo.new(2.2, Enum.EasingStyle.Sine, Enum.EasingDirection.Out)
	TweenService:Create(Lighting, info, { ClockTime = targetClock }):Play()
	TweenService:Create(atmosphere, info, { Color = targetAtmoColor }):Play()
	TweenService:Create(grading, info, { TintColor = targetTint }):Play()
end

return LightingSetup
