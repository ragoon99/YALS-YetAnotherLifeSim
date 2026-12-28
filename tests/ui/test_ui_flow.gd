extends GutTest
## Drives the real scenes by pressing buttons, from the main menu to the obituary.

const MAIN := preload("res://ui/main.tscn")
const OBITUARY := preload("res://ui/obituary.tscn")
const _POPUPS := preload("res://ui/main.gd").PopupMode
const TEST_SAVE := "user://test_saves/ui_flow.json"
const TEST_PROFILE := "user://test_saves/ui_profile.json"
const TEST_SETTINGS := "user://test_saves/ui_settings.cfg"


func before_each() -> void:
	GameManager.save_path = TEST_SAVE
	SaveIO.delete(TEST_SAVE)
	ProfileManager.profile_path = TEST_PROFILE
	SaveIO.delete(TEST_PROFILE)
	ProfileManager.load_profile()
	# Default device settings (yearly turns), whatever this machine has saved.
	Settings.path = TEST_SETTINGS
	DirAccess.remove_absolute(TEST_SETTINGS)


# Screens are freed with queue_free(); let frames pass so GUT doesn't report them as orphans.
func after_each() -> void:
	await wait_process_frames(2)


func after_all() -> void:
	GameManager.save_path = GameManager.DEFAULT_SAVE_PATH
	ProfileManager.profile_path = ProfileManager.DEFAULT_PROFILE_PATH
	ProfileManager.load_profile()
	Settings.path = Settings.DEFAULT_PATH
	Settings.load_settings()
	TextFormat.currency_symbol = "$"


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
	assert_string_contains(_texts(_screen(main)), "Life score")
	assert_false(FileAccess.file_exists(TEST_SAVE), "finished life's save removed")


func test_a_fling_plays_to_its_end() -> void:
	var main: Control = add_child_autofree(MAIN.instantiate())
	var life := _start_life_without_pending(main)
	var state := GameManager.session.state
	state.player.age = 30
	Settings.set_after_dark(true)
	var who := Nights.somebody(state, GameManager.session.people)
	Flings.start(state, who, String((state.love_data.data["flings"] as Array)[0]["id"]))
	main.call("_open_love", LoveDesk.FLING)
	for i in 30:
		if _modal(life).visible:
			_step(life)
	assert_false(_modal(life).visible)
	assert_true(state.love.fling.is_empty(), "three memories and a goodbye")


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
	var person_name := _modal(life).find_child("PersonName", true, false) as Label
	assert_eq(person_name.text, mom.person.full_name())
	var buttons := _modal_buttons(life)
	assert_eq(_label_of(buttons[0]), "Spend time together")
	(buttons[0] as Button).pressed.emit()  # spend time
	assert_gt(mom.closeness, before - 1)
	var text := _modal(life).find_child("Text", true, false) as Label
	assert_true(text.visible, "the result text shows")
	assert_false((_modal(life).find_child("Person", true, false) as Control).visible,
			"the person header is gone on the result")
	var chips := _modal(life).get_node("%Chips") as Control
	assert_true(chips.visible, "the result lists what changed")
	var texts := chips.get_children().map(
			func(c: Node) -> String: return (c.get_child(0) as Label).text)
	assert_true(texts.any(func(t: String) -> bool: return t.begins_with("Closeness")), str(texts))
	(_modal_buttons(life)[0] as Button).pressed.emit()  # OK on the result
	assert_true(_modal(life).visible, "person sheet reopens")
	_tap_outside(life)
	assert_false(_modal(life).visible)


func test_gifts_open_from_one_row() -> void:
	var main: Control = add_child_autofree(MAIN.instantiate())
	var life := _start_life_without_pending(main)
	var state := GameManager.session.state
	state.player.age = 30
	state.player.money = 100000
	var mom := state.living(["mother"])[0]
	life.person_selected.emit(mom.person.id)
	var labels: Array[String] = []
	var rows := _modal_buttons(life)
	for b: Button in rows:
		labels.append(_label_of(b))
	assert_false(labels.any(func(l: String) -> bool: return l.begins_with("Small gift")),
			"gifts are behind one row")
	assert_eq(labels.back(), "Insult", "unkind actions come last")
	var open := rows[labels.find("Give a gift")] as Button
	open.pressed.emit()
	var gifts := _modal_buttons(life)
	assert_eq(gifts.size(), 3)
	assert_string_starts_with(_label_of(gifts[0]), "Small gift, ")
	(_modal(life).find_child("BackButton", true, false) as Button).pressed.emit()
	assert_gt(_modal_buttons(life).size(), 3, "the arrow goes back to the person")
	life.choice_made.emit(labels.find("Give a gift"))
	var money := state.player.money
	(_modal_buttons(life)[1] as Button).pressed.emit()
	assert_lt(state.player.money, money, "paid for")
	_tap_outside(life)
	assert_gt(_modal_buttons(life).size(), 3, "back on the person")


func test_tapping_outside_closes_dismissable_popups() -> void:
	var main: Control = add_child_autofree(MAIN.instantiate())
	var life := _start_life_without_pending(main)
	GameManager.session.state.player.age = 10
	var mom := GameManager.session.state.living(["mother"])[0]
	life.person_selected.emit(mom.person.id)
	(_modal_buttons(life)[0] as Button).pressed.emit()  # spend time -> result
	_tap_outside(life)
	assert_true(_modal(life).visible, "outside a result counts as OK: the person reopens")
	assert_false((_modal(life).find_child("Text", true, false) as Label).visible)
	_tap_outside(life)
	assert_false(_modal(life).visible, "outside the person sheet closes it")


func test_tab_bar_stays_and_age_up_is_only_on_life() -> void:
	var main: Control = add_child_autofree(MAIN.instantiate())
	var life := _start_life_without_pending(main)
	var age_up := life.get_node("%AgeUpButton") as Button
	_press(life, "PeopleTab")
	assert_true((life.get_node("%NavArea") as Control).visible, "the tab bar stays")
	assert_false(age_up.is_visible_in_tree(), "no Age Up off Life")
	_press(life, "LifeTab")
	assert_eq(life.current_tab(), 0)
	assert_true(age_up.is_visible_in_tree())
	assert_eq((life.get_node("%WorkTab") as Button).accessibility_name, "School",
			"a child's Work tab is called School")


func test_scrolled_page_goes_back_to_the_top() -> void:
	var main: Control = add_child_autofree(MAIN.instantiate())
	var life := _start_life_without_pending(main)
	GameManager.session.state.player.age = 30
	life.show_state(GameManager.session.state)
	Settings.reduce_motion = true
	var top := life.get_node("%TopButton") as Button
	for index: int in [1, 2, 3, 4]:
		life.show_tab(index, false)
		var page: ScrollContainer = life._pages[index]
		# Tall enough to scroll whatever the page lists.
		(page.get_node("Margin") as Control).custom_minimum_size.y = 4000
		await wait_process_frames(2)
		assert_false(top.visible, "not at the top of a page")
		page.scroll_vertical = 600
		assert_true(top.visible, "shown once scrolled")
		top.pressed.emit()
		assert_eq(page.scroll_vertical, 0)
		assert_false(top.visible)
		page.scroll_vertical = 600
		life._tabs[index].pressed.emit()
		assert_eq(page.scroll_vertical, 0, "the open tab goes to the top too")
		page.scroll_vertical = 600
	life.show_tab(0, false)
	assert_false(top.visible, "never on Life")
	Settings.reduce_motion = false


func test_tapping_the_name_opens_the_character_sheet() -> void:
	var main: Control = add_child_autofree(MAIN.instantiate())
	var life := _start_life_without_pending(main)
	var name_box := life.get_node("%NameBox") as Control
	for pressed: bool in [true, false]:
		var tap := InputEventMouseButton.new()
		tap.button_index = MOUSE_BUTTON_LEFT
		tap.pressed = pressed
		name_box.gui_input.emit(tap)
	assert_true(_modal(life).visible)
	var person_name := _modal(life).find_child("PersonName", true, false) as Label
	assert_eq(person_name.text, GameManager.session.state.player.full_name())
	assert_true((_modal(life).get_node("%DetailsScroll") as Control).visible)
	assert_eq(_modal_buttons(life).size(), 0, "closed by a tap outside, not a button")
	_tap_outside(life)
	assert_false(_modal(life).visible)


func test_swiping_right_on_a_page_goes_back_to_life() -> void:
	var main: Control = add_child_autofree(MAIN.instantiate())
	var life := _start_life_without_pending(main)
	life.show_tab(1, false)
	await wait_process_frames(2)
	var pages := life.get_node("%Pages") as Control
	var start := pages.get_global_rect().get_center() - Vector2(pages.size.x * 0.3, 0)
	_mouse(life, start, true)
	for step in 4:
		var motion := InputEventMouseMotion.new()
		motion.position = start + Vector2(pages.size.x * 0.15 * (step + 1), 2)
		life.get_viewport().push_input(motion, true)
	_mouse(life, start + Vector2(pages.size.x * 0.6, 2), false)
	await wait_seconds(0.4)
	assert_eq(life.current_tab(), 0, "back on Life")
	assert_false(_modal(life).visible, "the swipe didn't open anything underneath")


func test_dragging_a_sheet_down_closes_it() -> void:
	var main: Control = add_child_autofree(MAIN.instantiate())
	var life := _start_life_without_pending(main)
	var modal := _modal(life)
	life.activity_selected.emit("meet")
	await wait_process_frames(2)
	assert_true((modal.find_child("OptionScene", true, false) as Control).visible,
			"the notch is drawn on the scene")
	assert_false((modal.get_node("%Handle") as Control).visible)
	_drag_sheet(life, 60.0)
	await wait_seconds(0.4)
	assert_true(modal.visible, "a short drag springs back")
	_drag_sheet(life, 220.0)
	await wait_seconds(0.4)
	assert_false(modal.visible, "a long drag closes it")


func test_hobbies_sheet_practices_and_shows_the_outcome() -> void:
	var main: Control = add_child_autofree(MAIN.instantiate())
	var life := _start_life_without_pending(main)
	var state := GameManager.session.state
	state.player.age = 20
	state.player.money = 100000
	life.activity_selected.emit("hobbies")
	var modal := _modal(life)
	assert_true(modal.visible)
	var tiles := modal.find_children("*", "Button", true, false).filter(
			func(b: Node) -> bool: return (b as Button).accessibility_name.begins_with("Learn the guitar"))
	assert_eq(tiles.size(), 1, "guitar is offered as a new hobby")
	(tiles[0] as Button).pressed.emit()
	assert_true(state.leisure.hobbies.has("guitar"))
	assert_true(modal.visible, "the sheet stays open")
	assert_not_null(modal.find_child("Banner", true, false), "with the outcome on top")
	var practice := modal.find_children("*", "Button", true, false).filter(
			func(b: Node) -> bool: return (b as Button).accessibility_name.begins_with("Guitar: Practice"))
	assert_eq(practice.size(), 1)
	assert_true((practice[0] as Button).disabled, "starting it was this year's practice")
	assert_eq((practice[0] as Button).accessibility_name, "Guitar: Practice, Done this year")
	assert_eq(state.hobby_data.practices_left(state), 1)
	var done := modal.find_child("NotNow", true, false) as Button
	assert_eq(done.text, "Close")
	done.pressed.emit()
	assert_false(modal.visible)


func test_new_life_over_a_save_asks_first() -> void:
	var main: Control = add_child_autofree(MAIN.instantiate())
	_start_life_without_pending(main)
	var name := GameManager.session.state.player.full_name()
	var main2: Control = add_child_autofree(MAIN.instantiate())
	var dialog := _screen(main2).get_node("%OverwriteDialog") as ConfirmPanel
	_press(_screen(main2), "NewLifeButton")
	assert_is(_screen(main2), MainMenu, "nothing replaced yet")
	assert_true(dialog.visible)
	assert_string_contains(_texts(dialog), name)
	assert_true(main2.call("handle_back"), "back keeps the life")
	assert_false(dialog.visible)
	_press(_screen(main2), "NewLifeButton")
	dialog.confirmed.emit()
	assert_is(_screen(main2), LifeScreen)


func test_break_up_asks_before_doing_it() -> void:
	var main: Control = add_child_autofree(MAIN.instantiate())
	var life := _start_life_without_pending(main)
	var state := GameManager.session.state
	state.player.age = 25
	var date := Activities.make_date(state, GameManager.session.people, "male")
	state.add_relation(Relationship.create(date, "partner", 60, 25))
	life.person_selected.emit(date.id)
	var labels: Array[String] = []
	for b in _modal_buttons(life):
		labels.append(_label_of(b))
	var index := labels.find("Break up")
	assert_gt(index, -1, "break up offered")
	(_modal_buttons(life)[index] as Button).pressed.emit()
	assert_string_contains((_modal(life).get_node("%Text") as Label).text, date.first_name)
	(_modal_buttons(life)[1] as Button).pressed.emit()  # Never mind
	assert_eq(state.living(["partner"]).size(), 1, "still together")
	assert_eq(_label_of(_modal_buttons(life)[index]), "Break up", "back on the person")
	(_modal_buttons(life)[index] as Button).pressed.emit()
	(_modal_buttons(life)[0] as Button).pressed.emit()  # Break up
	assert_true(state.living(["partner"]).is_empty(), "broken up")


func test_people_page_lists_family() -> void:
	var main: Control = add_child_autofree(MAIN.instantiate())
	var life := _start_life_without_pending(main)
	var rows := 0
	life.show_tab(1, false)
	for child in life.get_node("%PeoplePage").get_node("%List").get_children():
		if child is HBoxContainer and child.name != &"FirstHeader":
			rows += 1
	assert_eq(rows, GameManager.session.state.relations.size())


func test_language_list_is_tappable_and_back_closes_only_the_list() -> void:
	var main: Control = add_child_autofree(MAIN.instantiate())
	main.call("show_main_menu")
	var menu := _screen(main) as MainMenu
	menu.show_settings()
	var option := menu.get_node("%LanguageOption") as OptionButton
	option.show_popup()
	var list := option.get_popup()
	var row := list.get_theme_font("font").get_height(list.get_theme_font_size("font_size")) \
			+ list.get_theme_constant("v_separation")
	assert_gte(row, float(Palette.px(48)), "a finger-sized row")
	assert_true(bool(main.call("handle_back")))
	assert_false(list.visible)
	assert_true(menu.is_settings_open(), "still in Settings")
	assert_true(bool(main.call("handle_back")))
	assert_false(menu.is_settings_open())


func test_menu_icons_survive_a_look_change_in_settings() -> void:
	var main: Control = add_child_autofree(MAIN.instantiate())
	main.call("show_main_menu")
	var menu := _screen(main) as MainMenu
	menu.show_settings()
	await wait_process_frames(3)
	menu.hide_settings()
	await wait_process_frames(3)
	for path: String in ["%NewLifeButton", "%CustomLifeButton"]:
		var icon := menu.get_node(path).get_node_or_null("LeadIcon") as TextureRect
		assert_true(icon != null and icon.visible, path)


func test_hidden_tabs_fill_when_opened_and_stay_current() -> void:
	var main: Control = add_child_autofree(MAIN.instantiate())
	var life := _start_life_without_pending(main)
	var state := GameManager.session.state
	var list := life.get_node("%PeoplePage").get_node("%List")
	life.show_tab(1, false)
	assert_false(_texts(list).contains("Zed"))
	life.show_tab(0, false)
	state.living(["mother"])[0].person.first_name = "Zed"
	life.show_state(state)
	assert_false(_texts(list).contains("Zed"), "a hidden page isn't rebuilt")
	life.show_tab(1, false)
	assert_string_contains(_texts(list), "Zed")
	state.living(["mother"])[0].person.first_name = "Yan"
	life.show_state(state)
	assert_string_contains(_texts(list), "Yan", "the open page is")


func test_people_page_sorts_memory() -> void:
	var main: Control = add_child_autofree(MAIN.instantiate())
	var life := _start_life_without_pending(main)
	var state := GameManager.session.state
	var people := People.new()
	people.load_names("res://data/names.json")
	for died_at: int in [3, 9, Relationship.UNKNOWN_DEATH, 5, 1, 7, 8]:
		var r := state.add_relation(Relationship.create(
				people.make(state, "male", 90), "friend", 50, 0))
		r.person.alive = false
		r.died_at = died_at
		r.person.first_name = "Dead%d" % died_at
	life.show_state(state)
	life.show_tab(1, false)
	var page := life.get_node("%PeoplePage") as PeoplePage
	var memory := _people_section(page, "In memory")
	assert_string_starts_with(_row_name(memory[0]), "Dead9", "newest death first")
	var all := PeoplePage.people_in(state, "In memory")
	assert_eq(all.size(), 7, "the rest is behind Show all")
	assert_eq(all[4].person.first_name, "Dead3")
	assert_eq(all[6].person.first_name, "Dead-2", "unknown death last")
	assert_false(_people_section(page, "Family").is_empty())


func test_person_sheet_shows_history() -> void:
	var main: Control = add_child_autofree(MAIN.instantiate())
	var life := _start_life_without_pending(main)
	GameManager.session.state.player.age = 10
	var mom := GameManager.session.state.living(["mother"])[0]
	life.person_selected.emit(mom.person.id)
	var history := _modal(life).get_node("%History") as Control
	assert_true(history.visible, "the section shows even before anything happened")
	assert_not_null(history.find_child("NoHistory", true, false), "nothing done with her yet")
	(_modal_buttons(life)[0] as Button).pressed.emit()  # Spend time together
	(_modal_buttons(life)[0] as Button).pressed.emit()  # OK, back on her sheet
	assert_null(history.find_child("NoHistory", true, false))
	assert_string_contains(_texts(history), "I spent quality time with %s." % mom.person.first_name,
			"what happened, not the button's name")
	mom.history[0]["text"] = ""  # an entry from an older save
	life.person_selected.emit(mom.person.id)
	assert_string_contains(_texts(history), "Spend time together")


func test_person_actions_share_one_height_and_leave_no_holes() -> void:
	var main: Control = add_child_autofree(MAIN.instantiate())
	var life := _start_life_without_pending(main)
	var state: GameState = GameManager.session.state
	state.player.age = 15
	var someone := GameManager.session.people.make(state, "female", 47)
	var teacher := state.add_relation(Relationship.create(someone, "teacher", 50, 15))
	life.person_selected.emit(teacher.person.id)
	for i in 6:
		await get_tree().process_frame
	var grid := _modal(life).get_node("%Choices") as ChoiceGrid
	var rows := {}
	for button: Button in _modal_buttons(life):
		var y := roundi(button.position.y)
		rows[y] = float(rows.get(y, 0.0)) + button.size.x
		assert_eq(button.size.y, (_modal_buttons(life)[0] as Button).size.y, button.accessibility_name)
	for y: int in rows:
		assert_gt(float(rows[y]), grid.size.x * 0.9, "no hole in the row at %d" % y)
	assert_false(_texts(grid).contains("check"), "short odds: " + _texts(grid))


func test_result_after_a_person_is_only_as_tall_as_its_words() -> void:
	var main: Control = add_child_autofree(MAIN.instantiate())
	var life := _start_life_without_pending(main)
	life.person_selected.emit(GameManager.session.state.living(["mother"])[0].person.id)
	await wait_process_frames(6)
	var panel := _modal(life).get_node("%Panel") as Control
	var person_height := panel.size.y
	_modal(life).show_result("They beamed.", "Success!")
	await wait_process_frames(6)
	assert_lt(panel.size.y, person_height * 0.6)


func test_long_action_with_a_chance_takes_a_whole_row() -> void:
	var grid := ChoiceGrid.new()
	add_child_autofree(grid)
	grid.paired = true
	var odds := {"text": "Charisma · 50/50", "mood": "risky"}
	var buttons: Array[Button] = []
	for action: Array in [["Chat", {}], ["Argue about a grade", odds], ["Spend time together", {}],
			["Compliment", odds], ["Argue", {}], ["Insult", {}], ["Break up", {}]]:
		var button := UiKit.choice(action[0], action[1], Icons.art_slot("chat", 24, 28),
				&"ChoiceButton", 52, false, true)
		(button.get_node("Margin/Content/Chevron") as Control).hide()
		buttons.append(button)
		grid.add_child(button)
	grid.split = 4
	grid.size = Vector2(Palette.px(372), 0)
	await wait_process_frames(4)
	var whole := grid.size.x
	var wide: Array[String] = []
	for button in buttons:
		assert_eq(button.size.y, float(Palette.px(52)), button.accessibility_name)
		if button.size.x == whole:
			wide.append(button.accessibility_name)
	assert_eq(wide, ["Argue about a grade", "Compliment", "Break up"] as Array[String],
			"the long one, and the last of an odd group")
	assert_eq(buttons[0].position.y, buttons[2].position.y, "pairs close up around the long one")
	assert_eq(buttons[4].position.y, buttons[5].position.y, "the unkind ones start a row")


func test_family_tree_starts_with_the_family_before_me() -> void:
	var tree := (load("res://ui/family_tree.tscn") as PackedScene).instantiate() as FamilyTree
	add_child_autofree(tree)
	var main: Control = add_child_autofree(MAIN.instantiate())
	_start_life_without_pending(main)
	tree.show_tree(GameManager.family_tree())
	var texts := _texts(tree.get_node("%Entries"))
	assert_lt(texts.find("Grandparents · not played"), texts.find("Parents · not played"))
	assert_lt(texts.find("Parents · not played"), texts.find("Generation 1"))
	assert_string_contains(texts, "Mom's side · ")
	assert_string_contains(texts, "Dad · ")


func test_event_is_answered_on_the_card() -> void:
	var main: Control = add_child_autofree(MAIN.instantiate())
	var life := _start_life_without_pending(main)
	var state := GameManager.session.state
	_queue_choice_event()
	life.result_closed.emit()
	var card := _card(life)
	assert_true(card.needs_answer())
	assert_false(_modal(life).visible, "events don't open the popup")
	var age := state.player.age
	_press(life, "AgeUpButton")
	assert_eq(state.player.age, age, "not before it's answered")
	assert_true((life.get_node("%Toast") as Control).visible, "says why")
	var first := card.choices()[0]
	var label := first.accessibility_name
	first.pressed.emit()
	assert_false(card.needs_answer())
	if GameManager.session.is_over():
		assert_true(_modal(life).visible, "the last outcome leads to the obituary")
		return
	assert_false(_modal(life).visible, "the outcome stays on the card")
	var chosen := card.find_children("*", "RichTextLabel", true, false)[0] as RichTextLabel
	assert_string_contains(chosen.get_parsed_text(), label.get_slice(" (", 0))
	assert_eq(card.is_year_done(), not GameManager.session.has_pending())


func test_card_outcome_leads_to_the_next_event_and_is_not_told_twice() -> void:
	var main: Control = add_child_autofree(MAIN.instantiate())
	var life := _start_life_without_pending(main)
	_queue_choice_event()
	_queue_choice_event()
	life.result_closed.emit()
	var card := _card(life)
	assert_eq((life.get_node("%AgeUpButton") as Control).theme_type_variation, &"AgeUpButton",
			"pale while the card waits")
	assert_string_contains(_texts(card), "Event 1 of 2")
	card.choices()[0].pressed.emit()
	if not GameManager.session.has_pending():
		pass_test("the answer took the second event with it")
		return
	await wait_process_frames(2)
	var told := card.told()
	for line in _texts(life.get_node("%FeedList")).split("\n"):
		assert_does_not_have(told, line, "the log leaves out what the card tells")
	(card.find_children("*", "Button", true, false)[0] as Button).pressed.emit()
	assert_true(card.needs_answer(), "Next event")
	life.show_card("quiet", {"title": "a", "note": "b"})
	assert_eq((life.get_node("%AgeUpButton") as Control).theme_type_variation, &"AgeUpReady",
			"solid once the year is done")


func test_age_up_on_an_answered_card_goes_to_the_next_event() -> void:
	var main: Control = add_child_autofree(MAIN.instantiate())
	var life := _start_life_without_pending(main)
	_queue_choice_event()
	_queue_choice_event()
	life.result_closed.emit()
	_card(life).choices()[0].pressed.emit()
	if not GameManager.session.has_pending():
		pass_test("the answer took the second event with it")
		return
	var age := GameManager.session.state.player.age
	_press(life, "AgeUpButton")
	assert_eq(GameManager.session.state.player.age, age)
	assert_true(_card(life).needs_answer(), "the next one shows")


func test_notice_is_acknowledged_on_the_card() -> void:
	var main: Control = add_child_autofree(MAIN.instantiate())
	var life := _start_life_without_pending(main)
	var session: LifeSession = GameManager.session
	var before := session.snapshot()
	var after := session.snapshot()
	(after["stats"] as Dictionary)["health"] = int((before["stats"] as Dictionary)["health"]) - 3
	main.call("_start_year")
	session.notices.assign([{"text": "It rained.", "target": 0, "before": before, "after": after}])
	life.result_closed.emit()
	var card := _card(life)
	assert_false(card.needs_answer(), "notices don't hold up Age Up")
	assert_string_contains(_texts(card), "It rained.")
	assert_string_contains(_texts(card), "Health −3")
	(card.find_children("*", "Button", true, false)[0] as Button).pressed.emit()
	assert_string_contains(_texts(card), "Added to your life log")


func test_new_stage_and_holding_show_a_recap() -> void:
	var main: Control = add_child_autofree(MAIN.instantiate())
	var life := _start_life_without_pending(main)
	var state := GameManager.session.state
	state.player.age = 12
	main.set("_birthday", {})
	_press(life, "AgeUpButton")
	if not _screen(main) is LifeScreen:
		return
	assert_true(life.is_recap_open(), "13 starts a new stage")
	assert_string_contains(_texts(life), "Your year at 12")
	assert_true(main.call("handle_back"), "back closes it")
	assert_false(life.is_recap_open())
	main.set("_hold_start", GameManager.session.snapshot().merged({"age": 10, "log": 0}))
	life.hold_ended.emit(10)
	assert_true(life.is_recap_open())
	assert_string_contains(_texts(life), "3 years passed · ages 10–13")


func test_the_recap_has_a_picture_for_each_moment() -> void:
	var main: Control = add_child_autofree(MAIN.instantiate())
	_start_life_without_pending(main)
	var state := GameManager.session.state
	var friend := state.relations[0]
	var since := state.log_dropped + state.life_log.size()
	var photos: Array[Control] = main.call("_moments", since)
	assert_eq(photos.size(), 0, "never an empty one")
	state.log_with({"person": friend.person.id}, "We met.")
	state.log_entry("For my birthday, Ann gave me a pen. Also socks.")
	photos = main.call("_moments", since)
	assert_eq(photos.size(), 2)
	assert_eq((photos[1].find_children("*", "Label", true, false)[0] as Label).text,
			"Ann gave me a pen")
	_free_all(photos)
	state.log_with({"art": "home"}, "I moved.")
	state.log_entry("Milestone: One (+1 PP)", "milestone")
	state.log_entry("Milestone: Two (+1 PP)", "milestone")
	state.log_entry("The world went on.", "news")
	photos = main.call("_moments", since)
	var words: Array = photos.map(func(photo: Control) -> String:
		return (photo.find_children("*", "Label", true, false)[0] as Label).text)
	assert_eq(words, ["We met", "I moved", "Two (+1 PP)"], "one medal, in the order they happened")
	_free_all(photos)
	var gone := MomentPhoto.picture(state, {"age": 1, "text": "Hm.", "person": 99999})
	assert_true(gone.has_meta("on_edge"), "me, when I've lost touch with them")
	gone.free()


func test_page_turns_only_with_motion() -> void:
	var main: Control = add_child_autofree(MAIN.instantiate())
	var life := _start_life_without_pending(main)
	var turns := func() -> int:
		return life.get_children().filter(func(n: Node) -> bool: return n is PageTurn).size()
	var calm := Settings.reduce_motion
	Settings.reduce_motion = true
	life.show_turned(5, [] as Array[Dictionary])
	assert_eq(turns.call(), 0, "still with reduced motion")
	Settings.reduce_motion = false
	life.show_turned(6, [] as Array[Dictionary])
	assert_eq(turns.call(), 1)
	life.show_turned(7, [] as Array[Dictionary])
	await wait_process_frames(1)
	assert_eq(turns.call(), 1, "a faster year replaces the page still turning")
	var turn := life.get_children().filter(func(n: Node) -> bool: return n is PageTurn)[0] as Node
	assert_lt(turn.get_index(), (life.get_node("%EventModal") as Node).get_index(),
			"an outcome opened meanwhile stays on top")
	Settings.reduce_motion = calm


func test_age_up_arrow_hops_once_the_year_is_done() -> void:
	var main: Control = add_child_autofree(MAIN.instantiate())
	var life := _start_life_without_pending(main)
	var calm := Settings.reduce_motion
	Settings.reduce_motion = false
	life.show_card("quiet", {"title": "a", "note": "b"})
	assert_not_null(life.get("_nudge"))
	_queue_choice_event()
	life.result_closed.emit()
	assert_null(life.get("_nudge"), "still while an event waits")
	Settings.reduce_motion = true
	life.show_card("quiet", {"title": "a", "note": "b"})
	assert_null(life.get("_nudge"))
	Settings.reduce_motion = calm


func test_tab_icons_have_their_art_and_move_when_open() -> void:
	for icon: String in TabIcon.LAYERS:
		for layer: Array in TabIcon.LAYERS[icon]:
			assert_true(ResourceLoader.exists(Icons.ART_DIR % layer[0]), "art for %s" % layer[0])
	assert_eq(TabIcon.sample([0.2, 1, 0.4, 3], 0.0), 1.0, "held before")
	assert_eq(TabIcon.sample([0.2, 1, 0.4, 3], 0.9), 3.0, "held after")
	assert_almost_eq(TabIcon.sample([0.2, 1, 0.4, 3], 0.3), 2.0, 0.01)


func test_recent_row_does_the_last_thing_again() -> void:
	var main: Control = add_child_autofree(MAIN.instantiate())
	var life := _start_life_without_pending(main)
	var state: GameState = GameManager.session.state
	state.player.age = 10
	var mom := state.living(["mother"])[0]
	GameManager.interact(mom.person.id, "compliment")
	main.call("_refresh")
	life.show_tab(1, false)
	var row := life.get_node("%PeoplePage/%List").get_node("Recent%d" % mom.person.id)
	var again := row.get_node("Again") as Button
	assert_eq(again.accessibility_name, "Compliment again, %s" % mom.person.first_name)
	assert_gte(again.get_combined_minimum_size().y, float(Palette.px(48)))
	again.pressed.emit()
	assert_eq(mom.interactions_this_year, 2, "done again")
	assert_eq(mom.history[0]["id"], "compliment")
	(_modal_buttons(life)[0] as Button).pressed.emit()  # Continue
	assert_false(_modal(life).visible, "back on the page, not in the sheet")


func test_person_sheet_offers_the_last_thing_at_the_bottom() -> void:
	var main: Control = add_child_autofree(MAIN.instantiate())
	var life := _start_life_without_pending(main)
	var state: GameState = GameManager.session.state
	state.player.age = 20
	state.player.money = 100000
	var mom := state.living(["mother"])[0]
	var bar := _modal(life).get_node("%Again") as Button
	life.person_selected.emit(mom.person.id)
	assert_false(bar.visible, "nothing done yet")
	GameManager.interact(mom.person.id, "spend_time")
	life.person_selected.emit(mom.person.id)
	assert_true(bar.visible)
	assert_string_contains(_texts(bar), "Spend time together again")
	assert_string_contains(_texts(bar), "Last time: this year")
	bar.pressed.emit()
	assert_eq(mom.interactions_this_year, 2)
	assert_false(bar.visible, "not on the result")
	(_modal_buttons(life)[0] as Button).pressed.emit()  # Continue
	assert_true(bar.visible, "back in the sheet")
	GameManager.interact(mom.person.id, "insult")
	life.person_selected.emit(mom.person.id)
	assert_string_contains(_texts(bar), "Chat")
	assert_false(_texts(bar).contains("again"), "never offers to insult again")
	assert_string_contains(_texts(bar), "Last time: Insult")
	GameManager.interact(mom.person.id, "gift_cheap")
	life.person_selected.emit(mom.person.id)
	assert_string_contains(_texts(bar), "Give a gift again")
	bar.pressed.emit()
	assert_eq(mom.interactions_this_year, 4, "the gift list opens, nothing is bought yet")
	assert_string_contains(_texts(_modal(life)), "A gift for %s" % mom.person.first_name)


func test_asked_for_money_stays_in_place_greyed_out() -> void:
	var main: Control = add_child_autofree(MAIN.instantiate())
	var life := _start_life_without_pending(main)
	var state: GameState = GameManager.session.state
	state.player.age = 20
	var mom := state.living(["mother"])[0]
	var ask: Button
	var place := Rect2()
	for closeness: int in [10, 45, 60, 73, 100]:  # whatever its odds said
		mom.closeness = closeness
		life.person_selected.emit(mom.person.id)
		await wait_process_frames(6)
		ask = _action_named(life, "Ask for money")
		if place.has_area():
			assert_eq(ask.get_rect(), place, "at %d" % closeness)
		place = ask.get_rect()
	ask.pressed.emit()
	assert_eq(mom.money_asked_age, 20)
	assert_false(_texts(_modal(life)).contains("Each visit counts"))
	(_modal_buttons(life)[0] as Button).pressed.emit()  # Continue
	await wait_process_frames(6)
	ask = _action_named(life, "Ask for money")
	assert_true(ask.disabled)
	assert_string_contains(_texts(ask), "Asked this year")
	assert_eq(ask.get_rect(), place)
	var bar := _modal(life).get_node("%Again") as Button
	assert_string_contains(_texts(bar), "Chat")
	assert_false(_texts(bar).contains("again"), "can't ask again this year")
	assert_true((main.call("_repeat_option") as Dictionary).is_empty(), "nor repeat it")


func test_every_person_sheet_is_as_tall() -> void:
	var main: Control = add_child_autofree(MAIN.instantiate())
	var life := _start_life_without_pending(main)
	var state: GameState = GameManager.session.state
	state.player.age = 20
	var heights: Array[float] = []
	for kind: String in ["mother", "father"]:
		var r := state.living([kind])[0]
		GameManager.interact(r.person.id, "spend_time")
		life.person_selected.emit(r.person.id)
		await wait_process_frames(8)
		heights.append((_modal(life).get_node("%Panel") as Control).size.y)
	assert_almost_eq(heights[1], heights[0], 2.0, "also when opened over another one")
	assert_gt(heights[0], life.size.y * 0.7)


func test_swiping_the_card_looks_back_at_events() -> void:
	var main: Control = add_child_autofree(MAIN.instantiate())
	var life := _start_life_without_pending(main)
	Settings.reduce_motion = true
	var state: GameState = GameManager.session.state
	state.player.age = 12
	for i in 2:
		state.remember_event({"age": 10 + i, "text": "Question %d" % i, "name": "", "relation": "",
				"choice": "Yes", "outcome": "Outcome %d" % i, "tag": "", "good": true,
				"chips": [{"kind": "positive", "text": "Happy +4"}] as Array[Dictionary]})
	life.show_state(state)
	await wait_process_frames(4)
	var card := life.get_node("%EventCard") as EventCard
	var year := life.get_node("%YearLabel") as Label
	var log_all := life.get_node("%LogAll") as Button
	var now := _texts(card)
	var height := card.size.y
	_swipe(life, card, -200)
	assert_eq(_texts(card), now, "nothing after now")
	_swipe(life, card, 20)
	assert_eq(_texts(card), now, "too short")
	_swipe(life, card, 200)
	assert_string_contains(_texts(card), "Outcome 1")
	assert_eq(year.text, "Age 11 · last year")
	assert_eq(log_all.text, "Now")
	assert_true(card.find_children("*", "Button", true, false).is_empty(), "only to read")
	_swipe(life, card, 200)
	_swipe(life, card, 200)
	assert_string_contains(_texts(card), "Question 0", "the oldest stays")
	assert_eq(year.text, "Age 10 · 2 years ago")
	_swipe(life, card, -200)
	assert_string_contains(_texts(card), "Question 1")
	log_all.pressed.emit()
	await wait_process_frames(3)
	assert_eq(_texts(card), now)
	assert_eq(year.text, "Age 12")
	assert_eq(log_all.text, "See all")
	assert_eq(card.size.y, height)
	assert_false(_modal(life).visible, "Now doesn't open the log")
	_swipe(life, card, 200)
	life.show_tab(1, false)
	life.show_tab(0, false)
	assert_eq(_texts(card), now, "Life opens on this year again")
	assert_eq(year.text, "Age 12")
	Settings.reduce_motion = false
	life.call("_look_at", 1)
	card.drag_words(-5.0)  # caught before the words changed
	assert_string_contains(_texts(card), "Question 1")
	Settings.reduce_motion = true


func test_age_up_while_looking_back_returns_to_the_waiting_event() -> void:
	var main: Control = add_child_autofree(MAIN.instantiate())
	_press(_screen(main), "NewLifeButton")
	Settings.reduce_motion = true
	var life := _screen(main) as LifeScreen
	var state: GameState = GameManager.session.state
	var steps := 0
	while steps < 400 and not (life.needs_answer() and not _modal(life).visible
			and state.past_events.size() > 1):
		_step(life)
		steps += 1
	var card := life.get_node("%EventCard") as EventCard
	var question := _texts(card)
	var age := state.player.age
	life.call("_look_at", 1)
	assert_ne(_texts(card), question)
	assert_true(life.needs_answer(), "still waiting")
	life.age_up_requested.emit()
	assert_eq(state.player.age, age)
	assert_eq(_texts(card), question, "back at the question")


func test_recent_row_shows_a_price_once() -> void:
	var main: Control = add_child_autofree(MAIN.instantiate())
	var life := _start_life_without_pending(main)
	var state: GameState = GameManager.session.state
	state.player.age = 25
	state.player.money = 1000000
	var people := People.new()
	people.load_names("res://data/names.json")
	var love := state.add_relation(Relationship.create(people.make(state, "female", 25), "partner",
			60, 20))
	GameManager.interact(love.person.id, "gift")
	main.call("_refresh")
	life.show_tab(1, false)
	var list := life.get_node("%PeoplePage").get_node("%List")
	var row := "Recent%d" % love.person.id
	var texts := _texts(list.get_node(row))
	assert_lte(texts.count(TextFormat.currency_symbol), 1, texts)
	assert_string_contains(texts, "Thoughtful gift · this year")
	state.player.money = 0  # can't pay: Chat, still without the price
	main.call("_refresh")
	await wait_process_frames(2)
	texts = _texts(list.get_node(row))
	assert_eq(texts.count(TextFormat.currency_symbol), 0, texts)
	assert_string_contains(texts, "Chat")
	life.person_selected.emit(love.person.id)
	assert_eq(_texts(_modal(life).get_node("%Again")).count(TextFormat.currency_symbol), 0)


func test_swiping_from_an_answer_does_not_pick_it() -> void:
	var main: Control = add_child_autofree(MAIN.instantiate())
	var life := _start_life_without_pending(main)
	Settings.reduce_motion = true
	var state: GameState = GameManager.session.state
	state.remember_event({"age": 0, "text": "Before", "name": "", "relation": "", "choice": "Yes",
			"outcome": "", "tag": "", "good": true, "chips": [] as Array[Dictionary]})
	life.show_card("event", {"event": {"text": "Now?", "total": 1,
			"choices": [{"label": "Yes"}, {"label": "No"}]}})
	await wait_process_frames(4)
	var picked: Array[int] = []
	life.answer_made.disconnect(Callable(main, "_on_answer"))  # not a real event
	life.answer_made.connect(func(index: int) -> void: picked.append(index))
	var card := life.get_node("%EventCard") as EventCard
	var at := card.choices()[1].get_global_rect().get_center()
	_touch(at, [Vector2(-90, 0), Vector2(-200, 0)])
	assert_eq(picked, [] as Array[int], "nothing newer: springs back")
	assert_ne((card.choices()[1] as Button).get_draw_mode(), BaseButton.DRAW_PRESSED,
			"let go of")
	_touch(at, [Vector2(90, 0), Vector2(200, 0)])
	assert_eq(picked, [] as Array[int])
	assert_string_contains(_texts(card), "Before")
	_touch(at, [Vector2(-90, 0), Vector2(-200, 0)])
	assert_string_contains(_texts(card), "Now?")
	await wait_process_frames(4)
	_touch(card.choices()[1].get_global_rect().get_center(), [])
	assert_eq(picked, [1] as Array[int], "a tap right after still answers")


# A press, moves (from the press) and a release through the viewport, like a finger.
func _touch(at: Vector2, moves: Array[Vector2]) -> void:
	var to_screen := get_viewport().get_final_transform()
	var press := InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_LEFT
	press.button_mask = MOUSE_BUTTON_MASK_LEFT
	press.pressed = true
	press.position = to_screen * at
	get_viewport().push_input(press)
	var last := at
	for move in moves:
		last = at + move
		var motion := InputEventMouseMotion.new()
		motion.button_mask = MOUSE_BUTTON_MASK_LEFT
		motion.position = to_screen * last
		get_viewport().push_input(motion)
	var release := InputEventMouseButton.new()
	release.button_index = MOUSE_BUTTON_LEFT
	release.position = to_screen * last
	get_viewport().push_input(release)


func test_an_answer_can_be_looked_back_at_later() -> void:
	var main: Control = add_child_autofree(MAIN.instantiate())
	_press(_screen(main), "NewLifeButton")
	var life := _screen(main) as LifeScreen
	Settings.reduce_motion = true
	var steps := 0
	while GameManager.session.state.past_events.size() < 2 and steps < 400:
		_step(_screen(main))
		steps += 1
	var state: GameState = GameManager.session.state
	assert_gte(state.past_events.size(), 2)
	var shown: Array[Dictionary] = life.call("_past")
	assert_eq(shown.size(), state.past_events.size() - 1, "the last one is still on the card")
	var saved := SaveIO.load_state(TEST_SAVE)
	assert_eq(saved.past_events, state.past_events)


# A sideways drag over the event card, in viewport px.
func _swipe(life: LifeScreen, card: EventCard, distance: float) -> void:
	var at := card.get_global_rect().get_center()
	var press := InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_LEFT
	press.pressed = true
	press.position = at
	life._input(press)
	for part: float in [0.5, 1.0]:
		var motion := InputEventMouseMotion.new()
		motion.position = at + Vector2(distance * part, 0)
		life._input(motion)
	var release := press.duplicate() as InputEventMouseButton
	release.pressed = false
	release.position = at + Vector2(distance, 0)
	life._input(release)


func test_full_log_puts_the_latest_line_on_top() -> void:
	var main: Control = add_child_autofree(MAIN.instantiate())
	var life := _start_life_without_pending(main)
	var state: GameState = GameManager.session.state
	state.log_entry("First this year.")
	state.log_entry("Just now.")
	life.log_requested.emit()
	var texts := _texts(_modal(life).get_node("%Details"))
	assert_lt(texts.find("Just now."), texts.find("First this year."))
	assert_gt(texts.find("First this year."), -1)


func test_life_log_shows_on_the_page_and_in_full() -> void:
	var main: Control = add_child_autofree(MAIN.instantiate())
	var life := _start_life_without_pending(main)
	var state := GameManager.session.state
	for i in 10:
		state.log_entry("Line %d." % i)
	life.show_state(state)
	var rows := life.get_node("%FeedList") as Control
	await wait_process_frames(1)
	assert_string_contains(_texts(rows), "Line 9.")
	assert_lte(rows.get_child_count(), LifeScreen.LOG_ROWS)
	_press(life, "LogAll")
	assert_true(_modal(life).visible)
	assert_string_contains(_texts(_modal(life)), "Line 0.")
	_tap_outside(life)
	assert_false(_modal(life).visible)


func test_world_news_is_one_tap_away_and_marked_until_read() -> void:
	var main: Control = add_child_autofree(MAIN.instantiate())
	var life := _start_life_without_pending(main)
	Settings.reduce_motion = true
	var state := GameManager.session.state
	state.life_log.clear()
	state.player.age = 30
	life.show_state(state)
	var button := life.get_node("%NewsButton") as Button
	assert_false(button.visible, "no headlines yet")
	state.life_log.append({"age": 28, "text": "An old headline.", "kind": "news"})
	state.log_entry("A town elects a cat as mayor. It naps a lot.", "news",
			{"happiness": -8, "health": 0})
	life.show_state(state)
	await wait_process_frames(3)
	assert_true(button.visible)
	assert_eq(button.accessibility_name, "World news, 1 new")
	assert_gte(minf(button.size.x, button.size.y), float(Palette.px(48)))
	var room := life.get_node("%Room") as RoomScene
	var tag := room.get_node("NewsTag") as Button
	assert_true(tag.visible)
	assert_string_contains(_texts(tag), "A town elects a cat as mayor.")
	assert_false(_texts(tag).contains("naps"))
	for headline: String in ["Short.", "A very long headline " + "that goes on ".repeat(9)]:
		room.set_news(headline)
		room.resized.emit()
		await wait_process_frames(2)
		assert_gte(minf(tag.size.x, tag.size.y), float(Palette.px(48)), headline)
		assert_lte(tag.get_rect().end.x, room.size.x, headline)
	room.set_news("A town elects a cat as mayor.")
	room.show_turned(30, [])
	assert_false(tag.visible, "waits for the birthday tag")
	room.clear_turned()
	assert_true(tag.visible)
	room._process(RoomScene.NEWS_SECONDS - 1.0)
	assert_true(tag.visible)
	room._process(1.1)
	assert_false(tag.visible, "gone after a while")
	life.update_news()
	room.clear_turned()
	assert_false(tag.visible, "and stays away this year")
	assert_eq(button.accessibility_name, "World news, 1 new", "still unread")
	room.show_turned(31, [])
	room.clear_turned()
	assert_true(tag.visible, "a new year shows it again")
	tag.pressed.emit()
	assert_true(_modal(life).visible)
	var texts := _texts(_modal(life))
	for part: String in ["World news", "This year", "It naps a lot.", "Happy −8",
			"Earlier in my life", "An old headline.", "Age 28", str(state.year - 2)]:
		assert_string_contains(texts, part)
	assert_false(texts.contains("Health"), "nothing changed there")
	await wait_process_frames(2)
	assert_false(tag.visible, "read")
	assert_eq(button.accessibility_name, "World news")
	_tap_outside(life)
	assert_false(_modal(life).visible)
	_press(life, "NewsButton")
	assert_true(_modal(life).visible, "still there to read again")
	for i in 30:
		state.life_log.push_front({"age": 1, "text": "Headline %d." % i, "kind": "news"})
	var fade := _modal(life).get_node("%Fade") as Control
	for i in 2:
		life.news_requested.emit()
		await wait_process_frames(4)
		assert_true(fade.visible, "more to scroll to, opening %d" % i)
	life.log_requested.emit()
	await wait_process_frames(4)
	assert_false(fade.visible, "only on the news and people")
	assert_eq(GameState.from_dict(state.to_dict()).world.news_read_age, 30)


func test_sheet_scrolls_when_choices_run_past_the_cap() -> void:
	var main: Control = add_child_autofree(MAIN.instantiate())
	var life := _start_life_without_pending(main)
	var labels: Array[String] = []
	for i in 30:
		labels.append("Choice %d" % i)
	_modal(life).show_event("Pick one.", labels)
	await get_tree().process_frame
	await get_tree().process_frame
	var panel := _modal(life).get_node("%Panel") as Control
	var limit := life.get_viewport_rect().size.y * EventModal.SHEET_MAX_SHARE
	assert_lt(panel.get_combined_minimum_size().y, limit + 1.0)
	var scroll := _modal(life).get_node("%ChoicesScroll") as ScrollContainer
	assert_lt(scroll.custom_minimum_size.y,
			(_modal(life).get_node("%ChoicesBox") as Control).get_combined_minimum_size().y)


func test_person_sheet_shows_every_action() -> void:
	var main: Control = add_child_autofree(MAIN.instantiate())
	var life := _start_life_without_pending(main)
	var state: GameState = GameManager.session.state
	state.player.age = 34
	life.person_selected.emit(state.living(["mother"] as Array[String])[0].person.id)
	for i in 6:
		await get_tree().process_frame
	var panel := _modal(life).get_node("%Panel") as Control
	var scroll := _modal(life).get_node("%ChoicesScroll") as ScrollContainer
	var needed := (_modal(life).get_node("%ChoicesBox") as Control).get_combined_minimum_size().y
	var limit := life.get_viewport_rect().size.y * EventModal.PERSON_MAX_SHARE
	assert_true(scroll.size.y >= needed - 1.0 or panel.size.y >= limit - 2.0,
			"list %d of %d, sheet %d of %d" % [scroll.size.y, needed, panel.size.y, limit])


func test_activity_groups_keep_the_design_order() -> void:
	var page := (load("res://ui/activities_page.tscn") as PackedScene).instantiate() as ActivitiesPage
	add_child_autofree(page)
	var rows: Array[Dictionary] = [{"id": "hobbies", "label": "Hobbies"}, {"id": "crime", "label": "Crime"},
			{"id": "meet", "label": "Meet"}, {"id": "doctor", "label": "Doctor"}]
	page.show_activities(rows)
	assert_eq(_group_names(page), ["Group_people", "Group_pace", "Group_money", "Group_body"])
	page.show_activities(rows, true)
	assert_eq(_group_names(page), ["Group_pace", "Group_people", "Group_money", "Group_body"])


func _group_names(page: ActivitiesPage) -> Array:
	return page.get_node("%List").get_children().filter(func(section: Node) -> bool:
		return not section.is_queued_for_deletion()).map(func(section: Node) -> String:
			return section.name)


func test_my_portrait_matches_my_stage() -> void:
	var me := LifeCharacter.new()
	me.gender = "female"
	me.age = 38
	var look := Portrait.look(me, true)
	assert_true(look["glasses"], "glasses from midlife, as in the room")
	assert_eq(look["coat"], Skins.DATA["midlife"]["light"]["accent"])
	assert_ne(look["hair"], Portrait.look(me)["hair"], "greying")


func test_every_hobby_has_its_own_icon() -> void:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/hobbies.json"))
	var hobbies: Array = data["hobbies"]
	for hobby: Dictionary in hobbies:
		var icon := String(Icons.HOBBIES.get(hobby["id"], ""))
		assert_true(ResourceLoader.exists(Icons.ART_DIR % icon), String(hobby["id"]))


func test_activity_meet_people() -> void:
	var main: Control = add_child_autofree(MAIN.instantiate())
	var life := _start_life_without_pending(main)
	GameManager.session.state.player.age = 20
	life.show_state(GameManager.session.state)
	var log_size := GameManager.session.state.life_log.size()
	life.activity_selected.emit("meet")
	var buttons := _modal_buttons(life)
	assert_eq(_label_of(buttons[-1]), "Strike up a conversation")
	(buttons[0] as Button).pressed.emit()
	assert_eq(GameManager.session.state.life_log.size(), log_size + 1, "result logged")
	(_modal_buttons(life)[0] as Button).pressed.emit()  # OK
	assert_eq(_modal_buttons(life).size(), buttons.size(), "back on the sheet")
	(_modal_buttons(life)[0] as Button).pressed.emit()
	assert_eq(GameManager.session.state.life_log.size(), log_size + 2, "and again")


func test_repeat_pill_redoes_last_activity() -> void:
	var main: Control = add_child_autofree(MAIN.instantiate())
	var life := _start_life_without_pending(main)
	var repeat := life.get_node("%RepeatButton") as Button
	GameManager.session.state.player.age = 20
	assert_false(repeat.visible, "nothing to repeat yet")
	life.activity_selected.emit("meet")
	var label := _label_of(_modal_buttons(life)[0])
	(_modal_buttons(life)[0] as Button).pressed.emit()
	(_modal_buttons(life)[0] as Button).pressed.emit()  # OK
	_tap_outside(life)
	life.show_tab(0)
	assert_true(repeat.visible)
	assert_eq(repeat.text, "Repeat: " + label)
	var log_size := GameManager.session.state.life_log.size()
	repeat.pressed.emit()
	assert_eq(GameManager.session.state.life_log.size(), log_size + 1, "done again")
	(_modal_buttons(life)[0] as Button).pressed.emit()  # OK
	assert_false(_modal(life).visible)
	life.show_tab(4)
	assert_false(repeat.visible, "Life tab only")


func test_holding_age_up_keeps_ageing_until_an_event() -> void:
	var main: Control = add_child_autofree(MAIN.instantiate())
	var life := _start_life_without_pending(main)
	var age_up := life.get_node("%AgeUpButton") as Button
	var start := GameManager.session.state.player.age
	age_up.toggle_mode = true  # lets the test hold the button down
	age_up.button_pressed = true
	life.call("_on_age_up_down")
	for i in 40:
		if not _screen(main) is LifeScreen or life.needs_answer() or not life.is_holding_age_up():
			break
		life.call("_on_hold_tick")
		assert_false(life.is_recap_open(), "no birthday screens while held")
	assert_gt(GameManager.session.state.player.age, start, "aged while held")
	if not _screen(main) is LifeScreen:
		return
	if life.needs_answer():
		var age := GameManager.session.state.player.age
		life.call("_on_hold_tick")
		assert_eq(GameManager.session.state.player.age, age, "stops at an event")
	age_up.button_pressed = false
	age_up.button_up.emit()
	assert_false(life.is_holding_age_up())


func test_stat_change_shows_a_badge() -> void:
	var main: Control = add_child_autofree(MAIN.instantiate())
	var life := _start_life_without_pending(main)
	var p := GameManager.session.state.player
	p.set_stat("health", 50)
	life.show_state(GameManager.session.state)
	p.set_stat("health", 57)
	life.show_state(GameManager.session.state)
	assert_true(_texts(life).split("\n").has("+7"), "gain badge")
	p.set_stat("health", 52)
	life.show_state(GameManager.session.state)
	assert_true(_texts(life).split("\n").has("−5"), "loss badge")


func test_family_tree_back_returns_to_people() -> void:
	var main: Control = add_child_autofree(MAIN.instantiate())
	var life := _start_life_without_pending(main)
	_press(life, "PeopleTab")
	(life.get_node("%PeoplePage").find_child("FamilyTreeLink", true, false) as Button).pressed.emit()
	assert_is(_screen(main), FamilyTree)
	(_screen(main) as FamilyTree).back_requested.emit()
	assert_is(_screen(main), LifeScreen)
	assert_eq((_screen(main) as LifeScreen).current_tab(), 1)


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
	life.show_tab(2, false)
	assert_has(_work_button_labels(life), "Find a job")
	var log_size := state.life_log.size()
	life.work_action_selected.emit("find_job")
	var buttons := _modal_buttons(life)
	assert_gt(buttons.size(), 1, "at least one job listed")
	assert_string_contains(_label_of(buttons[0]), "suits me")
	assert_string_contains(_texts(buttons[0]), "★")
	var options := GameManager.session.work_options("find_job")
	assert_eq(buttons.size(), options.size(), "headings are not buttons")
	await wait_process_frames(4)
	var bar := (_modal(life).get_node("%ChoicesScroll") as ScrollContainer).get_v_scroll_bar()
	assert_eq((_modal(life).get_node("%Fade") as Control).visible,
			bar.max_value > bar.page + 1.0, "fades out when there is more")
	assert_string_contains(_texts(_modal(life)), "Full time")
	assert_string_contains(_texts(_modal(life)), "Part time")
	_tap_outside(life)
	assert_false(_modal(life).visible, "closes without applying")
	assert_true(state.applications.is_empty())
	life.work_action_selected.emit("find_job")
	(_modal_buttons(life)[-1] as Button).pressed.emit()
	assert_eq(state.applications, [options[-1]["id"]], "the row tapped, below both headings")
	assert_eq(state.life_log.size(), log_size + 1, "result logged")
	(_modal_buttons(life)[0] as Button).pressed.emit()  # OK
	assert_eq(_modal(life).visible, state.job == null, "back to the list, unless I've got it")


func test_studying_takes_one_tap_and_stamps_the_row() -> void:
	var main: Control = add_child_autofree(MAIN.instantiate())
	var life := _start_life_without_pending(main)
	var state := GameManager.session.state
	_go_to_school(main, 14, 50)
	var page := life.get_node("%WorkPage") as WorkPage
	var place := (page.get_node("%Rows").get_child(0) as Control).name
	var log_size := state.life_log.size()
	life.work_action_selected.emit("study")
	assert_false(_modal(life).visible, "no popup")
	assert_eq(state.life_log.size(), log_size + 1)
	assert_between(state.education.grades, 54, 58)
	var row := page.get_node("%Rows").get_child(0) as Button
	assert_ne(row.name, place)
	assert_eq(row.name, &"StudiedRow", "in the same place")
	assert_true(row.disabled)
	assert_not_null(row.find_child("InkStamp", true, false))
	assert_eq((page.get_node("%Meter").find_child("Gain", true, false) as Label).text,
			"+%d" % state.education.study_gain)
	life.work_action_selected.emit("study")
	assert_string_contains(_prompt(life), "already studied")
	assert_eq(state.life_log.size(), log_size + 1)


func test_final_exam_on_paper_ends_in_a_report_card() -> void:
	var main: Control = add_child_autofree(MAIN.instantiate())
	var life := _start_life_without_pending(main)
	var state := GameManager.session.state
	state.player.set_stat("smarts", 40)
	_go_to_school(main, 17, 50)
	var quiz := _start_final_exam(main, life)
	var hint := quiz.get_node("%HintButton") as Button
	hint.pressed.emit()
	assert_true(hint.disabled)
	var struck := quiz._paper.rows().filter(func(b: Button) -> bool: return b.disabled)
	assert_eq(struck.size(), 1, "one wrong answer struck out")
	assert_string_contains((struck[0] as Button).accessibility_name, "ruled out")
	assert_eq(quiz._paper.rows().size(), 4, "which stays in view")
	assert_null(quiz._paper.find_child("Score", true, false), "no mark before the first answer")
	for i in Study.EXAM_QUESTIONS:
		var correct := int((quiz._questions[i] as Dictionary)["correct"])
		quiz._paper.rows()[correct].pressed.emit()
		assert_eq((quiz._paper.find_child("Score", true, false) as Label).text, "%d/3" % (i + 1))
		assert_false((quiz.get_node("%WaitTimer") as Timer).is_stopped(), "moves on by itself")
		(quiz.get_node("%WaitTimer") as Timer).timeout.emit()
	assert_not_null(quiz.find_child("ReportCard", true, false))
	assert_eq(state.education.grades, 50, "nothing counts until the card is put away")
	_press(quiz, "NextButton")
	assert_null(quiz.get_parent(), "back at school")
	assert_false(_modal(life).visible, "the report card was the result")
	assert_eq(state.education.grades, 62)
	assert_eq(state.education.study_stamp, "exam:3")
	assert_string_contains(String(state.life_log[-1]["text"]), "3 out of 3")


func test_wrong_answer_waits_and_leaving_counts_as_books() -> void:
	var main: Control = add_child_autofree(MAIN.instantiate())
	var life := _start_life_without_pending(main)
	var state := GameManager.session.state
	state.player.set_stat("smarts", 10)
	_go_to_school(main, 17, 50)
	var quiz := _start_final_exam(main, life)
	assert_false((quiz.get_node("%HintButton") as Button).visible, "not smart enough for a hint")
	var correct := int((quiz._questions[0] as Dictionary)["correct"])
	quiz.answer((correct + 1) % 4)
	assert_true((quiz.get_node("%WaitTimer") as Timer).is_stopped())
	assert_string_contains((quiz.get_node("%Feedback") as Label).text, "Not quite. It was")
	assert_true(main.call("handle_back"), "asks first")
	assert_not_null(quiz.get_parent())
	assert_true(quiz._leave_sheet.visible)
	assert_true(main.call("handle_back"), "back again: keep going")
	assert_false(quiz._leave_sheet.visible)
	quiz.ask_to_leave()
	quiz._leave_sheet.choice_selected.emit(0)
	assert_null(quiz.get_parent())
	assert_eq(state.education.grades, 54)
	assert_eq(state.education.study_stamp, Study.STUDIED)


func test_leaving_stops_the_exam_from_moving_on() -> void:
	var main: Control = add_child_autofree(MAIN.instantiate())
	var life := _start_life_without_pending(main)
	_go_to_school(main, 17, 50)
	var quiz := _start_final_exam(main, life)
	var timer := quiz.get_node("%WaitTimer") as Timer
	quiz.answer(int((quiz._questions[0] as Dictionary)["correct"]))
	quiz.ask_to_leave()
	assert_true(timer.is_stopped(), "waits while I think about it")
	quiz._leave_sheet.choice_selected.emit(1)
	assert_false(timer.is_stopped(), "then goes on")
	_press(quiz, "NextButton")
	assert_true(timer.is_stopped(), "a tap doesn't skip a question")
	assert_eq(quiz._index, 1)


func test_choosing_a_course_applies_from_its_page_only() -> void:
	var main: Control = add_child_autofree(MAIN.instantiate())
	var life := _start_life_without_pending(main)
	var state := GameManager.session.state
	state.player.age = 18
	state.education.add_degree("high_school")
	state.education.grades = 100
	life.work_action_selected.emit("university")
	var buttons := _sheet_buttons(life)
	assert_eq(buttons.size(), 13, "the entrance exam and twelve courses")
	buttons[1].pressed.emit()
	assert_does_not_have(state.applications, "uni", "a tap only opens the course")
	buttons = _sheet_buttons(life)
	assert_eq(buttons.size(), 2)
	buttons[0].pressed.emit()
	assert_eq(_sheet_buttons(life).size(), 13, "back to the list")
	_sheet_buttons(life)[0].pressed.emit()
	var quiz := main.get_child(main.get_child_count() - 1) as QuizScreen
	assert_false((quiz.get_node("%LeaveButton") as Button).visible)
	assert_true(main.call("handle_back"))
	assert_not_null(quiz.get_parent(), "an entrance exam must be finished")
	quiz.finished.emit({"score": 4})
	assert_true(_modal(life).visible, "back at the courses")
	assert_not_null(_modal(life).find_child("ExamDone", true, false))
	buttons = _sheet_buttons(life)
	assert_eq(buttons.size(), 12, "the exam is over")
	buttons[1].pressed.emit()
	assert_true(main.call("handle_back"))
	assert_eq(_sheet_buttons(life).size(), 12, "back from a course goes to the list")
	_sheet_buttons(life)[1].pressed.emit()
	_sheet_buttons(life)[1].pressed.emit()
	assert_has(state.applications, "uni")
	assert_true(_modal(life).visible, "the answer")
	if state.education.stage == "university":
		assert_eq(state.education.major, "math", "the course I tapped, second in the list")


func _go_to_school(main: Control, age: int, grades: int) -> void:
	var state := GameManager.session.state
	state.player.age = age
	state.education.stage = "secondary"
	state.education.grades = grades
	main.call("_refresh")
	(main.get("_life") as LifeScreen).show_tab(2, false)


func _start_final_exam(main: Control, life: LifeScreen) -> QuizScreen:
	life.work_action_selected.emit("study")
	var buttons := _sheet_buttons(life)
	assert_eq(buttons.size(), 3, "the exam, the books or cancel")
	buttons[0].pressed.emit()
	assert_false(_modal(life).visible)
	var quiz := main.get_child(main.get_child_count() - 1) as QuizScreen
	assert_not_null(quiz, "exam shown over the life screen")
	return quiz


# Everything that can be tapped on an open sheet, top to bottom.
func _sheet_buttons(life: LifeScreen) -> Array[Button]:
	var out: Array[Button] = []
	for part: String in ["%Choices", "%Footer"]:
		var found := _modal(life).get_node(part).find_children("*", "Button", true, false)
		for button: Button in found:
			out.append(button)
	return out


func test_date_chat_plays_three_rounds() -> void:
	var main: Control = add_child_autofree(MAIN.instantiate())
	var life := _start_life_without_pending(main)
	var state := GameManager.session.state
	state.player.age = 25
	state.player.set_attr("charisma", 90)
	life.activity_selected.emit("date")
	var buttons := _modal_buttons(life)
	assert_eq(_label_of(buttons[2]), "Chat up a man (play)")
	(buttons[2] as Button).pressed.emit()
	var screen := main.get_child(main.get_child_count() - 1) as DateScreen
	assert_not_null(screen)
	assert_true((screen.get_node("%Interest") as Control).visible, "high charisma shows meter")
	assert_string_contains((screen.get_node("%Tell") as Label).text, "I notice")
	var log_size := state.life_log.size()
	for i in Dating.ROUNDS:
		(screen.get_node("%Lines").get_child(0) as Button).pressed.emit()
		assert_ne((screen.get_node("%Reaction") as Label).text, "")
		_press(screen, "NextButton")
	assert_null(screen.get_parent(), "date closed")
	var texts := state.life_log.slice(log_size).map(func(e: Dictionary) -> String:
		return e["text"])
	assert_true(texts.any(func(t: String) -> bool:
		return "together" in t or "nice meeting me" in t), "date result logged")
	assert_true(_modal(life).visible, "result shown")


func test_escape_grid_plays_to_freedom() -> void:
	var main: Control = add_child_autofree(MAIN.instantiate())
	var life := _start_life_without_pending(main)
	var state := GameManager.session.state
	state.player.age = 30
	state.legal.imprison(10)
	main.call("_apply_life_skin")
	assert_eq(Palette.skin, Skins.PRISON)
	life.activity_selected.emit("prison:escape")
	var buttons := _modal_buttons(life)
	assert_eq(_label_of(buttons[1]), "Sneak across the yard (play)")
	(buttons[1] as Button).pressed.emit()
	var screen := main.get_child(main.get_child_count() - 1) as EscapeScreen
	assert_not_null(screen)
	assert_eq(screen.get_node("%Grid").get_child_count(), EscapeGrid.COLS * EscapeGrid.ROWS)
	var yard: Dictionary = GameManager.session.current_minigame()
	var pos: Vector2i = yard["start"]
	for dir in EscapeGrid.solve(yard):
		if dir == Vector2i.ZERO:
			_press(screen, "WaitButton")
		else:
			pos += dir
			var tile := screen.get_node("%Grid").get_child(pos.y * EscapeGrid.COLS + pos.x)
			(tile as Button).pressed.emit()
	assert_true((screen.get_node("%DoneButton") as Button).visible)
	assert_string_contains((screen.get_node("%Status") as Label).text, "through the gap")
	_press(screen, "DoneButton")
	assert_null(screen.get_parent())
	assert_true(state.legal.fugitive)
	assert_true(_modal(life).visible, "result shown")
	assert_eq(Palette.skin, Skins.for_age(30), "out of prison, the room is mine again")
	assert_eq(LifeLook.room(state)["skin"], Palette.skin)
	life.result_closed.emit()
	assert_false("Another year inside" in _texts(_card(life)))


func test_after_parole_nothing_on_the_life_page_is_from_inside() -> void:
	var main: Control = add_child_autofree(MAIN.instantiate())
	var life := _start_life_without_pending(main)
	var state := GameManager.session.state
	state.player.age = 30
	for way: String in ["continue", "back", "outside"]:
		state.legal.imprison(10)
		main.call("_start_year")
		main.call("_refresh")
		main.call("_next_step")
		assert_string_contains(_texts(_card(life)), "Another year inside")
		life.show_tab(4, false)
		for i in 60:
			state.legal.behavior = Legal.MAX_BEHAVIOR
			state.legal.used_this_year.clear()
			life.activity_selected.emit("prison:parole")
			if state.legal.in_prison() and not life.is_showing_result():
				(_modal_buttons(life)[0] as Button).pressed.emit()
			if not state.legal.in_prison():
				break
			life.result_closed.emit()
		assert_false(state.legal.in_prison(), "parole at last")
		assert_true(life.is_showing_result())
		assert_eq(Palette.skin, Skins.for_age(30))
		match way:
			"continue":
				life.hide_modal()
				life.result_closed.emit()
			"back":
				main.call("_close_popup")
			"outside":
				_tap_outside(life)
		assert_false("Another year inside" in _texts(_card(life)), way)


func test_the_room_changes_on_the_day_of_the_verdict_and_of_parole() -> void:
	var main: Control = add_child_autofree(MAIN.instantiate())
	var life := _start_life_without_pending(main)
	var state := GameManager.session.state
	state.player.age = 30
	state.relations.clear()
	state.job = Job.new()
	state.legal.case = {"crime": Crimes.MURDER}
	main.call("_refresh")
	assert_eq(Palette.skin, Skins.for_age(30))
	main.call("_on_answer", 0)
	assert_true(state.legal.in_prison())
	assert_eq(Palette.skin, Skins.PRISON)
	assert_string_contains(_texts(_card(life)), "Guilty")
	main.call("_on_next_event")
	assert_string_contains(_texts(_card(life)), "Behind bars")
	assert_string_contains(_texts(_card(life)), "My job is gone")
	main.call("_on_answer", 0)
	state.legal.release()
	main.call("_refresh")
	assert_eq(Palette.skin, Skins.for_age(30))


func test_heist_planner_picks_then_rolls() -> void:
	var main: Control = add_child_autofree(MAIN.instantiate())
	var life := _start_life_without_pending(main)
	var state := GameManager.session.state
	state.player.age = 30
	state.player.money = 100000
	life.activity_selected.emit("crime")
	var buttons := _modal_buttons(life)
	var plan_button := buttons[-1] as Button
	assert_string_contains(_label_of(plan_button), "step by step (play)")
	plan_button.pressed.emit()
	var screen := main.get_child(main.get_child_count() - 1) as HeistScreen
	assert_not_null(screen)
	var pull := screen.get_node("%PullButton") as Button
	assert_true(pull.disabled, "needs every step")
	for name: String in ["crew_pros", "entry_insider", "tools_drill", "getaway_car"]:
		(screen.find_child(name, true, false) as Button).pressed.emit()
	assert_false(pull.disabled)
	(screen.find_child("Change_tools", true, false) as Button).pressed.emit()
	assert_null(screen.find_child("crew_pros", true, false), "one step open at a time")
	(screen.find_child("tools_hack", true, false) as Button).pressed.emit()
	assert_not_null(screen.find_child("Change_tools", true, false), "folded again")
	assert_string_contains((screen.get_node("%Summary") as Label).text, "Prep costs")
	var log_size := state.life_log.size()
	pull.pressed.emit()
	assert_null(screen.get_parent())
	var texts := state.life_log.slice(log_size).map(func(e: Dictionary) -> String:
		return e["text"])
	assert_true(texts.any(func(t: String) -> bool: return "getting ready" in t), "heist logged")
	assert_true(_modal(life).visible, "result shown")


func test_work_action_without_options_shows_prompt() -> void:
	var main: Control = add_child_autofree(MAIN.instantiate())
	var life := _start_life_without_pending(main)
	GameManager.session.state.player.age = 18
	GameManager.session.state.applications.append("uni")
	life.work_action_selected.emit("university")
	var buttons := _modal_buttons(life)
	assert_eq(buttons.size(), 1)
	assert_eq(_label_of(buttons[0]), "OK")
	assert_string_contains(_prompt(life), "already applied")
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
	assert_not_null(page.find_child("NetWorth", true, false))
	assert_false((page.get_node("%ArrangeLabel") as Control).visible)
	var children := page.get_node("%List").get_children()
	assert_eq(children.size(), 1)
	assert_eq((children[0] as Label).text, "Money stuff starts at 18.")


func test_every_money_action_has_an_icon() -> void:
	var main: Control = add_child_autofree(MAIN.instantiate())
	_start_life_without_pending(main)
	var state := GameManager.session.state
	state.player.age = 30
	state.player.money = 2_000_000
	var ids: Array[String] = []
	for a in GameManager.session.money_actions():
		ids.append(String(a["id"]))
	assert_gt(ids.size(), 3)
	for id in ids:
		assert_true(Icons.MONEY.has(id), "no icon for money action %s" % id)
	for id: String in Icons.MONEY:
		var icon: String = Icons.MONEY[id]
		assert_true(ResourceLoader.exists(Icons.ART_DIR % icon), "missing icon file %s" % icon)


func test_money_buy_home_logs_result() -> void:
	var main: Control = add_child_autofree(MAIN.instantiate())
	var life := _start_life_without_pending(main)
	var state := GameManager.session.state
	state.player.age = 30
	state.player.money = 2_000_000
	_refresh_money(life)
	life.show_tab(3, false)
	var labels := _money_button_labels(life)
	assert_eq(labels, ["Loans and debt", "My will", "Go on vacation", "Move away"])
	life.shop_picked.emit("kind:homes")
	assert_string_contains(_texts(_modal(life)), "Rent a place")
	assert_string_contains(_texts(_modal(life)), "Buy a home")
	life.modal_outside_pressed.emit()
	assert_eq((life.get_node("%BankLabel") as Label).text, TextFormat.money_short(2_000_000))
	var log_size := state.life_log.size()
	life.money_action_selected.emit("buy_home")
	var hoods := _shop_rows(life, "Hood_")
	assert_gt(hoods.size(), 1, "neighbourhoods listed first")
	for hood: Button in hoods:  # a copy of the box would keep the colours of another theme
		assert_false(hood.has_theme_stylebox_override("normal"), hood.name)
		assert_eq((hood.get_theme_stylebox("normal") as StyleBoxFlat).bg_color,
				((hoods[0] as Button).get_theme_stylebox("normal") as StyleBoxFlat).bg_color)
	(hoods[0] as Button).pressed.emit()  # opens that neighbourhood's homes
	var homes := _shop_rows(life, "Item_")
	assert_gt(homes.size(), 1, "at least one home listed")
	(homes[0] as Button).pressed.emit()
	assert_not_null(_modal(life).find_child("Celebration", true, false), "a purchase celebrates")
	assert_gt(state.life_log.size(), log_size, "result logged")
	assert_string_contains(String(state.life_log[log_size]["text"]), "I bought")
	# The rest are milestones this purchase earned (e.g. owning a home outright before 45).
	for entry: Dictionary in state.life_log.slice(log_size + 1):
		assert_string_contains(String(entry["text"]), "Milestone:")
	assert_not_null(state.home, "home bought")
	var money_page := life.get_node("%MoneyPage")
	assert_string_contains(_texts(money_page.get_node("%Have")), "1 home", "home listed")
	(_modal_buttons(life)[0] as Button).pressed.emit()  # OK
	if not GameManager.session.is_over() and not GameManager.session.has_pending():
		assert_false(_modal(life).visible)


func test_market_without_money_shows_why() -> void:
	var main: Control = add_child_autofree(MAIN.instantiate())
	var life := _start_life_without_pending(main)
	GameManager.session.state.player.age = 30
	GameManager.session.state.player.money = 0
	life.money_action_selected.emit("invest")
	(_modal(life).find_child("Company_blorp", true, false) as Button).pressed.emit()
	assert_string_contains(_texts(_modal(life)), "Not enough in the bank")
	life.modal_outside_pressed.emit()
	assert_false(_modal(life).visible)


func test_car_lot_shows_cars_out_of_reach_and_switches_to_loans() -> void:
	var main: Control = add_child_autofree(MAIN.instantiate())
	var life := _start_life_without_pending(main)
	var state := GameManager.session.state
	state.player.age = 30
	state.player.money = 20_000
	life.money_action_selected.emit("buy_car")
	var rows := _modal(life).find_children("Item_*", "Button", true, false)
	var locked := rows.filter(func(b: Node) -> bool: return (b as Button).disabled)
	assert_gt(locked.size(), 0, "dearer cars stay listed")
	assert_not_null((locked[0] as Node).find_child("ToGo", true, false), "with what's missing")
	var loan := _modal(life).find_child("Mode1", true, false) as Button
	assert_not_null(loan, "a Cash / Loan switch")
	loan.button_pressed = true
	loan.pressed.emit()
	var first := _shop_rows(life, "Item_")[0] as Button
	assert_string_contains(first.accessibility_name, "down, then")
	first.pressed.emit()
	assert_eq(state.cars.size(), 1, "bought on a loan")
	assert_true(_modal(life).is_result())
	assert_string_contains(_texts(_modal(life)), "New wheels!")


func test_obituary_shows_net_worth_and_heirs() -> void:
	var main: Control = add_child_autofree(MAIN.instantiate())
	_start_life_without_pending(main)
	GameManager.session.state.player.money = 250_000
	var obituary: Obituary = add_child_autofree(OBITUARY.instantiate())
	obituary.show_summary(GameManager.summary())
	var text := _texts(obituary)
	assert_string_contains(text, TextFormat.money_short(250_000) + "\nNet worth")
	assert_string_contains(text, "Heirs")


func test_obituary_shows_me_at_every_stage() -> void:
	for want: Array in [[1, 0], [8, 2], [34, 4], [81, 6]]:
		GameManager.new_life(13)
		var me := GameManager.session.state.player
		me.age = want[0]
		me.alive = false
		me.outfit = {"cut": "bun"}
		var obituary: Obituary = add_child_autofree(OBITUARY.instantiate())
		obituary.show_summary(GameManager.summary())
		var faces := obituary.get_node("%Faces") as Control
		assert_eq(faces.visible, int(want[1]) > 0)
		if faces.visible:
			assert_eq(faces.get_child_count(), want[1])
			assert_string_contains(_texts(faces), "At 2")
			assert_string_ends_with(_texts(faces).strip_edges(), str(want[0]))
	var now := GameManager.session.state.player
	assert_true(Obituary.at_age(now, 17).alive, "not in grey")
	assert_eq(Obituary.at_age(now, 17).outfit, {})
	assert_eq(Obituary.at_age(now, now.age).outfit, now.outfit)
	assert_false(now.alive)


func test_the_farewell_picture_has_what_i_had() -> void:
	GameManager.new_life(13)
	var state := GameManager.session.state
	assert_eq(LifeSummary.keepsakes(state), {})
	state.leisure.add_pet("cat", "Biscuit", 1, 15, 80)
	var child := Relationship.new()
	child.person = LifeCharacter.new()
	child.person.id = 9001
	child.kind = "child"
	state.add_relation(child)
	state.milestones_this_life.append({"id": "x", "name": "X", "tier": "gold", "reward": 1})
	assert_eq(LifeSummary.keepsakes(state), {"pet": "cat", "photo": true, "treasure": "trophy"})
	var obituary: Obituary = add_child_autofree(OBITUARY.instantiate())
	obituary.show_summary(GameManager.summary())
	var picture := obituary.get_node("%Farewell") as FarewellScene
	assert_eq((picture.get("_things") as Array).size(), 3)
	assert_string_contains(_texts(obituary.get_node("%ThingsBox")), "Biscuit\nThe family")
	var kinds: Array = (JSON.parse_string(FileAccess.get_file_as_string("res://data/pets.json"))
			as Dictionary)["kinds"]
	for kind: Dictionary in kinds:
		assert_not_null(Icons.art(kind["id"]), kind["id"])
	assert_eq(obituary.get_node("%MilestoneRows").get_child_count(), 2)


func test_what_i_earn_is_shown_once_and_stays_mine() -> void:
	var main: Control = add_child_autofree(MAIN.instantiate())
	_start_life_without_pending(main)
	var life := _screen(main) as LifeScreen
	var state := GameManager.session.state
	state.player.age = 30
	state.tally["cinema"] = 5
	state.count("served")
	GameManager.wear("cut", "bob")  # anything that saves
	assert_eq(ProfileManager.profile.clothes, ["cinema", "stripes"] as Array[String])
	main.call("_show_news_for_me")
	assert_string_contains(_texts(_modal(life)), "3D glasses")
	(_modal(life).find_child("PutOn", true, false) as Button).pressed.emit()
	assert_eq(state.player.outfit["glasses"], "cinema")
	assert_string_contains(_texts(_modal(life)), "A striped suit", "one after the other")
	(_modal(life).find_child("Later", true, false) as Button).pressed.emit()
	assert_false(life.is_modal_open())
	assert_false(state.player.outfit.has("top"))
	GameManager.new_life(5)
	assert_eq(GameManager.session.state.earned_clothes, ["cinema", "stripes"] as Array[String])
	state = GameManager.session.state
	state.player.age = 30
	state.tally["cinema"] = 7
	GameManager.wear("cut", "bob")
	assert_eq(GameManager.new_clothes, [] as Array[String], "once, ever")


func test_an_older_life_gets_its_clothes_without_a_fuss() -> void:
	GameManager.new_life(5)
	GameManager.session.state.player.age = 85
	assert_eq(SaveIO.save(GameManager.session.state, GameManager.save_path), OK)
	assert_true(GameManager.continue_life())
	assert_eq(GameManager.new_clothes, [] as Array[String])
	assert_eq(ProfileManager.profile.clothes, ["nightcap"] as Array[String])


func test_obituary_never_cuts_the_net_worth() -> void:
	GameManager.new_life(13)
	var summary := GameManager.summary()
	summary["net_worth"] = -14_773
	var symbol := TextFormat.currency_symbol
	TextFormat.currency_symbol = "COL$"
	var obituary: Obituary = add_child_autofree(OBITUARY.instantiate())
	obituary.show_summary(summary)
	TextFormat.currency_symbol = symbol
	await wait_process_frames(2)
	var stats := obituary.get_node("%Stats") as Control
	for label: Label in stats.find_children("*", "Label", true, false):
		assert_gte(label.size.x, label.get_theme_font("font").get_string_size(label.text,
				HORIZONTAL_ALIGNMENT_LEFT, -1, label.get_theme_font_size("font_size")).x, label.text)
	assert_lte(stats.get_global_rect().end.x, obituary.get_viewport_rect().end.x)


func test_obituary_phrases_negative_bank_as_debt() -> void:
	var main: Control = add_child_autofree(MAIN.instantiate())
	_start_life_without_pending(main)
	GameManager.session.state.player.money = -13_652
	var obituary: Obituary = add_child_autofree(OBITUARY.instantiate())
	obituary.show_summary(GameManager.summary())
	var details := (obituary.get_node("%Details") as Label).text
	assert_string_contains(details, "Left %s of debt." % TextFormat.money(13_652))
	assert_false(details.contains("in the bank"))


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
	assert_true((obituary.get_node("%Scroll") as Node).is_ancestor_of(details))
	var screen_bottom := obituary.get_viewport_rect().end.y
	assert_lte(button.get_global_rect().end.y, screen_bottom, "the button stays on screen")


func test_prestige_screen_buys_a_node() -> void:
	ProfileManager.profile.pp = 5
	var main: Control = add_child_autofree(MAIN.instantiate())
	assert_string_contains((_screen(main).get_node("%PrestigeButton") as Button).text, "5 PP")
	_press(_screen(main), "PrestigeButton")
	var screen := _screen(main) as PrestigeScreen
	assert_not_null(screen)
	assert_eq((screen.get_node("%Balance") as Label).text, "5 PP")
	assert_gt((screen.get_node("%MilestoneList") as Node).get_child_count(), 30)
	var ribbon_list := screen.get_node("%RibbonList") as Node
	assert_eq(ribbon_list.get_child_count(), ProfileManager.ribbons.defs.size())
	assert_string_contains(_texts(ribbon_list.get_child(0)), "???")
	_press(screen, "RibbonsTab")
	assert_true((screen.get_node("%RibbonsPage") as Control).visible)
	_press(screen, "MilestonesTab")
	assert_eq(screen.find_children("Row_*", "Button", true, false).size(), 6, "a row for each branch")
	(screen.get_node("%TreeList").find_child("Row_body", true, false) as Button).pressed.emit()
	var sheet := screen.get_node("Branch_body")
	var node := sheet.find_child("body_sturdy", true, false) as Button
	assert_false(node.disabled, "affordable tier 1 node")
	var locked := sheet.find_child("body_athlete", true, false) as Button
	assert_true(locked.disabled, "needs its prerequisite")
	assert_string_contains(_texts(locked), "Requires Sturdy Genes")
	node.pressed.emit()
	(screen.get_node("%ConfirmDialog") as ConfirmPanel).confirmed.emit()
	assert_eq(ProfileManager.profile.unlocked, ["body_sturdy"] as Array[String])
	var left := 5 - ProfileManager.tree.cost("body_sturdy")
	assert_eq(ProfileManager.profile.pp, left)
	assert_eq((screen.get_node("%Balance") as Label).text, "%d PP" % left)
	assert_string_contains(_texts(sheet.find_child("body_sturdy", true, false)), "Owned", "the open sheet knows")
	(screen.get_node("%ConfirmDialog") as ConfirmPanel).hide()
	assert_true(screen.close_dialog(), "back closes the sheet")
	assert_false(screen.close_dialog())
	assert_true(FileAccess.file_exists(TEST_PROFILE), "profile saved")
	_press(screen, "ResetButton")
	(screen.get_node("%ConfirmDialog") as ConfirmPanel).confirmed.emit()
	assert_true(ProfileManager.profile.unlocked.is_empty())
	assert_eq(ProfileManager.profile.pp, 5, "refunded")
	_press(screen, "BackButton")
	assert_is(_screen(main), MainMenu)


func test_pure_life_toggle_skips_bonuses() -> void:
	ProfileManager.profile.unlocked.assign(["body_sturdy"])
	var main: Control = add_child_autofree(MAIN.instantiate())
	var toggle := _screen(main).get_node("%PureLifeToggle") as CheckButton
	toggle.button_pressed = true
	assert_true(ProfileManager.profile.pure_life)
	_start_life_without_pending(main)
	assert_true(GameManager.session.state.pure_life)
	assert_true(GameManager.session.state.bonuses.is_empty())
	ProfileManager.set_pure_life(false)
	GameManager.new_life(5)
	assert_false(GameManager.session.state.bonuses.is_empty(), "tree bonuses applied")


func test_asset_row_opens_its_sheet_and_acts() -> void:
	var main: Control = add_child_autofree(MAIN.instantiate())
	var life := _start_life_without_pending(main)
	var session: LifeSession = GameManager.session
	var state := session.state
	state.player.age = 30
	state.player.money = 2_000_000
	var hood: String = session.money_options("buy_home")[0]["open"]
	var cash: Array = session.money_options(hood).filter(
			func(o: Dictionary) -> bool: return String(o["id"]).contains(":cash:"))
	session.do_money_option(cash[0]["id"])
	_refresh_money(life)
	life.show_tab(3, false)
	(life.find_child("Row_homes", true, false) as Button).pressed.emit()
	(_modal(life).find_child("Row_home", true, false) as Button).pressed.emit()
	assert_true(_modal(life).visible, "sheet open")
	assert_not_null(_modal(life).find_child("AssetName", true, false), "asset sheet shown")
	var insure := -1
	var options := session.money_sheet("home")["actions"] as Array
	for i in options.size():
		if String(options[i]["id"]) == "insure:home":
			insure = i
	assert_gt(insure, -1, "insurance offered")
	(_modal_buttons(life)[insure] as Button).pressed.emit()
	assert_true(state.home.insured, "home insured")


func test_milestone_shows_toast_and_obituary_entry() -> void:
	var main: Control = add_child_autofree(MAIN.instantiate())
	var life := _start_life_without_pending(main)
	var state := GameManager.session.state
	state.player.age = 30
	state.player.money = 2_000_000
	_refresh_money(life)
	life.money_action_selected.emit("buy_home")
	(_shop_rows(life, "Hood_")[0] as Button).pressed.emit()  # a neighbourhood
	(_shop_rows(life, "Item_")[0] as Button).pressed.emit()  # a home there
	var toast := life.get_node("%Toast") as Control
	assert_true(toast.visible)
	assert_string_contains((life.get_node("%ToastLabel") as Label).text, "Milestone:")
	assert_false(state.milestones_this_life.is_empty())
	assert_eq(ProfileManager.profile.pp, state.milestones_this_life.reduce(
			func(total: int, m: Dictionary) -> int: return total + int(m["reward"]), 0))
	var obituary: Obituary = add_child_autofree(OBITUARY.instantiate())
	obituary.show_summary(GameManager.summary())
	var text := _texts(obituary)
	assert_string_contains(text, "Milestones earned")
	assert_string_contains(text, String(state.milestones_this_life[0]["name"]))


func test_origins_picker_sets_birth_place() -> void:
	ProfileManager.profile.unlocked.assign(["origins_passport", "origins_hometown"])
	var main: Control = add_child_autofree(MAIN.instantiate())
	_press(_screen(main), "NewLifeButton")
	var picker := _screen(main) as OriginPicker
	assert_not_null(picker, "the picker comes first with the Origins skill")
	assert_true((picker.get_node("%CitySection") as Control).visible, "opens on a country")
	_press(picker, "BackButton")
	assert_is(_screen(main), MainMenu)
	_press(_screen(main), "NewLifeButton")
	picker = _screen(main) as OriginPicker
	picker.select_country("se")
	picker.select_city(1)
	_press(picker, "StartButton")
	var life := _screen(main) as LifeScreen
	assert_not_null(life)
	assert_eq(GameManager.session.state.country, "se")
	assert_eq(GameManager.session.state.city, "stockholm")
	assert_string_contains((life.get_node("%InfoLabel") as Label).text, "Stockholm, Sweden")


func test_the_stork_asks_and_offers_three_families() -> void:
	ProfileManager.profile.unlocked.assign(["origins_siblings", "origins_luggage", "origins_three_storks",
			"social_magnetic"])
	ProfileManager.profile.last_life = {"things": [{"kind": "keepsake", "name": "A signed novel",
			"icon": "book", "data": {"item": "a signed novel", "from": 3, "name": "Ada", "age": 9, "of": ""}}],
			"hobby": "", "skill": 0}
	var main: Control = add_child_autofree(MAIN.instantiate())
	_press(_screen(main), "NewLifeButton")
	var asked: BottomSheet = main.get("_sheet")
	assert_true(main.call("handle_back"), "back closes the questions, not the game")
	assert_null(main.get("_sheet"))
	_press(_screen(main), "NewLifeButton")
	asked = main.get("_sheet")
	assert_not_null(asked)
	_tap(asked, "Siblings2")
	_tap(asked, "Row_trait")
	assert_string_contains(_texts(main.get("_sheet")), "More logic, less fitness")
	assert_true(main.call("handle_back"), "back to the questions")
	_tap(main.get("_sheet"), "Row_trait")
	_tap(main.get("_sheet"), "Row_nerd")
	_tap(main.get("_sheet"), "Row_luggage")
	_tap(main.get("_sheet"), "Row_thing_0")
	asked = main.get("_sheet")
	assert_string_contains(_texts(asked), "Nerd")
	assert_string_contains(_texts(asked), "A signed novel")
	assert_true((asked.find_child("Siblings2", true, false) as Button).button_pressed, "still two")
	(asked.find_child("GoButton", true, false) as Button).pressed.emit()
	var storks: BottomSheet = main.get("_sheet")
	assert_string_contains(_texts(storks), "Three storks are waiting")
	var rows := storks.find_children("Row_family_*", "Button", true, false)
	assert_eq(rows.size(), 3)
	var family := _texts(rows[1])
	(rows[1] as Button).pressed.emit()
	assert_is(_screen(main), LifeScreen)
	assert_null(main.get("_sheet"))
	var state := GameManager.session.state
	assert_string_contains(family, "The %s family" % state.player.last_name)
	assert_eq(state.living(["sibling"]).size(), 2)
	assert_has(state.player.traits, "nerd")
	assert_eq(state.leisure.keepsakes.size(), 1)


func test_a_wrong_answer_asks_again_on_the_card() -> void:
	var main: Control = add_child_autofree(MAIN.instantiate())
	var life := _start_life_without_pending(main)
	var state := GameManager.session.state
	state.bonuses = {"second_chances": true, "daydreamer": true}
	state.player.age = 8
	state.player.set_attr("fitness", 0)
	for i in 40:
		state.player.flags.erase("used_second_chances")
		state.pending_events.assign([{"id": "tall_tree", "target": 0}])
		main.set("_outcome", {})
		main.call("_show_card")
		assert_not_null(life.find_child("PassButton", true, false), "Daydreamer has its own button")
		main.call("_on_answer", 0)
		if not state.pending_events.is_empty():
			break
	assert_true(state.pending_events[0].has("retry"))
	assert_string_contains(_texts(life), "It hasn't cost me anything yet.")
	assert_string_contains(_texts(life), "Try again")
	main.call("_on_answer", 1)
	assert_true(state.pending_events.is_empty())
	state.pending_events.assign([{"id": "tall_tree", "target": 0}])
	main.set("_outcome", {})
	main.call("_show_card")
	(life.find_child("PassButton", true, false) as Button).pressed.emit()
	assert_true(state.pending_events.is_empty())
	assert_string_contains(_texts(life), "shaped like a duck")


func test_custom_life_starts_with_chosen_name_gender_and_year() -> void:
	var main: Control = add_child_autofree(MAIN.instantiate())
	_press(_screen(main), "CustomLifeButton")
	var form := _screen(main) as CustomLife
	assert_not_null(form, "no Origins skill: straight to the form")
	assert_false((form.get_node("%BornHint") as Control).visible)
	_press(form, "ChangeButton")
	assert_is(_screen(main), CustomLife, "can't choose a place yet")
	assert_true((form.get_node("%BornHint") as Control).visible, "says why")
	assert_string_contains((form.get_node("%Where") as Label).text, "A random name")
	(form.get_node("%FirstName") as LineEdit).text = " Ada "
	(form.get_node("%LastName") as LineEdit).text = "Lovelace"
	form.select_gender("female")
	form.set_birth_year(1960)
	assert_eq((form.get_node("%Year") as Label).text, "1960")
	_press(form, "MinusButton")
	assert_eq((form.get_node("%Year") as Label).text, "1959")
	var picker := form.get_node("%LookPicker") as LookPicker
	for mark: LookPicker.Mark in [picker._skins[4], picker._hairs[2], picker._cuts[4]]:
		mark.pressed.emit()
	assert_true(picker._cuts[4].button_pressed)
	assert_false(picker._cuts[0].button_pressed)
	_press(form, "StartButton")
	assert_is(_screen(main), LifeScreen)
	var state := GameManager.session.state
	assert_eq(state.player.full_name(), "Ada Lovelace")
	assert_eq(state.player.look, {"skin": 4, "hair": "ginger", "curl": 2, "cut": "braids"})
	assert_eq(state.player.gender, "female")
	assert_eq(state.year, 1959)


func test_my_look_fits_with_large_text() -> void:
	var picker: LookPicker = add_child_autofree(LookPicker.new())
	picker.show_look(FamilyLooks.suggest("jp", "female", 1), "female")
	await wait_process_frames(2)
	assert_lt(picker.get_combined_minimum_size().x, float(Palette.px(285)))
	for mark: LookPicker.Mark in picker._skins + picker._hairs + picker._cuts:
		assert_almost_eq(mark.custom_minimum_size.x, 48.0 * Palette.SCALE, 0.01)


func test_changing_gender_keeps_my_skin_and_hair() -> void:
	var picker := LookPicker.new()
	add_child_autofree(picker)
	picker.show_look({"skin": 3, "hair": "black", "curl": 2, "cut": "braids"}, "female")
	var before := picker._picture.texture
	picker.show_look(picker.get_look(), "male")
	assert_eq(picker.get_look(), {"skin": 3, "hair": "black", "curl": 2, "cut": "crop"})
	assert_ne(before, picker._picture.texture)
	assert_eq(picker._cuts.size(), FamilyLooks.CUTS["male"].size())
	assert_lt(picker.get_combined_minimum_size().x, 650.0, "fits a narrow phone")


func test_custom_life_rolls_a_name_and_goes_back_to_menu() -> void:
	var main: Control = add_child_autofree(MAIN.instantiate())
	_press(_screen(main), "CustomLifeButton")
	var form := _screen(main) as CustomLife
	form.select_gender("male")
	_press(form, "RollButton")
	var first := (form.get_node("%FirstName") as LineEdit).text
	assert_ne(first, "")
	assert_ne((form.get_node("%LastName") as LineEdit).text, "")
	_press(form, "BackButton")
	assert_is(_screen(main), MainMenu)


func test_rolled_name_fits_the_storks_country() -> void:
	var main: Control = add_child_autofree(MAIN.instantiate())
	_press(_screen(main), "CustomLifeButton")
	var form := _screen(main) as CustomLife
	_press(form, "RollButton")
	var first := (form.get_node("%FirstName") as LineEdit).text
	var last := (form.get_node("%LastName") as LineEdit).text
	_press(form, "StartButton")
	var state := GameManager.session.state
	var region_names: Dictionary = DataLoader.load_dict("res://data/names.json")["regions"]
	var reg := Countries.region(state, state.country)
	if region_names.has(reg):
		var firsts: Array = ((region_names[reg] as Dictionary)["first"] as Dictionary)[state.player.gender]
		assert_has(firsts, first, "the rolled name fits the picked gender")
	var region := Countries.region(state, state.country)
	var names := DataLoader.load_dict("res://data/names.json")
	var regions: Dictionary = names["regions"]
	var pool: Array = (regions[region] as Dictionary)["last"] if regions.has(region) else names["last"]
	assert_has(pool, last, "%s born in %s" % [last, state.country])


func test_custom_life_with_origins_picks_place_first() -> void:
	ProfileManager.profile.unlocked.assign(["origins_passport", "origins_hometown"])
	var main: Control = add_child_autofree(MAIN.instantiate())
	_press(_screen(main), "CustomLifeButton")
	var picker := _screen(main) as OriginPicker
	assert_not_null(picker, "the picker comes first with the Origins skill")
	assert_eq((picker.get_node("%StartButton") as Button).text, "Next")
	picker.select_country("se")
	picker.select_city(1)
	assert_eq((picker.get_node("%StartButton") as Button).text, "Next")
	_press(picker, "StartButton")
	var form := _screen(main) as CustomLife
	assert_not_null(form)
	assert_eq((form.get_node("%BornName") as Label).text, "Stockholm, Sweden")
	_press(form, "ChangeButton")
	picker = _screen(main) as OriginPicker
	assert_not_null(picker, "Change goes back to the picker")
	_press(picker, "StartButton")
	form = _screen(main) as CustomLife
	(form.get_node("%LastName") as LineEdit).text = "Berg"
	_press(form, "StartButton")
	assert_eq(GameManager.session.state.country, "se")
	assert_eq(GameManager.session.state.player.last_name, "Berg")


func test_obituary_new_life_offers_random_or_custom() -> void:
	var main: Control = add_child_autofree(MAIN.instantiate())
	_start_life_without_pending(main)
	main.call("_show_obituary")
	var obituary := _screen(main) as Obituary
	_press(obituary, "NewLifeButton")
	assert_eq(_sheets(main).size(), 1, "the sheet opens over the obituary")
	assert_true(main.call("handle_back"), "back closes the sheet")
	await wait_process_frames(1)
	assert_is(_screen(main), Obituary)
	assert_eq(_sheets(main).size(), 0)
	_press(obituary, "NewLifeButton")
	var sheet := _sheets(main)[0] as NewLifeSheet
	_press(sheet, "CustomButton")
	assert_is(_screen(main), CustomLife)
	await wait_process_frames(1)
	assert_eq(_sheets(main).size(), 0, "the sheet goes with the obituary")


func test_origins_picker_search_filters_countries() -> void:
	ProfileManager.profile.unlocked.assign(["origins_passport", "origins_hometown"])
	var main: Control = add_child_autofree(MAIN.instantiate())
	_press(_screen(main), "NewLifeButton")
	var picker := _screen(main) as OriginPicker
	var tiles := picker.get_node("%Countries")
	var shown := func() -> Array[String]:
		var names: Array[String] = []
		for tile: Button in tiles.get_children():
			if tile.visible:
				names.append(tile.accessibility_name)
		return names
	assert_string_starts_with((picker.get_node("%StartButton") as Button).text, "Be born in ",
			"opens on a country")
	picker.search("tokyo")
	assert_eq(shown.call(), ["Japan"] as Array[String])
	picker.search("sao paulo")
	assert_eq(shown.call(), ["Brazil"] as Array[String], "accents fold")
	picker.search("zzzz")
	assert_true((picker.get_node("%EmptyLabel") as Control).visible)
	picker.search("")
	assert_eq((shown.call() as Array).size(), tiles.get_child_count(), "all tiles back")
	assert_eq(tiles.get_child_count(), 193)
	picker.select_country("jp")
	assert_eq((picker.get_node("%Cities").get_child(0) as Button).text, "Any city")
	assert_eq((picker.get_node("%StartButton") as Button).text, "Be born in Japan")
	picker.select_city(1)
	assert_eq((picker.get_node("%StartButton") as Button).text, "Be born in Tokyo, Japan")


func test_no_picker_without_origins() -> void:
	var main: Control = add_child_autofree(MAIN.instantiate())
	_press(_screen(main), "NewLifeButton")
	assert_is(_screen(main), LifeScreen)
	assert_false(GameManager.session.state.country.is_empty(), "random birth country")


func test_court_case_then_prison_actions() -> void:
	var main: Control = add_child_autofree(MAIN.instantiate())
	var life := _start_life_without_pending(main)
	var state := GameManager.session.state
	state.player.age = 30
	state.player.money = 0
	state.legal.case = {"crime": "burglary"}
	life.result_closed.emit()
	assert_true(_card(life).needs_answer(), "court opens on the card")
	life.activity_selected.emit("meet")
	assert_false(_modal(life).visible, "nothing else until the case is settled")
	var labels: Array[String] = []
	for b in _card(life).choices():
		labels.append(_label_of(b))
	assert_eq(labels, ["Plead guilty for a lighter sentence",
			"Plead not guilty with a public defender"], "no cancel, no lawyers without money")
	_card(life).choices()[0].pressed.emit()
	assert_true(state.legal.in_prison())
	assert_eq(Palette.skin, Skins.PRISON, "prison paper")
	assert_eq((life.get_node("%InfoLabel") as Label).text,
			LifeLook.time_left(GameManager.session.state), "the time left, whatever the sentence")
	assert_false(_modal(life).visible)
	life.show_tab(4, false)
	var activities: Array[String] = []
	for child in life.get_node("%ActivitiesPage").get_node("%List").find_children("*", "Button",
			true, false):
		activities.append(_label_of(child))
	assert_has(activities, "Keep my head down")
	assert_does_not_have(activities, "Meet new people")


func test_a_result_leads_back_to_the_sheet_it_came_from() -> void:
	var main: Control = add_child_autofree(MAIN.instantiate())
	var life := _start_life_without_pending(main)
	var state := GameManager.session.state
	state.player.age = 30
	state.player.money = 100000
	life.show_tab(4, false)
	var tried := 0
	for activity in GameManager.session.activities():
		var id := String(activity["id"])
		if FunDesk.handles(id) or id in ["hobbies", SocialDesk.ID]:
			continue
		state.legal.case = {}
		var options := GameManager.session.activity_options(id)
		if options.size() < 2 or Minigames.is_minigame(options[0]["id"]):
			continue
		life.show_tab(4, false)  # a court case moved me to its card
		life.activity_selected.emit(id)
		assert_true(_modal(life).visible, id)
		_modal(life).choice_selected.emit(0)
		assert_true(life.is_showing_result(), id)
		var more := GameManager.session.activity_options(id).any(func(o: Dictionary) -> bool:
			return not o.get("off", false) and not o.get("short", false))
		var goes_on := not GameManager.session.in_court() and more \
				and GameManager.session.activities().any(func(a: Dictionary) -> bool: return a["id"] == id)
		life.result_closed.emit()
		if GameManager.session.is_over():
			break
		assert_eq(life.is_modal_open(), goes_on, id)
		assert_false(life.is_showing_result(), id)
		if goes_on:
			assert_eq(life.current_tab(), 4, id)
			tried += 1
			life.modal_outside_pressed.emit()
		assert_false(life.is_modal_open(), id)
		state.legal.case = {}
		state.pending_events.clear()
	assert_gt(tried, 1)


func test_studying_and_a_new_job_do_not_open_a_sheet_again() -> void:
	var main: Control = add_child_autofree(MAIN.instantiate())
	var life := _start_life_without_pending(main)
	var state := GameManager.session.state
	state.player.age = 30
	main.set("_mode", main.get("PopupMode")["WORK"])
	main.set("_source", WorkPage.STUDY)
	assert_false((main.call("_sheet_again") as Callable).is_valid(), "opening it would study")
	main.set("_source", WorkPage.FIND_JOB)
	main.set("_place", main.call("_my_place"))
	assert_true((main.call("_sheet_again") as Callable).is_valid(), "the next one, then")
	state.job = Job.new()
	assert_false((main.call("_sheet_again") as Callable).is_valid(), "I've got one")
	state.job = null
	assert_false(life.is_modal_open())


func test_a_court_case_comes_before_the_sheet() -> void:
	var main: Control = add_child_autofree(MAIN.instantiate())
	var life := _start_life_without_pending(main)
	GameManager.session.state.player.age = 30
	life.activity_selected.emit("meet")
	main.call("_present", "I met somebody.", "")
	GameManager.session.state.legal.case = {"crime": "shoplift"}
	life.result_closed.emit()
	assert_false(life.is_modal_open())
	assert_true(_card(life).needs_answer())


func test_continue_as_heir_and_family_tree() -> void:
	var main: Control = add_child_autofree(MAIN.instantiate())
	var life := _start_life_without_pending(main)
	var state := GameManager.session.state
	state.player.age = 60
	var kid := LifeCharacter.new()
	kid.id = state.take_person_id()
	kid.first_name = "Robin"
	kid.last_name = state.player.last_name
	kid.gender = "female"
	kid.age = 30
	state.add_relation(Relationship.create(kid, "child", 80, 30))
	state.player.alive = false
	state.player.flags["death_cause"] = "a test"
	life.result_closed.emit()
	var obituary := _screen(main) as Obituary
	assert_not_null(obituary)
	_press(obituary, "FamilyTreeButton")
	var tree := _screen(main) as FamilyTree
	assert_not_null(tree)
	assert_string_contains((tree.get_node("%Title") as Label).text, state.player.last_name)
	_press(tree, "BackButton")
	obituary = _screen(main) as Obituary
	var heir_buttons := obituary.get_node("%HeirButtons").get_children()
	assert_eq(heir_buttons.size(), 1)
	assert_eq((heir_buttons[0] as Button).accessibility_name, "Play as Robin, 30")
	(heir_buttons[0] as Button).pressed.emit()
	var next := _screen(main) as LifeScreen
	assert_not_null(next)
	assert_eq(GameManager.session.state.player.first_name, "Robin")
	assert_eq(GameManager.session.state.dynasty.generation, 2)
	assert_true(GameManager.has_save())


# Every visible label's text under node, one per line, in tree order.
# What strong attributes open ----------------------------------------------------------------------

func test_the_character_sheet_marks_sixty_and_seventy_five_and_says_what_i_can_do() -> void:
	var main: Control = add_child_autofree(MAIN.instantiate())
	var life := _start_life_without_pending(main)
	var state := GameManager.session.state
	state.player.age = 30
	for attr: String in LifeConst.ATTRIBUTES:
		state.player.set_attr(attr, 40)
	state.player.set_attr("logic", 78)
	state.player.flags[Abilities.FLAG + "logic"] = true
	main.call("_open_character")
	var text := _texts(life)
	for expected: String in ["Fitness", "What I can do", "Answers only I can give", "Speak for myself",
			"Logic 78", "Next: ", "35 to go"]:
		assert_string_contains(text, expected)
	assert_false(text.contains("Strength"))
	var bars := life.find_children("*", "ProgressBar", true, false).filter(
			func(bar: Node) -> bool: return bar.get_child_count() == EventModal.MARKS.size())
	assert_eq(bars.size(), LifeConst.ATTRIBUTES.size())


func test_a_result_says_that_an_attribute_grew() -> void:
	var main: Control = add_child_autofree(MAIN.instantiate())
	var life := _start_life_without_pending(main)
	var state := GameManager.session.state
	state.player.age = 30
	state.player.set_attr("fitness", 64)
	state.pending_events.assign([{"id": "adult_couch_stairs", "target": 0}])
	main.call("_start_year")
	life.result_closed.emit()
	var answers := _card(life).choices()
	assert_eq(answers.size(), 3)
	assert_string_contains(_texts(answers[-1]), "Fitness 64 · always works")
	answers[-1].pressed.emit()
	assert_string_contains(_texts(_card(life)), "Fitness +1")


func _texts(node: Node) -> String:
	var out := PackedStringArray()
	for label: Label in node.find_children("*", "Label", true, false):
		out.append(label.text)
	return "\n".join(out)


func _sheets(screen: Node) -> Array[Node]:
	return screen.get_children().filter(
			func(n: Node) -> bool: return n is NewLifeSheet and not n.is_queued_for_deletion())


func _screen(main: Control) -> Control:
	return main.get_child(0)


func _press(screen: Node, unique_name: String) -> void:
	(screen.get_node("%" + unique_name) as Button).pressed.emit()


func _tap(sheet: Node, button_name: String) -> void:
	(sheet.find_child(button_name, true, false) as Button).pressed.emit()


## Takes one step of a life: closes what is open, answers the event or ages up.
func _step(life: LifeScreen) -> void:
	var race := life.get_parent().get_child(-1) as RaceScreen
	if race != null:
		race.moves()[0].pressed.emit()
	elif life.is_recap_open():
		life.close_recap()
	elif _modal(life).visible:
		var buttons := _modal_buttons(life).filter(func(b: Button) -> bool: return not b.disabled)
		# A birthday present or a burglary, or the doctor or job list an answer led to: that sheet
		# stays open for as long as I pick something on it.
		if buttons.is_empty() or life.get_parent().get("_mode") in [_POPUPS.ACTIVITY, _POPUPS.WORK]:
			life.modal_outside_pressed.emit()
		else:
			(buttons[0] as Button).pressed.emit()
	elif life.needs_answer():
		_card(life).choices()[0].pressed.emit()
	else:
		_press(life, "AgeUpButton")


func _card(life: LifeScreen) -> EventCard:
	return life.get_node("%EventCard") as EventCard


# What a button says, whether it is its own text or a label inside it.
func _label_of(node: Node) -> String:
	var button := node as Button
	return button.accessibility_name if button.text.is_empty() else button.text


# Puts an event with choices (and nobody in particular) in front of the player.
func _queue_choice_event() -> void:
	var session: LifeSession = GameManager.session
	session.state.player.age = 8
	for ev in session.events.events:
		if EventEngine.has_choices(ev) and not ev.has("target") \
				and not EventEngine.is_prison_event(ev) \
				and Conditions.evaluate(ev.get("when", ""), session.state):
			session.state.pending_events.append({"id": ev["id"], "target": 0})
			return


func _modal(life: LifeScreen) -> EventModal:
	return life.get_node("%EventModal") as EventModal


# Presses on the sheet's notch and drags down by design_px.
func _drag_sheet(life: LifeScreen, design_px: float) -> void:
	var panel := _modal(life).get_node("%Panel") as Control
	var start := panel.get_global_rect().position + Vector2(panel.size.x / 2.0, Palette.px(10))
	_mouse(life, start, true)
	for step in 4:
		var motion := InputEventMouseMotion.new()
		motion.position = start + Vector2(0, Palette.px(design_px) * (step + 1) / 4.0)
		life.get_viewport().push_input(motion, true)
	_mouse(life, start + Vector2(0, Palette.px(design_px)), false)


func _mouse(life: LifeScreen, at: Vector2, pressed: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.position = at
	event.pressed = pressed
	life.get_viewport().push_input(event, true)


func _tap_outside(life: LifeScreen) -> void:
	var release := InputEventMouseButton.new()
	release.button_index = MOUSE_BUTTON_LEFT
	release.pressed = false
	(_modal(life).find_child("Dim", true, false) as Control).gui_input.emit(release)


# Rows under a People section header, up to the next header.
func _people_section(page: PeoplePage, title: String) -> Array[Node]:
	var out: Array[Node] = []
	var inside := false
	for child in page.get_node("%List").get_children():
		var header := child.get_child(0) as Label if child.name == &"FirstHeader" else child as Label
		if header != null:
			if inside:
				break
			inside = header.text == title
		elif inside:
			out.append(child)
	return out


func _row_name(row: Node) -> String:
	return (row.get_child(0) as Button).accessibility_name


# Rows on a buying screen I can pick, by name prefix ("Item_", "Hood_", "Fund_").
func _shop_rows(life: LifeScreen, prefix: String) -> Array[Node]:
	var out: Array[Node] = []
	for n in _modal(life).find_children(prefix + "*", "", true, false):
		if not n.is_queued_for_deletion() and not (n is Button and (n as Button).disabled):
			out.append(n)
	return out


func _action_named(life: LifeScreen, action: String) -> Button:
	for button: Button in _modal_buttons(life):
		if button.accessibility_name.begins_with(action):
			return button
	return null


func _modal_buttons(life: LifeScreen) -> Array[Node]:
	return _modal(life).get_node("%Choices").find_children("*", "Button", false, false)


func _start_life_without_pending(main: Control) -> LifeScreen:
	_press(_screen(main), "NewLifeButton")
	var life := _screen(main) as LifeScreen
	while _modal(life).visible or life.needs_answer():
		_step(life)
	for r in GameManager.session.state.relations:
		r.closeness = mini(r.closeness, 60)  # no birthday present, which has a sheet of its own
	return life


func _refresh_work(life: LifeScreen) -> void:
	var session: LifeSession = GameManager.session
	life.show_state(session.state)
	life.show_work(session.work_summary(), session.work_actions())


func _work_button_labels(life: LifeScreen) -> Array[String]:
	var labels: Array[String] = []
	var page := life.get_node("%WorkPage")
	for child in page.find_children("*", "Button", true, false):
		var shown := true
		var node: Node = child
		while node != page:  # visible within the page, whether or not its tab is open
			shown = shown and (node as CanvasItem).visible
			node = node.get_parent()
		if shown:
			labels.append(_label_of(child))
	return labels


func _refresh_money(life: LifeScreen) -> void:
	var session: LifeSession = GameManager.session
	life.show_state(session.state)
	life.show_money(session.money_summary(), session.money_actions())


func _money_button_labels(life: LifeScreen) -> Array[String]:
	var labels: Array[String] = []
	for child in life.get_node("%MoneyPage").get_node("%List").get_children():
		labels.append(String((child as Button).accessibility_name))
	return labels


# What an option sheet says under its title.
func _prompt(life: LifeScreen) -> String:
	return (_modal(life).find_child("SheetPrompt", true, false) as Label).text


func _free_all(controls: Array[Control]) -> void:
	for control in controls:
		control.free()


func test_my_sheet_measures_itself_again_once_its_text_has_wrapped() -> void:
	var main: Control = add_child_autofree(MAIN.instantiate())
	var life := _start_life_without_pending(main)
	GameManager.session.state.player.age = 34
	main.call("_refresh")
	main.call("_open_character")
	var header := life.find_child("Person", true, false) as Control
	header.custom_minimum_size.y = 1200  # before the first layout every word gets its own line
	await wait_process_frames(5)
	header.custom_minimum_size.y = 0
	await wait_process_frames(5)
	var scroll := life.find_child("DetailsScroll", true, false) as Control
	var height := scroll.custom_minimum_size.y
	_modal(life).call("_fit_details", EventModal.DETAILS_MAX_SHARE)
	assert_eq(height, scroll.custom_minimum_size.y, "as tall as it gets when measured now")
