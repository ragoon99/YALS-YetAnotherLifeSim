extends GutTest
## Phone behavior: safe-area insets, device settings, the Android back button and the feed cap.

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
	var option := main.get_child(0).get_node("%TextSizeOption") as OptionButton
	assert_eq(option.item_count, Settings.TEXT_SCALES.size())
	option.item_selected.emit(1)
	assert_eq(Settings.text_size, 1)
	assert_almost_eq(get_tree().root.content_scale_factor, Settings.TEXT_SCALES[1], 0.001)
	option.item_selected.emit(0)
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
	assert_eq(Palette.bg, Color(String(Palette.DARK["bg"])))
	assert_eq(Palette.tones["fun"][0], Color(String(Palette.DARK["fun_tint"])))
	assert_eq(Palette.DARK.keys().size(), Palette.LIGHT.keys().size(), "every colour has both")
	for key: String in Palette.LIGHT:
		assert_true(Palette.DARK.has(key), key)
	Palette.use(false)
	assert_eq(Palette.bg, Color(String(Palette.LIGHT["bg"])))


func test_menu_appearance_switches_the_theme() -> void:
	Settings.load_settings()
	var main: Control = add_child_autofree(MAIN.instantiate())
	var segments := main.get_child(0).get_node("%AppearanceSegments") as Control
	assert_eq(segments.get_child_count(), Settings.APPEARANCE_NAMES.size())
	assert_true((segments.get_child(Settings.APPEARANCE_SYSTEM) as Button).button_pressed)
	(segments.get_child(Settings.APPEARANCE_DARK) as Button).button_pressed = true
	assert_eq(Settings.appearance, Settings.APPEARANCE_DARK)
	assert_true(Palette.dark)
	assert_eq(get_tree().root.theme.resource_path, "res://ui/theme_dark.tres")
	var menu := main.get_child(0) as MainMenu
	assert_true((menu.get_node("%Settings") as Control).visible, "settings stay open")
	segments = menu.get_node("%AppearanceSegments") as Control
	assert_true((segments.get_child(Settings.APPEARANCE_DARK) as Button).button_pressed)
	(segments.get_child(Settings.APPEARANCE_LIGHT) as Button).button_pressed = true
	assert_false(Palette.dark)
	assert_eq(get_tree().root.theme.resource_path, "res://ui/theme.tres")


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
	var modal := life.get_node("%EventModal") as EventModal
	while modal.visible:
		(modal.get_node("%Choices").get_child(0) as Button).pressed.emit()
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


func test_back_ignores_events_that_need_a_choice() -> void:
	var main: Control = add_child_autofree(MAIN.instantiate())
	(main.get_child(0).get_node("%NewLifeButton") as Button).pressed.emit()
	var life := main.get_child(0) as LifeScreen
	_clear_pending(life)
	GameManager.session.state.legal.case = {"crime": "shoplift"}
	life.result_closed.emit()
	assert_true(life.is_modal_open(), "court is open")
	assert_true(main.call("handle_back"))
	assert_true(life.is_modal_open(), "court can't be dismissed")


func test_back_from_prestige_returns_to_menu() -> void:
	var main: Control = add_child_autofree(MAIN.instantiate())
	(main.get_child(0).get_node("%PrestigeButton") as Button).pressed.emit()
	assert_true(main.get_child(0) is PrestigeScreen)
	assert_true(main.call("handle_back"))
	assert_true(main.get_child(0) is MainMenu)


func test_feed_keeps_a_bounded_number_of_lines() -> void:
	var main: Control = add_child_autofree(MAIN.instantiate())
	(main.get_child(0).get_node("%NewLifeButton") as Button).pressed.emit()
	var life := main.get_child(0) as LifeScreen
	var state := GameManager.session.state
	for i in LifeScreen.MAX_FEED_NODES * 2:
		state.life_log.append({"age": i / 4, "text": "line %d" % i})
	life.show_state(state)
	var feed := life.get_node("%FeedList")
	assert_lte(feed.get_child_count(), LifeScreen.MAX_FEED_NODES)
	var last := feed.get_child(feed.get_child_count() - 1) as Label
	assert_eq(last.text, "line %d" % (LifeScreen.MAX_FEED_NODES * 2 - 1), "newest kept")


func test_feed_opens_on_recent_years_and_loads_earlier_ones() -> void:
	var main: Control = add_child_autofree(MAIN.instantiate())
	(main.get_child(0).get_node("%NewLifeButton") as Button).pressed.emit()
	var state := GameManager.session.state
	state.life_log.clear()
	for i in 600:
		state.life_log.append({"age": i / 4, "text": "line %d" % i})
	# A fresh screen renders the whole life from scratch.
	var life := (load("res://ui/life_screen.tscn") as PackedScene).instantiate() as LifeScreen
	add_child_autofree(life)
	life.show_state(state)
	var feed := life.get_node("%FeedList")
	var first := feed.get_child(0) as Label
	var start := int(first.get_meta(&"entry"))
	assert_gt(start, 0, "old years wait until scrolled to")
	assert_eq(first.text, "Age %d" % (start / 4), "starts on a year header")
	assert_lte(600 - start, LifeScreen.FIRST_FEED_ENTRIES + 3)
	while int((feed.get_child(0) as Label).get_meta(&"entry")) > 0:
		life.call("_load_earlier")
	assert_eq((feed.get_child(0) as Label).text, "Age 0")
	assert_eq((feed.get_child(1) as Label).text, "line 0")
	assert_eq((feed.get_child(feed.get_child_count() - 1) as Label).text, "line 599")


func _clear_pending(life: LifeScreen) -> void:
	var modal := life.get_node("%EventModal") as EventModal
	while modal.visible:
		(modal.get_node("%Choices").get_child(0) as Button).pressed.emit()
