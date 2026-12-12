class_name EventModal
extends Control
## Overlay that shows an event with its choices, then the outcome.

signal choice_selected(index: int)
signal dismissed

var _result := false

@onready var _tag: Label = %Tag
@onready var _text: Label = %Text
@onready var _choices: VBoxContainer = %Choices


func show_event(text: String, labels: Array[String]) -> void:
	_text.text = text
	_tag.hide()
	_result = false
	_clear_choices()
	for i in labels.size():
		_add_button(labels[i], choice_selected.emit.bind(i), &"ChoiceButton")
	show()


## tag: "" for plain choices, otherwise e.g. "Success!" / "Failed".
func show_result(text: String, tag: String) -> void:
	_text.text = text
	_tag.text = tag
	_tag.visible = not tag.is_empty()
	_result = true
	_clear_choices()
	_add_button("OK", dismissed.emit, &"PrimaryButton")
	show()


## True while showing an outcome (one OK button) rather than choices.
func is_result() -> bool:
	return _result


func _add_button(label: String, on_pressed: Callable, variation: StringName) -> void:
	var button := Button.new()
	button.theme_type_variation = variation
	button.text = label
	# Choices: 14 px padding around 15 px text; the OK button is 52 px tall.
	button.custom_minimum_size.y = Palette.px(52)
	if variation == &"ChoiceButton":
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	button.pressed.connect(on_pressed)
	_choices.add_child(button)


func _clear_choices() -> void:
	for child in _choices.get_children():
		_choices.remove_child(child)
		child.queue_free()
