class_name Palette
extends RefCounted
## "Calm hearth" colours from the design canvas, in a light and a dark set. use() picks one;
## tools/build_theme.gd turns each into a theme (ui/theme.tres, ui/theme_dark.tres) and
## scripts read the current set for the few colours a theme can't express (stat bars, feed).
## The DARK_* constants belong to screens that are dark in both modes (prison, obituary, heist).

## The design is drawn on a 390 px wide phone; the game viewport is 720 px wide.
const SCALE := 720.0 / 390.0

const LIGHT := {
	"bg": "#F2EEE7",
	"surface": "#FBF9F5",
	"surface_alt": "#F7F1E8",
	"button": "#EAE3D8",
	"button_hover": "#E3DACD",
	"track": "#EDE4D8",
	"ink": "#3A3430",
	"muted": "#75685E",
	"body": "#524944",
	"faint": "#A8998C",
	"primary": "#52786A",
	"primary_pressed": "#41625A",
	"primary_tint": "#E4EDE7",
	"menu_bg": "#52786A",
	"accent": "#A2604A",
	"accent_pressed": "#8C513E",
	"gold_tint": "#E8CB98",
	"gold_text": "#8A5A00",
	"honey_tint": "#F6ECD9",
	"honey_pressed": "#EDDDBE",
	"honey_text": "#8A6528",
	"danger": "#B06A58",
	"danger_tint": "#F6D9CF",
	"success_tint": "#DCEBDD",
	"negative": "#A9473A",
	"positive": "#4E7A5E",
	"notch": "#DCCFC0",
	"dim": "#3A34308C",
	"dim_focus": "#2A2521B8",
	"highlight": "#FBEBCB",
	"health": "#79A88A",
	"happiness": "#D2A962",
	"smarts": "#7C9CBF",
	"looks": "#C98E9E",
	"attribute": "#B3A698",
	"interest_track": "#F1E1E4",
	"body_tint": "#E3EFE4",
	"body_icon": "#4E7A5E",
	"love_tint": "#F6E3E6",
	"love_icon": "#94606C",
	"crime_tint": "#F8E6D6",
	"crime_icon": "#8A5A3E",
	"fun_tint": "#E4EDE7",
	"fun_icon": "#52786A",
	"fame_tint": "#E3EAF2",
	"fame_icon": "#50708F",
	"male_tint": "#E3EAF2",
	"male_icon": "#46647F",
	"female_tint": "#F6E3E6",
	"female_icon": "#8A5663",
}
## Every LIGHT key, for dark mode.
const DARK := {
	"bg": "#1C1916",
	"surface": "#2A2521",
	"surface_alt": "#332D28",
	"button": "#3A332D",
	"button_hover": "#443C35",
	"track": "#3B342E",
	"ink": "#F2EBE3",
	"muted": "#B5A79A",
	"body": "#DDD3C8",
	"faint": "#85786D",
	"primary": "#8DB8A6",
	"primary_pressed": "#A6CCBC",
	"primary_tint": "#2E3C36",
	"menu_bg": "#22302A",
	"accent": "#C27556",
	"accent_pressed": "#D08A6C",
	"gold_tint": "#4A3D22",
	"gold_text": "#E8CB98",
	"honey_tint": "#42372A",
	"honey_pressed": "#4D4031",
	"honey_text": "#E0B871",
	"danger": "#D58C78",
	"danger_tint": "#4A2C25",
	"success_tint": "#2C3D31",
	"negative": "#EE9A8A",
	"positive": "#93C4A2",
	"notch": "#5A5048",
	"dim": "#0000009E",
	"dim_focus": "#0000009E",
	"highlight": "#4A3D22",
	"health": "#86B897",
	"happiness": "#DDB673",
	"smarts": "#8FAED0",
	"looks": "#D69FAE",
	"attribute": "#8A7E73",
	"interest_track": "#43303A",
	"body_tint": "#2C3D31",
	"body_icon": "#93C4A2",
	"love_tint": "#43303A",
	"love_icon": "#E0A3B2",
	"crime_tint": "#42372A",
	"crime_icon": "#E0B871",
	"fun_tint": "#2E3C36",
	"fun_icon": "#8DB8A6",
	"fame_tint": "#2D3744",
	"fame_icon": "#9DB8D6",
	"male_tint": "#2D3744",
	"male_icon": "#9DB8D6",
	"female_tint": "#43303A",
	"female_icon": "#E0A3B2",
}
const GROUPS: Array[String] = ["body", "love", "crime", "fun", "fame", "male", "female"]

const DARK_BG := Color("#3A3430")
const DARK_SURFACE := Color("#47403B")
const DARK_SURFACE_ALT := Color("#524944")
const DARK_MUTED := Color("#CDBFB2")
const DARK_FAINT := Color("#A8998C")
## Text on dark screens and on the menu's sage, the same in both modes.
const ON_DARK := Color("#FBF9F5")
const GOLD := Color("#E8CB98")
const SAGE_LIGHT := Color("#CFE3D6")
const SAGE_PALE := Color("#E4EFE8")
const SAGE_SOFT := Color("#A9C9B8")
## The light mode sage and ink, for pieces on dark screens that keep them in both modes.
const SAGE := Color("#52786A")
const LIGHT_INK := Color("#3A3430")

static var dark := false
static var bg: Color
static var surface: Color
static var surface_alt: Color
static var button: Color
static var button_hover: Color
static var track: Color
static var ink: Color
static var muted: Color
## Running text on sheets: softer than ink, stronger than muted.
static var body: Color
static var faint: Color
static var primary: Color
static var primary_pressed: Color
static var primary_tint: Color
static var menu_bg: Color
static var accent: Color
static var accent_pressed: Color
static var gold_tint: Color
static var gold_text: Color
static var honey_tint: Color
static var honey_pressed: Color
static var honey_text: Color
static var danger: Color
static var danger_tint: Color
static var success_tint: Color
static var negative: Color
static var positive: Color
static var notch: Color
static var dim: Color
## Darker dim behind events, so the feed does not compete with them.
static var dim_focus: Color
static var highlight: Color
static var health: Color
static var happiness: Color
static var smarts: Color
static var looks: Color
static var attribute: Color
static var interest_track: Color
## Fill colour per basic stat / need key. The theme has a "StatBar_<key>" ProgressBar
## variation for each; anything else uses the plain ProgressBar (attribute).
static var stat_colors: Dictionary = {}
## Activity group tints: group -> [background, icon colour].
static var tones: Dictionary = {}


static func _static_init() -> void:
	use(false)


## Switches every colour to the light or dark set.
static func use(dark_mode: bool) -> void:
	dark = dark_mode
	var colors: Dictionary = DARK if dark_mode else LIGHT
	var c := func(key: String) -> Color: return Color(String(colors[key]))
	bg = c.call("bg")
	surface = c.call("surface")
	surface_alt = c.call("surface_alt")
	button = c.call("button")
	button_hover = c.call("button_hover")
	track = c.call("track")
	ink = c.call("ink")
	muted = c.call("muted")
	body = c.call("body")
	faint = c.call("faint")
	primary = c.call("primary")
	primary_pressed = c.call("primary_pressed")
	primary_tint = c.call("primary_tint")
	menu_bg = c.call("menu_bg")
	accent = c.call("accent")
	accent_pressed = c.call("accent_pressed")
	gold_tint = c.call("gold_tint")
	gold_text = c.call("gold_text")
	honey_tint = c.call("honey_tint")
	honey_pressed = c.call("honey_pressed")
	honey_text = c.call("honey_text")
	danger = c.call("danger")
	danger_tint = c.call("danger_tint")
	success_tint = c.call("success_tint")
	negative = c.call("negative")
	positive = c.call("positive")
	notch = c.call("notch")
	dim = c.call("dim")
	dim_focus = c.call("dim_focus")
	highlight = c.call("highlight")
	health = c.call("health")
	happiness = c.call("happiness")
	smarts = c.call("smarts")
	looks = c.call("looks")
	attribute = c.call("attribute")
	interest_track = c.call("interest_track")
	stat_colors = {
		"health": health,
		"happiness": happiness,
		"smarts": smarts,
		"looks": looks,
		"energy": happiness,
		"hunger": danger,
		"hygiene": smarts,
	}
	tones = {}
	for group in GROUPS:
		tones[group] = [c.call(group + "_tint"), c.call(group + "_icon")]


## Design px to viewport px.
static func px(design: float) -> int:
	return roundi(design * SCALE)
