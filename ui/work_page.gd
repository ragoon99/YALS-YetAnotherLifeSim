class_name WorkPage
extends ScrollContainer
## Dark job/school card (title, salary, performance bar, actions) and the player's attributes.
## Emits work_action_selected.

signal work_action_selected(action_id: String)

const HIGH_ATTRIBUTE := 75

@onready var _kicker: Label = %Kicker
@onready var _title: Label = %Title
@onready var _figure: Control = %Figure
@onready var _figure_label: Label = %FigureLabel
@onready var _figure_value: Label = %FigureValue
@onready var _meter: VBoxContainer = %Meter
@onready var _lines: Label = %Lines
@onready var _list: GridContainer = %List
@onready var _attributes: GridContainer = %AttributesGrid
@onready var _traits: Label = %Traits


## summary: from Work.summary(); actions: [{"id", "label"}], both from LifeSession.
func show_work(summary: Dictionary, actions: Array[Dictionary]) -> void:
	_title.text = summary["title"]
	_kicker.text = summary.get("kicker", "")
	_kicker.visible = not _kicker.text.is_empty()
	_figure_label.text = summary.get("figure_label", "")
	_figure_value.text = summary.get("figure", "")
	_figure.visible = not _figure_value.text.is_empty()
	UiKit.clear(_meter)
	var meter := int(summary.get("meter", -1))
	if meter >= 0:
		_meter.add_child(UiKit.meter(summary["meter_label"], meter, &"DarkBar", 8, "%", true))
	_meter.visible = meter >= 0
	var notes: Array = summary.get("notes", summary["lines"])
	_lines.text = "\n".join(notes)
	_lines.visible = not notes.is_empty()
	UiKit.clear(_list)
	for i in actions.size():
		var a := actions[i]
		var button := Button.new()
		button.mouse_filter = Control.MOUSE_FILTER_PASS  # drags scroll the list
		button.text = a["label"]
		button.theme_type_variation = &"LightSmallButton" if i == 0 else &"DarkSmallButton"
		button.custom_minimum_size.y = Palette.px(44)
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		button.pressed.connect(work_action_selected.emit.bind(a["id"]))
		_list.add_child(button)
	_list.visible = not actions.is_empty()


## Attribute bars (sage at 75+) and traits.
func show_attributes(player: LifeCharacter) -> void:
	UiKit.clear(_attributes)
	for key in LifeConst.ATTRIBUTES:
		var value := Attributes.value_of(player, key)
		var look := &"StatBar_high" if value >= HIGH_ATTRIBUTE else &"ProgressBar"
		_attributes.add_child(UiKit.meter(TextFormat.line(key.capitalize()), value, look, 5))
	var traits := PackedStringArray()
	for t in player.traits:
		traits.append(t.capitalize())
	_traits.text = TextFormat.line("Traits: %s") % ", ".join(traits)
	_traits.visible = not traits.is_empty()
