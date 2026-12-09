extends GutTest
## Dynasty record and reputation, succession, inheritance and building the heir's life.

var generator: LifeGenerator
var assets: Assets
var old: GameState
var heir: Relationship
var spouse: Relationship


func before_all() -> void:
	generator = LifeGenerator.new()
	generator.load_data("res://data/names.json", "res://data/traits.json")
	assets = Assets.new()
	assets.load_file("res://tests/fixtures/assets.json")


func before_each() -> void:
	old = generator.create(5, 1950)
	old.assets = assets
	old.player.age = 70
	old.year = 2020
	old.player.money = 100000
	old.last_career = "doctor"
	heir = _add_child(30, "female")
	_add_child(25, "male")
	var partner := generator.people.make(old, "male", 68, old.player.last_name)
	spouse = old.add_relation(Relationship.create(partner, "spouse", 70, 30))
	old.player.alive = false
	old.player.flags["death_cause"] = "old age"


func test_heirs_are_living_children_oldest_first() -> void:
	var heirs := Succession.heirs(old)
	assert_eq(heirs.size(), 2)
	assert_eq(heirs[0]["id"], heir.person.id)
	assert_eq(heirs[0]["age"], 30)
	heir.person.alive = false
	assert_eq(Succession.heirs(old).size(), 1)


func test_heir_bonuses_drop_birth_only_effects() -> void:
	var bonuses := {"potential": {"logic": 5}, "tax_cut": 0.05, "prodigy": true, "visa_free": true}
	assert_eq(Succession.heir_bonuses(bonuses), {"tax_cut": 0.05, "visa_free": true})


func test_heir_life_continues_the_family() -> void:
	var s := generator.create_heir(old, heir.person.id, {"bonuses": {"tax_cut": 0.05}})
	var p := s.player
	assert_eq(p.id, 1)
	assert_eq(p.first_name, heir.person.first_name)
	assert_eq(p.age, 30)
	assert_eq(s.year, 2020)
	assert_eq(s.dynasty.generation, 2)
	assert_eq(s.dynasty.ancestors.size(), 1)
	assert_eq(s.dynasty.ancestors[0]["career"], "doctor")
	assert_eq(s.dynasty.ancestors[0]["cause"], "old age")
	assert_eq(s.bonuses, {"tax_cut": 0.05})
	assert_true(s.education.has_degree("high_school"))
	assert_false(p.traits.is_empty())
	var kinds := s.relations.map(func(r: Relationship) -> String: return r.kind)
	assert_eq(kinds.count("sibling"), 1)
	assert_true(s.living(["father"]).size() == 1, "the surviving spouse is the other parent")
	var dead := s.relations.filter(func(r: Relationship) -> bool: return not r.is_alive())
	assert_eq(dead.size(), 1, "the late parent is remembered")
	assert_ne((dead[0] as Relationship).person.id, 1)
	assert_true(old.find_relation(heir.person.id) != null, "old state untouched")
	assert_false(old.player.alive)


func test_inheritance_goes_to_the_heir() -> void:
	# Default split: spouse 50%, children share the rest.
	var expected := Succession.inheritance(old, heir.person.id)
	assert_eq(expected, 25000)
	var s := generator.create_heir(old, heir.person.id)
	assert_eq(s.player.money, heir.person.money + 25000)
	assert_true(s.player.has_flag("inherited"))
	assert_string_contains(s.life_log[-1]["text"], "inherited")


func test_heir_takes_the_home_when_the_share_covers_it() -> void:
	var home := Home.new()
	home.def_id = "studio"
	home.value = 40000
	home.mortgage = 10000
	old.home = home
	Estate.set_will(old, heir.person.id, 100)
	var share := Succession.inheritance(old, heir.person.id)
	assert_eq(share, Estate.net_worth(old, assets))
	var s := generator.create_heir(old, heir.person.id)
	assert_not_null(s.home)
	assert_eq(s.home.mortgage, 10000)
	assert_eq(s.player.money, heir.person.money + share - 30000)


func test_reputation_follows_lives() -> void:
	var dyn := Dynasty.new()
	old.player.money = 2000000
	old.player.flags["reached_top"] = true
	dyn.record_death(old)
	assert_eq(dyn.reputation, Dynasty.RICH_REP + Dynasty.TOP_CAREER_REP)
	old.player.money = 0
	old.player.flags.erase("reached_top")
	old.legal.record.append({"crime": "fraud", "age": 40, "years": 2})
	dyn.record_death(old)
	assert_eq(dyn.reputation, 10 + Dynasty.RECORD_REP)
	assert_almost_eq(dyn.hire_factor(), 1.0 + dyn.reputation * Dynasty.HIRE_PER_POINT, 0.0001)


func test_career_streak() -> void:
	var dyn := Dynasty.new()
	for career: String in ["chef", "doctor", "doctor"]:
		dyn.ancestors.append({"career": career})
	assert_eq(dyn.career_streak("doctor"), 3)
	assert_eq(dyn.career_streak("chef"), 1)
	assert_eq(dyn.career_streak(""), 0)


func test_dynasty_saves_and_migrates() -> void:
	var s := generator.create_heir(old, heir.person.id)
	var copy := GameState.from_dict(JSON.parse_string(JSON.stringify(s.to_dict())))
	assert_eq(copy.dynasty.to_dict(), s.dynasty.to_dict())
	var v7 := old.to_dict()
	v7["version"] = 7
	v7.erase("dynasty")
	v7.erase("last_career")
	var loaded := GameState.from_dict(SaveIO.migrate(v7))
	assert_eq(loaded.dynasty.generation, 1)
	assert_eq(loaded.dynasty.family_name, old.player.last_name)


func test_tree_view_lists_ancestors_then_current_life() -> void:
	var s := generator.create_heir(old, heir.person.id)
	var view := Dynasty.tree_view(s)
	var entries: Array = view["entries"]
	assert_eq(entries.size(), 2)
	assert_eq(entries[1]["name"], s.player.full_name())
	assert_eq(entries[1]["died"], 0)
	assert_eq(view["generation"], 2)


func test_conditions_see_the_dynasty() -> void:
	var s := generator.create_heir(old, heir.person.id)
	s.last_career = "doctor"
	assert_true(Conditions.evaluate("generation() == 2 and career_streak() == 2", s))
	assert_true(Conditions.evaluate("reputation() == %d" % s.dynasty.reputation, s))


func test_adult_heirs_usually_have_a_job() -> void:
	var careers := Careers.new()
	careers.load_files("res://tests/fixtures/careers.json", "res://tests/fixtures/majors.json")
	var employed := 0
	for seed_value in 20:
		old.rng = LifeRng.new(seed_value)
		var s := generator.create_heir(old, heir.person.id, {"careers": careers})
		if s.job != null:
			employed += 1
			assert_eq(s.last_career, s.job.career_id)
			assert_lt(s.job.level, careers.level_count(s.job.career_id), "not at the top")
	assert_between(employed, 8, 20)


func _add_child(age: int, gender: String) -> Relationship:
	var c := generator.people.make(old, gender, age, old.player.last_name)
	return old.add_relation(Relationship.create(c, "child", 70, 40))
