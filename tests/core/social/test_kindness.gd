extends GutTest
## What I do for somebody changes their own stats, a little each year (Kindness).

var people: People
var interactions: Interactions
var state: GameState
var system: RelationshipSystem


func before_each() -> void:
	people = People.new()
	people.load_names("res://data/names.json")
	interactions = Interactions.new()
	interactions.load_file("res://data/interactions.json")
	state = GameState.new_life(9, 2000)
	state.player.age = 20
	state.player.money = 100000
	system = RelationshipSystem.new(people)


func test_kind_things_make_them_happier_once_a_year_each() -> void:
	var friend := _add("friend")
	assert_false(_do(friend, "chat")["used_up"])
	assert_eq(_happiness(friend), 51)
	assert_true(_do(friend, "chat")["used_up"])
	assert_eq(_happiness(friend), 51, "a second chat doesn't count")
	assert_false(_do(friend, "spend_time")["used_up"], "something else still does")
	assert_eq(_happiness(friend), 53)
	system.on_year(state)
	friend.person.set_stat("happiness", 50)
	_do(friend, "chat")
	assert_eq(_happiness(friend), 51, "a new year")


func test_gifts_of_any_size_count_as_one() -> void:
	var friend := _add("friend")
	_do(friend, "gift_lavish")
	assert_eq(_happiness(friend), 52)
	for id: String in ["gift_cheap", "gift", "gift_lavish"]:
		assert_true(_do(friend, id)["used_up"])
	assert_eq(_happiness(friend), 52)


func test_a_gift_they_love_counts_more() -> void:
	state.gift_data = Gifts.new()
	state.gift_data.load_file("res://data/gifts.json")
	var friend := _add("friend")
	state.gift_data.ensure_like(state, friend)
	friend.likes_known = true
	_do(friend, "gift_cheap")
	assert_eq(_happiness(friend), 55)


func test_never_more_than_eight_a_year() -> void:
	var wife := _add("spouse")
	assert_true(Kindness.apply(wife, "date", {"happiness": 3}))
	for id: String in ["spend_time", "gift", "chat"]:
		assert_false(_do(wife, id)["used_up"])
	assert_eq(_happiness(wife), 58)
	assert_true(Kindness.is_used_up(wife, "compliment", {"happiness": 1}))
	assert_eq(wife.happiness_from_me, Kindness.MOST_A_YEAR)
	assert_false(Kindness.apply(wife, "compliment", {"happiness": 1}))
	assert_eq(_happiness(wife), 58)


func test_unkind_things_always_count() -> void:
	var friend := _add("friend")
	for i in 3:
		assert_false(_do(friend, "insult")["used_up"])
	assert_eq(_happiness(friend), 35)
	_do(friend, "argue")
	assert_eq(_happiness(friend), 32)
	var girlfriend := _add("partner")
	_do(girlfriend, "break_up")
	assert_eq(_happiness(girlfriend), 40)
	var wife := _add("spouse")
	_do(wife, "divorce")
	assert_eq(_happiness(wife), 35)


func test_studying_together_makes_them_smarter_and_nothing_else_changes() -> void:
	state.player.age = 10
	state.education.stage = "primary"
	var classmate := _add("classmate")
	_do(classmate, "study_together")
	_do(classmate, "study_together")
	assert_eq(classmate.person.get_stat("smarts"), 51)
	_do(classmate, "chat")
	assert_eq(classmate.person.get_stat("health"), 50)
	assert_eq(classmate.person.get_stat("looks"), 50)


func test_every_year_they_go_back_towards_their_normal() -> void:
	var friend := _add("friend")
	_do(friend, "insult")
	_do(friend, "insult")
	var last := _happiness(friend)
	for i in 12:
		Kindness.on_year(friend)
		assert_between(_happiness(friend), last, 50)
		last = _happiness(friend)
	assert_eq(last, 50, "and stop there")
	Kindness.apply(friend, "x", {"happiness": 8})
	Kindness.on_year(friend)
	assert_eq(_happiness(friend), 55)


func test_a_lifetime_of_kindness_has_a_limit() -> void:
	var friend := _add("friend")
	for year in 60:
		Kindness.on_year(friend)
		Kindness.apply(friend, "x", {"happiness": 8})
	assert_between(_happiness(friend), 58, 75)


func test_happy_people_forget_me_more_slowly() -> void:
	var glad := _add("friend")
	glad.person.set_stat("happiness", Kindness.HAPPY)
	var other := _add("friend")
	system.on_year(state)
	assert_eq(glad.closeness, 60 - 2)
	assert_eq(other.closeness, 60 - 3)
	assert_eq(Kindness.decay(glad, 0), 0, "never closer by itself")


func test_an_unhappy_partner_leaves_sooner() -> void:
	for sad: bool in [true, false]:
		state.relations.clear()
		for i in 60:
			var r := _add("partner")
			r.closeness = 30
			r.person.set_stat("happiness", 20 if sad else 60)
		system._maybe_partner_leaves(state)
		if sad:
			assert_gt(state.living(["ex"]).size(), 0)
		else:
			assert_eq(state.living(["ex"]).size(), 0)


func test_it_survives_a_save_and_old_saves_load() -> void:
	var friend := _add("friend")
	_do(friend, "chat")
	var saved: Dictionary = JSON.parse_string(JSON.stringify(friend.to_dict(), "", true, true))
	var back := Relationship.from_dict(saved)
	assert_eq(back.to_dict(), friend.to_dict())
	assert_true(Kindness.is_used_up(back, "chat", {"happiness": 1}))
	for key: String in ["usual_happiness", "kind_acts", "happiness_from_me"]:
		saved.erase(key)
	back = Relationship.from_dict(saved)
	assert_eq(back.usual_happiness, Relationship.NOT_CHANGED)
	Kindness.on_year(back)
	assert_eq(_happiness(back), 51, "how they are is their normal")
	Kindness.apply(back, "chat", {"happiness": 1})
	assert_eq(back.usual_happiness, 51)


func _add(kind: String) -> Relationship:
	var c := people.make(state, "female", 20, "Test")
	for stat in LifeConst.BASIC_STATS:
		c.set_stat(stat, 50)
	return state.add_relation(Relationship.create(c, kind, 60, 0))


func _do(r: Relationship, id: String) -> Dictionary:
	return interactions.perform(state, people, r, id)


func _happiness(r: Relationship) -> int:
	return r.person.get_stat("happiness")
