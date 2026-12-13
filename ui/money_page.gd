class_name MoneyPage
extends ScrollContainer
## Net worth card (bank / investments / debt), assets and spend actions.
## Emits money_action_selected.

signal money_action_selected(action_id: String)

## Design px: tile height and the tinted icon square in it.
const TILE_HEIGHT := 64
const DOT := 36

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
		_list.add_child(_action_tile(a))


# A tile: the tinted icon square, then the action's name (wrapping beside it).
func _action_tile(a: Dictionary) -> Button:
	var id: String = a["id"]
	var look: Array = Icons.MONEY.get(id, [Icons.FALLBACK, "fun"])
	var tone: Array = Palette.tones[look[1]]
	var button := Button.new()
	button.mouse_filter = Control.MOUSE_FILTER_PASS  # drags scroll the list
	button.theme_type_variation = &"CardButton"
	button.accessibility_name = a["label"]  # the visible name is a child label
	button.custom_minimum_size.y = Palette.px(TILE_HEIGHT)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.pressed.connect(money_action_selected.emit.bind(id))
	var margin := MarginContainer.new()
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side: String in ["left", "right"]:
		margin.add_theme_constant_override("margin_" + side, Palette.px(12))
	for side: String in ["top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, Palette.px(10))
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", Palette.px(10))
	var dot := PanelContainer.new()
	dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var box := StyleBoxFlat.new()
	box.bg_color = tone[0]
	box.set_corner_radius_all(Palette.px(10))
	dot.add_theme_stylebox_override("panel", box)
	dot.custom_minimum_size = Vector2.ONE * Palette.px(DOT)
	dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var image := TextureRect.new()
	image.texture = Icons.named(look[0])
	image.modulate = tone[1]
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	image.custom_minimum_size = Vector2.ONE * Palette.px(20)
	image.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	image.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	dot.add_child(image)
	row.add_child(dot)
	var name := UiKit.label(a["label"], &"RowTitle", true)
	name.add_theme_font_size_override("font_size", Palette.px(14))
	name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(name)
	margin.add_child(row)
	button.add_child(margin)
	return button


func _add_figure(caption: String, value: String, color := Palette.ink) -> void:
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
	content.add_child(UiKit.tile(row["mark"], 40, &"TintTile", &"TileLabel", Palette.primary))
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
