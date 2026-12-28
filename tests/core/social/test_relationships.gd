extends GutTest
## RelationshipSystem, Family and Relationship.

var people: People
var state: GameState
var system: RelationshipSystem


func before_each() -> void:
	people = People.new()
	people.load_names("res://data/names.json")
	state = GameState.new_life(3, 2000)
	state.player.first_name = "Kai"
	state.player.last_name = "Ferris"
	system = RelationshipSystem.new(people)


func test_brothers_never_share_a_first_name() -> void:
	var mate := _add("spouse", 30)
	state.player.age = 30
	state.player.money = 1000000
	for i in 12:
		Family.add_child(state, people, mate.person)
	Family.adopt(state, people)
	var names := Family.names_of(state, "child")
	assert_eq(names.size(), 13)
	for first in names:
		assert_eq(names.count(first), 1, first)
	assert_has(Family.names_of(state, "sibling"), "Kai", "nor mine")
	var region := Countries.region(state, state.country)
	var pool: Array = people.first_names["male"]
	assert_eq(people.free_first_name(pool[-1], "male", region, [String(pool[-1])]), pool[0])
	var all: Array[String] = []
	all.assign(pool)
	assert_eq(people.free_first_name(pool[3], "male", region, all), pool[3], "a very big family")


func test_relationship_round_trip() -> void:
	var r := _add("friend", 20, 42)
	r.interactions_this_year = 2
	r.remember(19, "chat", "Chat", 3)
	r.remember(20, "insult", "Insult", -8)
	var back := Relationship.from_dict(
			JSON.parse_string(JSON.stringify(r.to_dict(), "", true, true)))
	assert_eq(back.to_dict(), r.to_dict())


func test_history_keeps_newest_five() -> void:
	var r := _add("friend", 20)
	for i in 7:
		r.remember(10 + i, "chat", "Chat", i)
	assert_eq(r.history.size(), Relationship.HISTORY_SIZE)
	assert_eq(int(r.history[0]["age"]), 16, "newest first")
	assert_eq(int(r.history[-1]["age"]), 12, "oldest kept")
	assert_eq(r.last_interaction(), "chat")


func test_old_save_dead_relation_has_unknown_death() -> void:
	var r := _add("grandfather", 80)
	r.person.alive = false
	var d := r.to_dict()
	d.erase("died_at")
	d.erase("history")
	var back := Relationship.from_dict(d)
	assert_eq(back.died_at, Relationship.UNKNOWN_DEATH)
	assert_true(back.history.is_empty())
	state.relations.append(back)
	state.stamp_deaths()
	assert_eq(back.died_at, Relationship.UNKNOWN_DEATH, "not stamped with today's age")


func test_stamp_deaths_records_player_age() -> void:
	state.player.age = 31
	var r := _add("grandmother", 84)
	assert_eq(r.died_at, Relationship.NOT_DEAD)
	r.person.alive = false
	state.stamp_deaths()
	assert_eq(r.died_at, 31)
	state.player.age = 32
	state.stamp_deaths()
	assert_eq(r.died_at, 31, "stamped once")


func test_past_events_are_capped_and_saved() -> void:
	var state := GameState.new()
	for i in GameState.PAST_EVENTS_SIZE + 3:
		state.remember_event({"age": i, "text": "E%d" % i, "name": "", "relation": "", "choice": "A",
				"outcome": "B", "tag": "Failed", "good": false,
				"chips": [{"kind": "negative", "text": "Happy −2"}] as Array[Dictionary]})
	assert_eq(state.past_events.size(), GameState.PAST_EVENTS_SIZE)
	assert_eq(state.past_events[0]["text"], "E3", "the oldest go first")
	var back := GameState.from_dict(JSON.parse_string(JSON.stringify(state.to_dict())))
	assert_eq(back.past_events, state.past_events)
	var old := state.to_dict()
	old.erase("past_events")
	assert_true(GameState.from_dict(old).past_events.is_empty())


func test_recent_people_newest_first_unique_and_capped() -> void:
	var a := _add("friend", 20)
	var b := _add("friend", 21)
	var c := _add("friend", 22)
	var d := _add("friend", 23)
	for r: Relationship in [a, b, a, c, d]:
		state.remember_interaction(r, "chat", "Chat", 1)
	assert_eq(state.recent_relations(), [d, c, a] as Array[Relationship])
	d.person.alive = false
	assert_eq(state.recent_relations(), [c, a] as Array[Relationship], "living only")
	var back := GameState.from_dict(JSON.parse_string(JSON.stringify(state.to_dict())))
	assert_eq(back.recent_people, state.recent_people)


func test_titles() -> void:
	assert_eq(_add("mother", 40).title(), "Mom")
	assert_eq(_add("spouse", 30, 50, "male").title(), "Husband")
	assert_eq(_add("sibling", 10, 50, "female").title(), "Sister")


func test_people_make_grows_to_age() -> void:
	var adult := people.make(state, "male", 30)
	var baby := people.make(state, "male", 0)
	assert_eq(adult.age, 30)
	assert_gt(adult.get_attr("fitness") + adult.get_attr("logic"),
			baby.get_attr("fitness") + baby.get_attr("logic"))
	assert_ne(adult.id, baby.id)


func test_yearly_aging_decay_and_reset() -> void:
	var friend := _add("friend", 20, 50)
	friend.interactions_this_year = 3
	system.on_year(state)
	assert_eq(friend.person.age, 21)
	assert_eq(friend.closeness, 50 - RelationshipSystem.DECAY["friend"])
	assert_eq(friend.interactions_this_year, 0)


func test_faded_friend_is_dropped() -> void:
	var friend := _add("friend", 20, 1)
	system.on_year(state)
	assert_false(friend in state.relations)
	assert_string_contains(state.life_log[-1]["text"], "drifted apart")


func test_npc_death_is_logged() -> void:
	var gp := _add("grandmother", 99, 80)
	gp.person.set_stat("health", 0)
	system.on_year(state)
	assert_false(gp.is_alive())
	assert_string_contains(state.life_log[-1]["text"], "My grandma")


func test_younger_siblings_can_be_born() -> void:
	_add("mother", 25)
	_add("father", 27, 50, "male")
	for i in 40:
		system.on_year(state)
		state.player.age = mini(state.player.age + 1, 10)
	var sibs := state.living(["sibling"])
	assert_between(sibs.size(), 1, RelationshipSystem.MAX_SIBLINGS)


func test_affair_discovery_can_end_marriage() -> void:
	state.player.money = 1000
	state.rng = LifeRng.new(1)
	var spouse := _add("spouse", 30, 30, "male")
	_add("affair", 28, 50)
	for i in 50:
		if spouse.kind != "spouse":
			break
		system.on_year(state)
	assert_eq(spouse.kind, "ex")
	assert_lte(state.player.money, 500)


func test_divorce_splits_money() -> void:
	state.player.money = 1001
	var spouse := _add("spouse", 30)
	Family.divorce(state, spouse)
	assert_eq(spouse.kind, "ex")
	assert_eq(state.player.money, 501)


func test_divorce_with_debt_keeps_debt() -> void:
	state.player.money = -400
	Family.divorce(state, _add("spouse", 30))
	assert_eq(state.player.money, -400)


func test_baby_chance() -> void:
	state.player.gender = "male"
	state.player.age = 30
	assert_almost_eq(Family.baby_chance(state, _add("spouse", 28)), 0.5, 0.001)
	assert_almost_eq(Family.baby_chance(state, _add("spouse", 50)), 0.0, 0.001)
	assert_eq(Family.baby_chance(state, _add("spouse", 28, 50, "male")), 0.0, "needs adoption")
	state.player.age = 15
	assert_eq(Family.baby_chance(state, _add("partner", 15)), 0.0, "too young")


func test_try_for_baby_eventually_has_child() -> void:
	state.player.gender = "male"
	state.player.age = 25
	var spouse := _add("spouse", 25)
	for i in 30:
		Family.try_for_baby(state, people, spouse)
	var kids := state.living(["child"])
	assert_gt(kids.size(), 0)
	assert_eq(kids[0].person.age, 0)
	assert_eq(kids[0].person.last_name, state.player.last_name)


func test_adopt_costs_money() -> void:
	state.player.age = 30
	state.player.money = Family.ADOPTION_COST
	assert_true(Family.can_adopt(state))
	Family.adopt(state, people)
	assert_eq(state.player.money, 0)
	assert_eq(state.living(["child"]).size(), 1)
	assert_false(Family.can_adopt(state))


func _add(kind: String, age: int, closeness := 50, gender := "female") -> Relationship:
	var c := people.make(state, gender, age)
	return state.add_relation(Relationship.create(c, kind, closeness, state.player.age))
