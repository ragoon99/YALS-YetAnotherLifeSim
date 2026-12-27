extends GutTest
## My pets on the People tab: their section, every sheet about them, naming a new one, the cards
## when I grow up and when one dies, and what's left of them among my things.

const MAIN := preload("res://ui/main.tscn")
const TEST_SAVE := "user://test_saves/pet_sheets.json"
const TEST_PROFILE := "user://test_saves/pet_sheets_profile.json"
const TEST_SETTINGS := "user://test_saves/pet_sheets_settings.cfg"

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
	_state.country = ""
	_state.player.age = 30
	_state.player.money = 50000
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


# The People tab ----------------------------------------------------------------------------------

func test_pets_have_their_own_section() -> void:
	_people()
	assert_eq(_get_pet().accessibility_name, "Get a pet, Room for 3")
	var dog := _pet("dog")
	_people()
	assert_not_null(_row(dog))
	assert_string_contains(_row(dog).accessibility_name, "%s, Dog · 4 · " % dog["name"])
	assert_eq(_get_pet().accessibility_name, "Get another pet, Room for 2 more")
	_pet("cat")
	_pet("rabbit")
	_people()
	assert_null(_get_pet(), "a full house")


func test_children_and_family_come_before_pets_and_friends() -> void:
	for kind: String in ["friend", "boss", "sibling", "child", "partner"]:
		var person := LifeCharacter.new()
		person.id = 900 + _state.relations.size()
		person.first_name = kind
		var relation := Relationship.new()
		relation.person = person
		relation.kind = kind
		_state.relations.append(relation)
	_people()
	var order := _sections().filter(func(t: String) -> bool: return t not in ["Recent", "In memory"])
	assert_eq(order, ["Love life", "Children", "Family", "Pets", "At work", "Friends"])


func test_activities_lead_to_a_pet_as_well() -> void:
	_life.show_tab(4, false)
	assert_eq(_activity_label(), "Get a pet")
	_life.activity_selected.emit(Activities.GET_PET)
	assert_string_contains(_texts(), "Adopt from the shelter")
	_footer("Not now")
	assert_eq(_life.current_tab(), 4)
	for i in Pets.MAX_PETS:
		_pet("cat")
	assert_eq(_activity_label(), "", "a full house")
	_state.leisure.pets.clear()
	_state.player.age = 8
	assert_eq(_activity_label(), "Ask for a pet")
	_life.activity_selected.emit(Activities.GET_PET)
	assert_true(_modal().visible)
	_life.hide_modal()
	_state.leisure.used_this_year.append("pet_ask")
	assert_eq(_activity_label(), "", "asked this year")


func _activity_label() -> String:
	for row in Activities.available(_state):
		if row["id"] == Activities.GET_PET:
			return row["label"]
	return ""


func test_a_young_pet_with_a_long_kind_fits_the_screen() -> void:
	var raccoon := _state.pet_data.give(_state, "raccoon", 0)
	raccoon["name"] = "Mr. Whiskers"
	_open(PetDesk.PAGE, raccoon["id"])
	await wait_process_frames(4)
	assert_string_contains(_texts(), "Rescue raccoon · less than a year old")
	var panel := _modal().get_node("%Panel") as Control
	assert_lte(panel.get_combined_minimum_size().x, 360.0 * Palette.SCALE)


func test_children_ask_and_prison_has_no_pets_to_get() -> void:
	_state.player.age = 3
	_people()
	assert_null(_get_pet(), "too small to ask")
	assert_does_not_have(_sections(), "Pets")
	_state.player.age = 8
	_people()
	assert_eq(_get_pet().accessibility_name, "Ask for a pet, Once a year")
	_state.leisure.used_this_year.append("pet_ask")
	_people()
	assert_true(_get_pet().disabled)
	assert_eq(_get_pet().accessibility_name, "Ask for a pet, Asked this year")
	_state.leisure.used_this_year.clear()
	for r in _state.living(PetMoments.PARENTS):
		r.person.alive = false
	_people()
	assert_null(_get_pet(), "nobody to ask")
	_state.player.age = 30
	_state.legal.imprison(3)
	_people()
	assert_null(_get_pet())


func test_the_family_tree_stays_in_reach_when_pets_come_first() -> void:
	_state.relations.clear()
	var dog := _pet("dog")
	_people()
	assert_not_null(_row(dog))
	assert_eq(_sections()[0], "Pets")
	assert_not_null(_life.find_child("FamilyTreeLink", true, false))


# A pet's page ------------------------------------------------------------------------------------

func test_time_together_stays_on_the_page_and_can_be_repeated() -> void:
	var dog := _pet("dog")
	_open(PetDesk.PAGE, dog["id"])
	assert_string_contains(_texts(), "Dog · 4 years old")
	assert_string_contains(_texts(), "2 of 2 times left")
	var bond := int(dog["bond"])
	(_buttons()[0] as Button).pressed.emit()
	assert_gt(int(dog["bond"]), bond)
	assert_not_null(_find("Banner"))
	assert_true(_life.is_modal_open())
	assert_false(_modal().is_result())
	assert_string_contains(_texts(), "1 of 2 times left")
	assert_eq(_main.get("_last_action")["id"], "pets:play:%d" % dog["id"])
	_main.call("handle_back")
	assert_false(_life.is_modal_open())


func test_teaching_a_trick_comes_back_to_the_page() -> void:
	var dog := _pet("dog")
	_open(PetDesk.PAGE, dog["id"])
	_choose("Teach ")
	assert_eq(_buttons().size(), _state.pet_data.lessons(_state, dog["id"]).size())
	_main.call("handle_back")
	assert_string_contains(_texts(), "years old")
	_choose("Teach ")
	(_buttons()[0] as Button).pressed.emit()
	assert_not_null(_find("Banner"))
	assert_string_contains(_texts(), "years old")
	assert_has(_state.leisure.used_this_year, "trick:%d" % dog["id"])


func test_the_pet_show() -> void:
	var dog := _pet("dog")
	dog["tricks"] = ["sit", "paw", "roll"]
	_open(PetDesk.PAGE, dog["id"])
	_choose("Take %s to the pet show" % dog["name"])
	assert_string_contains(_texts(), "3 tricks")
	_footer("Not now")
	assert_string_contains(_texts(), "years old")
	assert_does_not_have(_state.leisure.used_this_year, "pet_show")
	_choose("Take %s to the pet show" % dog["name"])
	_footer("Sign us up")
	assert_has(_state.leisure.used_this_year, "pet_show")
	assert_not_null(_find("Banner"))


func test_giving_a_pet_away_asks_first() -> void:
	var dog := _pet("dog")
	_open(PetDesk.PAGE, dog["id"])
	_choose("Find ")
	_footer("%s stays" % dog["name"])
	assert_eq(_state.leisure.pets.size(), 1)
	_choose("Find ")
	_footer("Yes, a good one")
	assert_true(_state.leisure.pets.is_empty())
	assert_true(_modal().is_result())
	_life.modal_outside_pressed.emit()
	assert_false(_life.is_modal_open())


func test_the_vet_leads_to_one_more_good_year() -> void:
	var dog := _pet("dog")
	dog["age"] = int(dog["lifespan"]) - 1
	_open(PetDesk.PAGE, dog["id"])
	_choose("Take %s to the vet" % dog["name"])
	assert_not_null(_find("Banner"), "what the vet said")
	assert_eq(_texts().count("cherish the time"), 1)
	assert_eq(_buttons().size(), 3)
	_main.call("handle_back")
	assert_string_contains(_texts(), "years old")
	_choose("One more good year")
	assert_eq(_texts().count("cherish the time"), 1)
	_choose("Just stay home together")
	assert_true(dog["good_year"])
	assert_string_contains(_texts(), "years old")


func test_every_kind_has_a_page_at_every_age() -> void:
	for def in _state.pet_data.kinds:
		for old: bool in [false, true]:
			_state.leisure.pets.clear()
			var pet := _pet(def["id"])
			if old:
				pet["age"] = int(pet["lifespan"]) - 1
			pet["health"] = 30 if old else 90
			_open(PetDesk.PAGE, pet["id"])
			assert_gt(_buttons().size(), 1, def["id"])
			pet["warned"] = true
			var shown: Array[Dictionary] = []
			shown.assign(_state.pet_data.view(_state, pet["id"])["cards"])
			shown.append_array(PetMoments.good_year_options(_state, pet))
			for card in shown:
				assert_not_null(Icons.art(card["picture"]), "%s: %s" % [def["id"], card["picture"]])
				assert_ne(card["picture"], Icons.ART_FALLBACK if card.get("open") != "tricks" else "")
			pet["warned"] = false
			assert_false(_texts().contains("{"), _texts())
			assert_eq(_texts().contains("Old"), old, def["id"])
			_main.call("handle_back")


# A new pet ---------------------------------------------------------------------------------------

func test_a_bought_pet_gets_a_name() -> void:
	_open(PetDesk.NEW)
	_choose("Buy a dog")
	var dog: Dictionary = _state.leisure.pets[0]
	assert_true(dog["new"])
	assert_string_contains(_texts(), "What's my new dog called?")
	var hello := _find("Hello") as Button
	assert_eq(hello.text, "Hello, %s" % dog["name"])
	var second := _find("Names").get_child(1) as Button
	second.button_pressed = true
	assert_eq(hello.text, "Hello, " + second.text)
	var own := _find("OwnName") as LineEdit
	own.text = "  Sir {Barks} "
	own.text_changed.emit(own.text)
	assert_eq(hello.text, "Hello, Sir Barks")
	hello.pressed.emit()
	assert_eq(dog["name"], "Sir Barks")
	assert_false(dog["new"])
	assert_string_contains(_texts(), "Sir Barks")
	assert_string_contains(_texts(), "Dog · ")


func test_back_keeps_the_name_it_came_with() -> void:
	_open(PetDesk.NEW)
	_choose("Buy a cat")
	var cat: Dictionary = _state.leisure.pets[0]
	var name := String(cat["name"])
	_main.call("handle_back")
	assert_eq(cat["name"], name)
	assert_false(cat["new"])
	assert_false(_life.is_modal_open())


func test_a_pet_from_an_event_gets_a_name_too() -> void:
	_state.pending_events.assign([{"id": "shelter_dog", "target": 0}])
	_main.call("_next_step")
	_life.answer_made.emit(0)  # it has a picture, so its answers are on a sheet
	(_buttons()[0] as Button).pressed.emit()
	await wait_process_frames(2)
	_life.modal_outside_pressed.emit()
	await wait_process_frames(2)
	assert_eq(_state.leisure.pets.size(), 1)
	assert_string_contains(_texts(), "called?")
	(_find("Hello") as Button).pressed.emit()
	assert_false(_state.leisure.pets[0]["new"])


func test_a_pet_from_a_card_says_what_happened_while_i_name_it() -> void:
	_state.pending_events.assign([{"id": "leisure_stray_cat", "target": 0}])
	_main.call("_next_step")
	_life.answer_made.emit(0)
	assert_string_contains(_texts(), "The cat walked in like it owned the place.")
	assert_string_contains(_texts(), "What's my new cat called?")
	(_find("Hello") as Button).pressed.emit()
	_footer("Close")
	assert_false(_life.is_modal_open())
	assert_string_contains(_labels(_life.get_node("%EventCard")), "The cat walked in")


func test_an_answer_without_a_pet_opens_nothing() -> void:
	_state.pending_events.assign([{"id": "leisure_stray_cat", "target": 0}])
	_main.call("_next_step")
	await wait_process_frames(2)
	GameManager.new_clothes.assign(["cinema"])
	_life.answer_made.emit(1)
	await wait_process_frames(2)
	assert_false(_life.is_modal_open())
	GameManager.new_clothes.clear()


func test_an_unnamed_pet_is_asked_about_after_loading() -> void:
	_pet("dog")["new"] = true
	assert_eq(SaveIO.save(_state, TEST_SAVE), OK)
	assert_true(GameManager.continue_life())
	_main.call("_show_news_for_me")
	assert_string_contains(_texts(), "What's my new dog called?")


func test_asking_my_parents() -> void:
	_state.player.age = 8
	_open(PetDesk.ASK)
	var options := PetMoments.ask_options(_state)
	assert_eq(_buttons().size(), options.size())
	assert_string_contains(_texts(), "I can ask once a year")
	(_buttons()[0] as Button).pressed.emit()
	assert_has(_state.leisure.used_this_year, "pet_ask")
	if _state.leisure.pets.is_empty():
		assert_not_null(_find("Banner"))
	else:
		assert_not_null(_find("Hello"))


# What they cost, and the cards -------------------------------------------------------------------

func test_what_they_cost_leads_to_them_and_back() -> void:
	var dog := _pet("dog")
	_pet("cat")
	_main.call("_refresh")
	_life.show_tab(3, false)
	(_life.find_child("Row_pets", true, false) as Button).pressed.emit()
	var total := TextFormat.money(_state.pet_data.costs(_state)["total"])
	assert_string_contains(_texts(), "%s a year" % total)
	(_buttons()[0] as Button).pressed.emit()
	assert_string_contains(_texts(), String(dog["name"]))
	assert_eq((_find("BackButton") as Button).text, "My pets")
	_main.call("handle_back")
	assert_string_contains(_texts(), "%s a year" % total)
	_main.call("handle_back")
	assert_false(_life.is_modal_open())


func test_pets_are_no_money() -> void:
	var before := int(GameManager.session.money_summary()["net_worth"])
	_pet("horse")
	_state.leisure.collars.append({"id": 1, "kind": "dog", "name": "Rex", "from": 2050, "to": 2062})
	assert_eq(int(GameManager.session.money_summary()["net_worth"]), before)


func test_a_goodbye_shows_its_picture_and_leaves_a_collar() -> void:
	var dog := _pet("dog")
	dog["bond"] = 90
	_state.leisure.pets.erase(dog)
	PetMoments.on_died(_state, dog, false)
	_main.call("_next_step")
	var card := _life.get_node("%EventCard") as EventCard
	assert_not_null(card.find_child("Framed", true, false))
	assert_string_contains(_labels(card), String(dog["name"]))
	var kept := false
	for i in card.choices().size():
		kept = kept or card.choices()[i].accessibility_name.to_lower().contains("collar")
	assert_true(kept, "keeping it is one of the answers")
	_state.leisure.collars.append(_state.leisure.goodbyes[0])
	var things := Things.keepsakes(_state)
	assert_eq(things[0]["name"], "%s's collar" % dog["name"])
	_state.player.age = 30
	_main.call("_open_collection", "shelves")
	assert_not_null(_find("Keepsakes"))
	assert_string_contains(_texts(), "%s's collar" % dog["name"])


func test_growing_up_asks_who_takes_the_pet() -> void:
	if _state.living(PetMoments.PARENTS).is_empty():
		pass_test("no parents in this life")
		return
	var dog := _pet("dog")
	_state.player.age = 18
	PetMoments.on_grown_up(_state)
	_main.call("_next_step")
	var card := _life.get_node("%EventCard") as EventCard
	assert_string_contains(_labels(card), String(dog["name"]))
	assert_string_contains(_labels(card), "Dog, ")
	_life.answer_made.emit(1)
	assert_true(dog["parents"])
	_people()
	assert_not_null(_row(dog), "it's still listed")
	assert_eq(_get_pet().accessibility_name, "Get another pet, Room for 3 more")


func _pet(kind: String) -> Dictionary:
	return _state.pet_data.give(_state, kind, 4)


func _open(step: String, id := 0) -> void:
	_life.pet_selected.emit(step, id)


func _people() -> void:
	_life.hide_modal()
	_main.call("_refresh")
	_life.show_tab(1, false)


func _page() -> PeoplePage:
	return _life.find_children("*", "PeoplePage", true, false)[0] as PeoplePage


func _row(pet: Dictionary) -> Button:
	return _page().find_child("Pet_%d" % int(pet["id"]), true, false) as Button


func _get_pet() -> Button:
	return _page().find_child("GetPet", true, false) as Button


func _sections() -> Array:
	return _page().find_children("*", "Label", true, false).filter(func(l: Label) -> bool:
		return l.theme_type_variation == &"SectionLabel").map(func(l: Label) -> String: return l.text)


func _modal() -> EventModal:
	return _life.get_node("%EventModal") as EventModal


func _find(named: String) -> Node:
	return _modal().find_child(named, true, false)


func _buttons() -> Array[Node]:
	return _modal().get_node("%Choices").find_children("*", "Button", false, false)


func _choose(text: String) -> void:
	for button: Button in _buttons():
		if button.accessibility_name.begins_with(text):
			button.pressed.emit()
			return
	fail_test("no choice %s in %s" % [text, _buttons().map(
			func(b: Button) -> String: return b.accessibility_name)])


func _footer(text: String) -> void:
	for button: Button in _modal().find_children("*", "Button", true, false):
		if button.text == text and button.is_visible_in_tree():
			button.pressed.emit()
			return
	fail_test("no button " + text)


func _texts() -> String:
	return _labels(_modal())


func _labels(node: Node) -> String:
	var out := PackedStringArray()
	for label: Label in node.find_children("*", "Label", true, false):
		if not label.is_queued_for_deletion():
			out.append(label.text)
	return "\n".join(out)
