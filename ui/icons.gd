class_name Icons
extends RefCounted
## Line icons in assets/icons (white strokes, tinted by the theme or a colour override).

const DIR := "res://assets/icons/%s.svg"
const FALLBACK := "sparkle"

## Activity id (or its prefix before ":") -> [icon, tint].
const ACTIVITIES := {
	"care": ["care", Palette.HEALTH],
	"meet": ["meet", Palette.SMARTS],
	"date": ["date", Palette.LOOKS],
	"adopt": ["adopt", Palette.LOOKS],
	"crime": ["crime", Palette.ACCENT],
	"prison": ["prison", Palette.ACCENT],
	"doctor": ["doctor", Palette.HEALTH],
	"fitness": ["fitness", Palette.HEALTH],
	"surgery": ["surgery", Palette.LOOKS],
	"pets": ["pets", Palette.HAPPINESS],
	"hobbies": ["hobbies", Palette.HAPPINESS],
	"social": ["social", Palette.SMARTS],
}


static func named(icon: String) -> Texture2D:
	var path := DIR % icon
	if not ResourceLoader.exists(path):
		path = DIR % FALLBACK
	return load(path) as Texture2D


## Icon and tint for an activity id such as "doctor" or "prison:work_out".
static func activity(activity_id: String) -> Array:
	var key := activity_id.get_slice(":", 0)
	if ACTIVITIES.has(key):
		return ACTIVITIES[key]
	return [FALLBACK, Palette.PRIMARY]
