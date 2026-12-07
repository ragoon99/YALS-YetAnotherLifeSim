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
		label.text = TextFormat.line("I'm too young to do much besides nap.")
		_list.add_child(label)
		return
	for a in activities:
		var button := Button.new()
		button.text = a["label"]
		button.custom_minimum_size.y = 88
		button.pressed.connect(activity_selected.emit.bind(a["id"]))
		_list.add_child(button)
