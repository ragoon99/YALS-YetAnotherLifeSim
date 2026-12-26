class_name DiaryPaper
extends PanelContainer
## A page of a diary: when it was over what it says, on ruled paper with a red margin.

const MARGIN := 21
const LINE_SPACING := 5

var _text: Label


func _init(head: String, text: String) -> void:
	name = "DiaryPaper"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var box := StyleBoxFlat.new()
	box.bg_color = Palette.surface
	box.border_color = Palette.border
	box.set_border_width_all(Palette.px(1))
	box.corner_radius_top_left = Palette.px(6)
	box.corner_radius_bottom_left = Palette.px(6)
	box.corner_radius_top_right = Palette.px(14)
	box.corner_radius_bottom_right = Palette.px(14)
	box.content_margin_left = Palette.px(MARGIN + 9)
	box.content_margin_right = Palette.px(14)
	box.content_margin_top = Palette.px(8)
	box.content_margin_bottom = Palette.px(12)
	add_theme_stylebox_override("panel", box)
	var column := UiKit.vbox(4)
	column.add_child(UiKit.label(head, &"FieldLabel"))
	_text = UiKit.label(text, &"DiaryText", true)
	_text.add_theme_constant_override("line_spacing", Palette.px(LINE_SPACING))
	column.add_child(_text)
	add_child(column)
	_text.resized.connect(queue_redraw)


func _draw() -> void:
	var x := float(Palette.px(MARGIN))
	draw_line(Vector2(x, 1), Vector2(x, size.y - 1), Palette.looks_track.lerp(Palette.looks, 0.35),
			Palette.px(1))
	var step := _text.get_line_height() + Palette.px(LINE_SPACING)
	var top := _text.global_position.y - global_position.y
	for i in _text.get_line_count():  # each under its line of words, never through it
		var y := top + step * (i + 1) - Palette.px(LINE_SPACING) / 2.0
		if y < size.y - 2:
			draw_line(Vector2(x + Palette.px(6), y), Vector2(size.x - Palette.px(12), y),
					Palette.border, Palette.px(1))
