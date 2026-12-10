class_name EscapeScreen
extends PanelContainer
## Plays a yard from Minigames.setup() (kind "escape"): tap a tile next to you to move, or
## wait. Guards ("G" plus facing) see the "!" tiles; "g" marks where they go next when
## Perception allows. Emits finished({"moves": Array[Vector2i]}) after the night ends.

signal finished(result: Dictionary)

const TILE_SIZE := 120
const TILE_FONT_SIZE := 26
const FACING := {Vector2i.UP: "^", Vector2i.DOWN: "v", Vector2i.LEFT: "<", Vector2i.RIGHT: ">"}
const COLOR_SEEN := Color(1.0, 0.55, 0.55)
const COLOR_PREVIEW := Color(1.0, 0.85, 0.6)
const COLOR_GAP := Color(0.6, 1.0, 0.6)
const COLOR_WALL := Color(0.45, 0.45, 0.45)

var _yard: Dictionary = {}
var _moves: Array[Vector2i] = []
var _pos := Vector2i.ZERO
var _turn := 0
var _over := false

@onready var _title: Label = %Title
@onready var _help: Label = %Help
@onready var _moves_left: Label = %MovesLeft
@onready var _grid: GridContainer = %Grid
@onready var _status: Label = %Status
@onready var _wait: Button = %WaitButton
@onready var _done: Button = %DoneButton


func _ready() -> void:
	_wait.pressed.connect(move.bind(Vector2i.ZERO))
	_done.pressed.connect(func() -> void: finished.emit({"moves": _moves.duplicate()}))


## data: from Minigames.setup() with kind "escape". Call after adding to the tree.
func setup(data: Dictionary) -> void:
	_yard = data
	_title.text = data.get("title", "")
	_help.text = TextFormat.line(
			"Reach the EXIT before dawn. Guards see the ! tiles. Tap a tile next to me to move.")
	_moves.clear()
	_pos = data["start"]
	_turn = 0
	_over = false
	_grid.columns = EscapeGrid.SIZE
	for child in _grid.get_children():
		_grid.remove_child(child)
		child.queue_free()
	for y in EscapeGrid.SIZE:
		for x in EscapeGrid.SIZE:
			var tile := Button.new()
			tile.name = "Tile%d_%d" % [x, y]
			tile.custom_minimum_size = Vector2(TILE_SIZE, TILE_SIZE)
			tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			tile.add_theme_font_size_override("font_size", TILE_FONT_SIZE)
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
	_done.visible = true


func _draw() -> void:
	var left := int(_yard["moves"]) - _turn
	_moves_left.text = TextFormat.line("Moves before dawn: %d") % left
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
			var color := Color.WHITE
			if at == _yard["gap"]:
				text = TextFormat.line("EXIT")
				color = COLOR_GAP
			elif y == 0 or at in walls:
				text = "##"
				color = COLOR_WALL
			elif seen.has(at):
				text = "!"
				color = COLOR_SEEN
			elif preview.has(at):
				text = "g"
				color = COLOR_PREVIEW
			for g: Dictionary in guards:
				if EscapeGrid.guard_at(g, _turn) == at:
					text = "G" + String(FACING.get(EscapeGrid.facing(g, _turn), ""))
			if at == _pos:
				text = TextFormat.line("YOU")
			tile.text = text
			tile.self_modulate = color
			tile.disabled = _over
