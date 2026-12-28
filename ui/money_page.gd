class_name MoneyPage
extends ScrollContainer
## The Assets page: what's in the bank and what I'm worth, a row for each kind of thing I own
## (see AssetKinds), then what I can arrange. The details are one tap deeper (see KindSheets).

signal money_action_selected(action_id: String)
## "kind:<kind>" (see KindSheets) or a pick of CollectionSheets.
signal picked(pick: String)
## The row about my pets.
signal pets_picked
## The row about where my money goes.
signal books_picked

const BOOKS_ICON := 24
const BOOKS_HEIGHT := 48
## Design px a figure needs before the next one goes below it.
const FIGURE_WIDTH := 145

@onready var _content: MarginContainer = %Margin
@onready var _figures: HFlowContainer = %Figures
@onready var _small: HFlowContainer = %Small
@onready var _books: Button = %Books
@onready var _have_section: Control = %HaveSection
@onready var _have: VBoxContainer = %Have
@onready var _arrange_label: Label = %ArrangeLabel
@onready var _list: GridContainer = %List


func _ready() -> void:
	_books.pressed.connect(books_picked.emit)


## summary: from Money.summary(); actions: [{"id", "label"}], both from LifeSession.
## Without actions the list says why (summary "closed").
func show_money(summary: Dictionary, actions: Array[Dictionary]) -> void:
	_show_figures(summary)
	UiKit.clear(_books)
	var title := TextFormat.line("Where my money goes")
	var notes := " · ".join(summary["notes"] as Array)
	_books.accessibility_name = "%s, %s" % [title, notes]
	var parts := UiKit.list_row(_books, Icons.art_rect("scroll", BOOKS_ICON), title, notes,
			Icons.line_rect("chevron", 16, Palette.accent_text), BOOKS_HEIGHT)
	var line := parts["sub"] as Label
	line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	line.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
	UiKit.clear(_have)
	var kinds: Array[Dictionary] = summary["kinds"]
	for kind in kinds:
		_have.add_child(_kind_row(kind))
	_have_section.visible = not kinds.is_empty()
	UiKit.clear(_list)
	_arrange_label.visible = not actions.is_empty()
	# The note needs the full width to wrap.
	_list.columns = 1 if actions.is_empty() or AssetRows.is_stacked() else 2
	if actions.is_empty():
		var note := UiKit.label(String(summary["closed"]), &"Caption", true)
		note.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_list.add_child(note)
		return
	_add_things_to_arrange(actions)


## The lowest a sheet over the page may start: right under the balance and the net worth, once
## the page is at its top.
func figures_bottom() -> float:
	return global_position.y + _figures.global_position.y - _content.global_position.y \
			+ _figures.size.y + Palette.px(6)


func _show_figures(summary: Dictionary) -> void:
	UiKit.clear(_figures)
	var bank := int(summary["cash"])
	_add_figure("Bank", TextFormat.line("In the bank"), bank, &"BankNumber")
	var worth := _add_figure("NetWorth", TextFormat.line("Net worth"), int(summary["net_worth"]),
			&"WorthNumber")
	var change := int(summary["change"])
	if change != 0:
		var delta := MarketSheet.delta(change,
				TextFormat.line("%s this year") % TextFormat.money(absi(change)))
		delta.name = "Change"
		worth.add_child(delta)
	UiKit.clear(_small)
	_add_small(TextFormat.line("Investments"), TextFormat.money(summary["investments"]), Palette.ink)
	var debt := int(summary["debt"])
	_add_small(TextFormat.line("Debt"), "−" + TextFormat.money(debt) if debt > 0
			else TextFormat.money(0), Palette.negative if debt > 0 else Palette.ink)


func _add_figure(id: String, caption: String, amount: int, look: StringName) -> VBoxContainer:
	var cell := UiKit.vbox(0)
	cell.custom_minimum_size.x = Palette.px(FIGURE_WIDTH)
	cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cell.add_child(UiKit.section(caption))
	var number := UiKit.label(TextFormat.money(amount), look)
	number.name = id
	if amount < 0:
		number.add_theme_color_override("font_color", Palette.negative)
	cell.add_child(number)
	_figures.add_child(cell)
	return cell


func _add_small(caption: String, value: String, color: Color) -> void:
	var cell := UiKit.hbox(8)
	cell.custom_minimum_size.x = Palette.px(FIGURE_WIDTH)
	cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cell.add_child(UiKit.label(caption, &"Small"))
	var amount := UiKit.label(value, &"StatLabel")
	amount.add_theme_color_override("font_color", color)
	cell.add_child(amount)
	_small.add_child(cell)


func _kind_row(kind: Dictionary) -> Button:
	var id := String(kind["id"])
	match id:
		"pets":
			return _pets_row(kind["pets"])
		"mine", "shops":
			var row := AssetRows.row(kind, picked.emit.bind(CollectionSheets.PICK + id))
			if bool(kind.get("off", false)):
				row.disabled = true
				(row.find_child("GoArrow", true, false) as Control).hide()
			return row
	return AssetRows.row(kind, picked.emit.bind(KindSheets.PICK + id))


# "Biscuit and Olive ... $1,500 a year".
func _pets_row(costs: Dictionary) -> Button:
	var names: Array = (costs["pets"] as Array).map(func(p: Dictionary) -> String: return p["name"])
	var listed := String(names[0])
	for i in range(1, names.size()):
		listed = (TextFormat.line("%s and %s") if i == names.size() - 1 else "%s, %s") % [listed, names[i]]
	return AssetRows.row({"id": "pets", "name": TextFormat.line("My pets"), "sub": listed, "warn": "",
			"value": TextFormat.money(costs["total"]), "note": TextFormat.line("a year"), "change": "",
			"trend": 0}, pets_picked.emit, IconSticker.rect(costs["pets"][0]["art"], AssetRows.ICON))


# Loans and moving have sheets of their own. Loans stay when there's nothing to do: their sheet
# says why.
func _add_things_to_arrange(actions: Array[Dictionary]) -> void:
	var ids := actions.map(func(action: Dictionary) -> String: return action["id"])
	var cells: Array[Array] = [
		["cash_out", TextFormat.line("Loans and debt"), KindSheets.ACTIONS[AssetKinds.LOANS],
				AssetKinds.LOANS],
		["will", TextFormat.line("My will"), ["write_will"], ""],
		["assets_pig", TextFormat.line("A frugal year"), ["frugal"], ""],
		["plane", TextFormat.line("Go on vacation"), ["vacation"], ""],
		["globe", TextFormat.line("Move away"), KindSheets.ACTIONS[AssetKinds.MOVE], AssetKinds.MOVE],
	]
	for cell in cells:
		var can: Array = (cell[2] as Array).filter(func(id: String) -> bool: return id in ids)
		if can.is_empty() and cell[3] != AssetKinds.LOANS:
			continue
		var kind := String(cell[3])
		var on_press := money_action_selected.emit.bind(can[0]) if kind.is_empty() \
				else picked.emit.bind(KindSheets.PICK + kind)
		var button := AssetRows.cell(cell[0], cell[1], on_press)
		button.name = "Arrange_" + String(cell[0])
		_list.add_child(button)
