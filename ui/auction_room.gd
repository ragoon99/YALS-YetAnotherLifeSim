class_name AuctionRoom
extends Panel
## The auction room: Mr Klonk at his desk, the piece on its stand and everybody who wants it in
## front, with the paddle of whoever leads up in the air.

const WIDTH := 372
const HEIGHT := 326
const ROUND := 14
const NARROW := 0.76  # and after that it all gets smaller, down to this share
const LOW := 270  # on a small screen the top of the room is cut off down to this
const SEATS_HEIGHT := 124
const SIDE := 4
## Head and shoulders to the picture's lower edge. My portrait is drawn a little smaller there.
const PERSON := Vector2(100, 114)
const PERSON_TOP := 12.0
const ME := Vector2(104.3, 120.9)
const ME_TOP := 20.7
const KLONK := 1.06
const PIECE := 86
const PADDLE := Vector2(40, 108)
const PADDLE_TOP := 24.0
const PADDLE_SIDE := 54.0  # how far beside its owner, where there is room
const DOWN := 130.0  # a resting paddle, out of sight
const NUMBERS := {"theo": 4, "otto": 1, "quill": 31, "plum": 13, "odile": 7, "phone": 20, Auction.ME: 23}
const NUMBER_SIZE := 16
const SUNK := 14.0  # somebody who is out
const FADED := 0.42
const MOVE_SECONDS := 0.3
const HAMMER_SECONDS := 0.12
## The hammer's turn in degrees: at rest, while he counts and when it falls.
const RESTS := -28.0
const RAISED := -58.0
const STRUCK := 24.0

var _stage := Control.new()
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
	_put(_stage, Icons.art("auction/klonk_seat"), Vector2(58, 58 - 14 * KLONK), PERSON * KLONK)
	_put(_stage, Icons.art("auction/desk"), Vector2(56, 156), Vector2(110, 76))
	var lot := IconSticker.pair("valuables/" + piece_id)
	var lot_size := Vector2.ONE * PIECE * IconSticker.grown()
	var lot_at := Vector2(237, 107) - lot_size / 2.0
	_put(_stage, lot[1], lot_at + Vector2(0, 1.5), lot_size).modulate = StickerRoom.SHADOW
	_put(_stage, lot[0], lot_at, lot_size)
	_hammer = _put(_stage, Icons.art("auction/hammer"), Vector2(152, 108), Vector2(54, 44))
	_hammer.pivot_offset = Vector2(6, 22) * Palette.SCALE
	_hammer.rotation_degrees = RESTS
	var seat := float(WIDTH - 2 * SIDE) / who.size()
	for i in who.size():
		var id := who[i]
		var box := Control.new()
		box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.position = Vector2(SIDE + seat * i, HEIGHT - SEATS_HEIGHT) * Palette.SCALE
		_stage.add_child(box)
		var beside := minf(PADDLE_SIDE, seat * 0.45) * (-1 if i == who.size() - 1 else 1)
		_paddles[id] = _put(box, Icons.art("auction/paddle"),
				Vector2(seat / 2.0 + beside - PADDLE.x / 2.0, DOWN), PADDLE)
		_number(_paddles[id] as TextureRect, NUMBERS[id] as int)
		if id == Auction.ME:
			_people[id] = _put(box, Portrait.texture(me, true, "happy", Portrait.LARGE_RASTER),
					Vector2((seat - ME.x) / 2.0, ME_TOP), ME)
		else:
			_people[id] = _put(box, Icons.art("auction/%s_seat" % id),
					Vector2((seat - PERSON.x) / 2.0, PERSON_TOP), PERSON)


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
	var turn := STRUCK if call == Auction.HAMMER else RAISED if call > 0 else RESTS
	_move(_hammer, "rotation_degrees", turn, HAMMER_SECONDS)
	for id: String in _people:
		var out: bool = id in step["out"]
		var person: TextureRect = _people[id]
		_move(person, "position:y", ((ME_TOP if id == Auction.ME else PERSON_TOP)
				+ (SUNK if out else 0.0)) * Palette.SCALE, MOVE_SECONDS)
		_move(person, "modulate:a", FADED if out else 1.0, MOVE_SECONDS)
		_move(_paddles[id], "position:y", (PADDLE_TOP if step["leader"] == id else DOWN) * Palette.SCALE,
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


func _number(paddle: Control, number: int) -> void:
	var label := Label.new()
	label.text = str(number)
	label.theme_type_variation = &"RowTitle"
	label.add_theme_font_size_override("font_size", Palette.px(NUMBER_SIZE))
	label.add_theme_color_override("font_color", Color("#1F4E9C"))
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.size = Vector2.ONE * PADDLE.x * Palette.SCALE
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	paddle.add_child(label)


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
