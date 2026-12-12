class_name ActionButton
extends RefCounted
## Builds the white card buttons used for work and money actions.


## chevron: list rows get a "›" icon on the right; grid tiles don't.
static func make(label: String, chevron := true) -> Button:
	var button := Button.new()
	button.theme_type_variation = &"CardButton"
	button.text = label
	button.custom_minimum_size.y = 104
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if chevron:
		button.icon = Icons.named("chevron")
		button.icon_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		for key: String in ["icon_normal_color", "icon_hover_color", "icon_pressed_color"]:
			button.add_theme_color_override(key, Palette.muted)
	return button
