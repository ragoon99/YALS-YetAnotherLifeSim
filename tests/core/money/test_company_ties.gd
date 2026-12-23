extends GutTest
## Companies in my life: the one I work for, the maker of my car, and other people's tips.

var assets: Assets
var careers: Careers
var people: People
var state: GameState
var market: StockMarket
var session: LifeSession


func before_each() -> void:
	assets = Assets.new()
	assets.load_file("res://data/assets.json")
	assets.companies.load_file("res://data/companies.json")
	careers = Careers.new()
	careers.load_files("res://data/careers.json", "res://data/majors.json")
	people = People.new()
	people.load_names("res://data/names.json")
	state = GameState.new()
	state.player.age = 30
	state.player.money = 10000
	state.year = 2020
	session = _session(state)
	market = state.finances.stocks


func _session(of: GameState) -> LifeSession:
	return LifeSession.new(of, EventEngine.new(), people, Interactions.new(), careers, assets)


func _price(id: String, was: float, now: float) -> void:
	(market._companies[id] as Dictionary).merge(
			{"past": [was, was, was, was, now], "price": now}, true)


func _work_at(id: String) -> void:
	state.job = Job.new()
	state.job.career_id = "software_engineer"
	state.job.salary = 40000
	state.job.employer = id


func _friend(gender := "male") -> Relationship:
	var r := Relationship.create(people.make(state, gender, 32), "friend", 60, 20)
	state.add_relation(r)
	return r


func _tip(who: Relationship, id := "blorp", solid := true) -> void:
	market.tip = {"company": id, "who": who.person.id, "age": state.player.age, "shares": 0,
			"asked": "", "source": 0, "price": float(market.price(id)), "solid": solid}
	state.pending_events.assign([{"id": StockTips.ID, "target": who.person.id, "company": id}])


func _a_year_later(now: float) -> void:
	state.player.age += 1
	_price("blorp", 30.0, now)


func test_some_jobs_are_at_companies_that_hire_for_them() -> void:
	var listed := 0
	for i in 60:
		var job := careers.hire(state, careers.get_career("software_engineer"))
		if not job.employer.is_empty():
			listed += 1
			assert_has(assets.companies.get_def(job.employer)["jobs"], "software_engineer")
	assert_between(listed, 15, 45)
	assert_eq(careers.hire(state, careers.get_career("politician")).employer, "")


func test_hiring_does_not_touch_the_lifes_own_luck() -> void:
	var before := str(state.rng.to_dict())
	Employer.pick(state, "software_engineer", 1.0)
	assert_eq(str(state.rng.to_dict()), before)


func test_a_good_year_there_makes_raises_easier() -> void:
	_work_at("blorp")
	_price("blorp", 30.0, 30.0)
	var usual := Advancement.raise_chance(state, 0.05)
	assert_eq(Employer.view(state)["tone"], "plain")
	_price("blorp", 30.0, 40.0)
	assert_almost_eq(Advancement.raise_chance(state, 0.05), usual + Employer.RAISE_BONUS, 0.001)
	assert_true(Advancement.raise_reasons(state).any(func(r: Dictionary) -> bool:
		return r["text"] == "Blorp had a good year" and r["good"]))
	_price("blorp", 30.0, 20.0)
	assert_almost_eq(Advancement.raise_chance(state, 0.05), usual - Employer.RAISE_BONUS, 0.001)
	assert_eq(Work.summary(state, careers)["employer"]["owned"], "I own no shares")


func test_the_job_goes_with_the_company() -> void:
	_work_at("blorp")
	market._companies["blorp"]["back"] = 2024
	assert_true(Employer.is_gone(state))
	var happy := state.player.get_stat("happiness")
	session._tell_bust({"id": "blorp", "shares": 12, "lost": 768})
	assert_null(state.job)
	assert_eq(state.player.money, 30000)
	assert_eq(state.player.get_stat("happiness"), happy + Employer.HAPPINESS)
	var chips: Array = session.notices[-1]["card"]["chips"]
	assert_eq(chips.map(func(c: Dictionary) -> String: return c["text"]),
			["My job is gone", "My shares −$768", "Severance +$20,000"])
	assert_string_ends_with(session.notices[-1]["text"], "I worked there.")


func test_the_employer_survives_a_save_and_old_jobs_have_none() -> void:
	_work_at("blorp")
	assert_eq(Job.from_dict(state.job.to_dict()).employer, "blorp")
	assert_eq(Job.from_dict({"career_id": "chef"}).employer, "")


func _drive() -> Car:
	var car := Car.new()
	car.def_id = "rusty_hatchback"
	car.value = 3000
	car.last_value = 3500
	car.condition = 60
	state.cars.append(car)
	return car


func test_a_bad_year_brings_a_recall_once_in_a_while() -> void:
	_drive()
	_price("putter", 40.0, 41.0)
	assert_eq(CarRecall.pick(state, assets), {}, "a fine year")
	_price("putter", 40.0, 30.0)
	var found := CompanyEvents.pick(state, assets)
	assert_eq(found, {"id": "recall", "target": 0, "company": "putter"})
	assert_eq(CarRecall.pick(state, assets), {})
	state.player.age += CarRecall.YEARS
	assert_false(CarRecall.pick(state, assets).is_empty())


func test_the_answers_to_a_recall() -> void:
	var car := _drive()
	market.add_shares("putter", 8, 100)
	var pending := {"id": "recall", "target": 0, "company": "putter"}
	state.pending_events.assign([pending])
	var event := session.current_event()
	assert_eq(event["card"]["relation"], "Made my car · I own 8 shares")
	assert_eq(event["choices"][2]["hint"]["text"], "I get $3,000, less than last year")
	assert_eq(session.choose(0)["card_chips"][0]["text"], "Car's condition +15")
	assert_eq(car.condition, 75)
	car.condition = 95
	assert_eq(CarRecall.view(state, assets, "putter")["choices"][0]["hint"]["text"],
			"Free. My car's condition +5")
	var logged := state.life_log.size()
	CompanyEvents.resolve(state, assets, pending, 2)
	assert_eq(state.life_log.size(), logged + 1)
	assert_eq(state.cars.size(), 0)
	assert_eq(state.player.money, 13000)
	assert_false(CompanyEvents.is_valid(state, assets, pending))


func test_ignoring_a_recall_shows_all_it_changes() -> void:
	var seen := {}
	for i in 40:
		state.cars.clear()
		var car := _drive()
		state.player.set_stat("health", 50)
		state.player.set_stat("happiness", 50)
		var result := CarRecall.resolve(state, assets, "putter", 1)
		seen[result["success"]] = true
		var texts: Array = (result["card_chips"] as Array).map(
				func(c: Dictionary) -> String: return c["text"])
		if result["success"]:
			assert_eq(texts, ["Happiness +3"])
			assert_eq(car.condition, 60)
		else:
			assert_eq(texts, ["Car's condition −25", "Health −6", "Happiness −3"])
			assert_eq(state.player.get_stat("health"), 44)
	assert_eq(seen.size(), 2)


func test_a_car_with_a_bigger_loan_cannot_be_sold_there() -> void:
	_drive().loan = 5000
	assert_eq((CarRecall.view(state, assets, "putter")["choices"] as Array).size(), 2)


func test_tips_need_somebody_and_time_between_them() -> void:
	for i in 40:
		assert_eq(StockTips.offer(state, assets), {}, "nobody to give one")
	var who := _friend()
	var found := {}
	for i in 100:
		if found.is_empty():
			found = StockTips.offer(state, assets)
	assert_eq(found["target"], who.person.id)
	assert_true(CompanyEvents.is_valid(state, assets, found))
	market.tip = {}
	assert_eq(StockTips.offer(state, assets), {}, "too soon")


func test_buying_on_a_tip_and_how_it_went() -> void:
	var who := _friend()
	who.tips_right = 1
	who.tips_wrong = 2
	_price("blorp", 30.0, 30.0)
	_tip(who)
	var event := session.current_event()
	assert_eq(event["text"], "“Buy Blorp. My dentist's neighbour says it'll be huge.”")
	assert_eq(event["card"]["relation"], "Friend · tips: 1 right, 2 wrong")
	assert_eq(event["choices"][0]["label"], "Buy 20 shares")
	assert_eq(event["choices"][1]["label"], "Ask how he knows")
	session.choose(0)
	assert_eq(market.shares("blorp"), 20)
	assert_eq(state.life_log[-1]["text"],
			"I bought 20 shares of Blorp because of a dentist's neighbour.")
	_a_year_later(24.0)
	var told := CompanyEvents.pick(state, assets)
	assert_eq(told["card"]["relation"], "Tips: 1 right, 3 wrong")
	assert_eq(told["card"]["chips"][0]["text"], "Blorp ▼ 20%")
	assert_eq(told["card"]["chips"][1]["text"], "My 20 shares −$120")
	assert_string_ends_with(told["text"], "The dentist's neighbour can't be reached.")
	assert_eq(market.tip, {})


func test_a_tip_i_ignored_only_counts_on_their_record() -> void:
	var who := _friend()
	_tip(who)
	session.choose(2)
	assert_eq(market.shares("blorp"), 0)
	_a_year_later(40.0)
	StockTips.settle(state)
	StockTips.settle(state)
	assert_eq(who.tips_right, 1)
	assert_eq(market.tip, {})


func test_asking_comes_back_with_an_answer_and_no_more_asking() -> void:
	_tip(_friend("female"), "blorp", false)
	assert_eq(session.current_event()["choices"][1]["label"], "Ask how she knows")
	var result := session.choose(1)
	assert_true(result["rolled"])
	assert_true(session.has_pending())
	var again := session.current_event()
	assert_eq((again["choices"] as Array).size(), 2)
	assert_string_ends_with(again["choices"][0]["label"], " of Blorp")
	assert_eq(again["text"], result["text"])
	assert_has(["shaky", "unclear"], market.tip["asked"])


func test_a_split_keeps_a_tips_sums_right() -> void:
	_tip(_friend())
	market.tip.merge({"shares": 10, "price": 400.0}, true)
	market.add_shares("blorp", 10, 4000)
	_price("blorp", 400.0, StockMarket.SPLIT_PRICE * 3.0)
	market._move_prices(assets.companies, 0.0, 2021, false)
	assert_eq(market.tip["shares"], 20)
	assert_almost_eq(float(market.tip["price"]), 200.0, 0.01)


func test_a_tip_survives_a_save() -> void:
	var who := _friend()
	who.tips_wrong = 3
	_tip(who)
	var copy := GameState.from_dict(JSON.parse_string(JSON.stringify(state.to_dict())))
	var loaded := _session(copy)
	assert_eq(loaded.current_event()["text"], session.current_event()["text"])
	assert_true(copy.finances.stocks.tip == market.tip)
	assert_eq(copy.find_relation(who.person.id).tips_wrong, 3)
