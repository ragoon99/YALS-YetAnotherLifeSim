class_name NewLifeSheet
extends Control
## Bottom sheet over the obituary: Random life or Custom life. Tapping the dim area or
## Cancel closes it.

## custom: true for Custom life.
signal life_chosen(custom: bool)
signal closed


func _ready() -> void:
	(%Dim as ColorRect).color = Palette.dim
	SafeArea.fill(%Dim as Control)
	SafeArea.extend_down(%Sheet as PanelContainer)
	Paper.cover_sheet(%Sheet as PanelContainer)
	(%Notch as ColorRect).color = Palette.line
	(%Dim as Control).gui_input.connect(_on_dim_input)
	for card: Node in [%RandomButton as Node, %CustomButton as Node]:
		(card.get_node("Margin/Row/Chevron") as CanvasItem).modulate = Palette.accent_text
	(%RandomButton as Button).pressed.connect(life_chosen.emit.bind(false))
	(%CustomButton as Button).pressed.connect(life_chosen.emit.bind(true))
	(%CancelButton as Button).pressed.connect(closed.emit)


func _on_dim_input(event: InputEvent) -> void:
	var tap := event as InputEventMouseButton
	if tap != null and tap.pressed and tap.button_index == MOUSE_BUTTON_LEFT:
		closed.emit()
