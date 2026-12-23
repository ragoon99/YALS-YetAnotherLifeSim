class_name HoldingChart
extends Control
## A small chart under an event about shares, with money at both ends: from what I paid (a dashed
## line) to now, or from before I sold (a ring), dashed on to what they would be worth now.

const HELD_HEIGHT := 36
const SOLD_HEIGHT := 62
const EDGE := 44  # design px for the texts beside the line

var _values: Array[int] = []
var _from := ""
var _to := ""
var _sold := ""


## info: {"values", "to" (now, as text), "from" (what I paid) or "sold" ("Sold, $709")}.
func _init(info: Dictionary) -> void:
	_values.assign(info["values"])
	_from = String(info.get("from", ""))
	_to = info["to"]
	_sold = String(info.get("sold", ""))
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size.y = Palette.px(HELD_HEIGHT if _sold.is_empty() else SOLD_HEIGHT)
	accessibility_name = TextFormat.line("From %s to %s now") % [_from, _to] if _sold.is_empty() \
			else TextFormat.line("%s. Now %s") % [_sold, _to]


func _draw() -> void:
	if _values.size() < 2:
		return
	if _sold.is_empty():
		_draw_held()
	else:
		_draw_sold()


func _draw_held() -> void:
	var margin := maxf(Palette.px(EDGE), maxf(_width(_from), _width(_to)) + Palette.px(12))
	var points := _points(Rect2(margin, Palette.px(6), size.x - margin * 2.0,
			size.y - Palette.px(12)))
	var color := PriceLine.color_of(signi(_values[-1] - _values[0]))
	draw_dashed_line(points[0], Vector2(points[-1].x, points[0].y), Palette.muted,
			Palette.px(1.4), Palette.px(4))
	draw_polyline(points, color, Palette.px(2.6), true)
	for point in points:
		draw_circle(point, Palette.px(3.2), color, true, -1.0, true)
	_text(_from, points[0].x - Palette.px(9) - _width(_from), points[0].y, Palette.ink)
	_text(_to, points[-1].x + Palette.px(9), points[-1].y, color)


func _draw_sold() -> void:
	var margin: float = Palette.px(EDGE)
	var above := _values[-1] > _values[-2]
	var right: float = margin if above else _width(_to) + Palette.px(14)
	var points := _points(Rect2(Palette.px(10), Palette.px(24), size.x - Palette.px(10) - right,
			size.y - Palette.px(32)))
	var sale := points[-2]
	if points.size() > 2:
		draw_polyline(points.slice(0, -1), Palette.accent_text, Palette.px(2.6), true)
	draw_dashed_line(sale, points[-1], Palette.muted, Palette.px(2.4), Palette.px(5))
	for point in points.slice(0, -2):
		draw_circle(point, Palette.px(3.2), Palette.accent_text, true, -1.0, true)
	draw_circle(sale, Palette.px(6), Palette.surface, true, -1.0, true)
	draw_circle(sale, Palette.px(6), Palette.accent_text, false, Palette.px(3), true)
	draw_circle(points[-1], Palette.px(4), Palette.surface, true, -1.0, true)
	draw_circle(points[-1], Palette.px(4), Palette.muted, false, Palette.px(2), true)
	# The sale's text ends at its ring when the line goes up from there, so they don't meet.
	var wide := _width(_sold)
	var at := sale.x + Palette.px(6) - wide if above else sale.x - wide / 2.0
	_text(_sold, clampf(at, 0.0, size.x - wide), sale.y - Palette.px(17), Palette.accent_text)
	if above:
		_text(_to, minf(points[-1].x - _width(_to) / 2.0, size.x - _width(_to)),
				points[-1].y - Palette.px(14), Palette.ink)
	else:
		_text(_to, points[-1].x + Palette.px(10), points[-1].y, Palette.ink)


func _points(room: Rect2) -> PackedVector2Array:
	var low: int = _values.min()
	var span := maxi(int(_values.max()) - low, 1)
	var out := PackedVector2Array()
	for i in _values.size():
		out.append(room.position + room.size * Vector2(float(i) / (_values.size() - 1),
				1.0 - float(_values[i] - low) / span))
	return out


func _width(text: String) -> float:
	return get_theme_font("font", &"StatLabel").get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT,
			-1, get_theme_font_size("font_size", &"StatLabel")).x


# Vertically centred on y, inside the chart.
func _text(text: String, x: float, y: float, color: Color) -> void:
	var font := get_theme_font("font", &"StatLabel")
	var font_size := get_theme_font_size("font_size", &"StatLabel")
	var base := y + (font.get_ascent(font_size) - font.get_descent(font_size)) / 2.0
	draw_string(font, Vector2(x, clampf(base, font.get_ascent(font_size),
			size.y - font.get_descent(font_size))), text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)
