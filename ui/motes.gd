class_name Motes
extends Control
## Specks of light drifting over the paper: gold and rising when I'm happy, blue-grey and
## sinking when I'm not; livelier the healthier I am. Hidden with reduced motion.

const COUNT := 26
const FRAME_SECONDS := 1.0 / 30.0
## Design px the path runs past the page at either end.
const OVERRUN := 40.0
const HAPPY := 55
const UP := Color("#E2A33B")
const DOWN := Color("#8FA3B8")

var _happiness := 70
var _health := 70
var _time := 0.0
var _since_frame := 0.0
var _along := PackedFloat32Array()  # each speck's place on its way down, 0 to 1


func _init() -> void:
	for i in COUNT:
		_along.append(((i * 157 + 40) % 720 + 90) / 920.0)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)


func _process(delta: float) -> void:
	if Settings.reduce_motion or not is_visible_in_tree():
		if _time > 0.0:
			_time = 0.0
			queue_redraw()  # clears the last frame
		return
	_time += delta
	_since_frame += delta
	if _since_frame >= FRAME_SECONDS:
		# Moved step by step, so a new mood changes the speed without a jump.
		var step := _since_frame / (1.7 - _health / 100.0)
		for i in COUNT:
			var share := step / (24.0 + (i * 7) % 14)
			_along[i] = fposmod(_along[i] - share if _is_up() else _along[i] + share, 1.0)
		_since_frame = 0.0
		queue_redraw()


func _draw() -> void:
	if Settings.reduce_motion or _time == 0.0:
		return
	var px := Palette.SCALE
	var color := Color(UP if _is_up() else DOWN, 0.25 + _health * 0.002)
	var path := size.y / px + OVERRUN * 2.0
	for i in COUNT:
		var y := -OVERRUN + path * _along[i]
		var sway := 2.0 * sin(_time * PI / (3.0 + i % 4) + i)
		var x := fmod(i * 89.0 + 17.0, 370.0) / 390.0 * size.x / px + 6.0 + sway
		draw_circle(Vector2(x, y) * px, (3.0 + (i * 3) % 4) * 0.42 * px, color, true, -1.0, true)


func set_mood(happiness: int, health: int) -> void:
	_happiness = happiness
	_health = health


func _is_up() -> bool:
	return _happiness >= HAPPY
