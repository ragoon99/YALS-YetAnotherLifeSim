class_name HeistScreen
extends PanelContainer
## Plans a heist from Minigames.setup() (kind "heist"): one option per step, with the odds
## updating as you pick. Emits finished({"picks": {step: option}}) or finished({"cancel": true}).

signal finished(result: Dictionary)

const STEP_FONT_SIZE := 32
const OPTION_FONT_SIZE := 24
const OPTION_MIN_HEIGHT := 104

var _plan: Dictionary = {}
var _picks: Dictionary = {}

@onready var _title: Label = %Title
@onready var _steps: VBoxContainer = %Steps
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
	_title.text = data.get("title", "")
	for child in _steps.get_children():
		_steps.remove_child(child)
		child.queue_free()
	var steps: Array = data["steps"]
	for s: Dictionary in steps:
		var heading := Label.new()
		heading.text = s["name"]
		heading.theme_type_variation = &"Gold"
		heading.add_theme_font_size_override("font_size", STEP_FONT_SIZE)
		_steps.add_child(heading)
		var group := ButtonGroup.new()
		var options: Array = s["options"]
		for o: Dictionary in options:
			var button := Button.new()
			button.name = "%s_%s" % [s["id"], o["id"]]
			button.toggle_mode = true
			button.button_group = group
			button.theme_type_variation = &"OptionDark"
			button.alignment = HORIZONTAL_ALIGNMENT_LEFT
			var cost := int(o["cost"])
			var price := " · %s" % TextFormat.money(cost) if cost > 0 else ""
			button.text = "%s%s\n%s" % [o["name"], price, o["text"]]
			button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			button.custom_minimum_size.y = OPTION_MIN_HEIGHT
			button.add_theme_font_size_override("font_size", OPTION_FONT_SIZE)
			button.pressed.connect(choose.bind(String(s["id"]), String(o["id"])))
			_steps.add_child(button)
	_update()


func choose(step_id: String, option_id: String) -> void:
	_picks[step_id] = option_id
	_update()


func _update() -> void:
	var s := Heist.summarize(_plan, _picks)
	var payout: Array = s["payout"]
	var lines := PackedStringArray([
		TextFormat.line("Odds: %d%% · Take: %s–%s") % [
			roundi(float(s["success"]) * 100), TextFormat.money(payout[0]),
			TextFormat.money(payout[1])],
		TextFormat.line("Arrest if it fails: %d%% · Someone dies: %d%%") % [
			roundi(float(s["caught"]) * 100), roundi(float(s["murder"]) * 100)],
		TextFormat.line("Heat: %d · Prep costs: %s") % [s["heat"], TextFormat.money(s["cost"])],
	])
	if not s["affordable"]:
		lines.append(TextFormat.line("I can't afford this plan."))
	_summary.text = "\n".join(lines)
	_pull.disabled = not s["complete"] or not s["affordable"]
