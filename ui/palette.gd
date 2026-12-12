class_name Palette
extends RefCounted
## "Calm hearth" colours from the design canvas. tools/build_theme.gd turns these into
## ui/theme.tres; scripts use them for the few colours a theme can't express (stat bars, feed).

## The design is drawn on a 390 px wide phone; the game viewport is 720 px wide.
const SCALE := 720.0 / 390.0

const BG := Color("#F2EEE7")
const SURFACE := Color("#FBF9F5")
const SURFACE_ALT := Color("#F7F1E8")
const BUTTON := Color("#EAE3D8")
const BUTTON_HOVER := Color("#E3DACD")
const TRACK := Color("#EDE4D8")
const INK := Color("#3A3430")
const MUTED := Color("#75685E")
const PRIMARY := Color("#52786A")
const PRIMARY_PRESSED := Color("#41625A")
const PRIMARY_TINT := Color("#E4EDE7")
const ACCENT := Color("#A2604A")
const ACCENT_PRESSED := Color("#8C513E")
const GOLD := Color("#E8CB98")
const GOLD_TEXT := Color("#8A5A00")
const DANGER := Color("#B06A58")
const DANGER_TINT := Color("#F6D9CF")
const SUCCESS_TINT := Color("#DCEBDD")

const DARK_BG := Color("#3A3430")
const DARK_SURFACE := Color("#47403B")
const DARK_SURFACE_ALT := Color("#524944")
const DARK_MUTED := Color("#CDBFB2")
const DARK_FAINT := Color("#A8998C")
const SAGE_LIGHT := Color("#CFE3D6")
const SAGE_PALE := Color("#E4EFE8")
const SAGE_SOFT := Color("#A9C9B8")
const NEGATIVE := Color("#A9473A")
const POSITIVE := Color("#4E7A5E")
const CHEVRON := Color("#A8998C")

const HEALTH := Color("#79A88A")
const HAPPINESS := Color("#D2A962")
const SMARTS := Color("#7C9CBF")
const LOOKS := Color("#C98E9E")
const ATTRIBUTE := Color("#B3A698")
const ATTRIBUTE_HIGH := PRIMARY

## Fill colour per basic stat / need key. The theme has a "StatBar_<key>" ProgressBar
## variation for each; anything else uses the plain ProgressBar (ATTRIBUTE).
const STAT_COLORS := {
	"health": HEALTH,
	"happiness": HAPPINESS,
	"smarts": SMARTS,
	"looks": LOOKS,
	"energy": HAPPINESS,
	"hunger": DANGER,
	"hygiene": SMARTS,
}

## Activity group tints: [background, icon colour].
const TONES := {
	"body": [Color("#E3EFE4"), Color("#4E7A5E")],
	"love": [Color("#F6E3E6"), Color("#94606C")],
	"crime": [Color("#F8E6D6"), Color("#8A5A3E")],
	"fun": [Color("#E4EDE7"), Color("#52786A")],
	"fame": [Color("#E3EAF2"), Color("#50708F")],
}


## Design px to viewport px.
static func px(design: float) -> int:
	return roundi(design * SCALE)
