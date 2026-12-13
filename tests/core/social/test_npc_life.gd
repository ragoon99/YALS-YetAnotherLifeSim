extends GutTest
## NPC lives: seeding, jobs, love, kids and grandchildren, moves, illness, feed lines,
## reactions, the "target_life" event filter and the set_life effect.

var people: People
var careers: Careers
var state: GameState


func before_each() -> void:
	people = People.new()
	people.load_names("res://data/names.json")
	careers = Careers.new()
	careers.load_files("res://data/careers.json", "res://data/majors.json")
	state = GameState.new_life(21, 2000)
	state.player.age = 30
	state.careers = careers


func test_seed_gives_adults_a_life_and_children_none() -> void:
	var kid := _add("sibling", 8)
	NpcLife.seed_life(state, kid, people)
	assert_true(kid.life_seeded)
	assert_eq(kid.career, "")
	assert_eq(kid.partner_name, "")
	var employed := 0
	for i in 40:
		var adult := _add("friend", 40)
		NpcLife.seed_life(state, adult, people)
		if not adult.career.is_empty():
			employed += 1
			assert_between(adult.career_level, 1, careers.level_count(adult.career))
	assert_between(employed, 20, 40, "most 40-year-olds work")
	var old := _add("friend", 75)
	NpcLife.seed_life(state, old, people)
	assert_true(old.retired)


func test_parents_are_seeded_as_a_couple() -> void:
	var mom := _add("mother", 50)
	var dad := _add("father", 52)
	dad.person.last_name = mom.person.last_name
	NpcLife.seed_life(state, mom, people)
	assert_eq(mom.partner_name, dad.person.first_name)
	assert_true(mom.married)


func test_teachers_keep_no_career() -> void:
	var teacher := _add("teacher", 45)
	for i in 10:
		NpcLife.advance(state, teacher, people)
	assert_eq(teacher.career, "")


func test_lives_move_on_over_the_years() -> void:
	var friends: Array[Relationship] = []
	for i in 30:
		var r := _add("friend", 18)
		NpcLife.seed_life(state, r, people)
		friends.append(r)
	for year in 20:
		for r in friends:
			r.person.age += 1
			NpcLife.advance(state, r, people)
	var worked := friends.filter(func(r: Relationship) -> bool: return r.career_level > 0)
	var married := friends.filter(func(r: Relationship) -> bool: return r.married)
	var parents := friends.filter(func(r: Relationship) -> bool: return r.kids > 0)
	assert_gt(worked.size(), 15, "most are working at 38")
	assert_gt(married.size(), 8, "many married by 38")
	assert_gt(parents.size(), 5, "some have kids")


func test_child_babies_become_grandchildren() -> void:
	var son := _add("child", 30)
	son.life_seeded = true
	son.partner_name = "Ana"
	son.married = true
	var before := state.relations.size()
	var lines: Array[String] = []
	for i in 40:
		for change in NpcLife.advance(state, son, people):
			if change["type"] == NpcLife.BABY:
				lines.append(String(change["text"]))
		son.married = true
		son.partner_name = "Ana"
		son.career = ""
	assert_gt(son.kids, 0)
	var grandkids := state.living(["grandchild"])
	assert_eq(grandkids.size(), son.kids)
	assert_eq(state.relations.size(), before + son.kids)
	assert_eq(grandkids[0].person.last_name, son.person.last_name)
	assert_eq(grandkids[0].person.age, 0)
	assert_string_contains(lines[0], grandkids[0].person.first_name)


func test_lines_name_the_person_and_partner() -> void:
	var sis := _add("sibling", 30)
	sis.person.gender = "female"
	sis.partner_name = "Tom"
	var text := NpcLife.line(state, sis, NpcLife.MARRIED)
	assert_string_contains(text, sis.person.first_name)
	assert_string_contains(text, "Tom")
	assert_string_contains(text, "sister")
	sis.career = careers.careers[0]["id"]
	sis.career_level = 1
	assert_string_contains(NpcLife.line(state, sis, NpcLife.HIRED), NpcLife.job_title(state, sis))


func test_life_tags() -> void:
	var r := _add("friend", 30)
	assert_eq(r.life_tags(), ["unemployed", "single"] as Array[String])
	r.career = "fry_cook"
	r.partner_name = "Sam"
	r.married = true
	r.kids = 2
	r.away = true
	r.ill = true
	assert_eq(r.life_tags(),
			["employed", "married", "parent", "away", "ill"] as Array[String])
	r.retired = true
	assert_has(r.life_tags(), "retired")
	assert_does_not_have(r.life_tags(), "employed")


func test_target_life_filters_event_targets() -> void:
	var single := _add("friend", 30)
	var wed := _add("friend", 30)
	wed.partner_name = "Kim"
	wed.married = true
	var ev := {"id": "x", "target": ["friend"], "target_life": ["married"]}
	assert_eq(EventEngine.targets(state, ev), [wed] as Array[Relationship])
	ev["target_life"] = ["married", "parent"]
	assert_eq(EventEngine.targets(state, ev).size(), 0)
	ev.erase("target_life")
	assert_eq(EventEngine.targets(state, ev).size(), 2)
	assert_has(EventEngine.targets(state, ev), single)


func test_set_life_effect() -> void:
	var r := _add("friend", 30)
	r.away = true
	r.ill = true
	Effects.apply(state, {"set_life": "away", "value": false}, r)
	Effects.apply(state, {"set_life": "ill", "value": false}, r)
	assert_false(r.away)
	assert_false(r.ill)
	Effects.apply(state, {"set_life": "job"}, r)
	assert_false(r.career.is_empty())
	assert_eq(r.career_level, 1)
	assert_eq(Effects.validate({"set_life": "away"}), "set_life 'away' needs a true/false 'value'")
	assert_ne(Effects.validate({"set_life": "kids", "value": true}), "")


func test_round_trip_and_old_saves() -> void:
	var r := _add("sibling", 33)
	r.career = "fry_cook"
	r.career_level = 2
	r.partner_name = "Lee"
	r.married = true
	r.kids = 1
	r.away = true
	r.life_seeded = true
	var back := Relationship.from_dict(r.to_dict())
	assert_eq(back.to_dict(), r.to_dict())
	var old := r.to_dict()
	for key: String in ["career", "career_level", "partner_name", "married", "kids", "away", "ill",
			"retired", "life_seeded"]:
		old.erase(key)
	var loaded := Relationship.from_dict(old)
	assert_false(loaded.life_seeded, "old saves get seeded on the next Age Up")
	assert_eq(loaded.career, "")


func test_system_logs_at_most_max_lines_and_reacts() -> void:
	var engine := EventEngine.new()
	engine.load_dir("res://data/events")
	var system := NpcLifeSystem.new(people, engine)
	for i in 12:
		var r := _add("friend", 25, 90)
		NpcLife.seed_life(state, r, people)
	var reacted := false
	for year in 15:
		var before := state.life_log.size()
		system.on_year(state)
		assert_lte(state.life_log.size() - before, NpcLifeSystem.MAX_LINES)
		for p in state.pending_events:
			assert_true(String(p["id"]).begins_with("npc_"), "reaction ids are npc events")
			assert_not_null(state.find_relation(int(p["target"])))
			reacted = true
		state.pending_events.clear()
		for r in state.living():
			r.person.age += 1
	assert_true(reacted, "close friends' news sometimes needs a reaction")


func test_no_reactions_from_distant_people() -> void:
	var engine := EventEngine.new()
	engine.load_dir("res://data/events")
	var system := NpcLifeSystem.new(people, engine)
	for i in 12:
		NpcLife.seed_life(state, _add("friend", 25, 10), people)
	for year in 15:
		system.on_year(state)
	assert_eq(state.pending_events.size(), 0)


func test_reaction_events_exist_and_are_manual() -> void:
	var engine := EventEngine.new()
	engine.load_dir("res://data/events")
	var ids: Array = NpcLifeSystem.REACTIONS.values()
	ids.append(NpcLifeSystem.GRANDCHILD_REACTION)
	for id: String in ids:
		var ev := engine.get_event(id)
		assert_false(ev.is_empty(), id)
		assert_true(bool(ev.get("manual", false)), "%s is manual" % id)


func test_facts_and_note_for_the_people_page() -> void:
	var sis := _add("sibling", 33)
	sis.life_seeded = true
	sis.career = String(careers.careers[0]["id"])
	sis.career_level = 1
	sis.partner_name = "Tom"
	sis.married = true
	sis.kids = 2
	sis.away = true
	var icons: Array[String] = []
	for fact in NpcLife.facts(state, sis):
		icons.append(String(fact["icon"]))
	assert_eq(icons, ["job", "ring", "kids", "plane"] as Array[String])
	assert_eq(NpcLife.note(state, sis), "%s · married · 2 kids · far away"
			% NpcLife.job_title(state, sis))
	assert_eq(String(NpcLife.facts(state, sis)[1]["chip"]), "Married to Tom")
	sis.career = ""
	sis.married = false
	sis.kids = 1
	assert_eq(NpcLife.note(state, sis), "Between jobs · dating Tom · 1 kid · far away")
	var dad := _add("father", 63)
	dad.life_seeded = true
	dad.retired = true
	dad.partner_name = "Irina"
	dad.married = true
	dad.ill = true
	assert_eq(NpcLife.note(state, dad), "Retired · seriously ill", "a parent's partner is not shown")
	var kid := _add("child", 6)
	kid.life_seeded = true
	assert_eq(NpcLife.note(state, kid), "")
	var teacher := _add("teacher", 40)
	teacher.life_seeded = true
	assert_eq(NpcLife.note(state, teacher), "")


func _add(kind: String, age: int, closeness := 50) -> Relationship:
	var c := people.make(state, "female", age)
	return state.add_relation(Relationship.create(c, kind, closeness, state.player.age))
