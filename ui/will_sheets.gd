class_name WillSheets
extends RefCounted
## My will, for EventModal.show_collection: the overview, who gets the money and the things, my own
## shares, special gifts and who gets one. The words come from WillView.
## Picks (after CollectionSheets.PICK): "will", "willmoney", "willthings", "willshares", "gift",
## "who:<what>" (what: "money", "things", "share" or a piece) and
## "set:<what>:<value>" (what: "money", "things" or a piece; see Main._write_will).

const ICON := 36
const FACE := 40
const TALL := 0.86  # share of the screen


## view: WillView.overview().
static func overview(view: Dictionary, on_pick: Callable) -> Dictionary:
	var body := CollectionSheets.sheet_body()
	body.add_child(CollectionSheets.sheet_title(TextFormat.line("My will"),
			TextFormat.line("I plan to need it as late as possible")))
	var money: Dictionary = view["money"]
	body.add_child(_group(TextFormat.line("My money"), money["note"], [_row(
			_art("money"), money["title"], money["sub"], _strong(money["value"]), "willmoney", on_pick)]))
	var things: Dictionary = view["things"]
	if not things.is_empty():
		body.add_child(_group(TextFormat.line("My things"), things["note"], [_row(
				_art("shelf"), things["title"], things["sub"], null, "willthings", on_pick)]))
		var rows: Array[Control] = []
		for gift: Dictionary in view["gifts"]:
			rows.append(_row(_art(gift["icon"]), gift["name"], gift["sub"],
					_to(gift["to"] as LifeCharacter), "who:" + String(gift["id"]), on_pick))
		rows.append(_row(_art("tag"), TextFormat.line("Leave something special"),
				TextFormat.line("One piece, or a whole set"), null, "gift", on_pick))
		body.add_child(_group(TextFormat.line("Special gifts"), TextFormat.line("These go first"), rows))
	return {"body": body, "share": TALL, "buttons": [CollectionSheets.pick_button(
			TextFormat.line("Done"), "close", on_pick)] as Array[Button]}


## money: WillView.money_text(), family: WillView.family(), mode: Will.money_mode(), one: who gets
## everything now, or null.
static func money(money_text: String, family: Dictionary, mode: Will.Mode, one: LifeCharacter,
		on_pick: Callable) -> Dictionary:
	var usual := String(family["sub"])
	if not String(family["value"]).is_empty():
		usual += ", " + String(family["value"])
	return _options(TextFormat.line("Who gets my money?"),
			TextFormat.line("%s, after my special gifts") % money_text, "", [
		{"lead": _crowd(family["who"], "money"), "title": TextFormat.line("My family, as usual"),
				"sub": usual, "button": TextFormat.line("As usual"), "pick": "set:money:0"},
		{"lead": _one(one), "title": TextFormat.line("Everything to one person"),
				"sub": TextFormat.line("I choose who. The others will write letters"),
				"button": TextFormat.line("Choose who"), "pick": "who:money"},
		{"lead": _art("money"), "title": TextFormat.line("My own shares"),
				"sub": TextFormat.line("I choose how much each of them gets"),
				"button": TextFormat.line("Choose the shares"), "pick": "willshares"},
	], int(mode), on_pick)


## things: WillView.things_text(), children: [LifeCharacter], picked: 0 = fair, 1 = one person,
## 2 = sold, one: who gets everything now, or null.
static func things(things_text: String, children: Array, picked: int, one: LifeCharacter,
		on_pick: Callable) -> Dictionary:
	var list: Array[Dictionary] = [
		{"lead": _one(one), "title": TextFormat.line("Everything to one person"),
				"sub": TextFormat.line("I choose who. I hope they have shelves"),
				"button": TextFormat.line("Choose who"), "pick": "who:things"},
		{"lead": _art("gavel"), "title": TextFormat.line("Sell everything"),
				"sub": TextFormat.line("The money joins the rest of my money"),
				"button": TextFormat.line("Sell everything"), "pick": "set:things:"},
	]
	if not children.is_empty():
		list.push_front({"lead": _crowd(children, "shelf"),
				"title": TextFormat.line("Shared out fairly"),
				"sub": TextFormat.line("To my only child") if children.size() == 1
				else TextFormat.line("My %d children get about the same worth") % children.size(),
				"button": TextFormat.line("Share them out"), "pick": "set:things:" + Will.FAIR})
	else:
		picked -= 1
	return _options(TextFormat.line("What happens to my things?"),
			TextFormat.line("%s. Special gifts go first") % things_text,
			TextFormat.line("Full sets always stay together."), list, picked, on_pick)


## My shelves: a tap on a piece, or on a full set's button, asks who gets it.
static func gift(shelves: Array[Dictionary], names: Dictionary, on_pick: Callable) -> Dictionary:
	var body := CollectionSheets.sheet_body()
	body.add_child(CollectionSheets.sheet_title(TextFormat.line("Leave something special"),
			TextFormat.line("I tap a piece, or give away a whole set")))
	CollectionSheets.add_shelves(body, shelves, "who", on_pick, names)
	return {"body": body, "share": TALL, "buttons": [CollectionSheets.pick_button(
			TextFormat.line("Back to my will"), "will", on_pick)] as Array[Button]}


## Who gets something. what: "money", "things", "share" or a piece. about: a row with the thing, or
## null. people: WillView.people(). now: who gets it already (0 = nobody). back: where No goes.
static func who(what: String, title: String, about: Control, people: Dictionary, now: int,
		back: String, on_pick: Callable) -> Dictionary:
	var body := CollectionSheets.sheet_body()
	body.add_child(CollectionSheets.sheet_title(title,
			TextFormat.line("Only my children can play on with it")))
	if about != null:
		body.add_child(about)
	var picked := [now]
	var is_gift := about != null
	var no := CollectionSheets.pick_button(TextFormat.line("Take it back") if is_gift and now != 0
			else TextFormat.line("Not now"), "set:%s:0" % what if is_gift and now != 0 else back,
			on_pick, &"ChoiceButton")
	var go := CollectionSheets.pick_button(TextFormat.line("Choose somebody"), "", func(
			_pick: String) -> void:
		on_pick.call("%sset:%s:%d" % [CollectionSheets.PICK, what, picked[0]]))
	go.name = "GiveIt"
	var rings := {}
	var texts: Array[String] = [go.text]
	var show := func(entry: Dictionary) -> void:
		picked[0] = entry["id"]
		for id: int in rings:
			(rings[id] as PickRing).set_on(id == picked[0])
		go.disabled = false
		go.text = _leave_text(entry)
	go.disabled = true
	for part: String in ["children", "others"]:
		var list: Array = people[part]
		if list.is_empty():
			continue
		var rows: Array[Control] = []
		for entry: Dictionary in list:
			texts.append(_leave_text(entry))
			var ring := PickRing.new()
			rings[entry["id"]] = ring
			var person := entry["person"] as LifeCharacter
			var button := Button.new()
			button.name = "Person_%d" % int(entry["id"])
			button.accessibility_name = "%s, %s" % [person.first_name, entry["sub"]]
			UiKit.list_row(button, Portrait.rect(person, FACE), person.first_name, entry["sub"], ring, 56)
			button.pressed.connect(show.bind(entry))
			rows.append(button)
			if int(entry["id"]) == now:
				show.call(entry)
		body.add_child(_group(TextFormat.line("My children") if part == "children"
				else TextFormat.line("Family and friends"), str(list.size()), rows))
	_keep_wide(go, texts)
	return {"body": body, "share": TALL, "buttons": [no, go] as Array[Button]}


## My own shares, in steps. view: WillView.shares(). write: sets a person's share, false if it
## can't be that much.
static func shares(view: Dictionary, write: Callable, on_pick: Callable) -> Dictionary:
	var estate := int(view["estate"])
	var body := CollectionSheets.sheet_body()
	body.add_child(CollectionSheets.sheet_title(TextFormat.line("My own shares"),
			TextFormat.line("About %s to share") % TextFormat.money(estate)))
	var list := UiKit.vbox(0)
	var rows: Array = view["rows"]
	var left := UiKit.label("", &"StatValue")
	left.name = "NotGiven"
	var add := CollectionSheets.pick_button(TextFormat.line("Add someone"), "who:share", on_pick,
			&"ChoiceButton")
	var keys: Array[Dictionary] = []
	var update := func() -> void:
		var free := 100
		for row: Dictionary in rows:
			free -= int(row["percent"])
		left.text = "%d%%" % free
		add.disabled = free < Will.STEP
		for i in rows.size():
			var percent := int(rows[i]["percent"])
			(keys[i]["percent"] as Label).text = "%d%%" % percent
			(keys[i]["money"] as Label).text = TextFormat.money(int(estate * percent / 100.0))
			(keys[i]["less"] as Button).disabled = percent == 0
			(keys[i]["more"] as Button).disabled = free < Will.STEP
	for row: Dictionary in rows:
		var step := func(by: int) -> void:
			var percent := maxi(0, int(row["percent"]) + by)
			if write.call(int(row["id"]), percent):
				row["percent"] = percent
			update.call()
		keys.append(_share(list, row["person"] as LifeCharacter, step))
	list.add_child(_line())
	var rest := UiKit.hbox(10)
	rest.custom_minimum_size.y = Palette.px(52)
	rest.add_child(_words(TextFormat.line("Not given away yet"), UiKit.label(
			TextFormat.line("Goes to my family, as usual"), &"Small", true)))
	left.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	rest.add_child(left)
	list.add_child(rest)
	body.add_child(list)
	update.call()
	return {"body": body, "share": TALL, "buttons": [
		add,
		CollectionSheets.pick_button(TextFormat.line("Done"), "will", on_pick),
	] as Array[Button]}


# A person with less and more. Returns the parts that change.
static func _share(list: Control, person: LifeCharacter, step: Callable) -> Dictionary:
	list.add_child(_line())
	var row := UiKit.hbox(10)
	row.custom_minimum_size.y = Palette.px(60)
	row.add_child(Portrait.rect(person, 38))
	var money := UiKit.label("", &"Small")
	row.add_child(_words(person.first_name, money))
	var less := _key("−", TextFormat.line("Less for %s") % person.first_name, step.bind(-Will.STEP))
	less.name = "Less_%d" % person.id
	row.add_child(less)
	var percent := UiKit.label("", &"Strong")
	percent.name = "Percent_%d" % person.id
	percent.custom_minimum_size.x = Palette.px(46)
	percent.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	percent.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(percent)
	var more := _key("+", TextFormat.line("More for %s") % person.first_name, step.bind(Will.STEP))
	more.name = "More_%d" % person.id
	row.add_child(more)
	list.add_child(row)
	return {"money": money, "percent": percent, "less": less, "more": more}


static func _key(text: String, spoken: String, pressed: Callable) -> Button:
	var button := Button.new()
	button.theme_type_variation = &"ChoiceButton"
	button.text = text
	button.alignment = HORIZONTAL_ALIGNMENT_CENTER
	button.accessibility_name = spoken
	button.custom_minimum_size = Vector2.ONE * Palette.px(48)
	button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	button.mouse_filter = Control.MOUSE_FILTER_PASS
	button.pressed.connect(pressed)
	return button


# One of a few boxed choices, and a button that says what it does.
# list: [{"lead", "title", "sub", "button", "pick"}].
static func _options(title: String, sub: String, note: String, list: Array[Dictionary], picked: int,
		on_pick: Callable) -> Dictionary:
	var body := CollectionSheets.sheet_body()
	body.add_child(CollectionSheets.sheet_title(title, sub))
	var at := [picked]
	var go := CollectionSheets.pick_button("", "", func(_pick: String) -> void:
		on_pick.call(CollectionSheets.PICK + String(list[at[0]]["pick"])))
	go.name = "Go"
	var cards: Array[Button] = []
	var rings: Array[PickRing] = []
	var show := func(index: int) -> void:
		at[0] = index
		go.text = list[index]["button"]
		for i in cards.size():
			PickRing.dress(cards[i], i == index)
			rings[i].set_on(i == index)
	var box := UiKit.vbox(8)
	for i in list.size():
		var button := Button.new()
		button.name = "Option_%d" % i
		button.toggle_mode = true
		button.mouse_filter = Control.MOUSE_FILTER_PASS
		button.accessibility_name = "%s, %s" % [list[i]["title"], list[i]["sub"]]
		var content := UiKit.card_button(button, &"ChoiceButton", 72, 10, 6)
		UiKit.fit_height(button, content, 72, 6)
		content.add_child(list[i]["lead"] as Control)
		content.add_child(_words(list[i]["title"], UiKit.label(list[i]["sub"], &"Small", true)))
		var ring := PickRing.new()
		content.add_child(ring)
		button.pressed.connect(show.bind(i))
		cards.append(button)
		rings.append(ring)
		box.add_child(button)
	body.add_child(box)
	if not note.is_empty():
		body.add_child(UiKit.label(note, &"Caption", true))
	show.call(picked)
	var texts: Array[String] = []
	texts.assign(list.map(func(one: Dictionary) -> String: return one["button"]))
	_keep_wide(go, texts)
	return {"body": body, "buttons": [CollectionSheets.pick_button(TextFormat.line("Not now"),
			"will", on_pick, &"ChoiceButton"), go] as Array[Button]}


static func _leave_text(entry: Dictionary) -> String:
	return TextFormat.line("Leave it to %s") % (entry["person"] as LifeCharacter).first_name


# Once the button is on the screen: only then its font is known.
static func _keep_wide(button: Button, texts: Array[String]) -> void:
	button.ready.connect(func() -> void: UiKit.keep_widest.call_deferred(button, texts))


static func _group(title: String, note: String, rows: Array) -> VBoxContainer:
	var box := UiKit.vbox(0)
	box.add_child(CollectionSheets.head(title, note))
	for row: Control in rows:
		box.add_child(row)
	return box


static func _row(lead: Control, title: String, sub: String, value: Control, pick: String,
		on_pick: Callable) -> Button:
	var end := UiKit.hbox(8)
	if value != null:
		end.add_child(value)
	end.add_child(Icons.line_rect("chevron", 16, Palette.accent_text))
	var button := Button.new()
	button.name = "Pick_" + pick.replace(":", "_")
	button.accessibility_name = "%s, %s" % [title, sub]
	var parts := UiKit.list_row(button, lead, title, sub, end, 52)
	var line := parts["sub"] as Label
	if line != null:
		line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		line.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
	button.pressed.connect(on_pick.bind(CollectionSheets.PICK + pick))
	return button


static func _words(title: String, sub: Label) -> VBoxContainer:
	var words := UiKit.vbox(0)
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	words.add_child(UiKit.label(title, &"RowTitle", true))
	words.add_child(sub)
	return words


static func _line() -> ColorRect:
	var line := ColorRect.new()
	line.color = Palette.line
	line.custom_minimum_size.y = 2
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return line


static func _strong(text: String) -> Label:
	return UiKit.label(text, &"Strong") if not text.is_empty() else null


static func _art(icon: String) -> CenterContainer:
	return Icons.art_slot("valuables/" + icon, ICON, ICON + 4)


static func _to(person: LifeCharacter) -> HBoxContainer:
	var row := UiKit.hbox(6)
	row.add_child(Portrait.rect(person, 28))
	row.add_child(UiKit.label(person.first_name, &"Strong"))
	return row


static func _one(person: LifeCharacter) -> Control:
	return Portrait.rect(person, FACE) if person != null \
			else Icons.art_slot("people", ICON, ICON + 4)


# Up to three faces, one over the other. instead: an icon when there's nobody.
static func _crowd(people: Array, instead: String) -> Control:
	if people.is_empty():
		return _art(instead)
	var row := UiKit.hbox(-14)
	for person: LifeCharacter in people.slice(0, 3):
		row.add_child(Portrait.rect(person, 28))
	return row
