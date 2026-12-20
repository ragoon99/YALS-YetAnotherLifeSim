class_name ConfirmPanel
extends Control
## "Are you sure?" over a whole screen: a title, the question and two full-width buttons.
## For something that can't be undone the safe answer is the filled button, on top. Tapping
## beside the card keeps things as they are.

signal confirmed

const CARD_WIDTH := 364


func _init() -> void:
	top_level = true  # covers the display, not just the screen's content area
	hide()


## danger: yes does something that can't be undone.
func ask(title: String, text: String, yes: String, no: String, danger := false) -> void:
	UiKit.clear(self)
	_fit()
	if not get_viewport().size_changed.is_connected(_fit):
		get_viewport().size_changed.connect(_fit)
	var dim := ColorRect.new()
	dim.color = Palette.dim
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.gui_input.connect(_on_dim_input)
	add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	var card := PanelContainer.new()
	card.theme_type_variation = &"ConfirmCard"
	card.custom_minimum_size.x = minf(Palette.px(CARD_WIDTH), size.x - Palette.px(24))
	center.add_child(card)
	var column := UiKit.vbox(12)
	card.add_child(column)
	column.add_child(UiKit.label(title, &"Subheading", true))
	column.add_child(UiKit.label(text, &"ConfirmText", true))
	var buttons := UiKit.vbox(8)
	column.add_child(buttons)
	var accept := _button(yes, &"DangerButton" if danger else &"PrimaryButton", _on_yes)
	var keep := _button(no, &"PrimaryButton" if danger else &"", hide)
	for button: Button in ([keep, accept] if danger else [accept, keep]):
		buttons.add_child(button)
	show()


func _button(text: String, variation: StringName, action: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.theme_type_variation = variation
	button.custom_minimum_size.y = Palette.px(48)
	button.pressed.connect(action)
	return button


func _fit() -> void:
	position = Vector2.ZERO
	size = get_viewport_rect().size


func _on_yes() -> void:
	hide()
	confirmed.emit()


func _on_dim_input(event: InputEvent) -> void:
	var tap := event as InputEventMouseButton
	if tap != null and tap.pressed and tap.button_index == MOUSE_BUTTON_LEFT:
		hide()
