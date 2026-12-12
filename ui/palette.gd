class_name Palette
extends RefCounted
## "Calm hearth" colours from the design canvas. tools/build_theme.gd turns these into
## ui/theme.tres; scripts use them for the few colours a theme can't express (stat bars, feed).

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
