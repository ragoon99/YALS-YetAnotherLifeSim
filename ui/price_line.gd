class_name PriceLine
extends Control
## A line through yearly values: a small one beside a price, or a chart with a dot, a value and
## an age at every year. The last piece can draw itself (see draw_last()).

const SPARK := Vector2(54, 24)
const DRAW_SECONDS := 1.1
const DRAW_DELAY := 0.25
# Design px: how far a value under its dot is from it, and how far it moves aside on a slope.
const BELOW := 20
const ASIDE := 12

## Values above the dots (none while empty) and ages under them.
var _values: Array[int] = []
var _marks: Array[String] = []
var _ages: Array[int] = []
var _color := Palette.ink
var _last_color := Palette.ink
var _pad := Rect2()  # design px kept free: left, top, right, bottom
## The least the line spans from bottom to top, as a share of its highest value: with some,
## small moves look small.
var least_span := 0.0
var _share := 1.0  # how much of the last piece is drawn
var _both_sides := false  # see label_free_sides()


## Beside a price: just the line, coloured by this year's change.
static func spark(values: Array[int], trend: int) -> PriceLine:
	var line := PriceLine.new()
	line._values = values
	line._color = color_of(trend)
	line._last_color = line._color
	line._pad = Rect2(2, 3, 4, 3)
	line.custom_minimum_size = SPARK * Palette.SCALE
	line.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return line


## A chart across the sheet. marks: text above each dot, "" for none.
static func chart(values: Array[int], ages: Array[int], marks: Array[String], color: Color,
		last_color: Color, design_height: int) -> PriceLine:
	var line := PriceLine.new()
	line._values = values
	line._ages = ages
	line._marks = marks
	line._color = color
	line._last_color = last_color
	line._pad = Rect2(26, 26, 26, 28)
	line.custom_minimum_size.y = Palette.px(design_height)
	return line


static func color_of(trend: int) -> Color:
	return Palette.positive if trend > 0 else Palette.negative if trend < 0 else Palette.muted


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## Values go above or below their dot, wherever the line isn't, all in ink but the last.
func label_free_sides() -> void:
	_both_sides = true
	_pad = Rect2(26, 28, 26, 54)


## The new year's piece draws itself, then its value shows.
func draw_last() -> void:
	if Settings.reduce_motion:
		return
	_set_share(0.0)
	create_tween().tween_method(_set_share, 0.0, 1.0, DRAW_SECONDS).set_delay(DRAW_DELAY) \
			.set_trans(Tween.TRANS_SINE)


func _set_share(share: float) -> void:
	_share = share
	queue_redraw()


func _draw() -> void:
	if _values.is_empty():
		return
	var points := _points()
	var is_chart := not _ages.is_empty()
	var width := Palette.px(2.4 if is_chart else 2.0)
	var before := points.slice(0, -1)
	var end := points[-1]
	if not before.is_empty():  # a company in its first year is just a dot
		end = before[-1].lerp(points[-1], _share)
		draw_line(before[-1], end, _last_color, width, true)
	if before.size() > 1:
		draw_polyline(before, _color, width, true)
	if not is_chart:
		draw_circle(end, Palette.px(2.6), _last_color, true, -1.0, true)
		return
	for i in points.size():
		var is_last := i == points.size() - 1
		_text(TextFormat.line("Age %d") % _ages[i], Vector2(points[i].x, size.y - Palette.px(4)),
				&"Caption", Palette.muted)
		if is_last and _share < 1.0:
			continue
		var color := _last_color if is_last else _color
		draw_circle(points[i], Palette.px(4.5 if is_last else 3.5), color, true, -1.0, true)
		if _marks[i].is_empty():
			continue
		if _both_sides:
			_text(_marks[i], _free_side(points, i), &"StatLabel", color if is_last else Palette.ink)
		else:
			_text(_marks[i], Vector2(points[i].x, _mark_y(points, i)), &"StatLabel",
					Palette.ink if _color == _last_color else color)


func _points() -> PackedVector2Array:
	var low: int = _values.min()
	var real := maxf(int(_values.max()) - low, 1.0)
	var span := maxf(real, int(_values.max()) * least_span)
	var below := (span - real) / 2.0
	var room := Rect2(_pad.position * Palette.SCALE,
			size - (_pad.position + _pad.size) * Palette.SCALE)
	var out := PackedVector2Array()
	var steps := _values.size() - 1
	for i in _values.size():
		var along := float(i) / steps if steps > 0 else 1.0
		var up := (_values[i] - low + below) / span if steps > 0 else 0.5
		out.append(room.position + room.size * Vector2(along, 1.0 - up))
	return out


# Centred on a point, but never past the sides.
func _text(text: String, at: Vector2, style: StringName, color: Color) -> void:
	var font := get_theme_font("font", style)
	var font_size := get_theme_font_size("font_size", style)
	at.x = _text_span(text, at.x, style).x
	draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)


# Where a text centred on x starts and ends.
func _text_span(text: String, x: float, style: StringName) -> Vector2:
	var width := get_theme_font("font", style).get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1,
			get_theme_font_size("font_size", style)).x
	var from := clampf(x - width / 2.0, 0.0, maxf(size.x - width, 0.0))
	return Vector2(from, from + width)


# The bottom of a value: above its dot, or higher where the line would run through it.
func _mark_y(points: PackedVector2Array, index: int) -> float:
	var at := points[index]
	var span := _text_span(_marks[index], at.x, &"StatLabel")
	var y := at.y - Palette.px(10)
	for side: int in [-1, 1]:
		if index + side < 0 or index + side >= points.size():
			continue
		var next := points[index + side]
		var edge := clampf(span.x if side < 0 else span.y, minf(at.x, next.x), maxf(at.x, next.x))
		y = minf(y, lerpf(at.y, next.y, (edge - at.x) / (next.x - at.x)) - Palette.px(4))
	return y


# Under a dot that's lower than its neighbours, over the others; on a slope also a bit aside.
func _free_side(points: PackedVector2Array, index: int) -> Vector2:
	var at := points[index]
	var before := points[maxi(index - 1, 0)].y
	var after := points[mini(index + 1, points.size() - 1)].y
	var beside := before if index == points.size() - 1 else after if index == 0 \
			else (before + after) / 2.0
	var is_below := beside < at.y
	if (before - at.y) * (after - at.y) < 0.0:
		at.x += Palette.px(ASIDE) * (1.0 if (after < before) == is_below else -1.0)
	at.y += Palette.px(BELOW) if is_below else -Palette.px(10)
	return at
