class_name ActivitiesPage
extends ScrollContainer
## Activities available right now, grouped under section labels (Mind & body, Love,
## Crime...) as open rows: an illustrated icon, the name and a chevron. Emits activity_selected.

signal activity_selected(activity_id: String)

const ICON := 22
const ICON_SLOT := 28

@onready var _list: VBoxContainer = %List


## activities: [{"id", "label"}] from Activities.available().
func show_activities(activities: Array[Dictionary]) -> void:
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
	for group: String in Icons.GROUP_NAMES:
		var rows: VBoxContainer = null
		for a in activities:
			var look := Icons.activity(a["id"])
			if look[1] != group:
				continue
			if rows == null:
				rows = _add_group(group)
			rows.add_child(_row(a, look[0]))


func _add_group(group: String) -> VBoxContainer:
	var section := UiKit.vbox(4)
	section.add_child(UiKit.section(TextFormat.line(Icons.GROUP_NAMES[group])))
	var rows := UiKit.vbox(0)
	section.add_child(rows)
	_list.add_child(section)
	return rows


func _row(a: Dictionary, icon: String) -> Button:
	var button := Button.new()
	button.accessibility_name = a["label"]  # the visible name is a child label
	UiKit.list_row(button, Icons.art_slot(icon, ICON, ICON_SLOT), a["label"], "",
			Icons.line_rect("chevron", 16, Palette.accent_text))
	button.pressed.connect(activity_selected.emit.bind(a["id"]))
	return button
