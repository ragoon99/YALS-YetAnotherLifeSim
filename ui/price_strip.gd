class_name PriceStrip
extends Button
## This year's price changes running past between two ink lines. A tap holds them still; they
## never move with animations turned off.

const HEIGHT := 48  # what a finger can hit
const BAND := 38  # what is drawn
const SPEED := 40.0  # design px a second
const ICON := 24
const GAP := 22

var _run: HBoxContainer
var _held := false


## moves: rows from Stocks.row(), in the order they run by.
func _init(moves: Array) -> void:
	name = "PriceStrip"
	theme_type_variation = &"IconButton"
	custom_minimum_size.y = Palette.px(HEIGHT)
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_PASS
	_run = UiKit.hbox(0)
	add_child(_run)
	for copy in 2:  # the second follows the first, so there's no gap
		for move: Dictionary in moves:
			_run.add_child(_move(move))
	pressed.connect(_toggle)
	_describe()


func _ready() -> void:
	_run.position.y = (size.y - _run.get_combined_minimum_size().y) / 2.0


func _process(delta: float) -> void:
	_run.position.y = (size.y - _run.size.y) / 2.0
	if _held or Settings.reduce_motion or not is_visible_in_tree():
		return
	_run.position.x -= Palette.px(SPEED) * delta
	if _run.position.x <= -_run.size.x / 2.0:
		_run.position.x += _run.size.x / 2.0


func _draw() -> void:
	for y: float in [(HEIGHT - BAND) / 2.0, (HEIGHT + BAND) / 2.0]:
		draw_line(Vector2(0, Palette.px(y)), Vector2(size.x, Palette.px(y)), Palette.ink, 2.0)


func _toggle() -> void:
	_held = not _held
	_describe()


func _describe() -> void:
	accessibility_name = TextFormat.line("Price changes this year, as in the list")
	if not Settings.reduce_motion:
		accessibility_description = TextFormat.line("Standing still. Tap to run") if _held \
				else TextFormat.line("Running. Tap to hold")


static func _move(move: Dictionary) -> Control:
	var box := UiKit.hbox(6)
	box.add_child(Icons.company(move["id"], move["mood"], ICON))
	box.add_child(UiKit.label(move["name"], &"Body"))
	box.add_child(MarketSheet.delta(int(move["change"]), TextFormat.money(absi(int(move["change"])))))
	var gap := Control.new()
	gap.custom_minimum_size.x = Palette.px(GAP - 6)
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(gap)
	return box
