class_name LoadingLetters
extends Control
## Over the menu while the game still loads after a tap: the game's name in four big stickers
## that wiggle one after another, in the middle of the screen. Android shows the same when the
## app starts (tools/android/res/drawable/yals_letters.xml).

## How much of the paper covers the menu, which stays visible underneath.
const VEIL := 0.88
const LETTERS: Array[Texture2D] = [preload("res://assets/start/y.svg"),
		preload("res://assets/start/a.svg"), preload("res://assets/start/l.svg"),
		preload("res://assets/start/s.svg")]
## The drawing's size, and where each letter's middle is on it.
const BOARD := Vector2(107, 40)
const SPOTS: Array[Vector2] = [Vector2(17, 20), Vector2(42, 19), Vector2(66, 20), Vector2(90, 20)]
const LEANS: Array[float] = [-7.0, 5.0, -4.0, 6.0]
## A letter's picture, around its middle, and the point it wiggles around.
const PICTURE := Rect2(-17, -17, 34, 34)
const PIVOT := Vector2(0, 2)
const SECONDS := 1.9
## How much later than the one before each letter starts.
const LATER := 0.28
## When each move of a letter is reached, as a share of SECONDS; then the turn and the size.
const TIMES: Array[float] = [0.0, 0.1, 0.22, 0.32, 0.4, 1.0]
const TURNS: Array[float] = [0.0, -9.0, 6.0, -2.0, 0.0, 0.0]
const SIZES: Array[float] = [1.0, 1.12, 1.06, 1.0, 1.0, 1.0]
## Width of the name: a share of the screen's, up to this many design px.
const SHARE := 0.822
const WIDEST := 338
## The line below: its letters and the gap above it, as shares of the name's width.
const LINE_SIZE := 0.088
const LINE_GAP := 0.034

var _time := 0.0
var _name := Label.new()


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	accessibility_name = TextFormat.line("Opening...")
	_name.text = TextFormat.line("Yet Another Life Sim")
	_name.theme_type_variation = &"KinName"
	_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(_name)


func _ready() -> void:
	SafeArea.fill(self)
	set_process(not Settings.reduce_motion)
	resized.connect(_place_name)
	_place_name()


func _process(delta: float) -> void:
	_time = fmod(_time + delta, SECONDS)
	queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(Palette.bg, VEIL))
	var board := _board()
	var page := Transform2D(0.0, Vector2.ONE * board.size.x / BOARD.x, 0.0, board.position)
	for i in LETTERS.size():
		var time := fposmod(_time - i * LATER, SECONDS) / SECONDS
		var turn := deg_to_rad(_at(TURNS, time))
		draw_set_transform_matrix(page * Transform2D(deg_to_rad(LEANS[i]), SPOTS[i])
				* Transform2D(turn, Vector2.ONE * _at(SIZES, time), 0.0, PIVOT)
				* Transform2D(0.0, -PIVOT))
		draw_texture_rect(LETTERS[i], PICTURE, false)


# Where the four letters go: they and the line below them are in the middle together.
func _board() -> Rect2:
	var wide := minf(size.x * SHARE, Palette.px(WIDEST))
	var tall := wide * BOARD.y / BOARD.x
	var all := tall + wide * LINE_GAP + _name.size.y
	return Rect2((size.x - wide) / 2.0, (size.y - all) / 2.0, wide, tall)


func _place_name() -> void:
	var wide := minf(size.x * SHARE, Palette.px(WIDEST))
	_name.add_theme_font_size_override("font_size", roundi(wide * LINE_SIZE))
	_name.size = Vector2(size.x, 0)
	_name.size = Vector2(size.x, _name.get_minimum_size().y)
	_name.position = Vector2(0, _board().end.y + wide * LINE_GAP)
	queue_redraw()


# Where a move is at a time (0 to 1), easing from one to the next.
func _at(moves: Array[float], time: float) -> float:
	var next := 1
	while time > TIMES[next]:
		next += 1
	return lerpf(moves[next - 1], moves[next], smoothstep(TIMES[next - 1], TIMES[next], time))
