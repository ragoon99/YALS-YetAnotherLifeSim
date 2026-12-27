extends GutTest
## Big moments: what becomes a card, in which order, which answers fit, and what they do.

var data: BigMoments
var state: GameState


func before_each() -> void:
	data = BigMoments.new()
	data.load_file()
	state = GameState.new_life(1, 2000)
	state.moment_data = data
	state.player.age = 30
	state.player.stats["happiness"] = 60
	state.relations.clear()


func test_the_data_is_valid() -> void:
	assert_eq(BigMoments.validate(DataLoader.load_dict(BigMoments.PATH)), [] as Array[String])


func test_only_somebody_close_is_a_big_moment() -> void:
	assert_true(BigMoments.matters(_person("mother", 0)))
	assert_true(BigMoments.matters(_person("friend", 40)))
	assert_false(BigMoments.matters(_person("friend", 39)))
	assert_false(BigMoments.matters(_person("grandfather", 10)))


func test_a_death_stands_out_in_the_log_and_asks_something() -> void:
	var mom := _person("mother", 90)
	var dad := _person("father", 60)
	_dies(mom)
	assert_eq(state.life_log[-1]["kind"], BigMoments.LOG_KIND)
	assert_eq(int(state.life_log[-1]["person"]), mom.person.id)
	var ask: Array = BigMoments.offer(state)["ask"]
	assert_eq(ask.size(), 1)
	var view := data.view(state, ask[0])
	assert_eq(_labels(view), ["Say a few words at the funeral", "Sit with Dad"])
	assert_eq((view["card"]["framed"] as Array).size(), 1)
	assert_string_contains(String(view["choices"][1]["hint"]["text"]), "Dad +8")
	var result := data.resolve(state, ask[0], 1)
	assert_eq(dad.closeness, 68)
	assert_eq(result["bond"], {"who": dad.person.first_name, "change": 8})


func test_two_deaths_share_one_card_and_nobody_sits_with_the_dead() -> void:
	var mom := _person("mother", 90)
	var dad := _person("father", 90)
	_dies(mom)
	_dies(dad)
	var ask: Array = BigMoments.offer(state)["ask"]
	assert_eq(ask.size(), 1)
	var view := data.view(state, ask[0])
	assert_eq((view["card"]["framed"] as Array).size(), 2)
	assert_eq((view["card"]["told"] as Array).size(), 2, "both lines are on the card")
	assert_eq(_labels(view), ["Say a few words at the funeral", "Go for a long walk"])


func test_in_prison_the_answers_are_others() -> void:
	state.legal.imprison(5)
	_person("father", 60)
	_dies(_person("mother", 90))
	var view := data.view(state, BigMoments.offer(state)["ask"][0])
	assert_eq(_labels(view), ["Write a few words from in here", "Call Dad"])


func test_small_children_draw() -> void:
	state.player.age = 4
	_person("mother", 80)
	_dies(_person("grandmother", 70))
	assert_string_starts_with(_labels(data.view(state, BigMoments.offer(state)["ask"][0]))[0],
			"Draw a picture")


func test_at_most_three_and_the_biggest_first() -> void:
	for kind: String in ["promoted", "graduated", "ill", "fired", "burned_out"]:
		BigMoments.tell(state, kind, kind)
	var all := BigMoments.offer(state)
	var ask: Array = all["ask"]
	assert_eq(ask.map(func(p: Dictionary) -> String: return p["id"]),
			["moment_ill", "moment_fired", "moment_burned_out"])
	assert_eq((all["tell"] as Array).size(), 0)
	assert_eq(state.life_log.filter(func(e: Dictionary) -> bool:
		return e.get("kind", "") == BigMoments.LOG_KIND).size(), 5, "all of them are in the log")


func test_good_news_is_one_tap() -> void:
	BigMoments.tell(state, "promoted", "I was promoted.", {"chips": BigMoments.feel(state, 5)})
	var told: Dictionary = BigMoments.offer(state)["tell"][0]
	assert_eq(told["card"]["button"], "Nice.")
	assert_eq((told["card"]["chips"] as Array)[0]["text"], "Happiness +5")


func test_another_chance_only_when_i_am_free() -> void:
	var zuri := _leaves(34)
	var ask: Dictionary = BigMoments.offer(state)["ask"][0]
	assert_eq(_labels(data.view(state, ask))[0], "Ask for another chance")
	var back := 0
	for i in 60:
		zuri.kind = "ex"
		zuri.closeness = 34
		data.resolve(state, ask, 0)
		if zuri.kind == "partner":
			back += 1
			assert_eq(zuri.closeness, 59)
	assert_between(back, 15, 55)
	state.moments.clear()
	_leaves(34)
	_person("partner", 80)
	assert_false("Ask for another chance" in _labels(data.view(state, BigMoments.offer(state)["ask"][0])))


func test_answers_never_hurt() -> void:
	for kind: String in ["died", "left", "dumped", "fired", "burned_out", "ill", "divorced", "gave_up",
			"sentenced", "death_row"]:
		assert_gt(data.answers_of(kind).size(), 1, kind)
	assert_eq(data.answers_of("laid_off"), data.answers_of("fired"))


func test_a_card_survives_a_save() -> void:
	_person("father", 60)
	_dies(_person("mother", 90))
	state.pending_events.assign(BigMoments.offer(state)["ask"])
	var before := data.view(state, state.pending_events[0])
	var text := JSON.stringify(state.to_dict())
	var loaded := GameState.from_dict(JSON.parse_string(text))
	loaded.moment_data = data
	var after := data.view(loaded, loaded.pending_events[0])
	assert_eq(_labels(after), _labels(before))
	assert_eq(after["text"], before["text"])
	assert_eq((after["card"]["framed"] as Array).size(), 1)
	assert_false(data.resolve(loaded, loaded.pending_events[0], 1).is_empty())


func test_without_the_data_it_is_just_a_line() -> void:
	state.moment_data = null
	BigMoments.tell(state, "fired", "I got fired.")
	assert_eq(state.life_log[-1]["text"], "I got fired.")
	assert_eq((BigMoments.offer(state)["ask"] as Array).size(), 0)


func _person(kind: String, closeness: int) -> Relationship:
	var c := LifeCharacter.new()
	c.id = state.take_person_id()
	c.first_name = "Name%d" % c.id
	c.age = 60
	return state.add_relation(Relationship.create(c, kind, closeness, 0))


func _dies(r: Relationship) -> void:
	r.person.alive = false
	BigMoments.tell(state, BigMoments.DIED, "%s died." % r.person.first_name, {"person": r.person.id,
			"was": r.kind, "name": r.person.first_name, "loss": 15})


func _leaves(closeness: int) -> Relationship:
	var r := _person("partner", closeness)
	r.kind = "ex"
	BigMoments.tell(state, "left", "Zuri broke up with me.", {"person": r.person.id,
			"was": "partner", "name": "Zuri"})
	return r


func _labels(view: Dictionary) -> Array:
	return (view["choices"] as Array).map(func(c: Dictionary) -> String: return c["label"])
