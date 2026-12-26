extends GutTest
## The option sheets: a picture for every option, prices and odds, the scene on top, and that a
## card does what it says.

const MAIN := preload("res://ui/main.tscn")
const TEST_SAVE := "user://test_saves/option_sheets.json"
const TEST_PROFILE := "user://test_saves/option_sheets_profile.json"
const TEST_SETTINGS := "user://test_saves/option_sheets_settings.cfg"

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
	_main = add_child_autofree(MAIN.instantiate())
	(_main.get_child(0).get_node("%NewLifeButton") as Button).pressed.emit()
	_life = _main.get_child(0) as LifeScreen
	_state().pending_events.clear()
	_state().player.age = 30
	_state().player.money = 1000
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


func test_every_option_has_its_own_picture() -> void:
	var state := _state()
	var ids: Array[String] = ["adopt", "meet", "date_male", "minigame:date:male",
			"minigame:heist:heist", "minigame:escape:yard", "health:checkup", "health:gym",
			"health:run", "health:diet", "health:treat:flu:rest", "pets:play:1", "pets:vet:1",
			"pets:rehome:1", "pets:adopt", "social:sponsors", "social:delete", "city:dodoma",
			"quit", "retire", "drop_out", "skip_class", "cheat", "run_president", "leave_club",
			"stop_renting", "borrow:0", "paydebt:car:all", "invest:index_fund:100",
			"withdraw:index_fund:all", "mod:0:spoiler"]
	for action: String in ["behave", "workout", "study", "join_gang", "leave_gang", "parole",
			"escape", "appeal"]:
		ids.append("prison:" + action)
	for care: String in Slots.CARE:
		ids.append("care:" + care)
	for kind: String in Clinic.SURGERY:
		ids.append("health:surgery:" + kind)
	for crime in state.crimes.defs:
		ids.append("crime:" + String(crime["id"]))
	for kind in state.pet_data.kinds:
		ids.append("pets:buy:" + String(kind["id"]))
	for platform in state.social_data.platforms:
		ids.append("social:join:" + String(platform["id"]))
	for style in state.social_data.styles:
		ids.append("social:post:glimpse:" + String(style["id"]))
	for club in state.school_data.clubs:
		ids.append("club:" + String(club["id"]))
	for hobby in state.hobby_data.defs:
		for action: String in ["start", "practice", "compete"]:
			ids.append("hobby:%s:%s" % [action, hobby["id"]])
	for home in state.assets.homes:
		ids.append("rent:" + String(home["id"]))
	for trip in state.assets.vacations:
		ids.append("vac:" + String(trip["id"]))
	for id in ids:
		var picture := OptionSheets.picture_of(id)
		assert_ne(picture, Icons.ART_FALLBACK, id)
		assert_true(ResourceLoader.exists(Icons.ART_DIR % picture), "%s: %s" % [id, picture])


func test_every_scene_can_be_drawn() -> void:
	for source: String in OptionSheets.SCENES:
		assert_true(OptionScene.has_scene(OptionSheets.SCENES[source]), source)
	var used: Array = OptionSheets.SCENES.values()
	for event in GameManager.session.events.events:
		if event.has("scene"):
			assert_true(OptionScene.has_scene(event["scene"]), String(event["id"]))
			used.append(event["scene"])
	for scene: String in OptionScene.names():
		assert_has(used, scene)
		var picture := OptionScene.new(scene, LifeLook.room(_state()), Vector2(20, 10))
		add_child_autofree(picture)
		picture.size.x = 310.0
		await wait_process_frames(1)
		assert_almost_eq(picture.custom_minimum_size.y, 100.0, 1.0)


func test_crimes_show_their_odds_and_my_heat() -> void:
	_state().legal.heat = 12
	_life.activity_selected.emit("crime")
	assert_string_contains(_texts(), "Heat 12")
	assert_eq(_buttons().size(), GameManager.session.activity_options("crime").size())
	assert_eq(OptionSheets.odds_hint(60), {"text": "60% · Good odds", "mood": "good"})
	assert_eq(OptionSheets.odds_hint(59)["mood"], "risky")
	assert_eq(OptionSheets.odds_hint(24), {"text": "24% · Bad idea", "mood": "bad"})


func test_what_i_cannot_afford_is_faded_but_says_so() -> void:
	_state().player.money = 0
	_life.activity_selected.emit("pets")
	var options := GameManager.session.activity_options("pets")
	var buttons := _buttons()
	for i in options.size():
		assert_gt(int(options[i]["cost"]), 0)
		assert_string_contains((buttons[i] as Button).accessibility_name, "I can't afford it")
	(buttons[1] as Button).pressed.emit()
	assert_true(_state().leisure.pets.is_empty())
	assert_true(_modal().is_result(), "the shop tells me")


func test_my_pets_have_their_own_groups() -> void:
	_state().pet_data.give(_state(), "dog", 4)
	var pet: Dictionary = _state().leisure.pets[0]
	pet["health"] = 50
	_life.activity_selected.emit("pets")
	assert_string_contains(_texts(), "%s the dog" % pet["name"])
	assert_string_contains(_texts(), "Get another pet")
	var bond := int(pet["bond"])
	(_buttons()[0] as Button).pressed.emit()  # Play, under the first heading
	assert_gt(int(pet["bond"]), bond)


func test_a_card_does_what_it_says() -> void:
	_life.activity_selected.emit("fitness")
	var health := _state().player.get_stat("health")
	assert_string_contains((_buttons()[1] as Button).accessibility_name, "Go running, Health +1")
	(_buttons()[1] as Button).pressed.emit()
	assert_has(_state().health.used_this_year, "run")
	assert_eq(_state().player.get_stat("health"), mini(health + 1, 100))


func test_hobbies_practice_the_one_i_tap() -> void:
	_own_hobbies({"guitar": 34.0, "painting": 80.0})
	_life.activity_selected.emit("hobbies")
	assert_string_contains(_texts(), "2 of 2 practices left")
	var rows := _modal().find_children("Hobby_*", "Button", true, false)
	assert_eq(rows.map(func(b: Node) -> String: return String(b.name)),
			["Hobby_painting", "Hobby_guitar"], "best first")
	assert_string_contains(_texts(), "Beginner · 34")
	(rows[1] as Button).pressed.emit()
	assert_string_contains(_texts(), "Beginner · skill 34 · trains creativity and perception")
	assert_string_contains(_texts(), "From skill 70. 36 to go")
	var buttons := _buttons()
	assert_true((buttons[1] as Button).disabled, "a gig needs skill 50")
	assert_string_contains((buttons[1] as Button).accessibility_name, "From skill 50")
	assert_true((buttons[2] as Button).disabled, "no job yet")
	_press("BackButton")
	_press("Hobby_painting")
	buttons = _buttons()
	assert_string_contains((buttons[1] as Button).accessibility_name, "30% · Risky")
	(buttons[0] as Button).pressed.emit()
	var skills := _state().leisure.hobbies
	assert_gt(float(skills["painting"]), 80.0)
	assert_eq(float(skills["guitar"]), 34.0)
	assert_true(_modal().visible, "the sheet stays open")
	assert_string_contains(_texts(), "1 of 2 practices left")
	buttons = _buttons()
	assert_true((buttons[0] as Button).disabled, "once a year")
	(buttons[1] as Button).pressed.emit()
	buttons = _buttons()
	assert_true((buttons[1] as Button).disabled, "one competition a year")
	assert_string_contains((buttons[1] as Button).accessibility_name, "Done this year")
	_press("BackButton")
	_press("Hobby_guitar")
	(_buttons()[0] as Button).pressed.emit()
	assert_string_contains(_texts(), "No practices left")


func test_new_hobbies_wait_behind_one_row() -> void:
	_state().player.money = 9000
	_own_hobbies({"guitar": 34.0})
	_life.activity_selected.emit("hobbies")
	assert_string_contains(_texts(), "Try something new")
	assert_false(_texts().contains("Take piano lessons"))
	_press("NewHobby")
	assert_string_contains(_texts(), "Take piano lessons")
	(_buttons()[0] as Button).pressed.emit()
	assert_eq(_state().leisure.hobbies.size(), 2)
	assert_not_null(_modal().find_child("GoPro", true, false), "on its own sheet")
	assert_not_null(_modal().find_child("Banner", true, false))
	_modal().find_child("NotNow", true, false).emit_signal("pressed")
	assert_false(_modal().visible)


func test_going_pro_asks_first() -> void:
	_state().player.age = 30
	_state().education.stage = ""
	_own_hobbies({"guitar": 100.0})
	_state().job = GameManager.session.careers.hire(_state(),
			GameManager.session.careers.get_career("fry_cook"))
	_life.activity_selected.emit("hobbies")
	_press("Hobby_guitar")
	_press("GoPro")
	for text: String in ["Go pro as a musician", "Session Musician", "Fry Cook", "I keep my job"]:
		assert_string_contains(_texts(), text)
	var buttons := _modal().find_children("*", "Button", true, false).filter(func(b: Node) -> bool:
		return (b as Button).text in ["Not yet", "Try out"])
	(buttons[0] as Button).pressed.emit()
	assert_eq(_state().job.career_id, "fry_cook")
	assert_true(_state().applications.is_empty(), "nothing happened")
	_press("GoPro")
	_modal().choice_selected.emit(1)
	assert_true("job:musician" in _state().applications)
	assert_true(_life.is_showing_result())
	_life.result_closed.emit()
	assert_not_null(_modal().find_child("GoPro", true, false), "back on the guitar")
	assert_true((_modal().find_child("GoPro", true, false) as Button).disabled)


func test_a_hobby_i_cannot_afford_costs_nothing() -> void:
	_state().player.money = 0
	_life.activity_selected.emit("hobbies")
	var guitar := _buttons()[0] as Button
	assert_string_contains(guitar.accessibility_name, "Learn the guitar")
	assert_string_contains(guitar.accessibility_name, "I can't afford it")
	guitar.pressed.emit()
	assert_true(_state().leisure.hobbies.is_empty())
	assert_eq(_state().player.money, 0)
	assert_string_contains(_texts(), "I can't afford the gear")


func test_hobby_cards_stay_in_pairs_after_a_tap() -> void:
	_own_hobbies({"guitar": 60.0})
	_life.activity_selected.emit("hobbies")
	_press("Hobby_guitar")
	await wait_process_frames(3)
	var before := _places(2)
	(_buttons()[0] as Button).pressed.emit()
	await wait_process_frames(3)
	assert_eq(_places(2), before)


func test_not_now_closes_without_doing_anything() -> void:
	var lines := _state().life_log.size()
	_life.activity_selected.emit("fitness")
	(_modal().find_child("NotNow", true, false) as Button).pressed.emit()
	assert_false(_modal().visible)
	assert_eq(_state().life_log.size(), lines)
	assert_true(_state().health.used_this_year.is_empty())


func test_the_scene_leaves_with_its_sheet() -> void:
	_life.activity_selected.emit("crime")
	await wait_process_frames(3)
	assert_not_null(_modal().find_child("OptionScene", true, false))
	_modal().show_event("Hm.", ["OK"] as Array[String])
	assert_null(_modal().find_child("OptionScene", true, false))
	assert_true((_modal().get_node("%Handle") as Control).visible)


func test_a_long_list_fills_up_while_it_is_open() -> void:
	var options: Array[Dictionary] = []
	for i in 60:
		options.append({"id": "visa:fr", "label": "Place %d" % i, "name": "Place %d" % i})
	var picked: Array[int] = []
	_modal().choice_selected.connect(func(index: int) -> void: picked.append(index))
	var show := func() -> void:
		_modal().show_sheet(OptionSheets.build(_state(), "emigrate", "Move abroad", "", "", options,
				LifeLook.room(_state())))
	show.call()
	assert_eq(_buttons().size(), OptionSheets.FIRST_CARDS)
	await wait_process_frames(20)
	assert_eq(_buttons().size(), 60)
	assert_string_contains((_buttons()[59] as Button).accessibility_name, "Place 59")
	(_buttons()[59] as Button).pressed.emit()
	(_modal().find_child("NotNow", true, false) as Button).pressed.emit()
	assert_eq(picked, [59, 60] as Array[int], "each does what it says")
	show.call()
	await wait_process_frames(3)
	_modal().show_event("Something else", ["OK"] as Array[String])
	await wait_process_frames(10)
	assert_eq(_buttons().size(), 1, "the old list stops growing")


func test_in_order_keeps_headings_and_whole_rows_in_place() -> void:
	var grid := ChoiceGrid.new()
	grid.paired = true
	grid.in_order = true
	add_child_autofree(grid)
	grid.size = Vector2(800, 900)
	var parts: Array[Control] = [Label.new(), Button.new(), Button.new(), Button.new(),
			Button.new(), Button.new()]
	parts[3].set_meta(ChoiceGrid.WHOLE_ROW, true)
	for part in parts:
		part.custom_minimum_size.y = 50
		grid.add_child(part)
	await wait_process_frames(2)
	assert_eq(parts[1].position.y, parts[2].position.y, "a pair")
	assert_gt(parts[1].position.y, parts[0].position.y)
	assert_gt(parts[3].position.y, parts[2].position.y)
	assert_eq(parts[3].size.x, 800.0)
	assert_gt(parts[4].position.y, parts[3].position.y)
	assert_eq(parts[4].position.y, parts[5].position.y)


func _press(node_name: String) -> void:
	(_modal().find_child(node_name, true, false) as Button).pressed.emit()


func _own_hobbies(skills: Dictionary) -> void:
	for id: String in skills:
		_state().leisure.hobbies[id] = skills[id]
		_state().leisure.last_practice[id] = _state().player.age


# Left edge and width of the first cards.
func _places(count: int) -> Array[Vector2]:
	var out: Array[Vector2] = []
	for button: Button in _buttons().slice(0, count):
		out.append(Vector2(button.position.x, button.size.x))
	return out


func _state() -> GameState:
	return GameManager.session.state


func _modal() -> EventModal:
	return _life.get_node("%EventModal") as EventModal


func _buttons() -> Array[Node]:
	return _modal().get_node("%Choices").find_children("*", "Button", false, false)


func _texts() -> String:
	var out := PackedStringArray()
	for label: Label in _modal().find_children("*", "Label", true, false):
		if not label.is_queued_for_deletion():
			out.append(label.text)
	return "\n".join(out)
