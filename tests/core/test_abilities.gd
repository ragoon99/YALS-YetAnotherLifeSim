extends GutTest
## What strong attributes open: extra answers from 60, abilities from 75, and saves from when Fitness
## was Strength, Agility and Endurance.

const LoveLab := preload("res://tests/core/love/love_lab.gd")

var session: LifeSession
var state: GameState


func before_each() -> void:
	session = LoveLab.session(5)
	state = session.state
	session.assets.load_file("res://data/assets.json")
	state.assets = session.assets
	for attr: String in LifeConst.ATTRIBUTES:
		state.player.set_attr(attr, 40)


# Extra answers ------------------------------------------------------------------------------------

func test_an_answer_i_cannot_give_is_hidden() -> void:
	var all: Array = session.events.get_event("adult_couch_stairs")["choices"]
	state.player.set_attr("fitness", 59)
	assert_eq(_answers().size(), all.size() - 1)
	state.player.set_attr("fitness", 60)
	assert_eq(_answers().size(), all.size())
	assert_eq(session.events.get_event("adult_couch_stairs")["choices"], all, "the event itself stays")


func test_the_extra_answer_says_why_and_always_works() -> void:
	state.player.set_attr("fitness", 64)
	var choice: Dictionary = _answers()[-1]
	var hint := EventEngine.choice_hint(state, choice)
	assert_eq(hint["text"], "Fitness 64 · always works")
	assert_eq(hint["mood"], "good")
	assert_true(hint["own"], "no 'No check' before it")
	var result := session.choose(_answers().size() - 1)
	assert_true(result["success"])
	assert_eq(state.player.get_attr("fitness"), 65)


func test_every_attribute_opens_five_answers() -> void:
	var opened := {}
	for ev in session.events.events:
		for choice: Dictionary in ev.get("choices", []):
			if choice.has("opened_by"):
				opened[choice["opened_by"]] = int(opened.get(choice["opened_by"], 0)) + 1
	for attr: String in LifeConst.ATTRIBUTES:
		assert_eq(int(opened.get(attr, 0)), 5, attr)


# Gaining and losing -------------------------------------------------------------------------------

func test_an_ability_comes_once_with_a_card() -> void:
	state.player.set_attr("fitness", 74)
	assert_eq(Abilities.on_year(state), {})
	state.player.set_attr("fitness", 75)
	var news := Abilities.on_year(state)
	assert_eq(news["card"]["kicker"], "In great shape")
	assert_eq(news["card"]["relation"], "Fitness 75")
	assert_eq(news["card"]["chips"][0]["text"], "New: Do my own repairs, for free")
	assert_eq(state.life_log[-1]["kind"], BigMoments.LOG_KIND)
	assert_true(Abilities.has(state, "fitness"))
	assert_eq(Abilities.on_year(state), {}, "only once")


func test_an_ability_stays_until_it_is_below_65() -> void:
	state.player.set_attr("fitness", 80)
	Abilities.on_year(state)
	state.player.set_attr("fitness", 65)
	Abilities.on_year(state)
	assert_true(Abilities.has(state, "fitness"))
	state.player.set_attr("fitness", 64)
	Abilities.on_year(state)
	assert_false(Abilities.has(state, "fitness"))
	assert_eq(state.life_log[-1]["text"], Abilities.ALL["fitness"]["lost"])
	state.player.set_attr("fitness", 80)
	assert_eq(Abilities.on_year(state), {}, "back without a second card")
	assert_true(Abilities.has(state, "fitness"))


func test_one_ability_a_year_the_strongest_first() -> void:
	state.player.set_attr("logic", 80)
	state.player.set_attr("charisma", 90)
	Abilities.on_year(state)
	assert_eq(Abilities.mine(state), ["charisma"] as Array[String])
	Abilities.on_year(state)
	assert_eq(Abilities.mine(state), ["logic", "charisma"] as Array[String])


func test_children_have_none() -> void:
	state.player.age = 17
	state.player.set_attr("logic", 90)
	assert_eq(Abilities.on_year(state), {})
	assert_eq(Abilities.mine(state), [] as Array[String])
	state.player.age = 12
	assert_eq(Abilities.rows(state), [] as Array[Dictionary])


func test_abilities_survive_a_save() -> void:
	_give("logic")
	var back := GameState.from_dict(
			JSON.parse_string(JSON.stringify(state.to_dict())) as Dictionary)
	assert_true(Abilities.has(back, "logic"))


func test_my_sheet_says_what_i_can_do_and_what_is_next() -> void:
	state.player.set_attr("fitness", 64)
	state.player.set_attr("creativity", 71)
	_give("charisma", 77)
	var rows := Abilities.rows(state)
	assert_eq(rows.map(func(r: Dictionary) -> String: return r["name"]),
			["Answers only I can give", "Talk the price down", "Next: a date of my own"])
	assert_eq(rows[0]["sub"], "On some cards: fitness, creativity, charisma")
	assert_eq(rows[1]["note"], "Charisma 77")
	assert_eq(rows[2]["sub"], "At creativity 75")
	assert_eq(rows[2]["note"], "4 to go")


# What they do -------------------------------------------------------------------------------------

func test_fitness_repairs_for_free() -> void:
	_own_home(60)
	state.player.money = -500
	assert_false(_options("sheet:home").has("renovate:home"))
	_give("fitness")
	assert_true(_options("sheet:home").has("renovate:home"), "even in debt")
	Money.do_option(state, state.assets, "renovate:home")
	assert_eq(state.player.money, -500)
	assert_eq(state.home.condition, 100)


func test_logic_speaks_for_itself_in_court() -> void:
	state.legal.case = {"crime": "burglary"}
	assert_false(_ids(Court.options(state)).has("court:self"))
	_give("logic", 76)
	var mine: Dictionary = Court.options(state)[-1]
	assert_eq(mine["id"], "court:self")
	assert_eq(mine["hint"]["text"], "Logic 76 · as good as a top lawyer, and free")
	var money := state.player.money
	Court.resolve(state, "court:self")
	assert_false(Court.has_case(state))
	assert_gte(state.player.money, money)


func test_creativity_has_a_free_date_that_always_suits() -> void:
	var zuri := LoveLab.add(state, "partner", 33, 60)
	assert_eq(state.love_data.dates(state, zuri).size(), Love.OFFERED)
	_give("creativity")
	for away: bool in [false, true]:
		zuri.away = away
		for i in 4:
			zuri.nights = i  # another mood
			var mine: Dictionary = state.love_data.dates(state, zuri)[-1]
			assert_string_starts_with(mine["id"], "own_")
			assert_eq(mine["cost"], 0)
			assert_eq(mine["mood"], "good")
	zuri.away = false
	var closeness := zuri.closeness
	var id := String(state.love_data.dates(state, zuri)[-1]["id"])
	assert_false(session.love("date", id + ":0", zuri.person.id).is_empty())
	assert_gt(zuri.closeness, closeness)


func test_perception_sees_the_real_odds() -> void:
	var choice := {"label": "Try", "check": {"attr": "logic", "dc": 34}}
	assert_string_ends_with(EventEngine.choice_hint(state, choice)["short"], "probably")
	_give("perception")
	var hint := EventEngine.choice_hint(state, choice)
	assert_eq(hint["text"], "Logic check · 62%")
	assert_eq(hint["short"], "Logic · 62%")
	assert_eq(EventEngine.choice_hint(state, {"label": "Hope", "chance": 0.3})["text"], "Chance · 30%")


func test_charisma_gets_one_try_at_a_price() -> void:
	assert_eq(Abilities.haggle(state, 1000), {"price": 1000, "text": ""})
	_give("charisma", 90)
	var worked := 0
	for i in 60:
		var talk := Abilities.haggle(state, 1000)
		assert_between(int(talk["price"]), 900, 1000)
		assert_ne(talk["text"], "")
		worked += int(int(talk["price"]) < 1000)
	assert_between(worked, 45, 60)


func test_what_i_bought_cheaply_sells_for_what_i_paid() -> void:
	_give("charisma", 100)
	state.player.money = 10000000
	for option in Money.options(state, state.assets, "buy_car"):
		if String(option["id"]).ends_with(":cash"):
			Money.do_option(state, state.assets, option["id"])
			break
	assert_eq(state.player.money + state.cars[-1].value, 10000000, "no money from buying and selling")


func test_a_frugal_year_halves_the_bills_until_my_birthday() -> void:
	assert_false(_ids(Money.actions(state, state.assets)).has("frugal"))
	_give("willpower")
	assert_true(_ids(Money.actions(state, state.assets)).has("frugal"))
	var before := int(FinanceSystem.costs(state, state.assets)["living"])
	assert_lt(before, 0)
	Money.do_option(state, state.assets, "frugal:on")
	assert_almost_eq(int(FinanceSystem.costs(state, state.assets)["living"]), roundi(before / 2.0), 1)
	assert_eq(_options("frugal"), ["frugal:off"])
	var happy := state.player.get_stat("happiness")
	Abilities.end_frugal(state, true)
	assert_eq(state.player.get_stat("happiness"), happy + Abilities.FRUGAL_HAPPINESS)
	Money.do_option(state, state.assets, "frugal:on")
	Abilities.end_frugal(state, false)
	assert_false(Abilities.is_frugal(state))
	assert_eq(state.player.get_stat("happiness"), happy + Abilities.FRUGAL_HAPPINESS, "no bills, no soup")
	assert_eq(int(FinanceSystem.costs(state, state.assets)["living"]), before)


# Saves from before Fitness -------------------------------------------------------------------------

func test_an_old_save_turns_three_into_one() -> void:
	var old := state.player.to_dict()
	for key: String in ["attributes", "potentials", "attr_progress"]:
		(old[key] as Dictionary).erase("fitness")
	(old["attributes"] as Dictionary).merge({"strength": 40, "agility": 71, "endurance": 55})
	(old["potentials"] as Dictionary).merge({"strength": 30, "agility": 90, "endurance": 60})
	(old["attr_progress"] as Dictionary).merge({"strength": 5, "agility": 7, "endurance": 9})
	var back := LifeCharacter.from_dict(JSON.parse_string(JSON.stringify(old)) as Dictionary)
	assert_eq(back.get_attr("fitness"), 71)
	assert_eq(int(back.potentials["fitness"]), 60)
	assert_eq(back.attributes.size(), LifeConst.ATTRIBUTES.size())
	assert_eq(back.potentials.size(), LifeConst.ATTRIBUTES.size())
	assert_eq(back.attr_progress.size(), LifeConst.ATTRIBUTES.size())


func test_an_unused_gift_from_an_old_save_still_works() -> void:
	var leisure := Leisure.from_dict({"gifts": {"age": 33, "thanked": false, "joy": 0,
			"list": [{"id": 1, "from": 2, "tier": 1, "cash": 0, "item": "book", "attr": "agility"}]}})
	assert_eq(leisure.gifts["list"][0]["attr"], "fitness")


func _give(attr: String, value := 80) -> void:
	state.player.set_attr(attr, value)
	state.player.flags[Abilities.FLAG + attr] = true


func _answers() -> Array:
	state.pending_events.assign([{"id": "adult_couch_stairs", "target": 0}])
	return session.current_event()["choices"]


func _options(action: String) -> Array:
	return _ids(Money.options(state, state.assets, action))


func _ids(list: Array[Dictionary]) -> Array:
	return list.map(func(o: Dictionary) -> String: return o["id"])


func _own_home(condition: int) -> void:
	state.home = Home.new()
	state.home.def_id = String(state.assets.homes[0]["id"])
	state.home.value = 100000
	state.home.condition = condition
