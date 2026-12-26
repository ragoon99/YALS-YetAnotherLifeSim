extends GutTest
## Gifts: player gift tiers, birthday gifts by closeness and reciprocity, inheritances.

var people: People
var interactions: Interactions
var gifts: Gifts
var state: GameState


func before_each() -> void:
	people = People.new()
	people.load_names("res://data/names.json")
	interactions = Interactions.new()
	interactions.load_file("res://data/interactions.json")
	gifts = Gifts.new()
	gifts.load_file("res://data/gifts.json")
	state = GameState.new_life(11, 2000)
	state.player.age = 20
	state.gift_data = gifts


func test_gift_items_follow_the_year() -> void:
	state.year = 1960
	var seen := {}
	for i in 200:
		seen[gifts.item(state, "gadgets", Gifts.Tier.GENEROUS)] = true
	assert_false(seen.has("a brand-new laptop"), "no laptops in 1960")
	assert_true(seen.has("a camera with more buttons than I'll ever use"))
	state.year = 2020
	for i in 200:
		seen[gifts.item(state, "gadgets", Gifts.Tier.GENEROUS)] = true
	assert_true(seen.has("a brand-new laptop"))


func test_gift_data_needs_a_timeless_item_per_tier() -> void:
	assert_eq(Gifts.validate(DataLoader.load_dict("res://data/gifts.json")), [] as Array[String])
	var problems := Gifts.validate({"likes": [{"id": "x",
		"cheap": [{"text": "a phone", "from_year": 2000}], "thoughtful": ["a pen"],
		"generous": [{"text": "a car"}, "a boat"]}]})
	assert_eq(problems.size(), 2, str(problems))


func test_catalog_loads() -> void:
	assert_true(gifts.is_ready())
	for like in gifts.likes:
		for key in Gifts.TIER_KEYS:
			var items: Array = like.get(key, [])
			assert_false(items.is_empty(), "%s has %s items" % [like["id"], key])


func test_gift_tiers_by_age_and_money() -> void:
	var friend := _add("friend", 20)
	state.player.money = 1000
	assert_has(_ids(friend), "gift_cheap")
	assert_has(_ids(friend), "gift")
	assert_has(_ids(friend), "gift_lavish")
	state.player.age = 7
	assert_has(_ids(friend), "gift_cheap")
	assert_does_not_have(_ids(friend), "gift")
	assert_does_not_have(_ids(friend), "gift_lavish")


func test_giving_costs_money_and_marks_reciprocity() -> void:
	var friend := _add("friend", 20, 40)
	state.player.money = 1000
	interactions.perform(state, people, friend, "gift_lavish")
	assert_eq(state.player.money, 700)
	assert_gt(friend.closeness, 40)
	assert_eq(friend.player_gift_age, 20)
	assert_false(friend.likes.is_empty(), "gets a like")


func test_known_like_always_fits() -> void:
	var friend := _add("friend", 20, 30)
	gifts.ensure_like(state, friend)
	friend.likes_known = true
	gifts.give(state, friend, Gifts.Tier.THOUGHTFUL, 1.0)
	var expected := 30 + roundi(Gifts.GIVE_CLOSENESS[Gifts.Tier.THOUGHTFUL] * Gifts.FIT_MULTIPLIER)
	assert_eq(friend.closeness, expected)


func test_fitting_gift_reveals_like() -> void:
	var revealed := 0
	for i in 40:
		var friend := _add("friend", 20, 30)
		gifts.give(state, friend, Gifts.Tier.THOUGHTFUL, 1.0)
		if friend.likes_known:
			revealed += 1
			assert_gt(friend.closeness, 30 + Gifts.GIVE_CLOSENESS[Gifts.Tier.THOUGHTFUL])
	assert_between(revealed, 1, 39, "some gifts fit, some don't")


func test_give_chance_follows_closeness_and_reciprocity() -> void:
	var cold := _add("friend", 20, 5)
	var warm := _add("friend", 20, 80)
	assert_eq(gifts.give_chance(state, cold), 0.0)
	assert_almost_eq(gifts.give_chance(state, warm), float(gifts.givers["friend"]), 0.001)
	warm.player_gift_age = 19
	assert_gt(gifts.give_chance(state, warm), float(gifts.givers["friend"]))
	var ex := _add("ex", 20, 90)
	assert_eq(gifts.give_chance(state, ex), 0.0, "exes don't give gifts")
	var baby := _add("sibling", 1, 90)
	assert_eq(gifts.give_chance(state, baby), 0.0, "babies don't give gifts")


func test_close_people_give_better_gifts_than_distant_ones() -> void:
	var close_score := 0
	var distant_score := 0
	var snubs := 0
	for i in 200:
		state.relations.clear()
		_add("mother", 50, 95)
		_add("father", 50, 35)
		for g in gifts.birthday(state):
			var r: Relationship = g["relation"]
			if r.kind == "mother":
				close_score += int(g["tier"])
			else:
				distant_score += int(g["tier"])
	assert_gt(close_score, distant_score)
	state.relations.clear()
	var cold := _add("mother", 50, 20)
	for i in 200:
		cold.closeness = 20
		for g in gifts.birthday(state):
			if int(g["tier"]) < 0:
				snubs += 1
	assert_gt(snubs, 0, "low closeness gives snubs")


func test_birthday_logs_and_pays() -> void:
	state.player.money = 0
	for i in 8:
		_add("grandmother", 70, 100)
	var log_before := state.life_log.size()
	var received := gifts.birthday(state)
	assert_gt(received.size(), 0)
	var lines := state.life_log.size() - log_before
	assert_between(lines, 1, 2, "all gifts share one line, a snub has its own")


func test_inheritance_weighted_by_closeness() -> void:
	var close := _add("grandmother", 80, 90)
	var cold := _add("grandfather", 80, 10)
	close.person.alive = false
	cold.person.alive = false
	state.player.money = 0
	var total := gifts.settle_estates(state)
	assert_gt(total, 0)
	assert_eq(state.player.money, total)
	assert_true(close.estate_settled)
	assert_true(cold.estate_settled)
	assert_eq(gifts.settle_estates(state), 0, "paid once")
	assert_eq(Gifts.estate_weight(cold), 0.0, "cut out of the will")


func test_old_dead_relations_load_as_settled() -> void:
	var r := _add("mother", 60, 90)
	r.person.alive = false
	var d := r.to_dict()
	d.erase("estate_settled")
	assert_true(Relationship.from_dict(d).estate_settled)
	var loaded := Relationship.from_dict(_add("friend", 20).to_dict())
	assert_false(loaded.estate_settled)
	assert_eq(loaded.player_gift_age, Relationship.NEVER)


func test_gift_fields_round_trip() -> void:
	var r := _add("friend", 20)
	r.likes = "books"
	r.likes_known = true
	r.player_gift_age = 18
	r.last_gift = "a bookmark shaped like a cat"
	var back := Relationship.from_dict(r.to_dict())
	assert_eq(back.likes, "books")
	assert_true(back.likes_known)
	assert_eq(back.player_gift_age, 18)
	assert_eq(back.last_gift, "a bookmark shaped like a cat")


func test_system_queues_reaction_events() -> void:
	var system := GiftSystem.new()
	var queued := 0
	for i in 60:
		state.relations.clear()
		state.pending_events.clear()
		_add("mother", 50, 100)
		system.on_year(state)
		queued += state.pending_events.size()
	assert_gt(queued, 0)
	assert_lt(queued, 60, "not every year")


func test_manual_events_never_roll() -> void:
	var engine := EventEngine.new()
	engine.load_dir("res://data/events")
	_add("mother", 50, 100)
	for ev in engine.eligible(state):
		assert_false(ev.get("manual", false), "manual event %s rolled" % ev["id"])
	var ev := engine.get_event("gift_reaction_snub")
	var r := _add("friend", 20, 10)
	r.last_gift = "a candle that was clearly regifted"
	var text := StoryText.format(state, ev["text"], r)
	assert_string_contains(text, "a candle that was clearly regifted")


func _add(kind: String, age: int, closeness := 50) -> Relationship:
	var c := people.make(state, "female", age)
	return state.add_relation(Relationship.create(c, kind, closeness, state.player.age))


func _ids(r: Relationship) -> Array[String]:
	var ids: Array[String] = []
	for a in interactions.available(state, r):
		ids.append(a["id"])
	return ids
