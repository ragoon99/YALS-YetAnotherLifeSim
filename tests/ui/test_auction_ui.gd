extends GutTest
## The auction through the real screens: lots, bidding, other amounts, leaving, selling and results.

const MAIN := preload("res://ui/main.tscn")
const TEST_SAVE := "user://test_saves/auction_ui.json"
const TEST_PROFILE := "user://test_saves/auction_profile.json"
const TEST_SETTINGS := "user://test_saves/auction_settings.cfg"

var _main: Control
var _life: LifeScreen
var _state: GameState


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
	TextFormat.currency_symbol = "$"


func after_each() -> void:
	await wait_process_frames(2)


func after_all() -> void:
	GameManager.save_path = GameManager.DEFAULT_SAVE_PATH
	ProfileManager.profile_path = ProfileManager.DEFAULT_PROFILE_PATH
	ProfileManager.load_profile()
	Settings.path = Settings.DEFAULT_PATH
	Settings.load_settings()
	TextFormat.currency_symbol = "$"


func test_from_eighteen_the_section_leads_to_the_lots() -> void:
	_state.player.age = 17
	_refresh()
	_press("Row_shops")
	assert_null(_one("Shop_auction"))
	_state.player.age = 30
	_state.player.money = 5000
	_lots(["dragon_gold", "tiara"])
	_press("Row_shops")
	_press("Shop_auction")
	assert_eq(_label("SheetTitle"), "The auction")
	assert_false((_one("Lot_dragon_gold") as Button).disabled)
	assert_true((_one("Lot_tiara") as Button).disabled, "I can't pay for its first bid")
	assert_true((_one("Pick_consign") as Button).disabled, "nothing to sell")
	_press("Pick_regulars")
	assert_eq(_label("SheetTitle"), "The regulars")
	_press("Pick_auction")
	assert_eq(_label("SheetTitle"), "The auction")


func test_winning_a_lot() -> void:
	var room := _enter("dragon_gold")
	assert_true(room.is_my_turn())
	assert_true(_right().text.begins_with("Bid $"))
	for rival: String in _collection().live["limits"]:
		_collection().live["limits"][rival] = 0.0
	_right().pressed.emit()
	assert_eq(_right().text, "It's my bid")
	assert_true(_right().disabled)
	room.skip()
	assert_eq(_label("SheetTitle"), "Klonk! It's mine")
	assert_true(_collection().has("dragon_gold"))
	_press("Go")
	assert_null(_room())
	assert_eq(_label("SheetTitle"), "The auction")
	assert_true((_one("Lot_dragon_gold") as Button).disabled)
	assert_string_contains((_one("Lot_dragon_gold") as Button).accessibility_name, "Mine")
	assert_string_contains(str(_state.life_log), "I won this at the auction")


func test_letting_go() -> void:
	var room := _enter("dragon_gold")
	(_one("Left") as Button).pressed.emit()
	assert_eq(_right().text, "I'm out")
	room.skip()
	assert_string_ends_with(_label("SheetTitle"), "got it")
	assert_false(_collection().has("dragon_gold"))
	assert_eq(_state.player.money, 50000)
	assert_true(_main.call("handle_back"), "back leaves the result")
	assert_null(_room())


func test_the_steps_play_by_themselves() -> void:
	var room := _enter("dragon_gold")
	for rival: String in _collection().live["limits"]:
		_collection().live["limits"][rival] = 0.0
	_right().pressed.emit()
	await wait_seconds(AuctionScreen.MINE_SECONDS + 2 * AuctionScreen.CALL_SECONDS
			+ AuctionScreen.HAMMER_SECONDS + 0.6)
	assert_not_null(room.get_node_or_null(^"Result"))


func test_another_amount_moves_nothing() -> void:
	var room := _enter("dragon_gold")
	await wait_process_frames(4)
	var before := _places(room)
	assert_gt(before.size(), 15)
	_press("Other")
	await wait_process_frames(4)
	assert_true((_one("Amount") as Control).is_visible_in_tree())
	assert_eq(_places(room), before)
	for step in 4:
		_press_down("More")
	await wait_process_frames(4)
	assert_eq(_places(room), before)
	assert_eq(_label("Note"), "A big jump. Somebody might flinch.")
	assert_true(_main.call("handle_back"), "back closes the amount first")
	assert_false((_one("Amount") as Control).is_visible_in_tree())
	assert_true(room.is_my_turn())


func test_amounts_i_cannot_bid() -> void:
	_enter("dragon_gold")
	_press("Other")
	_type("5")
	assert_true(_right().disabled)
	assert_string_contains(_label("Note"), "at least")
	_type("60000")
	assert_true(_right().disabled)
	assert_eq(_label("Note"), "I only have $50,000.")
	_press_down("Less")
	assert_eq(_amount().value, 50000, "− goes no higher than what I have")
	_type("1,2x34")
	assert_eq(_amount().value, 1234, "only the digits count")
	_type("")
	assert_true(_right().disabled)
	_type("49999")
	assert_false(_right().disabled)
	_right().pressed.emit()
	(_room() as AuctionScreen).skip()
	assert_eq(int(_collection().pieces["dragon_gold"]["paid"]), 49999)


func test_not_enough_for_the_next_bid() -> void:
	_lots(["dragon_gold"])
	_state.player.money = int(_collection().lots[0]["start"])
	var room := _enter("")
	_collection().live["price"] = _state.player.money
	_collection().live["leader"] = "odile"
	room.play([Auction.resume(_state.assets, _collection().live)], {})
	assert_true(_right().disabled)
	assert_string_ends_with(_right().text, "short")
	assert_false((_one("Other") as Button).visible)
	assert_false((_one("Left") as Button).disabled)


func test_a_lot_goes_on_after_leaving_the_game() -> void:
	_enter("dragon_gold")
	_main.call("_close_minigame")
	_main.call("_open_collection", "auction")
	assert_not_null(_room(), "straight back to the room")
	assert_gt(_label("Said").length(), 5)


func test_no_way_back_to_a_lot_from_prison() -> void:
	_enter("dragon_gold")
	_main.call("_close_minigame")
	_state.legal.prison_years = 3
	_main.call("_open_collection", "auction")
	assert_null(_room())


func test_a_piece_is_sold_from_its_sheet() -> void:
	_own("dragon_red")
	_main.call("_open_collection", "piece", "dragon_red")
	_press("Pick_where_dragon_red")
	assert_eq(_label("SheetTitle"), "Where shall I sell it?")
	_press("Pick_least_dragon_red")
	assert_eq(_label("SheetTitle"), "What's the least I'd take?")
	_press("Least_0")
	_press("PutIn")
	var room := _room() as AuctionScreen
	assert_eq(_right().text, "Skip to the hammer")
	_right().pressed.emit()
	assert_not_null(room.get_node_or_null(^"Result"))
	assert_false(_collection().has("dragon_red"))
	assert_gt(_state.player.money, 50000)
	_press("Go")
	assert_eq(_label("SheetTitle"), "The auction")
	assert_true((_one("Pick_consign") as Button).disabled)


func test_my_own_price_moves_nothing_and_can_bring_it_home() -> void:
	_own("dragon_red")
	_main.call("_open_collection", "consign")
	_press("Stand_dragon_red")
	await wait_process_frames(4)
	var before := _places(_one("CollectionSheet") as Control)
	_press("Least_3")
	await wait_process_frames(4)
	var after := _places(_one("CollectionSheet") as Control)
	for path: String in before:
		assert_eq(after.get(path), before[path], path)
	_press("Least_1")
	_type("0")
	assert_true((_one("PutIn") as Button).disabled)
	_type("987654")
	assert_true((_one("Least_3") as Button).button_pressed, "typing picks it")
	_press("PutIn")
	(_room() as AuctionScreen).skip()
	assert_eq(_label("SheetTitle"), "It's coming home")
	_press("Go")
	assert_eq(_label("SheetTitle"), "My things")
	assert_true(_collection().has("dragon_red"))
	_main.call("_open_collection", "where", "dragon_red")
	assert_true((_one("Pick_least_dragon_red") as Button).disabled, "once a year")
	assert_false((_one("Pick_sell_dragon_red") as Button).disabled)


func test_the_fifth_piece_leads_to_the_full_set() -> void:
	for id: String in ["dragon_red", "dragon_blue", "dragon_green", "dragon_violet"]:
		_own(id)
	_enter("dragon_gold")
	_press("Other")
	_type("49000")
	_right().pressed.emit()
	(_room() as AuctionScreen).skip()
	assert_eq((_one("Go") as Button).text, "See the full set")
	_press("Go")
	assert_eq(_label("SheetTitle"), "The five dragons")


func _enter(id: String) -> AuctionScreen:
	if not id.is_empty():
		_lots([id])
	_press("Row_shops")
	_press("Shop_auction")
	_press("Lot_dragon_gold")
	return _room() as AuctionScreen


func _lots(ids: Array[String]) -> void:
	var c := _collection()
	c.stock.clear()
	c.lots.clear()
	for id in ids:
		Auction._add_lot(c, _state.assets.valuables, id, [] as Array[String])
	_refresh()


func _own(id: String) -> void:
	_collection().pieces[id] = {"luck": 1.0, "guess": 1.1, "known": false,
			"condition": Collection.Condition.GOOD, "fake": false, "paid": 100, "got": 20,
			"how": "", "owners": []}
	_refresh()


# Where every part of a page is, but the ones that take each other's place and the ticks.
func _places(page: Control) -> Dictionary:
	var out := {}
	for node in page.find_children("*", "Control", true, false):
		var control := node as Control
		if control.is_visible_in_tree() and not control.get_parent() is Panel \
				and not control.name in ["Other", "Amount"] \
				and not control.get_parent().name in ["Other", "Amount"] and not control is Label:
			# The width of a plain text box can't be seen, the size of a button can.
			var place := control.get_global_rect()
			if not control is Button:
				place.size.x = 0.0
			out[str(page.get_path_to(control))] = place
	return out


func _type(text: String) -> void:
	var line := _one("Number") as LineEdit
	line.text = text
	line.text_changed.emit(text)


func _collection() -> Collection:
	return _state.finances.collection


func _refresh() -> void:
	_main.call("_refresh")


func _room() -> Node:
	return _main.get_node_or_null(^"Auction")


func _right() -> Button:
	return _one("Right") as Button


func _amount() -> AmountField:
	return _one("Amount") as AmountField


func _press(node_name: String) -> void:
	(_one(node_name) as Button).pressed.emit()


func _press_down(node_name: String) -> void:
	(_one(node_name) as Button).button_down.emit()


func _one(node_name: String) -> Node:
	var found := _main.find_children(node_name, "", true, false)
	return found[-1] if not found.is_empty() else null


func _label(node_name: String) -> String:
	return (_one(node_name) as Label).text
