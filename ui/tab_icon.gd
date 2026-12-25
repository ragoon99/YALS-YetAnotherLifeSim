class_name TabIcon
extends Control
## A tab's illustrated icon. While its tab is open it moves a little every few seconds: the
## briefcase swings, the coin drops into the pig, the people nod, the guitar is strummed.

const GRID := 24.0  # the icons' own units
const LOOP_SECONDS := 4.0
const FRAME_SECONDS := 1.0 / 30.0
const POP_SECONDS := 0.35
## Per icon, its layers back to front: [texture, pivot, {"turn"/"x"/"y"/"wide"/"tall"/"alpha":
## [time, value, ...]}]; times are shares of the loop, turns are degrees.
const LAYERS := {
	"work": [["work", Vector2(12, 4), {"turn": [0, 0, 0.06, -11, 0.14, 9, 0.22, -5, 0.32, 0]}]],
	"school": [
		["school_cap", Vector2(12, 12), {"y": [0, 0, 0.1, -3, 0.2, 0.4, 0.28, 0],
				"turn": [0, 0, 0.1, -7, 0.2, 1, 0.28, 0]}],
		["school_tassel", Vector2(20.2, 10.3), {"y": [0, 0, 0.1, -3, 0.2, 0.4, 0.28, 0],
				"turn": [0, 0, 0.1, 22, 0.2, -16, 0.3, 8, 0.42, 0]}],
	],
	"retired": [
		["retired_umbrella", Vector2(12, 21),
				{"turn": [0, 0, 0.12, 7, 0.26, -6, 0.36, 2, 0.44, 0]}],
		["retired_sand", Vector2(12, 21), {}],
	],
	"assets": [
		["assets_coin", Vector2(12, 12), {
				"y": [0, -5, 0.14, 0, 0.24, 5, 0.6, 5, 0.61, -5, 0.72, 0, 1, 0],
				"alpha": [0, 0, 0.06, 1, 0.24, 1, 0.26, 0, 0.61, 0, 0.72, 1, 1, 1]}],
		["assets_pig", Vector2(12, 21), {"wide": [0.22, 1, 0.28, 1.07, 0.35, 0.97, 0.42, 1],
				"tall": [0.22, 1, 0.28, 0.92, 0.35, 1.04, 0.42, 1]}],
	],
	"people": [
		["people_back", Vector2(12, 12), {"x": [0.14, 0, 0.24, -1, 0.34, 0],
				"y": [0.14, 0, 0.24, -1.8, 0.34, 0]}],
		["people_front", Vector2(12, 12), {"x": [0, 0, 0.1, 1, 0.2, 0],
				"y": [0, 0, 0.1, -1.6, 0.2, 0]}],
	],
	"act": [
		["act", Vector2(10, 16), {"turn": [0, 0, 0.05, -8, 0.11, 6, 0.17, -5, 0.24, 3, 0.34, 0]}],
		["act_note", Vector2(12, 12), {"x": [0.04, 2, 0.48, -1], "y": [0.04, 4, 0.48, -3],
				"alpha": [0, 0, 0.04, 0, 0.12, 1, 0.34, 1, 0.48, 0]}],
	],
}

## The LAYERS key.
var icon := "":
	set(value):
		icon = value
		_textures.clear()
		for layer: Array in LAYERS[icon]:
			_textures.append(Icons.art(String(layer[0])))
		queue_redraw()

## Plays the icon's movement; a still icon shows the pose it rests in.
var active := false:
	set(value):
		if active != value:
			_time = 0.0
			_since_frame = 0.0
		active = value
		set_process(active)
		queue_redraw()

var _textures: Array[Texture2D] = []
var _time := 0.0
var _since_frame := 0.0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_process(false)


func _process(delta: float) -> void:
	if Settings.reduce_motion or not is_visible_in_tree():
		return
	_time += delta
	_since_frame += delta
	if _since_frame >= FRAME_SECONDS:
		_since_frame = 0.0
		queue_redraw()


func _draw() -> void:
	var side := minf(size.x, size.y)
	var unit := side / GRID
	var moving := active and not Settings.reduce_motion and _time > 0.0
	var pop := 1.0
	if moving and _time < POP_SECONDS:
		pop = sample([0, 0.8, 0.6, 1.14, 1, 1], _time / POP_SECONDS)
	var base := Transform2D(0.0, Vector2.ONE * unit * pop, 0.0, size / 2.0) \
			* Transform2D(0.0, Vector2(-GRID, -GRID) / 2.0)
	# At rest the note is only there while the guitar plays; everything else shows.
	var at := fmod(_time / LOOP_SECONDS, 1.0) if moving else 1.0
	var layers: Array = LAYERS[icon]
	for i in layers.size():
		var layer: Array = layers[i]
		var pivot: Vector2 = layer[1]
		var moves: Dictionary = layer[2]
		var scale_by := Vector2(_value(moves, "wide", at, 1.0), _value(moves, "tall", at, 1.0))
		var turn := deg_to_rad(_value(moves, "turn", at, 0.0))
		var shift := Vector2(_value(moves, "x", at, 0.0), _value(moves, "y", at, 0.0))
		draw_set_transform_matrix(base * Transform2D(turn, scale_by, 0.0, pivot + shift)
				* Transform2D(0.0, -pivot))
		draw_texture_rect(_textures[i], Rect2(0, 0, GRID, GRID), false,
				Color(1, 1, 1, _value(moves, "alpha", at, 1.0)))


## The eased value at a time of [time, value, time, value, ...]; held before and after.
static func sample(keys: Array, at: float) -> float:
	var last := keys.size() - 2
	if at <= float(keys[0]):
		return keys[1]
	for i in range(2, last + 1, 2):
		if at <= float(keys[i]):
			var share := inverse_lerp(float(keys[i - 2]), float(keys[i]), at)
			return lerpf(float(keys[i - 1]), float(keys[i + 1]), smoothstep(0.0, 1.0, share))
	return keys[last + 1]


static func _value(moves: Dictionary, key: String, at: float, rest: float) -> float:
	return sample(moves[key] as Array, at) if moves.has(key) else rest
