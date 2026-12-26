extends GutTest
## The Work page's people and ways to work, their sheets, raises, races and job offers, driven
## through the real scenes.

const MAIN := preload("res://ui/main.tscn")
const TEST_SAVE := "user://test_saves/work_ui.json"
const TEST_PROFILE := "user://test_saves/work_ui_profile.json"
const TEST_SETTINGS := "user://test_saves/work_ui_settings.cfg"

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
	var state := _state()
	state.pending_events.clear()
	state.player.age = 30
	state.education.stage = ""
	state.job = GameManager.session.careers.hire(state,
			GameManager.session.careers.get_career("accountant"))
	state.job.started_age = 26
	Crew.sync(state, GameManager.session.people)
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


func test_work_page_shows_crew_and_styles() -> void:
	_life.show_tab(2, false)
	var page := _life.get_node("%WorkPage") as WorkPage
	assert_true((page.get_node("%Workplace") as Control).visible)
	assert_false((page.get_node("%Room") as Control).visible)
	var crew := page.get_node("%Crew")
	assert_eq(crew.find_children("*", "Button", true, false).size(), 1 + Crew.COWORKERS)
	assert_string_contains(_texts(crew), "Boss")
	var styles := page.get_node("%Style").find_children("*", "Button", true, false)
	assert_eq(styles.map(func(b: Node) -> String: return (b as Button).text),
			["Coast", "Steady", "All in", "Politics"])
	(styles[2] as Button).pressed.emit()
	assert_eq(_state().job.style, Job.ALL_IN)
	assert_string_contains(_texts(page.get_node("%Style")), "Fine for two years")


func test_coworker_sheet_one_thing_a_year() -> void:
	var r := Crew.coworkers(_state())[0]
	_life.person_selected.emit(r.person.id)
	assert_string_contains(_texts(_modal()), "One thing with %s this year" % r.person.first_name)
	assert_not_null(_modal().find_child("PersonStats", true, false), "their stats show too")
	var labels := _modal_buttons().map(func(b: Node) -> String: return _label_of(b))
	assert_has(labels, "Grab lunch")
	(_modal_buttons()[labels.find("Grab lunch")] as Button).pressed.emit()
	assert_true(_modal().is_result())
	(_modal_buttons()[0] as Button).pressed.emit()  # Continue: back to their sheet
	assert_true(_modal().visible)
	assert_string_contains(_texts(_modal()), "That's it with %s" % r.person.first_name)
	assert_string_contains(_texts(_modal()), "%s remembers" % r.person.first_name)
	assert_eq(_modal_buttons().size(), 0)


func test_raise_sheet_and_answer() -> void:
	_state().player.age = 30
	_state().job.started_age = 20
	var boss := Crew.boss(_state())
	_life.person_selected.emit(boss.person.id)
	var labels := _modal_buttons().map(func(b: Node) -> String: return _label_of(b))
	assert_eq(labels[0], "Ask for a raise")
	(_modal_buttons()[0] as Button).pressed.emit()
	assert_string_contains(_texts(_modal()), "My chances")
	assert_eq(_modal_buttons().size(), 3)
	(_modal_buttons()[2] as Button).pressed.emit()  # Not this year
	assert_string_contains(_texts(_modal()), "One thing with")
	(_modal_buttons()[0] as Button).pressed.emit()
	(_modal_buttons()[0] as Button).pressed.emit()  # Show my results
	assert_true(_modal().is_result())
	assert_string_contains(_texts(_modal()), boss.person.first_name)
	assert_eq(_state().job.asked_age, 30)


func test_race_from_the_card() -> void:
	var rival := Crew.coworkers(_state())[0]
	_state().job.contender = rival.person.id
	Advancement.start_race(_state())
	_main.call("_next_step")
	assert_true(_life.needs_answer())
	_card().choices()[0].pressed.emit()
	var race := _main.get_child(-1) as RaceScreen
	assert_not_null(race, "the race opens over the page")
	assert_string_contains(_texts(race), rival.person.first_name)
	(race.find_child("CloseButton", true, false) as Button).pressed.emit()
	await wait_process_frames(1)
	assert_false(_main.get_child(-1) is RaceScreen)
	assert_true(_life.needs_answer(), "still to decide")
	_card().choices()[0].pressed.emit()
	(_main.get_child(-1) as RaceScreen).moves()[2].pressed.emit()  # Step aside
	assert_eq(Crew.boss(_state()), rival)
	assert_true(_modal().is_result())
	assert_string_contains(_texts(_modal()), "got the chair")


func test_offer_used_for_a_raise() -> void:
	_state().job.performance = 90
	for i in 500:
		if not _state().job.offer.is_empty():
			break
		_state().job.offer_age = Job.NEVER
		Advancement.maybe_offer(_state(), GameManager.session.people)
	_state().pending_events.append({"id": Advancement.OFFER_EVENT, "target": 0})
	_main.call("_next_step")
	_card().choices()[0].pressed.emit()
	assert_string_contains(_texts(_modal()), "wants me")
	(_modal_buttons()[1] as Button).pressed.emit()
	assert_true(_state().job.leverage)
	assert_string_contains(_texts(_modal()), "My chances", "straight to the raise talk")


func _state() -> GameState:
	return GameManager.session.state


func _modal() -> EventModal:
	return _life.get_node("%EventModal") as EventModal


func _modal_buttons() -> Array[Node]:
	return _modal().get_node("%Choices").find_children("*", "Button", false, false)


func _card() -> EventCard:
	return _life.get_node("%EventCard") as EventCard


func _label_of(node: Node) -> String:
	var button := node as Button
	return button.accessibility_name if button.text.is_empty() else button.text


func _texts(node: Node) -> String:
	var out := PackedStringArray()
	for label: Label in node.find_children("*", "Label", true, false):
		out.append(label.text)
	return "\n".join(out)
