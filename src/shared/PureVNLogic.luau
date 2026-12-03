--!strict
--[[
	PureVNLogic.luau
	Pure, deterministic Visual Novel state engine for "Velvet Midnight".
	Zero Roblox DataModel dependencies so it runs identically in Roblox & Luau VM unit tests.
]]

local PureVNLogic = {}

export type RouteStats = {
	Passion: number,
	Affection: number,
	CurrentNodeId: string,
	Completed: boolean,
}

export type SaveProfile = {
	Diamonds: number,
	Language: string,
	ActiveRouteId: string,
	PlayerNickname: string,
	LastGiftClaimTime: number,
	Routes: { [string]: RouteStats },
	UnlockedEndings: { [string]: boolean },
}

export type EndingTier = "PassionateFlame" | "MidnightSecret" | "StarlightPromise"

function PureVNLogic.clampStat(value: number): number
	if value ~= value then
		return 0
	end
	if value < 0 then
		return 0
	end
	if value > 100 then
		return 100
	end
	return math.floor(value + 0.5)
end

-- Computes live Heartbeat BPM (76 .. 148 BPM) from scene base tension + accumulated Passion/Affection
function PureVNLogic.computeHeartBPM(baseTension: number, passion: number, affection: number, isCloseUp: boolean): number
	local p = PureVNLogic.clampStat(passion)
	local a = PureVNLogic.clampStat(affection)
	local t = math.max(0, math.min(100, baseTension))
	local bpm = 76 + (t * 0.36) + (p * 0.22) + (a * 0.08) + (if isCloseUp then 10 else 0)
	return math.max(74, math.min(148, math.floor(bpm + 0.5)))
end

-- Evaluates whether a choice (optionally costing free Diamonds) can be picked, returning updated stats
function PureVNLogic.applyChoice(
	currentDiamonds: number,
	diamondCost: number,
	currentPassion: number,
	currentAffection: number,
	deltaPassion: number,
	deltaAffection: number
): (boolean, number, number, number)
	local cost = math.max(0, math.floor(diamondCost))
	if currentDiamonds < cost then
		return false, currentDiamonds, PureVNLogic.clampStat(currentPassion), PureVNLogic.clampStat(currentAffection)
	end
	local nextDiamonds = currentDiamonds - cost
	local nextPassion = PureVNLogic.clampStat(currentPassion + deltaPassion)
	local nextAffection = PureVNLogic.clampStat(currentAffection + deltaAffection)
	return true, nextDiamonds, nextPassion, nextAffection
end

-- Determines which of the 3 Romantic Endings a player unlocks at the climax of a route
function PureVNLogic.resolveEndingTier(passion: number, affection: number): EndingTier
	local p = PureVNLogic.clampStat(passion)
	local a = PureVNLogic.clampStat(affection)
	if p >= 62 and (p + a) >= 110 then
		return "PassionateFlame"
	elseif p >= 40 or (p + a) >= 75 then
		return "MidnightSecret"
	else
		return "StarlightPromise"
	end
end

-- Free Love Gift cooldown check (every 180 seconds in-session so players ALWAYS have plenty of free Diamonds!)
function PureVNLogic.canClaimLoveGift(lastClaimTimestamp: number, nowTimestamp: number): (boolean, number)
	local cooldown = 180
	local elapsed = nowTimestamp - lastClaimTimestamp
	if lastClaimTimestamp <= 0 or elapsed >= cooldown then
		return true, 0
	end
	return false, math.max(1, math.ceil(cooldown - elapsed))
end

local DEFAULT_ROUTES = { "aria", "layla", "selin", "darian" }

function PureVNLogic.createDefaultProfile(): SaveProfile
	local routes: { [string]: RouteStats } = {}
	for _, id in ipairs(DEFAULT_ROUTES) do
		routes[id] = {
			Passion = 18,
			Affection = 18,
			CurrentNodeId = id .. "_1",
			Completed = false,
		}
	end
	return {
		Diamonds = 180,
		Language = "KU",
		ActiveRouteId = "aria",
		PlayerNickname = "",
		LastGiftClaimTime = 0,
		Routes = routes,
		UnlockedEndings = {},
	}
end

function PureVNLogic.sanitizeProfile(raw: any): SaveProfile
	local def = PureVNLogic.createDefaultProfile()
	if type(raw) ~= "table" then
		return def
	end

	if type(raw.Diamonds) == "number" and raw.Diamonds == raw.Diamonds then
		def.Diamonds = math.max(0, math.min(999999, math.floor(raw.Diamonds)))
	end
	if raw.Language == "KU" or raw.Language == "EN" then
		def.Language = raw.Language
	end
	if type(raw.ActiveRouteId) == "string" and def.Routes[raw.ActiveRouteId] ~= nil then
		def.ActiveRouteId = raw.ActiveRouteId
	end
	if type(raw.PlayerNickname) == "string" then
		def.PlayerNickname = string.sub(raw.PlayerNickname, 1, 24)
	end
	if type(raw.LastGiftClaimTime) == "number" and raw.LastGiftClaimTime >= 0 then
		def.LastGiftClaimTime = math.floor(raw.LastGiftClaimTime)
	end

	if type(raw.Routes) == "table" then
		for _, id in ipairs(DEFAULT_ROUTES) do
			local r = raw.Routes[id]
			if type(r) == "table" then
				def.Routes[id] = {
					Passion = if type(r.Passion) == "number" then PureVNLogic.clampStat(r.Passion) else 18,
					Affection = if type(r.Affection) == "number" then PureVNLogic.clampStat(r.Affection) else 18,
					CurrentNodeId = if type(r.CurrentNodeId) == "string" and #r.CurrentNodeId > 0
						then r.CurrentNodeId
						else (id .. "_1"),
					Completed = r.Completed == true,
				}
			end
		end
	end

	if type(raw.UnlockedEndings) == "table" then
		for k, v in pairs(raw.UnlockedEndings) do
			if type(k) == "string" and v == true then
				def.UnlockedEndings[k] = true
			end
		end
	end

	return def
end

return PureVNLogic
