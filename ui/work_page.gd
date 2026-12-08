class_name WorkPage
extends ScrollContainer
## School/job summary and a button per work action. Emits work_action_selected.

signal work_action_selected(action_id: String)

@onready var _title: Label = %Title
@onready var _lines: Label = %Lines
@onready var _list: VBoxContainer = %List


## summary: {"title", "lines"}; actions: [{"id", "label"}], both from LifeSession.
func show_work(summary: Dictionary, actions: Array[Dictionary]) -> void:
	_title.text = summary["title"]
	var lines: Array[String] = summary["lines"]
	_lines.text = "\n".join(lines)
	_lines.visible = not lines.is_empty()
	for child in _list.get_children():
		_list.remove_child(child)
		child.queue_free()
	for a in actions:
		var button := Button.new()
		button.text = a["label"]
		button.custom_minimum_size.y = 88
		button.pressed.connect(work_action_selected.emit.bind(a["id"]))
		_list.add_child(button)
