extends GutTest
## The social media sheets: joining, posting, what people wrote under it, the way back, and an event
## from the internet on its card.

const MAIN := preload("res://ui/main.tscn")
const TEST_SAVE := "user://test_saves/social_ui.json"
const TEST_PROFILE := "user://test_saves/social_ui_profile.json"
const TEST_SETTINGS := "user://test_saves/social_ui_settings.cfg"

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
	_life.show_tab(4, false)


func after_each() -> void:
	await wait_process_frames(2)


func after_all() -> void:
	GameManager.save_path = GameManager.DEFAULT_SAVE_PATH
	ProfileManager.profile_path = ProfileManager.DEFAULT_PROFILE_PATH
	ProfileManager.load_profile()
	Settings.path = Settings.DEFAULT_PATH
	Settings.load_settings()
	TextFormat.currency_symbol = "$"


func test_joining_keeps_the_sheet_open() -> void:
	_open()
	assert_eq(_title(), "Social media")
	_press("App_glimpse")
	assert_eq(_state.fame.platforms, ["glimpse"] as Array[String])
	assert_true(_life.is_modal_open())
	assert_string_starts_with(_title(), "@")
	assert_not_null(_find("Banner"), "what came of it")
	_modal().choice_selected.emit(_last())  # Not now
	assert_false(_life.is_modal_open())


func test_a_post_is_shown_and_leads_back_to_my_accounts() -> void:
	_on(["glimpse", "yapper"])
	_open()
	_press("App_glimpse")
	assert_eq(_title(), "What goes on Glimpse?")
	var idea := _modal().find_children("Idea_*", "Button", true, false)[0] as Button
	idea.pressed.emit()
	assert_not_null(_find("Post"))
	assert_not_null(_find("Comment2"), "three comments")
	assert_eq(_state.life_log[-1]["text"], _state.fame.last_post["text"])
	_press("Done")
	assert_string_starts_with(_title(), "@")
	assert_true((_find("App_glimpse") as Button).disabled, "once a year")
	assert_false((_find("App_yapper") as Button).disabled)


func test_back_goes_one_step() -> void:
	_on(["glimpse"])
	_open()
	_press("App_glimpse")
	_press("BackButton")
	assert_string_starts_with(_title(), "@")
	_press("App_glimpse")
	_main.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	assert_true(_life.is_modal_open())
	assert_string_starts_with(_title(), "@")
	_life.modal_outside_pressed.emit()
	assert_false(_life.is_modal_open())


func test_accounts_can_be_left() -> void:
	_on(["glimpse"])
	_state.fame.followers = Social.SPONSOR_MIN
	_open()
	_press("Accounts")
	_modal().choice_selected.emit(0)
	assert_false(_state.fame.sponsored)
	_press("Accounts")
	_modal().choice_selected.emit(1)
	assert_true(_state.fame.platforms.is_empty())
	assert_true(_life.is_modal_open())


func test_the_repeat_pill_posts_again_next_year() -> void:
	_on(["glimpse"])
	_open()
	_press("App_glimpse")
	(_modal().find_children("Idea_*", "Button", true, false)[0] as Button).pressed.emit()
	_press("Done")
	_modal().choice_selected.emit(_last())
	assert_true((_main.call("_repeat_option") as Dictionary).is_empty(), "not twice a year")
	_state.fame.used_this_year.clear()
	assert_eq((_main.call("_repeat_option") as Dictionary)["name"], "Post on Glimpse")
	_main.call("_on_repeat")
	assert_true(_state.social_data.has_posted(_state, "glimpse"))


func test_every_idea_can_be_drawn() -> void:
	_on(["glimpse"])
	_state.pet_data.give(_state, "raccoon", 3)
	var hana := _friend(60, "Hana")
	for idea in _state.social_data.ideas:
		_state.fame.last_post = {"platform": idea.get("on", "glimpse"), "idea": idea["id"],
				"icon": idea["icon"], "likes": 3204, "count": 41, "text": "I posted.", "good": true,
				"viral": false, "scandal": false, "gain": 5, "comments": [],
				"person": hana.person.id if idea.get("year", "") in ["love", "birthday", "friend"] else 0}
		var chips: Array[Dictionary] = []
		_life.show_sheet(SocialSheets.post(_state, chips))
		assert_not_null(_find("Post"), idea["id"])
	await wait_process_frames(2)


func test_an_event_from_the_internet_names_the_app() -> void:
	_on(["yapper"])
	_state.pending_events.assign([{"id": "soc_soup", "target": 0}])
	var event: Dictionary = _main.call("_card_event")
	assert_eq(event["kicker"], "Yapper")
	assert_eq(event["relation"], "2 million views")
	assert_eq((event["choices"] as Array).size(), 3)


func _on(platforms: Array) -> void:
	_state.year = 2026
	_state.fame.platforms.assign(platforms)


func _open() -> void:
	_state.year = maxi(_state.year, 2026)
	_main.call("_refresh")
	_life.activity_selected.emit(SocialDesk.ID)


func _modal() -> EventModal:
	return _life.get_node("%EventModal") as EventModal


func _find(node_name: String) -> Node:
	return _modal().find_child(node_name, true, false)


func _press(node_name: String) -> void:
	(_find(node_name) as Button).pressed.emit()


func _title() -> String:
	return (_find("SheetTitle") as Label).text


# The index of the footer's button.
func _last() -> int:
	return ((_main.get("_social") as SocialDesk).get("_options") as Array).size()


func _friend(closeness: int, first_name: String) -> Relationship:
	var c := LifeCharacter.new()
	c.id = _state.take_person_id()
	c.first_name = first_name
	c.age = 30
	return _state.add_relation(Relationship.create(c, "friend", closeness, 10))
