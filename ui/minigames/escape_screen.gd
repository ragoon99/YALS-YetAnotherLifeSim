class_name EscapeScreen
extends PanelContainer
## Plays a yard from Minigames.setup() (kind "escape"): tap a tile next to you or use the
## arrow pad to move, or wait. Guards ("G" plus facing) see the "!" tiles; "g" marks where
## they go next when Perception allows. Emits finished({"moves": Array[Vector2i]}) after the
## night ends.

signal finished(result: Dictionary)

## 280 design px grid: 7 tiles with 3 px gaps inside a 3 px frame.
const TILE_SIZE := 67
const FACING := {Vector2i.UP: "^", Vector2i.DOWN: "v", Vector2i.LEFT: "<", Vector2i.RIGHT: ">"}

var _yard: Dictionary = {}
var _moves: Array[Vector2i] = []
var _pos := Vector2i.ZERO
var _turn := 0
var _over := false

@onready var _title: Label = %Title
@onready var _moves_left: Label = %MovesLeft
@onready var _grid: GridContainer = %Grid
@onready var _status: Label = %Status
@onready var _wait: Button = %WaitButton
@onready var _done: Button = %DoneButton


func _ready() -> void:
	_moves_left.add_theme_color_override("font_color", Palette.negative)
	var looks: Array[StringName] = [&"TileYou", &"TileGuard", &"TileSeen", &"TileExit"]
	for i in looks.size():
		var tile := get_theme_stylebox("normal", looks[i]) as StyleBoxFlat
		((%Legend as Control).get_child(i).get_child(0) as ColorRect).color = tile.bg_color
	_wait.pressed.connect(move.bind(Vector2i.ZERO))
	(%UpButton as Button).pressed.connect(move.bind(Vector2i.UP))
	(%DownButton as Button).pressed.connect(move.bind(Vector2i.DOWN))
	(%LeftButton as Button).pressed.connect(move.bind(Vector2i.LEFT))
	(%RightButton as Button).pressed.connect(move.bind(Vector2i.RIGHT))
	_done.pressed.connect(func() -> void: finished.emit({"moves": _moves.duplicate()}))


func _draw() -> void:
	var left := int(_yard["moves"]) - _turn
	_moves_left.text = str(left)
	var seen := EscapeGrid.seen_tiles(_yard, _turn)
	var guards: Array = _yard["guards"]
	var preview := {}
	for step in range(1, int(_yard.get("preview", 0)) + 1):
		for g: Dictionary in guards:
			preview[EscapeGrid.guard_at(g, _turn + step)] = true
	var walls: Array = _yard["walls"]
	for y in EscapeGrid.SIZE:
		for x in EscapeGrid.SIZE:
			var at := Vector2i(x, y)
			var tile := _grid.get_child(y * EscapeGrid.SIZE + x) as Button
			var text := ""
			var look := &"TileFloor"
			if at == _yard["gap"]:
				text = TextFormat.line("EXIT")
				look = &"TileExit"
			elif y == 0 or at in walls:
				look = &"TileWall"
			elif seen.has(at):
				look = &"TileSeen"
			elif preview.has(at):
				text = "g"
				look = &"TilePreview"
			for g: Dictionary in guards:
				if EscapeGrid.guard_at(g, _turn) == at:
					text = "G" + String(FACING.get(EscapeGrid.facing(g, _turn), ""))
					look = &"TileGuard"
			if at == _pos:
				text = TextFormat.line("You")
				look = &"TileYou"
			tile.text = text
			tile.theme_type_variation = look
			tile.disabled = _over


## data: from Minigames.setup() with kind "escape". Call after adding to the tree.
func setup(data: Dictionary) -> void:
	_yard = data
	_title.text = data.get("title", "")
	_status.text = TextFormat.line(
			"Reach the exit before dawn. Guards see the red tiles. Tap a tile next to me to move.")
	_moves.clear()
	_pos = data["start"]
	_turn = 0
	_over = false
	_grid.columns = EscapeGrid.SIZE
	UiKit.clear(_grid)
	for y in EscapeGrid.SIZE:
		for x in EscapeGrid.SIZE:
			var tile := Button.new()
			tile.name = "Tile%d_%d" % [x, y]
			tile.custom_minimum_size = Vector2(TILE_SIZE, TILE_SIZE)
			tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			tile.clip_text = true
			tile.pressed.connect(_on_tile.bind(Vector2i(x, y)))
			_grid.add_child(tile)
	_draw()


## Moves one tile (Vector2i.ZERO waits). Illegal moves are ignored.
func move(dir: Vector2i) -> void:
	if _over or not EscapeGrid.can_move(_yard, _pos, dir):
		return
	_moves.append(dir)
	var result := EscapeGrid.play(_yard, _moves)
	_pos = result["pos"]
	_turn = result["turn"]
	match String(result["outcome"]):
		"escaped":
			_end(TextFormat.line("I'm through the gap!"))
		"caught":
			_end(TextFormat.line("A flashlight hits my face. Caught."))
		"dawn":
			_end(TextFormat.line("The sun comes up. So does the alarm."))
	_draw()


func _on_tile(tile: Vector2i) -> void:
	var dir := tile - _pos
	if dir.length_squared() == 1:
		move(dir)


func _end(text: String) -> void:
	_over = true
	_status.text = text
	_wait.visible = false
	(%Pad as Control).visible = false
	_done.visible = true
