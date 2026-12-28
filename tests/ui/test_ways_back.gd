extends GutTest
## A sheet opened from another one leads back to it, with the arrow at its top and with the phone's
## Back. Sheets opened from a page just close.

const MAIN := preload("res://ui/main.tscn")
const TEST_SAVE := "user://test_saves/ways_back.json"
const TEST_PROFILE := "user://test_saves/ways_back_profile.json"
const TEST_SETTINGS := "user://test_saves/ways_back_settings.cfg"
const PIECE := "one_eyed_bear"
const PIECE_NAME := "Bear with one eye"

var _main: Control
var _life: LifeScreen
var _state: GameState
var _mom: Relationship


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
	_mom = _state.living(["mother"])[0]
	_main.call("_refresh")
	_main.call("_next_step")


func after_each() -> void:
	await wait_process_frames(2)


func after_all() -> void:
	GameManager.save_path = GameManager.DEFAULT_SAVE_PATH
	ProfileManager.profile_path = ProfileManager.DEFAULT_PROFILE_PATH
	ProfileManager.load_profile()
	Settings.path = Settings.DEFAULT_PATH
	Settings.load_settings()
	TextFormat.currency_symbol = "$"


func test_a_sheet_from_a_page_just_closes() -> void:
	_life.person_selected.emit(_mom.person.id)
	assert_null(_arrow())
	assert_true(_phone_back())
	assert_false(_life.is_modal_open())


func test_gifts_and_questions_lead_back_to_the_person() -> void:
	var name := _mom.person.first_name
	_life.person_selected.emit(_mom.person.id)
	_leads_back(_choose.bind("Give a gift"), name)
	_choose("Give a gift")
	assert_string_contains(_texts(), "Bank ")
	_life.modal_outside_pressed.emit()
	assert_false(_life.is_modal_open(), "a tap outside closes it all")
	var partner := _person("partner")
	_life.person_selected.emit(partner.person.id)
	_leads_back(_choose.bind("Break up"), partner.person.first_name)


func test_no_way_back_from_a_result() -> void:
	_life.person_selected.emit(_mom.person.id)
	_choose("Give a gift")
	(_modal().get_node("%Choices").get_child(0) as Button).pressed.emit()
	assert_true(_life.is_showing_result())
	assert_null(_arrow())
	_phone_back()
	assert_true(_life.is_modal_open(), "the person again")
	assert_null(_arrow(), "which was opened from the page")
	_phone_back()
	assert_false(_life.is_modal_open())


func test_homes_lead_back_to_the_neighborhoods() -> void:
	_life.money_action_selected.emit("buy_home")
	assert_null(_arrow())
	_leads_back(_pick.bind("open:buy_home@suburbs"), "Where to live?")


func test_what_i_own_leads_back_to_its_kind() -> void:
	_state.finances.stocks.add_shares("beige", 40, 760)
	_state.home = Home.new()
	_state.home.def_id = "studio"
	_state.home.value = 90000
	var pick := _life.shop_picked
	pick.emit("kind:homes")
	assert_null(_arrow(), "straight from the page")
	_leads_back(pick.emit.bind(CollectionSheets.PICK + "asset:home"), "Homes")
	_leads_back(pick.emit.bind("open:buy_home"), "Homes")
	_life.hide_modal()
	pick.emit("kind:shares")
	assert_null(_arrow())
	_leads_back(pick.emit.bind("company:beige"), "Shares and funds")
	_leads_back(pick.emit.bind("market"), "Shares and funds")


func test_amounts_lead_back_to_what_i_put_them_in() -> void:
	_state.finances.investments["crypto"] = 5000
	var car := Car.new()
	car.def_id = "sensible_compact"
	car.value = 9000
	car.condition = 80
	_state.cars.append(car)
	for thing: Array in [["inv:crypto", "Cash out"], ["car:0", "Mod it"]]:
		(_main.get("_trail") as Array).clear()
		_main.call("_open_asset", thing[0])
		assert_null(_arrow())
		var name := _label("AssetName")
		_leads_back(_choose.bind(thing[1]), name)
		_choose(thing[1])
		(_one("NotNow") as Button).pressed.emit()
		assert_eq(_label("AssetName"), name, "Not now goes back too")
	var ask := {"title": "Sure?", "text": "", "yes": "Yes", "no": "No"}
	_leads_back(func() -> void:
		(_main.get("_options") as Array).assign([{"id": "x", "confirm": ask}])
		_main.call("_on_asset_choice", 0), _label("AssetName"))


func test_courses_lead_back_to_the_list() -> void:
	_state.player.age = 18
	_state.education.stage = ""
	_state.education.add_degree("high_school")
	_life.work_action_selected.emit("university")
	var courses := _modal().get_node("%Choices").find_children("*", "Button", true, false).filter(
			func(b: Button) -> bool: return not b.disabled)
	_leads_back((courses[-1] as Button).pressed.emit, "Choose a course")


func test_the_market_a_company_and_its_boss() -> void:
	_life.money_action_selected.emit("invest")
	assert_null(_arrow())
	_leads_back(_pick.bind("company:blorp"), "The market")
	_pick("company:blorp")
	_leads_back(_pick.bind("boss:blorp"), _label("SheetTitle"))
	_phone_back()
	_phone_back()
	assert_false(_life.is_modal_open())
	_pick("company:blorp")
	assert_eq(_arrow().text, "The market", "also from the page")
	_life.hide_modal()
	_life.news_requested.emit()
	_leads_back(_pick.bind("company:blorp"), "World news")


func test_my_things_and_the_shops() -> void:
	_own(PIECE)
	_things("shelves")
	assert_null(_arrow())
	_leads_back(_things.bind("piece:" + PIECE), "My things")
	_things("piece:" + PIECE)
	_leads_back(_things.bind("sell:" + PIECE), PIECE_NAME)
	_leads_back(_things.bind("where:" + PIECE), PIECE_NAME)
	_things("where:" + PIECE)
	_leads_back(_things.bind("least:" + PIECE), "Where shall I sell it?")
	_things("shelves")
	_leads_back(_things.bind("shops"), "My things")
	_things("shops")
	for shop: String in ["dealer", "auction", "fancy"]:
		_leads_back(_things.bind(shop), "Shops and sales")
	_things("dealer")
	_leads_back(_things.bind("offer"), "The dealer")
	_things("offer")
	_leads_back(_things.bind("sell:" + PIECE), "What shall I sell?")
	_things("auction")
	for page: String in ["regulars", "consign"]:
		_leads_back(_things.bind(page), "The auction")
	_life.hide_modal()
	_things("shops")
	assert_null(_arrow(), "straight from the page")


func test_the_arrow_always_has_a_name() -> void:
	_own(PIECE)
	_things("shops")
	_things("auction")
	_things("regulars")
	_things("consign")
	assert_eq(_arrow().text, "The auction")


func test_the_pages_of_my_will() -> void:
	_own(PIECE)
	_life.money_action_selected.emit("write_will")
	assert_null(_arrow())
	for page: Array in [["willmoney", "Who gets my money?"], ["willthings", "What happens to my things?"],
			["gift", "Leave something special"]]:
		_leads_back(_things.bind(page[0]), "My will")
		_things(page[0])
		_leads_back(_things.bind("who:" + String({"willmoney": "money", "willthings": "things",
				"gift": PIECE}[page[0]])), page[1])
		_phone_back()
	_things("gift")
	_things("who:" + PIECE)
	_things("set:%s:%d" % [PIECE, _mom.person.id])
	assert_eq(_arrow().text, "My will", "the answered question is gone")


func test_hobbies() -> void:
	_state.leisure.take_up("guitar", 34.0, 30)
	_life.activity_selected.emit("hobbies")
	assert_null(_arrow())
	_leads_back(func() -> void: (_one("Hobby_guitar") as Button).pressed.emit(), "Back")
	(_one("Hobby_guitar") as Button).pressed.emit()
	_leads_back(func() -> void: (_one("Work") as Button).pressed.emit(), "Back")


func test_trying_out_for_a_hobbys_job_leads_back_to_the_hobby() -> void:
	_state.leisure.take_up("piano", 90.0, 30)
	_state.education.stage = ""
	_life.activity_selected.emit("hobbies")
	(_one("Hobby_piano") as Button).pressed.emit()
	_leads_back(func() -> void: (_one("GoPro") as Button).pressed.emit(), "Piano")


func test_back_on_a_repeated_result_opens_nothing() -> void:
	_life.activity_selected.emit("fitness")
	_modal().choice_selected.emit(0)
	assert_ne(_main.get("_last_action"), {}, "it can be repeated")
	_life.modal_outside_pressed.emit()
	_life.modal_outside_pressed.emit()  # the sheet it came from
	assert_false(_life.is_modal_open())
	_state.health.used_this_year.clear()
	_main.call("_on_repeat")
	assert_true(_life.is_showing_result())
	assert_true(_phone_back())
	assert_false(_life.is_modal_open(), "back on the page")


func test_who_is_coming_and_the_diary() -> void:
	for i in 5:
		_person("friend")
	_life.activity_selected.emit("goout")
	_leads_back(func() -> void: (_one("Everybody") as Button).pressed.emit(), "Go out")
	_life.hide_modal()
	_life.activity_selected.emit("quiet")
	_leads_back(_choose.bind("Write in my diary"), "Quiet time")


func test_the_faces_stay_where_they_are_when_i_pick() -> void:
	for i in 5:
		_person("friend").closeness = 50 + i
	var partner := _person("partner")
	partner.person.first_name = "Zuri"
	partner.closeness = 40
	_life.activity_selected.emit("goout")
	var before := _faces()
	assert_eq(before[1], "Zuri", "after Alone")
	((_one("Company").get_child(1) as Control).get_child(3) as Button).pressed.emit()
	assert_eq(_faces(), before)
	(_one("Everybody") as Button).pressed.emit()
	assert_string_contains(_texts(), "Love life first, then closest.")


func test_what_it_did_to_them_is_on_the_result() -> void:
	_mom.person.set_stat("happiness", 50)
	_mom.person.first_name = "Grace"
	_life.person_selected.emit(_mom.person.id)
	_choose("Chat")
	assert_string_contains(_texts(), "Grace: Happiness +1")
	_phone_back()
	_choose("Chat")
	assert_false(_texts().contains("Grace: Happiness"))
	assert_string_contains(_texts(), "Grace has had a good year with me already.")
	assert_false(_texts().contains("has seen a lot of you"))
	_phone_back()
	_choose("Insult")
	assert_string_contains(_texts(), "Grace: Happiness −5")
	assert_false(_texts().contains("good year"))
	_phone_back()
	assert_false(_texts().contains("Unhappy"))
	_phone_back()
	_mom.person.set_stat("happiness", 29)
	_life.person_selected.emit(_mom.person.id)
	assert_string_contains(_texts(), "Unhappy")


# The sheet that open shows says where it leads back to, and does so both ways.
func _leads_back(open: Callable, to: String) -> void:
	var before := _texts()
	for back: Callable in [func() -> void: _arrow().pressed.emit(), _phone_back]:
		open.call()
		assert_ne(_texts(), before, "another sheet, from " + to)
		if _arrow() == null:
			fail_test("no way back to " + to)
			return
		assert_eq(_arrow().text, to)
		back.call()
		assert_eq(_texts(), before, "back to " + to)


func _phone_back() -> bool:
	return _main.call("handle_back")


func _arrow() -> Button:
	return _modal().find_child("BackButton", true, false) as Button


func _choose(text: String) -> void:
	for button: Button in _modal().get_node("%Choices").find_children("*", "Button", true, false):
		if button.accessibility_name.begins_with(text):
			button.pressed.emit()
			return
	fail_test("no choice " + text)


func _pick(pick: String) -> void:
	_life.shop_picked.emit(pick)


func _things(pick: String) -> void:
	_pick(CollectionSheets.PICK + pick)


func _own(id: String) -> void:
	_state.finances.collection.pieces[id] = {"luck": 1.0, "guess": 1.1, "known": false,
			"condition": Collection.Condition.GOOD, "fake": false, "paid": 100, "got": 20,
			"how": "dealer", "owners": []}
	_main.call("_refresh")


func _person(kind: String) -> Relationship:
	return _state.add_relation(Relationship.create(GameManager.session.people.make(_state, "female",
			30), kind, 60, 0))


func _faces() -> Array:
	return _one("Company").get_child(1).get_children().map(
			func(b: Button) -> String: return b.accessibility_name)


func _modal() -> EventModal:
	return _life.get_node("%EventModal") as EventModal


func _one(named: String) -> Node:
	return _modal().find_child(named, true, false)


func _label(named: String) -> String:
	return (_one(named) as Label).text


func _texts() -> String:
	var out := PackedStringArray()
	for label: Label in _modal().get_node("%Panel").find_children("*", "Label", true, false):
		if label.is_visible_in_tree():
			out.append(label.text)
	return "\n".join(out)
