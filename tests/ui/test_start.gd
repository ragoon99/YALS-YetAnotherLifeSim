extends GutTest
## The start screen: the menu before the game has loaded, and handing it over.

const START := preload("res://ui/start.tscn")
const TEST_SETTINGS := "user://test_saves/start_settings.cfg"
## Lines of script the menu may need. More than this and opening the game gets slow again:
## check what a script in _needed() has started to name.
const LINE_LIMIT := 6500

var _game: Node


func before_each() -> void:
	Settings.path = TEST_SETTINGS
	GameManager.save_path = "user://test_saves/start.json"
	ProfileManager.profile_path = "user://test_saves/start_profile.json"
	ProfileManager.load_profile()


func after_each() -> void:
	if is_instance_valid(_game):
		_game.queue_free()
	_game = null
	GameManager.session = null
	for path: String in [GameManager.save_path, ProfileManager.profile_path]:
		SaveIO.delete(path)
	if FileAccess.file_exists(TEST_SETTINGS):
		DirAccess.remove_absolute(TEST_SETTINGS)
	GameManager.save_path = GameManager.DEFAULT_SAVE_PATH
	ProfileManager.profile_path = ProfileManager.DEFAULT_PROFILE_PATH
	ProfileManager.load_profile()
	Settings.path = Settings.DEFAULT_PATH
	Settings.load_settings()


func _start() -> StartScreen:
	var start := START.instantiate() as StartScreen
	get_tree().root.add_child(start)
	start.set_process(false)  # the tests hand over themselves
	return start


func _hand_over(start: StartScreen) -> void:
	var before := get_tree().root.get_children()
	start._hand_over(load(StartScreen.GAME) as PackedScene)
	get_tree().current_scene = null
	for node in get_tree().root.get_children():
		if node not in before:
			_game = node


func test_the_game_goes_on_with_the_same_menu() -> void:
	var start := _start()
	var menu := start._menu
	menu.show_settings()
	_hand_over(start)
	assert_eq(_game.get_child(0), menu)
	assert_true(menu.is_settings_open(), "whatever was open stays open")
	assert_true(bool(_game.call("handle_back")))
	assert_false(bool(_game.call("handle_back")))


func test_a_tap_before_the_game_has_loaded_waits_for_it() -> void:
	var start := _start()
	var menu := start._menu
	(menu.get_node("%NewLifeButton") as Button).pressed.emit()
	menu.vibration_toggled.emit(false)
	if menu.get_node("%ContinueButton").get("visible"):
		menu.new_life_requested.emit(false)  # a saved life on this computer: skip the question
	assert_true(is_instance_valid(start._loading), "the loading screen")
	assert_eq(start.get_child(-1), start._loading, "over the menu")
	assert_eq(start._loading.get_rect().size, start.size)
	assert_eq((menu.get_node("%Hero") as Control).modulate.a, 0.0, "one title, not two")
	assert_eq(start._loading.mouse_filter, Control.MOUSE_FILTER_STOP, "takes no more taps")
	assert_false("Opening" in (menu.get_node("%NewLifeButton") as Button).text)
	assert_null(GameManager.session)
	_hand_over(start)
	assert_not_null(GameManager.session, "the life starts once the game is there")
	assert_eq((menu.get_node("%Hero") as Control).modulate.a, 1.0, "the title is back")
	assert_true(_game.get_child(0) is LifeScreen)
	assert_false(Settings.vibration)


func test_settings_do_not_bring_up_the_loading_screen() -> void:
	var start := _start()
	start._menu.vibration_toggled.emit(true)
	assert_null(start._loading)
	start.queue_free()


func test_settings_work_after_the_handover_and_only_once() -> void:
	var start := _start()
	var menu := start._menu
	_hand_over(start)
	for info in (menu.get_script() as Script).get_script_signal_list():
		assert_eq(menu.get_signal_connection_list(info["name"] as StringName).size(), 1,
				String(info["name"]))


func test_the_menu_does_not_pull_in_the_whole_game() -> void:
	var needed := _needed(["res://ui/start.gd", "res://ui/app_main_loop.gd"])
	var lines := 0
	for path in needed:
		lines += FileAccess.get_file_as_string(path).count("\n")
	assert_gt(needed.size(), 10)
	assert_lt(lines, LINE_LIMIT, "needs %s" % [needed])


func test_a_preview_matches_the_saved_life() -> void:
	GameManager.new_life(5)
	var state := GameManager.session.state
	var preview := SavePreview.read(GameManager.save_path)
	assert_eq(preview["name"], state.player.full_name())
	assert_eq(preview["age"], state.player.age)
	assert_eq(preview["generation"], state.dynasty.generation)
	assert_eq((preview["person"] as LifeCharacter).to_dict(), state.player.to_dict())
	var newer := state.to_dict()
	newer["version"] = SavePreview.VERSION + 1
	JsonFile.write_json(newer, GameManager.save_path)
	assert_eq(SavePreview.read(GameManager.save_path), {}, "from a newer game")


func test_icons_know_the_index_fund() -> void:
	assert_eq(Icons.FUND, Companies.FUND)


func test_the_menu_knows_the_prestige_tabs() -> void:
	assert_eq(MainMenu.MILESTONES, PrestigeScreen.MILESTONES)
	assert_eq(MainMenu.TREE, PrestigeScreen.TREE)


# Every script these name, directly or through others: Godot compiles them all together.
func _needed(paths: Array[String]) -> Array[String]:
	var classes := {}
	for info in ProjectSettings.get_global_class_list():
		classes[String(info["class"])] = String(info["path"])
	var words := RegEx.create_from_string("\\b[A-Z]\\w+\\b")
	var noise := RegEx.create_from_string("\"[^\"\\n]*\"|#[^\\n]*")
	var scenes := RegEx.create_from_string("preload\\(\"(res://[^\"]+\\.tscn)\"\\)")
	var scripts := RegEx.create_from_string("path=\"(res://[^\"]+\\.gd)\"")
	var out: Array[String] = []
	var open := paths.duplicate()
	while not open.is_empty():
		var path: String = open.pop_back()
		if path in out:
			continue
		out.append(path)
		var text := FileAccess.get_file_as_string(path)
		for found in words.search_all(noise.sub(text, "", true)):
			if classes.has(found.get_string()):
				open.append(classes[found.get_string()])
		for scene in scenes.search_all(text):
			for found in scripts.search_all(FileAccess.get_file_as_string(scene.get_string(1))):
				open.append(found.get_string(1))
	return out
