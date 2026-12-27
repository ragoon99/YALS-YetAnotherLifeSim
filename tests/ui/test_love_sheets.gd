extends GutTest
## My love life, driven through the real screens.

const LoveLab := preload("res://tests/core/love/love_lab.gd")
const MAIN := preload("res://ui/main.tscn")
const TEST_SAVE := "user://test_saves/love_ui.json"
const TEST_PROFILE := "user://test_saves/love_profile.json"
const TEST_SETTINGS := "user://test_saves/love_settings.cfg"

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
	Settings.load_settings()
	_main = add_child_autofree(MAIN.instantiate())
	(_main.get_child(0).get_node("%NewLifeButton") as Button).pressed.emit()
	_life = _main.get_child(0) as LifeScreen
	Settings.reduce_motion = true
	_state = GameManager.session.state
	_state.player.age = 30
	_state.player.money = 1000000
	_state.year = 2030
	_state.love.meets = "female"
	_state.pending_events.clear()
	_main.call("_refresh")


func after_each() -> void:
	await wait_process_frames(2)


func after_all() -> void:
	GameManager.save_path = GameManager.DEFAULT_SAVE_PATH
	ProfileManager.profile_path = ProfileManager.DEFAULT_PROFILE_PATH
	ProfileManager.load_profile()
	Settings.path = Settings.DEFAULT_PATH
	Settings.load_settings()
	TextFormat.currency_symbol = "$"


func test_a_date_from_somebodys_page_and_back() -> void:
	var zuri := LoveLab.add(_state, "partner", 30, 80)
	_life.person_selected.emit(zuri.person.id)
	assert_null(_find("romantic_dinner"))
	_press("Us")
	assert_eq(_title(), "Zuri and me")
	var date := _state.love_data.dates(_state, zuri)[0]
	_press("Love_" + String(date["id"]))
	assert_eq(zuri.dates, 1)
	assert_not_null(_find("Story"))
	_press("Main")
	assert_null(_find("Story"))
	assert_not_null(_find("Love_night_in"))
	_main.call("handle_back")
	assert_not_null(_find("Us"), "back on their page")


func test_no_dates_left_switches_them_off() -> void:
	var zuri := LoveLab.add(_state, "partner", 30, 80)
	zuri.dates = Love.MOST_DATES
	_us(zuri)
	for date in _state.love_data.dates(_state, zuri):
		assert_true((_one("Love_" + String(date["id"])) as Button).disabled)


func test_a_night_in_ends_at_the_door_and_back_on_our_page() -> void:
	var zuri := LoveLab.add(_state, "partner", 30, 80)
	_us(zuri)
	_press("Love_night_in")
	for row: Dictionary in Nights.night_in(_state, zuri)["rows"]:
		if Nights.leads_on(_state, zuri, row["id"]) and not row.get("off", false):
			_press("Love_" + String(row["id"]))
			_press("Love_careful")
			assert_not_null(_find("Door"))
			assert_eq(zuri.nights, 1)
			_press("Main")
			assert_eq(_title(), "Zuri and me")
			return
	fail_test("no evening leads to the door")


func test_proposing_is_on_our_page() -> void:
	var zuri := LoveLab.add(_state, "partner", 30, 100)
	_us(zuri)
	_press("Love_propose")
	assert_true(_life.is_showing_result())
	assert_gt(zuri.history.size(), 0)


func test_teens_see_dates_only() -> void:
	_state.player.age = 16
	var zuri := LoveLab.add(_state, "partner", 16, 80)
	_us(zuri)
	assert_null(_find("Love_night_in"))
	assert_null(_find("Love_move_in"))


func test_who_i_meet_is_asked_once() -> void:
	_state.love.meets = ""
	_state.relations.clear()
	_life.activity_selected.emit(Outings.GO)
	_press_choice("A night out")
	assert_eq(_title(), "Who would I like to meet?")
	_press("Love_both")
	assert_eq(_title(), "Where tonight?")
	assert_eq(_state.love.meets, "both")
	_main.call("handle_back")
	assert_eq(_title(), "Go out")
	_press_choice("A night out")
	assert_eq(_title(), "Where tonight?")


func test_not_answering_who_goes_back() -> void:
	_state.love.meets = ""
	_state.relations.clear()
	_life.activity_selected.emit(Outings.GO)
	_press_choice("A night out")
	_main.call("handle_back")
	assert_eq(_title(), "Go out")


func test_one_night_to_the_morning() -> void:
	_state.relations.clear()
	_main.call("_open_love", LoveDesk.OUT)
	_press("Love_bar")
	_state.love.tonight["yes"] = true
	(_main.get("_sheets") as LoveDesk).call("_go_to", LoveDesk.WHERE)
	assert_true((_one("Careful") as CheckButton).button_pressed)
	_press("Love_theirs")
	assert_not_null(_find("Door"))
	_press("Main")
	assert_eq(_title(), "Good morning, probably")
	_main.call("handle_back")
	assert_eq(_title(), "Good morning, probably", "it wants an answer")
	_press("Love_thank")
	_press("Main")
	assert_false(_life.is_modal_open())


func test_the_app_is_on_my_phone() -> void:
	_life.activity_selected.emit(SocialDesk.ID)
	_press("Dating")
	assert_eq(_title(), "Maybe")
	assert_eq(_state.love.looked, 1)
	_press("Love_no")
	assert_eq(_state.love.looked, 2)
	var who: LifeCharacter = _state.love.tonight["person"]
	_main.call("handle_back")
	_press("Dating")
	assert_eq(_state.love.tonight["person"], who, "nobody new for closing the app")
	assert_eq(_state.love.looked, 2)


func test_our_page_waits_until_i_am_free() -> void:
	var zuri := LoveLab.add(_state, "partner", 30, 80)
	_state.legal.imprison(3)
	_life.person_selected.emit(zuri.person.id)
	assert_null(_find("Us"))


func test_a_match_is_a_first_date() -> void:
	_main.call("_open_love", LoveDesk.APP)
	for i in 200:
		if _find("Love_yes") == null:
			_state.love.looked = 0
			_main.call("_open_love", LoveDesk.APP)
		_state.love.tonight["fake"] = false
		_press("Love_yes")
		if _state.love.tonight.has("match"):
			break
	assert_eq(_title(), "It's a match!")
	_press("Main")
	assert_true(_main.get("_minigame") is DateScreen)


func test_speed_dating_to_the_tick() -> void:
	_main.call("_open_love", LoveDesk.OUT)
	_press("Love_speed")
	for i in Nights.SPEED_ROUNDS:
		_press("Love_0")
	assert_eq(_title(), "One tick each")
	_press("Love_1")
	_press("Main")
	assert_false(_life.is_modal_open())


func test_a_card_opens_the_fling_and_people_opens_it_again() -> void:
	var who := Nights.stranger(_state, LoveLab.person(_state, 30), "Somebody I just met")
	_state.pending_events.assign([{"id": "fling_holiday", "target": who.person.id}])
	_main.call("_next_step")
	_main.call("_on_answer", 0)
	assert_eq(who.kind, "fling")
	_life.person_selected.emit(who.person.id)
	assert_eq(_title(), "Zuri and me")
	for i in Flings.MEMORIES:
		var rows: Array = Flings.view(_state)["rows"]
		for row: Dictionary in rows:
			if not row["off"]:
				_press("Love_" + String(row["id"]))
				break
		if _find("Door") != null:
			_press("Main")
	if _find("Love_proper") == null:
		_press("Main")
	assert_not_null(_find("Love_proper"))
	_press("Love_proper")
	_press("Main")
	assert_false(_life.is_modal_open())
	assert_true(_state.love.fling.is_empty())


func test_the_rules_with_somebody_casual() -> void:
	var tomas := LoveLab.add(_state, "casual", 30, 50)
	_life.person_selected.emit(tomas.person.id)
	_press("Love_rules")
	_press("Love_only")
	assert_eq(tomas.rules, "only")
	_press("Main")
	assert_not_null(_find("Love_official"))


func test_switched_off_there_is_no_after_dark() -> void:
	Settings.set_after_dark(false)
	GameManager.update_topics()
	_main.call("_refresh")
	_life.activity_selected.emit(Outings.GO)
	assert_null(_find(FunDesk.NIGHT))
	_life.hide_modal()
	_life.activity_selected.emit(SocialDesk.ID)
	assert_null(_find("Dating"))
	_life.hide_modal()
	var zuri := LoveLab.add(_state, "spouse", 30, 80)
	_us(zuri)
	assert_null(_find("Love_night_in"))
	Settings.set_after_dark(true)
	GameManager.update_topics()


func _us(r: Relationship) -> void:
	_life.person_selected.emit(r.person.id)
	_press("Us")


func _modal() -> EventModal:
	return _life.get_node("%EventModal") as EventModal


func _find(node_name: String) -> Node:
	for node in _modal().find_children(node_name, "", true, false):
		if not node.is_queued_for_deletion():
			return node
	return null


func _one(node_name: String) -> Node:
	var found := _find(node_name)
	assert_not_null(found, node_name)
	return found


func _press(node_name: String) -> void:
	var button := _one(node_name) as Button
	if button != null:
		button.pressed.emit()


func _press_choice(label: String) -> void:
	for node in _modal().find_children("*", "Button", true, false):
		if (node as Button).accessibility_name.begins_with(label) and not node.is_queued_for_deletion():
			(node as Button).pressed.emit()
			return
	fail_test("no choice " + label)


func _title() -> String:
	return (_one("SheetTitle") as Label).text
