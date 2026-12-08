extends GutTest
## Drives the real scenes by pressing buttons, from the main menu to the obituary.

const MAIN := preload("res://ui/main.tscn")
const OBITUARY := preload("res://ui/obituary.tscn")
const TEST_SAVE := "user://test_saves/ui_flow.json"


func before_each() -> void:
	GameManager.save_path = TEST_SAVE
	DirAccess.remove_absolute(TEST_SAVE)


# Screens are freed with queue_free(); let frames pass so GUT doesn't report them as orphans.
func after_each() -> void:
	await wait_process_frames(2)


func after_all() -> void:
	GameManager.save_path = GameManager.DEFAULT_SAVE_PATH


func test_menu_without_save_disables_continue() -> void:
	var main: Control = add_child_autofree(MAIN.instantiate())
	assert_is(_screen(main), MainMenu)
	assert_true((_screen(main).get_node("%ContinueButton") as Button).disabled)


func test_play_full_life_to_obituary() -> void:
	var main: Control = add_child_autofree(MAIN.instantiate())
	_press(_screen(main), "NewLifeButton")
	assert_is(_screen(main), LifeScreen)
	assert_true(FileAccess.file_exists(TEST_SAVE), "saved on new life")
	var steps := 0
	while _screen(main) is LifeScreen and steps < 3000:
		_step(_screen(main))
		steps += 1
	assert_is(_screen(main), Obituary)
	assert_string_contains((_screen(main).get_node("%Details") as Label).text, "Life score")
	assert_false(FileAccess.file_exists(TEST_SAVE), "finished life's save removed")


func test_continue_restores_life() -> void:
	var main: Control = add_child_autofree(MAIN.instantiate())
	_press(_screen(main), "NewLifeButton")
	for i in 20:
		if _screen(main) is LifeScreen:
			_step(_screen(main))
	if not GameManager.session.is_over():
		var name := GameManager.session.state.player.full_name()
		var age := GameManager.session.state.player.age
		var main2: Control = add_child_autofree(MAIN.instantiate())
		assert_false((_screen(main2).get_node("%ContinueButton") as Button).disabled)
		_press(_screen(main2), "ContinueButton")
		assert_is(_screen(main2), LifeScreen)
		assert_eq(GameManager.session.state.player.full_name(), name)
		assert_eq(GameManager.session.state.player.age, age)
		assert_eq((_screen(main2).get_node("%NameLabel") as Label).text, name)
	else:
		pass_test("life ended early; nothing to continue")


func test_people_tab_interaction_returns_to_person() -> void:
	var main: Control = add_child_autofree(MAIN.instantiate())
	var life := _start_life_without_pending(main)
	GameManager.session.state.player.age = 10  # newborns can't interact yet
	_press(life, "PeopleTab")
	assert_true((life.get_node("%PeoplePage") as PeoplePage).visible)
	var mom := GameManager.session.state.living(["mother"])[0]
	var before := mom.closeness
	life.person_selected.emit(mom.person.id)
	assert_true(_modal(life).visible)
	assert_string_contains((_modal(life).get_node("%Text") as Label).text, mom.person.first_name)
	var buttons := _modal_buttons(life)
	assert_eq((buttons[0] as Button).text, "Spend time together")
	assert_eq((buttons[-1] as Button).text, "Close")
	(buttons[0] as Button).pressed.emit()  # spend time
	assert_gt(mom.closeness, before - 1)
	(_modal_buttons(life)[0] as Button).pressed.emit()  # OK on the result
	assert_true(_modal(life).visible, "person sheet reopens")
	(_modal_buttons(life)[-1] as Button).pressed.emit()  # Close
	assert_false(_modal(life).visible)


func test_people_page_lists_family() -> void:
	var main: Control = add_child_autofree(MAIN.instantiate())
	var life := _start_life_without_pending(main)
	var rows := 0
	for child in life.get_node("%PeoplePage").get_node("%List").get_children():
		if child is HBoxContainer:
			rows += 1
	assert_eq(rows, GameManager.session.state.relations.size())


func test_activity_meet_people() -> void:
	var main: Control = add_child_autofree(MAIN.instantiate())
	var life := _start_life_without_pending(main)
	GameManager.session.state.player.age = 20
	life.show_state(GameManager.session.state)
	var log_size := GameManager.session.state.life_log.size()
	life.activity_selected.emit("meet")
	var buttons := _modal_buttons(life)
	assert_eq((buttons[-1] as Button).text, "Cancel")
	(buttons[0] as Button).pressed.emit()
	assert_eq(GameManager.session.state.life_log.size(), log_size + 1, "result logged")
	(_modal_buttons(life)[0] as Button).pressed.emit()  # OK
	assert_false(_modal(life).visible)


func test_work_tab_lists_school_actions() -> void:
	var main: Control = add_child_autofree(MAIN.instantiate())
	var life := _start_life_without_pending(main)
	var state := GameManager.session.state
	state.player.age = 10
	state.education.stage = "primary"
	_refresh_work(life)
	_press(life, "WorkTab")
	var page := life.get_node("%WorkPage") as WorkPage
	assert_true(page.visible)
	assert_eq((page.get_node("%Title") as Label).text, "Primary school")
	assert_has(_work_button_labels(life), "Study harder")


func test_work_find_job_logs_result() -> void:
	var main: Control = add_child_autofree(MAIN.instantiate())
	var life := _start_life_without_pending(main)
	var state := GameManager.session.state
	state.player.age = 25
	state.education.stage = ""
	_refresh_work(life)
	assert_has(_work_button_labels(life), "Find a job")
	var log_size := state.life_log.size()
	life.work_action_selected.emit("find_job")
	var buttons := _modal_buttons(life)
	assert_gt(buttons.size(), 1, "at least one job listed")
	assert_string_contains((buttons[0] as Button).text, "★")
	assert_eq((buttons[-1] as Button).text, "Cancel")
	(buttons[0] as Button).pressed.emit()
	assert_eq(state.life_log.size(), log_size + 1, "result logged")
	(_modal_buttons(life)[0] as Button).pressed.emit()  # OK
	if not GameManager.session.is_over() and not GameManager.session.has_pending():
		assert_false(_modal(life).visible)


func test_work_action_without_options_shows_prompt() -> void:
	var main: Control = add_child_autofree(MAIN.instantiate())
	var life := _start_life_without_pending(main)
	GameManager.session.state.player.age = 18
	GameManager.session.state.applications.append("uni")
	life.work_action_selected.emit("university")
	var buttons := _modal_buttons(life)
	assert_eq(buttons.size(), 1)
	assert_eq((buttons[0] as Button).text, "OK")
	assert_string_contains((_modal(life).get_node("%Text") as Label).text, "already applied")
	(buttons[0] as Button).pressed.emit()
	assert_false(_modal(life).visible)


func test_money_tab_explains_age_limit_for_child() -> void:
	var main: Control = add_child_autofree(MAIN.instantiate())
	var life := _start_life_without_pending(main)
	GameManager.session.state.player.age = 10
	_refresh_money(life)
	_press(life, "MoneyTab")
	var page := life.get_node("%MoneyPage") as MoneyPage
	assert_true(page.visible)
	assert_string_contains((page.get_node("%Title") as Label).text, "Net worth")
	var children := page.get_node("%List").get_children()
	assert_eq(children.size(), 1)
	assert_eq((children[0] as Label).text, "Money stuff starts at 18.")


func test_money_buy_home_logs_result() -> void:
	var main: Control = add_child_autofree(MAIN.instantiate())
	var life := _start_life_without_pending(main)
	var state := GameManager.session.state
	state.player.age = 30
	state.player.money = 2_000_000
	_refresh_money(life)
	var labels := _money_button_labels(life)
	assert_has(labels, "Rent a place")
	assert_has(labels, "Buy a home")
	assert_string_contains((life.get_node("%InfoLabel") as Label).text, "$2,000,000")
	var log_size := state.life_log.size()
	life.money_action_selected.emit("buy_home")
	var buttons := _modal_buttons(life)
	assert_gt(buttons.size(), 1, "at least one home listed")
	assert_eq((buttons[-1] as Button).text, "Cancel")
	(buttons[0] as Button).pressed.emit()
	assert_eq(state.life_log.size(), log_size + 1, "result logged")
	assert_not_null(state.home, "home bought")
	assert_string_contains((life.get_node("%InfoLabel") as Label).text, "net worth")
	(_modal_buttons(life)[0] as Button).pressed.emit()  # OK
	if not GameManager.session.is_over() and not GameManager.session.has_pending():
		assert_false(_modal(life).visible)


func test_money_action_without_options_shows_prompt() -> void:
	var main: Control = add_child_autofree(MAIN.instantiate())
	var life := _start_life_without_pending(main)
	GameManager.session.state.player.age = 30
	GameManager.session.state.player.money = 0
	life.money_action_selected.emit("invest")
	var buttons := _modal_buttons(life)
	assert_eq(buttons.size(), 1)
	assert_eq((buttons[0] as Button).text, "OK")
	assert_string_contains((_modal(life).get_node("%Text") as Label).text, "I need cash to invest")
	(buttons[0] as Button).pressed.emit()
	assert_false(_modal(life).visible)


func test_obituary_shows_net_worth_and_heirs() -> void:
	var main: Control = add_child_autofree(MAIN.instantiate())
	_start_life_without_pending(main)
	GameManager.session.state.player.money = 250_000
	var obituary: Obituary = add_child_autofree(OBITUARY.instantiate())
	obituary.show_summary(GameManager.summary())
	var text := (obituary.get_node("%Details") as Label).text
	assert_string_contains(text, "Net worth: $250,000")
	assert_string_contains(text, "Heirs:")


func test_obituary_scrolls_long_summaries() -> void:
	var main: Control = add_child_autofree(MAIN.instantiate())
	_start_life_without_pending(main)
	var summary := GameManager.summary()
	var obituary: Obituary = add_child_autofree(OBITUARY.instantiate())
	var heirs: Array[Dictionary] = []
	for i in 60:
		heirs.append({"name": "Heir %d" % i, "kind": "child", "amount": 1000})
	summary["heirs"] = heirs
	obituary.show_summary(summary)
	await wait_process_frames(2)
	var details := obituary.get_node("%Details") as Label
	var button := obituary.get_node("%NewLifeButton") as Button
	assert_is(details.get_parent(), ScrollContainer)
	var screen_bottom := obituary.get_viewport_rect().end.y
	assert_lte(button.get_global_rect().end.y, screen_bottom, "the button stays on screen")


func _screen(main: Control) -> Control:
	return main.get_child(0)


func _press(screen: Node, unique_name: String) -> void:
	(screen.get_node("%" + unique_name) as Button).pressed.emit()


## Presses Age Up, or the first button in the event modal, once.
func _step(life: LifeScreen) -> void:
	var modal := life.get_node("%EventModal") as EventModal
	if modal.visible:
		(modal.get_node("%Choices").get_child(0) as Button).pressed.emit()
	else:
		_press(life, "AgeUpButton")


func _modal(life: LifeScreen) -> EventModal:
	return life.get_node("%EventModal") as EventModal


func _modal_buttons(life: LifeScreen) -> Array[Node]:
	return _modal(life).get_node("%Choices").get_children()


func _start_life_without_pending(main: Control) -> LifeScreen:
	_press(_screen(main), "NewLifeButton")
	var life := _screen(main) as LifeScreen
	while _modal(life).visible:
		(_modal_buttons(life)[0] as Button).pressed.emit()
	return life


func _refresh_work(life: LifeScreen) -> void:
	var session: LifeSession = GameManager.session
	life.show_state(session.state)
	life.show_work(session.work_summary(), session.work_actions())


func _work_button_labels(life: LifeScreen) -> Array[String]:
	var labels: Array[String] = []
	for child in life.get_node("%WorkPage").get_node("%List").get_children():
		labels.append((child as Button).text)
	return labels


func _refresh_money(life: LifeScreen) -> void:
	var session: LifeSession = GameManager.session
	life.show_state(session.state)
	life.show_money(session.money_summary(), session.money_actions())


func _money_button_labels(life: LifeScreen) -> Array[String]:
	var labels: Array[String] = []
	for child in life.get_node("%MoneyPage").get_node("%List").get_children():
		labels.append((child as Button).text)
	return labels
