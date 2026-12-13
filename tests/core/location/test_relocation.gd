extends GutTest
## Relocation through the Money tab: city moves, visa rules and rolls, and what emigrating
## leaves behind.

var countries: Countries
var assets: Assets
var state: GameState
var friend: Relationship


func before_all() -> void:
	countries = Countries.new()
	countries.load_file("res://data/countries.json")
	assets = Assets.new()
	assets.load_file("res://tests/fixtures/assets.json")


func before_each() -> void:
	state = GameState.new_life(7, 2000)
	state.assets = assets
	state.countries = countries
	state.country = "us"
	state.city = "chicago"
	state.player.country = "us"
	state.player.age = 30
	state.player.money = 100000
	var person := LifeCharacter.new()
	person.id = state.take_person_id()
	friend = state.add_relation(Relationship.create(person, "friend", 60, 30))


func after_each() -> void:
	TextFormat.currency_symbol = "$"


func test_actions_need_country_data() -> void:
	var ids := Money.actions(state, assets).map(func(a: Dictionary) -> String: return a["id"])
	assert_has(ids, "move_city")
	assert_has(ids, "emigrate")
	state.countries = null
	ids = Money.actions(state, assets).map(func(a: Dictionary) -> String: return a["id"])
	assert_does_not_have(ids, "emigrate")


func test_move_city_sells_home_and_keeps_job() -> void:
	var home := Home.new()
	home.def_id = "studio"
	home.value = 150000
	home.mortgage = 50000
	state.home = home
	state.job = Job.new()
	var ids := Money.options(state, assets, "move_city").map(
			func(o: Dictionary) -> String: return o["id"])
	assert_does_not_have(ids, "city:chicago", "not the current city")
	var text := Money.do_option(state, assets, "city:new_york")
	assert_eq(state.city, "new_york")
	assert_null(state.home)
	assert_not_null(state.job)
	assert_eq(state.player.money, 100000 - Relocation.move_city_cost(state) + 100000)
	assert_string_contains(text, "New York City")


func test_visa_requirements() -> void:
	assert_string_contains(Relocation.visa_problem(state, "se"), "degree")
	assert_string_contains(Relocation.visa_problem(state, "de"), "job")
	state.education.degrees.append("bachelor")
	assert_eq(Relocation.visa_problem(state, "se"), "")
	state.player.money = 40000
	assert_string_contains(Relocation.visa_problem(state, "sg"), "cash")
	assert_eq(Relocation.visa_problem(state, "fr"), "")
	var ids := Money.options(state, assets, "emigrate").map(
			func(o: Dictionary) -> String: return o["id"])
	assert_has(ids, "visa:fr")
	assert_does_not_have(ids, "visa:sg", "not enough cash")
	assert_does_not_have(ids, "visa:de", "no job")
	assert_does_not_have(ids, "visa:us", "already here")


func test_emigrating_leaves_things_behind() -> void:
	state.bonuses = {"visa_free": true}
	state.job = Job.new()
	var rental := Home.new()
	rental.def_id = "studio"
	rental.rented = true
	state.home = rental
	var text := Money.do_option(state, assets, "visa:fr")
	assert_eq(state.country, "fr")
	assert_false(countries.city("fr", state.city).is_empty())
	assert_eq(state.player.country, "us", "nationality stays")
	assert_null(state.job)
	assert_null(state.home)
	assert_eq(friend.closeness, 40)
	assert_eq(state.player.money, 100000 - Relocation.EMIGRATE_COST)
	assert_eq(TextFormat.currency_symbol, "€")
	assert_string_contains(text, "France")
	assert_true(Conditions.evaluate("abroad()", state))


func test_rejected_visa_waits_a_year() -> void:
	var fixture := {"default": "home", "countries": [
		{"id": "home", "name": "Home", "short": "Home", "symbol": "$",
			"cities": [{"id": "a", "name": "A"}]},
		{"id": "fortress", "name": "Fortress", "short": "Fortress", "symbol": "F",
			"visa": {"chance": 0.0, "min_money": 0, "needs": ""},
			"cities": [{"id": "b", "name": "B"}]},
	]}
	var strict := Countries.new()
	strict.set_data(fixture)
	state.countries = strict
	state.country = "home"
	state.player.country = "home"
	var text := Money.do_option(state, assets, "visa:fortress")
	assert_string_contains(text, "rejected")
	assert_eq(state.country, "home")
	assert_eq(state.player.money, 100000, "no moving costs on a rejection")
	assert_string_contains(Relocation.visa_problem(state, "fortress"), "this year")
	state.applications.clear()
	assert_eq(Relocation.visa_problem(state, "fortress"), "", "next year")


func test_citizens_return_home_without_a_visa() -> void:
	state.country = "se"
	state.city = "gothenburg"
	state.player.money = 15000
	assert_eq(Relocation.visa_problem(state, "us"), "")
	assert_eq(Relocation.visa_chance(state, "us"), 1.0)
	var text := Money.do_option(state, assets, "visa:us")
	assert_eq(state.country, "us")
	assert_string_contains(text, "back home")
