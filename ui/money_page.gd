class_name MoneyPage
extends ScrollContainer
## Net worth card (bank / investments / debt), assets and spend actions.
## Emits money_action_selected.

signal money_action_selected(action_id: String)

const ACTION_ICON := 24
const ASSET_ICON := 22
const ICON_SLOT := 28
const ACTION_HEIGHT := 48

@onready var _net_worth: Label = %NetWorth
@onready var _breakdown: GridContainer = %Breakdown
@onready var _notes: Label = %Notes
@onready var _assets_section: Control = %AssetsSection
@onready var _assets: VBoxContainer = %Assets
@onready var _list: GridContainer = %List


## summary: from Money.summary(); actions: [{"id", "label"}], both from LifeSession.
## Money actions are empty only before 18, so an empty list gets an explanation.
func show_money(summary: Dictionary, actions: Array[Dictionary]) -> void:
	var net_worth := int(summary["net_worth"])
	_net_worth.text = TextFormat.money(net_worth)
	_net_worth.add_theme_color_override("font_color",
			Palette.negative if net_worth < 0 else Palette.positive)
	UiKit.clear(_breakdown)
	_add_figure(TextFormat.line("Bank"), TextFormat.money(summary.get("cash", 0)))
	_add_figure(TextFormat.line("Investments"), TextFormat.money(summary.get("investments", 0)))
	var debt := int(summary.get("debt", 0))
	_add_figure(TextFormat.line("Debt"), "−" + TextFormat.money(debt) if debt > 0
			else TextFormat.money(0), Palette.negative if debt > 0 else Palette.ink)
	var notes: Array = summary.get("notes", [])
	_notes.text = " · ".join(notes)
	_notes.visible = not notes.is_empty()
	UiKit.clear(_assets)
	var rows: Array = summary.get("assets", [])
	for row: Dictionary in rows:
		_assets.add_child(_asset_row(row))
	_assets_section.visible = not rows.is_empty()
	UiKit.clear(_list)
	_list.columns = 1 if actions.is_empty() else 2  # the note needs the full width to wrap
	if actions.is_empty():
		var note := UiKit.label(TextFormat.line("Money stuff starts at 18."), &"Caption", true)
		note.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_list.add_child(note)
		return
	for a in actions:
		_list.add_child(_action_row(a))


func _action_row(a: Dictionary) -> Button:
	var id: String = a["id"]
	var button := Button.new()
	button.accessibility_name = a["label"]  # the visible name is a child label
	var parts := UiKit.list_row(button, Icons.art_slot(Icons.MONEY.get(id, Icons.ART_FALLBACK),
			ACTION_ICON, ICON_SLOT), a["label"], "",
			Icons.line_rect("chevron", 16, Palette.accent_text), ACTION_HEIGHT)
	(parts["title"] as Label).theme_type_variation = &"ChoiceText"
	button.pressed.connect(money_action_selected.emit.bind(id))
	return button


func _add_figure(caption: String, value: String, color := Palette.ink) -> void:
	var cell := UiKit.vbox(0)
	cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cell.add_child(UiKit.section(caption))
	var amount := UiKit.label(value, &"Strong")
	amount.add_theme_color_override("font_color", color)
	cell.add_child(amount)
	_breakdown.add_child(cell)


func _asset_row(row: Dictionary) -> Control:
	var button := Button.new()
	button.focus_mode = Control.FOCUS_NONE
	var value: String = row["value"]
	button.accessibility_name = ", ".join([row["name"], row["sub"], value])
	UiKit.list_row(button, Icons.art_slot(Icons.ASSETS.get(row["mark"], Icons.ART_FALLBACK),
			ASSET_ICON, ICON_SLOT),
			row["name"], row["sub"], UiKit.label(value, &"Strong"))
	button.mouse_filter = Control.MOUSE_FILTER_IGNORE  # shown, not pressed
	return button
