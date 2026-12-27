extends GutTest
## My birthday gifts and keepsakes, driven through the real screens.

const MAIN := preload("res://ui/main.tscn")
const TEST_SAVE := "user://test_saves/gifts_ui.json"
const TEST_PROFILE := "user://test_saves/gifts_profile.json"
const TEST_SETTINGS := "user://test_saves/gifts_settings.cfg"

var _main: Control
var _life: LifeScreen
var _state: GameState
var _mom: Relationship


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
	_mom = _state.living(["mother"])[0]
	_mom.closeness = 60
	_fill([_got("concert tickets", 1), _got("a mixtape", 0)])


func after_each() -> void:
	await wait_process_frames(2)


func after_all() -> void:
	GameManager.save_path = GameManager.DEFAULT_SAVE_PATH
	ProfileManager.profile_path = ProfileManager.DEFAULT_PROFILE_PATH
	ProfileManager.load_profile()
	Settings.path = Settings.DEFAULT_PATH
	Settings.load_settings()
	TextFormat.currency_symbol = "$"


func test_the_line_in_the_log_opens_the_box() -> void:
	await wait_process_frames(2)
	(_life.find_child("Birthday30", true, false) as Button).pressed.emit()
	assert_eq(_title(), "My 30th birthday")
	_press("Gift_1")
	assert_eq(_title(), "Concert tickets")
	_press("Gift_use")
	assert_eq(_title(), "My 30th birthday", "told on the box")
	assert_eq(_mom.closeness, 66)
	assert_true((_one("Gift_1") as Button).disabled)
	_press("Thank")
	assert_eq(_mom.closeness, 68)
	assert_true((_one("Thank") as Button).disabled)
	_main.call("handle_back")
	assert_false(_life.is_modal_open())


func test_the_whole_log_opens_it_too() -> void:
	_life.log_requested.emit()
	await wait_process_frames(2)
	(_modal().find_child("Birthday30", true, false) as Button).pressed.emit()
	assert_eq(_title(), "My 30th birthday")


func test_an_old_birthday_only_shows() -> void:
	_state.player.age = 31
	_main.call("_refresh")
	await wait_process_frames(2)
	assert_true((_life.find_child("Birthday30", true, false) as Button).disabled)


func test_passing_on_picks_somebody() -> void:
	var dad := _state.living(["father"])[0]
	dad.closeness = 50
	_life.gifts_requested.emit()
	_press("Gift_2")
	_press("Gift_pass")
	assert_null(_modal().find_child("Person_%d" % _mom.person.id, true, false), "not back to her")
	_press("Person_%d" % dad.person.id)
	assert_gt(dad.closeness, 50)
	assert_eq(_title(), "My 30th birthday")


func test_back_goes_a_step_at_a_time() -> void:
	_life.gifts_requested.emit()
	_press("Gift_2")
	_press("Gift_pass")
	_main.call("handle_back")
	assert_eq(_title(), "A mixtape")
	_main.call("handle_back")
	assert_eq(_title(), "My 30th birthday")


func test_keepsakes_are_with_my_things() -> void:
	_life.gifts_requested.emit()
	_press("Gift_2")
	_press("Gift_keep")
	_life.hide_modal()
	_main.call("_open_collection", "shelves")
	_press("KeepsakesRow")
	assert_eq(_title(), "Keepsakes")
	assert_string_contains((_one("KeepsakeNote").find_children("*", "Label", true, false)[0] as Label).text,
			"A mixtape. Mom gave it to me when I turned 30.")
	_main.call("handle_back")
	assert_eq(_title(), "My things")


func test_a_full_shelf_asks_what_goes() -> void:
	for i in GiftBox.ROOM:
		_state.leisure.keepsakes.append({"item": "a road bike", "from": _mom.person.id, "name": "Mom",
				"age": i, "of": ""})
	_life.gifts_requested.emit()
	_press("Gift_2")
	_press("Gift_keep")
	assert_eq(_title(), "What makes room?")
	await wait_process_frames(2)
	var before := (_one("KeepsakeNote") as Control).global_position
	_press("Kept_3")
	await wait_process_frames(2)
	assert_eq((_one("KeepsakeNote") as Control).global_position, before, "nothing moves")
	_press("Swap")
	assert_eq(_state.leisure.keepsakes.size(), GiftBox.ROOM)
	assert_eq(_state.leisure.keepsakes[-1]["item"], "a mixtape")
	assert_false(_state.leisure.keepsakes.any(func(k: Dictionary) -> bool: return k["age"] == 3))


func _got(item: String, tier: int) -> Dictionary:
	return {"relation": _mom, "tier": tier, "item": item, "cash": 0, "like": "music",
			"attr": "creativity"}


func _fill(list: Array[Dictionary]) -> void:
	GiftBox.fill(_state, list)
	_main.call("_refresh")


func _modal() -> EventModal:
	return _life.get_node("%EventModal") as EventModal


func _one(node_name: String) -> Node:
	var found := _modal().find_child(node_name, true, false)
	assert_not_null(found, node_name)
	return found


func _press(node_name: String) -> void:
	(_one(node_name) as Button).pressed.emit()


func _title() -> String:
	return (_one("SheetTitle") as Label).text
