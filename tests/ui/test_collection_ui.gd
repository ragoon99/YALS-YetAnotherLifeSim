extends GutTest
## The collection on the Assets tab, its shelves, pieces, the dealer, the expert and a burglary,
## driven through the real screens.

const MAIN := preload("res://ui/main.tscn")
const TEST_SAVE := "user://test_saves/collection_ui.json"
const TEST_PROFILE := "user://test_saves/collection_profile.json"
const TEST_SETTINGS := "user://test_saves/collection_settings.cfg"

var _main: Control
var _life: LifeScreen
var _state: GameState
var _restore := Callable()


func before_each() -> void:
	GameManager.save_path = TEST_SAVE
	SaveIO.delete(TEST_SAVE)
	ProfileManager.profile_path = TEST_PROFILE
	SaveIO.delete(TEST_PROFILE)
	ProfileManager.load_profile()
	Settings.path = TEST_SETTINGS
	DirAccess.remove_absolute(TEST_SETTINGS)
	_main = add_child_autofree(MAIN.instantiate())
	(_main.get_child(0).get_node("%NewLifeButton") as Button).pressed.emit()
	_life = _main.get_child(0) as LifeScreen
	Settings.reduce_motion = true
	_state = GameManager.session.state
	_state.player.age = 30
	_state.player.money = 50000
	_life.show_tab(3, false)


func after_each() -> void:
	if _restore.is_valid():
		_restore.call()
		_restore = Callable()
	await wait_process_frames(2)


func after_all() -> void:
	GameManager.save_path = GameManager.DEFAULT_SAVE_PATH
	ProfileManager.profile_path = ProfileManager.DEFAULT_PROFILE_PATH
	ProfileManager.load_profile()
	Settings.path = Settings.DEFAULT_PATH
	Settings.load_settings()
	TextFormat.currency_symbol = "$"


func test_the_section_leads_to_the_dealer_and_a_purchase() -> void:
	_refresh()
	assert_not_null(_one("Row_mine"))
	_press("Row_mine")
	assert_eq(_find("Stand_*").size(), 0, "nothing on them yet")
	_press("Row_shops")
	_press("Shop_dealer")
	assert_eq(_label("SheetTitle"), "The dealer")
	assert_eq(_find("Offer_*").size(), Collecting.STOCK)
	var id := _stock_one("toast")
	_press("Row_shops")
	_press("Shop_dealer")
	_press("Offer_" + id)
	assert_true(_collection().has(id))
	assert_eq(_label("CelebrationTitle"), "Mine now!")
	_life.modal_outside_pressed.emit()
	_press("Row_mine")
	assert_not_null(_one("Stand_" + id))


func test_a_piece_can_be_priced_restored_played_with_and_sold() -> void:
	_own("one_eyed_bear")
	_press("Row_mine")
	_press("Stand_one_eyed_bear")
	assert_eq(_label("SheetTitle"), "Bear with one eye")
	_press("Pick_do_play_one_eyed_bear")
	assert_string_contains(_label("Done"), "played")
	assert_null(_one("Pick_do_play_one_eyed_bear"), "once a year")
	_collection().pieces["one_eyed_bear"]["condition"] = Collection.Condition.GOOD
	_press("Pick_do_restore_one_eyed_bear")
	assert_null(_one("Pick_do_restore_one_eyed_bear"), "mint already")
	_press("Pick_do_expert_one_eyed_bear")
	assert_eq(_label("ExpertWorth"), TextFormat.money(
			Collecting.worth_of(_state, _state.assets, "one_eyed_bear")))
	_press("Pick_shelves")
	_press("Stand_one_eyed_bear")
	assert_null(_one("Pick_do_expert_one_eyed_bear"))
	_press("Pick_where_one_eyed_bear")
	_press("Pick_sell_one_eyed_bear")
	assert_eq(_label("SheetTitle"), "Sell to Odile")
	_press("Pick_piece_one_eyed_bear")
	assert_true(_collection().has("one_eyed_bear"), "kept")
	_press("Pick_where_one_eyed_bear")
	_press("Pick_sell_one_eyed_bear")
	var before := _state.player.money
	_press("Pick_do_sell_one_eyed_bear")
	assert_gt(_state.player.money, before)
	assert_false(_collection().has("one_eyed_bear"))


func test_the_last_piece_of_a_set_gets_its_own_sheet() -> void:
	for id: String in ["dragon_red", "dragon_blue", "dragon_green", "dragon_violet"]:
		_own(id)
	_stock_one("dragon_gold")
	_press("Row_shops")
	_press("Shop_dealer")
	_press("Offer_dragon_gold")
	assert_eq(_label("SheetTitle"), "The five dragons")
	_press("Pick_shelves")
	assert_eq(_find("Stand_dragon_*").size(), 5)


func test_things_dropping_in_stay_on_the_shelf() -> void:
	Settings.reduce_motion = false
	var items: Array[Dictionary] = []
	for id: String in ["dragon_red", "dragon_blue", "dragon_green", "dragon_gold", "dragon_violet"]:
		items.append({"icon": id, "text": ""})
	var shelf := Shelf.new(items)
	shelf.ready.connect(shelf.drop_in)
	add_child_autofree(shelf)
	shelf.size.x = 720
	await wait_seconds(1.0)
	Settings.reduce_motion = true
	for picture: Control in shelf.get("_pictures"):
		assert_almost_eq(picture.position.y, 0.0, 0.5)
		assert_almost_eq(picture.size.x, (picture.get_parent() as Control).size.x, 0.5)


func test_what_i_cannot_pay_is_off() -> void:
	_stock_one("tiara")
	_own("toast")
	_state.player.money = 5
	_refresh()
	_press("Row_shops")
	_press("Shop_dealer")
	assert_true((_one("Offer_tiara") as Button).disabled)
	_press("Pick_offer")
	_press("Stand_toast")
	assert_eq(_label("SheetTitle"), "Sell to Odile")
	_press("Pick_piece_toast")
	assert_true((_one("Pick_do_expert_toast") as Button).disabled)


func test_a_burglary_is_told_once_and_offers_cover() -> void:
	_state.home = Home.new()
	_state.home.def_id = "studio"
	_state.home.insured = true
	_own("cursed_ruby")
	assert_true(Collecting.steal(_state, _state.assets))
	_own("toast")
	_main.call("_show_year_sheet")
	assert_eq(_label("SheetTitle"), "Someone was in my home")
	_press("Pick_do_cover_on")
	assert_true(_collection().covered)
	assert_not_null(_one("Pick_do_cover_off"))
	_life.modal_outside_pressed.emit()
	_main.call("_show_year_sheet")
	assert_false((_life.get("_modal") as Control).visible, "told already")


func test_a_present_is_shown_once_and_then_the_burglary() -> void:
	_give("late_watch")
	_own("cursed_ruby")
	_state.home = Home.new()
	_state.home.def_id = "studio"
	assert_true(Collecting.steal(_state, _state.assets))
	if not _collection().has("late_watch"):
		_give("late_watch")
	_life.show_tab(0, false)
	_main.call("_show_year_sheet")
	assert_eq(_label("SheetTitle"), "A real present from Yonas")
	assert_eq((_one("Pick_close") as Button).text, "Thank Yonas")
	_press("Pick_close")
	assert_eq(_label("SheetTitle"), "Someone was in my home")
	_press("Pick_close")
	assert_false((_life.get("_modal") as Control).visible, "both are told once")


func test_a_present_leads_to_its_piece_which_says_who_gave_it() -> void:
	_give("late_watch")
	_life.show_tab(0, false)
	_main.call("_show_year_sheet")
	_press("Pick_look_late_watch")
	assert_eq(_label("SheetTitle"), "Pocket watch, always late")
	var texts: Array = _find("*").filter(func(n: Node) -> bool: return n is Label).map(
			func(n: Node) -> String: return (n as Label).text)
	assert_has(texts, "Yonas, when I turned 30")
	assert_does_not_have(texts, "Paid")
	_main.call("_open_collection", "sell", "late_watch")
	assert_not_null(_one("Pick_do_sell_late_watch"), "I can sell it like any other")


func test_the_recap_does_not_give_the_present_away() -> void:
	_give("late_watch")
	var log_at := _state.log_dropped + _state.life_log.size() - 1
	var photos: Array[Control] = _main.call("_moments", log_at)
	assert_eq(photos.size(), 0, "its sheet comes after the recap")
	_main.call("_show_stage_recap", GameManager.session.snapshot().merged({"age": 29, "log": log_at}))
	assert_true(_main.call("_show_year_sheet"))
	_life.close_recap()
	assert_eq(_label("SheetTitle"), "A real present from Yonas")
	photos = _main.call("_moments", log_at)
	assert_eq(photos.size(), 1, "once I've seen it")
	photos[0].free()


func test_a_present_has_its_picture_in_the_log() -> void:
	_give("late_watch")
	var entry: Dictionary = _state.life_log[-1]
	assert_not_null(autofree(LifeLog.picture(entry, _state)))
	_state.log_entry("A quiet day.")
	assert_null(LifeLog.picture(_state.life_log[-1], _state))


func test_ageing_up_shows_the_burglary() -> void:
	_robbed_next_year(30)
	_press("AgeUpButton")
	assert_false(_life.is_recap_open())
	_assert_burglary_shown()


func test_a_new_stage_comes_before_the_burglary() -> void:
	_robbed_next_year(35)
	_press("AgeUpButton")
	assert_true(_life.is_recap_open(), "36 starts a new stage")
	assert_true(_main.call("handle_back"))
	assert_false(_life.is_recap_open())
	_assert_burglary_shown()


func test_a_burglary_while_holding_shows_after_letting_go() -> void:
	_robbed_next_year(30)
	_main.set("_hold_start", GameManager.session.snapshot().merged({"age": 30, "log": 0}))
	GameManager.age_up()
	_state.player.age += 3
	_life.hold_ended.emit(30)
	assert_true(_life.is_recap_open())
	_life.close_recap()
	_assert_burglary_shown()


func test_prison_says_why_there_is_no_dealer() -> void:
	_own("toast")
	_state.legal.prison_years = 3
	_refresh()
	assert_true((_one("Row_shops") as Button).disabled)
	_press("Row_mine")
	assert_eq(_label("SheetTitle"), "My things")
	assert_null(_one("Pick_shops"))
	assert_not_null(_one("NoDealer"))


func test_small_children_have_no_dealer() -> void:
	_state.player.age = 6
	_refresh()
	assert_null(_one("Row_mine"))
	_state.player.age = 9
	_refresh()
	_press("Row_shops")
	assert_not_null(_one("Shop_dealer"))
	assert_not_null(_one("Shop_flea"))
	assert_null(_one("Shop_auction"), "from 18")
	assert_null(_one("Shop_fancy"), "from 18")


# At this age, with a break-in certain to come in the next year.
func _robbed_next_year(age: int) -> void:
	_state.pending_events.clear()
	_state.player.age = age
	_state.player.set_stat("health", 100)
	_state.home = Home.new()
	_state.home.def_id = "studio"
	_state.home.hood = "suburbs"
	_state.home.insured = true
	_own("cursed_ruby")
	var hood := _state.assets.hood("suburbs")
	var odds: float = hood["breakin"]
	hood["breakin"] = 1.0
	_restore = func() -> void: hood["breakin"] = odds
	_main.set("_birthday", {})
	for r in _state.relations:
		r.closeness = mini(r.closeness, 60)  # no birthday present first


func _assert_burglary_shown() -> void:
	assert_false(_collection().has("cursed_ruby"))
	assert_true((_life.get("_modal") as Control).visible)
	assert_eq(_label("SheetTitle"), "Someone was in my home")


func _give(piece_id: String) -> void:
	var person := LifeCharacter.new()
	person.first_name = "Yonas"
	person.gender = "male"
	person.age = 33
	person.id = _state.take_person_id()
	var r := _state.add_relation(Relationship.create(person, "friend", 90, 0))
	for def in _state.assets.valuables.gifts:
		if def["piece"] == piece_id:
			Presents.give(_state, r, def)
			Presents.note(_state, r)


func _collection() -> Collection:
	return _state.finances.collection


func _refresh() -> void:
	_main.call("_refresh")


func _own(id: String) -> void:
	_collection().pieces[id] = _piece()
	_refresh()


func _stock_one(id: String) -> String:
	var offer := _piece()
	offer["id"] = id
	_collection().stock.assign([offer])
	_refresh()
	return id


func _piece() -> Dictionary:
	return {"luck": 1.0, "guess": 1.1, "known": false, "condition": Collection.Condition.GOOD,
			"fake": false, "paid": 100, "got": 20,
			"how": "", "owners": []}


func _press(node_name: String) -> void:
	(_one(node_name) as Button).pressed.emit()


func _find(pattern: String) -> Array[Node]:
	return _life.find_children(pattern, "", true, false)


func _one(node_name: String) -> Node:
	var found := _find(node_name)
	return found[0] if not found.is_empty() else null


func _label(node_name: String) -> String:
	return (_one(node_name) as Label).text


func _texts(node: Node) -> String:
	var out := PackedStringArray()
	for label: Label in node.find_children("*", "Label", true, false):
		out.append(label.text)
	return "\n".join(out)
