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


func test_i_wear_prison_clothes_on_a_sheet_in_prison() -> void:
	var mine := OptionScene.clothes(LifeLook.room(_state()))
	_state().legal.imprison(3)
	_main.call("_refresh")
	var theirs := OptionScene.clothes(LifeLook.room(_state()))
	assert_ne(theirs["coat"], mine["coat"])
	assert_eq(theirs["size"], mine["size"])
	_life.activity_selected.emit("prison:workout")
	assert_not_null(_modal().find_child("OptionScene", true, false))


func test_every_option_has_its_own_picture() -> void:
	var state := _state()
	var ids: Array[String] = ["adopt", "meet", "date_male", "minigame:date:male",
			"minigame:heist:heist", "minigame:escape:yard", "health:checkup", "health:gym",
			"health:run", "health:diet", "health:treat:flu:rest",
			"pets:adopt", "social:sponsors", "social:delete", "city:dodoma",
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
	for club in state.school_data.clubs:
		ids.append("club:" + String(club["id"]))
	for hobby in state.hobby_data.defs:
		for action: String in ["start", "contest"]:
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
	_life.pet_selected.emit(PetDesk.NEW, 0)
	var options := _state().pet_data.new_options(_state())
	var buttons := _buttons()
	for i in options.size():
		assert_gt(int(options[i]["cost"]), 0)
		assert_string_contains((buttons[i] as Button).accessibility_name, "I can't afford it")
	(buttons[1] as Button).pressed.emit()
	assert_true(_state().leisure.pets.is_empty())
	assert_not_null(_modal().find_child("Banner", true, false), "the shop tells me")


func test_a_card_does_what_it_says() -> void:
	_life.activity_selected.emit("fitness")
	var health := _state().player.get_stat("health")
	assert_string_contains((_buttons()[1] as Button).accessibility_name, "Go running, Health +1")
	(_buttons()[1] as Button).pressed.emit()
	assert_has(_state().health.used_this_year, "run")
	assert_eq(_state().player.get_stat("health"), mini(health + 1, 100))


func test_my_hobbies() -> void:
	_own_hobbies({"guitar": 60.0, "painting": 80.0, "chess": 20.0})
	_life.activity_selected.emit("hobbies")
	var rows := _modal().find_children("Hobby_*", "Button", true, false)
	assert_eq(rows.map(func(b: Node) -> String: return String(b.name)),
			["Hobby_painting", "Hobby_guitar", "Hobby_chess"], "best first, then the one on a break")
	for text: String in ["On the go", "On a break", "Expert", "Skilled", "Beginner"]:
		assert_string_contains(_texts(), text)
	assert_false(_texts().contains("80"), "no numbers")
	_press("Hobby_guitar")
	_press("Work")
	_press("Choice_band")
	assert_eq(_state().leisure.works["guitar"]["id"], "band")
	assert_string_contains(_texts(), "Done in 2 years")
	_press("BackButton")
	assert_string_contains(_texts(), "Start a band · done in 2 years")
	_press("Hobby_guitar")
	_press("Work")
	_press("Choice_none")
	assert_true(_state().leisure.works.is_empty())
	_press("Rest")
	assert_eq(_state().leisure.on_the_go, ["painting"] as Array[String])


func test_a_song_for_somebody_i_choose() -> void:
	_own_hobbies({"guitar": 60.0})
	_life.activity_selected.emit("hobbies")
	_press("Hobby_guitar")
	_press("Work")
	_press("Choice_song")
	assert_string_contains(_texts(), "A song for whom?")
	var mom := _state().living(["mother"])[0]
	_press("Person_%d" % mom.person.id)
	assert_string_contains(_texts(), "A song for Mom")
	_press("BackButton")
	_press("Done")
	assert_false(_modal().visible)
	assert_eq(_state().pending_events[0]["pastime"], "hobby_half:guitar", "its card is up")


func test_a_contest_shows_its_card() -> void:
	_own_hobbies({"guitar": 60.0})
	_life.activity_selected.emit("hobbies")
	_press("Hobby_guitar")
	_press("Work")
	_press("Contest")
	assert_false(_modal().visible)
	assert_eq(_state().pending_events[0]["pastime"], "hobby_contest:guitar")


func test_on_the_activities_page_the_card_comes_there() -> void:
	_own_hobbies({"guitar": 60.0})
	_life.show_tab(4, false)
	_life.activity_selected.emit("hobbies")
	_press("Hobby_guitar")
	_press("Work")
	_press("Contest")
	assert_true(_modal().visible)
	assert_not_null(_modal().find_child("EventHere", true, false))
	assert_string_contains(_texts(), "My first gig.")
	_modal().choice_selected.emit(2)
	assert_string_contains(_texts(), "I gave Marek ten more minutes.")
	_modal().dismissed.emit()
	assert_string_contains(_texts(), "On the go", "back on my hobbies")


func test_a_third_hobby_needs_room() -> void:
	_state().player.money = 9000
	_own_hobbies({"guitar": 34.0, "chess": 20.0})
	_life.activity_selected.emit("hobbies")
	_press("NewHobby")
	assert_string_contains(_texts(), "First: a song with both hands")
	_press("New_piano")
	assert_string_contains(_texts(), "Which one takes a break?")
	assert_false(_state().leisure.hobbies.has("piano"))
	_press("Swap_chess")
	assert_eq(_state().leisure.on_the_go, ["guitar", "piano"] as Array[String])
	assert_not_null(_modal().find_child("GoPro", true, false), "on its own sheet")
	assert_string_contains(_texts(), "I took up piano.")


func test_what_i_made_can_be_given_or_sold() -> void:
	_own_hobbies({"painting": 60.0})
	for id: int in [1, 2]:
		_state().leisure.made.append({"id": id, "hobby": "painting", "icon": "picture", "name": "Cat %d" % id,
				"note": "Looks away", "age": 29, "price": 500, "state": "", "of": ""})
	_life.activity_selected.emit("hobbies")
	_press("Made")
	_press("Thing_1")
	_press("Do_sell")
	assert_eq(_state().leisure.made[0]["state"], "sold")
	assert_string_contains(_texts(), "I sold it: Cat 1")
	assert_true((_modal().find_child("Thing_1", true, false) as Button).focus_mode == Control.FOCUS_NONE)
	_press("Thing_2")
	_press("Do_give")
	_press("Person_%d" % _state().living(["mother"])[0].person.id)
	assert_eq(_state().leisure.made[1]["state"], "given")
	assert_string_contains(_texts(), "I gave Mom something: Cat 2.")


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
	var row := _modal().find_child("GoPro", true, false) as Button
	assert_not_null(row, "back on the guitar")
	assert_eq(row.focus_mode, Control.FOCUS_NONE, "once a year")


func test_a_hobby_i_cannot_afford_costs_nothing() -> void:
	_state().player.money = 0
	_life.activity_selected.emit("hobbies")
	_press("New_guitar")
	assert_true(_state().leisure.hobbies.is_empty())
	assert_eq(_state().player.money, 0)
	assert_string_contains(_texts(), "I can't afford the gear")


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
		_state().leisure.take_up(id, skills[id], _state().player.age)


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
