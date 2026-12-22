class_name Celebration
extends Control
## The purchase result's picture: the thing pops in, then a flash ring and confetti burst
## out of it as it lands, with rays turning behind. Plays once. With reduce motion on it
## shows the finished picture: the thing and the confetti where it landed, no rays or ring.

const HEIGHT := 200
const ICON := 84
const POP_SECONDS := 0.62  # the thing lands; the burst starts
const BURST_SECONDS := 0.3
const FALL_SECONDS := 1.4
const RING_SECONDS := 0.45
const RAYS_SECONDS := 1.1
const PIECES := 16
const SPREAD := 78.0
const FALL := 34.0
const COLORS: Array[Color] = [
	Color("#E2A33B"), Color("#4C7EC4"), Color("#C9363E"), Color("#3E8E5A"), Color("#B06AC9"),
]

var _art: TextureRect
var _t := 0.0  # seconds since the start
var _done := false
var _pieces: Array[Dictionary] = []


## icon: an art icon name, as in Icons.BUY.
func _init(icon: String) -> void:
	name = "Celebration"
	custom_minimum_size.y = Palette.px(HEIGHT)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true
	_art = Icons.art_rect(icon, ICON)
	_art.name = "Thing"
	add_child(_art)
	for k in PIECES:
		var angle := TAU * k / PIECES + 0.2 * (k % 2)
		var distance := (SPREAD + 22.0 * (k % 3)) * Palette.px(1)
		_pieces.append({
			"to": Vector2(cos(angle), sin(angle) * 0.8) * distance,
			"size": Vector2(7, 12) if k % 2 == 0 else Vector2(6, 9),
			"turn": (k * 47 % 360) * PI / 180.0,
			"color": COLORS[k % COLORS.size()],
		})


func _ready() -> void:
	resized.connect(_place_art)
	_place_art()
	if Settings.reduce_motion:
		_t = POP_SECONDS + BURST_SECONDS
		_done = true
		queue_redraw()
		return
	var total := POP_SECONDS + BURST_SECONDS + FALL_SECONDS
	var tween := create_tween()
	tween.tween_method(_step, 0.0, total, total)
	tween.finished.connect(func() -> void: _done = true)


## True once it has played (or straight away with reduce motion on).
func is_done() -> bool:
	return _done


func _step(seconds: float) -> void:
	_t = seconds
	_place_art()
	queue_redraw()


# Pops from small to a little too big, then settles, rising from below.
func _place_art() -> void:
	var p := clampf(_t / POP_SECONDS, 0.0, 1.0)
	var scale_now := 1.0
	if p < 0.7:
		scale_now = lerpf(0.3, 1.15, ease(p / 0.7, 0.4))
	elif p < 1.0:
		scale_now = lerpf(1.15, 1.0, (p - 0.7) / 0.3)
	var side := float(Palette.px(ICON))
	_art.pivot_offset = Vector2.ONE * side / 2.0
	_art.scale = Vector2.ONE * scale_now
	_art.modulate.a = clampf(p * 3.0, 0.0, 1.0)
	_art.position = size / 2.0 - Vector2.ONE * side / 2.0 + Vector2(0, (1.0 - p) * Palette.px(30))


func _draw() -> void:
	var center := size / 2.0
	var px := float(Palette.px(1))
	var since := _t - POP_SECONDS
	if since < 0.0:
		return
	if not Settings.reduce_motion:
		# Rays: grow out and fade.
		var r := clampf(since / RAYS_SECONDS, 0.0, 1.0)
		if r < 1.0:
			var alpha := sin(r * PI) * 0.6
			for k in 8:
				var dir := Vector2.from_angle(TAU * k / 8 + r * 0.4)
				draw_line(center + dir * (50.0 * px), center + dir * ((58.0 + 16.0 * r) * px),
						Color(COLORS[0], alpha), 3.0 * px, true)
		# The flash ring.
		var f := clampf(since / RING_SECONDS, 0.0, 1.0)
		if f < 1.0:
			draw_arc(center, lerpf(20.0, 52.0, ease(f, 0.4)) * px, 0.0, TAU, 48,
					Color(COLORS[0], 0.7 * (1.0 - f)), (6.0 - 4.0 * f) * px, true)
	# Confetti: out fast, then drifts down and fades.
	var out := ease(clampf(since / BURST_SECONDS, 0.0, 1.0), 0.3)
	var fall := clampf((since - BURST_SECONDS) / FALL_SECONDS, 0.0, 1.0)
	var alpha := 1.0 if Settings.reduce_motion else 1.0 - ease(fall, 2.0)
	if alpha <= 0.0:
		return
	for piece in _pieces:
		var at: Vector2 = center + (piece["to"] as Vector2) * out + Vector2(0, FALL * fall * px)
		var turn := float(piece["turn"]) * (0.5 + out + fall)
		draw_set_transform(at, turn)
		var box := Vector2(piece["size"]) * px
		draw_rect(Rect2(-box / 2.0, box), Color(piece["color"] as Color, alpha))
	draw_set_transform(Vector2.ZERO)
