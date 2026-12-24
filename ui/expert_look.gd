class_name ExpertLook
extends VBoxContainer
## A magnifying glass goes over a piece, my guess narrows down to what it's worth, then the
## answer appears. Without a guess to narrow down there is no bar.

const NO_BAR := -1.0
const PICTURE := 140
const GLASS := 70
const BAR := 8
const BAND := 0.06  # how wide the answer is on the bar
const LOOK_SECONDS := 1.5
const NARROW_SECONDS := 0.9
const SHOW_SECONDS := 0.25

var _picture: TextureRect
var _glass: TextureRect
var _stage: Control
var _bar: Control  # null without one
var _size := PICTURE
var _at := 0.5  # where on the bar the worth is
var _look := 1.0
var _narrow := 1.0
var _answer: Array[Control] = []


## at: where the worth lies between the two ends of my guess, 0–1, or NO_BAR. answer: kept unseen until the
## expert is done.
func _init(id: String, at: float, answer: Array[Control], picture := PICTURE) -> void:
	name = "ExpertLook"
	add_theme_constant_override("separation", Palette.px(10))
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_answer = answer
	_size = picture
	_at = clampf(at, BAND / 2.0, 1.0 - BAND / 2.0)
	_stage = Control.new()
	_stage.custom_minimum_size.y = Palette.px(_size)
	_stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_picture = Icons.valuable(id, _size)
	_glass = Icons.valuable("glass", GLASS)
	for part: TextureRect in [_picture, _glass]:
		part.size = part.custom_minimum_size
		_stage.add_child(part)
	add_child(_stage)
	if at < 0.0:
		return
	_bar = Control.new()
	_bar.custom_minimum_size.y = Palette.px(BAR)
	_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bar.draw.connect(_draw_bar)
	add_child(_bar)


func _ready() -> void:
	_stage.resized.connect(_place)
	_place()
	if Settings.reduce_motion:
		return
	_set_look(0.0)
	var tween := create_tween()
	tween.tween_method(_set_look, 0.0, 1.0, LOOK_SECONDS)
	if _bar != null:
		_set_narrow(0.0)
		tween.tween_method(_set_narrow, 0.0, 1.0, NARROW_SECONDS).set_trans(Tween.TRANS_CUBIC)
	tween.tween_method(_show_answer, 0.0, 1.0, SHOW_SECONDS)
	_show_answer(0.0)


func _set_look(share: float) -> void:
	_look = share
	_place()


func _set_narrow(share: float) -> void:
	_narrow = share
	_bar.queue_redraw()


func _show_answer(share: float) -> void:
	for part in _answer:
		part.modulate.a = share


# The glass swings from side to side, less and less, and stops low on the right.
func _place() -> void:
	var middle := _stage.size.x / 2.0
	_picture.position = Vector2(middle - _picture.size.x / 2.0, 0)
	var swing := cos(_look * TAU * 1.5) * (1.0 - _look) * Palette.px(70)
	_glass.position = Vector2(middle + swing, Palette.px(_size - GLASS - 10))


func _draw_bar() -> void:
	var height := _bar.size.y
	var track := StyleBoxFlat.new()
	track.bg_color = Palette.primary_tint
	track.set_corner_radius_all(int(height / 2.0))
	_bar.draw_style_box(track, Rect2(Vector2.ZERO, _bar.size))
	var from := lerpf(0.0, _at - BAND / 2.0, _narrow)
	var to := lerpf(1.0, _at + BAND / 2.0, _narrow)
	var band := track.duplicate() as StyleBoxFlat
	band.bg_color = Palette.primary
	_bar.draw_style_box(band, Rect2(from * _bar.size.x, 0, (to - from) * _bar.size.x, height))
