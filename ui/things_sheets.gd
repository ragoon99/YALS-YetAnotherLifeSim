class_name ThingsSheets
extends RefCounted
## "What I own" (my shelves and the big things, on two tabs) and "Shops and sales", for
## EventModal.show_collection. Picks: see CollectionSheets, and "asset:<id>" for a big thing.

const TALL := 0.86  # share of the screen
const FACE := 56
const ROW := 84


## view: Things.section_view(), section and shelves: from Collecting, stuff: Things.stuff(),
## cover: see CollectionSheets.shelves(). tab: 0 = collection, 1 = stuff.
static func mine(view: Dictionary, section: Dictionary, shelves: Array[Dictionary],
		stuff: Array[Dictionary], cover: Dictionary, tab: int, on_pick: Callable) -> Dictionary:
	var body := CollectionSheets.sheet_body()
	var top := UiKit.hbox(10)
	var title := CollectionSheets.sheet_title(TextFormat.line("My things"), view["own"])
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(title)
	var worth := UiKit.label(view["value"], &"Strong")
	worth.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(worth)
	body.add_child(top)
	var pages: Array[Control] = [
		_collection(section, shelves, cover, on_pick),
		_stuff(stuff, on_pick),
	]
	var place := UiKit.vbox(0)
	place.name = "Pages"
	body.add_child(_tabs(pages, tab, place))
	for page in pages:
		place.add_child(page)
	body.add_child(place)
	var buttons: Array[Button] = []
	if bool(view["can_go"]):
		buttons.append(CollectionSheets.pick_button(TextFormat.line("Shops and sales"), "shops",
				on_pick))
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
static func _tabs(pages: Array[Control], open: int, place: Control) -> PanelContainer:
	var track := PanelContainer.new()
	track.name = "Tabs"
	track.theme_type_variation = &"SegmentBar"
	var row := UiKit.hbox(4)
	row.mouse_filter = Control.MOUSE_FILTER_PASS
	track.add_child(row)
	var group := ButtonGroup.new()
	var names: Array[String] = [TextFormat.line("Collection"), TextFormat.line("Stuff")]
	for i in names.size():
		var segment := Button.new()
		segment.name = "Tab_%d" % i
		segment.theme_type_variation = &"SegmentButton"
		segment.text = names[i]
		segment.toggle_mode = true
		segment.button_group = group
		segment.button_pressed = i == open
		segment.custom_minimum_size.y = Palette.px(48)
		segment.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pages[i].visible = i == open
		segment.pressed.connect(func() -> void:
			place.custom_minimum_size.y = maxf(place.custom_minimum_size.y, place.size.y)
			for other in pages.size():
				pages[other].visible = other == i)
		row.add_child(segment)
	return track


static func _collection(section: Dictionary, shelves: Array[Dictionary], cover: Dictionary,
		on_pick: Callable) -> VBoxContainer:
	var page := UiKit.vbox(14)
	page.name = "CollectionPage"
	if shelves.is_empty():
		page.add_child(UiKit.label(TextFormat.line(
				"The shelves are up, and a little crooked. All they need is something to hold."),
				&"StoryText", true))
		return page
	CollectionSheets.add_shelves(page, shelves, "piece", on_pick)
	if not cover.is_empty():
		page.add_child(CollectionSheets.cover_row(cover, on_pick))
	if not bool(section["can_deal"]):
		page.add_child(CollectionSheets.no_dealer())
	return page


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
