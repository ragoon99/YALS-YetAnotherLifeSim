class_name HeistScreen
extends PanelContainer
## Plans a heist from Minigames.setup() (kind "heist") one step at a time: finished steps fold
## to a line with Change, the current one is a card of options, the odds stay at the bottom.
## Emits finished({"picks": {step: option}}) or finished({"cancel": true}) from the close button.

signal finished(result: Dictionary)

const OPTION_MIN_HEIGHT := 58
const ROW_HEIGHT := 60
const MARK := 22
const RADIO := 20
const ODDS_GOOD := 0.6
const ODDS_FAIR := 0.4
## What the card asks, by step id (the step's name for any other).
const QUESTIONS := {
	"crew": "Who's coming?",
	"entry": "Which way in?",
	"tools": "Which tools?",
	"getaway": "How do I get away?",
}

var _plan: Dictionary = {}
var _picks: Dictionary = {}
var _step := 0  # the step on the card; the number of steps once all are picked

@onready var _title: Label = %Title
@onready var _take: Label = %TakeValue
@onready var _steps: VBoxContainer = %Steps
@onready var _scroll: ScrollContainer = %Scroll
@onready var _chance: Label = %Chance
@onready var _odds: Label = %Odds
@onready var _odds_bar: ProgressBar = %OddsBar
@onready var _summary: Label = %Summary
@onready var _pull: Button = %PullButton


func _ready() -> void:
	_pull.pressed.connect(func() -> void: finished.emit({"picks": _picks.duplicate()}))
	(%CancelButton as Button).pressed.connect(
			func() -> void: finished.emit({"cancel": true}))


## data: from Minigames.setup() with kind "heist". Call after adding to the tree.
func setup(data: Dictionary) -> void:
	_plan = data
	_picks.clear()
	_title.text = TextFormat.line("Target · %s") % data.get("title", "")
	_step = 0
	_show_steps()
	_update()


## Picks an option and moves on to the next step without one.
func choose(step_id: String, option_id: String) -> void:
	_picks[step_id] = option_id
	var steps: Array = _plan["steps"]
	_step = steps.size()
	for i in steps.size():
		if not _picks.has(String(steps[i]["id"])):
			_step = i
			break
	_show_steps()
	_update()


func _change(index: int) -> void:
	_step = index
	_show_steps()


func _show_steps() -> void:
	UiKit.clear(_steps)
	var steps: Array = _plan["steps"]
	var gap_before := false
	for i in steps.size():
		var s: Dictionary = steps[i]
		if i == _step:
			_steps.add_child(_gap())
			_steps.add_child(_card(i, s, steps.size()))
			_steps.add_child(_gap())
			gap_before = true
		elif _picks.has(String(s["id"])):
			_steps.add_child(_picked_row(i, s))
			gap_before = false
		else:
			_steps.add_child(_waiting_row(i, s, not gap_before))
			gap_before = false
	_scroll.scroll_vertical = 0


static func _gap() -> Control:
	var gap := Control.new()
	gap.custom_minimum_size.y = Palette.px(8)
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return gap


# "✓ Crew / Seasoned pros   $500   Change": all of it opens the step again.
func _picked_row(index: int, s: Dictionary) -> Button:
	var picked: Dictionary = {}
	var options: Array = s["options"]
	for o: Dictionary in options:
		if String(o["id"]) == String(_picks[String(s["id"])]):
			picked = o
	var button := Button.new()
	button.name = &"Change_" + String(s["id"])
	button.mouse_filter = Control.MOUSE_FILTER_PASS  # drags scroll the list
	button.accessibility_name = "%s: %s. %s" % [s["name"], picked["name"],
			TextFormat.line("Change")]
	var content := UiKit.card_button(button, &"RowButton", ROW_HEIGHT, 0, 5)
	content.add_theme_constant_override("separation", Palette.px(10))
	UiKit.fit_height(button, content, ROW_HEIGHT, 5)
	content.add_child(StepMark.new(index + 1, StepMark.DONE))
	var text := UiKit.vbox(0)
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	text.add_child(UiKit.label(s["name"], &"Caption"))
	text.add_child(UiKit.label(picked["name"], &"RowTitle", true))
	content.add_child(text)
	if int(picked["cost"]) > 0:
		content.add_child(_side(TextFormat.money(int(picked["cost"])), &"Caption"))
	content.add_child(_side(TextFormat.line("Change"), &"LinkLabel"))
	button.pressed.connect(_change.bind(index))
	return button


func _waiting_row(index: int, s: Dictionary, ruled: bool) -> VBoxContainer:
	var box := UiKit.vbox(0)
	if ruled:
		box.add_child(HSeparator.new())
	var row := UiKit.hbox(10)
	row.custom_minimum_size.y = Palette.px(48)
	row.add_child(StepMark.new(index + 1, StepMark.WAITING))
	row.add_child(_side(s["name"], &"ConfirmText"))
	box.add_child(row)
	return box


# The current step: its question on cream, "Step 3 of 4", then the options.
func _card(index: int, s: Dictionary, total: int) -> PanelContainer:
	var card := PanelContainer.new()
	card.theme_type_variation = &"EventCard"
	card.mouse_filter = Control.MOUSE_FILTER_PASS
	var column := UiKit.vbox(0)
	card.add_child(column)
	var block := PanelContainer.new()
	block.theme_type_variation = &"QuestionBlock"
	block.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(block)
	var top := UiKit.hbox(12)
	block.add_child(top)
	top.add_child(StepMark.new(index + 1, StepMark.CURRENT))
	var question := UiKit.label(TextFormat.line(String(QUESTIONS.get(s["id"], s["name"]))),
			&"Question", true)
	question.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	question.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(question)
	top.add_child(_side(TextFormat.line("Step %d of %d") % [index + 1, total], &"Caption"))
	var margin := MarginContainer.new()
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for side: String in ["left", "top", "right", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, Palette.px(10))
	column.add_child(margin)
	var rows := UiKit.vbox(8)
	margin.add_child(rows)
	var group := ButtonGroup.new()
	var options: Array = s["options"]
	for o: Dictionary in options:
		rows.add_child(_option(s, o, group))
	return card


# A radio mark, the name over the option's line, the price.
func _option(s: Dictionary, o: Dictionary, group: ButtonGroup) -> Button:
	var button := Button.new()
	button.mouse_filter = Control.MOUSE_FILTER_PASS  # drags scroll the list
	button.name = "%s_%s" % [s["id"], o["id"]]
	button.toggle_mode = true
	button.button_group = group
	button.set_pressed_no_signal(String(_picks.get(String(s["id"]), "")) == String(o["id"]))
	var content := UiKit.card_button(button, &"AnswerTile", OPTION_MIN_HEIGHT, 12, 6)
	content.add_child(RadioMark.new(button))
	var text := UiKit.vbox(1)
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	text.add_child(UiKit.label(o["name"], &"RowTitle", true))
	if not String(o["text"]).is_empty():
		text.add_child(UiKit.label(o["text"], &"Small", true))
	content.add_child(text)
	button.accessibility_name = o["name"]
	var cost := int(o["cost"])
	if cost > 0:
		content.add_child(_side(TextFormat.money(cost), &"CapsMuted"))
		button.accessibility_name += ", " + TextFormat.money(cost)
	UiKit.fit_height(button, content, OPTION_MIN_HEIGHT, 6)
	button.pressed.connect(choose.bind(String(s["id"]), String(o["id"])))
	return button


static func _side(text: String, variation: StringName) -> Label:
	var label := UiKit.label(text, variation)
	label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return label


func _update() -> void:
	var s := Heist.summarize(_plan, _picks)
	var payout: Array = s["payout"]
	_take.text = "%s–%s" % [TextFormat.money(payout[0]), TextFormat.money(payout[1])]
	var success := float(s["success"])
	_odds.text = "%d%%" % roundi(success * 100)
	var color: Color = Palette.positive if success >= ODDS_GOOD \
			else Palette.warning if success >= ODDS_FAIR else Palette.negative
	_chance.text = TextFormat.line("Success chance") if s["complete"] \
			else TextFormat.line("Success chance so far")
	_odds_bar.value = success * 100
	var fill := StyleBoxFlat.new()
	fill.bg_color = color
	fill.set_corner_radius_all(Palette.px(4))
	_odds_bar.add_theme_stylebox_override("fill", fill)
	var lines := PackedStringArray([
		TextFormat.line("Arrest if it fails: %d%% · Someone dies: %d%%") % [
			roundi(float(s["caught"]) * 100), roundi(float(s["murder"]) * 100)],
		TextFormat.line("Heat: %d · Prep costs: %s") % [s["heat"], TextFormat.money(s["cost"])],
	])
	if not s["affordable"]:
		lines.append(TextFormat.line("I can't afford this plan."))
	_summary.text = "\n".join(lines)
	_pull.disabled = not s["complete"] or not s["affordable"]
	_pull.text = TextFormat.line("Pull it off") if not _pull.disabled \
			else TextFormat.line("Pick every step first") if not s["complete"] \
			else TextFormat.line("Can't afford this plan")


class RadioMark:
	extends Control

	var _button: Button


	func _init(button: Button) -> void:
		_button = button
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		custom_minimum_size = Vector2.ONE * Palette.px(RADIO)
		size_flags_vertical = Control.SIZE_SHRINK_CENTER
		button.toggled.connect(queue_redraw.unbind(1))


	func _draw() -> void:
		var on := _button.button_pressed
		var width := float(Palette.px(6 if on else 2))
		draw_arc(size / 2.0, (size.x - width) / 2.0, 0.0, TAU, 40,
				Palette.primary if on else Palette.muted, width, true)


# A step's circle: a check on the accent once picked, its number otherwise.
class StepMark:
	extends Control

	enum { DONE, CURRENT, WAITING }

	var _number := 0
	var _state := WAITING


	func _init(number: int, state: int) -> void:
		_number = number
		_state = state
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		custom_minimum_size = Vector2.ONE * Palette.px(MARK)
		size_flags_vertical = Control.SIZE_SHRINK_CENTER


	func _draw() -> void:
		var middle := size / 2.0
		var radius := size.x / 2.0
		if _state == DONE:
			draw_circle(middle, radius, Palette.primary, true, -1.0, true)
			var side := Vector2.ONE * Palette.px(14)
			draw_texture_rect(Icons.named("check"), Rect2(middle - side / 2.0, side), false,
					Palette.on_accent)
			return
		var now := _state == CURRENT
		var width := float(Palette.px(2))
		draw_arc(middle, radius - width / 2.0, 0.0, TAU, 40,
				Palette.primary if now else Palette.control, width, true)
		var font := get_theme_font("font", "CapsMuted")
		var font_size := Palette.px(12)
		var baseline := middle.y + (font.get_ascent(font_size) - font.get_descent(font_size)) / 2.0
		draw_string(font, Vector2(0, baseline), str(_number), HORIZONTAL_ALIGNMENT_CENTER, size.x,
				font_size, Palette.accent_text if now else Palette.muted)
