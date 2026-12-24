class_name AuctionRoom
extends Panel
## The auction room: Mr Klonk at his desk, the piece on its stand and everybody who wants it in
## front, with the paddle of whoever leads up in the air.

const WIDTH := 372
const HEIGHT := 326
const ROUND := 14
const VALANCE := 24
const NARROW := 0.76  # and after that it all gets smaller, down to this share
const LOW := 250  # on a small screen the top of the room is cut off down to this
const SEATS_HEIGHT := 124
const SIDE := 4
const PERSON := 86
const PIECE := 100
const PADDLE := Vector2(34, 74)
const DOWN := 130.0  # a resting paddle, out of sight
const SUNK := 14.0  # somebody who is out
const FADED := 0.42
const MOVE_SECONDS := 0.3
const HAMMER_SECONDS := 0.12
const RAISED := 24.0  # degrees, while he counts
const STRUCK := -38.0

var _stage := Control.new()
var _valance: TextureRect
var _hammer: TextureRect
var _people := {}  # id -> TextureRect
var _paddles := {}  # id -> TextureRect
var _tween: Tween


## who: ids from left to right, Auction.ME included when I'm bidding.
func _init(piece_id: String, who: Array[String], me: LifeCharacter) -> void:
	name = "Room"
	clip_children = CanvasItem.CLIP_CHILDREN_ONLY  # rounds the picture's corners
	var shape := StyleBoxFlat.new()
	shape.bg_color = Color.WHITE
	shape.set_corner_radius_all(Palette.px(ROUND))
	add_theme_stylebox_override("panel", shape)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size.y = Palette.px(LOW)
	_stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_stage)
	_put(_stage, Icons.art("auction/room"), Vector2.ZERO, Vector2(WIDTH, HEIGHT))
	_put(_stage, Icons.art("auction/klonk"), Vector2(50, 82), Vector2(78, 78))
	_put(_stage, Icons.art("auction/desk"), Vector2(46, 152), Vector2(86, 76))
	_hammer = _put(_stage, Icons.art("auction/hammer"), Vector2(104, 112), Vector2(40, 40))
	_hammer.pivot_offset = _hammer.size * 0.9
	_put(_stage, Icons.art("valuables/" + piece_id), Vector2(172, 59), Vector2.ONE * PIECE)
	_valance = _put(self, Icons.art("auction/valance"), Vector2.ZERO, Vector2(WIDTH, VALANCE))
	var seat := float(WIDTH - 2 * SIDE) / who.size()
	for i in who.size():
		var id := who[i]
		var box := Control.new()
		box.clip_contents = true
		box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.position = Vector2(SIDE + seat * i, HEIGHT - SEATS_HEIGHT) * Palette.SCALE
		box.size = Vector2(seat, SEATS_HEIGHT) * Palette.SCALE
		_stage.add_child(box)
		_paddles[id] = _put(box, Icons.art("auction/paddle"), Vector2(seat / 2.0 + 10, DOWN), PADDLE)
		_people[id] = _put(box, Portrait.bust(me, true) if id == Auction.ME
				else Icons.art("auction/" + id), Vector2((seat - PERSON) / 2.0, SEATS_HEIGHT - PERSON),
				Vector2.ONE * PERSON)


func _ready() -> void:
	resized.connect(_place)
	_place()


## The size for up to this much height, on a page this wide.
static func size_for(space: float, page_width: float) -> Vector2:
	var low := page_width * LOW / WIDTH
	var width := page_width * clampf(space / low, NARROW, 1.0)
	return Vector2(width, clampf(space, width * LOW / WIDTH, width * HEIGHT / WIDTH)).floor()


## step: see Auction.
func show_step(step: Dictionary, at_once: bool) -> void:
	if _tween != null:
		_tween.kill()
	at_once = at_once or Settings.reduce_motion or not is_inside_tree()
	if not at_once:
		_tween = create_tween().set_parallel()
	var call := int(step["call"])
	var turn := STRUCK if call == Auction.HAMMER else RAISED if call > 0 else 0.0
	_move(_hammer, "rotation_degrees", turn, HAMMER_SECONDS)
	for id: String in _people:
		var out: bool = id in step["out"]
		var person: TextureRect = _people[id]
		_move(person, "position:y", (SEATS_HEIGHT - PERSON + (SUNK if out else 0.0)) * Palette.SCALE,
				MOVE_SECONDS)
		_move(person, "modulate:a", FADED if out else 1.0, MOVE_SECONDS)
		_move(_paddles[id], "position:y", (2.0 if step["leader"] == id else DOWN) * Palette.SCALE,
				MOVE_SECONDS)


func _move(node: Control, what: NodePath, to: float, seconds: float) -> void:
	if _tween == null or not _tween.is_valid():
		node.set_indexed(what, to)
	else:
		_tween.tween_property(node, what, to, seconds).set_trans(Tween.TRANS_BACK
				if what == ^"position:y" else Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


# The floor stays at the bottom.
func _place() -> void:
	_stage.scale = Vector2.ONE * size.x / Palette.px(WIDTH)
	_stage.position.y = size.y - Palette.px(HEIGHT) * _stage.scale.y
	_valance.scale = _stage.scale


func _put(parent: Control, texture: Texture2D, at: Vector2, design_size: Vector2) -> TextureRect:
	var image := TextureRect.new()
	image.texture = texture
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	image.position = at * Palette.SCALE
	image.size = design_size * Palette.SCALE
	parent.add_child(image)
	return image
