extends GutTest
## Drives the real scenes by pressing buttons, from the main menu to the obituary.

const MAIN := preload("res://ui/main.tscn")
const TEST_SAVE := "user://test_saves/ui_flow.json"


func before_each():
	GameManager.save_path = TEST_SAVE
	DirAccess.remove_absolute(TEST_SAVE)


# Screens are freed with queue_free(); let frames pass so GUT doesn't report them as orphans.
func after_each():
	await wait_process_frames(2)


func after_all():
	GameManager.save_path = GameManager.DEFAULT_SAVE_PATH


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


func test_menu_without_save_disables_continue():
	var main: Control = add_child_autofree(MAIN.instantiate())
	assert_is(_screen(main), MainMenu)
	assert_true((_screen(main).get_node("%ContinueButton") as Button).disabled)


func test_play_full_life_to_obituary():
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


func test_continue_restores_life():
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
