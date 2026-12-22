extends GutTest
## Interactions and Activities.

var people: People
var interactions: Interactions
var state: GameState


func before_each() -> void:
	people = People.new()
	people.load_names("res://data/names.json")
	interactions = Interactions.new()
	interactions.load_file("res://data/interactions.json")
	state = GameState.new_life(9, 2000)
	state.player.age = 20


func test_available_filters_by_kind_age_and_money() -> void:
	var mom := _add("mother", 45)
	var friend := _add("friend", 20)
	var baby := _add("sibling", 0)
	assert_has(_ids(mom), "ask_money")
	assert_does_not_have(_ids(friend), "ask_money")
	assert_has(_ids(friend), "prank")
	assert_does_not_have(_ids(baby), "insult", "can't insult a baby")
	assert_has(_ids(baby), "spend_time")
	state.player.money = 0
	assert_does_not_have(_ids(friend), "gift")
	state.player.money = 50
	assert_has(_ids(friend), "gift")


func test_romantic_actions_by_kind() -> void:
	var partner := _add("partner", 22)
	var spouse := _add("spouse", 22)
	assert_has(_ids(partner), "propose")
	assert_does_not_have(_ids(partner), "divorce")
	assert_has(_ids(spouse), "divorce")
	assert_does_not_have(_ids(spouse), "propose")


func test_dead_people_have_no_actions() -> void:
	var gp := _add("grandmother", 80)
	gp.person.alive = false
	assert_eq(interactions.available(state, gp), [] as Array[Dictionary])


func test_diminishing_returns() -> void:
	var friend := _add("friend", 20, 10)
	var gains: Array[int] = []
	for i in 4:
		var before := friend.closeness
		interactions.perform(state, people, friend, "spend_time")
		gains.append(friend.closeness - before)
	assert_eq(gains, [8, 4, 2, 1] as Array[int])


func test_propose_success_makes_spouse() -> void:
	state.player.money = 10000
	var partner := _add("partner", 22, 100)
	var married := false
	for i in 10:
		if partner.kind == "partner":
			interactions.perform(state, people, partner, "propose")
		married = married or partner.kind == "spouse"
	assert_true(married)


func test_activities_available_by_age() -> void:
	state.player.age = 4
	assert_eq(Activities.available(state).size(), 0)
	state.player.age = 17
	var ids := Activities.available(state).map(func(a: Dictionary) -> String: return a["id"])
	assert_eq(ids, ["meet", "date"])


func test_date_while_committed_creates_affair() -> void:
	state.player.set_stat("looks", 100)
	state.player.set_attr("charisma", 100)
	_add("spouse", 20)
	for i in 10:
		Activities.do_option(state, people, "date_male")
	assert_gt(state.living(["affair"]).size(), 0)
	assert_eq(state.living(["partner"]).size(), 0)


func test_meet_people_makes_friends() -> void:
	state.player.set_attr("charisma", 100)
	for i in 10:
		Activities.do_option(state, people, "meet")
	assert_gt(state.living(["friend"]).size(), 5)


func test_free_interactions_allowed_in_debt() -> void:
	state.player.money = -500
	var friend := _add("friend", 20)
	assert_has(_ids(friend), "spend_time")
	assert_does_not_have(_ids(friend), "gift")


func test_perform_remembers_the_interaction() -> void:
	var friend := _add("friend", 20, 50)
	interactions.perform(state, people, friend, "spend_time")
	assert_eq(friend.history.size(), 1)
	var entry: Dictionary = friend.history[0]
	assert_eq(entry["id"], "spend_time")
	assert_eq(entry["label"], "Spend time together")
	assert_eq(int(entry["age"]), 20)
	assert_eq(int(entry["delta"]), friend.closeness - 50)
	assert_string_contains(String(entry["text"]), friend.person.first_name, "what happened")
	assert_eq(Relationship.from_dict(friend.to_dict()).history, friend.history)
	assert_eq(state.recent_people, [friend.person.id] as Array[int])


func _add(kind: String, age: int, closeness := 50) -> Relationship:
	var c := people.make(state, "female", age)
	return state.add_relation(Relationship.create(c, kind, closeness, state.player.age))


func _ids(r: Relationship) -> Array[String]:
	var ids: Array[String] = []
	for a in interactions.available(state, r):
		ids.append(a["id"])
	return ids
