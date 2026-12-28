class_name CollectionSheets
extends RefCounted
## Builds the sheets about the collection for EventModal.show_collection, from Collecting's views:
## one piece, the dealer, a sale, an expert's look, a full set, a burglary and what was left to me.
## Each is {"body": Control, "buttons": Array[Button]}. on_pick gets PICK plus "shelves", "dealer",
## "offer" (what to sell her), "piece:<id>", "sell:<id>", "where:<id>" (sell her or at the auction),
## "close" or "do:<verb>:<id>" (see Collecting.act). More are in ThingsSheets, CopySheets,
## AuctionSheets, FleaSheet and WillSheets.

const PICK := "valuables:"
const SLOT := 36
const ROW_ICON := 30
const FACT_HEIGHT := 38
const PIECE := 92
const OFFER := 56
const CHART_HEIGHT := 108


static func pieces_text(count: int) -> String:
	return TextFormat.line("1 piece") if count == 1 else TextFormat.line("%d pieces") % count


## An open row with one of the collection's icons, a title and a line that may wrap.
static func action(icon: String, title: String, sub: String, slot := SLOT,
		size := ROW_ICON) -> Button:
	var button := Button.new()
	button.accessibility_name = "%s, %s" % [title, sub]
	var parts := UiKit.list_row(button, Icons.art_slot("valuables/" + icon, size, slot), title, sub,
			Icons.line_rect("chevron", 16, Palette.accent_text), 52)
	var line := parts["sub"] as Label
	line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	line.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
	return button


## Where the way to the dealer would be, while I'm in prison.
static func no_dealer() -> Label:
	var label := UiKit.label(TextFormat.line("I can't visit the dealer right now."), &"Caption",
			true)
	label.name = "NoDealer"
	return label


## "What shall I sell?": my shelves, and a tap sells the piece. section: Collecting.section_view(),
## list: Collecting.shelves(). selling: what a tap picks, "sell" (to Odile) or "least" (auction).
static func choose(section: Dictionary, list: Array[Dictionary], selling: String,
		on_pick: Callable) -> Dictionary:
	var body := sheet_body()
	body.add_child(sheet_title(TextFormat.line("What shall I sell?"), TextFormat.line("%s, worth %s")
			% [pieces_text(section["count"]), section["worth"]]))
	add_shelves(body, list, selling, on_pick)
	return {"body": body, "buttons": [] as Array[Button]}


## My shelves, one per kind. tap: what a piece picks. gifts: for my will, piece id -> who gets it;
## a full set then goes to one person.
static func add_shelves(body: Control, list: Array[Dictionary], tap: String, on_pick: Callable,
		gifts := {}) -> void:
	var guessed := false
	for shelf in list:
		var box := UiKit.vbox(2)
		var items: Array[Dictionary] = []
		var first := ""
		for item: Dictionary in shelf["items"]:
			if item.has("missing"):
				var where := String(item["where"])
				items.append({"icon": "gap", "text": TextFormat.line("Missing") if where.is_empty()
						else TextFormat.line("Flea market") if where == "flea"
						else TextFormat.line("From 18"),
						"color": Palette.muted})
				continue
			var id := String(item["id"])
			first = id if first.is_empty() else first
			guessed = guessed or not bool(item["known"])
			var stand := {
				"icon": id, "text": item["short"],
				"spoken": "%s, %s, %s" % [item["name"], item["sub"], item["value"]],
				# Selling a copy at the auction starts with the warning.
				"pick": PICK + ("where" if item["copy"] and tap == "least" else tap) + ":" + id,
			}
			if gifts.has(id) and not shelf["full"]:
				stand["extra"] = "✓ " + String(gifts[id])
				stand["extra_color"] = Palette.positive
			elif item["copy"]:
				stand["extra"] = TextFormat.line("✕ Copy")
				stand["extra_color"] = Palette.negative
			items.append(stand)
		if tap == "who" and shelf["full"]:
			box.add_child(_set_head(shelf["title"], first, String(gifts.get(first, "")), on_pick))
		else:
			box.add_child(head(shelf["title"], shelf["note"] if tap != "who" else ""))
		box.add_child(Shelf.new(items, on_pick))
		body.add_child(box)
	if guessed:
		body.add_child(UiKit.label(TextFormat.line(
				"~ is my guess. An expert has priced the ones without it."), &"Caption", true))


## A heading with a small note at its right end, below it when there's no room.
static func head(title: String, note: String) -> HFlowContainer:
	var row := HFlowContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("h_separation", Palette.px(12))
	var name := UiKit.section(title)
	name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(name)
	if not note.is_empty():
		row.add_child(UiKit.label(note, &"Small"))
	return row


# A full set stays together: the button beside its name gives all of it away.
static func _set_head(title: String, id: String, to: String, on_pick: Callable) -> HFlowContainer:
	var row := head(title, "")
	var button := Button.new()
	button.name = "Set_" + id
	button.theme_type_variation = &"TextButton"
	button.text = TextFormat.line("Give the whole set") if to.is_empty() \
			else TextFormat.line("✓ %s gets the set") % to
	button.custom_minimum_size.y = Palette.px(48)
	button.mouse_filter = Control.MOUSE_FILTER_PASS
	button.pressed.connect(on_pick.bind(PICK + "who:" + id))
	row.add_child(button)
	return row


## view: Collecting.piece_view(). done: what just happened to it ("" for nothing).
static func piece(view: Dictionary, done: String, on_pick: Callable) -> Dictionary:
	var body := sheet_body()
	var top := UiKit.hbox(16)
	top.add_child(Icons.valuable(view["id"], PIECE))
	var words := UiKit.vbox(2)
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var title := UiKit.label(view["name"], &"StatValue", true)
	title.name = "SheetTitle"
	words.add_child(title)
	words.add_child(UiKit.label(view["set"], &"Caption", true))
	var worth := HFlowContainer.new()
	worth.mouse_filter = Control.MOUSE_FILTER_IGNORE
	worth.add_theme_constant_override("h_separation", Palette.px(8))
	worth.add_child(UiKit.label(view["value"], &"Strong"))
	var change := int(view["change"])
	if change != 0:
		worth.add_child(MarketSheet.delta(change, TextFormat.money(absi(change))))
	words.add_child(worth)
	if view["copy"]:
		words.add_child(UiKit.label(TextFormat.line("✕ Copy"), &"HintBad"))
	top.add_child(words)
	body.add_child(top)
	if not done.is_empty():
		var told := UiKit.label(done, &"HintGood", true)
		told.name = "Done"
		body.add_child(told)
	var family: Array = view["family"]
	if not family.is_empty():
		body.add_child(_family(family, int(view["heirloom"])))
	else:
		_add_past(body, view)
		body.add_child(UiKit.label(view["story"], &"StoryText", true))
	var facts := UiKit.vbox(0)
	facts.add_child(fact(TextFormat.line("Condition"), _condition(int(view["condition"]))))
	var giver: Dictionary = view["giver"]
	if not giver.is_empty():
		facts.add_child(PresentSheet.from_row(giver))
	elif family.is_empty():
		facts.add_child(fact(TextFormat.line("Paid"), value_label(paid_text(view))))
	if view["copy"]:
		facts.add_child(fact(TextFormat.line("As a real one"),
				value_label(TextFormat.money(view["as_real"]))))
	if not String(view["insured"]).is_empty():
		facts.add_child(fact(TextFormat.line("If stolen"), value_label(view["insured"])))
	body.add_child(facts)
	if view["copy"]:
		body.add_child(UiKit.label(TextFormat.line(
				"Nobody offers me the real one while this is on my shelf."), &"Caption", true))
	if not bool(view["can_act"]):
		return {"body": body, "buttons": [] as Array[Button]}
	var rows := UiKit.vbox(0)
	var id := String(view["id"])
	var bank := int(view["bank"])
	if int(view["expert"]) > 0:
		rows.add_child(_paid_row("glass", TextFormat.line("Ask an expert"),
				TextFormat.line("%s · tells me the exact value, and if it's real"),
				int(view["expert"]), bank, "do:expert:" + id, on_pick))
	if int(view["restore"]) > 0:
		rows.add_child(_paid_row("brush", TextFormat.line("Restore it"),
				TextFormat.line("%s · worn to good") if int(view["condition"]) == 0
				else TextFormat.line("%s · good to mint"),
				int(view["restore"]), bank, "do:restore:" + id, on_pick))
	if bool(view["can_play"]):
		rows.add_child(pick_row("play", TextFormat.line("Play with it"),
				TextFormat.line("Good for me, not always for its condition"), "do:play:" + id, on_pick))
	var where := bool(view["at_auction"])
	rows.add_child(pick_row("tag", TextFormat.line("Sell it"),
			TextFormat.line("The family would never let me forget it") if not family.is_empty()
			else TextFormat.line("To Odile today, or at the auction") if where
			else TextFormat.line("Odile would pay %s") % TextFormat.money(view["sell"]),
			("where:" if where else "sell:") + id, on_pick))
	body.add_child(rows)
	return {"body": body, "buttons": [] as Array[Button]}


## "₽520 at 34". view: Collecting.piece_view().
static func paid_text(view: Dictionary) -> String:
	var paid := TextFormat.money(view["paid"])
	return paid if int(view["got"]) < 0 \
			else TextFormat.line("%s at %d") % [paid, int(view["got"])]


# How its worth went, as a line.
static func _add_past(body: Control, view: Dictionary) -> void:
	var past: Array[int] = view["past"]
	var ages: Array[int] = view["ages"]
	if past.size() < 2:
		return
	var marks: Array[String] = []
	marks.resize(past.size())
	var chart := PriceLine.chart(past, ages, marks, Palette.accent_text,
			PriceLine.color_of(past[-1] - past[-2]), CHART_HEIGHT)
	chart.accessibility_name = TextFormat.line("What it was worth: from %s to %s") % [
			TextFormat.money(past[0]), TextFormat.money(past[-1])]
	body.add_child(chart)


# Everybody who had an heirloom, me last, joined by a line. list: Heirlooms.story().
static func _family(list: Array, percent: int) -> VBoxContainer:
	var box := UiKit.vbox(0)
	box.name = "Family"
	box.add_child(head(TextFormat.line("In the family"),
			TextFormat.line("Heirloom · worth %d%% more") % percent))
	for i in list.size():
		var owner: Dictionary = list[i]
		var row := UiKit.hbox(12)
		var side := UiKit.vbox(0)
		side.add_child(Portrait.rect(owner["person"] as LifeCharacter, 40, int(owner["back"]) == 0))
		if i < list.size() - 1:
			var line := ColorRect.new()
			line.color = Palette.line
			line.custom_minimum_size = Vector2(Palette.px(2), Palette.px(8))
			line.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
			line.size_flags_vertical = Control.SIZE_EXPAND_FILL
			line.mouse_filter = Control.MOUSE_FILTER_IGNORE
			side.add_child(line)
		row.add_child(side)
		var words := UiKit.vbox(0)
		words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var who := HFlowContainer.new()
		who.mouse_filter = Control.MOUSE_FILTER_IGNORE
		who.add_theme_constant_override("h_separation", Palette.px(6))
		who.add_child(UiKit.label(owner["who"], &"RowTitle"))
		who.add_child(UiKit.label(owner["years"], &"Small"))
		words.add_child(who)
		words.add_child(UiKit.label(owner["line"], &"StoryText", true))
		row.add_child(words)
		box.add_child(row)
	return box


## offers: Collecting.offers(). can_sell: I have something to sell her.
static func dealer(offers: Array[Dictionary], says: String, bank: int, can_sell: bool,
		on_pick: Callable) -> Dictionary:
	var body := sheet_body()
	var top := UiKit.hbox(10)
	var title := sheet_title(TextFormat.line("The dealer"), TextFormat.line("New things every year"))
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(title)
	top.add_child(ShopSheet.bank_chip(bank))
	body.add_child(top)
	body.add_child(speech(says))
	var list := UiKit.vbox(8)
	for offer in offers:
		list.add_child(_offer(offer, on_pick))
	if offers.is_empty():
		list.add_child(UiKit.label(TextFormat.line("The shop is empty. She blames me."),
				&"Caption", true))
	body.add_child(list)
	if can_sell:
		body.add_child(pick_row("tag", TextFormat.line("Sell her something"),
				TextFormat.line("She pays less than it's worth, but today"), "offer", on_pick))
	return {"body": body, "buttons": [] as Array[Button]}


## view: Collecting.piece_view().
static func sale(view: Dictionary, says: String, on_pick: Callable) -> Dictionary:
	var body := sheet_body()
	body.add_child(sheet_title(TextFormat.line("Sell to Odile"),
			TextFormat.line("She has to make a living too")))
	var price := int(view["sell"])
	body.add_child(speech(TextFormat.line("I'll give you %s.") % TextFormat.money(price) + " " + says))
	var thing := UiKit.hbox(14)
	thing.add_child(Icons.valuable(view["id"], 76))
	var words := UiKit.vbox(2)
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	words.add_child(UiKit.label(view["name"], &"Strong", true))
	words.add_child(UiKit.label(TextFormat.line("Worth %s") % view["value"], &"Caption", true))
	thing.add_child(words)
	body.add_child(thing)
	var facts := UiKit.vbox(0)
	facts.add_child(fact(TextFormat.line("She pays"), value_label(TextFormat.money(price))))
	var giver: Dictionary = view["giver"]
	facts.add_child(PresentSheet.from_row(giver) if not giver.is_empty()
			else fact(TextFormat.line("I paid"), value_label(paid_text(view))))
	var made := price - int(view["paid"])
	facts.add_child(fact(TextFormat.line("That makes"),
			MarketSheet.delta(made, TextFormat.money(absi(made)))))
	body.add_child(facts)
	var have := int(view["have"])
	if have >= Collecting.SHOW_SET_FROM:
		body.add_child(UiKit.label(TextFormat.line("%s would be down to %d of %d.") % [
				view["set_name"], have - 1, Valuables.SET_SIZE], &"Caption", true))
	var id := String(view["id"])
	return {"body": body, "buttons": [
		pick_button(TextFormat.line("Keep it"), "piece:" + id, on_pick, &"ChoiceButton"),
		pick_button(TextFormat.line("Sell for %s") % TextFormat.money(price), "do:sell:" + id, on_pick),
	] as Array[Button]}


## view: Collecting.expert_view().
static func expert(view: Dictionary, on_pick: Callable) -> Dictionary:
	var body := sheet_body(10)
	var low := int(view["low"])
	var high := int(view["high"])
	var worth := UiKit.label(TextFormat.money(view["worth"]), &"BigNumber")
	worth.name = "ExpertWorth"
	var answer: Array[Control] = [worth, UiKit.label(TextFormat.line("✓ It's real"), &"HintGood"),
			UiKit.label("“%s”" % view["says"], &"StoryText", true),
			UiKit.label(TextFormat.line(
			"I know its exact value from now on, whatever the market does."), &"Caption", true)]
	body.add_child(ExpertLook.new(view["id"],
			float(int(view["worth"]) - low) / maxi(1, high - low), answer))
	var ends := UiKit.hbox(8)
	var from := UiKit.label(TextFormat.line("I guessed %s") % TextFormat.money(low), &"Caption")
	from.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ends.add_child(from)
	ends.add_child(UiKit.label(TextFormat.line("to %s") % TextFormat.money(high), &"Caption"))
	body.add_child(ends)
	var says := UiKit.label(TextFormat.line("The expert says"), &"Caption")
	for label: Label in [says] + answer:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		body.add_child(label)
	return {"body": body, "buttons": [
		pick_button(TextFormat.line("Back to the shelf"), "shelves", on_pick)] as Array[Button]}


## view: Collecting.set_view().
static func full_set(view: Dictionary, on_pick: Callable) -> Dictionary:
	var body := sheet_body()
	var items: Array[Dictionary] = []
	for id: String in view["ids"]:
		items.append({"icon": id, "text": ""})
	var shelf := Shelf.new(items)
	shelf.ready.connect(shelf.drop_in)
	var above := Control.new()  # for them to fall through
	above.custom_minimum_size.y = Palette.px(26)
	above.mouse_filter = Control.MOUSE_FILTER_IGNORE
	body.add_child(above)
	body.add_child(shelf)
	var title := UiKit.label(view["title"], &"StatValue", true)
	title.name = "SheetTitle"
	var text := UiKit.label(TextFormat.line("The set is full. I told a stranger on the bus."),
			&"StoryText", true)
	for label: Label in [title, text]:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		body.add_child(label)
	var facts := UiKit.vbox(0)
	facts.add_child(fact(TextFormat.line("One by one"), value_label(TextFormat.money(view["apart"]))))
	facts.add_child(fact(TextFormat.line("Together"),
			MarketSheet.delta(1, TextFormat.money(view["together"]))))
	facts.add_child(fact(TextFormat.line("Happiness"),
			UiKit.label("+%d" % Collecting.SET_HAPPINESS, &"HintGood")))
	body.add_child(facts)
	return {"body": body, "buttons": [
		pick_button(TextFormat.line("Admire them"), "shelves", on_pick)] as Array[Button]}


## What somebody left me, when my life with it begins. view: Heirlooms.left_view().
static func left(view: Dictionary, on_pick: Callable) -> Dictionary:
	var body := sheet_body()
	var items: Array[Dictionary] = []
	for id: String in view["icons"]:
		items.append({"icon": id, "text": ""})
	body.add_child(Shelf.new(items, Callable(), true))
	var title := UiKit.label(view["title"], &"StatValue", true)
	title.name = "SheetTitle"
	var text := UiKit.label(view["note"], &"StoryText", true)
	for label: Label in [title, text]:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		body.add_child(label)
	var facts := UiKit.vbox(0)
	for line: Array in view["facts"]:
		facts.add_child(fact(line[0], value_label(line[1])))
	facts.add_child(fact(TextFormat.line("As heirlooms"),
			MarketSheet.delta(1, "%d%%" % Heirlooms.PERCENT)))
	body.add_child(facts)
	return {"body": body, "buttons": [pick_button(TextFormat.line("Put them all on my shelves")
			if int(view["count"]) > 1 else TextFormat.line("Put it on my shelf"), "shelves",
			on_pick)] as Array[Button]}


## stolen: from Collection. left: ids of up to two pieces still here. cover: {} or {"on", "cost"}.
static func burglary(stolen: Dictionary, name: String, left: Array[String], cover: Dictionary,
		on_pick: Callable) -> Dictionary:
	var body := sheet_body()
	var items: Array[Dictionary] = [
			{"icon": "taken", "text": TextFormat.line("Gone"), "color": Palette.negative}]
	if left.size() > 0:
		items.push_front({"icon": left[0], "text": TextFormat.line("Still here")})
	if left.size() > 1:
		items.append({"icon": left[1], "text": TextFormat.line("Untouched")})
	body.add_child(Shelf.new(items, Callable(), true))
	body.add_child(sheet_title(TextFormat.line("Someone was in my home"), ""))
	body.add_child(UiKit.label(TextFormat.line(
			"They took one piece, and a yogurt. I'm not sure which of them hurts more."),
			&"StoryText", true))
	var worth := int(stolen["worth"])
	var paid := int(stolen["paid"])
	var facts := UiKit.vbox(0)
	facts.add_child(fact(name, value_label(TextFormat.money(worth))))
	facts.add_child(fact(TextFormat.line("Insurance paid"), value_label(TextFormat.money(paid))))
	if worth > paid:
		facts.add_child(fact(TextFormat.line("I lost"),
				MarketSheet.delta(-1, TextFormat.money(worth - paid))))
	body.add_child(facts)
	if not cover.is_empty() and not bool(cover["on"]) and not left.is_empty():
		body.add_child(cover_row(cover, on_pick))
	return {"body": body, "buttons": [
		pick_button(TextFormat.line("OK"), "close", on_pick)] as Array[Button]}


## A sheet's column.
static func sheet_body(gap := 14) -> VBoxContainer:
	var body := UiKit.vbox(gap)
	body.name = "CollectionSheet"
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return body


## A sheet's name and the small line below it ("" for none).
static func sheet_title(text: String, sub: String) -> VBoxContainer:
	var box := UiKit.vbox(2)
	var title := UiKit.label(text, &"StatValue", true)
	title.name = "SheetTitle"
	box.add_child(title)
	if not sub.is_empty():
		var line := UiKit.label(sub, &"Caption", true)
		line.name = "SheetPrompt"
		box.add_child(line)
	return box


## A button below a sheet's body.
static func pick_button(text: String, pick: String, on_pick: Callable,
		look := &"PrimaryButton") -> Button:
	var button := Button.new()
	button.name = "Pick_" + pick.replace(":", "_")
	button.theme_type_variation = look
	button.text = text
	button.alignment = HORIZONTAL_ALIGNMENT_CENTER
	button.custom_minimum_size.y = Palette.px(52)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.pressed.connect(on_pick.bind(PICK + pick))
	return button


## An open row that picks something.
static func pick_row(icon: String, title: String, sub: String, pick: String,
		on_pick: Callable) -> Button:
	var button := action(icon, title, sub)
	button.name = "Pick_" + pick.replace(":", "_")
	button.pressed.connect(on_pick.bind(PICK + pick))
	return button


## A ruled row: name on the left, value on the right.
static func fact(name: String, value: Control) -> VBoxContainer:
	var box := UiKit.vbox(0)
	var line := ColorRect.new()
	line.color = Palette.line
	line.custom_minimum_size.y = 2
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(line)
	var row := UiKit.hbox(12)
	row.custom_minimum_size.y = Palette.px(FACT_HEIGHT)
	var title := UiKit.label(name, &"Caption", true)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(title)
	value.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(value)
	box.add_child(row)
	return box


## The value of a fact in words.
static func value_label(text: String) -> Label:
	return UiKit.label(text, &"Strong")


## Someone with what they say in a bubble: the dealer, or the auctioneer.
static func speech(text: String, face_icon := "valuables/odile",
		who := "Odile, the dealer") -> HBoxContainer:
	var row := UiKit.hbox(12)
	var face := Icons.art_rect(face_icon, 68)
	face.accessibility_name = TextFormat.line(who)
	row.add_child(face)
	var bubble := PanelContainer.new()
	var box := StyleBoxFlat.new()
	box.bg_color = Palette.primary_tint
	box.set_corner_radius_all(Palette.px(14))
	box.corner_radius_top_left = Palette.px(4)
	box.set_content_margin_all(Palette.px(11))
	bubble.add_theme_stylebox_override("panel", box)
	bubble.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bubble.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bubble.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var words := UiKit.label("“%s”" % text, &"StoryText", true)
	words.name = "Says"
	bubble.add_child(words)
	row.add_child(bubble)
	return row


# A row that costs money, off while I can't pay. sub: with a %s for the price.
static func _paid_row(icon: String, title: String, sub: String, price: int, bank: int,
		pick: String, on_pick: Callable) -> Button:
	var missing := price - bank
	var text := sub % TextFormat.money(price)
	if missing > 0:
		text = TextFormat.line("%s · %s to go") % [TextFormat.money(price),
				TextFormat.money(missing)]
	var button := pick_row(icon, title, text, pick, on_pick)
	button.disabled = missing > 0
	return button


## "Cover my whole collection", or stop it. cover: {"on", "cost"}.
static func cover_row(cover: Dictionary, on_pick: Callable) -> Button:
	var cost := TextFormat.money(cover["cost"])
	if bool(cover["on"]):
		return pick_row("shield", TextFormat.line("Stop the extra insurance"),
				TextFormat.line("The whole collection is covered for %s a year") % cost,
				"do:cover:off", on_pick)
	return pick_row("shield", TextFormat.line("Cover my whole collection"),
			TextFormat.line("%s a year, on top of the home insurance") % cost, "do:cover:on", on_pick)


# A boxed row: picture, name over kind and condition, and the price on the right.
static func _offer(offer: Dictionary, on_pick: Callable) -> Button:
	var short := int(offer["short_by"])
	var price := TextFormat.money(offer["price"])
	var note := TextFormat.line("%s to go") % TextFormat.money(short) if short > 0 \
			else TextFormat.line("★ Fills my set") if offer["fills"] else ""
	var button := Button.new()
	button.name = "Offer_" + String(offer["id"])
	button.mouse_filter = Control.MOUSE_FILTER_PASS
	button.accessibility_name = ", ".join([offer["name"], offer["sub"], price] + (
			[] if note.is_empty() else [note]))
	var content := UiKit.card_button(button, &"ChoiceButton", 72, 8, 6)
	UiKit.fit_height(button, content, 72, 6)
	var picture := Icons.valuable(offer["id"], OFFER)
	content.add_child(picture)
	var words := UiKit.vbox(1)
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var name := UiKit.label(offer["name"], &"RowTitle", true)
	words.add_child(name)
	words.add_child(UiKit.label(offer["sub"], &"Small", true))
	content.add_child(words)
	var figures := UiKit.vbox(0)
	figures.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var amount := UiKit.label(price, &"Strong")
	figures.add_child(amount)
	if not note.is_empty():
		figures.add_child(UiKit.label(note, &"Small" if short > 0 else &"HintGood"))
	for label: Label in figures.get_children():
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	content.add_child(figures)
	if short > 0:
		button.disabled = true
		button.focus_mode = Control.FOCUS_NONE
		picture.modulate.a = ShopSheet.FADE
		for label: Label in [name, amount]:
			label.add_theme_color_override("font_color", Palette.muted)
	else:
		button.pressed.connect(on_pick.bind(PICK + "do:buy:" + String(offer["id"])))
	return button


# Three short bars, filled up to the condition, and the word.
static func _condition(level: int) -> HBoxContainer:
	var row := UiKit.hbox(3)
	for i in Collection.Condition.size():
		var bar := ColorRect.new()
		bar.color = Palette.positive if i <= level else Palette.line
		bar.custom_minimum_size = Vector2(Palette.px(18), Palette.px(5))
		bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(bar)
	var word := value_label(TextFormat.line(Collecting.CONDITION_NAMES[level]))
	row.add_child(word)
	return row
