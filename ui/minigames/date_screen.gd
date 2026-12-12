class_name DateScreen
extends PanelContainer
## Plays a date chat from Minigames.setup(): their line, my pick and their reaction build up
## a chat; pick one reply per round. The interest meter only shows with enough Charisma.
## Emits finished({"picks": [int]}).

signal finished(result: Dictionary)

const REPLY_MIN_HEIGHT := 48
## Bubbles stop at 78% of the chat width, like the design.
const BUBBLE_WIDTH := 0.78

var _rounds: Array = []
var _picks: Array[int] = []
var _interest := 0
var _success := 0
var _index := 0
var _answered := false
@onready var _title: Label = %Title
@onready var _initials: Label = %Initials
@onready var _tell: Label = %Tell
@onready var _interest_row: Control = %InterestRow
@onready var _meter: ProgressBar = %Interest
@onready var _interest_value: Label = %InterestValue
@onready var _chat_scroll: ScrollContainer = %ChatScroll
@onready var _chat: VBoxContainer = %Chat
@onready var _pick_label: Control = %PickLabel
@onready var _lines: VBoxContainer = %Lines
@onready var _next: Button = %NextButton


func _ready() -> void:
	_next.pressed.connect(_on_next)
	_chat.resized.connect(_scroll_to_end)


## data: from Minigames.setup() with kind "date". Call after adding to the tree.
func setup(data: Dictionary) -> void:
	var person: LifeCharacter = data.get("person")
	if person != null:
		_title.text = "%s, %d" % [person.full_name(), person.age]
		_initials.text = UiKit.initials(person.full_name())
	else:
		_title.text = data.get("title", "")
		_initials.text = UiKit.initials(_title.text)
	var tell := String(data.get("tell", ""))
	_tell.text = TextFormat.line("I notice: %s") % tell if not tell.is_empty() else ""
	_tell.visible = not tell.is_empty()
	var show_meter := bool(data.get("show_interest", false))
	_interest_row.visible = show_meter
	_meter.visible = show_meter
	_interest = int(data.get("interest", 0))
	_success = int(data.get("success", 0))
	_rounds = data.get("rounds", [])
	_picks.clear()
	_index = 0
	UiKit.clear(_chat)
	_add_note(TextFormat.line("You matched"))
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
	_add_bubble(line["text"], true)
	_set_reaction(_add_bubble(line["reaction"], false))
	UiKit.clear(_lines)
	_pick_label.visible = false
	_next.visible = true
	_next.text = TextFormat.line("Next") if _index + 1 < _rounds.size() \
			else TextFormat.line("End the date")


func _show_round() -> void:
	_answered = false
	_add_bubble(TextFormat.line(String(_rounds[_index]["prompt"])), false)
	UiKit.clear(_lines)
	var options: Array = _rounds[_index]["lines"]
	for i in options.size():
		var button := Button.new()
		button.name = "Line%d" % i
		button.text = options[i]["text"]
		button.theme_type_variation = &"ReplyButton"
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.custom_minimum_size.y = Palette.px(REPLY_MIN_HEIGHT)
		button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		button.pressed.connect(pick.bind(i))
		_lines.add_child(button)
	_pick_label.visible = true
	_next.visible = false


# Mine: right-aligned on sage. Theirs: left-aligned on white.
func _add_bubble(text: String, mine: bool) -> Label:
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bubble := UiKit.label(text, &"BubbleMe" if mine else &"BubbleThem", true)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spacer.size_flags_stretch_ratio = (1.0 - BUBBLE_WIDTH) / BUBBLE_WIDTH
	bubble.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if mine:
		row.add_child(spacer)
		row.add_child(bubble)
		bubble.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	else:
		row.add_child(bubble)
		row.add_child(spacer)
	_chat.add_child(row)
	return bubble


func _add_note(text: String) -> void:
	var note := UiKit.label(text, &"ChatNote")
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_chat.add_child(note)


# Keeps %Reaction pointing at the newest reaction bubble.
func _set_reaction(label: Label) -> void:
	var old := get_node_or_null("%Reaction")
	if old != null:
		old.unique_name_in_owner = false
	label.name = "Reaction"
	label.owner = self
	label.unique_name_in_owner = true


func _update_meter() -> void:
	_meter.value = _interest
	_meter.tooltip_text = TextFormat.line("Needs %d") % _success
	_interest_value.text = "%d%%" % _interest


func _scroll_to_end() -> void:
	_chat_scroll.scroll_vertical = int(_chat_scroll.get_v_scroll_bar().max_value)


func _on_next() -> void:
	if _index + 1 < _rounds.size():
		_index += 1
		_show_round()
	else:
		finished.emit({"picks": _picks.duplicate()})
