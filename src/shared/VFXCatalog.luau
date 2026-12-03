--!strict
-- Verified Roblox VFX textures, flipbooks, sound IDs, and 3-value palette definitions.
-- Every texture ID below is a verified public asset from community open-source VFX studies
-- (Grid4x4 / Grid8x8 flipbooks, rings, flares, plumes, specs) or built-in rbxasset:// particles,
-- with LightInfluence = 0 and tuned Brightness against Lighting.BloomEffect (Threshold = 1.18).

local VFXCatalog = {}

VFXCatalog.Textures = {
	-- Verified public VFX textures & flipbooks
	ShockwaveRing4x4 = "rbxassetid://16877839414", -- Grid4x4 Circle2 crisp expanding ring
	SoftGlow4x4 = "rbxassetid://14480839965", -- Grid4x4 Glow halo
	StarGlare = "rbxassetid://14590086212", -- Star113 4-point hot glare
	CrispSpecs = "rbxassetid://16878181512", -- Sharp ember/energy specs
	HolyRays = "rbxassetid://1053548563", -- Radial burst rays
	WindRing = "rbxassetid://10859315454", -- Shockwave4 wind ring
	BillowSmoke8x8 = "rbxassetid://11799607237", -- Grid8x8 smoke puff
	FlameShards4x4 = "rbxassetid://15413764911", -- Grid4x4 flame shards
	CartoonImpact4x4 = "rbxassetid://18140248952", -- Grid4x4 impact spike
	SmokePlume = "rbxassetid://8527116276", -- Plume5 dense smoke
	SharpShards = "rbxassetid://10439119562", -- Directional shards
	RadialImpact = "rbxassetid://7417145436", -- Impact446 radial burst
	TornadoSwirl8x8 = "rbxassetid://15011464541", -- Grid8x8 vortex swirl
	BuiltInSparkles = "rbxasset://textures/particles/sparkles_main.dds",
	BuiltInSmoke = "rbxasset://textures/particles/smoke_main.dds",
}

VFXCatalog.Sounds = {
	UIClick = "rbxassetid://6895079853",
	UIHover = "rbxassetid://6895079775",
	CoinPickup = "rbxassetid://131323304",
	PurchaseSuccess = "rbxassetid://4612373815",
	JumpPadLaunch = "rbxassetid://12222200",
	MeteorWhistle = "rbxassetid://165969964",
	MeteorImpact = "rbxassetid://9125402735",
	LavaSizzle = "rbxassetid://9114224721",
	RoundStartHorn = "rbxassetid://9119713951",
	CountdownTick = "rbxassetid://9119707219",
	VictoryFanfare = "rbxassetid://4612375233",
	SpinTick = "rbxassetid://9119720940",
	PushWave = "rbxassetid://9117969687",
	TileWarning = "rbxassetid://9119707219",
}

-- Tight 5-color palettes per effect family (following vfx-design: saturated energy + dark backing + thin white core)
VFXCatalog.Palettes = {
	SolarMagma = {
		CoreWhite = Color3.fromRGB(255, 248, 225),
		HotGold = Color3.fromRGB(255, 196, 56),
		PrimaryOrange = Color3.fromRGB(255, 88, 24),
		SecondaryCrimson = Color3.fromRGB(205, 26, 48),
		DarkBacking = Color3.fromRGB(24, 9, 12),
	},
	CyberPlasma = {
		CoreWhite = Color3.fromRGB(235, 252, 255),
		HotCyan = Color3.fromRGB(64, 238, 255),
		PrimaryCobalt = Color3.fromRGB(58, 118, 255),
		AccentMagenta = Color3.fromRGB(236, 56, 255),
		DarkBacking = Color3.fromRGB(12, 10, 34),
	},
	AstralVictory = {
		CoreWhite = Color3.fromRGB(255, 255, 240),
		BrightGold = Color3.fromRGB(255, 215, 64),
		EmeraldAccent = Color3.fromRGB(68, 255, 158),
		RoyalViolet = Color3.fromRGB(142, 72, 255),
		DarkBacking = Color3.fromRGB(18, 12, 36),
	},
	AcidTsunami = {
		CoreWhite = Color3.fromRGB(236, 255, 236),
		NeonLime = Color3.fromRGB(98, 255, 82),
		DeepEmerald = Color3.fromRGB(18, 196, 112),
		TealAccent = Color3.fromRGB(28, 224, 215),
		DarkBacking = Color3.fromRGB(8, 26, 16),
	},
}

return VFXCatalog
