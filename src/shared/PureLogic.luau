--!strict
-- Pure deterministic gameplay math, economy validation, weighted RNG, XP/Rank curves,
-- and human-like Bot AI decision logic. Kept free of Roblox engine globals so it runs
-- identically in Roblox servers, clients, and headless Luau WASM verification suites.

local PureLogic = {}

export type WeightedEntry = {
	Id: string,
	Weight: number,
}

export type RankTier = {
	MinLevel: number,
	TitleEN: string,
	TitleKU: string,
}

export type BotDecisionInput = {
	CurrentY: number,
	LavaTopY: number,
	DistToWaypointXZ: number,
	HeightDelta: number,
	RequiresJump: boolean,
	NearestMeteorDist: number,
	SkillRating: number, -- 0.35 (Casual) .. 0.96 (ClutchPro)
	TimeAtCurrentStage: number,
}

export type BotAction = "SprintClimb" | "PrecisionJump" | "DodgeHazard" | "EdgePause" | "Celebrate"

local RANK_TIERS: { RankTier } = {
	{ MinLevel = 1, TitleEN = "Solar Rookie", TitleKU = "تازەکار" },
	{ MinLevel = 4, TitleEN = "Ember Runner", TitleKU = "ڕاکەری ئاگرین" },
	{ MinLevel = 8, TitleEN = "Spire Climber", TitleKU = "سەرکەوتووی تاوەر" },
	{ MinLevel = 14, TitleEN = "Chaos Survivor", TitleKU = "ڕزگاربووی ئاژاوە" },
	{ MinLevel = 22, TitleEN = "Magma Vanguard", TitleKU = "پێشەنگی لاڤا" },
	{ MinLevel = 32, TitleEN = "Solaris Legend", TitleKU = "ئەفسانەی سۆلاریس" },
}

function PureLogic.lerp(a: number, b: number, t: number): number
	return a + (b - a) * t
end

function PureLogic.xpRequiredForLevel(level: number): number
	local clamped = math.max(1, math.floor(level))
	return math.floor(100 + (clamped - 1) * 55 + ((clamped - 1) ^ 1.35) * 18)
end

function PureLogic.computeLevelFromTotalXP(totalXP: number): (number, number, number)
	local remaining = math.max(0, math.floor(totalXP))
	local level = 1
	while level < 200 do
		local needed = PureLogic.xpRequiredForLevel(level)
		if remaining >= needed then
			remaining -= needed
			level += 1
		else
			return level, remaining, needed
		end
	end
	return level, remaining, PureLogic.xpRequiredForLevel(level)
end

function PureLogic.getRankForLevel(level: number): RankTier
	local chosen = RANK_TIERS[1]
	for _, tier in ipairs(RANK_TIERS) do
		if level >= tier.MinLevel then
			chosen = tier
		end
	end
	return chosen
end

function PureLogic.pickWeighted(entries: { WeightedEntry }, unitRoll: number): string
	if #entries == 0 then
		return ""
	end
	local totalWeight = 0
	for _, entry in ipairs(entries) do
		if entry.Weight > 0 then
			totalWeight += entry.Weight
		end
	end
	if totalWeight <= 0 then
		return entries[1].Id
	end
	local clampedRoll = math.clamp(unitRoll, 0, 0.999999)
	local threshold = clampedRoll * totalWeight
	local cumulative = 0
	for _, entry in ipairs(entries) do
		if entry.Weight > 0 then
			cumulative += entry.Weight
			if threshold <= cumulative then
				return entry.Id
			end
		end
	end
	return entries[#entries].Id
end

function PureLogic.computeDailyStreakState(
	lastClaimEpoch: number,
	nowEpoch: number,
	currentStreak: number
): { CanClaim: boolean, NextStreak: number, SecondsRemaining: number }
	local COOLDOWN = 20 * 3600 -- 20 hours forgiving daily window
	local STREAK_EXPIRE = 48 * 3600
	local elapsed = nowEpoch - lastClaimEpoch
	if lastClaimEpoch <= 0 or elapsed >= COOLDOWN then
		local nextStreak = 1
		if lastClaimEpoch > 0 and elapsed <= STREAK_EXPIRE then
			nextStreak = (math.max(0, currentStreak) % 7) + 1
		end
		return {
			CanClaim = true,
			NextStreak = nextStreak,
			SecondsRemaining = 0,
		}
	end
	return {
		CanClaim = false,
		NextStreak = math.clamp(currentStreak, 1, 7),
		SecondsRemaining = math.max(0, math.ceil(COOLDOWN - elapsed)),
	}
end

function PureLogic.computeSurvivalReward(
	survived: boolean,
	maxHeightReached: number,
	roundCoinsCollected: number,
	isChaosDoubleCoins: boolean,
	streakMultiplier: number
): { Coins: number, XP: number }
	local heightBonus = math.clamp(math.floor(maxHeightReached * 0.45), 0, 80)
	local baseCoins = if survived then 95 else 20
	local coinMult = if isChaosDoubleCoins then 2 else 1
	local safeStreak = math.clamp(streakMultiplier, 1, 2.5)
	local totalCoins = math.floor(((baseCoins + heightBonus + roundCoinsCollected * 12) * coinMult) * safeStreak)
	local totalXP = (if survived then 135 else 35) + math.floor(heightBonus * 0.9) + roundCoinsCollected * 6
	return {
		Coins = math.max(10, totalCoins),
		XP = math.max(15, totalXP),
	}
end

function PureLogic.computeTargetBotCount(realPlayerCount: number, targetPopulation: number, maxBots: number): number
	local safeReal = math.max(0, math.floor(realPlayerCount))
	local needed = math.max(0, targetPopulation - safeReal)
	return math.min(maxBots, needed)
end

function PureLogic.decideBotTowerAction(input: BotDecisionInput): BotAction
	if input.NearestMeteorDist > 0 and input.NearestMeteorDist < 15 then
		return "DodgeHazard"
	end
	local lavaMargin = input.CurrentY - input.LavaTopY
	local urgent = lavaMargin < 16

	if input.RequiresJump and input.DistToWaypointXZ < 7.5 then
		-- Cautious bots pause briefly at a ledge unless lava is right beneath them
		if not urgent and input.SkillRating < 0.72 and input.TimeAtCurrentStage < 0.24 then
			return "EdgePause"
		end
		return "PrecisionJump"
	end

	if input.DistToWaypointXZ < 2.2 and input.HeightDelta <= 1.0 and lavaMargin > 42 then
		return "Celebrate"
	end

	return "SprintClimb"
end

function PureLogic.sanitizeSaveProfile(raw: any): {
	Coins: number,
	Wins: number,
	XP: number,
	TotalRounds: number,
	BestStreak: number,
	CurrentStreak: number,
	DailyStreak: number,
	LastDailyClaim: number,
	FreeSpins: number,
	EquippedGear: string,
	EquippedTrail: string,
	EquippedPet: string,
	Language: string,
	OwnedItems: { [string]: boolean },
}
	local tbl = if type(raw) == "table" then raw else {}

	local function cleanInt(val: any, defaultVal: number, minVal: number, maxVal: number): number
		if type(val) ~= "number" or val ~= val or val == math.huge or val == -math.huge then
			return defaultVal
		end
		return math.clamp(math.floor(val), minVal, maxVal)
	end

	local function cleanStr(val: any, defaultVal: string, maxLen: number): string
		if type(val) ~= "string" then
			return defaultVal
		end
		return string.sub(val, 1, maxLen)
	end

	local owned: { [string]: boolean } = {
		["trail_none"] = true,
		["pet_none"] = true,
		["gear_none"] = true,
	}
	if type(tbl.OwnedItems) == "table" then
		local count = 0
		for k, v in pairs(tbl.OwnedItems) do
			if type(k) == "string" and #k <= 48 and v == true then
				owned[k] = true
				count += 1
				if count >= 128 then
					break
				end
			end
		end
	end

	local lang = cleanStr(tbl.Language, "KU", 4)
	if lang ~= "KU" and lang ~= "EN" then
		lang = "KU"
	end

	return {
		Coins = cleanInt(tbl.Coins, 150, 0, 99999999),
		Wins = cleanInt(tbl.Wins, 0, 0, 9999999),
		XP = cleanInt(tbl.XP, 0, 0, 99999999),
		TotalRounds = cleanInt(tbl.TotalRounds, 0, 0, 9999999),
		BestStreak = cleanInt(tbl.BestStreak, 0, 0, 99999),
		CurrentStreak = cleanInt(tbl.CurrentStreak, 0, 0, 99999),
		DailyStreak = cleanInt(tbl.DailyStreak, 0, 0, 7),
		LastDailyClaim = cleanInt(tbl.LastDailyClaim, 0, 0, 4102444800),
		FreeSpins = cleanInt(tbl.FreeSpins, 1, 0, 999),
		EquippedGear = cleanStr(tbl.EquippedGear, "gear_none", 40),
		EquippedTrail = cleanStr(tbl.EquippedTrail, "trail_none", 40),
		EquippedPet = cleanStr(tbl.EquippedPet, "pet_none", 40),
		Language = lang,
		OwnedItems = owned,
	}
end

return PureLogic
