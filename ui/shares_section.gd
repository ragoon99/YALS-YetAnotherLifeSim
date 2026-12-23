class_name SharesSection
extends VBoxContainer
## My shares on the Assets tab: what they're worth, their last five years (the new year draws
## itself the first time I look), each company I own, this year's dividends and the market.

signal picked(pick: String)
## The new year's piece of the line has been seen.
signal seen

const ICON := 36
const ACTION_ICON := 28
const CHART_HEIGHT := 132

var _line: PriceLine
var _is_new := false


## view: from Stocks.shares_view().
func _init(view: Dictionary) -> void:
	name = "Shares"
	add_theme_constant_override("separation", 0)
	var gain := int(view["gain"])
	add_child(UiKit.section(TextFormat.line("My shares")))
	var worth := UiKit.hbox(10)
	worth.add_child(UiKit.label(TextFormat.money(view["total"]), &"BigNumber"))
	var past: Array[int] = view["past"]
	var change := MarketSheet.percent(roundi(100.0 * gain / maxi(1, past[-2])))
	change.theme_type_variation = &"Strong"
	worth.add_child(change)
	worth.add_child(UiKit.label(TextFormat.line("this year"), &"Caption"))
	for part: Control in worth.get_children():
		part.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	add_child(worth)
	var ages: Array[int] = view["ages"]
	var marks: Array[String] = ["", "", "", "", ("+" if gain >= 0 else "−")
			+ TextFormat.money(absi(gain))]
	_line = PriceLine.chart(past, ages, marks, Palette.accent_text, PriceLine.color_of(gain),
			CHART_HEIGHT)
	_line.accessibility_name = TextFormat.line("My shares: %s last year, %s now") % [
			TextFormat.money(past[-2]), TextFormat.money(past[-1])]
	add_child(_line)
	_is_new = bool(view["new"])
	for row: Dictionary in view["rows"]:
		add_child(_holding(row))
	if int(view["paid"]) > 0:
		add_child(_action("coin", TextFormat.line("%s paid into the bank")
				% TextFormat.money(view["paid"]),
				TextFormat.line("Dividends this year: %s") % view["payers"], ""))
	add_child(_action("search", TextFormat.line("The market"),
			TextFormat.line("%d to choose from · %d made the news")
			% [int(view["listed"]), int(view["news"])], "market"))


func _ready() -> void:
	visibility_changed.connect(_look)
	_look.call_deferred()


func _look() -> void:
	if _is_new and is_inside_tree() and is_visible_in_tree():
		_is_new = false
		_line.draw_last()
		seen.emit()


func _holding(row: Dictionary) -> Button:
	var shares := int(row["shares"])
	var worth := TextFormat.money(row["worth"])
	var gain := int(row["gain"])
	var figures := UiKit.vbox(0)
	var labels: Array[Label] = [UiKit.label(worth, &"Strong"),
			MarketSheet.delta(gain, TextFormat.money(absi(gain)))]
	for label in labels:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		figures.add_child(label)
	var end := UiKit.hbox(8)
	end.add_child(figures)
	end.add_child(Icons.line_rect("chevron", 16, Palette.accent_text))
	var each := TextFormat.line("%s · %s each") % [Stocks.shares_text(shares, row["unit"]),
			TextFormat.money(row["price"])]
	var button := Button.new()
	button.name = "Holding_" + String(row["id"])
	button.accessibility_name = "%s, %s, %s, %s" % [row["name"], each, worth,
			MarketSheet.spoken(gain, TextFormat.money(absi(gain)))]
	UiKit.list_row(button, Icons.company(row["id"], row["mood"], ICON), row["name"], each, end, 56)
	button.pressed.connect(picked.emit.bind("company:" + String(row["id"])))
	return button


# pick: "" for a row that only tells something.
func _action(icon: String, title: String, sub: String, pick: String) -> Button:
	var button := Button.new()
	button.accessibility_name = "%s, %s" % [title, sub]
	var parts := UiKit.list_row(button, Icons.art_slot(icon, ACTION_ICON, ICON), title, sub,
			null if pick.is_empty() else Icons.line_rect("chevron", 16, Palette.accent_text), 52)
	(parts["sub"] as Label).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	(parts["sub"] as Label).text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
	if pick.is_empty():
		button.name = "Dividends"
		button.focus_mode = Control.FOCUS_NONE
		button.mouse_filter = Control.MOUSE_FILTER_IGNORE
	else:
		button.name = "MarketRow"
		button.pressed.connect(picked.emit.bind(pick))
	return button
