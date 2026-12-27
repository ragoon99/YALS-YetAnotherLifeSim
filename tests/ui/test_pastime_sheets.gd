extends GutTest
## The sheets of parties, volunteering, odd jobs, quiet time, the time capsule and the fortune
## teller, and the events they lead to.

const MAIN := preload("res://ui/main.tscn")
const TEST_SAVE := "user://test_saves/pastime_sheets.json"
const TEST_PROFILE := "user://test_saves/pastime_sheets_profile.json"
const TEST_SETTINGS := "user://test_saves/pastime_sheets_settings.cfg"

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
	Settings.set_drugs(false)  # or a party may bring an offer instead of its moment
	GameManager.update_topics()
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
	GameManager.update_topics()


func test_a_house_party_goes_straight_to_its_moment() -> void:
	_friends(12)
	_life.activity_selected.emit("party")
	assert_string_contains(_texts(), "12 invited")
	assert_string_contains(_texts(), "The closer we are")
	_card("House party").pressed.emit()
	assert_true(Party.is_waiting(_state()))
	assert_true(_modal().visible, "the moment is open")
	assert_null(_modal().find_child("Banner", true, false))
	_life.modal_outside_pressed.emit()
	assert_true(Party.is_waiting(_state()), "closing it answers nothing")
	_life.answer_made.emit(0)
	(_choices()[-1] as Button).pressed.emit()
	assert_not_null(_modal().find_child("Faces", true, false))
	assert_string_contains(_texts(), "of 12 came")
	assert_string_contains(_texts(), "guests +5")
	assert_true(_state().leisure.party.is_empty())
	var hat_earned := "party" in GameManager.new_clothes
	_life.modal_outside_pressed.emit()
	await wait_process_frames(2)
	assert_eq(_modal().visible, hat_earned, "what the party earned comes after it")
	_life.modal_outside_pressed.emit()
	_life.activity_selected.emit("party")
	assert_string_contains(_texts(), "Done this year")


func test_a_party_left_waiting_keeps_to_itself() -> void:
	_friends(12)
	_life.activity_selected.emit("party")
	_card("House party").pressed.emit()
	var cost: int = _state().leisure.party["change"]["money"]
	assert_lt(cost, 0)
	_state().pending_events[0] = {"id": "party_cake", "target": 0}
	_life.modal_outside_pressed.emit()
	assert_false(_modal().visible, _texts())
	_life.activity_selected.emit("volunteer")
	_card("Soup kitchen").pressed.emit()
	assert_not_null(_modal().find_child("Banner", true, false), "the sheet stays open")
	_button("NotNow").pressed.emit()
	assert_false(_modal().visible, "the party doesn't pop up by itself")
	_state().player.money -= 5000  # spent on something else
	_life.answer_made.emit(0)
	(_choices()[-1] as Button).pressed.emit()
	assert_string_contains(_texts(), "Money −" + TextFormat.money(-cost))
	assert_false(_texts().contains(TextFormat.money(5000 - cost)))


func test_a_party_whose_moment_is_gone_is_over() -> void:
	_friends(12)
	GameManager.do_activity("party:home")
	_state().pending_events.clear()
	GameManager.do_activity("quiet:meditate")
	assert_true(_state().leisure.party.is_empty())


func test_dinner_shows_who_came_on_the_same_sheet() -> void:
	_friends(4)
	_life.activity_selected.emit("party")
	_card("Dinner at my place").pressed.emit()
	assert_not_null(_modal().find_child("Faces", true, false))
	assert_not_null(_modal().find_child("Banner", true, false))


func test_a_child_asks_mom() -> void:
	_state().player.age = 8
	_life.activity_selected.emit("party")
	assert_string_contains(_texts(), "Birthday party")
	assert_string_contains(_texts(), " decides")
	_card("Ask for cake and games").pressed.emit()
	assert_string_contains(_texts(), "Asked this year")
	assert_true(_state().pending_events.is_empty())


func test_volunteering_and_odd_jobs_count_down() -> void:
	_life.activity_selected.emit("volunteer")
	assert_string_contains(_texts(), "2 of 2 Saturdays left")
	_card("Soup kitchen").pressed.emit()
	assert_string_contains(_texts(), "1 of 2 Saturdays left")
	assert_string_contains(_texts(), "Family name +1")
	_card("Soup kitchen").pressed.emit()
	assert_true(_card("Soup kitchen").disabled)
	_button("NotNow").pressed.emit()
	assert_false(_modal().visible)
	_life.activity_selected.emit("oddjobs")
	(_choices()[0] as Button).pressed.emit()
	assert_string_contains(_texts(), "Done this year")


func test_a_card_with_pay_and_odds_shows_both() -> void:
	var card := OptionSheets.card(_state(), {"id": "odd:wardrobe", "label": "Build it",
			"picture": "wrench", "price": "$310", "chance": 48, "fact": "Logic"}, false)
	add_child_autofree(card)
	var words := card.find_children("*", "Label", true, false).map(
			func(l: Label) -> String: return l.text)
	assert_has(words, "$310")
	assert_has(words, "48%")
	assert_string_contains(card.accessibility_name, "$310")


func test_the_diary_asks_and_then_shows_its_pages() -> void:
	_state().leisure.diary = [{"age": 26, "mood": "fine", "line": ""}]
	_life.activity_selected.emit("quiet")
	_card("Write in my diary").pressed.emit()
	assert_string_contains(_texts(), "This year was…")
	assert_eq(_choices().size(), 4)
	_life.modal_outside_pressed.emit()
	assert_not_null(_card("Meditate"), "back one step")
	_card("Write in my diary").pressed.emit()
	_card("The best one yet.").pressed.emit()
	assert_not_null(_modal().find_child("DiaryPaper", true, false))
	assert_string_contains(_texts(), "2 pages so far.")
	assert_string_contains(_texts(), "At 26")
	_button("NotNow").pressed.emit()
	assert_false(_modal().visible)
	_life.activity_selected.emit("quiet")
	assert_true(_card("Write in my diary").disabled)


func test_many_pages_scroll_with_the_way_out_in_reach() -> void:
	Settings.reduce_motion = true  # the sheet doesn't slide in
	for i in 40:
		_state().leisure.diary.append({"age": 14 + i, "mood": "lot", "line":
				"I got a job as a Popcorn Supervisor. My mother has told everyone, twice."})
	var pages := _state().leisure.diary.duplicate(true)
	_life.activity_selected.emit("quiet")
	_card("Write in my diary").pressed.emit()
	_card("The best one yet.").pressed.emit()
	await wait_process_frames(6)
	_fits(_button("NotNow"))
	_button("NotNow").pressed.emit()
	_state().dynasty.parent_diary = {"name": "Grace", "gender": "female", "pages": pages}
	Pastimes.queue(_state(), "diary")
	_main.call("_open_scene")
	_modal().choice_selected.emit(0)
	await wait_process_frames(6)
	var ok := _modal().get_node("%Footer").get_child(0) as Button
	_fits(ok)
	assert_true(_modal().is_result())
	ok.pressed.emit()
	assert_false(_modal().visible)
	Settings.reduce_motion = false


func _fits(way_out: Button) -> void:
	var screen := _modal().get_viewport_rect()
	assert_true(screen.encloses((_modal().get_node("%Panel") as Control).get_global_rect()
			.grow(-1.0)), "the sheet")
	assert_true(screen.encloses(way_out.get_global_rect()), "the way out")
	assert_gt((_modal().get_node("%ChoicesScroll") as ScrollContainer).get_v_scroll_bar().max_value,
			(_modal().get_node("%ChoicesScroll") as ScrollContainer).size.y, "the rest scrolls")


func test_three_things_go_into_the_capsule() -> void:
	_friends(1)
	_life.activity_selected.emit("capsule")
	assert_true(_button("MainButton").disabled)
	for id: String in ["letter", "photo", "drawing"]:
		_button("Tile_" + id).pressed.emit()
	assert_true(_button("Tile_money").disabled, "it's full")
	assert_string_contains(_texts(), "3 of 3")
	_button("Tile_photo").pressed.emit()
	assert_false(_button("Tile_money").disabled)
	_button("Tile_money").pressed.emit()
	((_modal().find_child("Years", true, false) as Control).get_child(0) as Button).pressed.emit()
	_button("MainButton").pressed.emit()
	assert_eq(TimeCapsule.years_left(_state()), 10)
	assert_eq((_state().leisure.capsule["things"] as Array).size(), 3)
	assert_string_contains(_texts(), "10 years to go")
	_card("Dig it up now").pressed.emit()
	assert_true(_state().leisure.capsule.is_empty())
	assert_not_null(_button("Tile_letter"))


func test_the_capsule_opens_as_an_event() -> void:
	_friends(1)
	_state().leisure.capsule = {"year": _state().year - 10, "age": 20, "open": _state().year,
			"things": [{"id": "letter", "n": 0}, {"id": "photo", "person": 1, "name": "Me"},
			{"id": "drawing", "n": 1}]}
	Pastimes.queue(_state(), "capsule")
	_main.call("_next_step")
	assert_string_contains(_life_texts(), "It's time to dig.")
	_life.answer_made.emit(0)
	assert_string_contains(_texts(), "Photo of me")
	_button("MainButton").pressed.emit()
	assert_not_null(_modal().find_child("Banner", true, false))
	assert_true(_state().leisure.capsule.is_empty())


func test_the_fortune_teller_turns_over_one_card() -> void:
	_life.activity_selected.emit("fortune")
	_card("Money").pressed.emit()
	assert_not_null(_button("Card2"))
	assert_eq(_state().player.money, 100000, "looking is free")
	_button("BackButton").pressed.emit()
	assert_not_null(_card("Love"), "back one step")
	_card("Money").pressed.emit()
	_button("Card1").pressed.emit()
	assert_eq(_state().player.money, 100000 - Fortune.price(_state()))
	assert_not_null(_modal().find_child("Fortune", true, false))
	assert_string_contains(_texts(), "Within three years")
	_button("NotNow").pressed.emit()
	assert_false(_modal().visible)
	_life.activity_selected.emit("fortune")
	assert_true(_card("Love").disabled)


func test_every_event_opens_and_every_answer_shows_what_came_of_it() -> void:
	var events := GameManager.session.events.events.filter(func(ev: Dictionary) -> bool:
		var id := String(ev["id"])
		return id.begins_with("fortune_") or id in Party.moment_ids() or id in ["shelter_dog",
				"volunteer_thanks"])
	assert_gt(events.size(), 20)
	var friend := _friends(1)[0]
	for ev: Dictionary in events:
		for i in (ev["choices"] as Array).size():
			_state().player.alive = true
			_state().job = GameManager.session.careers.hire(_state(),
					GameManager.session.careers.get_career("fry_cook"))
			_state().leisure.pets.clear()
			_state().pending_events.assign([{"id": ev["id"], "target": friend.person.id}])
			_main.call("_next_step")
			_life.answer_made.emit(0)
			(_choices()[i] as Button).pressed.emit()
			assert_not_null(_modal().find_child("Banner", true, false), "%s %d" % [ev["id"], i])
			assert_false(_texts().contains("{"), "%s %d: %s" % [ev["id"], i, _texts()])
			_life.modal_outside_pressed.emit()


func test_an_event_comes_to_the_tab_i_am_on() -> void:
	_life.show_tab(4, false)
	_state().leisure.helped["soup"] = 4
	_state().pending_events.assign([{"id": "fortune_moon", "target": 0}])  # an older one waits
	_life.activity_selected.emit("volunteer")
	_card("Soup kitchen").pressed.emit()
	assert_not_null(_modal().find_child("Banner", true, false))
	assert_null(_card("Animal shelter"), "how it went, and nothing else")
	_button("MainButton").pressed.emit()
	assert_eq(_life.current_tab(), 4)
	for text: String in ["From volunteering", "There's a certificate", "Frame it anyway",
			"Family name +3"]:
		assert_string_contains(_texts(), text)
	_life.modal_outside_pressed.emit()
	assert_false(_modal().visible)
	assert_eq(_life.current_tab(), 4, "I stay here")
	assert_eq(_state().pending_events.size(), 2, "both wait on Life")
	assert_string_contains(_life_texts(), "The town says thank you")
	_state().pending_events.push_back(_state().pending_events.pop_front())
	_main.call("_open_here", "volunteer", Callable())
	_modal().choice_selected.emit(0)
	assert_true(_life.is_showing_result())
	assert_string_contains(_texts(), "who never spilled")
	assert_eq(_state().pending_events[0]["id"], "fortune_moon", "the other one still waits")
	_life.result_closed.emit()
	assert_string_contains(_texts(), "1 of 2 Saturdays left")
	assert_not_null(_card("Animal shelter"), "back where I was")
	assert_eq(_life.current_tab(), 4)


func test_what_an_odd_job_leads_to_opens_here_too() -> void:
	_state().player.age = 20
	_state().education.stage = ""
	_state().job = null
	_life.show_tab(4, false)
	_life.activity_selected.emit("oddjobs")
	Pastimes.queue(_state(), "job:warehouse_worker")
	_life.modal_outside_pressed.emit()
	assert_string_contains(_texts(), "From my odd jobs")
	_modal().choice_selected.emit(0)
	assert_eq(_state().job.career_id, "warehouse_worker")
	assert_eq(_life.current_tab(), 4)


func test_an_event_after_any_choice_opens_here() -> void:
	_life.show_tab(4, false)
	_life.activity_selected.emit("meet")
	_modal().choice_selected.emit(0)
	_state().pending_events.append({"id": "shelter_dog", "target": 0})
	_life.result_closed.emit()
	assert_string_contains(_texts(), "The dog is sitting on my foot")
	assert_eq(_life.current_tab(), 4)
	_modal().choice_selected.emit(2)
	_life.result_closed.emit()
	assert_not_null(_modal().find_child("SheetTitle", true, false), "back to meeting people")
	assert_string_contains(_texts(), "Strike up a conversation")


func _friends(count: int) -> Array[Relationship]:
	var state := _state()
	state.relations.clear()
	var out: Array[Relationship] = []
	for i in count:
		var r := state.add_relation(Relationship.create(GameManager.session.people.make(state,
				"male", state.player.age), "friend", 95, 0))
		r.life_seeded = true
		out.append(r)
	return out


func _choices() -> Array:
	return (_modal().get_node("%Choices") as Control).get_children().filter(
			func(c: Node) -> bool: return c is Button)


func _life_texts() -> String:
	return "\n".join(_life.find_children("*", "Label", true, false).map(
			func(l: Label) -> String: return l.text))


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
