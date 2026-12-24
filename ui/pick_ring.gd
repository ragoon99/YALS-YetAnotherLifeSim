class_name PickRing
extends Panel
## The ring at the end of a choice, filled and ticked while it's picked, and the box around one.

const SIZE := 26

var _tick: TextureRect


func _init() -> void:
	custom_minimum_size = Vector2.ONE * Palette.px(SIZE)
	size_flags_vertical = Control.SIZE_SHRINK_CENTER
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tick = Icons.line_rect("check", 18, Palette.on_accent)
	_tick.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	add_child(_tick)
	set_on(false)


func set_on(on: bool) -> void:
	var box := StyleBoxFlat.new()
	box.set_corner_radius_all(Palette.px(SIZE / 2.0))
	box.bg_color = Palette.primary if on else Color.TRANSPARENT
	box.border_color = Palette.primary if on else Palette.control
	box.set_border_width_all(Palette.px(2))
	add_theme_stylebox_override("panel", box)
	_tick.visible = on


## The look of a boxed choice.
static func box(on: bool, pad: int) -> StyleBoxFlat:
	var look := StyleBoxFlat.new()
	look.set_corner_radius_all(Palette.px(12))
	look.bg_color = Palette.primary_tint if on else Palette.surface_alt
	look.border_color = Palette.accent_text if on else Palette.border
	look.set_border_width_all(Palette.px(2))
	look.set_content_margin_all(Palette.px(pad))
	look.content_margin_top = 0
	return look


## Puts that look on a button.
static func dress(button: Button, on: bool) -> void:
	button.set_pressed_no_signal(on)
	for state: String in ["normal", "hover", "pressed", "hover_pressed"]:
		button.add_theme_stylebox_override(state, box(on, 0))
