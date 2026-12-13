extends GutTest
## Countries: data validation, economy factors, laws, currency symbol, conditions, birth
## places and the v6 save migration.

const FIXTURE := {
	"default": "rich",
	"countries": [
		{"id": "rich", "name": "Richland", "short": "Rich", "symbol": "R$", "names": "",
			"weight": 99,
			"salary": 2.0, "cost": 1.5, "housing": 2.0, "tax": 0.3, "tuition": 0.5,
			"laws": {"drinking_age": 21, "gambling": false, "death_penalty": true},
			"visa": {"chance": 0.5, "min_money": 1000, "needs": "degree"}, "blurb": "Rich.",
			"cities": [
				{"id": "capital", "name": "Capital", "weight": 1, "housing": 1.5, "jobs": 1.2},
				{"id": "village", "name": "Village", "weight": 1, "housing": 0.5, "jobs": 0.8},
			]},
		{"id": "poor", "name": "Poorland", "short": "Poor", "symbol": "P", "names": "nordic",
			"weight": 1,
			"salary": 0.5, "cost": 0.5, "housing": 0.5, "tax": 0.1, "tuition": 0.0,
			"laws": {"drinking_age": 16}, "visa": {"chance": 1.0, "min_money": 0, "needs": ""},
			"blurb": "Poor.",
			"cities": [{"id": "town", "name": "Town", "weight": 1, "housing": 1.0, "jobs": 1.0}]},
	],
}

var countries: Countries
var state: GameState


func before_each() -> void:
	countries = Countries.new()
	countries.set_data(FIXTURE)
	state = GameState.new_life(1, 2000)
	state.player.age = 30
	_place("rich", "capital")


func after_each() -> void:
	TextFormat.currency_symbol = "$"


func test_real_data_is_valid() -> void:
	var real := DataLoader.load_dict("res://data/countries.json")
	assert_eq(Countries.validate(real), [] as Array[String])
	assert_eq(Countries.validate(FIXTURE), [] as Array[String])


func test_validate_reports_problems() -> void:
	var bad := FIXTURE.duplicate(true)
	var rich: Dictionary = bad["countries"][0]
	rich["tax"] = 0.9
	rich["laws"] = {"jaywalking": true, "gambling": 3}
	rich["visa"] = {"chance": 0.0, "needs": "charm"}
	rich["cities"] = []
	bad["default"] = "nowhere"
	var text := "\n".join(Countries.validate(bad))
	var expected_problems: Array[String] = [
		"tax must", "unknown law 'jaywalking'", "law 'gambling' has the wrong type",
		"visa chance", "visa needs", "no cities", "default country",
	]
	for expected in expected_problems:
		assert_string_contains(text, expected)


func test_neutral_without_country_data() -> void:
	var plain := GameState.new_life(1, 2000)
	for key in Countries.FACTORS:
		assert_eq(Countries.factor(plain, key), 1.0)
	assert_eq(Countries.jobs_factor(plain), 1.0)
	assert_eq(Countries.tax_rate(plain), FinanceSystem.TAX_RATE)
	assert_eq(Countries.law(plain, "drinking_age"), 18)
	assert_eq(Countries.symbol(plain), "$")


func test_factors_laws_and_symbol() -> void:
	assert_eq(Countries.factor(state, "salary"), 2.0)
	assert_eq(Countries.factor(state, "housing"), 3.0, "country x city")
	assert_eq(Countries.jobs_factor(state), 1.2)
	assert_eq(Countries.tax_rate(state), 0.3)
	assert_eq(Countries.law(state, "gambling"), false)
	_place("poor", "town")
	assert_eq(Countries.law(state, "gambling"), true, "default when the country doesn't set it")
	assert_eq(Countries.symbol(state), "P")


func test_economy_scales_with_country() -> void:
	var assets := Assets.new()
	assets.load_file("res://tests/fixtures/assets.json")
	state.assets = assets
	var studio := assets.home("studio")
	assert_eq(Money.home_rent(state, studio), 9600 * 3)
	assert_eq(Money.home_price(state, studio), Home.market_value(120000 * 3,
			state.finances.housing_index(), 100))
	assert_eq(FinanceSystem.lifestyle_cost(0, Countries.factor(state, "cost")), 6000)
	state.job = Job.new()
	state.job.salary = 100000
	assert_eq(FinanceSystem.net_income(state), 70000, "30% tax")
	state.bonuses = {"tax_cut": 0.05}
	assert_eq(FinanceSystem.net_income(state), 75000)
	assert_eq(EducationSystem.tuition(state, 10000), 5000)
	state.bonuses = {"tuition_paid": true}
	assert_eq(EducationSystem.tuition(state, 10000), 0)
	var career := {"levels": [{"salary": 40000}]}
	assert_eq(Careers.local_salary(state, career, 1, 0), 80000)


func test_currency_symbol_in_text() -> void:
	TextFormat.currency_symbol = "kr "
	assert_eq(TextFormat.money(1500), "kr 1,500")
	assert_eq(TextFormat.money(-50), "-kr 50")
	assert_eq(TextFormat.format(state, "I found $20 in {city}, {country}."),
			"I found kr 30 in Capital, Rich.", "amount scaled by the cost of living (1.5)")


func test_conditions() -> void:
	assert_true(Conditions.evaluate("country() == 'rich' and city() == 'capital'", state))
	assert_true(Conditions.evaluate("law('death_penalty') and not law('gambling')", state))
	assert_true(Conditions.evaluate("can_drink()", state))
	state.player.age = 20
	assert_false(Conditions.evaluate("can_drink()", state), "21 here")
	state.player.country = "rich"
	assert_false(Conditions.evaluate("abroad()", state))
	state.player.country = "poor"
	assert_true(Conditions.evaluate("abroad()", state))


func test_birth_place_is_weighted_and_sets_nationality() -> void:
	var generator := _generator()
	var rich := 0
	for i in 40:
		var s := generator.create(i, 2000)
		assert_true(countries.has(s.country))
		assert_false(countries.city(s.country, s.city).is_empty())
		assert_eq(s.player.country, s.country)
		rich += int(s.country == "rich")
	assert_gt(rich, 30, "weight 99 vs 1")


func test_choosing_the_birth_place_needs_the_skills() -> void:
	var generator := _generator()
	var options := {"country": "poor", "city": "town"}
	var picked := 0
	for i in 10:
		picked += int(generator.create(i, 2000, options).country == "poor")
	assert_lt(picked, 5, "ignored without choose_country")
	options["bonuses"] = {"choose_country": true}
	var s := generator.create(1, 2000, options)
	assert_eq(s.country, "poor")
	assert_true(s.player.first_name in generator.people.regions["nordic"]["first"][s.player.gender],
			"local name pool")
	options["country"] = "rich"
	options["city"] = "village"
	var cities := {}
	for i in 12:
		cities[generator.create(i, 2000, options).city] = true
	assert_eq(cities.size(), 2, "the city stays random without choose_city")
	options["bonuses"] = {"choose_country": true, "choose_city": true}
	assert_eq(generator.create(1, 2000, options).city, "village")


func test_npcs_get_local_names() -> void:
	var generator := _generator()
	_place("poor", "town")
	var person := generator.people.make(state, "female", 30)
	assert_true(person.first_name in generator.people.regions["nordic"]["first"]["female"])
	assert_eq(person.country, "poor")


func test_v5_save_migrates_to_default_country() -> void:
	var s := GameState.new_life(4, 2000)
	var d := s.to_dict()
	d.erase("country")
	d.erase("city")
	d["version"] = 5
	var migrated := GameState.from_dict(SaveIO.migrate(d))
	var country: String = SaveIO.RENAMED_COUNTRIES[SaveIO.LEGACY_COUNTRY]
	var city: String = SaveIO.RENAMED_CITIES[SaveIO.LEGACY_CITY]
	assert_eq(migrated.country, country)
	assert_eq(migrated.city, city)
	assert_eq(migrated.player.country, country)
	var real := Countries.new()
	real.load_file("res://data/countries.json")
	assert_false(real.city(country, city).is_empty(), "exists in data")
	assert_eq(real.get_country(country)["salary"], 1.0, "the balanced economy")


func test_v12_save_gets_real_places() -> void:
	var s := GameState.new_life(4, 2000)
	s.country = "neon_isles"
	s.city = "quiet_cove"
	s.player.country = "tiger_bay"
	s.countries_lived.assign(["neon_isles", "somewhere_new"])
	var d := s.to_dict()
	d["version"] = 12
	var migrated := GameState.from_dict(SaveIO.migrate(d))
	assert_eq(migrated.country, "jp")
	assert_eq(migrated.city, "kagoshima")
	assert_eq(migrated.player.country, "sg")
	assert_eq(migrated.countries_lived, ["jp", "somewhere_new"] as Array[String])
	var real := Countries.new()
	real.load_file("res://data/countries.json")
	for old: String in SaveIO.RENAMED_COUNTRIES:
		assert_false(real.get_country(SaveIO.RENAMED_COUNTRIES[old]).is_empty(), old)
	var all_cities := {}
	for c: Dictionary in real.choices():
		for city: Dictionary in c["cities"]:
			all_cities[city["id"]] = true
	for old: String in SaveIO.RENAMED_CITIES:
		assert_true(all_cities.has(SaveIO.RENAMED_CITIES[old]), old)


func test_cities_have_states() -> void:
	var real := Countries.new()
	real.load_file("res://data/countries.json")
	assert_eq(real.state_name("us", "phoenix"), "Arizona")
	assert_eq(real.state_name("sg", "tampines"), "", "a city-state has none")


func test_event_money_and_text_scale_with_cost() -> void:
	# Richland's cost factor is 1.5.
	assert_eq(Countries.scale_money(state, 1000), 1500)
	TextFormat.currency_symbol = "R$"
	var text := TextFormat.format(state, "I paid $1,000 and $5. A $9.4 million scam.")
	assert_eq(text, "I paid R$1,500 and R$8. A R$9.4 million scam.")
	var before := state.player.money
	Effects.apply(state, {"money": -1000})
	assert_eq(state.player.money, before - 1500)
	state.countries = null
	TextFormat.currency_symbol = "$"
	assert_eq(TextFormat.format(state, "I paid $1,000."), "I paid $1,000.", "no country data")


func test_save_round_trip_keeps_location() -> void:
	var loaded := GameState.from_dict(state.to_dict())
	assert_eq(loaded.country, "rich")
	assert_eq(loaded.city, "capital")


func _place(country_id: String, city_id: String) -> void:
	state.countries = countries
	state.country = country_id
	state.city = city_id


func _generator() -> LifeGenerator:
	var generator := LifeGenerator.new()
	generator.load_data("res://data/names.json", "res://data/traits.json")
	generator.countries = countries
	return generator
