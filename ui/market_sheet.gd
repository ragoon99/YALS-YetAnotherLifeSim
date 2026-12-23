class_name MarketSheet
extends RefCounted
## Builds the stock market sheet from Stocks.market_view(): the bank, the running price strip,
## this year's news to swipe, then every company with its last five years. Picks call on_pick
## with "company:<id>".

const ROW_HEIGHT := 52
const ICON := 34
const PRICE_WIDTH := 58
const CALM_SPAN := 0.25  # see PriceLine.least_span


static func header(view: Dictionary) -> Control:
	var box := UiKit.vbox(6)
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var top := UiKit.hbox(10)
	var title := UiKit.label(TextFormat.line("The market"), &"StatValue", true)
	title.name = "SheetTitle"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(title)
	top.add_child(ShopSheet.bank_chip(int(view["bank"])))
	box.add_child(top)
	# From edge to edge: past the sheet's side padding.
	var wide := MarginContainer.new()
	wide.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for side: String in ["margin_left", "margin_right"]:
		wide.add_theme_constant_override(side, -Palette.px(JournalTheme.SHEET_PAD))
	wide.add_child(PriceStrip.new(view["moves"]))
	box.add_child(wide)
	return box


static func build(view: Dictionary, on_pick: Callable) -> Control:
	var body := UiKit.vbox(12)
	body.name = "Market"
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var stories: Array[Dictionary] = view["news"]
	if not stories.is_empty():
		var card := StoryCard.new(stories)
		card.picked.connect(func(id: String) -> void: on_pick.call("company:" + id))
		body.add_child(card)
	var sections: Array[Dictionary] = view["sections"]
	for part in sections:
		var section := _section(part["title"], part["note"])
		for row: Dictionary in part["rows"]:
			section.add_child(_company(row, on_pick))
		body.add_child(section)
	return body


## "▲ $7" in green, "▼ $4" in red, or "Same".
static func delta(trend: int, amount: String) -> Label:
	var text := TextFormat.line("Same") if trend == 0 \
			else "%s %s" % ["▲" if trend > 0 else "▼", amount]
	var label := UiKit.label(text, &"StatLabel")
	label.add_theme_color_override("font_color", PriceLine.color_of(trend))
	return label


static func percent(value: int) -> Label:
	return delta(value, "%d%%" % absi(value))


## The same for a screen reader.
static func spoken(trend: int, amount: String) -> String:
	return TextFormat.line("Same") if trend == 0 else (TextFormat.line("up %s") if trend > 0
			else TextFormat.line("down %s")) % amount


static func i_own(shares: int) -> String:
	return TextFormat.line("I own none") if shares == 0 else TextFormat.line("I own %d") % shares


static func _section(title: String, note: String) -> VBoxContainer:
	var box := UiKit.vbox(0)
	var head := UiKit.hbox(8)
	var name := UiKit.section(title)
	name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(name)
	if not note.is_empty():
		head.add_child(UiKit.label(note, &"Caption"))
	box.add_child(head)
	return box


static func _company(row: Dictionary, on_pick: Callable) -> Button:
	var id := String(row["id"])
	var change := int(row["percent"])
	var price := TextFormat.money(row["price"])
	var end := UiKit.hbox(10)
	var past: Array[int] = row["past"]
	var is_new := bool(row["new"])
	if not is_new:
		var line := PriceLine.spark(past, change)
		line.least_span = CALM_SPAN if row["calm"] else 0.0
		end.add_child(line)
	var figures := UiKit.vbox(0)
	figures.custom_minimum_size.x = Palette.px(PRICE_WIDTH)
	var told := UiKit.label(TextFormat.line("New"), &"StatLabel") if is_new else percent(change)
	if is_new:
		told.add_theme_color_override("font_color", Palette.accent_text)
	var labels: Array[Label] = [UiKit.label(price, &"Strong"), told]
	for label in labels:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		figures.add_child(label)
	end.add_child(figures)
	end.add_child(Icons.line_rect("chevron", 16, Palette.accent_text))
	var button := Button.new()
	button.name = "Company_" + id
	button.accessibility_name = "%s, %s, %s, %s" % [row["name"], row["kind"], price,
			TextFormat.line("New") if is_new else spoken(change, "%d%%" % absi(change))]
	UiKit.list_row(button, Icons.company(id, row["mood"], ICON), row["name"], row["kind"], end,
			ROW_HEIGHT)
	button.pressed.connect(on_pick.bind("company:" + id))
	return button
