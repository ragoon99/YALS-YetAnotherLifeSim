extends GutTest
## v4 save fields, v3 -> v4 migration, and save/reload determinism with money actions.

const PATH := "user://test_saves/money.json"

var assets: Assets
var careers: Careers
var generator: LifeGenerator


func before_all() -> void:
	assets = Assets.new()
	assets.load_file("res://tests/fixtures/assets.json")
	careers = Careers.new()
	careers.load_files("res://tests/fixtures/careers.json", "res://tests/fixtures/majors.json")
	generator = LifeGenerator.new()
	generator.load_data("res://data/names.json", "res://data/traits.json")


func after_each() -> void:
	SaveIO.delete(PATH)


func test_v3_save_migrates_to_v4() -> void:
	var s := GameState.new_life(4, 2000)
	s.player.age = 40
	s.player.money = 5000
	s.debt = 700
	var d := s.to_dict()
	for key: String in ["home", "cars", "finances"]:
		d.erase(key)
	d["version"] = 3
	var data: Dictionary = SaveIO.migrate(d)
	assert_eq(data["version"], GameState.SAVE_VERSION)
	var migrated := GameState.from_dict(data)
	assert_null(migrated.home)
	assert_true(migrated.cars.is_empty())
	assert_eq(migrated.finances.credit_score, 650)
	assert_eq(migrated.finances.housing_index(), 1000)
	assert_eq(migrated.finances.bankrupt_years, 0)
	assert_eq(migrated.debt, 700)
	assert_eq(migrated.player.money, 5000)
	# v6 places old lives in the default country (renamed in v13).
	s.country = SaveIO.RENAMED_COUNTRIES[SaveIO.LEGACY_COUNTRY]
	s.city = SaveIO.RENAMED_CITIES[SaveIO.LEGACY_CITY]
	s.player.country = SaveIO.RENAMED_COUNTRIES[SaveIO.LEGACY_COUNTRY]
	assert_eq(migrated.to_dict(), s.to_dict())


func test_round_trip_with_assets() -> void:
	var s := GameState.new_life(8, 2000)
	s.player.age = 45
	var home := Home.new()
	home.def_id = "condo"
	home.value = 163456
	home.condition = 81
	home.mortgage = 90001
	home.mortgage_years = 22
	home.years_owned = 8
	s.home = home
	var car := Car.new()
	car.def_id = "used_sedan"
	car.value = 9000
	car.condition = 44
	car.loan = 1234
	car.loan_years = 2
	car.years_owned = 3
	s.cars.append(car)
	var f := s.finances
	f.credit_score = 712
	f.missed_payments = 1
	f.investments = {"stocks": 12345, "crypto": 7}
	f.items.append("yacht")
	f.will = {"5": 25, "9": 50}
	f.will_things = Will.FAIR
	f.gifts = {"pond": 9}
	f.bankrupt_years = 2
	f.market["housing"] = 1234
	assert_eq(SaveIO.save(s, PATH), OK)
	var loaded := SaveIO.load_state(PATH)
	assert_eq(loaded.to_dict(), s.to_dict())
	assert_eq(loaded.home.def_id, "condo")
	assert_eq(loaded.cars[0].loan, 1234)
	assert_eq(loaded.finances.items, ["yacht"] as Array[String])


func test_save_and_reload_with_money_plays_out_identically() -> void:
	var straight := _session(generator.create(59, 2000))
	_advance(straight, 60)
	var reloaded := _session(generator.create(59, 2000))
	_advance(reloaded, 35)
	assert_eq(SaveIO.save(reloaded.state, PATH), OK)
	reloaded = _session(SaveIO.load_state(PATH))
	_advance(reloaded, 25)
	assert_eq(reloaded.state.to_dict(), straight.state.to_dict())
	var log_text := "\n".join(
			straight.state.life_log.map(func(e: Dictionary) -> String: return e["text"]))
	assert_string_contains(log_text, "To the moon", "the routine invested")
	assert_string_contains(log_text, "Vroom", "the routine bought a car")


func _session(state: GameState) -> LifeSession:
	return LifeSession.new(state, EventEngine.new(), generator.people, Interactions.new(), careers,
			assets)


# A fixed routine that uses work and money actions, driven by the session RNG.
func _advance(session: LifeSession, years: int) -> void:
	for i in years:
		if session.is_over():
			return
		session.age_up()
		var rng := session.state.rng
		var work := session.work_actions().map(func(a: Dictionary) -> String: return a["id"])
		for action_id: String in ["study", "find_job"]:
			if action_id in work and rng.chance(0.6):
				var options := session.work_options(action_id).filter(
						func(o: Dictionary) -> bool: return not Minigames.is_minigame(o["id"]))
				if not options.is_empty():
					session.do_work_option(rng.pick(options)["id"])
		var money := session.money_actions().map(func(a: Dictionary) -> String: return a["id"])
		var tried: Array[String] = [
			"rent_home", "buy_home", "buy_car", "invest", "vacation", "borrow",
		]
		for action_id in tried:
			if action_id in money and rng.chance(0.3):
				var options := session.money_options(action_id)
				if not options.is_empty() and options[0].has("open"):
					options = session.money_options(String(rng.pick(options)["open"]))
				if not options.is_empty():
					session.do_money_option(rng.pick(options)["id"])
