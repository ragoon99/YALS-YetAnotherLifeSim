class_name ActivitiesPage
extends ScrollContainer
## Activities available right now, one to a row under section labels: my favorites, then Going
## out, People and so on. A row has an illustrated icon, the name, maybe a note, and a chevron.
## Emits activity_selected.

signal activity_selected(activity_id: String)

const ICON := 24
const ICON_SLOT := 28
const ROW_HEIGHT := 48
const FAVORITES := "favorites"
## Activity id, or its part before ":" -> [illustrated icon, group].
const LOOKS := {
	"mind": ["chairs", "mind"],
	"clean": ["chairs", "mind"],
	"playground": ["slide", "play"],
	"hide": ["hide", "play"],
	"lemonade": ["lemon", "play"],
	"fort": ["fort", "play"],
	"goout": ["ticket", "out"],
	"explore": ["map", "out"],
	"casino": ["cards", "out"],
	"fortune": ["ball8", "out"],
	"party": ["balloon", "people"],
	"meet": ["people", "people"],
	"date": ["heart", "people"],
	"adopt": ["bottle", "people"],
	"getpet": ["paw", "people"],
	"volunteer": ["hands", "people"],
	"hobbies": ["palette", "pace"],
	"library": ["book", "pace"],
	"social": ["phone", "pace"],
	"quiet": ["leaf", "pace"],
	"capsule": ["capsule", "pace"],
	"oddjobs": ["coin", "money"],
	"crime": ["mask", "money"],
	"care": ["mugs", "body"],
	"doctor": ["doc", "body"],
	"fitness": ["gym", "body"],
	"surgery": ["looks", "body"],
}
const GROUP_NAMES := {
	FAVORITES: "Favorites",
	"mind": "On my mind",
	"play": "Go and play",
	"prison": "Behind bars",
	"out": "Going out",
	"people": "People",
	"pace": "At my own pace",
	"money": "Money and mischief",
	"body": "My body",
}
## A child's own things come before other people.
const CHILD_ORDER: Array[String] = [FAVORITES, "mind", "play", "prison", "out", "pace", "people",
	"money", "body"]

@onready var _list: VBoxContainer = %List


## [illustrated icon, group] of an activity.
static func look(activity_id: String) -> Array:
	if activity_id.begins_with("prison:"):
		return [OptionSheets.PICTURES.get(activity_id, Icons.ART_FALLBACK), "prison"]
	return LOOKS.get(activity_id.get_slice(":", 0), [Icons.ART_FALLBACK, "pace"])


## activities: the rows from Activities.available().
func show_activities(activities: Array[Dictionary], child := false) -> void:
	UiKit.clear(_list)
	# The "too young" note sits in the middle of the page; the list starts at the top.
	_list.alignment = BoxContainer.ALIGNMENT_CENTER if activities.is_empty() \
			else BoxContainer.ALIGNMENT_BEGIN
	if activities.is_empty():
		var note := UiKit.label(TextFormat.line("I'm too young to do much besides nap."),
				&"Caption", true)
		note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_list.add_child(note)
		return
	var groups := {}
	for id in Settings.favorites:
		for a in activities:
			if a["id"] == id:
				_put(groups, FAVORITES, a)
	for a in activities:
		if String(a["id"]) not in Settings.favorites:
			_put(groups, look(a["id"])[1], a)
	for group: String in CHILD_ORDER if child else GROUP_NAMES.keys():
		if groups.has(group):
			_add_group(group, groups[group])


static func _put(groups: Dictionary, group: String, activity: Dictionary) -> void:
	var list: Array = groups.get_or_add(group, [])
	list.append(activity)


func _add_group(group: String, activities: Array) -> void:
	var first: Dictionary = activities[0]
	var title := TextFormat.line(GROUP_NAMES[group])
	var note := ""
	if group != FAVORITES:
		title = first.get("group_title", title)
		note = first.get("group_note", "")
	var section := UiKit.vbox(4)
	section.name = "Group_" + group
	section.add_child(OptionSheets.heading(title, note))
	var rows := UiKit.vbox(0)
	section.add_child(rows)
	for a: Dictionary in activities:
		rows.add_child(_row(a))
	_list.add_child(section)


func _row(a: Dictionary) -> Button:
	var id := String(a["id"])
	var note := String(a.get("note", ""))
	var button := Button.new()
	button.name = "Activity_" + id.replace(":", "_")
	button.accessibility_name = a["label"]  # the visible name is a child label
	button.disabled = a.get("off", false)
	var end := UiKit.hbox(8)
	if not note.is_empty():
		button.accessibility_name += ", " + note
		end.add_child(UiKit.label(note, &"Small"))
	if not button.disabled:
		end.add_child(Icons.line_rect("chevron", 16, Palette.accent_text))
	var icon := Icons.art_slot(look(id)[0], ICON, ICON_SLOT)
	var labels := UiKit.list_row(button, icon, a["label"], "", end, ROW_HEIGHT)
	if button.disabled:
		icon.modulate.a = OptionSheets.FADE
		(labels["title"] as Label).add_theme_color_override("font_color", Palette.muted)
	button.pressed.connect(activity_selected.emit.bind(id))
	return button
