extends GutTest
## The market, a company's sheet, My shares and a bankruptcy, driven through the real screens.

const MAIN := preload("res://ui/main.tscn")
const TEST_SAVE := "user://test_saves/market_ui.json"
const TEST_PROFILE := "user://test_saves/market_profile.json"
const TEST_SETTINGS := "user://test_saves/market_settings.cfg"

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
	_state.player.age = 30
	_state.player.money = 50000


func after_each() -> void:
	await wait_process_frames(2)


func after_all() -> void:
	GameManager.save_path = GameManager.DEFAULT_SAVE_PATH
	ProfileManager.profile_path = ProfileManager.DEFAULT_PROFILE_PATH
	ProfileManager.load_profile()
	Settings.path = Settings.DEFAULT_PATH
	Settings.load_settings()
	TextFormat.currency_symbol = "$"


func test_invest_opens_the_market_and_a_company() -> void:
	_life.money_action_selected.emit("invest")
	var listed := 8 + WildMarket.coins(_state.finances.stocks, _state.assets.companies).size()
	assert_eq(_find("Company_*").size(), listed)
	assert_not_null(_one("PriceStrip"))
	_press("Company_blorp")
	assert_string_contains(_label("SheetTitle"), "Blorp")
	assert_null(_one("Sides"), "nothing to sell")
	_press("BackButton")
	assert_eq(_find("Company_*").size(), listed, "back on the market")


func test_a_companys_boss_opens_their_story() -> void:
	_state.finances.stocks.boss("blorp")["told"] = [{"year": _state.year - 1, "percent": -23},
			{"year": _state.year, "percent": 12}]
	_open("blorp")
	assert_string_contains((_one("Boss") as Button).accessibility_name, "The Button, part 2")
	_press("Boss")
	assert_eq(_label("PersonName"), "Juno Blink")
	var story := _texts(_one("Story"))
	assert_string_contains(story, "Juno finds a red button")
	assert_string_contains(story, "Age 29")
	assert_string_contains(story, "23%")
	_life.modal_outside_pressed.emit()
	_open(Companies.FUND)
	assert_null(_one("Boss"), "nobody runs the fund")


func test_the_owners_vote_is_answered_on_the_card() -> void:
	var market := _state.finances.stocks
	market.add_shares("blorp", 12, 372)
	for i in StockMarket.PARTS:
		(market.boss("blorp")["told"] as Array).append({"year": _state.year, "percent": 1})
	_state.pending_events.assign([{"id": "vote", "target": 0, "company": "blorp"}])
	_main.call("_show_card")
	var card := _one("EventCard") as EventCard
	assert_string_contains(_texts(card), "Juno Blink")
	assert_eq(card.choices().size(), 3)
	card.choices()[1].pressed.emit()
	assert_eq(market.boss("blorp")["vote"], "against")
	assert_string_contains(_texts(card), "I voted against it.")


func test_the_work_tab_leads_to_the_company_i_work_for() -> void:
	_state.job = Job.new()
	_state.job.career_id = "software_engineer"
	_state.job.employer = "blorp"
	_state.education = Education.new()
	_state.finances.stocks.add_shares("blorp", 12, 372)
	_main.call("_refresh")
	_life.show_tab(2, false)
	await wait_process_frames(2)
	var row := _one("EmployerRow") as Button
	assert_not_null(row)
	assert_string_contains(row.accessibility_name, "I own 12 shares")
	row.pressed.emit()
	assert_eq(_label("SheetTitle"), "Blorp")


func test_selling_a_recalled_car_shows_the_money() -> void:
	var car := Car.new()
	car.def_id = "rusty_hatchback"
	car.value = 3000
	_state.cars.assign([car])
	_state.pending_events.assign([{"id": "recall", "target": 0, "company": "putter"}])
	_main.call("_show_card")
	var card := _one("EventCard") as EventCard
	card.choices()[2].pressed.emit()
	assert_eq(_state.player.money, 53000)
	assert_string_contains(_texts(card), "Bank +")


func test_a_tip_can_be_asked_about_and_then_bought() -> void:
	var market := _state.finances.stocks
	var who := Relationship.create(_state.player, "friend", 60, 20)
	who = Relationship.from_dict(who.to_dict())
	who.person.id = _state.take_person_id()
	who.person.first_name = "Timur"
	_state.add_relation(who)
	market.tip = {"company": "blorp", "who": who.person.id, "age": 30, "shares": 0, "asked": "",
			"source": 0, "price": float(market.price("blorp")), "solid": true}
	_state.pending_events.assign([{"id": "tip", "target": who.person.id, "company": "blorp"}])
	_main.call("_show_card")
	var card := _one("EventCard") as EventCard
	assert_string_contains(_texts(card), "Timur")
	card.choices()[1].pressed.emit()
	assert_false(card.is_year_done(), "the tip comes back")
	card.next_pressed.emit()
	assert_eq(card.choices().size(), 2)
	card.choices()[0].pressed.emit()
	assert_gt(market.shares("blorp"), 0)


func test_the_counter_gives_way_to_what_is_beside_the_name() -> void:
	var card := EventCard.new()
	add_child_autofree(card)
	card.size.x = 650  # as on a phone
	for relation: String in ["Tips", "Coworker · tips: 12 right, 23 wrong, and more to tell"]:
		card.show_event({"text": "Hm.", "kicker": "Blorp", "company": "blorp",
				"mood": "good", "relation": relation, "position": 1, "total": 2,
				"choices": [{"label": "OK"}]})
		await wait_process_frames(2)
		var counts := card.find_children("*", "Label", true, false).filter(
				func(l: Label) -> bool: return l.text == "Event 1 of 2")
		assert_eq((counts[0] as Label).visible, relation == "Tips")


func test_buy_then_sell_on_the_same_sheet() -> void:
	_open("blorp")
	var price := _state.finances.stocks.price("blorp")
	assert_eq(_count(), 10)
	(_one("More") as Button).button_down.emit()
	assert_eq(_count(), 11)
	_press("Go")
	assert_eq(_state.finances.stocks.shares("blorp"), 11)
	assert_eq(_state.player.money, 50000 - 11 * price - Stocks.fee(11 * price))
	assert_string_contains(_label("Done"), "11 shares")
	assert_not_null(_one("Sides"), "can sell now")
	(_one("Sides").get_child(0).get_child(1) as Button).pressed.emit()
	assert_eq(_count(), 11, "all of them")
	(_one("Less") as Button).button_down.emit()
	_press("Go")
	assert_eq(_state.finances.stocks.shares("blorp"), 1)
	assert_eq(_count(), 1, "still selling")
	assert_true(FileAccess.file_exists(TEST_SAVE))


func test_cannot_buy_without_money() -> void:
	_state.player.money = 0
	_open("blorp")
	assert_true((_one("Go") as Button).disabled)
	assert_eq(_count(), 0)


func test_fund_sets_yearly_buying() -> void:
	_open(Companies.FUND)
	(_one("Auto").get_child(0).get_child(2) as Button).pressed.emit()
	assert_eq(_state.finances.stocks.auto, 1000)


func test_news_card_turns_with_a_swipe_and_opens_with_a_tap() -> void:
	_life.money_action_selected.emit("invest")
	await wait_process_frames(3)
	var card := _one("StoryCard") as StoryCard
	var from := card.get_global_rect().get_center()
	_drag(card, from, Vector2(-Palette.px(60), 0))
	assert_eq(card.story_index(), 1)
	_drag(card, from, Vector2(-Palette.px(30), 0))
	assert_eq(card.story_index(), 1, "not far enough")
	_drag(card, from, Vector2(0, Palette.px(60)))
	assert_eq(card.story_index(), 1, "that's a scroll")
	_drag(card, from, Vector2(Palette.px(60), 0))
	_drag(card, from, Vector2(Palette.px(60), 0))
	assert_eq(card.story_index(), 0, "stops at the first")
	_press("Open")
	assert_not_null(_one("Company"))


func test_arrow_keys_turn_the_news_card() -> void:
	_life.money_action_selected.emit("invest")
	await wait_process_frames(3)
	var card := _one("StoryCard") as StoryCard
	(_one("Open") as Button).grab_focus()
	_key(KEY_RIGHT)
	assert_eq(card.story_index(), 1)
	assert_true((_one("Open") as Button).has_focus(), "focus stays on the card")
	_key(KEY_LEFT)
	assert_eq(card.story_index(), 0)


func test_my_shares_on_assets_draws_a_year_once() -> void:
	_state.finances.stocks.add_shares("beige", 40, 760)
	_main.call("_refresh")
	_life.show_tab(3, false)
	assert_ne(_state.finances.stocks.seen_age, 30, "the row doesn't show the line")
	_press("Row_shares")
	assert_not_null(_one("Holding_beige"))
	assert_eq(_state.finances.stocks.seen_age, 30)
	_press("Holding_beige")
	assert_string_contains(_label("SheetTitle"), "Beige")


func test_a_lifted_finger_ends_the_hold() -> void:
	_open("blorp")
	_press("Go")
	(_one("More") as Button).button_down.emit()
	assert_true((_one("Done") as Control).visible, "or the sheet would move under the finger")
	var stuck: Button = autofree(Button.new())  # a button that missed the release
	stuck.toggle_mode = true
	stuck.button_pressed = true
	var field := _one("Amount") as AmountField
	field.set("_held", stuck)
	var up := InputEventScreenTouch.new()
	field._input(up)
	var count := _count()
	await wait_seconds(0.6)
	assert_eq(_count(), count)


func test_number_of_shares_can_be_typed_and_jumped_to() -> void:
	_open("blorp")
	var most := Stocks.max_buy(_state, _state.assets, "blorp")
	_press("Add50")
	assert_eq(_count(), 60)
	_press("Min")
	assert_eq(_count(), 1)
	_press("Most")
	assert_eq(_count(), most)
	_press("Add10")
	assert_eq(_count(), most, "no further than I can pay")
	var field := _one("Amount") as AmountField
	field.call("_on_typed", str(most + 1))
	assert_true((_one("Go") as Button).disabled)
	assert_eq(_label("Costing"), "I can afford %d" % most)
	field.call("_on_typed", "")
	assert_true((_one("Go") as Button).disabled)
	field.call("_on_typed", "7")
	_press("Go")
	assert_eq(_state.finances.stocks.shares("blorp"), 7)
	(_one("Sides").get_child(0).get_child(1) as Button).pressed.emit()
	field = _one("Amount") as AmountField
	field.call("_on_typed", "8")
	assert_eq(_label("Costing"), "I have 7")
	assert_true((_one("Go") as Button).disabled)


func test_a_value_never_lies_on_the_line() -> void:
	var values: Array[int] = [90, 60, 80, 75, 10]
	var ages: Array[int] = [26, 27, 28, 29, 30]
	var marks: Array[String] = ["", "", "", "", "−$1,680"]
	var line := PriceLine.chart(values, ages, marks, Color.BLUE, Color.RED, 104)
	line.size = Vector2(700, Palette.px(104))
	add_child_autofree(line)
	var points: PackedVector2Array = line.call("_points")
	var span: Vector2 = line.call("_text_span", marks[4], points[4].x, &"StatLabel")
	var at_edge := lerpf(points[4].y, points[3].y,
			(points[4].x - span.x) / (points[4].x - points[3].x))
	assert_lt(float(line.call("_mark_y", points, 4)), at_edge)


func test_world_news_leads_to_a_company() -> void:
	_life.news_requested.emit()
	assert_eq(_find("Story_*").size(), 3)
	(_find("Story_*")[0] as Button).pressed.emit()
	assert_not_null(_one("Company"))


func test_doubled_shares_ask_on_the_years_card() -> void:
	var stocks := _state.finances.stocks
	_state.pending_events.clear()
	GameManager.session.notices.clear()
	stocks.add_shares("blorp", 12, stocks.price("blorp") * 12 / 2)
	stocks._companies["blorp"]["since"] = 29
	_state.pending_events.append({"id": "doubled", "target": 0, "company": "blorp"})
	_main.call("_start_year")
	_main.call("_next_step")
	var card := _life.get_node("%EventCard") as EventCard
	assert_eq(card.choices().size(), 3)
	assert_string_contains(_texts(card), "since I was 29")
	assert_string_contains(_texts(card), "My 12 shares have doubled")
	_life.shop_picked.emit("trade:sell:blorp:2")
	_life.modal_outside_pressed.emit()
	assert_string_contains(_texts(card), "My 10 shares have doubled", "sold two meanwhile")
	card.choices()[1].pressed.emit()
	assert_eq(stocks.shares("blorp"), 5)
	assert_string_contains(_texts(card), "Bank +")
	assert_false(_texts(card).contains("Money +"), "the bank is told once")
	assert_string_contains(_state.past_events[-1]["relation"], "%")
	_state.pending_events.append({"id": "doubled", "target": 0, "company": "blorp"})
	_main.call("_on_next_event")
	assert_eq(card.choices().size(), 3)
	_life.shop_picked.emit("trade:sell:blorp:5")
	assert_false(card.needs_answer(), "nothing left to ask about")


func test_a_milestone_about_shares_is_a_card_and_not_a_toast() -> void:
	var stocks := _state.finances.stocks
	_state.pending_events.clear()
	GameManager.session.notices.clear()
	stocks.add_shares("blorp", 12, stocks.price("blorp") * 6)
	stocks._companies["blorp"]["since"] = 28
	stocks._companies["blorp"]["fell"] = true
	_main.call("_start_year")
	GameManager._save()
	_main.call("_next_step")
	var texts := _texts(_life.get_node("%EventCard"))
	assert_string_contains(texts, "Diamond Hands")
	assert_string_contains(texts, "+2 Prestige Points")
	assert_eq(ProfileManager.profile.rank_of("diamond_hands"), 1)
	var toast := _life.get_node("%Toast") as Control
	assert_false(toast.visible and _texts(toast).contains("Diamond"))


func test_a_bankrupt_company_shows_on_the_years_card() -> void:
	var session: LifeSession = GameManager.session
	_state.pending_events.clear()
	session.notices.clear()
	session.call("_tell_bust", {"id": "bagsy", "event": "bust", "shares": 20, "lost": 240})
	_main.call("_start_year")
	_main.call("_next_step")
	var texts := _texts(_life.get_node("%EventCard"))
	for part: String in ["Bagsy", "Went bankrupt", "and of bags", "20 shares", "240", "Happiness"]:
		assert_string_contains(texts, part)
	_main.call("_on_notice_acknowledged")
	assert_eq(_state.past_events[-1]["name"], "Bagsy")


func _open(id: String) -> void:
	_life.shop_picked.emit("company:" + id)


func _drag(card: StoryCard, from: Vector2, by: Vector2) -> void:
	_touch(card, from, true)
	for step in 6:
		var move := InputEventMouseMotion.new()
		move.position = from + by * (step + 1) / 6.0
		card._input(move)
	_touch(card, from + by, false)


func _touch(card: StoryCard, at: Vector2, pressed: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.position = at
	event.pressed = pressed
	card._input(event)


func _key(code: Key) -> void:
	for down: bool in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.pressed = down
		get_viewport().push_input(event)


func _find(pattern: String) -> Array[Node]:
	return _life.find_children(pattern, "", true, false)


func _one(node_name: String) -> Node:
	var found := _find(node_name)
	return found[0] if not found.is_empty() else null


func _press(node_name: String) -> void:
	(_one(node_name) as Button).pressed.emit()


func _label(node_name: String) -> String:
	return (_one(node_name) as Label).text


func _texts(node: Node) -> String:
	var out := PackedStringArray()
	for label: Label in node.find_children("*", "Label", true, false):
		out.append(label.text)
	return "\n".join(out)


func test_a_risky_coin_shows_its_leaflet_and_sells_coins() -> void:
	var market := _state.finances.stocks
	market.launch(_state.assets.companies, "honk", {"born": _state.year, "jumped": 0, "told": 0})
	_open("honk")
	assert_string_contains(_texts(_one("Leaflet")), "Gerald who?")
	assert_string_contains(_texts(_life), "coins")
	market.add_shares("honk", 300, 300)
	_life.modal_outside_pressed.emit()
	_open("honk")
	assert_string_contains(_texts(_life), "300 coins, bought at")


func test_getting_caught_leads_straight_to_court() -> void:
	_state.pending_events.clear()
	_state.legal.case = {"crime": Crimes.INSIDER}
	GameManager.session.notices.clear()
	GameManager.session.call("_tell", {"text": "They asked why I bought 40 shares.", "happiness": -8,
			"card": {"icon": "search", "kicker": "The market police", "relation": "",
			"chips": [{"kind": "negative", "text": "Charged with insider trading"}],
			"button": "Go to court", "court": true}})
	_main.call("_start_year")
	_main.call("_show_card")
	var card := _one("EventCard") as EventCard
	assert_string_contains(_texts(card), "The market police")
	_main.call("_on_notice_acknowledged")
	assert_string_contains(_texts(card), "charged with insider trading")
	assert_gt(card.choices().size(), 1, "how to plead")


func _count() -> int:
	return (_one("Amount") as AmountField).value
