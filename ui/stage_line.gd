class_name StageLine
extends Control
## The thin line under the life stage's name: how much of the stage has gone by.

const HEIGHT := 2

## 0 to 1, or Skins.OPEN_END when nobody knows how long the stage lasts: the line fades out.
var share := 0.0:
	set(value):
		share = value
		queue_redraw()


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size.y = Palette.px(HEIGHT)


func _draw() -> void:
	var accent := Palette.accent_text
	if share < 0.0:
		var clear := Color(accent, 0.0)
		var solid := size.x * 0.3
		draw_rect(Rect2(0, 0, solid, size.y), accent)
		draw_polygon([Vector2(solid, 0), Vector2(size.x, 0), size, Vector2(solid, size.y)],
				[accent, clear, clear, accent])
		return
	draw_rect(Rect2(Vector2.ZERO, size), Palette.control)
	draw_rect(Rect2(0, 0, size.x * share, size.y), accent)
