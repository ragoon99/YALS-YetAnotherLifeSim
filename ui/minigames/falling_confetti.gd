class_name FallingConfetti
extends Control
## Confetti that bursts out of one spot and lands on the empty floor below a card, where it stays.
## With reduce motion on it lies there from the start.

const PIECES := 26
const BURST_SECONDS := 0.55
const FALL_SECONDS := 1.45
const REACH := 60.0
const FLOOR_HEIGHT := 110.0

var _t := 1.0  # share of the whole flight
var _from := Vector2.ZERO
var _floor := Vector2.ZERO  # its top and bottom


func _init() -> void:
	name = "Confetti"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	hide()


## from: the spot; the empty floor is between floor_top and floor_bottom.
func burst(from: Vector2, floor_top: float, floor_bottom: float) -> void:
	_from = from
	_floor = Vector2(floor_top, floor_bottom)
	show()
	if Settings.reduce_motion:
		queue_redraw()
		return
	_step(0.0)
	create_tween().tween_method(_step, 0.0, 1.0, BURST_SECONDS + FALL_SECONDS).set_delay(0.45)


func _step(share: float) -> void:
	_t = share
	queue_redraw()


func _draw() -> void:
	if _t <= 0.0:
		return
	var px := Palette.SCALE
	var seconds := _t * (BURST_SECONDS + FALL_SECONDS)
	var out := ease(clampf(seconds / BURST_SECONDS, 0.0, 1.0), 0.3)
	var fall := ease(clampf((seconds - BURST_SECONDS) / FALL_SECONDS, 0.0, 1.0), 1.8)
	for k in PIECES:
		var far := (REACH + 26.0 * (k % 3)) * px
		var angle := TAU * k / PIECES
		var top := _from + Vector2(cos(angle), sin(angle) * 0.8) * far * out
		# Spread out without lines or clumps: the golden ratio across, a hash down.
		var land := Vector2(
				fmod(k * 0.618034, 1.0) * (size.x - 28.0 * px) + 14.0 * px,
				_floor.x + fmod(absf(sin(k * 78.233 + 1.0) * 437.58), 1.0)
				* minf(FLOOR_HEIGHT * px, _floor.y - _floor.x - 12.0 * px))
		var box := (Vector2(6, 9) if k % 2 == 1 else Vector2(7, 12)) * px
		draw_set_transform(top.lerp(land, fall), deg_to_rad(180.0 + k * 47 % 360) * fall)
		draw_rect(Rect2(-box / 2.0, box), Celebration.COLORS[k % Celebration.COLORS.size()])
	draw_set_transform(Vector2.ZERO)
