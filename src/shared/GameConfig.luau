--!strict
-- Master configuration for Solaris Surge: Lava & Chaos Survival

local GameConfig = {}

GameConfig.RoundTiming = {
	IntermissionSeconds = 10,
	MapVoteSeconds = 8,
	CountdownSeconds = 4,
	TowerRoundSeconds = 62,
	ColorRoyaleWaves = 6,
	PostRoundCelebrationSeconds = 6,
}

GameConfig.Population = {
	TargetServerPlayers = 9,
	MaxBots = 8,
	BotJoinStaggerMin = 1.4,
	BotJoinStaggerMax = 3.8,
}

export type MapDef = {
	Id: string,
	Mode: "Tower" | "ColorRoyale",
	NameEN: string,
	NameKU: string,
	DescEN: string,
	DescKU: string,
	AccentColor: Color3,
	SecondaryColor: Color3,
	BaseLavaRiseSpeed: number,
	SummitHeight: number,
}

GameConfig.Maps = {
	{
		Id = "cyber_spire",
		Mode = "Tower",
		NameEN = "Cyber Neon Spire",
		NameKU = "تاوەری نیۆنی سایبەر",
		DescEN = "High-tech spiral pads, laser spinners & hyper jump launchers!",
		DescKU = "بلۆکی نیۆنی خولاوە، بازدەری خێرا و تاوەری ئاسمانی!",
		AccentColor = Color3.fromRGB(56, 226, 255),
		SecondaryColor = Color3.fromRGB(162, 68, 255),
		BaseLavaRiseSpeed = 2.45,
		SummitHeight = 142,
	},
	{
		Id = "volcano_temple",
		Mode = "Tower",
		NameEN = "Obsidian Magma Temple",
		NameKU = "پەرستگای گڕکانی ئاگرین",
		DescEN = "Ancient basalt ruins, shifting bridges & golden idol summit!",
		DescKU = "پانتایی بەردی گڕکانی، پردی جووڵاو و لووتکەی زێڕین!",
		AccentColor = Color3.fromRGB(255, 112, 34),
		SecondaryColor = Color3.fromRGB(255, 202, 58),
		BaseLavaRiseSpeed = 2.6,
		SummitHeight = 148,
	},
	{
		Id = "crystal_citadel",
		Mode = "Tower",
		NameEN = "Astral Crystal Citadel",
		NameKU = "قەڵای کریستاڵی ئاسمانی",
		DescEN = "Floating prism islands, fading glass lanes & starlight lifts!",
		DescKU = "دوورگەی کریستاڵی فڕیو، پردی شووشەیی و ڕووناکیی ئەستێرەکان!",
		AccentColor = Color3.fromRGB(238, 76, 255),
		SecondaryColor = Color3.fromRGB(82, 255, 196),
		BaseLavaRiseSpeed = 2.4,
		SummitHeight = 145,
	},
	{
		Id = "color_royale",
		Mode = "ColorRoyale",
		NameEN = "Hyper Color-Block Royale",
		NameKU = "گۆڕەپانی بلۆکی ڕەنگاوڕەنگ",
		DescEN = "Stand on the announced neon color before every other tile drops into plasma!",
		DescKU = "بچۆ سەر ئەو ڕەنگەی ڕادەگەیەنرێت پێش ئەوەی بلۆکەکانی تر بکەونە ناو لاڤا!",
		AccentColor = Color3.fromRGB(255, 214, 46),
		SecondaryColor = Color3.fromRGB(48, 232, 138),
		BaseLavaRiseSpeed = 0,
		SummitHeight = 46,
	},
} :: { MapDef }

export type ChaosEventDef = {
	Id: string,
	Weight: number,
	NameEN: string,
	NameKU: string,
	BannerColor: Color3,
	LavaPalette: "SolarMagma" | "CyberPlasma" | "AcidTsunami",
	Gravity: number,
	LavaSpeedMult: number,
	CoinMult: number,
}

GameConfig.ChaosEvents = {
	{
		Id = "solar_standard",
		Weight = 32,
		NameEN = "Solar Magma Surge",
		NameKU = "هەڵکشانی لاڤای ئاگرین",
		BannerColor = Color3.fromRGB(255, 116, 38),
		LavaPalette = "SolarMagma",
		Gravity = 196.2,
		LavaSpeedMult = 1.0,
		CoinMult = 1,
	},
	{
		Id = "meteor_storm",
		Weight = 24,
		NameEN = "CHAOS: Meteor Shower!",
		NameKU = "ئاژاوە: بارانی نەیزەک!",
		BannerColor = Color3.fromRGB(255, 62, 62),
		LavaPalette = "SolarMagma",
		Gravity = 196.2,
		LavaSpeedMult = 1.05,
		CoinMult = 1,
	},
	{
		Id = "low_gravity",
		Weight = 18,
		NameEN = "CHAOS: Lunar Zero-G!",
		NameKU = "ئاژاوە: کێشکردنی مانگی!",
		BannerColor = Color3.fromRGB(82, 216, 255),
		LavaPalette = "CyberPlasma",
		Gravity = 98.0,
		LavaSpeedMult = 1.12,
		CoinMult = 1,
	},
	{
		Id = "acid_tsunami",
		Weight = 14,
		NameEN = "CHAOS: Toxic Acid Surge!",
		NameKU = "ئاژاوە: شەپۆلی ئەسیدی سەوز!",
		BannerColor = Color3.fromRGB(84, 255, 112),
		LavaPalette = "AcidTsunami",
		Gravity = 196.2,
		LavaSpeedMult = 1.24,
		CoinMult = 1,
	},
	{
		Id = "coin_fever",
		Weight = 12,
		NameEN = "BONUS: 2X Golden Coin Storm!",
		NameKU = "بۆنەس: بارانی دووهێندە کۆین!",
		BannerColor = Color3.fromRGB(255, 214, 52),
		LavaPalette = "SolarMagma",
		Gravity = 196.2,
		LavaSpeedMult = 1.0,
		CoinMult = 2,
	},
} :: { ChaosEventDef }

export type ShopItem = {
	Id: string,
	Category: "Gear" | "Trail" | "Pet",
	Price: number,
	NameEN: string,
	NameKU: string,
	DescEN: string,
	DescKU: string,
	Color: Color3,
	SecondaryColor: Color3,
	WalkSpeedBonus: number?,
	JumpPowerBonus: number?,
	CoinMultiplierBonus: number?,
}

GameConfig.ShopItems = {
	-- GEARS
	{
		Id = "gear_speed_coil",
		Category = "Gear",
		Price = 120,
		NameEN = "Hyper Speed Coil",
		NameKU = "سپرینگی خێرایی",
		DescEN = "+32% Sprint Speed with electric cyan sparks",
		DescKU = "+٣٢٪ خێرایی ڕاکردن لەگەڵ پریشکی شین",
		Color = Color3.fromRGB(48, 215, 255),
		SecondaryColor = Color3.fromRGB(220, 248, 255),
		WalkSpeedBonus = 5.2,
		JumpPowerBonus = 0,
	},
	{
		Id = "gear_gravity_coil",
		Category = "Gear",
		Price = 180,
		NameEN = "Anti-Gravity Coil",
		NameKU = "سپرینگی بازدانی بەرز",
		DescEN = "+36% Jump Height with violet anti-grav rings",
		DescKU = "+٣٦٪ بازدانی بەرزتر لەگەڵ بازنەی بنەوشەیی",
		Color = Color3.fromRGB(168, 76, 255),
		SecondaryColor = Color3.fromRGB(238, 195, 255),
		WalkSpeedBonus = 0,
		JumpPowerBonus = 18,
	},
	{
		Id = "gear_double_jump",
		Category = "Gear",
		Price = 320,
		NameEN = "Solar Jet Boots",
		NameKU = "پێڵاوی دووجار بازدان",
		DescEN = "Jump a SECOND time in mid-air with a flame shockwave!",
		DescKU = "لە هەوادا بازێکی دووەم بدە بە تەقینەوەی ئاگرین!",
		Color = Color3.fromRGB(255, 124, 36),
		SecondaryColor = Color3.fromRGB(255, 224, 92),
		WalkSpeedBonus = 2,
		JumpPowerBonus = 4,
	},
	{
		Id = "gear_push_glove",
		Category = "Gear",
		Price = 450,
		NameEN = "Impulse Shock Core",
		NameKU = "هێزی پاڵنانی شەپۆلی",
		DescEN = " Emit a plasma shockwave (E / Action) that knocks rivals back!",
		DescKU = "شەپۆلێکی پلازما دروست دەکات بۆ دوورخستنەوەی ڕکابەرەکان!",
		Color = Color3.fromRGB(255, 58, 118),
		SecondaryColor = Color3.fromRGB(255, 196, 215),
		WalkSpeedBonus = 1.5,
		JumpPowerBonus = 0,
	},
	{
		Id = "gear_sky_balloon",
		Category = "Gear",
		Price = 620,
		NameEN = "Starlight Glider Balloon",
		NameKU = "باڵۆنی فڕینی ئەستێرەیی",
		DescEN = "Slows falling speed & boosts jump recovery!",
		DescKU = "خێرایی کەوتنەخوارەوە هێواش دەکاتەوە و بەرزت دەکاتەوە!",
		Color = Color3.fromRGB(76, 255, 172),
		SecondaryColor = Color3.fromRGB(220, 255, 240),
		WalkSpeedBonus = 2,
		JumpPowerBonus = 14,
	},
	{
		Id = "gear_fusion_coil",
		Category = "Gear",
		Price = 950,
		NameEN = "Solaris Fusion Coil",
		NameKU = "سپرینگی ئەفسانەیی سۆلاریس",
		DescEN = "Ultimate Speed + High Jump + Golden Champion Aura!",
		DescKU = "خێرایی زۆر بەرز + بازدانی بەرز + ڕووناکیی زێڕین!",
		Color = Color3.fromRGB(255, 206, 48),
		SecondaryColor = Color3.fromRGB(255, 92, 32),
		WalkSpeedBonus = 6.5,
		JumpPowerBonus = 19,
	},

	-- TRAILS & AURAS
	{
		Id = "trail_solar_flame",
		Category = "Trail",
		Price = 150,
		NameEN = "Solar Flare Trail",
		NameKU = "شوێنپێی بڵێسەی خۆر",
		DescEN = "Blazing gold-to-crimson ribbon & rising sparks",
		DescKU = "هێڵی بڵێسەی زێڕین و سوور لە کاتی ڕاکردن",
		Color = Color3.fromRGB(255, 178, 42),
		SecondaryColor = Color3.fromRGB(235, 42, 36),
	},
	{
		Id = "trail_cyber_cyan",
		Category = "Trail",
		Price = 240,
		NameEN = "Cyber Matrix Ribbon",
		NameKU = "شوێنپێی سایبەری شین",
		DescEN = "Electric cyan & cobalt plasma stream",
		DescKU = "تیشکی کارەبایی شین و پلازما",
		Color = Color3.fromRGB(54, 238, 255),
		SecondaryColor = Color3.fromRGB(52, 92, 255),
	},
	{
		Id = "trail_void_lightning",
		Category = "Trail",
		Price = 420,
		NameEN = "Void Nova Aura",
		NameKU = "ئۆرای هەورەبروسکەی بنەوشەیی",
		DescEN = "Dark-backed violet energy aura with star glares",
		DescKU = "وزەی بنەوشەیی تاریک بە درەوشانەوەی ئەستێرەیی",
		Color = Color3.fromRGB(168, 62, 255),
		SecondaryColor = Color3.fromRGB(255, 74, 218),
	},
	{
		Id = "trail_emerald_star",
		Category = "Trail",
		Price = 580,
		NameEN = "Emerald Comet Trail",
		NameKU = "شوێنپێی نەیزەکی زمڕوود",
		DescEN = "Glowing emerald-teal stardust wake",
		DescKU = "تۆزی ئەستێرەیی سەوزی درەوشاوە",
		Color = Color3.fromRGB(68, 255, 152),
		SecondaryColor = Color3.fromRGB(36, 212, 255),
	},
	{
		Id = "trail_rainbow_legend",
		Category = "Trail",
		Price = 900,
		NameEN = "Hypernova Prism Aura",
		NameKU = "ئۆرای پەلکەزێڕینەی ئەفسانەیی",
		DescEN = "Full-spectrum mythic champion trail & halo",
		DescKU = "درەوشانەوەی پەلکەزێڕینەی تایبەت بە پاڵەوانەکان",
		Color = Color3.fromRGB(255, 224, 68),
		SecondaryColor = Color3.fromRGB(68, 238, 255),
	},

	-- FLOATING 3D PETS
	{
		Id = "pet_ember_fox",
		Category = "Pet",
		Price = 250,
		NameEN = "Ember Cub",
		NameKU = "هاوڕێی ئاگرین",
		DescEN = "Orbiting magma companion (+10% Coin Bonus)",
		DescKU = "یاوەری فڕیوی ئاگرین (+١٠٪ کۆینی زیاتر)",
		Color = Color3.fromRGB(255, 108, 36),
		SecondaryColor = Color3.fromRGB(255, 216, 76),
		CoinMultiplierBonus = 0.10,
	},
	{
		Id = "pet_cyber_drone",
		Category = "Pet",
		Price = 480,
		NameEN = "Neon Valkyrie Drone",
		NameKU = "درۆنی نیۆنی زیرەک",
		DescEN = "Orbiting cyber core (+18% Coin Bonus)",
		DescKU = "درۆنی سایبەری درەوشاوە (+١٨٪ کۆینی زیاتر)",
		Color = Color3.fromRGB(56, 232, 255),
		SecondaryColor = Color3.fromRGB(92, 118, 255),
		CoinMultiplierBonus = 0.18,
	},
	{
		Id = "pet_frost_spirit",
		Category = "Pet",
		Price = 780,
		NameEN = "Astral Crystal Sprite",
		NameKU = "ڕۆحی کریستاڵی ئاسمانی",
		DescEN = "Shimmering starlight guardian (+28% Coin Bonus)",
		DescKU = "پاسەوانی کریستاڵی درەوشاوە (+٢٨٪ کۆینی زیاتر)",
		Color = Color3.fromRGB(228, 92, 255),
		SecondaryColor = Color3.fromRGB(110, 255, 232),
		CoinMultiplierBonus = 0.28,
	},
	{
		Id = "pet_solar_dragon",
		Category = "Pet",
		Price = 1400,
		NameEN = "Solaris Crown Dragon",
		NameKU = "ئەژدیهای زێڕینی سۆلاریس",
		DescEN = "Mythic winged sun spirit (+45% Coin Bonus)",
		DescKU = "ئەژدیهای ئەفسانەیی خۆر (+٤٥٪ کۆینی زیاتر)",
		Color = Color3.fromRGB(255, 208, 52),
		SecondaryColor = Color3.fromRGB(255, 68, 42),
		CoinMultiplierBonus = 0.45,
	},
} :: { ShopItem }

GameConfig.SpinWheelRewards = {
	{ Id = "coins_75", Weight = 34, LabelEN = "+75 Coins", LabelKU = "+٧٥ کۆین", Kind = "Coins", Amount = 75, Color = Color3.fromRGB(64, 196, 255) },
	{ Id = "coins_160", Weight = 25, LabelEN = "+160 Coins", LabelKU = "+١٦٠ کۆین", Kind = "Coins", Amount = 160, Color = Color3.fromRGB(72, 242, 148) },
	{ Id = "xp_200", Weight = 18, LabelEN = "+200 XP", LabelKU = "+٢٠٠ ئەزموون", Kind = "XP", Amount = 200, Color = Color3.fromRGB(178, 92, 255) },
	{ Id = "coins_350", Weight = 13, LabelEN = "+350 Coins!", LabelKU = "+٣٥٠ کۆین!", Kind = "Coins", Amount = 350, Color = Color3.fromRGB(255, 148, 48) },
	{ Id = "trail_void_lightning", Weight = 6, LabelEN = "Void Nova Aura!", LabelKU = "ئۆرای بنەوشەیی!", Kind = "Item", ItemId = "trail_void_lightning", Color = Color3.fromRGB(238, 68, 255) },
	{ Id = "jackpot_900", Weight = 4, LabelEN = "JACKPOT +900 Coins!", LabelKU = "جاکپۆت +٩٠٠ کۆین!", Kind = "Coins", Amount = 900, Color = Color3.fromRGB(255, 215, 52) },
}

GameConfig.DailyRewards = {
	{ Day = 1, Coins = 80, Spins = 1 },
	{ Day = 2, Coins = 120, Spins = 1 },
	{ Day = 3, Coins = 175, Spins = 1 },
	{ Day = 4, Coins = 240, Spins = 2 },
	{ Day = 5, Coins = 320, Spins = 2 },
	{ Day = 6, Coins = 450, Spins = 2 },
	{ Day = 7, Coins = 750, Spins = 3 },
}

GameConfig.ColorRoyalePalette = {
	{ Id = "Crimson", NameEN = "RED", NameKU = "سوور", Color = Color3.fromRGB(245, 54, 68) },
	{ Id = "Cobalt", NameEN = "BLUE", NameKU = "شین", Color = Color3.fromRGB(52, 142, 255) },
	{ Id = "SolarGold", NameEN = "YELLOW", NameKU = "زەرد", Color = Color3.fromRGB(255, 212, 48) },
	{ Id = "Emerald", NameEN = "GREEN", NameKU = "سەوز", Color = Color3.fromRGB(52, 232, 118) },
	{ Id = "Violet", NameEN = "PURPLE", NameKU = "بنەوشەیی", Color = Color3.fromRGB(172, 68, 255) },
	{ Id = "Cyan", NameEN = "CYAN", NameKU = "پیرۆزەیی", Color = Color3.fromRGB(48, 236, 245) },
}

-- Realistic player profiles for dynamic server population (never labeled "Bot" or "NPC")
export type AgentPersona = {
	Username: string,
	DisplayName: string,
	OutfitSeedUserId: number,
	Skill: number, -- 0.42 .. 0.95
	BaseWins: number,
	BaseLevel: number,
	ShirtColor: Color3,
	PantsColor: Color3,
	SkinColor: Color3,
	HairColor: Color3,
	PreferredTrail: string,
	PreferredPet: string,
	HasSpeedCoil: boolean,
}

GameConfig.AgentPersonas = {
	{ Username = "xX_Shadow77_Xx", DisplayName = "Shadow", OutfitSeedUserId = 156, Skill = 0.91, BaseWins = 42, BaseLevel = 19, ShirtColor = Color3.fromRGB(28, 30, 42), PantsColor = Color3.fromRGB(18, 18, 24), SkinColor = Color3.fromRGB(242, 205, 178), HairColor = Color3.fromRGB(24, 24, 28), PreferredTrail = "trail_void_lightning", PreferredPet = "pet_cyber_drone", HasSpeedCoil = true },
	{ Username = "ZackPlays_09", DisplayName = "Zack", OutfitSeedUserId = 261, Skill = 0.74, BaseWins = 16, BaseLevel = 10, ShirtColor = Color3.fromRGB(46, 118, 232), PantsColor = Color3.fromRGB(32, 38, 52), SkinColor = Color3.fromRGB(235, 192, 158), HairColor = Color3.fromRGB(78, 48, 28), PreferredTrail = "trail_cyber_cyan", PreferredPet = "pet_none", HasSpeedCoil = true },
	{ Username = "Aria_Starlight", DisplayName = "Aria", OutfitSeedUserId = 81619, Skill = 0.84, BaseWins = 29, BaseLevel = 15, ShirtColor = Color3.fromRGB(218, 78, 168), PantsColor = Color3.fromRGB(236, 238, 248), SkinColor = Color3.fromRGB(246, 212, 188), HairColor = Color3.fromRGB(198, 148, 82), PreferredTrail = "trail_solar_flame", PreferredPet = "pet_frost_spirit", HasSpeedCoil = false },
	{ Username = "KurdGamer_99", DisplayName = "Diyar", OutfitSeedUserId = 9310160, Skill = 0.93, BaseWins = 54, BaseLevel = 24, ShirtColor = Color3.fromRGB(212, 48, 48), PantsColor = Color3.fromRGB(24, 26, 32), SkinColor = Color3.fromRGB(228, 185, 148), HairColor = Color3.fromRGB(22, 20, 20), PreferredTrail = "trail_rainbow_legend", PreferredPet = "pet_solar_dragon", HasSpeedCoil = true },
	{ Username = "LeoClutch24", DisplayName = "Leo", OutfitSeedUserId = 1904910, Skill = 0.66, BaseWins = 9, BaseLevel = 7, ShirtColor = Color3.fromRGB(52, 186, 112), PantsColor = Color3.fromRGB(34, 42, 54), SkinColor = Color3.fromRGB(198, 145, 108), HairColor = Color3.fromRGB(34, 26, 22), PreferredTrail = "trail_none", PreferredPet = "pet_ember_fox", HasSpeedCoil = false },
	{ Username = "Mia_Bloxx", DisplayName = "Mia", OutfitSeedUserId = 2278401, Skill = 0.58, BaseWins = 5, BaseLevel = 5, ShirtColor = Color3.fromRGB(138, 92, 238), PantsColor = Color3.fromRGB(40, 36, 58), SkinColor = Color3.fromRGB(244, 206, 182), HairColor = Color3.fromRGB(96, 52, 38), PreferredTrail = "trail_none", PreferredPet = "pet_none", HasSpeedCoil = false },
	{ Username = "VortexKai", DisplayName = "Kai", OutfitSeedUserId = 3819204, Skill = 0.87, BaseWins = 34, BaseLevel = 16, ShirtColor = Color3.fromRGB(242, 152, 38), PantsColor = Color3.fromRGB(28, 28, 36), SkinColor = Color3.fromRGB(224, 178, 142), HairColor = Color3.fromRGB(32, 32, 38), PreferredTrail = "trail_emerald_star", PreferredPet = "pet_ember_fox", HasSpeedCoil = true },
	{ Username = "Noor_Obby", DisplayName = "Noor", OutfitSeedUserId = 5129481, Skill = 0.78, BaseWins = 21, BaseLevel = 12, ShirtColor = Color3.fromRGB(48, 198, 212), PantsColor = Color3.fromRGB(28, 36, 48), SkinColor = Color3.fromRGB(232, 190, 156), HairColor = Color3.fromRGB(38, 28, 24), PreferredTrail = "trail_cyber_cyan", PreferredPet = "pet_none", HasSpeedCoil = false },
	{ Username = "Maximus_RBX", DisplayName = "Max", OutfitSeedUserId = 7102931, Skill = 0.51, BaseWins = 3, BaseLevel = 3, ShirtColor = Color3.fromRGB(236, 212, 58), PantsColor = Color3.fromRGB(48, 98, 186), SkinColor = Color3.fromRGB(245, 208, 172), HairColor = Color3.fromRGB(120, 78, 38), PreferredTrail = "trail_none", PreferredPet = "pet_none", HasSpeedCoil = false },
	{ Username = "VelvetNova", DisplayName = "Nova", OutfitSeedUserId = 8491023, Skill = 0.89, BaseWins = 38, BaseLevel = 18, ShirtColor = Color3.fromRGB(186, 42, 96), PantsColor = Color3.fromRGB(22, 20, 30), SkinColor = Color3.fromRGB(168, 118, 86), HairColor = Color3.fromRGB(20, 18, 24), PreferredTrail = "trail_void_lightning", PreferredPet = "pet_cyber_drone", HasSpeedCoil = true },
	{ Username = "Rami_Speed", DisplayName = "Rami", OutfitSeedUserId = 4192837, Skill = 0.72, BaseWins = 14, BaseLevel = 9, ShirtColor = Color3.fromRGB(238, 240, 248), PantsColor = Color3.fromRGB(32, 34, 44), SkinColor = Color3.fromRGB(226, 182, 146), HairColor = Color3.fromRGB(28, 24, 22), PreferredTrail = "trail_solar_flame", PreferredPet = "pet_none", HasSpeedCoil = false },
	{ Username = "Lina_Plays7", DisplayName = "Lina", OutfitSeedUserId = 6391824, Skill = 0.63, BaseWins = 8, BaseLevel = 6, ShirtColor = Color3.fromRGB(255, 128, 156), PantsColor = Color3.fromRGB(48, 52, 74), SkinColor = Color3.fromRGB(242, 204, 178), HairColor = Color3.fromRGB(68, 42, 28), PreferredTrail = "trail_none", PreferredPet = "pet_ember_fox", HasSpeedCoil = false },
} :: { AgentPersona }

GameConfig.NaturalChatReactions = {
	RoundStart = { "gl!", "lets gooo", "this map is fire", "ez climb", "watch the lava" },
	MeteorChaos = { "omg meteors", "watch out!!", "bro that was close", "run!!" },
	ColorRoyale = { "go go go!", "almost fell lol", "clutch!!" },
	RoundWin = { "gg!", "ggs", "nice win!", "that was intense", "lets go!" },
	LobbyIdle = { "vote cyber spire", "almost got the dragon pet", "gg everyone", "one more round" },
}

GameConfig.Strings = {
	EN = {
		Intermission = "INTERMISSION",
		VotePrompt = "VOTE NEXT ARENA!",
		GetReady = "PREPARE TO CLIMB!",
		Survive = "ESCAPE THE SURGE!",
		ColorStandOn = "STAND ON:",
		VictoryTitle = "SURVIVORS!",
		NoSurvivors = "LAVA CONSUMED ALL!",
		ShopBtn = "Shop",
		CosmeticsBtn = "Trails & Pets",
		SpinBtn = "Spin",
		DailyBtn = "Daily",
		SpectateBtn = "Spectate",
		Buy = "BUY",
		Equip = "EQUIP",
		Equipped = "EQUIPPED",
		Claim = "CLAIM",
		Claimed = "CLAIMED",
	},
	KU = {
		Intermission = "پشووی نێوان خولەکان",
		VotePrompt = "دەنگ بدە بە مەپی داهاتوو!",
		GetReady = "ئامادەبە بۆ سەرکەوتن!",
		Survive = "لە لاڤاکە ڕابکە بۆ سەرەوە!",
		ColorStandOn = "بچۆ سەر ڕەنگی:",
		VictoryTitle = "ڕزگاربووەکان!",
		NoSurvivors = "لاڤاکە هەمووانی گرتەوە!",
		ShopBtn = "فرۆشگا",
		CosmeticsBtn = "ئۆرا و یاوەر",
		SpinBtn = "بەخت",
		DailyBtn = "ڕۆژانە",
		SpectateBtn = "سەیرکردن",
		Buy = "کڕین",
		Equip = "بەکارهێنان",
		Equipped = "چالاکە",
		Claim = "وەرگرتن",
		Claimed = "وەرگیرا",
	},
}

function GameConfig.findShopItem(itemId: string): ShopItem?
	for _, item in ipairs(GameConfig.ShopItems) do
		if item.Id == itemId then
			return item
		end
	end
	return nil
end

function GameConfig.findMap(mapId: string): MapDef
	for _, map in ipairs(GameConfig.Maps) do
		if map.Id == mapId then
			return map
		end
	end
	return GameConfig.Maps[1]
end

function GameConfig.findChaosEvent(eventId: string): ChaosEventDef
	for _, ev in ipairs(GameConfig.ChaosEvents) do
		if ev.Id == eventId then
			return ev
		end
	end
	return GameConfig.ChaosEvents[1]
end

return GameConfig
