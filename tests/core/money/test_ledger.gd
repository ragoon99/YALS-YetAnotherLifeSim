extends GutTest
## The books of my life (Ledger) and what My money makes of them (MoneyView).

const PATH := "user://test_saves/ledger.json"
const PROFILE := "user://test_saves/ledger_profile.json"

var state: GameState


func before_each() -> void:
	GameManager.save_path = PATH
	SaveIO.delete(PATH)
	ProfileManager.profile_path = PROFILE
	SaveIO.delete(PROFILE)
	ProfileManager.load_profile()
	TextFormat.currency_symbol = "$"
	state = GameState.new_life(4, 2000)
	state.assets = Assets.new()


func after_all() -> void:
	SaveIO.delete(PATH)
	SaveIO.delete(PROFILE)
	GameManager.save_path = GameManager.DEFAULT_SAVE_PATH
	ProfileManager.profile_path = ProfileManager.DEFAULT_PROFILE_PATH
	ProfileManager.load_profile()
	TextFormat.currency_symbol = "$"


func test_whole_lives_add_up() -> void:
	for seed_value: int in [3, 14, 27, 58, -9]:
		GameManager.new_life(absi(seed_value), {"slots": seed_value < 0})  # one in seasons
		var session := GameManager.session
		var books := session.state.finances.ledger
		var rng := LifeRng.new(absi(seed_value))
		var opening := books.balance
		while not session.is_over() and session.state.player.age < 85:
			_busy_year(session, rng)
			assert_eq(books.balance, session.state.player.money,
					"nothing unbooked at %d" % session.state.player.age)
			if books.balance != session.state.player.money:
				return
			assert_eq(MoneyView.holdings(session.state, session.assets)["worth"],
					session.net_worth(), "both tabs say the same")
		var total := opening
		for year in books.years:
			var parts: Dictionary = year["parts"]
			for part: String in parts:
				total += int(parts[part][0]) - int(parts[part][1])
				if part == "rest":
					fail_test("I don't know what %s was at %d" % [parts[part], year["age"]])
		assert_eq(total, session.state.player.money, "every year together is what I have")
		assert_eq(books.from_age, 0)


func test_the_books_survive_a_save_in_the_middle_of_a_year() -> void:
	GameManager.new_life(14)
	var rng := LifeRng.new(1)
	while GameManager.session.state.player.age < 30 and not GameManager.session.is_over():
		_busy_year(GameManager.session, rng)
	var before := GameManager.session.state.finances.ledger.to_dict()
	assert_gt((before["years"] as Array).size(), 10)
	assert_eq(SaveIO.save(GameManager.session.state, PATH), OK)
	assert_eq(SaveIO.load_state(PATH).finances.ledger.to_dict(), before)


func test_a_life_from_before_the_books_starts_them_on_its_next_birthday() -> void:
	state.player.age = 40
	state.player.money = 5000
	state.finances.last_net_worth = 4000
	state.finances.knows_last_net_worth = true
	var old := state.to_dict()
	(old["finances"] as Dictionary).erase("ledger")
	var loaded := GameState.from_dict(old)
	loaded.assets = state.assets
	Ledger.open(loaded)
	assert_true(MoneyView.is_too_new(loaded))
	assert_eq(MoneyView.ages(loaded), [40] as Array[int])
	assert_eq(MoneyView.life(loaded, 5000)["line"],
			[{"age": 39, "worth": 4000}, {"age": 40, "worth": 5000}] as Array[Dictionary])
	Ledger.close_year(loaded, 5000)
	loaded.player.age = 41
	assert_false(MoneyView.is_too_new(loaded))
	assert_eq(MoneyView.ages(loaded), [41] as Array[int], "40 was only half written")


func test_an_heir_starts_with_empty_books() -> void:
	GameManager.new_life(14)
	var session := GameManager.session
	session.state.player.age = 60
	session.state.player.money = 90000
	var child := session.state.add_relation(Relationship.create(
			session.people.make(session.state, "female", 30), "child", 90, 0))
	session.state.player.alive = false
	GameManager.continue_as_heir(child.person.id)
	var books := GameManager.session.state.finances.ledger
	assert_true(books.is_open)
	assert_eq(books.balance, GameManager.session.state.player.money)
	assert_eq(books.from_age, 31)


func test_the_forecast_is_what_the_next_birthday_does() -> void:
	GameManager.new_life(14)
	var s := GameManager.session.state
	s.player.age = 35
	s.player.money = 50000
	s.finances.ledger.balance = 50000
	s.debt = 9000
	s.job = Job.new()
	s.job.career_id = "office"
	s.job.salary = 96000
	var car := Car.new()
	car.def_id = "family_suv"
	car.value = 20000
	car.loan = 9800
	car.loan_years = 2
	car.insured = true
	s.cars.append(car)
	var ahead := MoneyView.forecast(s, s.assets)
	assert_eq(ahead["years"], 2)
	assert_eq(ahead["loan"], s.assets.name_of("cars", "family_suv"))
	FinanceSystem.new(s.assets).on_year(s)
	assert_eq(s.player.money - 50000, int(ahead["amount"]))
	assert_eq(s.finances.ledger.balance, s.player.money, "each part was booked by itself")


func test_a_year_is_cut_into_a_hundred_dollars() -> void:
	_book({"salary": 96000, "gifts": 300, "living": -34720, "tax": -19200, "mortgage": -15000,
			"upkeep": -5026, "children": -7680, "dates": -1840, "cars": -12000})
	var year := MoneyView.year(state, 0)
	assert_eq(year["made"], 96300)
	assert_eq(year["spent"], 83466)
	assert_eq(year["kept"], 12834)
	var pieces: Array[Dictionary] = year["pieces"]
	assert_eq(pieces.map(func(p: Dictionary) -> String: return p["group"]),
			["live", "home", "tax", "kids", "fun"])
	var whole := int(year["kept_of_note"])
	for piece in pieces:
		whole += int(piece["of_note"])
	assert_eq(whole, 100)
	assert_eq(year["swaps"], [{"part": "cars", "name": "Cars", "amount": -12000}]
			as Array[Dictionary], "a car isn't money spent")
	assert_eq(MoneyView.parts(state, 0, "home").map(
			func(p: Dictionary) -> int: return p["amount"]), [15000, 5026])


func test_spending_too_much_and_making_nothing() -> void:
	_book({"salary": 10000, "living": -12500})
	var year := MoneyView.year(state, 0)
	assert_eq(year["over"], 25)
	assert_eq(year["kept_of_note"], 0)
	state.finances.ledger = Ledger.new()
	_book({"living": -300, "tax": -100})
	year = MoneyView.year(state, 0)
	assert_eq([year["made"], year["over"]], [0, 0])
	assert_eq(year["pieces"][0]["of_note"], 75, "of what I spent")
	state.finances.ledger = Ledger.new()
	assert_eq(MoneyView.year(state, 0)["pieces"], [] as Array[Dictionary])


func test_wins_and_losses_of_a_year_count_together() -> void:
	_book({})
	for amount: int in [500, -200, -400]:
		Ledger.note(state, "casino", amount)
	var year := MoneyView.year(state, 0)
	assert_eq([year["made"], year["spent"]], [0, 100])


func test_every_part_belongs_somewhere_and_has_a_name() -> void:
	var fallback_cost := MoneyView.cost_name("nothing")
	var fallback_income := MoneyView.income_name("nothing")
	for group: String in MoneyView.GROUPS:
		assert_true(Palette.NOTE.has(group), group)
		for part: String in MoneyView.GROUPS[group]:
			assert_ne(MoneyView.cost_name(part), fallback_cost, part)
	for part: String in Ledger.INCOME.values():
		assert_ne(MoneyView.income_name(part), fallback_income, part)
	for part in MoneyView.EARNED:
		assert_ne(MoneyView.income_name(part), fallback_income, part)


func test_what_i_have_is_my_net_worth() -> void:
	GameManager.new_life(14)
	var s := GameManager.session.state
	s.player.age = 40
	s.player.money = -700
	s.debt = 1200
	s.finances.loan = 3000
	s.finances.loan_years = 1
	s.home = Home.new()
	s.home.def_id = "beige_condo"
	s.home.value = 200000
	s.home.mortgage = 230000
	s.home.mortgage_years = 20
	s.finances.items.append("yacht")
	s.finances.investments["index"] = 5000
	var view := MoneyView.holdings(s, s.assets)
	assert_eq(view["worth"], GameManager.session.net_worth())
	assert_eq(view["owe"], -(700 + 1200 + 3000 + 230000))
	var debts: Array[Dictionary] = view["debts"]
	assert_true(debts.any(func(row: Dictionary) -> bool: return row["name"] == "Overdrawn"))


func test_what_moved_my_net_worth_leaves_out_small_things() -> void:
	_book({"casino": -90})
	Ledger.move(state, "inheritance", 40000, "Neema")
	Ledger.close_year(state, 40000)
	state.player.age = 1
	Ledger.move(state, "divorce", -20000, "Sam")
	var life := MoneyView.life(state, 20000)
	var moves: Array[Dictionary] = life["moves"]
	assert_eq(moves.map(func(m: Dictionary) -> String: return m["name"]),
			["Neema left me money", "Divorced Sam"])
	assert_eq((life["line"] as Array).size(), 2)


func test_the_chart_has_few_round_amounts() -> void:
	for ends: Array in [[0, 0], [0, 7], [-31000, 113698], [-900, -20], [0, 2400000000]]:
		var amounts := WorthChart.ticks(ends[0], ends[1])
		assert_between(amounts.size(), 2, 7, str(ends))
		assert_true(amounts[0] <= mini(ends[0], 0) and amounts[-1] >= maxi(ends[1], 0), str(ends))
		assert_has(amounts, 0)


# Books made of these amounts, at age 0.
func _book(parts: Dictionary) -> void:
	Ledger.open(state)
	for part: String in parts:
		Ledger.note(state, part, parts[part])


# Answers everything, tries anything the pages offer, then has a birthday.
func _busy_year(session: LifeSession, rng: LifeRng) -> void:
	var tries := 0
	while (session.in_court() or session.has_pending()) and tries < 40:
		tries += 1
		if session.in_court():
			session.do_court_option(rng.pick(session.court_options())["id"])
		else:
			var choices: Array = session.current_event().get("choices", [])
			session.choose(rng.randi_range(0, maxi(choices.size() - 1, 0)))
	for i in 4:
		_try_a_sheet(session, rng)
		var kind := rng.randi_range(0, 2)
		var actions: Array[Dictionary] = session.activities() if kind == 0 \
				else session.money_actions()
		if actions.is_empty() or session.is_over():
			continue
		var id: String = rng.pick(actions)["id"]
		var options: Array[Dictionary] = session.activity_options(id) if kind == 0 \
				else session.money_options(id)
		options = options.filter(func(o: Dictionary) -> bool:
			return not o.get("off", false) and not o.get("short", false) and o.has("id") \
					and not String(o["id"]).begins_with("hood") \
					and not String(o["id"]).begins_with("minigame"))
		if options.is_empty():
			continue
		var option: String = rng.pick(options)["id"]
		if kind == 0:
			session.do_activity(option)
		else:
			session.do_money_option(option)
		if session.state.finances.ledger.balance != session.state.player.money:
			fail_test("%s isn't in the books yet" % option)
	if not session.in_court() and not session.has_pending() and not session.is_over():
		session.age_up()


# One of the actions on the sheet of a home or car of mine.
func _try_a_sheet(session: LifeSession, rng: LifeRng) -> void:
	var ids: Array[String] = []
	if session.state.home != null and session.state.home.is_owned():
		ids.append("home")
	for i in session.state.properties.size():
		ids.append("prop:%d" % i)
	for i in session.state.cars.size():
		ids.append("car:%d" % i)
	if ids.is_empty() or session.is_over():
		return
	var actions: Array = session.money_sheet(rng.pick(ids)).get("actions", [])
	actions = actions.filter(func(o: Dictionary) -> bool:
		return not o.get("off", false) and not o.get("short", false) and not o.has("open"))
	if not actions.is_empty():
		session.do_money_option(rng.pick(actions)["id"])


func test_every_money_option_has_a_part() -> void:
	for verb: String in Money.OPTION_ACTIONS:
		assert_ne(Ledger.of_money(verb), "rest", verb)
	for kind in Money.ASSET_KINDS:
		assert_ne(Ledger.of_money("sell:" + kind), "rest", kind)
	for verb: String in ["renovate", "refinance", "service"]:
		assert_ne(Ledger.of_money(verb + ":home"), "rest", verb)


func test_a_year_only_names_a_child_i_had_then() -> void:
	GameManager.new_life(14)
	state = GameManager.session.state
	state.player.age = 40
	var child := state.add_relation(Relationship.create(
			GameManager.session.people.make(state, "female", 6), "child", 90, 0))
	state.finances.ledger.years.clear()
	for age: int in [30, 38]:
		state.finances.ledger.years.append({"age": age, "parts": {"children": [0, 500, 1]}})
	assert_eq(MoneyView.year(state, 38)["pieces"][0]["name"], child.person.first_name)
	assert_eq(MoneyView.year(state, 30)["pieces"][0]["name"], "The kids")


func test_a_degree_moved_it_once() -> void:
	Ledger.open(state)
	for age: int in [18, 19, 20, 21]:
		state.player.age = age
		Ledger.move(state, "study", -9000)
	Ledger.move(state, "inheritance", 20000, "Neema")
	var moves: Array[Dictionary] = MoneyView.life(state, -16000)["moves"]
	assert_eq(moves.size(), 2)
	assert_eq([moves[0]["amount"], moves[0]["age"]], [-36000, 21])
