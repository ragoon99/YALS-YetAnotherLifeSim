class_name PenMark
extends Control
## A mark drawn by hand on paper, stretched over the control: a tick, a cross, a ring round
## something or a line through it. write() draws it stroke by stroke.

const TICK := "tick"
const CROSS := "cross"
const RING := "ring"
const LINE := "line"
const SECONDS := 0.38
## Shape -> [size it was drawn in, strokes]; a stroke is its start and then cubic curves
## (two handles and an end).
const SHAPES := {
	TICK: [Vector2(44, 44), [[
		Vector2(9, 24), Vector2(13, 27), Vector2(15, 30), Vector2(18, 35),
		Vector2(22, 22), Vector2(29, 12), Vector2(40, 4),
	]]],
	CROSS: [Vector2(44, 44), [
		[Vector2(10, 11), Vector2(17, 18), Vector2(24, 25), Vector2(33, 34)],
		[Vector2(34, 9), Vector2(26, 17), Vector2(18, 25), Vector2(9, 35)],
	]],
	RING: [Vector2(100, 74), [[
		Vector2(62, 5), Vector2(30, 1), Vector2(5, 14), Vector2(4, 37),
		Vector2(3, 59), Vector2(26, 70), Vector2(52, 69),
		Vector2(79, 68), Vector2(97, 55), Vector2(96, 34),
		Vector2(95, 14), Vector2(72, 4), Vector2(40, 9),
	]]],
	LINE: [Vector2(100, 10), [[
		Vector2(0, 6), Vector2(20, 2), Vector2(34, 8), Vector2(52, 4),
		Vector2(70, 0), Vector2(84, 7), Vector2(100, 3),
	]]],
}
const STEPS := 12

var _color: Color
var _width: float
var _strokes: Array[PackedVector2Array] = []
var _box := Vector2.ONE
var _drawn := 1.0  # share of the whole mark


## design_width: how thick the pen is, in design px.
func _init(shape: String, color: Color, design_width: float) -> void:
	name = "PenMark"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_color = color
	_width = design_width * Palette.SCALE
	var data: Array = SHAPES[shape]
	_box = data[0]
	var strokes: Array = data[1]
	for stroke: Array in strokes:
		_strokes.append(_flatten(stroke))


## Draws the mark by hand, or shows it straight away with reduce motion on.
func write(delay := 0.0) -> void:
	if Settings.reduce_motion or not is_inside_tree():
		return
	_step(0.0)
	var tween := create_tween().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	tween.tween_method(_step, 0.0, 1.0, SECONDS).set_delay(delay)


func _step(share: float) -> void:
	_drawn = share
	queue_redraw()


func _draw() -> void:
	var fit := size / _box
	var left := _drawn * _strokes.size()
	for stroke in _strokes:
		var share := clampf(left, 0.0, 1.0)
		left -= 1.0
		var count := ceili(share * (stroke.size() - 1)) + 1
		if share <= 0.0 or count < 2:
			return
		var points := PackedVector2Array()
		for i in count:
			points.append(stroke[i] * fit)
		draw_polyline(points, _color, _width, true)
		for end: Vector2 in [points[0], points[-1]]:
			draw_circle(end, _width / 2.0, _color, true, -1.0, true)


static func _flatten(stroke: Array) -> PackedVector2Array:
	var out := PackedVector2Array([stroke[0]])
	for i in range(1, stroke.size(), 3):
		var from := out[-1]
		for step in STEPS:
			out.append(from.bezier_interpolate(stroke[i], stroke[i + 1], stroke[i + 2],
					(step + 1.0) / STEPS))
	return out
