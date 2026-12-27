extends GutTest
## Long sections of the People page: the closest three, and everybody in a sheet with a search and
## filters.

const MAIN := preload("res://ui/main.tscn")
const TEST_SAVE := "user://test_saves/people_list.json"
const TEST_PROFILE := "user://test_saves/people_list_profile.json"
const TEST_SETTINGS := "user://test_saves/people_list_settings.cfg"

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
	_life.show_tab(1, false)


func after_each() -> void:
	await wait_process_frames(2)


func after_all() -> void:
	GameManager.save_path = GameManager.DEFAULT_SAVE_PATH
	ProfileManager.profile_path = ProfileManager.DEFAULT_PROFILE_PATH
	ProfileManager.load_profile()
	Settings.path = Settings.DEFAULT_PATH
	Settings.load_settings()
	TextFormat.currency_symbol = "$"


func test_only_long_sections_outside_the_family_are_cut() -> void:
	for i in 5:
		_friend(40 + i, "Friend%d" % i)
	_main.call("_refresh")
	assert_eq(_rows(), 5, "five still fit")
	assert_null(_page().find_child("ShowAll_Friends", true, false))
	_friend(90, "Hana")
	for i in 7:
		_friend(50, "Sib%d" % i, "sibling")
	_main.call("_refresh")
	assert_eq(_names(_page()).filter(func(n: String) -> bool: return n.begins_with("Sib")).size(), 7,
			"the family always stays whole")
	var friends := _names(_page()).filter(func(n: String) -> bool:
		return n.begins_with("Friend") or n.begins_with("Hana"))
	assert_eq(friends, ["Hana", "Friend4", "Friend3"], "the closest three")
	assert_string_contains((_page().find_child("ShowAll_Friends", true, false) as Button)
			.accessibility_name, "Show all 6")


func test_the_newest_three_in_memory() -> void:
	for i in 6:
		var r := _friend(50, "Late%d" % i)
		r.person.alive = false
		r.died_at = 10 + i
	_main.call("_refresh")
	assert_eq(_names(_page()).filter(func(n: String) -> bool: return n.begins_with("Late")),
			["Late5", "Late4", "Late3"])
	_open("Inmemory")
	assert_eq(_shown(), ["Late5", "Late4", "Late3", "Late2", "Late1", "Late0"])
	assert_null(_modal().find_child("Filters", true, false), "nothing to filter by")


func test_everybody_with_a_search_and_filters() -> void:
	for i in 12:
		_friend(5 + i * 8, "Friend%d" % i)
	_main.call("_refresh")
	_open("Friends")
	assert_eq(_shown().size(), 12)
	assert_eq(_shown()[0], "Friend11", "closest first")
	_chip("Drifting 2").pressed.emit()
	assert_eq(_shown(), ["Friend1", "Friend0"])
	assert_string_contains(_texts(), "We never had that coffee")
	_chip("Close 5").pressed.emit()
	assert_eq(_shown().size(), 5)
	_chip("All 12").pressed.emit()
	(_modal().find_child("Search", true, false) as LineEdit).text_changed.emit("friend7")
	assert_eq(_shown(), ["Friend7"])


func test_back_from_somebody_leads_to_the_list_as_it_was() -> void:
	for i in 12:
		_friend(5 + i * 8, "Friend%d" % i)
	_main.call("_refresh")
	_open("Friends")
	_chip("Drifting 2").pressed.emit()
	(_modal().find_children("Person_*", "Button", true, false).filter(func(b: Button) -> bool:
		return b.visible)[0] as Button).pressed.emit()
	assert_string_contains(_texts(), "Friend1")
	assert_true(bool(_main.call("_go_back")))
	assert_eq(_shown(), ["Friend1", "Friend0"], "still only those I'm losing")
	(_modal().find_child("Close", true, false) as Button).pressed.emit()
	assert_false(_life.is_modal_open())
	_open("Friends")
	assert_eq(_shown().size(), 12, "a new look starts with everyone")


func test_only_friends_can_drift_away() -> void:
	for i in 8:
		_friend(10, "Ex%d" % i, "ex")
	_main.call("_refresh")
	_open("Exes")
	assert_eq(_modal().find_child("Filters", true, false).get_child_count(), 2)


func _friend(closeness: int, called: String, kind := "friend") -> Relationship:
	var r := _state.add_relation(Relationship.create(GameManager.session.people.make(_state, "female",
			30, "Mwangi"), kind, closeness, 20))
	r.person.first_name = called
	return r


func _page() -> PeoplePage:
	return _life.get_node("%PeoplePage") as PeoplePage


func _open(section: String) -> void:
	(_page().find_child("ShowAll_" + section, true, false) as Button).pressed.emit()


func _modal() -> EventModal:
	return _life.get_node("%EventModal") as EventModal


func _chip(text: String) -> Button:
	for chip: Button in _modal().find_child("Filters", true, false).get_children():
		if chip.text == text:
			chip.set_pressed_no_signal(true)
			return chip
	fail_test("no filter " + text)
	return null


# First names of the rows under a node, in order.
func _names(under: Node) -> Array:
	return under.find_children("*", "Label", true, false).filter(func(l: Label) -> bool:
		return l.theme_type_variation == &"RowTitle").map(
			func(l: Label) -> String: return l.text.get_slice(" ", 0))


func _rows() -> int:
	return _names(_page()).filter(func(n: String) -> bool: return n.begins_with("Friend")).size()


func _shown() -> Array:
	return _modal().find_children("Person_*", "Button", true, false).filter(func(b: Button) -> bool:
		return b.visible).map(func(b: Button) -> String:
			return b.accessibility_name.get_slice(" ", 0))


func _texts() -> String:
	return " ".join(_modal().find_children("*", "Label", true, false).filter(func(l: Label) -> bool:
		return l.is_visible_in_tree()).map(func(l: Label) -> String: return l.text))
