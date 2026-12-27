class_name ThingsSheets
extends RefCounted
## "What I own" (the mirror, my shelves and the big things, on tabs) and "Shops and sales", for
## EventModal.show_collection. Picks: see CollectionSheets, and "asset:<id>" for a big thing.

const TALL := 0.86  # share of the screen
const FACE := 56
const ROW := 84


## view: Things.section_view(), section and shelves: from Collecting, stuff: Things.stuff(),
## kept: Things.keepsakes(), gifts: how many I kept (see GiftBox),
## cover: see CollectionSheets.shelves(). mirror: a MirrorPage, null when I can't change. open: the
## tab to start on, "wear", "shelves" or "stuff". on_tab: called with the tab I switch to.
static func mine(view: Dictionary, section: Dictionary, shelves: Array[Dictionary],
		stuff: Array[Dictionary], kept: Array[Dictionary], gifts: int, cover: Dictionary,
		mirror: MirrorPage, open: String, on_pick: Callable, on_tab := Callable()) -> Dictionary:
	var body := CollectionSheets.sheet_body()
	var top := UiKit.hbox(10)
	var title := CollectionSheets.sheet_title(TextFormat.line("My things"), view["own"])
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(title)
	var worth := UiKit.label(view["value"], &"Strong")
	worth.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(worth)
	body.add_child(top)
	var pages := {}
	var buttons: Array[Button] = []
	if mirror != null:
		pages["wear"] = mirror
		buttons.append(CollectionSheets.pick_button(TextFormat.line("Surprise me"), "surprise",
				func(_pick: String) -> void: mirror.surprise(), &"ChoiceButton"))
		buttons.append(CollectionSheets.pick_button(TextFormat.line("Done"), "close", on_pick))
	pages["shelves"] = _collection(section, shelves, kept, gifts, cover, on_pick)
	pages["stuff"] = _stuff(stuff, on_pick)
	if bool(view["can_go"]):
		buttons.append(CollectionSheets.pick_button(TextFormat.line("Shops and sales"), "shops",
				on_pick))
	var place := UiKit.vbox(0)
	place.name = "Pages"
	var show_page := func(page: String) -> void:
		for id: String in pages:
			(pages[id] as Control).visible = id == page
		for i in buttons.size():
			buttons[i].visible = (page == "wear") == (mirror != null and i < 2)
		if page == "wear":
			place.custom_minimum_size.y = 0.0  # as low as when it's opened first
			mirror.fit_in.call_deferred(body, place, TALL)
	body.add_child(_tabs(pages, open, place, show_page, on_tab))
	for page: Control in pages.values():
		place.add_child(page)
	show_page.call(open)
	body.add_child(place)
	if mirror != null:
		body.minimum_size_changed.connect(mirror.fit_in.bind(body, place, TALL))
	return {"body": body, "buttons": buttons, "share": TALL}


## list: Things.shops().
static func shops(list: Array[Dictionary], bank: int, on_pick: Callable) -> Dictionary:
	var body := CollectionSheets.sheet_body()
	var top := UiKit.hbox(10)
	var title := CollectionSheets.sheet_title(TextFormat.line("Shops and sales"),
			TextFormat.line("What's new this year"))
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(title)
	top.add_child(ShopSheet.bank_chip(bank))
	body.add_child(top)
	var box := UiKit.vbox(8)
	for shop in list:
		box.add_child(_shop(shop, on_pick))
	body.add_child(box)
	return {"body": body, "share": TALL, "buttons": [CollectionSheets.pick_button(
			TextFormat.line("Close"), "close", on_pick, &"ChoiceButton")] as Array[Button]}


static func _shop(shop: Dictionary, on_pick: Callable) -> Button:
	var button := Button.new()
	button.name = "Shop_" + String(shop["pick"])
	button.mouse_filter = Control.MOUSE_FILTER_PASS
	button.accessibility_name = ", ".join([shop["name"], shop["sub"], shop["news"]].filter(
			func(text: String) -> bool: return not text.is_empty()))
	var content := UiKit.card_button(button, &"ChoiceButton", ROW, 12, 8)
	UiKit.fit_height(button, content, ROW, 8)
	content.add_child(Icons.art_slot(shop["icon"], FACE - 6, FACE))
	var words := UiKit.vbox(0)
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	words.add_child(UiKit.label(shop["name"], &"RowTitle", true))
	words.add_child(UiKit.label(shop["sub"], &"Small", true))
	if not String(shop["news"]).is_empty():
		words.add_child(UiKit.label(shop["news"], &"HintGood" if shop["is_new"] else &"HintPlain",
				true))
	content.add_child(words)
	content.add_child(Icons.line_rect("chevron", 16, Palette.accent_text))
	button.pressed.connect(on_pick.bind(CollectionSheets.PICK + String(shop["pick"])))
	return button


# Switching keeps the taller page's height, so nothing under it moves.
static func _tabs(pages: Dictionary, open: String, place: Control,
		show_page: Callable, on_tab: Callable) -> PanelContainer:
	var track := PanelContainer.new()
	track.name = "Tabs"
	track.theme_type_variation = &"SegmentBar"
	var row := UiKit.hbox(4)
	row.mouse_filter = Control.MOUSE_FILTER_PASS
	track.add_child(row)
	var group := ButtonGroup.new()
	var names := {"wear": TextFormat.line("Wear"), "shelves": TextFormat.line("Collection"),
			"stuff": TextFormat.line("Big things")}
	for id: String in pages:
		var segment := Button.new()
		segment.name = "Tab_" + id
		segment.theme_type_variation = &"SegmentButton"
		segment.text = names[id]
		segment.toggle_mode = true
		segment.button_group = group
		segment.button_pressed = id == open
		segment.custom_minimum_size.y = Palette.px(48)
		segment.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		segment.pressed.connect(func() -> void:
			place.custom_minimum_size.y = maxf(place.custom_minimum_size.y, place.size.y)
			show_page.call(id)
			if on_tab.is_valid():
				on_tab.call(id))
		row.add_child(segment)
	return track


static func _collection(section: Dictionary, shelves: Array[Dictionary], kept: Array[Dictionary],
		gifts: int, cover: Dictionary, on_pick: Callable) -> VBoxContainer:
	var page := UiKit.vbox(14)
	page.name = "CollectionPage"
	if shelves.is_empty():
		page.add_child(UiKit.label(TextFormat.line(
				"The shelves are up, and a little crooked. All they need is something to hold."),
				&"StoryText", true))
		_add_gifts(page, gifts, on_pick)
		_add_keepsakes(page, kept)
		return page
	CollectionSheets.add_shelves(page, shelves, "piece", on_pick)
	if not cover.is_empty():
		page.add_child(CollectionSheets.cover_row(cover, on_pick))
	if not bool(section["can_deal"]):
		page.add_child(CollectionSheets.no_dealer())
	_add_gifts(page, gifts, on_pick)
	_add_keepsakes(page, kept)
	return page


static func _add_gifts(page: VBoxContainer, gifts: int, on_pick: Callable) -> void:
	if gifts == 0:
		return
	var row := GiftSheets.action("mugs", TextFormat.line("Keepsakes"), TextFormat.line(
			"Birthday gifts I kept, %d of %d") % [gifts, GiftBox.ROOM])
	row.name = "KeepsakesRow"
	row.pressed.connect(on_pick.bind(CollectionSheets.PICK + "keepsakes"))
	page.add_child(row)


# The collars I kept: nothing to sell, so nothing to tap.
static func _add_keepsakes(page: VBoxContainer, kept: Array[Dictionary]) -> void:
	if kept.is_empty():
		return
	var list := UiKit.vbox(0)
	list.name = "Keepsakes"
	list.add_child(UiKit.section(TextFormat.line("Not for sale, ever")))
	for thing in kept:
		var row := Button.new()
		row.disabled = true
		row.focus_mode = Control.FOCUS_NONE
		row.accessibility_name = "%s, %s" % [thing["name"], thing["sub"]]
		UiKit.list_row(row, IconSticker.rect(thing["icon"], 36), thing["name"], thing["sub"])
		list.add_child(row)
	page.add_child(list)


static func _stuff(stuff: Array[Dictionary], on_pick: Callable) -> VBoxContainer:
	var page := UiKit.vbox(14)
	page.name = "StuffPage"
	var list := UiKit.vbox(0)
	page.add_child(list)
	for item in stuff:
		var end := UiKit.hbox(8)
		end.add_child(UiKit.label(item["value"], &"Strong"))
		end.add_child(Icons.line_rect("chevron", 16, Palette.accent_text))
		var button := Button.new()
		button.name = "Stuff_" + String(item["id"])
		button.accessibility_name = ", ".join([item["name"], item["sub"], item["value"]])
		UiKit.list_row(button, Icons.art_slot(Icons.BUY.get(item["id"], Icons.ART_FALLBACK), 30, 36),
				item["name"], item["sub"], end, 60)
		button.pressed.connect(on_pick.bind(CollectionSheets.PICK + "asset:item:"
				+ String(item["id"])))
		list.add_child(button)
	list.visible = not stuff.is_empty()
	page.add_child(UiKit.label(TextFormat.line("“I own eleven phone chargers. None of them fit.”"),
			&"StoryText", true))
	return page
