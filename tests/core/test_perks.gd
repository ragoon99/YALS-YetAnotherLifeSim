extends GutTest
## What each skill of the tree does in a life, with it and without it. Everything here runs on the real
## data files.

const LoveLab := preload("res://tests/core/love/love_lab.gd")
const ROLLS := 60

var session: LifeSession
var state: GameState


func before_each() -> void:
	_live(30)


# A grown-up life with every perk named.
func _live(age: int, perks: Array = [], seed_ := 5, options := {}) -> void:
	var bonuses := {}
	for perk: String in perks:
		assert_has(Bonuses.FLAG_KEYS, perk)
		bonuses[perk] = true
	options["bonuses"] = bonuses
	session = GameManager._make_session(GameManager._generator.create(seed_, 2030, options))
	state = session.state
	state.player.age = age
	state.year = 2030 + age
	state.player.money = 5000


func _give(perk: String) -> void:
	state.bonuses[perk] = true


# The tree --------------------------------------------------------------------------------------------

func test_every_perk_of_the_tree_is_used_somewhere() -> void:
	var code := ""
	for folder: String in ["res://core", "res://ui", "res://autoload", "res://data/events"]:
		code += _read(folder)
	var tree := SkillTree.new()
	tree.load_file("res://data/skill_tree.json")
	var nodes := 0
	for branch in tree.branches:
		for node: Dictionary in branch["nodes"]:
			nodes += 1
			for perk: String in node["effects"]:
				assert_gt(code.count('"%s"' % perk), 1 if perk in Bonuses.FLAG_KEYS else 0,
						"%s does something" % perk)
	assert_eq(nodes, 48)
	assert_eq(Perks.ONCE.size(), 8)


func _read(folder: String) -> String:
	var out := ""
	for file in DirAccess.get_files_at(folder):
		if file.get_extension() in ["gd", "json"]:
			out += FileAccess.get_file_as_string(folder + "/" + file)
	for sub in DirAccess.get_directories_at(folder):
		out += _read(folder + "/" + sub)
	return out


func test_once_in_a_life_is_saved_and_listed() -> void:
	_give("golf_buddy")
	assert_true(Perks.is_ready(state, "golf_buddy"))
	assert_eq(Perks.rows(state)[0]["note"], "Once")
	Perks.use(state, "golf_buddy")
	var again := GameState.from_dict(JSON.parse_string(JSON.stringify(state.to_dict())) as Dictionary)
	assert_false(Perks.is_ready(again, "golf_buddy"))
	assert_eq(Perks.rows(again)[0]["note"], "Used at 30")


# Body ------------------------------------------------------------------------------------------------

func test_small_illnesses_pass_a_sturdy_body_by() -> void:
	assert_true(state.ailments.contract(state, "flu"))
	_live(30, ["hardy"])
	assert_false(state.ailments.contract(state, "flu"))


func test_the_first_try_to_quit_works() -> void:
	_give("cold_turkey")
	var id := _addiction()
	assert_true(Ailments.quits_at_once(state, id))
	var treatment: Dictionary = (state.ailments.get_def(id)["treatments"] as Array)[0]
	assert_eq(state.ailments.treatment_chance(state, treatment, id), 1.0)
	Perks.use(state, "cold_turkey")
	assert_false(Ailments.quits_at_once(state, id))


func _addiction() -> String:
	for def in state.ailments.defs:
		if state.ailments.is_addiction(def["id"]):
			return def["id"]
	return ""


func test_the_first_sport_and_the_first_art_begin_at_skilled() -> void:
	assert_eq(session.hobby_data.start_skill(state, "soccer"), Hobbies.START_SKILL)
	_give("born_athlete")
	_give("doodler")
	assert_eq(session.hobby_data.start_skill(state, "coding"), Hobbies.START_SKILL)
	assert_eq(session.hobby_data.start_skill(state, "soccer"), float(Hobbies.COMPETE_SKILL))
	assert_eq(session.hobby_data.start_skill(state, "running"), Hobbies.START_SKILL, "only the first")
	assert_eq(session.hobby_data.start_skill(state, "piano"), float(Hobbies.COMPETE_SKILL))


func test_the_body_stays_young_until_the_perk_runs_out() -> void:
	state.player.age = 45
	assert_eq(Perks.body_age(state), 45)
	_give("good_knees")
	assert_eq(Perks.body_age(state), 35)
	state.player.age = 50
	assert_eq(Perks.body_age(state), 50)
	_give("ageless")
	assert_eq(Perks.body_age(state), 35)
	state.player.age = 70
	assert_eq(Perks.body_age(state), 70)
	assert_lt(AgingSystem.death_chance(state.player, 1.0, 35), AgingSystem.death_chance(state.player))


func test_a_learned_ability_stays_with_muscle_memory() -> void:
	for keeps: bool in [false, true]:
		_live(30, ["muscle_memory"] if keeps else [])
		for attr: String in LifeConst.ATTRIBUTES:
			state.player.set_attr(attr, 40)
		state.player.set_attr("fitness", 80)
		Abilities.on_year(state)
		state.player.set_attr("fitness", 50)
		Abilities.on_year(state)
		assert_eq(Abilities.has(state, "fitness"), keeps)


func test_iron_constitution_sends_death_away_once() -> void:
	_give("iron_constitution")
	state.player.set_stat("health", 3)
	assert_false(Perks.die(state, "old age"))
	assert_true(state.player.alive)
	assert_eq(state.player.get_stat("health"), Perks.SPARED_HEALTH)
	assert_eq(state.perk_news.size(), 1)
	session._drop_stale_pending()
	assert_eq(session.notices[-1]["card"]["kicker"], "Not today")
	assert_true(Perks.die(state, "old age"))
	assert_false(state.player.alive)


func test_a_year_that_would_kill_me_goes_on_with_iron_constitution() -> void:
	_live(80, ["iron_constitution"])
	state.player.set_stat("health", 0)
	session.age_up()
	assert_true(state.player.alive)
	assert_true(session.notices.any(func(n: Dictionary) -> bool:
		return n.has("card") and n["card"]["relation"] == "Iron Constitution"))


func test_an_execution_ignores_iron_constitution() -> void:
	_give("iron_constitution")
	state.legal.death_row = true
	for i in 200:
		CrimeSystem.new(state.crimes).on_year(state)
	assert_false(state.player.alive)


# Mind ------------------------------------------------------------------------------------------------

func test_a_skill_opens_the_last_answer() -> void:
	state.player.age = 5
	var closed: Array = session.events.open_event(state, "child_broccoli_standoff")["choices"]
	_give("curious_kid")
	var open: Array = session.events.open_event(state, "child_broccoli_standoff")["choices"]
	assert_eq(open.size(), closed.size() + 1)
	assert_eq(EventEngine.choice_hint(state, open[-1])["text"], "Curious Kid · always works")


func test_daydreamer_lets_a_card_pass_by_every_five_years() -> void:
	state.pending_events.assign([{"id": "tall_tree", "target": 0}])
	assert_false(session.can_daydream())
	_give("daydreamer")
	assert_true(session.can_daydream())
	assert_ne(session.daydream(), "")
	assert_false(session.has_pending())
	state.pending_events.assign([{"id": "tall_tree", "target": 0}])
	assert_false(session.can_daydream())
	state.player.age += 5
	assert_true(session.can_daydream())


func test_degrees_take_a_year_less_with_bookworm() -> void:
	assert_eq(EducationSystem.degree_years(state, 4), 4)
	_give("bookworm")
	assert_eq(EducationSystem.degree_years(state, 4), 3)
	assert_eq(EducationSystem.degree_years(state, 1), 1)


func _fails_until_asked() -> Dictionary:
	for i in ROLLS:
		_live(30, ["second_chances"], i + 1)
		state.player.set_attr("fitness", 0)
		state.pending_events.assign([{"id": "tall_tree", "target": 0}])
		var result := session.choose(0)
		if result.has("asks_again"):
			return result
	return {}


func test_an_answer_gone_wrong_is_asked_again_before_it_costs_anything() -> void:
	assert_true(_fails_until_asked().has("asks_again"))
	var happy := state.player.get_stat("happiness")
	var log_size := state.life_log.size()
	var saved := GameState.from_dict(JSON.parse_string(JSON.stringify(state.to_dict())) as Dictionary)
	assert_eq(int(saved.pending_events[0]["retry"]), 0, "still asked after a reload")
	var card := session.current_event()
	assert_eq(card["id"], "tall_tree")
	assert_string_contains(card["text"], "It hasn't cost me anything yet.")
	assert_eq(card["choices"][0]["hint"]["text"], "Second Chances · once in a life")
	assert_false(session.can_daydream())
	var left := session.choose(1)
	assert_false(left["success"])
	assert_true(Perks.is_ready(state, "second_chances"), "not used when I leave it there")
	assert_gt(state.life_log.size(), log_size)
	assert_ne(state.player.get_stat("happiness") * 1000 + state.player.get_stat("health"),
			happy * 1000 + 101, "and it cost what it says")


func test_trying_again_uses_the_second_chance() -> void:
	_fails_until_asked()
	var result := session.choose(0)
	assert_false(result.has("asks_again"))
	assert_false(Perks.is_ready(state, "second_chances"))
	assert_false(session.has_pending())


func test_a_scholar_keeps_the_job_and_pays_for_a_life() -> void:
	for keeps: bool in [false, true]:
		_live(30, ["scholar"] if keeps else [])
		state.job = state.careers.hire(state, _full_time())
		Work._enroll(state, state.careers, "university", 0)
		assert_eq(state.job != null, keeps)
		assert_eq(FinanceSystem.costs(state, session.assets).has("living"), keeps)


func _full_time() -> Dictionary:
	for career in state.careers.careers:
		if not career.get("part_time", false):
			return career
	return {}


func test_one_wrong_exam_answer_is_crossed_out() -> void:
	var plain := Minigames.setup(state, "minigame:quiz:final")
	assert_false((plain["questions"][0] as Dictionary).has("crossed"))
	_give("photographic_memory")
	for question: Dictionary in Minigames.setup(state, "minigame:quiz:final")["questions"]:
		assert_ne(int(question["crossed"]), int(question["correct"]))


# Social ----------------------------------------------------------------------------------------------

func test_a_first_date_always_goes_well() -> void:
	state.player.set_attr("charisma", 0)
	state.player.set_stat("looks", 0)
	_give("winning_smile")
	for i in ROLLS:
		var before := state.living(["partner", "affair"]).size()
		Activities._date(state, session.people, "female")
		assert_eq(state.living(["partner", "affair"]).size(), before + 1)


func test_the_first_evening_out_together_is_sure_once() -> void:
	var r := LoveLab.add(state, "partner", 30, 60)
	assert_false(Love.is_sure_date(state, r))
	_give("winning_smile")
	assert_true(Love.is_sure_date(state, r))
	r.marks.append(Love.DATED)
	assert_false(Love.is_sure_date(state, r))


func test_i_can_ask_the_boss_once_more_after_a_no() -> void:
	for stubborn: bool in [false, true]:
		_live(30, ["stubborn_streak"] if stubborn else [])
		state.job = state.careers.hire(state, _full_time())
		session._seed_new_people()
		state.job.started_age = 20
		var boss := Crew.boss(state)
		assert_not_null(boss)
		var def := session.interactions.get_def("ask_raise")
		assert_eq(Perks.hear_no(state), stubborn)
		state.job.asked_age = state.player.age
		boss.interactions_this_year = 1
		assert_eq(Interactions.is_allowed(state, boss, def), stubborn)
		assert_false(Perks.hear_no(state), "only once a year")
		assert_false(Interactions.is_allowed(state, boss, def))
		state.player.age += 1
		assert_eq(Perks.hear_no(state), stubborn, "and again the next")


func test_a_good_listener_knows_what_people_like() -> void:
	GameManager.session = session
	var r := LoveLab.add(state, "friend", 30, 60)
	assert_eq(GameManager.known_like(r), "")
	_give("good_listener")
	assert_ne(GameManager.known_like(r), "")
	assert_true(Gifts.knows_like(state, r))
	GameManager.session = null


func test_a_move_brings_a_friend_with_a_firm_handshake() -> void:
	for greets: bool in [false, true]:
		_live(30, ["firm_handshake"] if greets else [], 5)
		state.player.money = 1000000
		var before := state.living(["friend"]).size()
		var cities: Array = state.countries.get_country(state.country)["cities"]
		for city: Dictionary in cities:
			if city["id"] != state.city:
				session.do_money_option("city:" + String(city["id"]))
				break
		assert_eq(state.living(["friend"]).size(), before + int(greets))


func test_family_never_drifts_away() -> void:
	for stays: bool in [false, true]:
		_live(30, ["keeps_in_touch"] if stays else [])
		var mother := LoveLab.add(state, "sibling", 30, 60)
		RelationshipSystem.new(session.people).on_year(state)
		assert_eq(mother.closeness == 60, stays)


func test_a_friend_turns_a_no_into_a_job_once() -> void:
	_give("networker")
	var friend := LoveLab.add(state, "friend", 30, 60)
	for i in ROLLS:
		var career := _full_time()
		state.applications.clear()
		state.job = null
		for c in state.careers.careers:
			if state.careers.is_eligible(state, c):
				career = c
		var text := Work._apply_job(state, state.careers, career["id"])
		if not Perks.is_ready(state, "networker"):
			assert_string_contains(text, friend.person.first_name)
			assert_not_null(state.job)
			return
	fail_test("never turned down")


func test_somebody_who_leaves_comes_back_once() -> void:
	_give("peacemaker")
	var r := LoveLab.add(state, "partner", 30, 10)
	RelationshipSystem.found_out(state, r, "Ada")
	assert_eq(r.kind, "partner")
	assert_eq(r.closeness, Perks.FORGIVEN)
	RelationshipSystem.found_out(state, r, "Ada")
	assert_eq(r.kind, "ex")


func test_i_choose_a_trait_and_how_many_siblings() -> void:
	for count in 5:
		_live(0, ["choose_trait", "choose_siblings"], 7, {"trait": "nerd", "siblings": count})
		assert_has(state.player.traits, "nerd")
		assert_eq(state.living(["sibling"]).size(), count)
	for i in 16:
		state.player.age = i
		RelationshipSystem.new(session.people)._maybe_new_sibling(state)
	assert_eq(state.living(["sibling"]).size(), 4, "and no more come")
	_live(0, [], 7, {"trait": "nerd", "siblings": 4})
	assert_lt(state.living(["sibling"]).size(), 4, "not without the skill")


# Fortune ---------------------------------------------------------------------------------------------

func test_every_tenth_year_is_free_of_tax() -> void:
	state.job = state.careers.hire(state, _full_time())
	assert_gt(FinanceSystem.tax_rate(state), 0.0)
	_give("creative_accountant")
	assert_eq(FinanceSystem.tax_rate(state), 0.0)
	state.player.age = 39
	assert_gt(FinanceSystem.tax_rate(state), 0.0)
	assert_eq(FinanceSystem.incomes(state, session.assets, 1)["tax"], 0, "what next year brings knows it")


func test_one_find_at_the_flea_market_is_worth_far_more() -> void:
	_give("lucky_find")
	FleaMarket.fill(state, session.assets)
	var lucky := state.finances.collection.box.filter(func(t: Dictionary) -> bool:
		return float(t["luck"]) == FleaMarket.LUCKY)
	assert_eq(lucky.size(), 1)
	assert_false(lucky[0]["fake"])


func test_shares_are_sold_the_day_before_the_end_once() -> void:
	_give("market_instincts")
	var id := _share()
	var item := {"id": id, "event": "bust", "shares": 10, "lost": 900}
	assert_true(Stocks._sold_in_time(state, session.assets, item))
	assert_eq(state.player.money, 5900)
	assert_false(Stocks._sold_in_time(state, session.assets, item))


func _share() -> String:
	for id in state.finances.stocks.listed(session.assets.companies):
		if not session.assets.companies.is_coin(id) and id != Companies.FUND:
			return id
	return ""


func test_half_the_debt_is_forgotten_instead_of_bankruptcy() -> void:
	_give("golf_buddy")
	state.debt = 80000
	state.player.money = -60000
	state.finances.missed_payments = 9
	FinanceSystem.new(session.assets)._miss_payment(state, 0)
	assert_eq(state.debt, 40000)
	assert_eq(state.player.money, -30000)
	assert_eq(state.finances.missed_payments, 0)
	assert_eq(state.finances.bankrupt_years, 0)
	state.finances.missed_payments = 9
	FinanceSystem.new(session.assets)._miss_payment(state, 0)
	assert_eq(state.debt, 0, "the second time I am")


func test_what_a_friend_in_a_high_place_says_comes_true() -> void:
	_give("high_places")
	state.player.money = 1000000
	var id := _share()
	session.trade("buy", id, 5)
	var stocks := state.finances.stocks
	for i in 25:
		if stocks.shares(id) == 0:
			session.trade("buy", id, 5)
		var told := stocks.whisper.duplicate()
		var before := stocks.price(id)
		Stocks.year(state, session.assets, session.people)
		state.year += 1
		if told.get("company", "") == id and stocks.shares(id) == 5:
			assert_eq(stocks.price(id) > before, told["good"], "year %d" % i)
	var again := GameState.from_dict(JSON.parse_string(JSON.stringify(state.to_dict())) as Dictionary)
	assert_eq(again.finances.stocks.whisper, stocks.whisper)


func test_the_share_sheet_says_what_my_friend_heard() -> void:
	var id := _share()
	assert_false(Stocks.company_view(state, session.assets, id).has("whisper"))
	for good: bool in [true, false]:
		state.finances.stocks.whisper = {"company": id, "good": good}
		var view := Stocks.company_view(state, session.assets, id)
		assert_string_contains(view["whisper"], "goes up" if good else "goes down")
		assert_has(view, "pays", "and the rest of the sheet is there")
		assert_has(view, "bad")


func test_tenants_never_leave_a_born_landlord() -> void:
	_give("born_landlord")
	var home := Home.new()
	home.def_id = "beige_condo"
	home.tenant = "Moyo"
	home.value = 100
	state.properties.append(home)
	var system := AssetSystem.new(session.assets, session.people)
	for i in 100:
		system._roll_tenants(state)
	assert_eq([home.tenant, home.condition, state.player.money], ["Moyo", 100, 5000])


func test_old_money_leaves_me_a_home_at_18() -> void:
	_live(18, ["old_money"])
	FinanceSystem.new(session.assets).on_year(state)
	assert_true(state.home.is_owned())
	assert_gt(state.home.value, 0)
	assert_eq(state.home.mortgage, 0)


# Origins ---------------------------------------------------------------------------------------------

func test_the_last_life_comes_along() -> void:
	state.leisure.hobbies["piano"] = 80.0
	state.leisure.hobbies["soccer"] = 20.0
	state.leisure.keepsakes.append({"item": "a signed novel", "from": 3, "name": "Ada", "age": 9, "of": ""})
	var id := String(session.assets.valuables.pieces[0]["id"])
	Collecting.take(state, session.assets, Collecting.find(state.finances.collection, id), 0, "attic")
	var profile := Profile.new()
	profile.last_life = LastLife.of(state)
	var last: Dictionary = Profile.from_dict(
			JSON.parse_string(JSON.stringify(profile.to_dict())) as Dictionary).last_life
	assert_eq((last["things"] as Array).size(), 2)
	assert_eq(last["hobby"], "piano")
	_live(0, ["lost_luggage", "old_soul"], 9, {"last_hobby": last})
	for thing: Dictionary in last["things"]:
		LastLife.bring(state, session.assets, thing)
	assert_true(state.finances.collection.has(id))
	assert_eq(state.leisure.keepsakes.size(), 1)
	state.player.age = 20
	LeisureSystem.new(session.pet_data, session.hobby_data).on_year(state)
	assert_eq(float(state.leisure.hobbies["piano"]), 40.0)
	assert_false(state.leisure.hobbies.has("soccer"))


func test_the_family_i_choose_is_the_one_i_get() -> void:
	ProfileManager.profile = Profile.new()
	var families := GameManager.families({})
	assert_eq(families.size(), 3)
	for family in families:
		var again := GameManager._make_session(GameManager._generator.create(family["seed"],
				GameManager.current_year(), {"bonuses": {}})).state
		assert_eq(Origins.family(again)["sub"], family["sub"])
		assert_eq(Origins.family(again)["name"], family["name"])


# Shadow ----------------------------------------------------------------------------------------------

func test_small_thefts_never_go_wrong() -> void:
	_give("light_fingers")
	for i in ROLLS:
		state.crimes.commit(state, "shoplift")
	assert_eq(state.legal.crimes_done, ROLLS)
	assert_eq(state.legal.heat, 0)
	assert_true(state.legal.unsolved.is_empty())
	assert_lt(state.crimes.success_chance(state, state.crimes.get_crime("heist")), 1.0)


func test_nobody_finds_out_about_the_first_crime() -> void:
	for i in ROLLS:
		_live(30, ["innocent_face"], i + 1)
		state.crimes.commit(state, "assault")
		assert_eq([state.legal.heat, state.legal.unsolved.size(), state.legal.case.size()], [0, 0, 0])
	for i in ROLLS:
		state.crimes.commit(state, "assault")
	assert_gt(state.legal.heat, 0, "the next ones are like anybody's")


func test_copies_never_come_back() -> void:
	for safe: bool in [false, true]:
		_live(30, ["copy_cousin"] if safe else [])
		var id := String(session.assets.valuables.pieces[0]["id"])
		var caught := 0
		for i in ROLLS:
			state.legal.case = {}
			state.finances.collection.returned = {"id": id, "age": 20, "lied": true, "back": 1,
					"piece": {}}
			caught += int(not Copies.result(state, session.assets).is_empty())
		assert_eq(caught == 0, safe)


func test_the_family_lawyer_makes_a_case_go_away_once() -> void:
	_give("family_lawyer")
	state.legal.case = {"crime": "heist"}
	assert_eq(session.court_options()[-1]["id"], "court:family")
	assert_ne(session.do_court_option("court:family"), "")
	assert_false(session.in_court())
	assert_false(state.legal.has_record())
	state.legal.case = {"crime": "heist"}
	assert_ne(session.court_options()[-1]["id"], "court:family")


func test_parole_can_be_asked_from_the_first_year() -> void:
	state.legal.imprison(10)
	assert_false(Prison.can_ask_parole(state))
	_give("short_memory")
	assert_true(Prison.can_ask_parole(state))


func test_houdini_sees_the_whole_round() -> void:
	state.player.set_attr("perception", 0)
	assert_eq(EscapeGrid.build(state)["preview"], 0)
	_give("houdini")
	var yard := EscapeGrid.build(state)
	for guard: Dictionary in yard["guards"]:
		assert_gte(int(yard["preview"]), (guard["route"] as Array).size())


func test_nobody_fights_prison_royalty() -> void:
	state.legal.imprison(10)
	var ids := func() -> Array:
		return session.events.eligible(state).map(func(p: Dictionary) -> String:
			return p["id"])
	assert_has(ids.call(), "prison_yard_challenge")
	assert_does_not_have(ids.call(), "prison_saved_seat")
	_give("prison_royalty")
	assert_does_not_have(ids.call(), "prison_yard_challenge")
	assert_has(ids.call(), "prison_saved_seat")


func test_my_record_gets_lost_once_i_am_out() -> void:
	_give("clean_slate")
	state.legal.record.append({"crime": "fraud", "age": 25, "years": 2})
	state.legal.imprison(2)
	Perks.lose_record(state)
	assert_true(state.legal.has_record(), "not while inside")
	state.legal.release()
	Perks.lose_record(state)
	assert_false(state.legal.has_record())
	state.legal.record.append({"crime": "fraud", "age": 31, "years": 0})
	Perks.lose_record(state)
	assert_true(state.legal.has_record(), "once")
