class_name Skins
extends RefCounted
## Paper skins of the journal: one per life stage plus prison, each light and dark. The layout
## never changes between them; only the paper, the accent colours and the room's walls do.
## Palette.use() turns one into the current colours.

## The menu, settings and skill tree use this one.
const DEFAULT := "adult"
const PRISON := "prison"
## Life stages in order: [skin, last age, name].
const STAGES := [
	["baby", 4, "Early years"],
	["child", 12, "Childhood"],
	["teen", 19, "Teen years"],
	["adult", 35, "Adulthood"],
	["midlife", 60, "Midlife"],
	["elder", 1000, "Old age"],
]
## progress() when the stage has no known end.
const OPEN_END := -1.0
const DATA := {
	"baby": {
		"light": {
			"bg": "#F4F7F3", "paper": "nursery", "accent": "#3A7A6F", "accent_text": "#2D665C",
			"tint": "#DCEBE6", "line": "#D9E3DD", "card": "#FFFFFF", "choice": "#F1F6F3",
			"choice_line": "#CFDDD6", "text": "#1F2A27", "muted": "#53605C", "wall": "#E5EFEA",
			"floor": "#C9D8CF", "frame": "#B89A72",
			"question": "#FBF3E4", "control": "#7B8F88",
		},
		"dark": {
			"bg": "#1C2321", "paper": "dark", "accent": "#3A7A6F", "accent_text": "#8FD0C3",
			"tint": "#28403A", "line": "#33413D", "card": "#232D2A", "choice": "#2C3834",
			"choice_line": "#3B4A46", "text": "#E8EEEB", "muted": "#A6B5B0", "wall": "#26312E",
			"floor": "#1F2826", "frame": "#6B5A48",
			"question": "#2E2B21", "control": "#6E827C",
		},
	},
	"child": {
		"light": {
			"bg": "#FBF3DC", "paper": "speckle", "accent": "#B8501F", "accent_text": "#9A4218",
			"tint": "#F8E2C8", "line": "#EADBB4", "card": "#FFFDF6", "choice": "#FBF4E2",
			"choice_line": "#EADBB4", "text": "#2A2213", "muted": "#62573C", "wall": "#F6E4C4",
			"floor": "#DCC39A", "frame": "#B89A72",
			"question": "#FAE6CD", "control": "#8C7F5E",
		},
		"dark": {
			"bg": "#221E18", "paper": "dark", "accent": "#B8501F", "accent_text": "#F0A27A",
			"tint": "#3D2B1E", "line": "#3F382B", "card": "#2B261F", "choice": "#372F25",
			"choice_line": "#4A4233", "text": "#F2EADB", "muted": "#BDB199", "wall": "#2E2820",
			"floor": "#262119", "frame": "#6B5A48",
			"question": "#3A2E1E", "control": "#857A62",
		},
	},
	"teen": {
		"light": {
			"bg": "#FCFBF7", "paper": "ruled", "accent": "#2C4F86", "accent_text": "#2C4F86",
			"tint": "#E1E8F3", "line": "#DCE3EA", "card": "#FFFFFF", "choice": "#F5F8FC",
			"choice_line": "#D3DCE6", "text": "#1C2330", "muted": "#56606E", "wall": "#DDE4EE",
			"floor": "#B9C2CF", "frame": "#B89A72",
			"question": "#FCF6EA", "control": "#8190A3",
		},
		"dark": {
			"bg": "#1A1F28", "paper": "dark", "accent": "#3A62A8", "accent_text": "#9DB7E6",
			"tint": "#26324A", "line": "#323A48", "card": "#212732", "choice": "#2A3240",
			"choice_line": "#394251", "text": "#E6EBF2", "muted": "#A4AEBD", "wall": "#242B37",
			"floor": "#1E242E", "frame": "#5E5A55",
			"question": "#2E2920", "control": "#6E7B8E",
		},
	},
	"adult": {
		"light": {
			"bg": "#FBFCFD", "paper": "dotted", "accent": "#1F4E9C", "accent_text": "#1F4E9C",
			"tint": "#E0E8F5", "line": "#D5DEE8", "card": "#FFFFFF", "choice": "#F5F8FC",
			"choice_line": "#D6DFEB", "text": "#1A2230", "muted": "#56606E", "wall": "#EFE6D6",
			"floor": "#D9C7A8", "frame": "#B89A72",
			"question": "#FCF6EA", "control": "#8190A3",
		},
		"dark": {
			"bg": "#181D25", "paper": "dark", "accent": "#2F5FB3", "accent_text": "#94B2EE",
			"tint": "#22304A", "line": "#303846", "card": "#1F252E", "choice": "#29313D",
			"choice_line": "#37404E", "text": "#E6EBF2", "muted": "#A4AEBD", "wall": "#29251F",
			"floor": "#221E19", "frame": "#6B5A48",
			"question": "#2E2920", "control": "#6E7B8E",
		},
	},
	"midlife": {
		"light": {
			"bg": "#EFE8DC", "paper": "linen", "accent": "#7A4E2D", "accent_text": "#6B4326",
			"tint": "#EADCC8", "line": "#DCD1BF", "card": "#FCF9F3", "choice": "#F4EDE1",
			"choice_line": "#CFC1A9", "text": "#272118", "muted": "#615646", "wall": "#E6D9C3",
			"floor": "#C9B08A", "frame": "#B89A72",
			"question": "#F3E4CF", "control": "#8F8069",
		},
		"dark": {
			"bg": "#221D18", "paper": "dark", "accent": "#8A5A35", "accent_text": "#D9A57C",
			"tint": "#3A2C20", "line": "#3D352C", "card": "#2A241E", "choice": "#352D25",
			"choice_line": "#474033", "text": "#F0E8DC", "muted": "#BBAE9E", "wall": "#2D2620",
			"floor": "#251F19", "frame": "#6B5A48",
			"question": "#362A1D", "control": "#857867",
		},
	},
	"elder": {
		"light": {
			"bg": "#EFE3C6", "paper": "foxed", "accent": "#7B4A22", "accent_text": "#6A3E1B",
			"tint": "#E6D6B4", "line": "#D9C9A6", "card": "#FBF5E6", "choice": "#F4EAD3",
			"choice_line": "#CDB88E", "text": "#33271A", "muted": "#655339", "wall": "#E9D9B6",
			"floor": "#B89A72", "frame": "#A8865E",
			"question": "#F2DDBF", "control": "#8C7F5E",
		},
		"dark": {
			"bg": "#241F19", "paper": "dark", "accent": "#8A5427", "accent_text": "#DDA77A",
			"tint": "#3B2D1E", "line": "#40372A", "card": "#2C261E", "choice": "#382F24",
			"choice_line": "#493F2E", "text": "#F1E7D5", "muted": "#BDAD93", "wall": "#2E271E",
			"floor": "#262017", "frame": "#6B5A48",
			"question": "#3A2D1C", "control": "#857860",
		},
	},
	"prison": {
		"light": {
			"bg": "#ECEBE7", "paper": "concrete", "accent": "#4A5361", "accent_text": "#3E4654",
			"tint": "#DFE1E5", "line": "#D4D2CC", "card": "#F7F6F3", "choice": "#ECEBE7",
			"choice_line": "#CDCBC4", "text": "#24262B", "muted": "#585B62", "wall": "#CFCFCB",
			"floor": "#A9A8A3", "frame": "#8A8C92",
			"question": "#EFE9DC", "control": "#7F8188",
		},
		"dark": {
			"bg": "#1D1E21", "paper": "dark", "accent": "#5A6475", "accent_text": "#B3BCCB",
			"tint": "#2D3037", "line": "#37383D", "card": "#25262A", "choice": "#2F3035",
			"choice_line": "#404148", "text": "#E7E8EA", "muted": "#A6A8AE", "wall": "#2A2B2E",
			"floor": "#222326", "frame": "#4A4D55",
			"question": "#2E2920", "control": "#75777F",
		},
	},
}


static func for_age(age: int) -> String:
	for stage: Array in STAGES:
		if age <= int(stage[1]):
			return stage[0]
	return DEFAULT


## The skin for a life: its stage, or prison while locked up.
static func for_state(state: GameState) -> String:
	if state.legal.prison_years > 0 or state.legal.death_row:
		return PRISON
	return for_age(state.player.age)


## "Childhood", "Midlife"... or "Prison".
static func stage_name(skin: String) -> String:
	for stage: Array in STAGES:
		if stage[0] == skin:
			return TextFormat.line(stage[2])
	return TextFormat.line("Prison")


## How much of the current stage (or prison sentence) has gone by, 0 to 1, or OPEN_END.
static func progress(state: GameState) -> float:
	var legal := state.legal
	if for_state(state) == PRISON:
		if legal.death_row or legal.sentence <= 0:
			return OPEN_END
		return clampf(1.0 - float(legal.prison_years) / legal.sentence, 0.0, 1.0)
	var start := 0
	for stage: Array in STAGES:
		var last := int(stage[1])
		if state.player.age <= last:
			if stage == STAGES.back():
				break
			return float(state.player.age - start) / (last - start)
		start = last
	return OPEN_END


## "3 years left" behind bars, "On death row", or "" outside.
static func time_left(state: GameState) -> String:
	var legal := state.legal
	if for_state(state) != PRISON:
		return ""
	if legal.death_row or legal.prison_years <= 0:
		return legal.status()
	if legal.prison_years == 1:
		return TextFormat.line("1 year left")
	return TextFormat.line("%d years left") % legal.prison_years


## "Childhood, 5 years until Teen years", for screen readers.
static func describe_stage(state: GameState) -> String:
	if for_state(state) == PRISON:
		return state.legal.status()
	for i in STAGES.size() - 1:
		var stage: Array = STAGES[i]
		var left := int(stage[1]) + 1 - state.player.age
		if left > 0:
			var next := TextFormat.line(String((STAGES[i + 1] as Array)[2]))
			var here := TextFormat.line(String(stage[2]))
			if left == 1:
				return TextFormat.line("%s, 1 year until %s") % [here, next]
			return TextFormat.line("%s, %d years until %s") % [here, left, next]
	return stage_name(for_state(state))
