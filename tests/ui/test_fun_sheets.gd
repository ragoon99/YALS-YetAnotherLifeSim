extends GutTest
## The Activities page with its favorites, and the sheets that stay open: going out, kid games,
## the casino, an addiction and staying clean. Also events with a scene of their own.

const MAIN := preload("res://ui/main.tscn")
const TEST_SAVE := "user://test_saves/fun_sheets.json"
const TEST_PROFILE := "user://test_saves/fun_sheets_profile.json"
const TEST_SETTINGS := "user://test_saves/fun_sheets_settings.cfg"

var _main: Control
var _life: LifeScreen


func before_each() -> void:
	GameManager.save_path = TEST_SAVE
	SaveIO.delete(TEST_SAVE)
	ProfileManager.profile_path = TEST_PROFILE
	SaveIO.delete(TEST_PROFILE)
	ProfileManager.load_profile()
	Settings.path = TEST_SETTINGS
	DirAccess.remove_absolute(TEST_SETTINGS)
	Settings.load_settings()
	Settings.favorites.clear()
	_main = add_child_autofree(MAIN.instantiate())
	(_main.get_child(0).get_node("%NewLifeButton") as Button).pressed.emit()
	_life = _main.get_child(0) as LifeScreen
	var state := _state()
	state.pending_events.clear()
	state.player.age = 30
	state.player.money = 100000
	state.player.set_stat("health", 90)
	_main.call("_refresh")
	_main.call("_next_step")


func after_each() -> void:
	await wait_process_frames(2)


func after_all() -> void:
	GameManager.save_path = GameManager.DEFAULT_SAVE_PATH
	ProfileManager.profile_path = ProfileManager.DEFAULT_PROFILE_PATH
	ProfileManager.load_profile()
	Settings.path = Settings.DEFAULT_PATH
	Settings.load_settings()


func test_favorites_come_first_and_leave_their_group() -> void:
	var page := _page()
	page.show_activities(Activities.available(_state()))
	assert_null(page.find_child("Group_favorites", true, false), "no section without favorites")
	Settings.set_favorite("hobbies", true)
	Settings.set_favorite("lemonade", true)  # I'm too old for it: it waits
	page.show_activities(Activities.available(_state()))
	var group := page.find_child("Group_favorites", true, false)
	assert_eq(group.get_index(), 0)
	assert_eq(group.find_children("Activity_*", "Button", true, false).size(), 1)
	assert_eq(page.find_children("Activity_hobbies", "Button", true, false).size(), 1)


func test_every_activity_has_an_icon_and_a_group() -> void:
	for id: String in ActivitiesPage.LOOKS:
		var look: Array = ActivitiesPage.LOOKS[id]
		assert_true(ResourceLoader.exists(Icons.ART_DIR % look[0]), id)
		assert_has(ActivitiesPage.GROUP_NAMES, look[1])
	assert_eq(ActivitiesPage.CHILD_ORDER.size(), ActivitiesPage.GROUP_NAMES.size())


func test_the_star_keeps_the_sheet_open_and_changes_the_line() -> void:
	for id: String in ["goout", "hobbies", "doctor"]:
		_life.activity_selected.emit(id)
		var star := _button("Favorite")
		assert_not_null(star, id)
		star.button_pressed = true
		assert_true(_modal().visible, id)
		assert_has(Settings.favorites, id)
		assert_string_contains(_texts(), "Now it's at the top of my Activities.")
		star.button_pressed = false
		assert_does_not_have(Settings.favorites, id)
		_button("Done" if id == "hobbies" else "NotNow").pressed.emit()
		assert_false(_modal().visible, id)


func test_going_out_stays_open_with_what_happened() -> void:
	var friend := _person("friend", 80)
	Outings.pick_company(_state(), Outings.GO, friend.person.id)
	_life.activity_selected.emit("goout")
	assert_string_contains(_texts(), "Who's coming?")
	_card("Cinema").pressed.emit()
	assert_true(_modal().visible)
	assert_not_null(_modal().find_child("Banner", true, false))
	assert_true(_card("Cinema").disabled)
	assert_gt(friend.closeness, 80)
	assert_eq(_button("NotNow").text, "Done")
	_life.modal_outside_pressed.emit()
	assert_false(_modal().visible)


func test_picking_somebody_from_the_whole_list() -> void:
	var last: Relationship = null
	for i in 20:
		last = _person("coworker" if i % 2 == 0 else "friend", 90 - i * 2)
	last.person.first_name = "Zebedee"
	_life.activity_selected.emit("explore")
	_button("Everybody").pressed.emit()
	var search := _modal().find_child("Search", true, false) as LineEdit
	search.text_changed.emit("zebed")
	var shown := _modal().find_children("Person_*", "Button", true, false).filter(
			func(b: Button) -> bool: return b.visible)
	assert_eq(shown.size(), 1)
	(shown[0] as Button).pressed.emit()
	assert_eq(Outings.company(_state(), Outings.WALK), last)
	assert_string_contains(_texts(), "Zebedee")
	_button("Everybody").pressed.emit()
	_life.modal_outside_pressed.emit()
	assert_true(_modal().visible, "back to the sheet, not closed")
	assert_string_contains(_texts(), "1 walk left")


func test_kid_games_grey_out_when_the_afternoons_are_gone() -> void:
	_state().player.age = 8
	_person("sibling", 70).person.age = 9
	_life.activity_selected.emit("playground")
	_card("Go down the big slide").pressed.emit()
	assert_true(_modal().visible)
	_card("Go down the big slide").pressed.emit()
	assert_string_contains(_texts(), "No afternoons left")
	_button("NotNow").pressed.emit()
	var page := _page()
	page.show_activities(Activities.available(_state()), true)
	assert_true((page.find_child("Activity_playground", true, false) as Button).disabled)


func test_a_hand_of_blackjack_from_the_deal_to_the_door() -> void:
	_legal_casino()
	_life.activity_selected.emit("casino")
	var before := _state().player.money
	_button("Stake1").pressed.emit()
	_card("Blackjack").pressed.emit()
	assert_eq(_state().player.money, before - Casino.stake(_state(), 1))
	assert_not_null(_modal().find_child("Table", true, false))
	assert_null(_button("Favorite"), "no star during a hand")
	if not _state().leisure.hand.is_empty():
		_card("Stand").pressed.emit()
	assert_true(_state().leisure.hand.is_empty())
	assert_not_null(_modal().find_child("Banner", true, false))
	_button("NotNow").pressed.emit()
	assert_false(_modal().visible)


func test_many_cards_overlap_instead_of_widening_the_sheet() -> void:
	for width: int in [220, 160]:
		var fan := CasinoSheets.Fan.new()
		add_child_autofree(fan)
		for i in 7:
			var card := Control.new()
			card.custom_minimum_size = Vector2(Palette.px(CasinoSheets.CARD.x), 10)
			fan.add_child(card)
		fan.size = Vector2(Palette.px(width), 10)
		await wait_process_frames(2)
		assert_almost_eq((fan.get_child(6) as Control).get_rect().end.x, float(Palette.px(width)), 1.0)
		assert_gt((fan.get_child(1) as Control).position.x, 0.0)
	var two := CasinoSheets.Fan.new()
	add_child_autofree(two)
	for i in 2:
		var card := Control.new()
		card.custom_minimum_size = Vector2(Palette.px(CasinoSheets.CARD.x), 10)
		two.add_child(card)
	two.size = Vector2(Palette.px(220), 10)
	await wait_process_frames(2)
	assert_almost_eq((two.get_child(1) as Control).position.x,
			float(Palette.px(CasinoSheets.CARD.x + CasinoSheets.CARD_GAP)), 1.0, "side by side")


func test_a_hand_waits_for_me_when_i_close_the_sheet() -> void:
	_legal_casino()
	_state().leisure.hand = {"bet": 50, "me": [9, 6], "dealer": [12, 7]}
	_life.activity_selected.emit("casino")
	_life.modal_outside_pressed.emit()
	assert_false(_modal().visible)
	_life.activity_selected.emit("casino")
	assert_string_contains(_texts(), "Dealer plays next")


func test_the_back_button_at_the_casino() -> void:
	_legal_casino()
	_state().leisure.hand = {"bet": 50, "me": [9, 6], "dealer": [12, 7]}
	_life.activity_selected.emit("casino")
	assert_true(_main.call("handle_back"))
	assert_false(_modal().visible)
	assert_false(_state().leisure.hand.is_empty(), "the hand waits")
	_state().leisure.hand = {}
	_add_problem("gambling", Health.PROBLEM)
	_life.activity_selected.emit("casino")
	_card("Slot machine").pressed.emit()
	for i in 60:
		if not _modal().visible:
			break
		assert_true(_main.call("handle_back"))
	assert_false(_modal().visible, "Back is a try to walk away")


func test_with_a_problem_leaving_takes_willpower() -> void:
	_legal_casino()
	_add_problem("gambling", Health.PROBLEM)
	_life.activity_selected.emit("casino")
	assert_string_contains(_texts(), "No bet limit")
	_card("Slot machine").pressed.emit()
	assert_string_contains(_texts(), "One more bet")
	# A tap outside is a try to walk away too; it can't go on for ever.
	for i in 60:
		if not _modal().visible:
			break
		_life.modal_outside_pressed.emit()
	assert_false(_modal().visible)


func test_an_addiction_shows_its_steps_and_ways_out() -> void:
	for id: String in ["alcohol", "gambling", "nicotine", "painkillers", "drugs"]:
		_state().health.ailments.clear()
		_add_problem(id, Health.OUT_OF_CONTROL)
		_life.activity_selected.emit("mind:" + id)
		var texts := _texts()
		assert_string_contains(texts, "Out of control")
		assert_string_contains(texts, "Ways out")
		assert_string_contains(texts, "%")
		assert_null(_button("Favorite"))
		for button in _modal().get_node("%Choices").find_children("*", "Button", true, false):
			assert_false((button as Button).accessibility_name.is_empty())
		_button("NotNow").pressed.emit()


func test_a_try_leaves_the_sheet_open_and_a_cure_opens_staying_clean() -> void:
	_add_problem("alcohol", Health.PROBLEM)
	_life.activity_selected.emit("mind:alcohol")
	(_modal().get_node("%Choices").find_children("*", "Button", true, false)[0] as Button) \
			.pressed.emit()
	assert_true(_modal().visible)
	assert_not_null(_modal().find_child("Banner", true, false))
	if _state().health.sober.has("alcohol"):
		assert_not_null(_modal().find_child("CleanYears", true, false))
	else:
		assert_string_contains(_texts(), "I've had this year's try.")


func test_one_kind_of_support_a_year() -> void:
	_state().health.sober["gambling"] = 3
	_life.activity_selected.emit("clean:gambling")
	assert_string_contains(_texts(), "3 years without a bet")
	_card("Help someone new").pressed.emit()
	assert_null(_card("Help someone new"))
	assert_string_contains(_texts(), "Done this year")


func test_an_event_with_a_scene_opens_on_its_own_sheet() -> void:
	_state().pending_events.append({"id": "drugs_offer_alone", "target": -1})
	_main.call("_next_step")
	_life.answer_made.emit(0)
	assert_string_contains(_texts(), "No thanks")
	_life.modal_outside_pressed.emit()
	assert_eq(_state().pending_events.size(), 1, "closing it answers nothing")
	_life.answer_made.emit(0)
	_card("Say yes").pressed.emit()
	assert_string_contains(_texts(), "Twice in two years makes it a habit.")
	assert_true(_state().pending_events.is_empty())
	_life.modal_outside_pressed.emit()
	assert_false(_modal().visible)


func test_rehab_from_the_hospital_bed() -> void:
	for case: String in ["poor", "tried", "rich"]:
		_state().health.ailments.clear()
		_state().health.sober.clear()
		_state().health.used_this_year.clear()
		_add_problem("drugs", Health.OUT_OF_CONTROL)
		_state().player.money = 0 if case == "poor" else 10000000
		if case == "tried":
			_state().health.used_this_year.append("treat:drugs")
		_state().pending_events.assign([{"id": "drugs_hospital_alone", "target": 0}])
		_main.call("_next_step")
		_life.answer_made.emit(0)
		var rehab := _card("Go straight to rehab")
		assert_eq(rehab.disabled, case != "rich", case)
		if case != "rich":
			_life.modal_outside_pressed.emit()
			assert_eq(_state().pending_events.size(), 1, case)
			continue
		rehab.pressed.emit()
		assert_true(_state().pending_events.is_empty())
		assert_lt(_state().health.stage_of("drugs"), Health.OUT_OF_CONTROL, "a step better, or clean")
		assert_lt(_state().player.money, 10000000)
		assert_not_null(_modal().find_child("Banner", true, false))
		_life.modal_outside_pressed.emit()


func test_a_waiting_offer_goes_with_the_switch() -> void:
	_state().pending_events.assign([{"id": "drugs_offer_alone", "target": 0}])
	SaveIO.save(_state(), TEST_SAVE)
	GameManager.session = null
	Settings.set_drugs(false)
	GameManager.update_topics()
	assert_true(GameManager.continue_life())
	assert_true(_state().pending_events.is_empty())
	Settings.set_drugs(true)


func test_the_casino_without_time_or_money() -> void:
	_legal_casino()
	_state().player.money = Casino.stake(_state(), 0)
	_life.activity_selected.emit("casino")
	assert_true((_button("Stake0")).button_pressed, "the highest I can afford")
	assert_false(_card("Slot machine").disabled)
	_button("NotNow").pressed.emit()
	_state().player.money = 100000
	_state().slots.enabled = true
	_state().slots.left = 0
	_life.activity_selected.emit("casino")
	assert_true(_card("Slot machine").disabled, "no time left this season")
	_button("NotNow").pressed.emit()
	_add_problem("gambling", Health.PROBLEM)
	_life.activity_selected.emit("casino")
	_card("Slot machine").pressed.emit()
	assert_string_contains(_texts(), "One more bet")


func test_the_switches_hide_their_theme() -> void:
	_legal_casino()
	assert_true(_has_row("casino"))
	Settings.set_gambling(false)
	GameManager.update_topics()
	assert_false(_has_row("casino"))
	_add_problem("gambling", Health.PROBLEM)
	assert_true(_has_row("mind:gambling"), "what I have can still be treated")
	Settings.set_gambling(true)
	GameManager.update_topics()


func test_the_settings_page_has_both_switches() -> void:
	_main.call("show_main_menu")
	var menu := _main.get_child(0) as MainMenu
	for id: String in ["GamblingToggle", "DrugsToggle"]:
		var toggle := menu.find_child(id, true, false) as CheckButton
		assert_true(toggle.button_pressed, id)
	(menu.find_child("DrugsToggle", true, false) as CheckButton).button_pressed = false
	assert_false(Settings.drugs)
	assert_eq(Settings.hidden_topics(), ["drugs"] as Array[String])
	Settings.set_drugs(true)


func _state() -> GameState:
	return GameManager.session.state


func _modal() -> EventModal:
	return _life.get_node("%EventModal") as EventModal


func _page() -> ActivitiesPage:
	return add_child_autofree((load("res://ui/activities_page.tscn") as PackedScene).instantiate())


func _has_row(id: String) -> bool:
	return Activities.available(_state()).any(func(a: Dictionary) -> bool: return a["id"] == id)


func _button(named: String) -> Button:
	return _modal().find_child(named, true, false) as Button


# The option card with this name on it.
func _card(text: String) -> Button:
	for button: Button in _modal().get_node("%Choices").find_children("*", "Button", true, false):
		var words := button.get_node_or_null("Margin/Content/Words")
		if words != null and (words.get_child(0) as Label).text == text:
			return button
	return null


func _texts() -> String:
	var out := PackedStringArray()
	for label: Label in _modal().find_children("*", "Label", true, false):
		if label.visible:
			out.append(label.text)
	return "\n".join(out)


func _person(kind: String, closeness: int) -> Relationship:
	var person := LifeCharacter.new()
	person.first_name = "Alex"
	person.gender = "female"
	person.age = 30
	person.id = _state().take_person_id()
	return _state().add_relation(Relationship.create(person, kind, closeness, 0))


func _add_problem(id: String, stage: int) -> void:
	_state().health.add(id, _state().player.age, true)
	_state().health.ailments[-1]["stage"] = stage


# Without a country the usual laws count, which allow a casino.
func _legal_casino() -> void:
	_state().country = ""
	assert_true(Casino.is_open(_state()))


func test_the_page_makes_room_for_the_keyboard() -> void:
	assert_eq(KeyboardRoom.lift_for(900.0, 1480.0, 0.0), 0.0, "no keyboard")
	assert_eq(KeyboardRoom.lift_for(700.0, 1480.0, 700.0), 0.0, "already in view")
	assert_eq(KeyboardRoom.lift_for(900.0, 1480.0, 700.0), 120.0)
	assert_eq(KeyboardRoom.lift_for(1600.0, 1480.0, 700.0), 700.0, "never above the keyboard")
