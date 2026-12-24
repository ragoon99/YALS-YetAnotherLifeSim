class_name GuessBar
extends Control
## Where a price lies against what I think a piece is worth: a line with my guess marked on it,
## the price above it, the amount I'm choosing and the least I'd take.

const HEIGHT := 26
const TRACK_TOP := 12
const TRACK := 8
const MARK := Vector2(14, 16)
const SLIDE_SECONDS := 0.3

var _from := 0.0
var _to := 1.0
var _low := 0.0
var _high := 0.0
var _floor := 0.0
var _at := 0.0
var _trying := 0  # 0 = no amount being chosen
var _tween: Tween


## room: Auction.room_view().
func _init(room: Dictionary) -> void:
	name = "GuessBar"
	custom_minimum_size.y = Palette.px(HEIGHT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_low = room["low"]
	_high = room["high"]
	_floor = room["floor"]
	_from = float(room["start"]) * 0.8
	_to = maxf(_high * 1.35, _floor * 1.1)
	_at = room["start"]


func set_price(price: int, at_once: bool) -> void:
	if _tween != null:
		_tween.kill()
	if at_once or Settings.reduce_motion or not is_inside_tree():
		_slide(price)
		return
	_tween = create_tween()
	_tween.tween_method(_slide, _at, float(price), SLIDE_SECONDS).set_ease(Tween.EASE_OUT)


func set_trying(amount: int) -> void:
	_trying = amount
	queue_redraw()


func _slide(price: float) -> void:
	_at = price
	queue_redraw()


func _draw() -> void:
	var height := float(Palette.px(TRACK))
	var top := float(Palette.px(TRACK_TOP))
	_line(0.0, size.x, top, height, Palette.line)
	# An appraised piece has one price: a short piece of line still shows it.
	var from := _x(_low)
	_line(from, maxf(_x(_high) - from, height), top, height, Palette.accent_text.lerp(Palette.bg, 0.5))
	if _floor > 0.0:
		draw_rect(Rect2(_x(_floor) - Palette.px(1), Palette.px(6), Palette.px(2), Palette.px(20)),
				Palette.negative)
	if _trying > 0:
		_mark(_x(_trying), Palette.accent_text, false)
	_mark(_x(_at), Palette.ink, true)


func _x(price: float) -> float:
	return clampf(inverse_lerp(_from, _to, price), 0.0, 1.0) * size.x


func _line(from: float, width: float, top: float, height: float, color: Color) -> void:
	var box := StyleBoxFlat.new()
	box.bg_color = color
	box.set_corner_radius_all(int(height / 2.0))
	draw_style_box(box, Rect2(from, top, width, height))


func _mark(x: float, color: Color, filled: bool) -> void:
	var w := MARK.x * Palette.SCALE / 2.0
	var h := MARK.y * Palette.SCALE
	var y := float(Palette.px(1))
	var shape := PackedVector2Array([Vector2(x - w, y), Vector2(x + w, y), Vector2(x + w, y + h * 0.56),
			Vector2(x, y + h), Vector2(x - w, y + h * 0.56)])
	draw_colored_polygon(shape, color if filled else Palette.bg)
	shape.append(shape[0])
	draw_polyline(shape, color, Palette.px(2), true)
