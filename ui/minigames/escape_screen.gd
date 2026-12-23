class_name EscapeScreen
extends PanelContainer
## Plays a yard from Minigames.setup() (kind "escape"): tap a tile next to you or use the
## arrow pad to move, or wait. Guards ("G" plus facing) see the "!" tiles; "g" marks where
## they go next when Perception allows. Emits finished({"moves": Array[Vector2i]}) after the
## night ends.

signal finished(result: Dictionary)

## Tiles fill the width, but shrink (down to this) so the arrow pad stays on screen.
const MIN_TILE := 60.0
const SWATCH_RADIUS := 3
const FACING := {Vector2i.UP: "↑", Vector2i.DOWN: "↓", Vector2i.LEFT: "←", Vector2i.RIGHT: "→"}

var _yard: Dictionary = {}
var _moves: Array[Vector2i] = []
var _pos := Vector2i.ZERO
var _turn := 0
var _over := false

@onready var _title: Label = %Title
@onready var _info: Label = %Info
@onready var _moves_left: Label = %MovesLeft
@onready var _grid: GridContainer = %Grid
@onready var _status: Label = %Status
@onready var _play_area: Control = %PlayArea
@onready var _play: Control = %Play
@onready var _done: Button = %DoneButton


func _ready() -> void:
	_moves_left.add_theme_color_override("font_color", Palette.negative)
	var looks: Array[StringName] = [&"TileYou", &"TileGuard", &"TileSeen", &"TileExit"]
	for i in looks.size():
		var tile := get_theme_stylebox("normal", looks[i]) as StyleBoxFlat
		var swatch := StyleBoxFlat.new()
		swatch.bg_color = tile.bg_color
		swatch.border_color = tile.border_color
		swatch.set_border_width_all(tile.border_width_top)
		swatch.set_corner_radius_all(Palette.px(SWATCH_RADIUS))
		((%Legend as Control).get_child(i).get_child(0) as Panel).add_theme_stylebox_override(
				"panel", swatch)
	_play_area.resized.connect(_fit_tiles)
	(%WaitButton as Button).pressed.connect(move.bind(Vector2i.ZERO))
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
	for y in EscapeGrid.ROWS:
		for x in EscapeGrid.COLS:
			var at := Vector2i(x, y)
			var tile := _grid.get_child(y * EscapeGrid.COLS + x) as Button
			var text := ""
			var look := &"TileFloor"
			if at == _yard["gap"]:
				text = TextFormat.line("EXIT")
				look = &"TileExit"
			elif at in walls:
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
	_grid.columns = EscapeGrid.COLS
	UiKit.clear(_grid)
	for y in EscapeGrid.ROWS:
		for x in EscapeGrid.COLS:
			var tile := Button.new()
			tile.name = "Tile%d_%d" % [x, y]
			tile.custom_minimum_size = Vector2(MIN_TILE, MIN_TILE)
			tile.clip_text = true
			tile.pressed.connect(_on_tile.bind(Vector2i(x, y)))
			_grid.add_child(tile)
	_draw()
	_fit_tiles()


## The header: how much of the sentence has gone by (see LifeLook.progress) and what is left.
func show_sentence(share: float, left: String) -> void:
	(%StageLine as StageLine).share = share
	_info.text = left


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


# The biggest square tiles that fit the width and leave room for the legend and the pad.
func _fit_tiles() -> void:
	if _grid.get_child_count() == 0 or _over:
		return
	var rest := _play.get_combined_minimum_size() - _grid.get_combined_minimum_size()
	var frame := (_grid.get_parent() as Control).get_combined_minimum_size() \
			- _grid.get_combined_minimum_size()
	var gap := float(_grid.get_theme_constant("h_separation"))
	var across := (_play_area.size.x - frame.x - gap * (EscapeGrid.COLS - 1)) / EscapeGrid.COLS
	var down := (_play_area.size.y - rest.y - gap * (EscapeGrid.ROWS - 1)) / EscapeGrid.ROWS
	var side := maxf(floorf(minf(across, down)), MIN_TILE)
	for tile: Control in _grid.get_children():
		tile.custom_minimum_size = Vector2(side, side)


func _end(text: String) -> void:
	_over = true
	_status.text = text
	(%Pad as Control).visible = false
	_done.visible = true
