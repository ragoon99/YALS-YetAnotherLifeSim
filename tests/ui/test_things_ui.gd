extends GutTest
## Copies, the flea market, my things, my will and what was left to me, driven through the real
## screens.

const MAIN := preload("res://ui/main.tscn")
const TEST_SAVE := "user://test_saves/things_ui.json"
const TEST_PROFILE := "user://test_saves/things_profile.json"
const TEST_SETTINGS := "user://test_saves/things_settings.cfg"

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
	_state.finances.collection.lots.clear()
	FleaMarket.fill(_state, _state.assets)
	_life.show_tab(3, false)
	_refresh()


func after_each() -> void:
	await wait_process_frames(2)


func after_all() -> void:
	GameManager.save_path = GameManager.DEFAULT_SAVE_PATH
	ProfileManager.profile_path = ProfileManager.DEFAULT_PROFILE_PATH
	ProfileManager.load_profile()
	Settings.path = Settings.DEFAULT_PATH
	Settings.load_settings()
	TextFormat.currency_symbol = "$"


func test_an_odd_lot_asks_before_i_sit_down() -> void:
	_odd("dragon_gold", false)
	_pick("auction")
	assert_string_contains(_texts(_one("Lot_dragon_gold")), "Dargon")
	_press("Lot_dragon_gold")
	assert_eq(_label("SheetTitle"), "Midas, the gold dragon")
	_press("Pick_auction")
	assert_eq(_label("SheetTitle"), "The auction")
	_press("Lot_dragon_gold")
	var bank := _state.player.money
	_press("Ask")
	assert_lt(_state.player.money, bank)
	assert_string_contains(_texts(_one("CollectionSheet")), "It's real")
	_press("Pick_risk_dragon_gold")
	assert_true(_main.get_node_or_null(^"Auction") is AuctionScreen)


func test_an_odd_lot_that_is_a_copy_closes() -> void:
	_odd("dragon_gold", true)
	_pick("odd:dragon_gold")
	_press("Ask")
	assert_string_contains(_texts(_one("CollectionSheet")), "It's a copy")
	_press("Pick_auction")
	var lot := _one("Lot_dragon_gold") as Button
	assert_true(lot.disabled)
	assert_string_contains(_texts(lot), "✕ Copy")


func test_i_can_risk_it_or_not_afford_it() -> void:
	_odd("dragon_gold", true)
	_state.player.money = 1
	_pick("odd:dragon_gold")
	assert_true((_one("Ask") as Button).disabled)
	assert_true((_one("Pick_risk_dragon_gold") as Button).disabled)
	_state.player.money = 50000
	_pick("odd:dragon_gold")
	_press("Pick_risk_dragon_gold")
	assert_true(_main.get_node_or_null(^"Auction") is AuctionScreen)


func test_the_expert_tells_me_i_have_a_copy() -> void:
	_own("dragon_gold", {"fake": true})
	_pick("piece:dragon_gold")
	assert_false(_texts(_one("CollectionSheet")).contains("Copy"), "nothing gives it away")
	_press("Pick_do_expert_dragon_gold")
	assert_string_contains(_texts(_one("CollectionSheet")), "Doesn't count")
	_press("Pick_shelves")
	assert_string_contains(_texts(_one("Stand_dragon_gold")), "✕ Copy")
	_press("Stand_dragon_gold")
	assert_null(_one("Pick_do_expert_dragon_gold"))
	assert_null(_one("Pick_do_restore_dragon_gold"))
	_press("Pick_where_dragon_gold")
	assert_eq(_label("SheetTitle"), "Where shall I sell the copy?")
	_press("Pick_do_sell_dragon_gold")
	assert_false(_collection().has("dragon_gold"))


func test_from_prison_i_see_my_things_but_go_nowhere() -> void:
	_own("toast")
	_state.legal.prison_years = 3
	_refresh()
	var shops := _one("Row_shops") as Button
	assert_true(shops.disabled)
	assert_false((shops.find_child("GoArrow", true, false) as Control).visible)
	assert_false((_one("Row_mine") as Button).disabled)
	_pick("mine")
	assert_not_null(_one("Stand_toast"))
	assert_null(_one("Pick_shops"))
	assert_null(_one("Tab_wear"), "no mirror in there")


func test_the_buttons_stay_put_while_i_choose() -> void:
	var kids := _family()
	kids[1].first_name = "Maximilian"
	_own("toast")
	_pick("willthings")
	await wait_physics_frames(3)
	for i in 3:
		var before := (_one("Go") as Control).get_global_rect()
		_press("Option_%d" % i)
		await wait_physics_frames(2)
		assert_eq((_one("Go") as Control).get_global_rect(), before)
	_pick("who:toast")
	await wait_physics_frames(3)
	var give := (_one("GiveIt") as Control).get_global_rect()
	for kid in kids:
		_press("Person_%d" % kid.id)
		await wait_physics_frames(2)
		assert_eq((_one("GiveIt") as Control).get_global_rect(), give)


func test_the_auction_says_why_i_cannot_sell_again() -> void:
	_own("toast")
	_collection().returned = {"id": "tiara", "piece": {}, "back": 5, "lied": true,
			"age": _state.player.age - 1}
	_pick("auction")
	var row := _one("Pick_consign") as Button
	assert_true(row.disabled)
	assert_string_contains(_texts(row), "My last sale isn't over yet")


func test_a_known_copy_is_never_auctioned_without_the_warning() -> void:
	_own("dragon_gold", {"fake": true, "known": true})
	_own("toast")
	_pick("consign")
	_press("Stand_dragon_gold")
	assert_eq(_label("SheetTitle"), "Where shall I sell the copy?")
	_pick("consign")
	_press("Stand_toast")
	assert_eq(_label("SheetTitle"), "What's the least I'd take?")


func test_odile_knows_a_copy() -> void:
	_own("dragon_gold", {"fake": true})
	_pick("sell:dragon_gold")
	assert_string_contains(_texts(_one("CollectionSheet")), "Odile says")
	assert_true(Copies.is_known(_collection().pieces["dragon_gold"]))
	_pick("sell:dragon_gold")
	assert_eq(_label("SheetTitle"), "Sell to Odile")


func test_the_box_shows_one_thing_after_the_other() -> void:
	_press("Row_shops")
	_press("Shop_flea")
	var c := _collection()
	assert_eq(_label("ThingName"), _state.assets.valuables.name_of(c.box[0]["id"]))
	await wait_process_frames(2)
	var before := _rects()
	for i in FleaMarket.THINGS - 1:
		assert_eq((_one("PutBack") as Button).text, "Put it back")
		_press("PutBack")
	assert_eq((_one("PutBack") as Button).text, "Leave it all")
	assert_eq(_label("ThingName"), _state.assets.valuables.name_of(c.box[-1]["id"]))
	await wait_process_frames(2)
	assert_eq(_rects(), before, "nothing moved")
	_press("PutBack")
	assert_eq(_label("SheetTitle"), "I went home with nothing")
	_press("Pick_shops")
	assert_string_contains(_texts(_one("Shop_flea")), "gone until next year")
	_press("Shop_flea")
	assert_not_null(_one("Shop_flea"), "a toast says why, the page stays")


func test_i_take_one_thing_home() -> void:
	_pick("flea")
	_press("PutBack")
	var id := String(_collection().box[1]["id"])
	_press("Pick_take")
	assert_true(_collection().has(id))
	assert_eq(_label("CelebrationTitle"), "Mine now!")


func test_the_tabs_of_my_things() -> void:
	_own("toast")
	_state.finances.items.assign(["yacht"])
	_refresh()
	_press("Row_mine")
	assert_true((_one("MirrorPage") as Control).visible)
	_press("Tab_shelves")
	assert_true((_one("CollectionPage") as Control).visible)
	_press("Tab_stuff")
	assert_false((_one("CollectionPage") as Control).visible)
	_press("Stuff_yacht")
	assert_eq(_label("AssetName"), "Yacht")
	_pick("shops")
	_press("Shop_fancy")
	assert_not_null(_one("Shop"), "the fancy shop")
	_pick("shops")
	_press("Pick_close")
	assert_false((_life.get("_modal") as Control).visible)


func test_the_mirror_is_as_tall_after_a_long_collection() -> void:
	for def: Dictionary in _state.assets.valuables.pieces.slice(0, 40):
		_collection().pieces[def["id"]] = _piece()
	_pick("mine")
	await wait_physics_frames(4)
	var tall := (_one("Me") as Control).size.y
	_pick("shelves")
	await wait_physics_frames(4)
	_press("Tab_wear")
	await wait_physics_frames(4)
	assert_eq((_one("Me") as Control).size.y, tall)
	assert_gt(tall, float(Palette.px(MirrorPage.LEAST_HEIGHT)))


func test_a_teenager_with_nothing_has_a_mirror() -> void:
	_state.player.age = 13
	_refresh()
	_press("Row_mine")
	assert_true((_one("MirrorPage") as Control).visible)
	_state.player.age = 12
	_refresh()
	_press("Row_mine")
	assert_null(_one("MirrorPage"))


func test_at_the_mirror() -> void:
	_own("tiara")
	_pick("mine")
	_press("Part_hat")
	_press("Wear_tiara")
	assert_eq(_state.player.outfit, {"hat": "tiara"})
	assert_string_contains(_texts(_one("Wear_tiara")), "On me")
	assert_string_contains(_label("MirrorNote"), "bingo")
	_press("Wear_cone")
	assert_string_contains(_label("MirrorNote"), "Not mine yet")
	_press("Dye_teal")
	assert_eq(SavePreview.read(TEST_SAVE)["person"].outfit, {"hat": "tiara", "dye": "teal"})
	_press("Pick_surprise")
	assert_true(_state.player.outfit.has("cut"))
	_press("Pick_close")
	assert_false((_life.get("_modal") as Control).visible)
	_pick("shelves")
	assert_true((_one("CollectionPage") as Control).visible)


func test_my_money_goes_to_one_person_or_in_shares() -> void:
	var kids := _family()
	_main.call("_open_money", "write_will")
	assert_eq(_label("SheetTitle"), "My will")
	assert_null(_one("Pick_willthings"), "I have none")
	_press("Pick_willmoney")
	_press("Option_1")
	_press("Go")
	assert_true((_one("GiveIt") as Button).disabled, "nobody picked")
	_press("Person_%d" % kids[1].id)
	_press("GiveIt")
	assert_eq(Will.money_mode(_state), Will.Mode.ONE)
	assert_string_contains(_texts(_one("Pick_willmoney")), "Everything to %s" % kids[1].first_name)
	_press("Pick_willmoney")
	_press("Option_0")
	_press("Go")
	assert_eq(Will.money_mode(_state), Will.Mode.FAMILY)
	_press("Pick_willmoney")
	_press("Option_2")
	_press("Go")
	assert_true((_one("Less_%d" % kids[0].id) as Button).disabled)
	for i in 20:
		_press("More_%d" % kids[0].id)
	assert_eq(_label("NotGiven"), "0%")
	assert_true((_one("More_%d" % kids[1].id) as Button).disabled, "nothing left to give")
	assert_true((_one("Pick_who_share") as Button).disabled, "nobody could get anything")
	_press("Less_%d" % kids[0].id)
	_press("Pick_who_share")
	assert_null(_one("Person_%d" % kids[0].id), "has a share already")
	_press("Person_%d" % kids[2].id)
	_press("GiveIt")
	assert_eq(_label("Percent_%d" % kids[2].id), "5%")
	assert_eq(_label("NotGiven"), "0%")


func test_my_things_are_shared_out_and_one_is_special() -> void:
	var kids := _family()
	for id: String in _state.assets.valuables.set_of("cards") + (["late_watch"] as Array[String]):
		_own(id)
	_pick("will")
	_press("Pick_willthings")
	_press("Option_0")
	_press("Go")
	assert_eq(_state.finances.will_things, Will.FAIR)
	_press("Pick_gift")
	_press("Set_dragon_red")
	assert_eq(_label("SheetTitle"), "Who gets the set?")
	_press("Person_%d" % kids[0].id)
	_press("GiveIt")
	assert_eq(_state.finances.gifts.size(), Valuables.SET_SIZE)
	assert_string_contains((_one("Set_dragon_red") as Button).text, kids[0].first_name)
	_press("Stand_late_watch")
	_press("Person_%d" % kids[1].id)
	_press("GiveIt")
	_press("Pick_will")
	assert_not_null(_one("Pick_who_late_watch"))
	_press("Pick_who_late_watch")
	_press("Pick_set_late_watch_0")
	assert_false(_state.finances.gifts.has("late_watch"), "taken back")


func test_my_things_open_on_the_last_tab() -> void:
	_own("late_watch")
	_pick("mine")
	assert_true((_one("Tab_wear") as Button).button_pressed, "the mirror, the first time")
	_press("Tab_shelves")
	_pick("close")
	_pick("mine")
	assert_true((_one("Tab_shelves") as Button).button_pressed)
	_press("Tab_stuff")
	Settings.things_tab = ""
	Settings.load_settings()
	assert_eq(Settings.things_tab, "stuff", "also after a restart")
	_press("Tab_wear")
	_state.player.age = 12
	_pick("mine")
	assert_null(_one("Tab_wear"))
	assert_true((_one("Tab_shelves") as Button).button_pressed, "no mirror yet")


func test_a_find_leads_back_to_the_shops_and_a_sale_to_my_shelves() -> void:
	_own("late_watch")
	_own("toast")
	_pick("shops")
	_press("Shop_flea")
	_pick("take")
	if _life.is_showing_result():
		_life.result_closed.emit()
		assert_not_null(_one("Shop_flea"))
	_pick("piece:toast")
	_pick("do:sell:toast")
	assert_true(_life.is_showing_result())
	_life.result_closed.emit()
	assert_not_null(_one("Stand_late_watch"), "what I still have")


func test_without_children_things_cannot_be_shared_out() -> void:
	_state.relations.clear()
	_add("friend", 30)
	_own("late_watch")
	_pick("willthings")
	assert_null(_one("Option_2"))
	assert_true((_one("Option_1") as Button).button_pressed, "sold, as usual")


func test_the_next_life_begins_with_what_was_left() -> void:
	var kids := _family()
	_own("late_watch")
	_own("toast")
	Will.give_things(_state, str(kids[0].id))
	_state.player.gender = "female"
	_state.player.alive = false
	_state.player.flags["death_cause"] = "a test"
	_life.result_closed.emit()
	var obituary := _main.get_child(0) as Obituary
	assert_string_contains(_texts(obituary), "My things go to")
	assert_eq(obituary.get_node("%HeirButtons").get_child_count(), 1)
	(obituary.get_node("%MoreHeirsButton") as Button).pressed.emit()
	var sheet := _main.find_children("*", "HeirSheet", true, false)[0] as HeirSheet
	assert_true(_main.call("handle_back"), "back closes it")
	(obituary.get_node("%MoreHeirsButton") as Button).pressed.emit()
	await wait_process_frames(1)
	sheet = _main.find_children("*", "HeirSheet", true, false)[0] as HeirSheet
	(sheet.find_child("Heir_%d" % kids[0].id, true, false) as Button).pressed.emit()
	_life = _main.get_child(0) as LifeScreen
	_state = GameManager.session.state
	assert_eq(_label("SheetTitle"), "Mum left me 2 things")
	_press("Pick_shelves")
	_press("Stand_late_watch")
	assert_not_null(_one("Family"))
	_main.call("_show_left")
	assert_not_null(_one("Family"), "told only once")


func test_the_attic_has_its_picture() -> void:
	var c := _collection()
	_state.pending_events.clear()
	c.attic = _piece().merged({"id": "late_watch"})
	var view := Attic.view(_state, _state.assets)
	var card: Dictionary = view["card"]
	assert_eq(card["scene"], "attic")
	var shown: Dictionary = card.merged({"text": view["text"], "choices": view["choices"],
			"position": 1, "total": 1})
	var event_card: EventCard = add_child_autofree(EventCard.new())
	event_card.show_event(shown)
	assert_eq((event_card.get("_scene") as Control).get_child_count(), 1)
	assert_eq(event_card.choices().size(), 2)
	event_card.show_event(shown)
	assert_eq((event_card.get("_scene") as Control).get_child_count(), 1, "not twice")


# Three children, the oldest first.
func _family() -> Array[LifeCharacter]:
	_state.relations.clear()
	return [_add("child", 9), _add("child", 8), _add("child", 7)]


func _add(kind: String, age: int) -> LifeCharacter:
	var person := LifeCharacter.new()
	person.id = _state.take_person_id()
	person.first_name = "Kid%d" % person.id
	person.last_name = "Test"
	person.gender = "male"
	person.age = age
	_state.add_relation(Relationship.create(person, kind, 80, 20))
	return person


func _odd(id: String, fake: bool) -> void:
	Auction._add_lot(_collection(), _state.assets.valuables, id, [] as Array[String])
	var lot := _collection().lots[-1]
	lot.merge({"odd": true, "fake": fake, "start": 50}, true)


func _collection() -> Collection:
	return _state.finances.collection


func _refresh() -> void:
	_main.call("_refresh")


func _own(id: String, extra := {}) -> void:
	_collection().pieces[id] = _piece().merged(extra, true)
	_refresh()


func _piece() -> Dictionary:
	return {"luck": 1.0, "guess": 1.1, "known": false, "condition": Collection.Condition.GOOD,
			"fake": false, "paid": 100, "got": 20, "how": "dealer", "owners": []}


func _pick(pick: String) -> void:
	_life.shop_picked.emit(CollectionSheets.PICK + pick)


# Where the parts of the box are.
func _rects() -> Array[Rect2]:
	var out: Array[Rect2] = []
	for node_name: String in ["PutBack", "Pick_take", "Says"]:
		out.append((_one(node_name) as Control).get_global_rect())
	return out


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
