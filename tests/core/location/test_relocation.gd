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
	state.country = "amerigo"
	state.city = "freedomville"
	state.player.country = "amerigo"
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
	assert_does_not_have(ids, "city:freedomville", "not the current city")
	var text := Money.do_option(state, assets, "city:port_hustle")
	assert_eq(state.city, "port_hustle")
	assert_null(state.home)
	assert_not_null(state.job)
	assert_eq(state.player.money, 100000 - Relocation.move_city_cost(state) + 100000)
	assert_string_contains(text, "Port Hustle")


func test_visa_requirements() -> void:
	assert_string_contains(Relocation.visa_problem(state, "nordheim"), "degree")
	assert_string_contains(Relocation.visa_problem(state, "teutonia"), "job")
	state.education.degrees.append("bachelor")
	assert_eq(Relocation.visa_problem(state, "nordheim"), "")
	state.player.money = 40000
	assert_string_contains(Relocation.visa_problem(state, "tiger_bay"), "cash")
	assert_eq(Relocation.visa_problem(state, "baguettia"), "")
	var ids := Money.options(state, assets, "emigrate").map(
			func(o: Dictionary) -> String: return o["id"])
	assert_has(ids, "visa:baguettia")
	assert_does_not_have(ids, "visa:tiger_bay", "not enough cash")
	assert_does_not_have(ids, "visa:teutonia", "no job")
	assert_does_not_have(ids, "visa:amerigo", "already here")


func test_emigrating_leaves_things_behind() -> void:
	state.bonuses = {"visa_free": true}
	state.job = Job.new()
	var rental := Home.new()
	rental.def_id = "studio"
	rental.rented = true
	state.home = rental
	var text := Money.do_option(state, assets, "visa:baguettia")
	assert_eq(state.country, "baguettia")
	assert_false(countries.city("baguettia", state.city).is_empty())
	assert_eq(state.player.country, "amerigo", "nationality stays")
	assert_null(state.job)
	assert_null(state.home)
	assert_eq(friend.closeness, 40)
	assert_eq(state.player.money, 100000 - Relocation.EMIGRATE_COST)
	assert_eq(TextFormat.currency_symbol, "€")
	assert_string_contains(text, "Baguettia")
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
	state.country = "nordheim"
	state.city = "fjordvik"
	state.player.money = 15000
	assert_eq(Relocation.visa_problem(state, "amerigo"), "")
	assert_eq(Relocation.visa_chance(state, "amerigo"), 1.0)
	var text := Money.do_option(state, assets, "visa:amerigo")
	assert_eq(state.country, "amerigo")
	assert_string_contains(text, "back home")
