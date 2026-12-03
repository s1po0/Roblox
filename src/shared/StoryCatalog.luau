--!strict
--[[
	StoryCatalog.luau
	Master registry uniting the 4-Chapter Forbidden Villa Prologue + 4 Full 7-Chapter
	Spicy & Flirtatious Character Routes (32 Chapters, 80+ Multi-Beat Scenes, 12 Endings).
]]

local StoryTypes = require(script.Parent:WaitForChild("StoryTypes"))
local StoryPrologue = require(script.Parent:WaitForChild("StoryPrologue"))
local RoutesAriaLayla = require(script.Parent:WaitForChild("RoutesAriaLayla"))
local RoutesSelinDarian = require(script.Parent:WaitForChild("RoutesSelinDarian"))

export type CameraShot = StoryTypes.CameraShot
export type SetId = StoryTypes.SetId
export type MoodId = StoryTypes.MoodId
export type DialogueBeat = StoryTypes.DialogueBeat
export type ChoiceOption = StoryTypes.ChoiceOption
export type StoryNode = StoryTypes.StoryNode
export type EndingSpec = StoryTypes.EndingSpec
export type CharacterAppearance = StoryTypes.CharacterAppearance
export type CharacterRoute = StoryTypes.CharacterRoute

local StoryCatalog = {}

StoryCatalog.MoodLabels = {
	TeasingSmirk = {
		KU = "✦ زەردەخەنەی شەیتانی و وروژێنەر",
		EN = "✦ Wicked Flirty Smirk",
		Color = Color3.fromRGB(255, 118, 162),
	},
	BitingLip = {
		KU = "♥ گەستنی لێو و نیگای پڕ مەیل",
		EN = "♥ Biting Lip & Hungry Gaze",
		Color = Color3.fromRGB(255, 88, 134),
	},
	IntenseGaze = {
		KU = "✦ نیگای پڕ ئاگر و تامەزرۆیی",
		EN = "✦ Intense Burning Gaze",
		Color = Color3.fromRGB(255, 86, 108),
	},
	FlushedBreathless = {
		KU = "♥ سووربوونەوە و هەناسەبڕکێ",
		EN = "♥ Flushed & Breathless",
		Color = Color3.fromRGB(255, 102, 148),
	},
	MidnightWhisper = {
		KU = "♥ چپەی گەرمی سەر گەردن",
		EN = "♥ Sultry Midnight Whisper",
		Color = Color3.fromRGB(238, 72, 128),
	},
	JealousSpark = {
		KU = "✦ غیرە و خاوەندارێتیی توند",
		EN = "✦ Possessive Jealousy",
		Color = Color3.fromRGB(246, 178, 92),
	},
	VelvetSmile = {
		KU = "★ نەرمی و ئەوینی قووڵ",
		EN = "★ Velvet Afterglow",
		Color = Color3.fromRGB(242, 198, 138),
	},
}

StoryCatalog.SetTitles = {
	InfinityPool = {
		KU = "مەلەوانگەی گەرمی نیوەشەو • ڤێلای قەدەغەکراو",
		EN = "Heated Infinity Pool • Forbidden Villa",
	},
	PenthouseBalcony = {
		KU = "باڵکۆنی تایبەت • لەژێر بارانی شەودا",
		EN = "Private Villa Balcony • Midnight Rain",
	},
	CrimsonLounge = {
		KU = "هۆڵی مۆم و مەخمەل • یاریی شەوانە",
		EN = "Candlelit Velvet Lounge • Late Night",
	},
	SecretLibrary = {
		KU = "ژووری نهێنی و ئاگردان • دوور لە چاوەکان",
		EN = "Secret Fireside Alcove • Behind Closed Doors",
	},
	MoonlitRooftop = {
		KU = "باخچەی گوڵەباخی سەربان • ئاسۆی بەرەبەیان",
		EN = "Rooftop Rose Terrace • Horizon",
	},
	VelvetBedroom = {
		KU = "ژووری نووستنی شاهانە • جێگای ئاوریشم",
		EN = "Royal Canopy Suite • Crimson Silk Bed",
	},
}

StoryCatalog.PrologueRoute = StoryPrologue

StoryCatalog.RoutesOrder = {
	RoutesAriaLayla.Aria,
	RoutesAriaLayla.Layla,
	RoutesSelinDarian.Selin,
	RoutesSelinDarian.Darian,
} :: { CharacterRoute }

StoryCatalog.RoutesById = {
	prologue = StoryPrologue,
	aria = RoutesAriaLayla.Aria,
	layla = RoutesAriaLayla.Layla,
	selin = RoutesSelinDarian.Selin,
	darian = RoutesSelinDarian.Darian,
} :: { [string]: CharacterRoute }

function StoryCatalog.formatText(template: string, playerName: string): string
	local cleanName = if #playerName > 0 then playerName else "ئازیزم"
	-- Strip standard emoji icons if desired? No, keep crisp text & replace {player} cleanly
	local res = string.gsub(template, "{player}", cleanName)
	return res
end

return StoryCatalog
