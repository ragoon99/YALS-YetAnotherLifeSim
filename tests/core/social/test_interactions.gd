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


func test_repeating_pays_less_in_happiness_xp_and_grades() -> void:
	var friend := _add("friend", 20, 10)
	state.player.set_stat("happiness", 40)
	var gains: Array[int] = []
	for i in 4:
		var before := state.player.get_stat("happiness")
		interactions.perform(state, people, friend, "spend_time")
		gains.append(state.player.get_stat("happiness") - before)
	assert_eq(gains, [3, 2, 1, 0] as Array[int])
	var classmate := _add("classmate", 20, 10)
	state.education.stage = "secondary"
	state.education.grades = 50
	interactions.perform(state, people, classmate, "study_together")
	assert_eq(state.education.grades, 52)
	interactions.perform(state, people, classmate, "study_together")
	assert_eq(state.education.grades, 53)
	classmate.interactions_this_year = 9
	interactions.perform(state, people, classmate, "study_together")
	assert_eq(state.education.grades, 53)


func test_repeating_costs_as_much_every_time() -> void:
	var friend := _add("friend", 20, 80)
	state.player.set_stat("happiness", 40)
	for i in 3:
		interactions.perform(state, people, friend, "argue")
	assert_eq(state.player.get_stat("happiness"), 34)


func test_asking_for_money_once_a_year_each() -> void:
	for closeness: int in [100, 0]:  # they nearly always say yes, or no
		var mom := _add("mother", 45, closeness)
		var dad := _add("father", 45, closeness)
		interactions.perform(state, people, mom, "ask_money")
		assert_does_not_have(_ids(mom), "ask_money")
		assert_has(_ids(dad), "ask_money", "dad wasn't asked yet")
		for i in Relationship.HISTORY_SIZE + 1:  # pushes it out of the history
			interactions.perform(state, people, mom, "spend_time")
		assert_does_not_have(_ids(mom), "ask_money")
		assert_eq(Relationship.from_dict(mom.to_dict()).money_asked_age, state.player.age)
		state.player.age += 1
		assert_has(_ids(mom), "ask_money", "a new year")


func test_used_up_actions_only_show_when_wanted() -> void:
	var mom := _add("mother", 45)
	var before := interactions.available(state, mom, true)
	interactions.perform(state, people, mom, "ask_money")
	var after := interactions.available(state, mom, true)
	assert_eq(after.size(), before.size(), "it keeps its place")
	for i in after.size():
		assert_eq(after[i]["id"], before[i]["id"])
		assert_eq(after[i].get("used", false), after[i]["id"] == "ask_money")


func test_asking_for_money_always_costs_its_full_closeness() -> void:
	var mom := _add("mother", 45, 60)
	for i in 4:
		interactions.perform(state, people, mom, "spend_time")
	var before := mom.closeness
	var result := interactions.perform(state, people, mom, "ask_money")
	assert_eq(mom.closeness - before, -2 if result["success"] else -3)


func test_money_they_give_grows_with_my_age() -> void:
	for ages: Array in [[6, 5, 20], [12, 5, 20], [13, 20, 100], [17, 20, 100], [18, 20, 300]]:
		var seen: Array[int] = []
		for i in 60:
			state.player.age = ages[0]
			var mom := _add("mother", 45, 100)
			var before := state.player.money
			if interactions.perform(state, people, mom, "ask_money")["success"]:
				seen.append(state.player.money - before)
		assert_between(seen.min(), int(ages[1]), int(ages[2]), "at %d" % ages[0])
		assert_between(seen.max(), int(ages[1]), int(ages[2]), "at %d" % ages[0])
		assert_gt(seen.max(), int(ages[2]) / 2, "at %d" % ages[0])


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
	state.player.age = 3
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


func test_from_prison_i_can_only_call_write_and_be_visited() -> void:
	state.player.age = 40
	state.player.money = 100000
	state.legal.imprison(5)
	var family := ["spend_time", "chat", "compliment", "argue", "insult"]
	assert_eq(_ids(_add("friend", 40)), family)
	assert_eq(_ids(_add("sibling", 30)), family)
	assert_eq(_ids(_add("child", 12)), family)
	assert_eq(_ids(_add("ex", 40)), family)
	assert_eq(_ids(_add("mother", 70)), ["spend_time", "chat", "compliment", "ask_money", "argue",
			"insult"])
	assert_eq(_ids(_add("partner", 40)), family + ["break_up"])
	assert_eq(_ids(_add("spouse", 40)), family + ["divorce"])
	for kind: String in School.SCHOOL_KINDS + Crew.KINDS:
		assert_eq(_ids(_add(kind, 40)), [] as Array[String], kind)


func test_a_chat_from_prison_is_a_call_everywhere() -> void:
	var friend := _add("friend", 20)
	state.legal.imprison(5)
	var chat: Dictionary = interactions.available(state, friend).filter(
			func(a: Dictionary) -> bool: return a["id"] == "chat")[0]
	assert_eq(chat["label"], "Call")
	var result := interactions.perform(state, people, friend, "chat")
	assert_string_contains(result["text"], "ten minutes")
	assert_eq(friend.history[-1]["label"], "Call")
	assert_eq(friend.closeness, 54, "it brings us as close as a chat")
	state.legal.release()
	assert_has(_ids(friend), "prank", "and outside everything is back")


func _add(kind: String, age: int, closeness := 50) -> Relationship:
	var c := people.make(state, "female", age)
	return state.add_relation(Relationship.create(c, kind, closeness, state.player.age))


func _ids(r: Relationship) -> Array[String]:
	var ids: Array[String] = []
	for a in interactions.available(state, r):
		ids.append(a["id"])
	return ids
