class_name Palette
extends RefCounted
## Journal colours from the design canvas. use() picks a paper skin (ui/skins.gd) in light or
## dark; ui/journal_theme.gd turns the current colours into a theme, and scripts read them for
## the few things a theme can't express (stat bars, room scene, icons).

## The design is drawn on a 412 px wide phone; the game viewport is 720 px wide.
const SCALE := 720.0 / 412.0

const LIGHT := {
	"on_accent": "#FFFFFF",
	"gold": "#E2A33B",
	"gold_tint": "#F6ECD9",
	"gold_text": "#8A5A00",
	"leaflet": "#FFF1CF",
	"leaflet_line": "#E6CF98",
	"leaflet_ink": "#5A3A08",
	"danger": "#C24A4A",
	"danger_tint": "#F9E7E4",
	"success_tint": "#E4F2E9",
	"neutral_tint": "#EDEBE6",
	"neutral_text": "#45423C",
	"relation_tint": "#F3E6F8",
	"relation_text": "#5B3F8F",
	"negative": "#9A2F2F",
	"positive": "#2C6B3C",
	"warning": "#8F6414",
	"stamp": "#B4493A",
	"good_text": "#226244",
	"loss_text": "#9A3527",
	"close": "#4E9A5F",
	"warm": "#A8771A",
	"distant": "#C24A4A",
	"switch_off": "#857F73",
	"tone_good": "#5FA36F",
	"tone_quiet": "#C8C2B6",
	"tone_hard": "#D0705F",
	"health": "#4E9A5F",
	"health_track": "#E3EDE4",
	"happiness": "#C27812",
	"happiness_track": "#F6EAD5",
	"smarts": "#3F68C8",
	"smarts_track": "#E2E8F5",
	"looks": "#C9506A",
	"looks_track": "#F5E2E6",
	"male_tint": "#DCE4F6",
	"male_icon": "#2D4F9E",
	"female_tint": "#F6DDE3",
	"female_icon": "#9C3450",
}
## Every LIGHT key, for dark mode.
const DARK := {
	"on_accent": "#FFFFFF",
	"gold": "#E2A33B",
	"gold_tint": "#3A2E1C",
	"gold_text": "#F0C46A",
	"leaflet": "#3D3018",
	"leaflet_line": "#6B5527",
	"leaflet_ink": "#F3D79A",
	"danger": "#D9665F",
	"danger_tint": "#432423",
	"success_tint": "#1F3A27",
	"neutral_tint": "#34312C",
	"neutral_text": "#D9D3C8",
	"relation_tint": "#352A48",
	"relation_text": "#D7C4F4",
	"negative": "#F29A92",
	"positive": "#86CF96",
	"warning": "#F0B866",
	"stamp": "#F29A80",
	"good_text": "#86CF96",
	"loss_text": "#F29A92",
	"close": "#57A56B",
	"warm": "#D88A22",
	"distant": "#D0705F",
	"switch_off": "#857F73",
	"tone_good": "#5FA36F",
	"tone_quiet": "#5A564F",
	"tone_hard": "#C8665A",
	"health": "#4E9A5F",
	"health_track": "#22352A",
	"happiness": "#D88A22",
	"happiness_track": "#3A2E1C",
	"smarts": "#5B82DC",
	"smarts_track": "#212C45",
	"looks": "#C9506A",
	"looks_track": "#3A2229",
	"male_tint": "#26324E",
	"male_icon": "#9DB7F2",
	"female_tint": "#44252E",
	"female_icon": "#F0A0B8",
}
## LIGHT keys that are darker on every other stage's tinted paper.
const LIGHT_TINTED := {
	"positive": "#28633A",
	"warning": "#7A540E",
	"stamp": "#A03C2E",
	"health": "#3F8550",
	"health_track": "#D6E2CF",
	"happiness": "#AE6A0C",
	"happiness_track": "#EBD6AE",
	"smarts_track": "#D5D9DE",
	"looks": "#C04561",
	"looks_track": "#EBD0C9",
}

## The $100 note (see NoteBar) is the same paper in light and dark. White text fits on every piece.
## They are as far apart as that allows, not enough for every eye: the list under the note has them in
## the same order, with their names.
const NOTE := {
	"live": Color("#2573D8"),
	"home": Color("#B22758"),
	"tax": Color("#68758A"),
	"debt": Color("#805212"),
	"kids": Color("#6F439E"),
	"fun": Color("#00664D"),
	"other": Color("#578309"),
}
const NOTE_PAPER := Color("#FFFFFF")
const NOTE_LINE := Color("#D3DCE8")
const NOTE_KEPT := Color("#2C6B3C")
const NOTE_OVER := Color("#A32C2C")


static var dark := false
static var skin := Skins.DEFAULT
## Paper pattern name (assets/paper).
static var paper := ""
## Paper.
static var bg: Color
## Cards, sheets and the tab bar.
static var surface: Color
## Choice buttons and fields.
static var surface_alt: Color
## Outline of choice buttons and fields.
static var border: Color
## The event's question block.
static var question: Color
## Outlines of fields and the empty part of the life stage line: strong enough to see.
static var control: Color
## Rules between rows and card outlines.
static var line: Color
## Soft fill behind small buttons (the accent's tint).
static var button: Color
static var ink: Color
static var muted: Color
## Button fill; text on it is on_accent.
static var primary: Color
## Titles, links and controls on paper.
static var accent_text: Color
static var primary_tint: Color
## Room scene walls, floor and window frame.
static var wall: Color
static var floor: Color
static var frame: Color
## Pressed accent button.
static var primary_pressed: Color
## Pressed or hovered soft fill.
static var button_hover: Color
## Fill of a main button that can't be used yet.
static var neutral_button: Color
## Softer than muted: hints, disabled text, locked items.
static var faint: Color
## Empty part of a plain bar.
static var track: Color
static var on_accent: Color
static var gold: Color
static var gold_tint: Color
static var gold_text: Color
## A coin's leaflet: its paper, outline and print.
static var leaflet: Color
static var leaflet_line: Color
static var leaflet_ink: Color
static var danger: Color
static var danger_tint: Color
static var success_tint: Color
static var neutral_tint: Color
static var neutral_text: Color
static var relation_tint: Color
static var relation_text: Color
static var negative: Color
static var positive: Color
static var warning: Color
static var stamp: Color
## Text on success_tint and danger_tint pills.
static var good_text: Color
static var loss_text: Color
## Closeness bars: close, in between, distant.
static var close: Color
static var warm: Color
static var distant: Color
static var switch_off: Color
static var tone_good: Color
static var tone_quiet: Color
static var tone_hard: Color
static var health: Color
static var health_track: Color
static var happiness: Color
static var happiness_track: Color
static var smarts: Color
static var smarts_track: Color
static var looks: Color
static var looks_track: Color
## Behind sheets.
static var dim := Color("#0F111680")
## Fill colour per basic stat / need key. The theme has a "StatBar_<key>" ProgressBar
## variation for each; anything else uses the plain ProgressBar.
static var stat_colors: Dictionary = {}
static var stat_tracks: Dictionary = {}
## Gender tints: key -> [background, icon colour].
static var tones: Dictionary = {}


static func _static_init() -> void:
	use(false)


## Switches every colour to a paper skin in light or dark.
static func use(dark_mode: bool, skin_name := Skins.DEFAULT) -> void:
	dark = dark_mode
	skin = skin_name
	var page: Dictionary = (Skins.DATA[skin_name] as Dictionary)["dark" if dark_mode else "light"]
	paper = page["paper"]
	bg = Color(String(page["bg"]))
	surface = Color(String(page["card"]))
	surface_alt = Color(String(page["choice"]))
	border = Color(String(page["choice_line"]))
	question = Color(String(page["question"]))
	control = Color(String(page["control"]))
	line = Color(String(page["line"]))
	button = Color(String(page["tint"]))
	ink = Color(String(page["text"]))
	muted = Color(String(page["muted"]))
	primary = Color(String(page["accent"]))
	accent_text = Color(String(page["accent_text"]))
	primary_tint = Color(String(page["tint"]))
	wall = Color(String(page["wall"]))
	floor = Color(String(page["floor"]))
	frame = Color(String(page["frame"]))
	primary_pressed = primary.darkened(0.16)
	button_hover = button.lerp(border, 0.5)
	neutral_button = muted.lerp(bg, 0.88)
	faint = muted.lerp(bg, 0.28)
	track = primary_tint
	var colors: Dictionary = DARK if dark_mode else LIGHT
	if not dark_mode and skin_name != Skins.DEFAULT:
		colors = LIGHT.merged(LIGHT_TINTED, true)
	var c := func(key: String) -> Color: return Color(String(colors[key]))
	on_accent = c.call("on_accent")
	gold = c.call("gold")
	gold_tint = c.call("gold_tint")
	gold_text = c.call("gold_text")
	leaflet = c.call("leaflet")
	leaflet_line = c.call("leaflet_line")
	leaflet_ink = c.call("leaflet_ink")
	danger = c.call("danger")
	danger_tint = c.call("danger_tint")
	success_tint = c.call("success_tint")
	neutral_tint = c.call("neutral_tint")
	neutral_text = c.call("neutral_text")
	relation_tint = c.call("relation_tint")
	relation_text = c.call("relation_text")
	negative = c.call("negative")
	positive = c.call("positive")
	warning = c.call("warning")
	stamp = c.call("stamp")
	good_text = c.call("good_text")
	loss_text = c.call("loss_text")
	close = c.call("close")
	warm = c.call("warm")
	distant = c.call("distant")
	switch_off = c.call("switch_off")
	tone_good = c.call("tone_good")
	tone_quiet = c.call("tone_quiet")
	tone_hard = c.call("tone_hard")
	health = c.call("health")
	health_track = c.call("health_track")
	happiness = c.call("happiness")
	happiness_track = c.call("happiness_track")
	smarts = c.call("smarts")
	smarts_track = c.call("smarts_track")
	looks = c.call("looks")
	looks_track = c.call("looks_track")
	stat_colors = {
		"health": health,
		"happiness": happiness,
		"smarts": smarts,
		"looks": looks,
		"energy": happiness,
		"hunger": danger,
		"hygiene": smarts,
	}
	stat_tracks = {
		"health": health_track,
		"happiness": happiness_track,
		"smarts": smarts_track,
		"looks": looks_track,
		"energy": happiness_track,
		"hunger": looks_track,
		"hygiene": smarts_track,
	}
	tones = {}
	for gender: String in ["male", "female"]:
		tones[gender] = [c.call(gender + "_tint"), c.call(gender + "_icon")]


## Design px to viewport px.
static func px(design: float) -> int:
	return roundi(design * SCALE)


## The red of the teacher's pen.
static func pen_red() -> Color:
	return negative if dark else Color("#B02A2A")
