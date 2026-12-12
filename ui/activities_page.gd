class_name ActivitiesPage
extends ScrollContainer
## Activities available right now, grouped into cards (Mind & body, Love, Crime...). Each row
## has a tinted icon, its name and a chevron. Emits activity_selected.

signal activity_selected(activity_id: String)

const ROW_HEIGHT := 56
const DOT := 36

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
	var groups := {}  # group key -> rows VBox, in first-seen order
	for a in activities:
		var id: String = a["id"]
		var look := Icons.activity(id)
		var group: String = look[1]
		if not groups.has(group):
			groups[group] = _add_group(group)
		(groups[group] as VBoxContainer).add_child(_row(a, look[0], group))


func _add_group(group: String) -> VBoxContainer:
	var section := UiKit.vbox(8)
	section.add_child(UiKit.section(TextFormat.line(Icons.GROUP_NAMES[group])))
	var card := PanelContainer.new()
	card.mouse_filter = Control.MOUSE_FILTER_PASS  # let drags reach the scroll
	card.theme_type_variation = &"ListCard"
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", 0)
	card.add_child(rows)
	section.add_child(card)
	_list.add_child(section)
	return rows


# The button's text is the activity name; the tinted icon square sits in its left padding.
func _row(a: Dictionary, icon: String, group: String) -> Button:
	var tone: Array = Palette.tones[group]
	var button := Button.new()
	button.mouse_filter = Control.MOUSE_FILTER_PASS  # drags scroll the list
	button.theme_type_variation = &"RowButton"
	button.text = a["label"]
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	button.custom_minimum_size.y = Palette.px(ROW_HEIGHT)
	button.icon = Icons.named("chevron")
	button.icon_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	button.pressed.connect(activity_selected.emit.bind(a["id"]))
	var dot := PanelContainer.new()
	dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var box := StyleBoxFlat.new()
	box.bg_color = tone[0]
	box.set_corner_radius_all(Palette.px(10))
	dot.add_theme_stylebox_override("panel", box)
	dot.set_anchors_preset(Control.PRESET_CENTER_LEFT)
	dot.position = Vector2(Palette.px(14), -Palette.px(DOT) / 2.0)
	dot.custom_minimum_size = Vector2.ONE * Palette.px(DOT)
	var image := TextureRect.new()
	image.texture = Icons.named(icon)
	image.modulate = tone[1]
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	image.custom_minimum_size = Vector2.ONE * Palette.px(20)
	image.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	image.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	dot.add_child(image)
	button.add_child(dot)
	return button
