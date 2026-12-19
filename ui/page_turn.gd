class_name PageTurn
extends Control
## Ageing up: a fresh page with the new age on it sweeps over the Life page from right to
## left, and sparks fly off the Age Up button. Frees itself when done.

const SECONDS := 0.65
const SPARK_SECONDS := 0.8
const SPARKS := 12
const GOLD: Array[Color] = [Color("#E2A33B"), Color("#F6C66B")]

var _age := 0
var _page := Rect2()
var _from := Vector2.ZERO
var _time := 0.0


## page: the area the page sweeps over; from: where the sparks start. Both in my space.
func _init(age: int, page: Rect2, from: Vector2) -> void:
	_age = age
	_page = page
	_from = from
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	set_anchors_preset(Control.PRESET_FULL_RECT)


func _process(delta: float) -> void:
	_time += delta
	queue_redraw()
	if _time > SPARK_SECONDS + 0.1:
		queue_free()


func _draw() -> void:
	if _time < SECONDS:
		_draw_page(ease(_time / SECONDS, -2.2))
	for i in SPARKS:
		var t := clampf((_time - 0.03 * (i % 4)) / SPARK_SECONDS, 0.0, 1.0)
		if t <= 0.0 or t >= 1.0:
			continue
		var out := 1.0 - pow(1.0 - t, 3.0)
		var angle := -PI * (0.12 + 0.76 * i / (SPARKS - 1.0))
		var away := Vector2.from_angle(angle) * Palette.px(70 + (i * 37) % 60) * out
		var color := Palette.primary if i % 3 == 2 else GOLD[i % 3]
		var radius := Palette.px(5 + (i % 3) * 2) / 2.0 * lerpf(1.0, 0.3, out)
		draw_circle(_from + away, radius, Color(color, 1.0 - out), true, -1.0, true)


func _draw_page(moved: float) -> void:
	var page := _page
	page.position.x += _page.size.x * lerpf(1.02, -1.02, moved)
	# The page's leading edge throws a soft shadow ahead of it.
	var shade := float(Palette.px(22))
	for i in 8:
		var width := shade * (8 - i) / 8.0
		draw_rect(Rect2(page.position.x - width, page.position.y, width, page.size.y),
				Color(0, 0, 0, 0.022))
	Paper.draw_page(self, page)
	var font := get_theme_font("font", "Display")
	var font_size := Palette.px(64)
	var text := str(_age)
	var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	draw_string(font, page.position + Vector2((page.size.x - width) / 2.0, page.size.y * 0.38
			+ font_size * 0.35), text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size,
			Color(Palette.accent_text, 0.85))
