extends GutTest
## Net worth, wills and the default estate split.

var assets: Assets
var state: GameState


func before_all() -> void:
	assets = Assets.new()
	assets.load_file("res://tests/fixtures/assets.json")


func before_each() -> void:
	state = GameState.new_life(2, 2000)
	state.assets = assets
	state.player.age = 60


func test_net_worth() -> void:
	state.player.money = 10000
	state.debt = 3000
	var home := Home.new()
	home.def_id = "studio"
	home.value = 200000
	home.mortgage = 150000
	state.home = home
	var car := Car.new()
	car.def_id = "used_sedan"
	car.value = 12000
	car.loan = 2000
	state.cars.append(car)
	state.finances.investments = {"index_fund": 5000, "crypto": 1000}
	state.finances.items.append("designer_watch")
	# 10000 - 3000 + 50000 + 10000 + 6000 + 4000 (watch resale)
	assert_eq(Estate.net_worth(state, assets), 77000)
	assert_eq(Estate.net_worth(state), 73000, "items need the catalog")


func test_rented_home_adds_nothing() -> void:
	var home := Home.new()
	home.def_id = "studio"
	home.rented = true
	home.value = 999
	state.home = home
	assert_eq(Estate.net_worth(state, assets), 0)


func test_spouse_and_children_split() -> void:
	state.player.money = 100001
	_add("spouse")
	_add("child")
	_add("child")
	_add("child", false)
	_add("mother")
	var amounts := _amounts(Estate.heirs(state, assets))
	assert_eq(amounts, {"Spouse 2": 50000, "Child 3": 25001, "Child 4": 25000})


func test_spouse_without_children_gets_everything() -> void:
	state.player.money = 1000
	_add("spouse")
	_add("sibling")
	assert_eq(_amounts(Estate.heirs(state, assets)), {"Spouse 2": 1000})


func test_children_only() -> void:
	state.player.money = 900
	_add("child")
	_add("child")
	_add("child")
	assert_eq(_amounts(Estate.heirs(state, assets)),
			{"Child 2": 300, "Child 3": 300, "Child 4": 300})


func test_falls_back_to_parents_then_siblings_then_state() -> void:
	state.player.money = 1000
	var mom := _add("mother")
	var sis := _add("sibling")
	_add("friend")
	assert_eq(_amounts(Estate.heirs(state, assets)), {"Mother 2": 1000})
	mom.person.alive = false
	assert_eq(_amounts(Estate.heirs(state, assets)), {"Sibling 3": 1000})
	sis.person.alive = false
	var heirs := Estate.heirs(state, assets)
	assert_eq(heirs.size(), 1)
	assert_eq(heirs[0]["kind"], "state")
	assert_eq(heirs[0]["name"], "The state")


func test_will_goes_first_and_rest_follows_default() -> void:
	state.player.money = 1000
	var friend := _add("friend")
	var kid := _add("child")
	assert_true(Estate.set_will(state, friend.person.id, 25))
	assert_true(Estate.set_will(state, kid.person.id, 50))
	assert_false(Estate.set_will(state, friend.person.id, 100), "would pass 100%")
	assert_eq(state.finances.will_total(), 75)
	var heirs := Estate.heirs(state, assets)
	assert_eq(_amounts(heirs), {"Friend 2": 250, "Child 3": 750})
	assert_eq(heirs[0]["kind"], "friend")


func test_will_ignores_dead_beneficiaries_and_zero_removes() -> void:
	state.player.money = 1000
	var friend := _add("friend")
	_add("child")
	Estate.set_will(state, friend.person.id, 50)
	friend.person.alive = false
	assert_eq(_amounts(Estate.heirs(state, assets)), {"Child 3": 1000})
	Estate.set_will(state, friend.person.id, 0)
	assert_true(state.finances.will.is_empty())


func test_no_heirs_for_negative_estate() -> void:
	state.player.money = -10
	_add("child")
	assert_eq(Estate.heirs(state, assets), [] as Array[Dictionary])


func test_life_summary_has_net_worth_and_heirs() -> void:
	state.player.money = 5000
	_add("child")
	var summary := LifeSummary.build(state)
	assert_eq(summary["net_worth"], 5000)
	var heirs: Array = summary["heirs"]
	assert_eq(heirs.size(), 1)
	assert_eq(heirs[0]["amount"], 5000)
	assert_eq(heirs[0]["kind"], "child")


func _add(kind: String, alive := true) -> Relationship:
	var c := LifeCharacter.new()
	c.id = state.take_person_id()
	c.first_name = kind.capitalize()
	c.last_name = str(c.id)
	c.alive = alive
	return state.add_relation(Relationship.create(c, kind, 50, 0))


func _amounts(heirs: Array[Dictionary]) -> Dictionary:
	var out := {}
	for h in heirs:
		out[h["name"]] = h["amount"]
	return out
