class_name HeistScreen
extends PanelContainer
## Plans a heist from Minigames.setup() (kind "heist"): one option per numbered step, with
## the odds card updating as you pick. Emits finished({"picks": {step: option}}) or
## finished({"cancel": true}) from the back chevron.

signal finished(result: Dictionary)

const OPTION_MIN_HEIGHT := 56
const ODDS_GOOD := 0.6
const ODDS_FAIR := 0.4
const ODDS_COLORS := [Color("#93BBA0"), Color("#E8CB98"), Color("#C98470")]

var _plan: Dictionary = {}
var _picks: Dictionary = {}

@onready var _title: Label = %Title
@onready var _take: Label = %TakeValue
@onready var _steps: VBoxContainer = %Steps
@onready var _odds_label: Label = %OddsLabel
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
	UiKit.clear(_steps)
	var steps: Array = data["steps"]
	for i in steps.size():
		_steps.add_child(_step_section(i + 1, steps[i]))
	_odds_label.text = TextFormat.line("%d · Odds") % (steps.size() + 1)
	_update()


func choose(step_id: String, option_id: String) -> void:
	_picks[step_id] = option_id
	_update()


func _step_section(number: int, s: Dictionary) -> VBoxContainer:
	var section := UiKit.vbox(8)
	section.add_child(UiKit.section("%d · %s" % [number, s["name"]], true))
	var group := ButtonGroup.new()
	var options: Array = s["options"]
	for o: Dictionary in options:
		section.add_child(_option(s, o, group))
	return section


# Row button: name (and price) over the option's line; sage when picked.
func _option(s: Dictionary, o: Dictionary, group: ButtonGroup) -> Button:
	var button := Button.new()
	button.mouse_filter = Control.MOUSE_FILTER_PASS  # drags scroll the list
	button.name = "%s_%s" % [s["id"], o["id"]]
	button.toggle_mode = true
	button.button_group = group
	button.accessibility_name = String(o["name"])
	var content := UiKit.card_button(button, &"OptionDark", OPTION_MIN_HEIGHT, 12, 8)
	var text := UiKit.vbox(2)
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	text.add_child(UiKit.label(o["name"], &"RowTitleOnDark", true))
	if not String(o["text"]).is_empty():
		text.add_child(UiKit.label(o["text"], &"SmallOnDark", true))
	content.add_child(text)
	var cost := int(o["cost"])
	if cost > 0:
		var price := UiKit.label(TextFormat.money(cost), &"StatLabelOnDark")
		price.add_theme_color_override("font_color", Palette.DARK_MUTED)
		price.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		content.add_child(price)
	UiKit.fit_height(button, content, OPTION_MIN_HEIGHT, 8)
	button.accessibility_name = o["name"]
	button.pressed.connect(choose.bind(String(s["id"]), String(o["id"])))
	return button


func _update() -> void:
	var s := Heist.summarize(_plan, _picks)
	var payout: Array = s["payout"]
	_take.text = "%s–%s" % [TextFormat.money(payout[0]), TextFormat.money(payout[1])]
	var success := float(s["success"])
	_odds.text = "%d%%" % roundi(success * 100)
	var color: Color = ODDS_COLORS[0] if success >= ODDS_GOOD \
			else ODDS_COLORS[1] if success >= ODDS_FAIR else ODDS_COLORS[2]
	_odds.add_theme_color_override("font_color", color)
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
