class_name DateScreen
extends PanelContainer
## Plays a date chat from Minigames.setup(): pick one line per round and watch the reaction.
## The interest meter only shows with enough Charisma. Emits finished({"picks": [int]}).

signal finished(result: Dictionary)

const LINE_MIN_HEIGHT := 112
const LINE_FONT_SIZE := 28

var _rounds: Array = []
var _picks: Array[int] = []
var _interest := 0
var _success := 0
var _index := 0
var _answered := false

@onready var _title: Label = %Title
@onready var _tell: Label = %Tell
@onready var _meter: ProgressBar = %Interest
@onready var _progress: Label = %Progress
@onready var _prompt: Label = %Prompt
@onready var _lines: VBoxContainer = %Lines
@onready var _reaction: Label = %Reaction
@onready var _next: Button = %NextButton


func _ready() -> void:
	_next.pressed.connect(_on_next)


## data: from Minigames.setup() with kind "date". Call after adding to the tree.
func setup(data: Dictionary) -> void:
	_title.text = data.get("title", "")
	var tell := String(data.get("tell", ""))
	_tell.text = TextFormat.line("I notice: %s") % tell if not tell.is_empty() else ""
	_tell.visible = not tell.is_empty()
	_meter.visible = bool(data.get("show_interest", false))
	_interest = int(data.get("interest", 0))
	_success = int(data.get("success", 0))
	_rounds = data.get("rounds", [])
	_picks.clear()
	_index = 0
	_update_meter()
	_show_round()


func pick(index: int) -> void:
	if _answered:
		return
	_answered = true
	_picks.append(index)
	var options: Array = _rounds[_index]["lines"]
	var line: Dictionary = options[index]
	_interest = clampi(_interest + int(line["shift"]), 0, 100)
	_update_meter()
	_reaction.text = line["reaction"]
	_reaction.visible = true
	var buttons := _line_buttons()
	for button: Button in buttons:
		button.disabled = true
	buttons[index].theme_type_variation = &"BubbleMe"
	_next.visible = true
	_next.text = TextFormat.line("Next") if _index + 1 < _rounds.size() \
			else TextFormat.line("End the date")


func _show_round() -> void:
	_answered = false
	_progress.text = TextFormat.line("Round %d of %d") % [_index + 1, _rounds.size()]
	_prompt.text = TextFormat.line("“%s”") % _rounds[_index]["prompt"]
	_reaction.text = ""
	_reaction.visible = false
	for child in _lines.get_children():
		_lines.remove_child(child)
		child.queue_free()
	var options: Array = _rounds[_index]["lines"]
	for i in options.size():
		var button := Button.new()
		button.name = "Line%d" % i
		button.text = options[i]["text"]
		button.theme_type_variation = &"CardButton"
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.custom_minimum_size.y = LINE_MIN_HEIGHT
		button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		button.add_theme_font_size_override("font_size", LINE_FONT_SIZE)
		button.pressed.connect(pick.bind(i))
		_lines.add_child(button)
	_next.visible = false


func _update_meter() -> void:
	_meter.value = _interest
	_meter.tooltip_text = TextFormat.line("Needs %d") % _success


func _on_next() -> void:
	if _index + 1 < _rounds.size():
		_index += 1
		_show_round()
	else:
		finished.emit({"picks": _picks.duplicate()})


func _line_buttons() -> Array[Button]:
	var out: Array[Button] = []
	for child in _lines.get_children():
		out.append(child as Button)
	return out
