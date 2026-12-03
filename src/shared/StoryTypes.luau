--!strict
--[[
	StoryTypes.luau
	Shared strict type definitions for the long multi-beat Interactive Romance Novel
	"شەوی مەخمەلی: ڤێلای قەدەغەکراو • Velvet Midnight: Forbidden Villa".
]]

export type CameraShot = "EstablishWide" | "MediumFocus" | "CloseGaze" | "WhisperMacro" | "SkylinePair"

export type SetId =
	"InfinityPool"
	| "PenthouseBalcony"
	| "CrimsonLounge"
	| "SecretLibrary"
	| "MoonlitRooftop"
	| "VelvetBedroom"

export type MoodId =
	"TeasingSmirk"
	| "BitingLip"
	| "IntenseGaze"
	| "FlushedBreathless"
	| "MidnightWhisper"
	| "JealousSpark"
	| "VelvetSmile"

export type DialogueBeat = {
	ActorId: string?, -- Optional character override (used in Prologue multi-cast scenes)
	SpeakerKU: string,
	SpeakerEN: string,
	IsPlayerVoice: boolean?,
	Shot: CameraShot?,
	StepCloserLevel: number?,
	Mood: MoodId?,
	NarrationKU: string,
	NarrationEN: string,
	LineKU: string,
	LineEN: string,
}

export type ChoiceOption = {
	Style: "HotVIP" | "Flirty" | "Romantic",
	DiamondCost: number,
	DeltaPassion: number,
	DeltaAffection: number,
	TextKU: string,
	TextEN: string,
	ReactionNarrationKU: string,
	ReactionNarrationEN: string,
	ReactionLineKU: string,
	ReactionLineEN: string,
	ReactionMood: MoodId,
	NextRouteId: string?, -- Optional jump from Prologue into a specific character's full route!
	NextNodeId: string,
}

export type StoryNode = {
	Id: string,
	ChapterNumber: number,
	TotalChapters: number,
	ChapterLabelKU: string,
	ChapterLabelEN: string,
	SetId: SetId,
	Shot: CameraShot,
	StepCloserLevel: number,
	BaseTension: number,
	Mood: MoodId,
	Beats: { DialogueBeat },
	PullCloserKU: string?,
	PullCloserEN: string?,
	Choices: { ChoiceOption }?,
	NextNodeId: string?,
	IsClimaxEndingTrigger: boolean?,
}

export type EndingSpec = {
	TitleKU: string,
	TitleEN: string,
	NarrationKU: string,
	NarrationEN: string,
	FinalWhisperKU: string,
	FinalWhisperEN: string,
}

export type CharacterAppearance = {
	Gender: "Female" | "Male",
	SkinColor: Color3,
	HairColor: Color3,
	HairStyle: "LongWaves" | "SilkBob" | "HighPonytail" | "TousledDark",
	OutfitPrimary: Color3,
	OutfitSecondary: Color3,
	AccentGlow: Color3,
	EyeColor: Color3,
}

export type CharacterRoute = {
	Id: string,
	Order: number,
	IsPrologue: boolean?,
	NameKU: string,
	NameEN: string,
	TitleKU: string,
	TitleEN: string,
	BadgeKU: string,
	BadgeEN: string,
	TeaserKU: string,
	TeaserEN: string,
	ThemeColor: Color3,
	Appearance: CharacterAppearance,
	StartNodeId: string,
	ChapterOrder: { string },
	Nodes: { [string]: StoryNode },
	Endings: {
		PassionateFlame: EndingSpec,
		MidnightSecret: EndingSpec,
		StarlightPromise: EndingSpec,
	},
}

return {}
