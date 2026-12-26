class_name TarotCard
extends Button
## One of the fortune teller's cards: face down, or with a picture and its name.

const SIZE := Vector2(92, 138)
const PICTURE := 0.56  # of the width
const FRAME := 5
const STRIPE := 7.0
const BACK := Color("#4D5FA8")
const BACK_STRIPE := Color("#43549A")
const EYE := Color("#F2C65A")
const PAPER := Color("#FFFDF6")

var _down := true


## design: the size in design px. icon_name: "" for a card face down.
func _init(design: Vector2 = SIZE, icon_name := "", title := "") -> void:
	_down = icon_name.is_empty()
	custom_minimum_size = Vector2(Palette.px(design.x), Palette.px(design.y))
	size_flags_vertical = Control.SIZE_SHRINK_CENTER
	mouse_filter = Control.MOUSE_FILTER_PASS if _down else Control.MOUSE_FILTER_IGNORE
	focus_mode = Control.FOCUS_ALL if _down else Control.FOCUS_NONE
	accessibility_name = title
	for state: String in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		add_theme_stylebox_override(state, _box())
	if _down:
		return
	var column := UiKit.vbox(10)
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE,
			Palette.px(5))
	column.add_child(Icons.art_rect(icon_name, roundi(design.x * PICTURE)))
	var name_label := UiKit.label(title, &"TarotName", true)
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(name_label)
	add_child(column)


func _draw() -> void:
	if not _down:
		return
	var inner := Rect2(Vector2.ZERO, size).grow(-Palette.px(FRAME))
	draw_rect(inner, BACK)
	var step := float(Palette.px(STRIPE))
	var x := inner.position.x - inner.size.y
	while x < inner.end.x:
		_stripe(inner, x, step)
		x += step * 2.0
	var middle := inner.get_center()
	draw_circle(middle, Palette.px(12.5), EYE)
	draw_circle(middle, Palette.px(11), BACK)
	draw_circle(middle, Palette.px(7), EYE)


# A slanted stripe, cut off at the card's edges.
func _stripe(inner: Rect2, x: float, wide: float) -> void:
	var tall := inner.size.y
	var slanted := PackedVector2Array([Vector2(x, inner.end.y), Vector2(x + wide, inner.end.y),
			Vector2(x + wide + tall, inner.position.y), Vector2(x + tall, inner.position.y)])
	var edge := PackedVector2Array([inner.position, Vector2(inner.end.x, inner.position.y),
			inner.end, Vector2(inner.position.x, inner.end.y)])
	for part in Geometry2D.intersect_polygons(slanted, edge):
		if part.size() >= 3:
			draw_colored_polygon(part, BACK_STRIPE)


func _box() -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.set_corner_radius_all(Palette.px(10 if not _down else 7))
	box.bg_color = PAPER if _down else Palette.leaflet
	box.border_color = Palette.leaflet_line
	box.set_border_width_all(Palette.px(1))
	box.shadow_color = Color(0, 0, 0, 0.16)
	box.shadow_size = Palette.px(2)
	box.shadow_offset = Vector2(0, Palette.px(1))
	return box
