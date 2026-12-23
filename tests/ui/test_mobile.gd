extends GutTest
## Phone behavior: safe-area insets, device settings, the Android back button and the life log.

const MAIN := preload("res://ui/main.tscn")
const TEST_SAVE := "user://test_saves/mobile.json"
const TEST_PROFILE := "user://test_saves/mobile_profile.json"
const TEST_SETTINGS := "user://test_saves/settings.cfg"


func before_each() -> void:
	GameManager.save_path = TEST_SAVE
	SaveIO.delete(TEST_SAVE)
	ProfileManager.profile_path = TEST_PROFILE
	SaveIO.delete(TEST_PROFILE)
	ProfileManager.load_profile()
	Settings.path = TEST_SETTINGS
	DirAccess.remove_absolute(TEST_SETTINGS)


func after_each() -> void:
	await wait_process_frames(2)


func after_all() -> void:
	GameManager.save_path = GameManager.DEFAULT_SAVE_PATH
	ProfileManager.profile_path = ProfileManager.DEFAULT_PROFILE_PATH
	ProfileManager.load_profile()
	Settings.path = Settings.DEFAULT_PATH
	Settings.load_settings()
	TextFormat.currency_symbol = "$"
	Palette.use(false)
	get_tree().root.theme = null


func test_safe_area_insets_scale_to_viewport() -> void:
	# A 1080x2400 phone with a 90 px notch and a 60 px gesture bar, on a 720-wide canvas.
	var safe := Rect2i(0, 90, 1080, 2400 - 90 - 60)
	var i := SafeArea.insets(safe, Vector2i(1080, 2400), Vector2(720, 1600))
	assert_almost_eq(float(i["top"]), 60.0, 0.01)
	assert_almost_eq(float(i["bottom"]), 40.0, 0.01)
	assert_eq(float(i["left"]), 0.0)
	assert_eq(float(i["right"]), 0.0)
	var none := SafeArea.insets(Rect2i(), Vector2i(1080, 2400), Vector2(720, 1600))
	assert_eq(float(none["top"]), 0.0, "no safe area reported")


func test_settings_round_trip() -> void:
	Settings.load_settings()
	assert_true(Settings.vibration, "on by default")
	Settings.set_vibration(false)
	Settings.vibration = true
	Settings.load_settings()
	assert_false(Settings.vibration)


func test_display_settings_round_trip() -> void:
	Settings.load_settings()
	assert_eq(Settings.text_size, 0)
	assert_false(Settings.reduce_motion)
	Settings.set_text_size(2)
	Settings.set_reduce_motion(true)
	Settings.text_size = 0
	Settings.reduce_motion = false
	Settings.load_settings()
	assert_eq(Settings.text_size, 2)
	assert_true(Settings.reduce_motion)
	Settings.set_text_size(99)
	assert_eq(Settings.text_size, Settings.TEXT_SCALES.size() - 1, "clamped")


func test_menu_text_size_scales_the_ui() -> void:
	Settings.load_settings()
	var main: Control = add_child_autofree(MAIN.instantiate())
	var option := main.get_child(0).get_node("%TextSizeSegments") as Control
	assert_eq(option.get_child_count(), Settings.TEXT_SCALES.size())
	(option.get_child(1) as Button).button_pressed = true
	assert_eq(Settings.text_size, 1)
	assert_almost_eq(get_tree().root.content_scale_factor, Settings.TEXT_SCALES[1], 0.001)
	(option.get_child(0) as Button).button_pressed = true
	assert_almost_eq(get_tree().root.content_scale_factor, 1.0, 0.001)


func test_appearance_round_trip() -> void:
	Settings.load_settings()
	assert_eq(Settings.appearance, Settings.APPEARANCE_SYSTEM, "follows the phone by default")
	Settings.set_appearance(Settings.APPEARANCE_DARK)
	Settings.appearance = Settings.APPEARANCE_SYSTEM
	Settings.load_settings()
	assert_eq(Settings.appearance, Settings.APPEARANCE_DARK)
	assert_true(Settings.is_dark())
	Settings.set_appearance(Settings.APPEARANCE_LIGHT)
	assert_false(Settings.is_dark())


func test_language_round_trip() -> void:
	Settings.load_settings()
	assert_eq(Settings.language, "", "follows the phone by default")
	assert_true("en" in Settings.languages())
	assert_eq(Settings.locale(), Settings.FALLBACK_LOCALE if not OS.get_locale_language()
			in Settings.languages() else OS.get_locale_language())
	Settings.set_language("en")
	Settings.language = ""
	Settings.load_settings()
	assert_eq(Settings.language, "en")
	Settings.set_language("xx")
	assert_eq(Settings.language, "", "untranslated languages fall back to Automatic")


func test_menu_language_picker_saves_and_keeps_settings_open() -> void:
	Settings.load_settings()
	var main: Control = add_child_autofree(MAIN.instantiate())
	var option := main.get_child(0).get_node("%LanguageOption") as OptionButton
	assert_eq(option.item_count, Settings.languages().size() + 1, "Automatic plus each language")
	assert_eq(option.selected, 0)
	option.item_selected.emit(1)
	assert_eq(Settings.language, Settings.languages()[0])
	assert_eq(TranslationServer.get_locale(), Settings.languages()[0])
	var menu := main.get_child(0) as MainMenu
	assert_true((menu.get_node("%Settings") as Control).visible, "settings stay open")
	assert_eq((menu.get_node("%LanguageOption") as OptionButton).selected, 1)


func test_palette_switches_between_light_and_dark() -> void:
	Palette.use(true)
	assert_true(Palette.dark)
	var pages: Dictionary = Skins.DATA[Skins.DEFAULT]
	assert_eq(Palette.bg, Color(String((pages["dark"] as Dictionary)["bg"])))
	assert_eq(Palette.DARK.keys().size(), Palette.LIGHT.keys().size(), "every colour has both")
	for key: String in Palette.LIGHT:
		assert_true(Palette.DARK.has(key), key)
	Palette.use(false)
	assert_eq(Palette.bg, Color(String((pages["light"] as Dictionary)["bg"])))


func test_menu_appearance_switches_the_theme() -> void:
	Settings.load_settings()
	var main: Control = add_child_autofree(MAIN.instantiate())
	var segments := main.get_child(0).get_node("%AppearanceSegments") as Control
	assert_eq(segments.get_child_count(), Settings.APPEARANCE_NAMES.size())
	assert_true((segments.get_child(Settings.APPEARANCE_SYSTEM) as Button).button_pressed)
	(segments.get_child(Settings.APPEARANCE_DARK) as Button).button_pressed = true
	assert_eq(Settings.appearance, Settings.APPEARANCE_DARK)
	assert_true(Palette.dark)
	var dark_theme := get_tree().root.theme
	var menu := main.get_child(0) as MainMenu
	assert_true((menu.get_node("%Settings") as Control).visible, "settings stay open")
	segments = menu.get_node("%AppearanceSegments") as Control
	assert_true((segments.get_child(Settings.APPEARANCE_DARK) as Button).button_pressed)
	(segments.get_child(Settings.APPEARANCE_LIGHT) as Button).button_pressed = true
	assert_false(Palette.dark)
	assert_ne(get_tree().root.theme, dark_theme)


func test_menu_vibration_toggle_saves() -> void:
	Settings.load_settings()
	var main: Control = add_child_autofree(MAIN.instantiate())
	var toggle := main.get_child(0).get_node("%VibrationToggle") as CheckButton
	assert_true(toggle.button_pressed)
	toggle.button_pressed = false
	assert_false(Settings.vibration)
	assert_true(FileAccess.file_exists(TEST_SETTINGS))


func test_time_slots_toggle_starts_season_lives() -> void:
	Settings.load_settings()
	var main: Control = add_child_autofree(MAIN.instantiate())
	var toggle := main.get_child(0).get_node("%TimeSlotsToggle") as CheckButton
	assert_false(toggle.button_pressed)
	toggle.button_pressed = true
	assert_true(Settings.time_slots)
	(main.get_child(0).get_node("%NewLifeButton") as Button).pressed.emit()
	var life := main.get_child(0) as LifeScreen
	_clear_pending(life)
	assert_true(GameManager.session.state.slots.enabled)
	var age_up := life.get_node("%AgeUpButton") as Button
	assert_eq(age_up.text, "Next season")
	assert_true((life.get_node("%NeedsGrid") as Control).visible)
	assert_string_contains((life.get_node("%InfoLabel") as Label).text, "Spring")
	var age := GameManager.session.state.player.age
	age_up.pressed.emit()
	assert_string_contains((life.get_node("%InfoLabel") as Label).text, "Summer")
	assert_eq(GameManager.session.state.player.age, age)
	Settings.set_time_slots(false)


func test_back_button_walks_back_to_menu() -> void:
	var main: Control = add_child_autofree(MAIN.instantiate())
	assert_false(main.call("handle_back"), "menu: the app should quit")
	(main.get_child(0).get_node("%NewLifeButton") as Button).pressed.emit()
	var life := main.get_child(0) as LifeScreen
	_clear_pending(life)
	life.show_tab(2)
	assert_true(main.call("handle_back"))
	assert_eq(life.current_tab(), 0, "back to the Life tab first")
	GameManager.session.state.player.age = 20
	life.activity_selected.emit("meet")
	assert_true(life.is_modal_open())
	assert_true(main.call("handle_back"))
	assert_false(life.is_modal_open(), "closes the options popup")
	assert_true(main.call("handle_back"))
	assert_true(main.get_child(0) is MainMenu, "then to the menu")


func test_double_back_request_goes_back_one_step() -> void:
	var main: Control = add_child_autofree(MAIN.instantiate())
	(main.get_child(0).get_node("%NewLifeButton") as Button).pressed.emit()
	var life := main.get_child(0) as LifeScreen
	_clear_pending(life)
	life.show_tab(2)
	main.notification(NOTIFICATION_WM_GO_BACK_REQUEST)
	main.notification(NOTIFICATION_WM_GO_BACK_REQUEST)
	assert_eq(main.get_child(0), life, "still on the life screen")
	assert_eq(life.current_tab(), 0, "one step back, not two")


func test_back_leaves_an_open_case_for_later() -> void:
	var main: Control = add_child_autofree(MAIN.instantiate())
	(main.get_child(0).get_node("%NewLifeButton") as Button).pressed.emit()
	var life := main.get_child(0) as LifeScreen
	_clear_pending(life)
	GameManager.session.state.legal.case = {"crime": "shoplift"}
	life.result_closed.emit()
	assert_true(life.needs_answer(), "court is open")
	assert_true(main.call("handle_back"))
	assert_true(main.get_child(0) is MainMenu)
	assert_true(GameManager.session.in_court(), "the case waits")


func test_tab_bar_reaches_under_the_system_bar_once() -> void:
	var before := SafeArea.current
	SafeArea.current = {"left": 0.0, "top": 40.0, "right": 0.0, "bottom": 30.0}
	var panel := PanelContainer.new()
	panel.theme_type_variation = &"NavBar"
	add_child_autofree(panel)
	var changes := [0]
	panel.theme_changed.connect(func() -> void:
		changes[0] = int(changes[0]) + 1
		if int(changes[0]) > 20:  # an endless loop would hang the whole run
			for link: Dictionary in panel.theme_changed.get_connections():
				panel.theme_changed.disconnect(link["callable"] as Callable))
	SafeArea.extend_down(panel)
	await wait_process_frames(2)
	assert_lt(int(changes[0]), 5, "settles at once")
	var box := panel.get_theme_stylebox("panel") as StyleBoxFlat
	assert_almost_eq(box.expand_margin_bottom, 30.0, 0.01)
	SafeArea.current = before


func test_back_leaves_settings_first() -> void:
	var main: Control = add_child_autofree(MAIN.instantiate())
	var menu := main.get_child(0) as MainMenu
	menu.show_settings()
	assert_true(main.call("handle_back"))
	assert_false(menu.is_settings_open())
	assert_false(main.call("handle_back"), "then the app quits")


func test_back_from_prestige_returns_to_menu() -> void:
	var main: Control = add_child_autofree(MAIN.instantiate())
	(main.get_child(0).get_node("%PrestigeButton") as Button).pressed.emit()
	assert_true(main.get_child(0) is PrestigeScreen)
	assert_true(main.call("handle_back"))
	assert_true(main.get_child(0) is MainMenu)


func test_life_log_loads_older_years_as_it_scrolls() -> void:
	var state := GameState.new()
	state.player = LifeCharacter.new()
	state.player.age = 150
	for i in 600:
		state.life_log.append({"age": i / 4, "text": "line %d" % i})
	var log := LifeLog.new()
	add_child_autofree(log)
	log.show_log(state)
	assert_lte(log.get_child_count(), LifeLog.PAGE_LINES / 4 + 1, "old years wait")
	assert_eq(String(log.get_child(0).name), "Year149", "newest year first")
	while log.has_more():
		log.load_more()
	assert_eq(log.get_child_count(), 150)
	assert_eq(String(log.get_child(149).name), "Year0")


func _clear_pending(life: LifeScreen) -> void:
	var modal := life.get_node("%EventModal") as EventModal
	while modal.visible or life.needs_answer():
		if modal.visible:
			(modal.get_node("%Choices").get_child(0) as Button).pressed.emit()
		else:
			(life.get_node("%EventCard") as EventCard).choices()[0].pressed.emit()


func test_stage_line_shows_how_much_of_the_stage_is_gone() -> void:
	var state := GameState.new()
	state.player = LifeCharacter.new()
	state.player.age = 34
	assert_almost_eq(LifeLook.progress(state), 15.0 / 16.0, 0.001)
	assert_eq(LifeLook.describe_stage(state), "Adulthood, 2 years until Midlife")
	state.player.age = 80
	assert_eq(LifeLook.progress(state), Skins.OPEN_END)
	assert_eq(LifeLook.describe_stage(state), "Old age")
	state.legal.sentence = 4
	state.legal.prison_years = 3
	assert_almost_eq(LifeLook.progress(state), 0.25, 0.001)
	assert_eq(LifeLook.describe_stage(state), "In prison, 3 years left")
