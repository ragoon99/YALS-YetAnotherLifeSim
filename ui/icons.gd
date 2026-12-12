class_name Icons
extends RefCounted
## Line icons in assets/icons (white strokes, tinted by the theme or a colour override).

const DIR := "res://assets/icons/%s.svg"
const FALLBACK := "sparkle"

## Activity id (or its prefix before ":") -> [icon, group]. Groups match the design's
## sections and pick the row's tint (Palette.tones).
const ACTIVITIES := {
	"care": ["care", "body"],
	"doctor": ["doctor", "body"],
	"fitness": ["fitness", "body"],
	"surgery": ["surgery", "body"],
	"meet": ["meet", "love"],
	"date": ["date", "love"],
	"adopt": ["adopt", "love"],
	"crime": ["crime", "crime"],
	"prison": ["prison", "crime"],
	"pets": ["pets", "fun"],
	"hobbies": ["hobbies", "fun"],
	"social": ["social", "fame"],
}
const GROUP_NAMES := {
	"body": "Mind & body",
	"love": "Love",
	"crime": "Crime",
	"fun": "Leisure",
	"fame": "Fame",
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
	return [FALLBACK, "fun"]
