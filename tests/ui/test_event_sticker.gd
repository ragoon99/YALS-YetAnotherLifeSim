extends GutTest
## Whoever an event is about, as a sticker on its card: when they're there, how they take my
## answer, and that they're stuck on only once.

const MAIN := preload("res://ui/main.tscn")
const TEST_SAVE := "user://test_saves/event_sticker.json"
const TEST_PROFILE := "user://test_saves/event_sticker_profile.json"
const TEST_SETTINGS := "user://test_saves/event_sticker_settings.cfg"

var _card: EventCard
var _sticker: EventSticker


func before_each() -> void:
	Settings.reduce_motion = false
	_card = add_child_autofree(EventCard.new())
	_card.size.x = 650
	_sticker = _card.get("_sticker")
	_card.show_quiet("A quiet year", "")


func after_all() -> void:
	Settings.reduce_motion = false
	GameManager.save_path = GameManager.DEFAULT_SAVE_PATH
	ProfileManager.profile_path = ProfileManager.DEFAULT_PROFILE_PATH
	ProfileManager.load_profile()
	Settings.path = Settings.DEFAULT_PATH
	Settings.load_settings()


func _event(extra := {}) -> Dictionary:
	var person := LifeCharacter.new()
	person.id = 7
	person.first_name = "Lena"
	person.gender = "female"
	person.age = 33
	var event := {"text": "Lena asked me to give a speech at her wedding.", "person": person,
			"relation": "Close friend", "closeness": 60, "position": 1, "total": 1, "art": "letter",
			"choices": [{"label": "Yes"}, {"label": "No"}]}
	event.merge(extra, true)
	return event


func _done(event: Dictionary, change: int) -> Dictionary:
	return {"event": event, "choice": "Yes", "text": "They cried.", "tag": "", "good": true,
			"chips": [] as Array[Dictionary], "next": false, "bond_change": change}


func _wait_until_stuck() -> void:
	for i in 3:
		_sticker._process(2.0)


func test_events_about_someone_or_something_have_one() -> void:
	_card.show_event(_event())
	assert_true(_sticker.visible)
	assert_eq((_sticker.get("_thing") as Array).size(), 2, "with the letter")
	_card.show_event(_event({"person": null, "kicker": "In court", "art": ""}))
	assert_false(_sticker.visible)
	_card.show_event(_event({"company": "blorp", "mood": "good"}))
	assert_false(_sticker.visible, "a tip shows the portrait at the left")
	assert_true((_card.get("_picture") as Control).visible)
	_card.show_quiet("A quiet year", "")
	assert_false(_sticker.visible)


func test_an_object_alone_is_stuck_on_once_and_gets_more_crooked() -> void:
	var event := _event({"person": null, "art": "tooth", "text": "My first tooth fell out."})
	_card.show_event(event)
	assert_true(_sticker.visible and _sticker.is_moving())
	assert_true((_sticker.get("_person") as Array).is_empty())
	_wait_until_stuck()
	assert_false(_sticker.is_moving())
	var tilt := float(_sticker.get("_tilt"))
	_card.show_done(_done(event, 0))
	assert_false(_sticker.is_moving())
	assert_almost_eq(absf(float(_sticker.get("_tilt"))), absf(tilt) + EventSticker.ANSWERED_TILT, 0.01)
	_card.show_event(_event())
	assert_eq((_sticker.get("_person") as Array).size(), 2, "somebody again")
	assert_eq(_sticker.custom_minimum_size.y, 0.0)


func test_the_edge_of_an_object_is_white_and_round_it() -> void:
	var made := IconSticker.pair("tire")
	assert_eq(made[0].get_size(), made[1].get_size())
	assert_gt(made[0].get_width(), Icons.art("tire").get_width())
	var edge := made[1].get_image()
	for y in range(0, edge.get_height(), 7):
		for x in range(0, edge.get_width(), 7):
			var dot := edge.get_pixel(x, y)
			assert_eq(Color(dot, 1.0), Color.WHITE)
	assert_same(made[0], IconSticker.pair("tire")[0], "made once")


func test_they_take_my_answer_well_or_badly() -> void:
	var event := _event()
	_card.show_event(event)
	assert_eq(_sticker.get("_mood"), "calm")
	for spec: Array in [[1, "calm"], [10, "happy"], [-1, "calm"], [-8, "sad"]]:
		_card.show_done(_done(event, spec[0]))
		assert_eq(_sticker.get("_mood"), spec[1], str(spec[0]))
		assert_eq((_sticker.get("_heart") as Array).is_empty(), spec[1] != "happy")
	event["closeness"] = 100
	_card.show_done(_done(event, 2))
	assert_eq(_sticker.get("_mood"), "happy", "there was no room for more")
	(event["person"] as LifeCharacter).alive = false
	_card.show_done(_done(event, 10))
	assert_eq(_sticker.get("_mood"), "tired")
	assert_true((_sticker.get("_heart") as Array).is_empty())


func test_they_are_stuck_on_once() -> void:
	var event := _event()
	_card.show_event(event)
	assert_true(_sticker.is_moving())
	_card.hold_stickers(true)
	_wait_until_stuck()
	assert_true(_sticker.is_moving(), "waits under the turning page")
	_card.hold_stickers(false)
	_wait_until_stuck()
	assert_false(_sticker.is_moving())
	_card.show_event(event)
	assert_false(_sticker.is_moving(), "filled again")
	_card.show_done(_done(event, 10))
	assert_true(_sticker.is_moving(), "the heart")
	assert_eq(_sticker.get("_since"), INF, "but not Lena")
	_wait_until_stuck()
	_card.show_past({"name": "Tom", "text": "Before.", "relation": "", "choice": "", "outcome": "",
			"tag": "", "good": true, "chips": [] as Array[Dictionary]})
	assert_false(_sticker.visible, "an old event doesn't know how they looked")
	_card.show_done(_done(event, 10))
	assert_true(_sticker.visible)
	assert_false(_sticker.is_moving(), "back from an old event")
	_card.show_event(_event({"text": "Lena moved away."}))
	assert_true(_sticker.is_moving(), "another event about her")
	_wait_until_stuck()
	var again := _event({"text": "Lena moved away."})
	(again["person"] as LifeCharacter).age += 5
	_card.show_event(again)
	assert_true(_sticker.is_moving(), "the same one years later")


func test_no_motion_when_it_is_off() -> void:
	Settings.reduce_motion = true
	_card.show_event(_event())
	_card.show_done(_done(_event(), 10))
	assert_false(_sticker.is_moving())


func test_a_long_name_keeps_its_line_to_itself() -> void:
	for relation: String in ["Friend", "A very long relation that goes on to the end of the line"]:
		_card.show_event(_event({"relation": relation}))
		await wait_process_frames(2)
		assert_eq(_sticker.can_reach_up, relation == "Friend")
	_card.show_event(_event({"total": 2}))
	await wait_process_frames(2)
	assert_false(_sticker.can_reach_up, "the counter is there")


func test_who_is_on_the_card_is_not_in_my_room_too() -> void:
	GameManager.save_path = TEST_SAVE
	SaveIO.delete(TEST_SAVE)
	ProfileManager.profile_path = TEST_PROFILE
	SaveIO.delete(TEST_PROFILE)
	ProfileManager.load_profile()
	Settings.path = TEST_SETTINGS
	DirAccess.remove_absolute(TEST_SETTINGS)
	var main: Control = add_child_autofree(MAIN.instantiate())
	(main.get_child(0).get_node("%NewLifeButton") as Button).pressed.emit()
	var life := main.get_child(0) as LifeScreen
	var state := GameManager.session.state
	state.player.age = 30
	var room: RoomScene = life.get("_room")
	var mother := state.relations[0]
	state.pending_events = [{"id": "people_parent_advice", "target": mother.person.id}]
	main.call("_show_card")
	assert_true(((life.get_node("%EventCard") as EventCard).get("_sticker") as Control).visible)
	assert_null(room.get("_visitor"))
	assert_eq(room.get("_asker"), mother.person, "I still wonder what to tell her")
	life.show_card("event", {"event": _event({"company": "blorp", "mood": "good"})})
	assert_not_null(room.get("_visitor"), "a tip leaves them their chair")
	await wait_process_frames(2)
