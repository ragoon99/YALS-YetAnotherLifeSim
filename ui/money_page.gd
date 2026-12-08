class_name MoneyPage
extends ScrollContainer
## Net worth, money summary and a button per money action. Emits money_action_selected.

signal money_action_selected(action_id: String)

@onready var _title: Label = %Title
@onready var _lines: Label = %Lines
@onready var _list: VBoxContainer = %List


## summary: {"net_worth", "lines"}; actions: [{"id", "label"}], both from LifeSession.
## Money actions are empty only before 18, so an empty list gets an explanation.
func show_money(summary: Dictionary, actions: Array[Dictionary]) -> void:
	_title.text = TextFormat.line("Net worth: %s") % TextFormat.money(summary["net_worth"])
	var lines: Array[String] = summary["lines"]
	_lines.text = "\n".join(lines)
	_lines.visible = not lines.is_empty()
	for child in _list.get_children():
		_list.remove_child(child)
		child.queue_free()
	if actions.is_empty():
		var label := Label.new()
		label.text = TextFormat.line("Money stuff starts at 18.")
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_list.add_child(label)
		return
	for a in actions:
		var button := Button.new()
		button.text = a["label"]
		button.custom_minimum_size.y = 88
		button.pressed.connect(money_action_selected.emit.bind(a["id"]))
		_list.add_child(button)
