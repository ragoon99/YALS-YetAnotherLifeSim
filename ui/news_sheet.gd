class_name NewsSheet
extends RefCounted
## Builds the World news sheet: this year's headline on top, then the ones from earlier in my
## life, newest first, with what the big ones did to me.

const YEAR_WIDTH := 52
const COMPANY_ICON := 40


## The newspaper, "World news" and how the economy is doing.
static func header(state: GameState) -> Control:
	var box := UiKit.vbox(10)
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var row := UiKit.hbox(12)
	row.add_child(Icons.art_slot("news", 40, 40))
	var text := UiKit.vbox(2)
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var title := UiKit.label(TextFormat.line("World news"), &"StatValue")
	title.name = "PersonName"
	text.add_child(title)
	text.add_child(UiKit.label("%d · %s" % [state.year, _economy(state)], &"Caption", true))
	row.add_child(text)
	box.add_child(row)
	var rules := UiKit.vbox(1)
	for i in 2:
		var rule := ColorRect.new()
		rule.color = Palette.ink
		rule.custom_minimum_size.y = Palette.px(1)
		rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
		rules.add_child(rule)
	box.add_child(rules)
	return box


## on_pick gets "company:<id>" for a story about one.
static func build(state: GameState, on_pick: Callable) -> Control:
	var body := UiKit.vbox(14)
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var list := Headlines.told(state)
	if not list.is_empty() and int(list[0]["age"]) == state.player.age:
		body.add_child(_this_year(list[0]))
		list = list.slice(1)
	if Stocks.can_trade(state) and not state.finances.stocks.news.is_empty():
		body.add_child(_companies(state, on_pick))
	if list.is_empty():
		return body
	var earlier := UiKit.vbox(6)
	earlier.name = "Earlier"
	earlier.add_child(UiKit.section(TextFormat.line("Earlier in my life")))
	var rows := UiKit.vbox(9)
	for entry in list:
		rows.add_child(_rule())
		rows.add_child(_row(state, entry))
	earlier.add_child(rows)
	body.add_child(earlier)
	return body


## What a big headline did: chips for entry["changes"] (see WorldSystem.apply_shock).
static func changes(entry: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var all: Dictionary = entry.get("changes", {})
	for key: String in all:
		var amount := int(all[key])
		if amount == 0:
			continue
		var shown := ("+" if amount > 0 else "−")
		var text := ""
		match key:
			"investments":
				text = TextFormat.line("My investments %s") \
						% (shown + TextFormat.money(absi(amount)))
			"housing":
				text = TextFormat.line("Home prices %s") % ("%s%d%%" % [shown, absi(amount)])
			"happiness":
				text = "%s %s%d" % [TextFormat.line("Happy"), shown, absi(amount)]
			_:
				text = "%s %s%d" % [TextFormat.line(key.capitalize()), shown, absi(amount)]
		out.append({"kind": "positive" if amount > 0 else "negative", "text": text})
	return out


static func _this_year(entry: Dictionary) -> Control:
	var box := UiKit.vbox(6)
	box.name = "ThisYear"
	box.add_child(UiKit.section(TextFormat.line("This year")))
	var text := String(entry["text"])
	var headline := Headlines.first_sentence(text)
	box.add_child(UiKit.label(headline, &"NewsHeadline", true))
	var rest := Headlines.after_first(text)
	if not rest.is_empty():
		box.add_child(UiKit.label(rest, &"CardText", true))
	_add_chips(box, entry)
	return box


static func _companies(state: GameState, on_pick: Callable) -> Control:
	var box := UiKit.vbox(0)
	box.name = "Companies"
	var head := UiKit.hbox(8)
	var title := UiKit.section(TextFormat.line("Company news"))
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	head.add_child(UiKit.label(TextFormat.line("Could move prices next year"), &"Caption"))
	box.add_child(head)
	for story in Stocks.news(state, state.assets):
		var shares := int(story["shares"])
		var own := TextFormat.line("I own none") if shares == 0 \
				else TextFormat.line("I own %s") % Stocks.shares_text(shares)
		var button := Button.new()
		button.name = "Story_" + String(story["id"])
		button.accessibility_name = story["text"]
		var parts := UiKit.list_row(button, Icons.company(story["id"], story["mood"], COMPANY_ICON),
				story["text"], "%s · %s" % [TextFormat.money(story["price"]), own],
				Icons.line_rect("chevron", 16, Palette.accent_text), 60)
		(parts["title"] as Label).theme_type_variation = &"CardText"
		button.pressed.connect(on_pick.bind("company:" + String(story["id"])))
		box.add_child(button)
	return box


# "2025, Age 33" beside its headline.
static func _row(state: GameState, entry: Dictionary) -> Control:
	var row := UiKit.hbox(12)
	var age := int(entry["age"])
	var when := UiKit.vbox(0)
	when.custom_minimum_size.x = Palette.px(YEAR_WIDTH)
	when.add_child(UiKit.label(str(state.year - state.player.age + age), &"StatLabel"))
	when.add_child(UiKit.label(TextFormat.line("Age %d") % age, &"Caption"))
	row.add_child(when)
	var what := UiKit.vbox(6)
	what.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	what.add_child(UiKit.label(entry["text"], &"CardText", true))
	_add_chips(what, entry)
	row.add_child(what)
	return row


static func _add_chips(box: Control, entry: Dictionary) -> void:
	var list := changes(entry)
	if list.is_empty():
		return
	var flow := HFlowContainer.new()
	flow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for side: String in ["h_separation", "v_separation"]:
		flow.add_theme_constant_override(side, Palette.px(6))
	UiKit.chips(flow, list)
	box.add_child(flow)


static func _rule() -> ColorRect:
	var rule := ColorRect.new()
	rule.color = Palette.line
	rule.custom_minimum_size.y = 2
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return rule


static func _economy(state: GameState) -> String:
	match state.world.economy:
		World.BOOM:
			return TextFormat.line("the economy is booming")
		World.RECESSION:
			return TextFormat.line("the economy is in a recession")
	return TextFormat.line("the economy is steady")
