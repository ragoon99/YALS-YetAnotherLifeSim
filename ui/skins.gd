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
const DATA := {
	"baby": {
		"light": {
			"bg": "#F4F7F3", "paper": "nursery", "accent": "#3A7A6F", "accent_text": "#2D665C",
			"tint": "#DCEBE6", "line": "#D9E3DD", "card": "#FFFFFF", "choice": "#FAFCFB",
			"choice_line": "#CADBD4", "text": "#1F2A27", "muted": "#53605C", "wall": "#E5EFEA",
			"floor": "#C9D8CF", "frame": "#B89A72",
		},
		"dark": {
			"bg": "#1C2321", "paper": "dark", "accent": "#3A7A6F", "accent_text": "#8FD0C3",
			"tint": "#28403A", "line": "#33413D", "card": "#232D2A", "choice": "#232D2A",
			"choice_line": "#3B4A46", "text": "#E8EEEB", "muted": "#A6B5B0", "wall": "#26312E",
			"floor": "#1F2826", "frame": "#6B5A48",
		},
	},
	"child": {
		"light": {
			"bg": "#FBF3DC", "paper": "speckle", "accent": "#B8501F", "accent_text": "#9A4218",
			"tint": "#F8E2C8", "line": "#EADBB4", "card": "#FFFDF6", "choice": "#FFFFFF",
			"choice_line": "#E6D49E", "text": "#2A2213", "muted": "#62573C", "wall": "#F6E4C4",
			"floor": "#DCC39A", "frame": "#B89A72",
		},
		"dark": {
			"bg": "#221E18", "paper": "dark", "accent": "#B8501F", "accent_text": "#F0A27A",
			"tint": "#3D2B1E", "line": "#3F382B", "card": "#2B261F", "choice": "#2B261F",
			"choice_line": "#4A4233", "text": "#F2EADB", "muted": "#BDB199", "wall": "#2E2820",
			"floor": "#262119", "frame": "#6B5A48",
		},
	},
	"teen": {
		"light": {
			"bg": "#FCFBF7", "paper": "ruled", "accent": "#2C4F86", "accent_text": "#2C4F86",
			"tint": "#E1E8F3", "line": "#DCE3EA", "card": "#FFFFFF", "choice": "#FAFBFC",
			"choice_line": "#CCD6E0", "text": "#1C2330", "muted": "#56606E", "wall": "#DDE4EE",
			"floor": "#B9C2CF", "frame": "#B89A72",
		},
		"dark": {
			"bg": "#1A1F28", "paper": "dark", "accent": "#3A62A8", "accent_text": "#9DB7E6",
			"tint": "#26324A", "line": "#323A48", "card": "#212732", "choice": "#212732",
			"choice_line": "#394251", "text": "#E6EBF2", "muted": "#A4AEBD", "wall": "#242B37",
			"floor": "#1E242E", "frame": "#5E5A55",
		},
	},
	"adult": {
		"light": {
			"bg": "#FBFCFD", "paper": "dotted", "accent": "#1F4E9C", "accent_text": "#1F4E9C",
			"tint": "#E0E8F5", "line": "#D5DEE8", "card": "#FFFFFF", "choice": "#F7F9FB",
			"choice_line": "#CBD6E2", "text": "#1A2230", "muted": "#56606E", "wall": "#EFE6D6",
			"floor": "#D9C7A8", "frame": "#B89A72",
		},
		"dark": {
			"bg": "#181D25", "paper": "dark", "accent": "#2F5FB3", "accent_text": "#94B2EE",
			"tint": "#22304A", "line": "#303846", "card": "#1F252E", "choice": "#1F252E",
			"choice_line": "#37404E", "text": "#E6EBF2", "muted": "#A4AEBD", "wall": "#29251F",
			"floor": "#221E19", "frame": "#6B5A48",
		},
	},
	"midlife": {
		"light": {
			"bg": "#EFE8DC", "paper": "linen", "accent": "#7A4E2D", "accent_text": "#6B4326",
			"tint": "#EADCC8", "line": "#DCD1BF", "card": "#FCF9F3", "choice": "#F8F3EA",
			"choice_line": "#D4C8B3", "text": "#272118", "muted": "#615646", "wall": "#E6D9C3",
			"floor": "#C9B08A", "frame": "#B89A72",
		},
		"dark": {
			"bg": "#221D18", "paper": "dark", "accent": "#8A5A35", "accent_text": "#D9A57C",
			"tint": "#3A2C20", "line": "#3D352C", "card": "#2A241E", "choice": "#2A241E",
			"choice_line": "#474033", "text": "#F0E8DC", "muted": "#BBAE9E", "wall": "#2D2620",
			"floor": "#251F19", "frame": "#6B5A48",
		},
	},
	"elder": {
		"light": {
			"bg": "#EFE3C6", "paper": "foxed", "accent": "#7B4A22", "accent_text": "#6A3E1B",
			"tint": "#E6D6B4", "line": "#D9C9A6", "card": "#FBF5E6", "choice": "#F8F0DD",
			"choice_line": "#D2BF95", "text": "#33271A", "muted": "#655339", "wall": "#E9D9B6",
			"floor": "#B89A72", "frame": "#A8865E",
		},
		"dark": {
			"bg": "#241F19", "paper": "dark", "accent": "#8A5427", "accent_text": "#DDA77A",
			"tint": "#3B2D1E", "line": "#40372A", "card": "#2C261E", "choice": "#2C261E",
			"choice_line": "#493F2E", "text": "#F1E7D5", "muted": "#BDAD93", "wall": "#2E271E",
			"floor": "#262017", "frame": "#6B5A48",
		},
	},
	"prison": {
		"light": {
			"bg": "#ECEBE7", "paper": "concrete", "accent": "#4A5361", "accent_text": "#3E4654",
			"tint": "#DFE1E5", "line": "#D4D2CC", "card": "#F7F6F3", "choice": "#F7F6F3",
			"choice_line": "#CDCBC4", "text": "#24262B", "muted": "#585B62", "wall": "#CFCFCB",
			"floor": "#A9A8A3", "frame": "#8A8C92",
		},
		"dark": {
			"bg": "#1D1E21", "paper": "dark", "accent": "#5A6475", "accent_text": "#B3BCCB",
			"tint": "#2D3037", "line": "#37383D", "card": "#25262A", "choice": "#25262A",
			"choice_line": "#404148", "text": "#E7E8EA", "muted": "#A6A8AE", "wall": "#2A2B2E",
			"floor": "#222326", "frame": "#4A4D55",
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
