class_name MoneyPage
extends ScrollContainer
## Net worth card (bank / investments / debt), assets and spend actions.
## Emits money_action_selected.

signal money_action_selected(action_id: String)

@onready var _net_worth: Label = %NetWorth
@onready var _breakdown: GridContainer = %Breakdown
@onready var _notes: Label = %Notes
@onready var _assets_section: Control = %AssetsSection
@onready var _assets: VBoxContainer = %Assets
@onready var _list: GridContainer = %List


## summary: from Money.summary(); actions: [{"id", "label"}], both from LifeSession.
## Money actions are empty only before 18, so an empty list gets an explanation.
func show_money(summary: Dictionary, actions: Array[Dictionary]) -> void:
	_net_worth.text = TextFormat.money(summary["net_worth"])
	UiKit.clear(_breakdown)
	_add_figure(TextFormat.line("Bank"), TextFormat.money(summary.get("cash", 0)))
	_add_figure(TextFormat.line("Investments"), TextFormat.money(summary.get("investments", 0)))
	var debt := int(summary.get("debt", 0))
	_add_figure(TextFormat.line("Debt"), "−" + TextFormat.money(debt) if debt > 0
			else TextFormat.money(0), Palette.NEGATIVE if debt > 0 else Palette.INK)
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
		var button := Button.new()
		button.mouse_filter = Control.MOUSE_FILTER_PASS  # drags scroll the list
		button.text = a["label"]
		button.theme_type_variation = &"CardButton"
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		button.custom_minimum_size.y = Palette.px(64)
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.add_theme_font_size_override("font_size", Palette.px(14))
		button.pressed.connect(money_action_selected.emit.bind(a["id"]))
		_list.add_child(button)


func _add_figure(caption: String, value: String, color := Palette.INK) -> void:
	var cell := UiKit.vbox(0)
	cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cell.add_child(UiKit.label(caption, &"Tiny"))
	var amount := UiKit.label(value, &"Strong")
	amount.add_theme_color_override("font_color", color)
	cell.add_child(amount)
	_breakdown.add_child(cell)


func _asset_row(row: Dictionary) -> PanelContainer:
	var card := PanelContainer.new()
	card.mouse_filter = Control.MOUSE_FILTER_PASS  # let drags reach the scroll
	var content := HBoxContainer.new()
	content.add_theme_constant_override("separation", Palette.px(12))
	card.add_child(content)
	content.add_child(UiKit.tile(row["mark"], 40, &"TintTile", &"TileLabel", Palette.PRIMARY))
	var text := UiKit.vbox(2)
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var name := UiKit.label(row["name"], &"RowTitle", true)
	text.add_child(name)
	text.add_child(UiKit.label(row["sub"], &"Small", true))
	content.add_child(text)
	var value := UiKit.label(row["value"], &"Strong")
	value.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	content.add_child(value)
	return card
