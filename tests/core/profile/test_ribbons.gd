extends GutTest
## Ribbons: data, awarding at death, profile counts and migration, the stats they use, and
## where they show up (summary, family tree, prestige screen).

var ribbons: Ribbons
var state: GameState


func before_all() -> void:
	ribbons = Ribbons.new()
	ribbons.load_file("res://data/ribbons.json")


func before_each() -> void:
	state = GameState.new_life(1, 2000)
	state.player.age = 50


func test_data_is_valid() -> void:
	assert_eq(Ribbons.validate(DataLoader.load_dict("res://data/ribbons.json")),
			[] as Array[String])
	assert_gte(ribbons.defs.size(), 25)


func test_validate_reports_bad_data() -> void:
	var problems := " ".join(Ribbons.validate({"ribbons": [
		{"id": "a", "name": "A", "description": "d", "when": "age >="},
		{"id": "a", "name": "", "when": "true"},
	]}))
	for needle: String in ["bad when", "duplicate", "missing name", "missing description"]:
		assert_string_contains(problems, needle)


func test_award_counts_every_life() -> void:
	var custom := Ribbons.new()
	custom.set_data({"ribbons": [
		{"id": "old", "name": "Old", "description": "d", "when": "age >= 50"},
		{"id": "young", "name": "Young", "description": "d", "when": "age < 30"},
	]})
	var profile := Profile.new()
	assert_eq(custom.award(state, profile), ["old"] as Array[String])
	assert_eq(state.ribbons, ["old"] as Array[String])
	custom.award(state, profile)
	assert_eq(profile.ribbons, {"old": 2})
	var rows := custom.view(profile)
	assert_eq(rows[0]["name"], "Old")
	assert_eq(rows[0]["count"], 2)
	assert_eq(rows[1]["name"], "???")


func test_life_stats_for_ribbons() -> void:
	for kind: String in ["partner", "ex", "ex", "friend"]:
		var person := LifeCharacter.new()
		person.id = state.take_person_id()
		state.add_relation(Relationship.create(person, kind, 50, 20))
	state.player.country = "amerigo"
	state.country = "nordheim"
	state.countries_lived.append("nordheim")
	state.countries_lived.append("baguettia")
	var careers := Careers.new()
	careers.load_files("res://data/careers.json", "res://data/majors.json")
	careers.hire(state, careers.get_career("fry_cook"))
	assert_true(Conditions.evaluate(
			"partners_had() == 3 and countries_lived() == 3 and jobs_held() == 1", state))


func test_profile_round_trip_and_migration() -> void:
	var profile := Profile.new()
	profile.ribbons = {"mogul": 3}
	var copy := Profile.from_dict(JSON.parse_string(JSON.stringify(profile.to_dict())))
	assert_eq(copy.ribbons, {"mogul": 3})
	var old := profile.to_dict()
	old["version"] = 1
	old.erase("ribbons")
	var migrated: Dictionary = ProfileIO.migrate(old)
	assert_eq(migrated["version"], Profile.VERSION)
	assert_eq(Profile.from_dict(migrated).ribbons, {})


func test_state_and_family_tree_keep_ribbons() -> void:
	state.ribbons.assign(["hermit"])
	state.jobs_held = 2
	var copy := GameState.from_dict(JSON.parse_string(JSON.stringify(state.to_dict())))
	assert_eq(copy.ribbons, ["hermit"] as Array[String])
	assert_eq(copy.jobs_held, 2)
	assert_eq(LifeSummary.build(state)["ribbons"], ["hermit"])
	state.dynasty.record_death(state)
	var dyn := Dynasty.from_dict(state.dynasty.to_dict())
	assert_eq(dyn.ancestors[-1]["ribbons"], ["hermit"])
