class_name MoneyPage
extends ScrollContainer
## Net worth card (bank / investments / debt), what I own grouped by kind (each row opens its
## sheet), then spend and borrow actions. Emits money_action_selected and asset_selected.

signal money_action_selected(action_id: String)
signal asset_selected(asset_id: String)
## "company:<id>" or "market" (see SharesSection), or a pick of CollectionSection.
signal share_picked(pick: String)
## The row about my pets.
signal pets_picked
signal shares_seen
## The row about where my money goes.
signal books_picked

const ACTION_ICON := 24
const ASSET_ICON := 22
const ICON_SLOT := 28
const ACTION_HEIGHT := 48
const ASSET_HEIGHT := 56
const GROUP_GAP := 14

@onready var _net_worth: Label = %NetWorth
@onready var _change: Label = %Change
@onready var _breakdown: GridContainer = %Breakdown
@onready var _notes: Label = %Notes
@onready var _books: Button = %Books
@onready var _assets_section: Control = %AssetsSection
@onready var _assets: VBoxContainer = %Assets
@onready var _list: GridContainer = %List


func _ready() -> void:
	_books.pressed.connect(books_picked.emit)


## summary: from Money.summary(); actions: [{"id", "label"}], both from LifeSession.
## Without actions the list says why (summary "closed").
func show_money(summary: Dictionary, actions: Array[Dictionary]) -> void:
	var net_worth := int(summary["net_worth"])
	_net_worth.text = TextFormat.money(net_worth)
	_net_worth.add_theme_color_override("font_color",
			Palette.negative if net_worth < 0 else Palette.positive)
	var change := int(summary.get("change", 0))
	_change.text = TextFormat.line("%s %s this year") % [
			_arrow(signi(change)), TextFormat.money(absi(change))]
	_change.theme_type_variation = &"HintGood" if change >= 0 else &"HintBad"
	_change.visible = change != 0
	UiKit.clear(_breakdown)
	_add_figure(TextFormat.line("Bank"), TextFormat.money(summary.get("cash", 0)))
	_add_figure(TextFormat.line("Investments"), TextFormat.money(summary.get("investments", 0)))
	var debt := int(summary.get("debt", 0))
	_add_figure(TextFormat.line("Debt"), "−" + TextFormat.money(debt) if debt > 0
			else TextFormat.money(0), Palette.negative if debt > 0 else Palette.ink)
	var notes: Array = summary.get("notes", [])
	_notes.text = " · ".join(notes)
	_notes.visible = not notes.is_empty()
	UiKit.clear(_books)
	var title := TextFormat.line("Where my money goes")
	_books.accessibility_name = title
	UiKit.list_row(_books, Icons.art_slot("scroll", ACTION_ICON, ICON_SLOT), title, "",
			Icons.line_rect("chevron", 16, Palette.accent_text), ACTION_HEIGHT)
	UiKit.clear(_assets)
	_assets.add_theme_constant_override("separation", Palette.px(GROUP_GAP))
	var groups: Array = summary.get("groups", [])
	for group: Dictionary in groups:
		if group.has("shares"):
			var shares := SharesSection.new(group["shares"])
			shares.picked.connect(share_picked.emit)
			shares.seen.connect(shares_seen.emit)
			_assets.add_child(shares)
		elif group.has("things"):
			var things := ThingsSection.new(group["things"])
			things.picked.connect(share_picked.emit)
			things.pets_picked.connect(pets_picked.emit)
			_assets.add_child(things)
		else:
			_assets.add_child(_group(group))
	_assets_section.visible = not groups.is_empty()
	UiKit.clear(_list)
	_list.columns = 1 if actions.is_empty() else 2  # the note needs the full width to wrap
	if actions.is_empty():
		var note := UiKit.label(String(summary.get("closed", "")), &"Caption", true)
		note.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_list.add_child(note)
		return
	for a in actions:
		_list.add_child(_action_row(a))


## "▲" up, "▼" down: the arrow says it without the colour.
static func _arrow(trend: int) -> String:
	return "▲" if trend >= 0 else "▼"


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


# A heading ("Investments", with a note such as "▲ $240 this year" on the right) over its rows.
func _group(group: Dictionary) -> Control:
	var box := UiKit.vbox(4)
	var head := UiKit.hbox(8)
	var title := UiKit.section(group["title"])
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	var note := String(group.get("note", ""))
	if not note.is_empty():
		head.add_child(UiKit.label(note, &"Small"))
	box.add_child(head)
	var rows: Array = group["rows"]
	for row: Dictionary in rows:
		box.add_child(_asset_row(row))
	return box


func _asset_row(row: Dictionary) -> Control:
	var button := Button.new()
	var id := String(row["id"])
	var value: String = row["value"]
	var change := String(row["change"])
	var trend := int(row["trend"])
	var spoken: Array[String] = [String(row["name"]), String(row["sub"]), value]
	if not change.is_empty():
		spoken.append(change if trend == 0 else (TextFormat.line("up %s") if trend > 0
				else TextFormat.line("down %s")) % change)
	button.accessibility_name = ", ".join(spoken)
	var right := UiKit.hbox(8)
	var figures := UiKit.vbox(1)
	var amount := UiKit.label(value, &"Strong")
	amount.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	figures.add_child(amount)
	if not change.is_empty():
		var text := change if trend == 0 else "%s %s" % [_arrow(trend), change]
		var delta := UiKit.label(text, &"HintPlain" if trend == 0
				else &"HintGood" if trend > 0 else &"HintBad")
		delta.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		figures.add_child(delta)
	right.add_child(figures)
	if not id.is_empty():
		var chevron := Icons.line_rect("chevron", 16, Palette.accent_text)
		chevron.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		right.add_child(chevron)
	UiKit.list_row(button, Icons.art_slot(Icons.ASSETS.get(row["mark"], Icons.ART_FALLBACK),
			ASSET_ICON, ICON_SLOT), row["name"], row["sub"], right, ASSET_HEIGHT)
	if id.is_empty():
		button.focus_mode = Control.FOCUS_NONE
		button.mouse_filter = Control.MOUSE_FILTER_IGNORE  # shown, not pressed
	else:
		button.pressed.connect(asset_selected.emit.bind(id))
	return button
