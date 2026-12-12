class_name EventModal
extends Control
## Overlay that shows an event with its choices, then the outcome.

signal choice_selected(index: int)
signal dismissed

const SLIDE_SECONDS := 0.2

var _result := false
var _tween: Tween

@onready var _tag: Label = %Tag
@onready var _text: Label = %Text
@onready var _choices: VBoxContainer = %Choices
@onready var _person: HBoxContainer = %Person
@onready var _layout: Control = %Layout
@onready var _dim: Control = %Dim


func show_event(text: String, labels: Array[String]) -> void:
	_text.text = text
	_text.show()
	_person.hide()
	_tag.hide()
	_result = false
	_clear_choices()
	for i in labels.size():
		_add_button(labels[i], choice_selected.emit.bind(i), &"ChoiceButton")
	_open()


## A person's sheet: initials, name, "Mom · 56" and a closeness bar over the actions.
## info: {"name", "role", "closeness", "bar"} (bar = the closeness bar variation).
func show_person(info: Dictionary, labels: Array[String]) -> void:
	show_event("", labels)
	_text.hide()
	UiKit.clear(_person)
	var full_name: String = info["name"]
	_person.add_child(UiKit.tile(UiKit.initials(full_name), 56, &"Tile", &"Subheading"))
	var text := UiKit.vbox(4)
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var name_label := UiKit.label(full_name, &"Heading")
	name_label.name = "PersonName"
	text.add_child(name_label)
	text.add_child(UiKit.label(info["role"], &"Caption"))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", Palette.px(10))
	var bar := UiKit.bar(float(info["closeness"]), info["bar"], 6)
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(bar)
	row.add_child(UiKit.label(TextFormat.line("Closeness %d") % int(info["closeness"]), &"Small"))
	text.add_child(row)
	_person.add_child(text)
	_person.show()


## tag: "" for plain choices, otherwise e.g. "Success!" / "Failed".
func show_result(text: String, tag: String) -> void:
	_text.text = text
	_tag.text = tag
	_tag.visible = not tag.is_empty()
	_result = true
	_clear_choices()
	_add_button("OK", dismissed.emit, &"PrimaryButton")
	_open()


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


# Slides the sheet up and fades the dim in, unless it is already open (event -> result).
func _open() -> void:
	if visible:
		return
	show()
	if _tween != null:
		_tween.kill()
	if Settings.reduce_motion:
		_layout.offset_top = 0
		_layout.offset_bottom = 0
		_dim.modulate.a = 1.0
		return
	# Offsets, not position: position would bake in the size of a not-yet-laid-out screen.
	var drop := get_viewport_rect().size.y * 0.5
	_layout.offset_top = drop
	_layout.offset_bottom = drop
	_dim.modulate.a = 0.0
	_tween = create_tween().set_parallel().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	_tween.tween_property(_layout, "offset_top", 0.0, SLIDE_SECONDS)
	_tween.tween_property(_layout, "offset_bottom", 0.0, SLIDE_SECONDS)
	_tween.tween_property(_dim, "modulate:a", 1.0, SLIDE_SECONDS)


func _clear_choices() -> void:
	for child in _choices.get_children():
		_choices.remove_child(child)
		child.queue_free()
