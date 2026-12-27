extends GutTest
## What I can post, what comes of it, what people write under it, and the one more thing a year.

var social: Social
var state: GameState


func before_all() -> void:
	social = Social.new()
	social.load_file("res://data/platforms.json")


func before_each() -> void:
	state = GameState.new_life(1, 2020)
	state.social_data = social
	state.player.age = 25
	state.relations.clear()
	state.fame.platforms.append("glimpse")


func test_ideas_from_my_year_are_true() -> void:
	assert_eq(social.ideas_for(state, "glimpse")["mine"], [])
	var mom := _person("mother", 70, 60)
	_person("friend", 20, 30)
	state.cars.append(Car.new())
	Social.note(state, "laid_off", 0)
	assert_eq(_ids("mine"), ["my_car", "my_box", "my_parent"], "the news first")
	assert_eq(social.ideas_for(state, "glimpse")["mine"][2]["person"], mom.person.id)
	state.cars[0].years_owned = 1
	state.fame.happened.clear()
	assert_eq(_ids("mine"), ["my_parent"])


func test_four_ideas_besides_and_the_topic_first() -> void:
	for year in range(2020, 2030):
		state.year = year
		var any: Array = social.ideas_for(state, "glimpse")["any"]
		assert_eq(any.size(), Social.ANY_YEAR)
		assert_true(any[0]["trending"])
		assert_eq(any.filter(func(i: Dictionary) -> bool: return i["trending"]).size(), 1)
		var topic := social.trend(state)
		state.year += 1
		assert_ne(social.trend(state), topic, "never twice in a row")


func test_a_topic_has_better_odds() -> void:
	var idea := social.get_idea("g_soup")
	assert_eq(social.odds(state, idea, true), social.odds(state, idea, false) + Social.TREND_ODDS)


func test_nothing_about_attraction_before_18() -> void:
	_person("partner", 80, 17)
	Social.note(state, "left", 0)
	state.player.age = 17
	assert_eq(_ids("mine"), [])
	state.player.age = 18
	assert_eq(_ids("mine"), ["my_couch", "my_love"])


func test_a_post_after_a_break_up_is_about_me() -> void:
	var ex := _person("ex", 30, 25)
	Social.note(state, "left", ex.person.id)
	assert_eq(social.ideas_for(state, "glimpse")["mine"][0]["person"], 0)
	social.do_option(state, "social:post:glimpse:my_couch")
	assert_eq(ex.closeness, 30)
	assert_eq(state.fame.last_post["person"], 0, "their face isn't in it")
	ex.kind = "partner"
	assert_does_not_have(_ids("mine"), "my_couch", "we're back together")


func test_joining_and_leaving_cheer_me_up_once_a_year() -> void:
	state.player.stats["happiness"] = 40
	for i in 5:
		social.do_option(state, "social:delete")
		social.do_option(state, "social:join:glimpse")
	assert_eq(state.player.get_stat("happiness"), 46)
	assert_eq(state.fame.platforms, ["glimpse"] as Array[String])


func test_a_post_about_somebody_changes_how_close_we_are() -> void:
	var mom := _person("mother", 70, 60)
	var changes := {}
	for i in 80:
		mom.closeness = 70
		state.fame.used_this_year.clear()
		assert_ne(social.do_option(state, "social:post:glimpse:my_parent"), "")
		var post := state.fame.last_post
		changes[mom.closeness - 70] = post["good"]
		assert_eq((post["comments"] as Array)[0]["person"], mom.person.id, "Mom answers")
	assert_eq(changes, {Social.POST_CLOSENESS: true, -Social.POST_CLOSENESS: false})


func test_comments_are_three_different_people() -> void:
	for id: String in ["glimpse", "clipclop", "yapper", "linkedout"]:
		if id not in state.fame.platforms:
			state.fame.platforms.append(id)
	for i in 60:
		state.year = 2020 + i
		state.fame.used_this_year.clear()
		for id in state.fame.platforms:
			social.do_option(state, "social:post:%s:any" % id)
			var post := state.fame.last_post
			var names := (post["comments"] as Array).map(func(c: Dictionary) -> String: return c["by"])
			assert_eq(names.size(), Social.COMMENTS)
			assert_true(names[0] != names[1] and names[1] != names[2] and names[0] != names[2])
			assert_gte(int(post["count"]), Social.COMMENTS)
			assert_false("{" in String(post["text"]))


func test_a_post_that_is_not_offered_does_nothing() -> void:
	assert_eq(social.do_option(state, "social:post:glimpse:my_baby"), "")
	assert_eq(state.fame.used_this_year, [] as Array[String])


func test_one_more_thing_a_year() -> void:
	var hana := _person("friend", 50, 25)
	assert_eq(social.extra_options(state).size(), 4)
	assert_ne(social.do_option(state, "social:do:friend"), "")
	assert_eq(hana.closeness, 50 + Social.TOGETHER_CLOSENESS)
	assert_true(social.extra_options(state).all(func(o: Dictionary) -> bool: return o["off"]))
	assert_eq(social.do_option(state, "social:do:reply"), "", "only one of them")
	state.fame.used_this_year.clear()
	var before := state.fame.followers
	social.do_option(state, "social:do:reply")
	assert_gt(state.fame.followers, before)


func test_nobody_to_make_one_with() -> void:
	var with: Dictionary = social.extra_options(state)[1]
	assert_true(with["off"])
	assert_eq(social.do_option(state, "social:do:friend"), "")
	state.fame.platforms.clear()
	assert_eq(social.extra_options(state), [] as Array[Dictionary])


func test_tidy_posts_last_some_years() -> void:
	social.do_option(state, "social:do:old")
	assert_true(Conditions.evaluate("tidied_posts()", state))
	state.player.age += Social.TIDY_YEARS
	assert_false(Conditions.evaluate("tidied_posts()", state))


func test_handles() -> void:
	state.player.first_name = "Mary-Ann O'"
	state.player.last_name = "Ochieng"
	assert_eq(Social.handle(state), "maryanno.o")


func _person(kind: String, closeness: int, age: int) -> Relationship:
	var c := LifeCharacter.new()
	c.id = state.take_person_id()
	c.first_name = "Name%d" % c.id
	c.age = age
	return state.add_relation(Relationship.create(c, kind, closeness, 0))


func _ids(part: String) -> Array:
	return (social.ideas_for(state, "glimpse")[part] as Array).map(
			func(i: Dictionary) -> String: return String(i["id"]).get_slice(":", 3))
