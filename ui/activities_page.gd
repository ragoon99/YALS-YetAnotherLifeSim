class_name ActivitiesPage
extends ScrollContainer
## Buttons for the activities available right now. Emits activity_selected.

signal activity_selected(activity_id: String)

@onready var _list: VBoxContainer = %List


## activities: [{"id", "label"}] from Activities.available().
func show_activities(activities: Array[Dictionary]) -> void:
	for child in _list.get_children():
		_list.remove_child(child)
		child.queue_free()
	if activities.is_empty():
		var label := Label.new()
		label.theme_type_variation = &"Caption"
		label.text = TextFormat.line("I'm too young to do much besides nap.")
		_list.add_child(label)
		return
	for a in activities:
		var id: String = a["id"]
		var look := Icons.activity(id)
		var button := Button.new()
		button.theme_type_variation = &"CardButton"
		button.text = a["label"]
		button.custom_minimum_size.y = 104
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.icon = Icons.named(look[0])
		for key: String in ["icon_normal_color", "icon_hover_color", "icon_pressed_color",
				"icon_focus_color"]:
			button.add_theme_color_override(key, look[1] as Color)
		button.pressed.connect(activity_selected.emit.bind(id))
		_list.add_child(button)
