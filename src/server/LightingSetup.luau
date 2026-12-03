--!strict
-- Configures soothing, eye-friendly Dark-Twilight Cosmic Lighting & controlled Bloom.
-- Calibrated specifically for mobile & desktop GPUs so surfaces never blow out or glare,
-- while high-energy VFX bursts still pop with crisp contrast.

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
			or child:IsA("Sky")
		then
			child:Destroy()
		end
	end
end

function LightingSetup.init()
	clearPostEffects()

	-- Calm velvet twilight / starry dusk: zero harsh sun glare, rich readable silhouettes
	Lighting.ClockTime = 19.4
	Lighting.GeographicLatitude = 24
	Lighting.Brightness = 1.3
	Lighting.Ambient = Color3.fromRGB(52, 58, 82)
	Lighting.OutdoorAmbient = Color3.fromRGB(72, 82, 114)
	Lighting.ColorShift_Top = Color3.fromRGB(168, 184, 235)
	Lighting.ColorShift_Bottom = Color3.fromRGB(36, 40, 64)
	Lighting.EnvironmentDiffuseScale = 0.55
	Lighting.EnvironmentSpecularScale = 0.38
	Lighting.GlobalShadows = true
	Lighting.ExposureCompensation = -0.1

	local sky = Instance.new("Sky")
	sky.Name = "SolarisStarSky"
	sky.StarCount = 3200
	sky.CelestialBodiesShown = true
	sky.MoonAngularSize = 10
	sky.SunAngularSize = 12
	sky.Parent = Lighting

	local atmosphere = Instance.new("Atmosphere")
	atmosphere.Name = "SolarisAtmosphere"
	atmosphere.Density = 0.24
	atmosphere.Offset = 0.12
	atmosphere.Color = Color3.fromRGB(92, 108, 168)
	atmosphere.Decay = Color3.fromRGB(38, 42, 76)
	atmosphere.Glare = 0
	atmosphere.Haze = 0.85
	atmosphere.Parent = Lighting

	-- High-threshold subtle Bloom: architecture & tiles stay crisp; only VFX sparks gently halo
	local bloom = Instance.new("BloomEffect")
	bloom.Name = "SolarisBloom"
	bloom.Intensity = 0.2
	bloom.Size = 14
	bloom.Threshold = 2.2
	bloom.Parent = Lighting

	local colorCorrection = Instance.new("ColorCorrectionEffect")
	colorCorrection.Name = "SolarisGrading"
	colorCorrection.Brightness = -0.01
	colorCorrection.Contrast = 0.08
	colorCorrection.Saturation = 0.08
	colorCorrection.TintColor = Color3.fromRGB(246, 249, 255)
	colorCorrection.Parent = Lighting
end

function LightingSetup.applyChaosMood(chaosId: string)
	local info = TweenInfo.new(1.8, Enum.EasingStyle.Sine, Enum.EasingDirection.Out)
	local atmosphere = Lighting:FindFirstChild("SolarisAtmosphere") :: Atmosphere?
	local grading = Lighting:FindFirstChild("SolarisGrading") :: ColorCorrectionEffect?

	if chaosId == "meteor_storm" then
		TweenService:Create(Lighting, info, {
			ClockTime = 20.1,
			Ambient = Color3.fromRGB(62, 46, 64),
			ExposureCompensation = -0.12,
		}):Play()
		if atmosphere then
			TweenService:Create(atmosphere, info, {
				Density = 0.28,
				Color = Color3.fromRGB(138, 78, 96),
			}):Play()
		end
		if grading then
			TweenService:Create(grading, info, { TintColor = Color3.fromRGB(255, 238, 232) }):Play()
		end
	elseif chaosId == "low_gravity" then
		TweenService:Create(Lighting, info, {
			ClockTime = 21.5,
			Ambient = Color3.fromRGB(46, 58, 92),
			ExposureCompensation = -0.1,
		}):Play()
		if atmosphere then
			TweenService:Create(atmosphere, info, {
				Density = 0.2,
				Color = Color3.fromRGB(78, 118, 196),
			}):Play()
		end
		if grading then
			TweenService:Create(grading, info, { TintColor = Color3.fromRGB(236, 246, 255) }):Play()
		end
	elseif chaosId == "acid_tsunami" then
		TweenService:Create(Lighting, info, {
			ClockTime = 20.4,
			Ambient = Color3.fromRGB(42, 68, 62),
			ExposureCompensation = -0.12,
		}):Play()
		if atmosphere then
			TweenService:Create(atmosphere, info, {
				Density = 0.26,
				Color = Color3.fromRGB(64, 148, 122),
			}):Play()
		end
		if grading then
			TweenService:Create(grading, info, { TintColor = Color3.fromRGB(236, 255, 244) }):Play()
		end
	else
		TweenService:Create(Lighting, info, {
			ClockTime = 19.4,
			Ambient = Color3.fromRGB(52, 58, 82),
			ExposureCompensation = -0.1,
		}):Play()
		if atmosphere then
			TweenService:Create(atmosphere, info, {
				Density = 0.24,
				Color = Color3.fromRGB(92, 108, 168),
			}):Play()
		end
		if grading then
			TweenService:Create(grading, info, { TintColor = Color3.fromRGB(246, 249, 255) }):Play()
		end
	end
end

return LightingSetup
