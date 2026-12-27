extends GutTest
## Big moments on their card: answers that open another page, and the way on from there.

const MAIN := preload("res://ui/main.tscn")
const TEST_SAVE := "user://test_saves/moments_ui.json"
const TEST_PROFILE := "user://test_saves/moments_ui_profile.json"
const TEST_SETTINGS := "user://test_saves/moments_ui_settings.cfg"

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
	_state.pending_events.clear()
	_state.player.age = 30
	_state.player.money = 400000
	_main.call("_refresh")
	_main.call("_next_step")
	_life.show_tab(0, false)


func after_each() -> void:
	await wait_process_frames(2)


func after_all() -> void:
	GameManager.save_path = GameManager.DEFAULT_SAVE_PATH
	ProfileManager.profile_path = ProfileManager.DEFAULT_PROFILE_PATH
	ProfileManager.load_profile()
	Settings.path = Settings.DEFAULT_PATH
	Settings.load_settings()
	TextFormat.currency_symbol = "$"


func test_a_doctor_i_cannot_pay_never_holds_me_up() -> void:
	_state.player.money = 0
	_state.year = 2030
	var ailments := GameManager.session.ailments
	ailments.contract(_state, "pneumonia")
	_state.pending_events.assign(BigMoments.offer(_state)["ask"] as Array)
	_main.call("_start_year")
	_main.call("_next_step")
	var answers: Array = _state.pending_events[0]["answers"]
	var card := _life.get_node("%EventCard") as EventCard
	for i in answers.size():
		var answer: Dictionary = _state.moment_data.answers_of("ill")[int(answers[i])]
		if answer.get("opens", "") == "doctor":
			card.choices()[i].pressed.emit()
			break
	assert_true(_life.is_modal_open(), "the doctor")
	for i in 3:  # too expensive, however often I ask
		var modal := _life.get_node("%EventModal") as EventModal
		modal.choice_selected.emit(0)
		assert_true(_life.is_showing_result())
		_life.result_closed.emit()
	assert_true(_life.is_modal_open(), "the sheet stays open")
	_life.modal_outside_pressed.emit()
	assert_false(_life.is_modal_open())
	assert_false(_life.needs_answer())
	var age := _state.player.age
	(_life.get_node("%AgeUpButton") as Button).pressed.emit()
	assert_gt(_state.player.age, age, "life goes on")
