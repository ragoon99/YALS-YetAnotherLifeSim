extends GutTest
## The pages behind Settings: What's new, Report a bug, About, Privacy policy, Licences, and
## deleting everything.

const MAIN := preload("res://ui/main.tscn")
const TEST_SAVE := "user://test_saves/help.json"
const TEST_PROFILE := "user://test_saves/help_profile.json"
const TEST_SETTINGS := "user://test_saves/help_settings.cfg"

var _main: Control


func before_each() -> void:
	GameManager.save_path = TEST_SAVE
	ProfileManager.profile_path = TEST_PROFILE
	Settings.path = TEST_SETTINGS
	_clean()
	ProfileManager.load_profile()
	Settings.load_settings()


func after_each() -> void:
	_clean()


func after_all() -> void:
	GameManager.save_path = GameManager.DEFAULT_SAVE_PATH
	ProfileManager.profile_path = ProfileManager.DEFAULT_PROFILE_PATH
	Settings.path = Settings.DEFAULT_PATH
	ProfileManager.load_profile()
	Settings.load_settings()


func _clean() -> void:
	GameManager.session = null
	SaveIO.delete(TEST_SAVE)
	SaveIO.delete(TEST_PROFILE)
	if FileAccess.file_exists(TEST_SETTINGS):
		DirAccess.remove_absolute(TEST_SETTINGS)


func _menu() -> MainMenu:
	if not is_instance_valid(_main):
		_main = add_child_autofree(MAIN.instantiate())
	return _main.get_child(0) as MainMenu


func _node(id: String) -> Node:
	return _menu().find_child(id, true, false)


func _press(id: String) -> void:
	(_node(id) as Button).pressed.emit()


func _words(root: Node) -> String:
	var out := ""
	for node in root.find_children("*", "", true, false):
		if node is Label or node is Button:
			out += String(node.get("text")) + "\n"
	return out


func test_the_changelog_starts_with_this_version() -> void:
	assert_eq(HelpPage.latest(), ProjectSettings.get_setting("application/config/version"))


func test_every_change_has_its_own_icon() -> void:
	for version: Dictionary in DataLoader.load_dict(HelpPage.DATA_PATH)["changelog"]:
		for change: Dictionary in version["changes"]:
			assert_true(ResourceLoader.exists(Icons.ART_DIR % change["icon"]), String(change["icon"]))


func test_every_page_opens_and_back_returns_to_settings() -> void:
	var menu := _menu()
	menu.show_settings()
	for page: Array in [["NewsRow", "Buy shares"], ["BugRow", "Sent along with it"],
			["AboutRow", "Made by rags."], ["PrivacyRow", HelpPage.contact()],
			["LicencesRow", "Godot Engine"]]:
		_press(page[0] as String)
		assert_string_contains(_words(menu), page[1])
		assert_true(menu.is_settings_open())
		assert_false((menu.get_node("%Settings") as Control).visible)
		assert_true(bool(_main.call("handle_back")))
		assert_true((menu.get_node("%Settings") as Control).visible, page[0])
	assert_true(bool(_main.call("handle_back")))
	assert_false(bool(_main.call("handle_back")), "the menu: the app should quit")


func test_every_licence_has_its_text() -> void:
	var help := add_child_autofree(HelpPage.new()) as HelpPage
	help.open(HelpPage.LICENCES)
	for group: Dictionary in DataLoader.load_dict(HelpPage.DATA_PATH)["licences"]:
		for item: Dictionary in group["items"]:
			var text := help._licence_text(String(item["id"]))
			assert_gt(text.length(), 500, String(item["id"]))
			assert_false(text.contains("\r"), String(item["id"]))
	help._go(HelpPage.LICENCE, "Caveat")
	help.go_back()
	assert_eq(help.page(), HelpPage.LICENCES)


func test_a_long_licence_arrives_as_i_read_and_stops_when_left() -> void:
	var help := add_child_autofree(HelpPage.new()) as HelpPage
	help.size = Vector2(700, 1200)
	help.open(HelpPage.LICENCES)
	help._go(HelpPage.LICENCE, "Inside Godot")
	help.go_back()
	await wait_process_frames(3)
	assert_string_contains(_words(help), "Source Serif 4")
	help._go(HelpPage.LICENCE, "Inside Godot")
	await wait_process_frames(10)
	assert_between(_words(help).length(), 2000, 20000, "only what's about to be read")
	var bar := help._scroll.get_v_scroll_bar()
	for i in 200:
		if help._next_paragraph >= help._paragraphs.size():
			break
		bar.value = bar.max_value
		await wait_process_frames(2)
	assert_gt(_words(help).length(), 80000, "all of it at the end")


func test_licence_lines_join_but_paragraphs_and_copyrights_stay_apart() -> void:
	var help := add_child_autofree(HelpPage.new()) as HelpPage
	var long := "x".repeat(70)
	assert_eq(help._unwrapped(long + "\nend.\n" + long + "\n\nNew").strip_edges(),
			long + " end.\n" + long + "\n\nNew")
	assert_eq(help._unwrapped(long + "\nCopyright B").strip_edges(), long + "\nCopyright B")


func test_an_older_version_unfolds() -> void:
	var help := add_child_autofree(HelpPage.new()) as HelpPage
	help.open(HelpPage.NEWS)
	var shown := _visible_labels(help)
	var row: Button
	for node in help.find_children("*", "Button", true, false):
		if node.name != &"HelpBack" and (node as Button).is_visible_in_tree():
			row = node as Button
	row.pressed.emit()
	assert_gt(_visible_labels(help), shown)


func _visible_labels(root: Node) -> int:
	return root.find_children("*", "Label", true, false).filter(
			func(l: Node) -> bool: return (l as Label).is_visible_in_tree()).size()


func test_a_report_counts_as_unsent_while_its_file_is_there() -> void:
	var folder := "user://test_saves/sentry"
	assert_false(CrashReports.has_unsent(folder))
	DirAccess.make_dir_recursive_absolute(folder + "/abc")
	assert_false(CrashReports.has_unsent(folder))
	FileAccess.open(folder + "/abc/1.envelope", FileAccess.WRITE).close()
	assert_true(CrashReports.has_unsent(folder))
	DirAccess.remove_absolute(folder + "/abc/1.envelope")
	DirAccess.remove_absolute(folder + "/abc")
	DirAccess.remove_absolute(folder)


func test_a_dot_marks_changes_until_they_are_read() -> void:
	Settings.set_seen_version("0.1.0")
	var menu := _menu()
	assert_true(menu._news_dot.visible)
	menu.show_settings()
	_press("NewsRow")
	assert_false(menu._news_dot.visible)
	Settings.load_settings()
	assert_eq(Settings.seen_version, HelpPage.latest())


func test_the_menu_leads_to_the_news_and_back_to_the_menu() -> void:
	Settings.set_seen_version("0.1.0")
	var menu := _menu()
	_press("NewsButton")
	assert_eq(menu._help.page(), HelpPage.NEWS)
	assert_false(menu._news_dot.visible)
	_main.call("handle_back")
	assert_true((menu.get_node("%Cover") as Control).visible)
	assert_false((menu.get_node("%Settings") as Control).visible)


func test_feedback_can_be_an_idea() -> void:
	var menu := _menu()
	watch_signals(menu)
	_press("FeedbackButton")
	(_node("IdeaKind") as Button).pressed.emit()
	assert_string_contains(_words(menu._help), "What's your idea?")
	var message := _node("Message") as TextEdit
	message.text = "Let the cat drive."
	message.text_changed.emit()
	(_node("Send") as Button).pressed.emit()
	assert_signal_emitted_with_parameters(menu, "bug_written", ["Let the cat drive.", "", "idea"])
	_main.call("handle_back")
	_press("FeedbackButton")
	assert_true((_node("IdeaKind") as Button).button_pressed, "the draft keeps its kind")


func test_nothing_is_new_to_a_new_player() -> void:
	assert_false(_menu()._news_dot.visible)


func test_a_player_from_before_the_changelog_gets_the_dot() -> void:
	GameManager.new_life(5)
	assert_true(_menu()._news_dot.visible)


func test_a_bug_report_needs_words_and_says_when_it_cannot_be_sent() -> void:
	var menu := _menu()
	watch_signals(menu)
	menu.show_settings()
	_press("BugRow")
	var send := _node("Send") as Button
	assert_true(send.disabled)
	var message := _node("Message") as TextEdit
	message.text = "  My cat owns the house.  "
	message.text_changed.emit()
	assert_false(send.disabled)
	(_node("Email") as LineEdit).text = "me@example.com"
	send.pressed.emit()
	assert_signal_emitted_with_parameters(menu, "bug_written",
			["My cat owns the house.", "me@example.com", "bug"])
	assert_true((_node("Problem") as Label).visible, "tests never send")
	assert_string_contains((_node("Problem") as Label).text, HelpPage.contact())
	assert_false(send.disabled)
	_main.call("handle_back")
	_press("BugRow")
	assert_string_contains((_node("Message") as TextEdit).text, "My cat", "the draft is kept")
	menu.show_bug_sent(true)
	assert_string_contains(_words(menu._help), "Thank you")
	_main.call("handle_back")
	_press("BugRow")
	assert_eq((_node("Message") as TextEdit).text, "", "sent, so a new one starts empty")


func test_crash_reports_can_be_turned_off() -> void:
	var toggle := _node("CrashReportsToggle") as CheckButton
	assert_true(toggle.button_pressed)
	toggle.button_pressed = false
	Settings.crash_reports = true
	Settings.load_reporting()
	assert_false(Settings.crash_reports)
	Settings.set_report_waiting(true)
	Settings.load_settings()
	assert_true(Settings.report_waiting)
	assert_false(Settings.crash_reports, "the rest of the file stays")


func test_deleting_everything_asks_first_and_keeps_the_settings() -> void:
	GameManager.new_life(5)
	GameManager._save()  # a second save leaves a backup copy too
	ProfileManager.profile.pp = 37
	ProfileManager.set_pure_life(true)
	Settings.set_text_size(1)
	var menu := _menu()
	menu.show_settings()
	_press("DeleteRow")
	assert_string_contains(_words(menu.get_node("%OverwriteDialog")), "37 PP")
	assert_true(GameManager.has_save(), "not yet")
	(menu.get_node("%OverwriteDialog") as ConfirmPanel).confirmed.emit()
	assert_false(GameManager.has_save())
	assert_eq(ProfileManager.profile.pp, 0)
	assert_true(ProfileManager.profile.pure_life)
	assert_eq(Settings.text_size, 1)
	assert_false((_menu().get_node("%ContinueButton") as Button).visible)
	ProfileManager.load_profile()
	assert_eq(ProfileManager.profile.pp, 0)
	Settings.set_text_size(0)
