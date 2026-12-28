extends GutTest
## Hobbies that go on by themselves, what I work on with them, contests, firsts and what I made.

var hobbies: Hobbies
var state: GameState
var mom: Relationship


func before_all() -> void:
	hobbies = Hobbies.new()
	hobbies.load_file("res://data/hobbies.json")


func before_each() -> void:
	state = GameState.new_life(1, 2000)
	state.hobby_data = hobbies
	state.player.age = 30
	state.player.money = 100000
	var person := LifeCharacter.new()
	person.id = state.take_person_id()
	person.first_name = "Olga"
	person.gender = "female"
	person.age = 58
	mom = state.add_relation(Relationship.create(person, "mother", 60, 0))


func test_two_go_on_by_themselves() -> void:
	for id: String in ["guitar", "chess"]:
		_do("start:" + id)
	assert_eq(state.leisure.on_the_go, ["guitar", "chess"] as Array[String])
	assert_false(hobbies.has_room(state))
	assert_eq(_do("start:cooking"), "", "a third one needs somebody to take a break")
	assert_false(state.leisure.hobbies.has("cooking"))
	_do("start:cooking:chess")
	assert_eq(state.leisure.on_the_go, ["guitar", "cooking"] as Array[String])
	var before := state.leisure.hobbies.duplicate()
	var xp := state.player.get_attr("creativity") * 100.0 + float(state.player.attr_progress.get("creativity", 0.0))
	_birthday()
	assert_gt(float(state.leisure.hobbies["guitar"]), float(before["guitar"]))
	assert_gt(float(state.leisure.hobbies["cooking"]), float(before["cooking"]))
	assert_eq(state.leisure.hobbies["chess"], before["chess"])
	assert_ne(state.player.get_attr("creativity") * 100.0
			+ float(state.player.attr_progress.get("creativity", 0.0)), xp, "attributes still grow")


func test_a_break_costs_nothing_for_two_years() -> void:
	_own("chess", 60.0)
	_do("rest:chess")
	for year in 2:
		_birthday()
	assert_eq(state.leisure.skill("chess"), 60)
	assert_eq(hobbies.view(state, "chess")["sub"], "2 years off")
	_birthday()
	assert_lt(float(state.leisure.hobbies["chess"]), 60.0)
	assert_eq(hobbies.view(state, "chess")["sub"], "3 years off. I'm forgetting openings.")
	_do("resume:chess")
	assert_true(hobbies.goes_on(state, "chess"))


func test_a_song_for_mom() -> void:
	_own("guitar", 40.0)
	_do("work:guitar:song:%d" % mom.person.id)
	assert_eq(hobbies.view(state, "guitar")["sub"], "A song for Mom · done next year")
	var card := _card()
	assert_string_contains(card["text"], "The song for Mom")
	assert_eq((card["choices"] as Array).size(), 3)
	_answer(0)
	assert_gt(float(state.leisure.works["guitar"]["luck"]), 0.0)
	_finish("guitar", Projects.MADE)
	card = _card()
	assert_string_contains(card["text"], "“Mom (Oh Dear)”")
	assert_eq((card["choices"] as Array).size(), 4)
	var closeness := mom.closeness
	_answer(0)
	assert_eq(mom.closeness, closeness + Projects.GIVE_CLOSENESS)
	assert_true(state.leisure.works.is_empty())
	assert_eq(Projects.shelf(state)[0]["name"], "“Mom (Oh Dear)”")
	assert_false(Projects.shelf(state)[0]["mine"], "she has it now")
	assert_eq(state.leisure.times("guitar", "song"), 1)
	assert_true(Projects.choices(state, "guitar").any(
			func(c: Dictionary) -> bool: return c["id"] == "hobby:work:guitar:song"), "there are other people")


func test_who_it_was_for_may_be_gone() -> void:
	_own("guitar", 40.0)
	_do("work:guitar:song:%d" % mom.person.id)
	mom.person.alive = false
	_finish("guitar", Projects.FLOP)
	assert_string_starts_with(_card()["text"], "Mom isn't here to see how this ends.")
	assert_eq((_card()["choices"] as Array).size(), 3, "nobody to play it for")
	_answer(0)
	assert_eq(state.leisure.times("guitar", "show"), 1)


func test_something_long_asks_halfway_and_finishes_once() -> void:
	_own("guitar", 60.0)
	_do("work:guitar:album")
	assert_lt(state.player.money, 100000, "the studio")
	assert_true(state.pending_events.is_empty())
	_birthday()
	assert_true(state.pending_events.is_empty(), "two years to go")
	_birthday()
	assert_eq(state.pending_events[0]["pastime"], "hobby_half:guitar")
	_answer(0)
	var skill := float(state.leisure.hobbies["guitar"])
	_birthday()
	assert_true(String(state.pending_events[0]["pastime"]).get_slice(":", 0)
			in [Projects.MADE, Projects.FLOP])
	assert_gt(float(state.leisure.hobbies["guitar"]) - skill, 1.0, "it taught me more than a year")
	state.pending_events.clear()
	_birthday()
	assert_eq(state.pending_events.size(), 1, "an answer I never gave comes back")
	state.leisure.works["guitar"]["over"] = Projects.MADE
	state.pending_events[0]["pastime"] = Projects.MADE + ":guitar"
	_answer(-1)
	assert_false(Projects.choices(state, "guitar").any(
			func(c: Dictionary) -> bool: return c["id"] == "hobby:work:guitar:album"))


func test_a_failed_one_leaves_something() -> void:
	_own("guitar", 40.0)
	_do("work:guitar:band")
	_finish("guitar", Projects.FLOP)
	assert_eq(_card()["choices"][1]["label"], "Start again without him")
	_answer(1)
	assert_eq(int(state.leisure.works["guitar"]["left"]), 2)
	_finish("guitar", Projects.FLOP)
	_answer(0)
	assert_eq(Projects.shelf(state)[0]["name"], "A band T-shirt")
	assert_false(Projects.thing_options(state, 1).any(
			func(o: Dictionary) -> bool: return o["way"] == "sell"), "nobody would pay for that")
	assert_true(state.leisure.works.is_empty())


func test_odds_follow_skill_and_my_answer() -> void:
	_own("guitar", 20.0)
	_do("work:guitar:band")
	var odds := Projects.odds(state, "guitar")
	assert_between(odds, 0.5, 0.8)
	state.leisure.works["guitar"]["luck"] = 0.2
	assert_almost_eq(Projects.odds(state, "guitar"), odds + 0.2, 0.001)
	state.leisure.hobbies["guitar"] = 100.0
	assert_eq(Projects.odds(state, "guitar"), Projects.MAX_LUCK)


func test_a_contest_and_ida() -> void:
	_own("chess", 20.0)
	assert_true(Projects.contest_view(state, "chess")["off"], "not good enough yet")
	state.leisure.hobbies["chess"] = 72.0
	assert_eq(Projects.contest_view(state, "chess")["sub"], "62% · against Ida and her sandwich")
	assert_true(Projects.regular(state, "chess").is_empty(), "I haven't met her")
	assert_eq(_do("contest:chess"), "")
	assert_string_contains(_card()["text"], "She's nine and eating a sandwich.")
	assert_eq(_card()["choices"][0]["hint"]["text"], "62% to win")
	_answer(2)
	assert_true(Projects.contest_view(state, "chess")["off"])
	_do("contest:chess")
	assert_true(state.pending_events.is_empty(), "only once")
	state.player.age += 9
	state.leisure.used_this_year.clear()
	_do("contest:chess")
	assert_string_contains(_card()["text"], "She's 18 now")
	_answer(2)
	state.player.age = 125
	state.leisure.used_this_year.clear()
	_do("contest:chess")
	assert_eq((_card()["choices"] as Array).size(), 2, "nobody left to ask for a bite")


func test_winning_pays_and_leaves_a_cup() -> void:
	_own("chess", 100.0)
	for i in 12:
		state.player.age += Projects.CONTEST_YEARS
		state.leisure.used_this_year.clear()
		var money := state.player.money
		var wins := state.leisure.wins
		_do("contest:chess")
		_answer(0)
		assert_eq(state.player.money > money, state.leisure.wins > wins)
	assert_gt(state.leisure.wins, 2)
	var cups := state.leisure.made.filter(func(t: Dictionary) -> bool: return t["name"] == "A chess cup")
	assert_eq(cups.size(), 1, "for the first one")
	assert_true(state.leisure.firsts.has("chess:1"))
	assert_true(state.leisure.firsts.has("chess:2"))


func test_firsts() -> void:
	_do("start:chess")
	assert_eq(Projects.firsts(state, "chess").size(), 1)
	assert_eq(Projects.firsts(state, "chess")[0]["name"], "Next: a win")
	_birthday()
	_birthday()
	_birthday()
	var list := Projects.firsts(state, "chess")
	assert_eq(list[0]["name"], "Next: a cup")
	assert_true(list[1]["done"])
	assert_string_starts_with(list[1]["sub"], "At 3")


func test_things_go_once() -> void:
	_own("painting", 60.0)
	_do("work:painting:series")
	_finish("painting", Projects.MADE)
	_answer(2)  # keep
	var id := int(state.leisure.made[0]["id"])
	assert_eq(Projects.thing_options(state, id).map(func(o: Dictionary) -> String: return o["way"]),
			["give", "show", "sell"])
	var money := state.player.money
	assert_ne(_do("sell:%d" % id), "")
	assert_gt(state.player.money, money)
	money = state.player.money
	assert_eq(_do("sell:%d" % id), "")
	assert_eq(_do("give:%d:%d" % [id, mom.person.id]), "")
	assert_eq(state.player.money, money)
	assert_true(Projects.thing_options(state, id).is_empty())


func test_prison_lets_three_go_on() -> void:
	_own("guitar", 40.0)
	_own("writing", 60.0)
	_do("work:writing:novel")
	state.legal.imprison(9)
	assert_false(hobbies.goes_on(state, "guitar"))
	assert_eq(hobbies.view(state, "guitar")["sub"], "Waits until I'm out")
	assert_true(hobbies.goes_on(state, "writing"))
	_birthday()
	_birthday()
	assert_eq(state.pending_events.size(), 1)
	assert_true(Pastimes.is_valid(state, state.pending_events[0]["pastime"]))
	_finish("writing", Projects.MADE)
	assert_eq((_card()["choices"] as Array).size(), 1, "it stays with me in there")
	assert_false(Projects.choices(state, "writing").any(func(c: Dictionary) -> bool: return c["contest"]))


func test_my_job_takes_no_place() -> void:
	var careers := Careers.new()
	careers.load_files("res://data/careers.json", "res://data/majors.json")
	state.careers = careers
	_own("cooking", 75.0)
	_own("chess", 20.0)
	assert_false(hobbies.has_room(state))
	state.job = careers.hire(state, careers.get_career("chef"))
	assert_true(hobbies.has_room(state))
	_do("rest:cooking")
	assert_true(hobbies.goes_on(state, "cooking"), "there's no break from work")


func test_each_takes_a_slot_with_seasons() -> void:
	_own("guitar", 40.0)
	_own("chess", 40.0)
	state.slots.enabled = true
	state.slots.left = Slots.PER_SEASON
	hobbies.on_year(state)
	assert_eq(state.slots.left, Slots.PER_SEASON - 2)
	assert_false(Hobbies.takes_slot("hobby:work:guitar:band"))
	assert_true(Hobbies.takes_slot("hobby:contest:chess"))


func test_heirs_and_the_stork_get_what_i_made() -> void:
	_own("painting", 60.0)
	for way: int in [2, 1]:
		_do("work:painting:series")
		if state.leisure.works.is_empty():
			_do("work:painting:portrait:%d" % mom.person.id)
		_finish("painting", Projects.MADE)
		_answer(way)
	var kept := state.leisure.made.filter(func(t: Dictionary) -> bool: return t["state"] == "")
	var heir := GameState.new_life(2, 2030)
	heir.hobby_data = hobbies
	Projects.pass_down(state, heir, "Mom")
	assert_eq(heir.leisure.made.size(), kept.size())
	assert_string_starts_with(Projects.shelf(heir)[0]["sub"], "Mom made it, at 30")
	var things: Array = LastLife.of(state)["things"]
	assert_true(things.any(func(t: Dictionary) -> bool: return t["kind"] == LastLife.MADE))


func test_saving_and_older_saves() -> void:
	_own("guitar", 40.0)
	_do("start:chess")
	_do("work:guitar:song:%d" % mom.person.id)
	_answer(0)
	state.leisure.hobbies["chess"] = 50.0
	_do("contest:chess")
	_finish("guitar", Projects.MADE)
	_answer(0)
	var saved := JSON.stringify(state.to_dict(), "", true, true)
	var copy := GameState.from_dict(JSON.parse_string(saved))
	assert_eq(copy.leisure.to_dict(), state.leisure.to_dict())
	assert_eq(JSON.stringify(copy.to_dict(), "", true, true), saved)
	var old: Dictionary = {"hobbies": {"guitar": 62.0, "chess": 18.0, "piano": 5.0},
			"last_practice": {"guitar": 12, "chess": 30, "piano": 29}, "wins": 3}
	var leisure := Leisure.from_dict(old)
	assert_eq(leisure.on_the_go, ["chess", "piano"] as Array[String], "the last ones I practiced")
	assert_eq(leisure.wins, 3)
	state.leisure = leisure
	var firsts := Projects.firsts(state, "guitar")
	assert_eq(firsts[1]["sub"], "A long time ago. The neighbors moved their sofa.")
	assert_eq(hobbies.view(state, "guitar")["since"], "")


func test_a_job_that_ends_leaves_two() -> void:
	var careers := Careers.new()
	careers.load_files("res://data/careers.json", "res://data/majors.json")
	state.careers = careers
	_own("cooking", 75.0)
	_own("chess", 20.0)
	state.job = careers.hire(state, careers.get_career("chef"))
	_do("start:guitar")
	assert_eq(state.leisure.on_the_go, ["cooking", "chess", "guitar"] as Array[String])
	state.job = null
	assert_ne(_do("start:piano:chess"), "", "a swap works before my next birthday too")
	assert_eq(hobbies.places(state).size(), 2)
	assert_has(state.leisure.on_the_go, "piano")
	state.leisure.on_the_go.assign(["cooking", "chess", "guitar"])
	_birthday()
	assert_eq(state.leisure.on_the_go, ["cooking", "chess"] as Array[String])
	var money := state.player.money
	assert_eq(_do("start:painting:guitar"), "", "it's on a break already")
	assert_eq(state.player.money, money)


func test_nobody_is_dead_when_i_meet_them() -> void:
	for age: int in [6, 60, 85]:
		for def in hobbies.defs:
			state.player.age = age
			state.leisure = Leisure.new()
			Projects.meet(state, def["id"])
			var who := Projects.regular(state, def["id"])
			assert_false(who["gone"], "%s at %d" % [who["name"], age])
			state.player.age += Projects.YEARS_TOGETHER
			assert_false(Projects.regular(state, def["id"])["gone"])


func test_changing_my_mind_takes_the_old_card_away() -> void:
	_own("writing", 60.0)
	_do("work:writing:poem:%d" % mom.person.id)
	var card := String(state.pending_events[0]["pastime"])
	assert_true(Pastimes.is_valid(state, card))
	_do("work:writing:novel")
	assert_false(Pastimes.is_valid(state, card), "the novel isn't halfway")
	state.leisure.works["writing"]["over"] = Projects.MADE
	assert_string_starts_with(_do("work:writing:family"), "First I have to decide")
	assert_string_starts_with(_do("stop:writing"), "First I have to decide")
	assert_eq(state.leisure.works["writing"]["id"], "novel")


func test_a_first_contest_after_he_died() -> void:
	_do("start:guitar")
	state.leisure.hobbies["guitar"] = 60.0
	state.leisure.regulars["guitar"]["ends"] = 40
	_do("contest:guitar")
	assert_string_contains(_card()["text"], "Marek's old stool")


func test_somebody_who_died_is_missed_and_not_asked() -> void:
	_do("start:guitar")
	var marek: Dictionary = state.leisure.regulars["guitar"]
	marek["ends"] = state.player.age + int(marek["gap"])
	var lines := state.life_log.size()
	_birthday()
	assert_gt(state.life_log.size(), lines)
	assert_string_contains(str(state.life_log.slice(lines)), "Marek Nowak died this year.")
	assert_string_starts_with(Projects.regular(state, "guitar")["sub"], "Died when I was 31")
	_do("work:guitar:song:%d" % mom.person.id)
	assert_true(state.pending_events.is_empty(), "he can't help with the second verse")
	for def in hobbies.defs:
		var name := String(def["who"]["name"]).get_slice(" ", 0)
		for project: Dictionary in def["projects"]:
			for key: String in ["done", "ends", "fail", "note", "left_note"]:
				assert_false(name in str(project[key]), "%s: %s" % [project["id"], key])


func test_every_text_fits_its_person() -> void:
	for def in hobbies.defs:
		var id := String(def["id"])
		_own(id, 100.0)
		state.leisure.on_the_go.assign([id])
		for project: Dictionary in def["projects"]:
			var who := ":%d" % mom.person.id if project.has("for") else ""
			_do("work:%s:%s%s" % [id, project["id"], who])
			assert_false(state.leisure.works.is_empty(), project["id"])
			for card: String in [Projects.HALF, Projects.MADE, Projects.FLOP]:
				state.leisure.works[id]["over"] = card
				var view := Projects.view(state, card + ":" + id)
				assert_false("{who}" in str(view), "%s: %s" % [project["id"], view["text"]])
				assert_true(ResourceLoader.exists(Icons.ART_DIR % view["art"]), view["art"])
			state.leisure.works.clear()
			state.pending_events.clear()


func _own(id: String, skill: float) -> void:
	state.leisure.take_up(id, skill, state.player.age)


func _do(option: String) -> String:
	return hobbies.do_option(state, "hobby:" + option)


func _birthday() -> void:
	state.player.age += 1
	LeisureSystem.new(null, hobbies).on_year(state)


# Its last year is over, and it went that way.
func _finish(id: String, how: String) -> void:
	state.leisure.works[id]["over"] = how
	state.pending_events.clear()
	Pastimes.queue(state, "%s:%s" % [how, id])


func _card() -> Dictionary:
	return Pastimes.view(state, state.pending_events[0]["pastime"])


func _answer(index: int) -> void:
	var what := String(state.pending_events[0]["pastime"])
	var count := (_card()["choices"] as Array).size()
	state.pending_events.pop_front()
	assert_ne(Pastimes.resolve(state, what, posmod(index, count))["text"], "")
