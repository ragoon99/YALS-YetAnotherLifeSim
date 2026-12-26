class_name AuctionSheets
extends RefCounted
## The auction's sheets for EventModal.show_collection: this year's lots, the regulars and where
## to sell a piece. LeastSheet asks for the least I'd take, AuctionScreen is the room itself.
## Picks (after CollectionSheets.PICK): "auction", "regulars", "consign" (choose a piece to sell),
## "lot:<id>", "odd:<id>" (see CopySheets), "where:<id>", "least:<id>" and "put:<id>:<the least I'd take>".

const FACE := 60
const LOT := 56
const TALL := 0.86  # share of the screen


## view: Auction.lots_view(), with "rivals": id -> name. sold_name: what I sold this year.
static func lots(view: Dictionary, sold_name: String, on_pick: Callable) -> Dictionary:
	var body := CollectionSheets.sheet_body()
	var list: Array = view["lots"]
	var open := int(view["open"])
	var top := UiKit.hbox(10)
	var title := CollectionSheets.sheet_title(TextFormat.line("The auction"),
			TextFormat.line("All sold. Mr Klonk is back next year") if open == 0
			else TextFormat.line("Once a year") if open == list.size()
			else TextFormat.line("%d of %d lots still to come") % [open, list.size()])
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(title)
	top.add_child(ShopSheet.bank_chip(view["bank"]))
	body.add_child(top)
	body.add_child(CollectionSheets.speech(view["says"], "auction/klonk",
			"Mr Klonk, the auctioneer"))
	var box := UiKit.vbox(8)
	for lot: Dictionary in list:
		box.add_child(_lot(lot, view["rivals"], on_pick))
	body.add_child(box)
	var rows := UiKit.vbox(0)
	var sale: Dictionary = view["sale"]
	var note := TextFormat.line("One piece a year. The house keeps 10%")
	if not sale.is_empty():
		note = (TextFormat.line("This came home: %s. Next chance next year") if sale["home"]
				else TextFormat.line("Sold: %s. Next chance next year")) % sold_name
	elif view["waits"]:
		note = TextFormat.line("My last sale isn't over yet. Next chance next year")
	elif not bool(view["can_sell"]):
		note = TextFormat.line("I have nothing to sell yet")
	var sell := CollectionSheets.pick_row("tag", TextFormat.line("Sell something of mine"), note,
			"consign", on_pick)
	sell.disabled = not bool(view["can_sell"])
	rows.add_child(sell)
	rows.add_child(CollectionSheets.pick_row("glass", TextFormat.line("The regulars"),
			TextFormat.line("Who bids on what, and when they stop"), "regulars", on_pick))
	body.add_child(rows)
	return {"body": body, "buttons": [] as Array[Button], "share": TALL}


static func regulars(rivals: Array[Dictionary], on_pick: Callable) -> Dictionary:
	var body := CollectionSheets.sheet_body()
	body.add_child(CollectionSheets.sheet_title(TextFormat.line("The regulars"),
			TextFormat.line("Two or three of them want each lot")))
	var list := UiKit.vbox(0)
	for rival in rivals:
		var line := ColorRect.new()
		line.color = Palette.line
		line.custom_minimum_size.y = 2
		line.mouse_filter = Control.MOUSE_FILTER_IGNORE
		list.add_child(line)
		var row := UiKit.hbox(14)
		row.custom_minimum_size.y = Palette.px(96)
		row.add_child(Icons.art_rect("auction/" + String(rival["id"]), FACE))
		var words := UiKit.vbox(1)
		words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		words.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		for part: Array in [["full", &"Strong"], ["wants", &"Caption"], ["habit", &"StoryText"],
				["jump", &"Caption"]]:
			words.add_child(UiKit.label(TextFormat.line(String(rival[part[0]])),
					part[1] as StringName, true))
		row.add_child(words)
		list.add_child(row)
	body.add_child(list)
	return {"body": body, "share": TALL, "buttons": [CollectionSheets.pick_button(
			TextFormat.line("Back to the lots"), "auction", on_pick)] as Array[Button]}


## Odile today or the auction. mine: Collecting.piece_view(), least: Auction.least_view(),
## can_sell: this year's turn isn't used up.
static func where(mine: Dictionary, least: Dictionary, can_sell: bool,
		on_pick: Callable) -> Dictionary:
	if mine["copy"]:
		return _where_copy(mine, least, can_sell, on_pick)
	var body := CollectionSheets.sheet_body()
	var have := int(mine["have"])
	body.add_child(CollectionSheets.sheet_title(TextFormat.line("Where shall I sell it?"),
			TextFormat.line("%s would be down to %d of %d.") % [mine["set_name"], have - 1,
			Valuables.SET_SIZE] if have >= Collecting.SHOW_SET_FROM else ""))
	body.add_child(piece(least))
	var box := UiKit.vbox(8)
	var id := String(mine["id"])
	box.add_child(_way("valuables/odile", "Odile", TextFormat.line("Today, no surprises"),
			TextFormat.money(mine["sell"]), TextFormat.line("in my hand"), "sell:" + id, on_pick))
	var auction := _way("auction/klonk", TextFormat.line("The auction"),
			TextFormat.line("The regulars decide") if can_sell
			else TextFormat.line("One piece a year, and I've had my turn"),
			Collecting.money_span(Auction.my_share(least["fair"]),
					Auction.my_share(least["proud"])),
			TextFormat.line("if it sells, after 10%"), "least:" + id, on_pick)
	auction.disabled = not can_sell
	box.add_child(auction)
	body.add_child(box)
	return {"body": body, "buttons": [CollectionSheets.pick_button(TextFormat.line("Keep it"),
			"piece:" + id, on_pick, &"ChoiceButton")] as Array[Button]}


# A copy I know about: as what it is, or as a lie.
static func _where_copy(mine: Dictionary, least: Dictionary, can_sell: bool,
		on_pick: Callable) -> Dictionary:
	var body := CollectionSheets.sheet_body()
	var id := String(mine["id"])
	body.add_child(CollectionSheets.sheet_title(TextFormat.line("Where shall I sell the copy?"),
			TextFormat.line("I know. Nobody else does")))
	body.add_child(thing(id, mine["name"], TextFormat.line("A copy, worth %s · paid %s")
			% [TextFormat.money(mine["amount"]), TextFormat.money(mine["paid"])]))
	var box := UiKit.vbox(8)
	box.add_child(_way("valuables/odile", TextFormat.line("Odile, as a copy"),
			TextFormat.line("For her window. No questions"), TextFormat.money(mine["sell"]),
			TextFormat.line("in my hand"), "do:sell:" + id, on_pick))
	var auction := _way("auction/klonk", TextFormat.line("The auction, as a real one"),
			TextFormat.line("A lie, and a crime. The buyer may have it checked") if can_sell
			else TextFormat.line("One piece a year, and I've had my turn"),
			Collecting.money_span(Auction.my_share(least["fair"]),
					Auction.my_share(least["proud"])),
			TextFormat.line("after 10%"), "least:" + id, on_pick,
			&"HintBad" if can_sell else &"Small")
	auction.disabled = not can_sell
	box.add_child(auction)
	body.add_child(box)
	return {"body": body, "buttons": [CollectionSheets.pick_button(TextFormat.line("Keep it"),
			"piece:" + id, on_pick, &"ChoiceButton")] as Array[Button]}


## The piece a sheet is about. least: Auction.least_view().
static func piece(least: Dictionary) -> HBoxContainer:
	if int(least["paid"]) == 0:  # a present, or a find
		return thing(least["id"], least["name"], (TextFormat.line("Worth %s") if least["known"]
				else TextFormat.line("I guess %s")) % least["guess"])
	return thing(least["id"], least["name"], (TextFormat.line("Worth %s, paid %s") if least["known"]
			else TextFormat.line("I guess %s, paid %s"))
			% [least["guess"], TextFormat.money(least["paid"])])


## A picture with a name and a small line beside it.
static func thing(icon: String, name: String, sub: String) -> HBoxContainer:
	var row := UiKit.hbox(14)
	row.add_child(Icons.valuable(icon, 76))
	var words := UiKit.vbox(2)
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	words.add_child(UiKit.label(name, &"Strong", true))
	words.add_child(UiKit.label(sub, &"Caption", true))
	row.add_child(words)
	return row


## view: Auction.result_view(). Its button is the screen's.
static func result(view: Dictionary, icon_size: int) -> VBoxContainer:
	var body := CollectionSheets.sheet_body()
	var above := Control.new()
	above.mouse_filter = Control.MOUSE_FILTER_IGNORE
	body.add_child(above)
	body.add_child(Icons.art_rect(view["art"], icon_size))
	var title := UiKit.label(view["title"], &"BigNumber", true)
	title.name = "SheetTitle"
	var text := UiKit.label(view["text"], &"StoryText", true)
	for label: Label in [title, text]:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		body.add_child(label)
	var facts := UiKit.vbox(0)
	for fact: Array in view["facts"]:
		facts.add_child(CollectionSheets.fact(fact[0], CollectionSheets.value_label(fact[1])
				if fact.size() < 3 else MarketSheet.delta(int(fact[2]), fact[1])))
	body.add_child(facts)
	return body


# A boxed row: picture, name, kind and my guess; on the right the price and whose it is.
static func _lot(lot: Dictionary, names: Dictionary, on_pick: Callable) -> Button:
	var result: Dictionary = lot["result"]
	var closed := bool(lot["closed"])  # an expert says it's a copy
	var gone := not result.is_empty() or closed
	var short := int(lot["short_by"])
	var price := TextFormat.line("from %s") % TextFormat.money(lot["start"])
	var note := TextFormat.line("%s short") % TextFormat.money(short) if short > 0 \
			else TextFormat.line("★ Fills my set") if lot["fills"] else ""
	var good := short == 0
	var odd := String(lot["odd"])
	if closed:
		note = TextFormat.line("✕ Copy")
		good = false
	elif gone:
		price = TextFormat.money(result["price"]) if int(result["price"]) > 0 \
				else TextFormat.line("Unsold")
		good = result["who"] == Auction.ME
		note = TextFormat.line("✓ Mine") if good else "" if String(result["who"]).is_empty() \
				else TextFormat.line("%s has it") % names[result["who"]]
	var button := Button.new()
	button.name = "Lot_" + String(lot["id"])
	button.mouse_filter = Control.MOUSE_FILTER_PASS
	button.accessibility_name = ", ".join([lot["name"], lot["sub"], price]
			+ [note, odd].filter(func(text: String) -> bool: return not text.is_empty()))
	var content := UiKit.card_button(button, &"ChoiceButton", 88, 8, 6)
	UiKit.fit_height(button, content, 88, 6)
	var picture := Icons.valuable(lot["id"], LOT)
	content.add_child(picture)
	var words := UiKit.vbox(0)
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var title := UiKit.label(lot["name"], &"RowTitle", true)
	words.add_child(title)
	words.add_child(UiKit.label(lot["sub"], &"Small", true))
	words.add_child(UiKit.label((TextFormat.line("Worth %s") if lot["known"]
			else TextFormat.line("I guess %s")) % lot["guess"], &"Small", true))
	if not odd.is_empty():
		words.add_child(UiKit.label(odd, &"Warning", true))
	content.add_child(words)
	var amount := UiKit.label(price, &"Strong")
	content.add_child(_figures(amount, note, &"HintGood" if good
			else &"HintBad" if closed else &"Small"))
	if gone or short > 0:
		button.disabled = true
		button.focus_mode = Control.FOCUS_NONE
		if not (gone and good):
			picture.modulate.a = ShopSheet.FADE
		for label: Label in [title, amount]:
			label.add_theme_color_override("font_color", Palette.muted)
	else:
		button.pressed.connect(on_pick.bind(CollectionSheets.PICK + ("odd:" if lot["ask"] else "lot:")
				+ String(lot["id"])))
	return button


static func _way(face: String, who: String, sub: String, amount: String, note: String, pick: String,
		on_pick: Callable, sub_look := &"Small") -> Button:
	var button := Button.new()
	button.name = "Pick_" + pick.replace(":", "_")
	button.accessibility_name = ", ".join([who, sub, amount, note])
	var content := UiKit.card_button(button, &"ChoiceButton", 84, 10, 8)
	UiKit.fit_height(button, content, 84, 8)
	content.add_child(Icons.art_rect(face, 56))
	var words := UiKit.vbox(0)
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	words.add_child(UiKit.label(who, &"RowTitle", true))
	words.add_child(UiKit.label(sub, sub_look, true))
	content.add_child(words)
	content.add_child(_figures(UiKit.label(amount, &"Strong"), note, &"Small"))
	button.pressed.connect(on_pick.bind(CollectionSheets.PICK + pick))
	return button


static func _figures(amount: Label, note: String, look: StringName) -> VBoxContainer:
	var figures := UiKit.vbox(0)
	figures.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	figures.add_child(amount)
	if not note.is_empty():
		figures.add_child(UiKit.label(note, look))
	for label: Label in figures.get_children():
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	return figures
