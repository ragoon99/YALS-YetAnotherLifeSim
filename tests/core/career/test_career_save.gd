extends GutTest
## v3 save fields, v2 -> v3 migration, and save/reload determinism with school and work.

const PATH := "user://test_saves/career.json"

var careers: Careers
var generator: LifeGenerator


func before_all() -> void:
	careers = Careers.new()
	careers.load_files("res://tests/fixtures/careers.json", "res://tests/fixtures/majors.json")
	generator = LifeGenerator.new()
	generator.load_data("res://data/names.json", "res://data/traits.json")


func after_each() -> void:
	SaveIO.delete(PATH)


func test_migration_infers_education_from_age() -> void:
	var baby := _migrated(3)
	assert_eq(baby.education.stage, "")
	assert_true(baby.education.degrees.is_empty())
	var kid := _migrated(8)
	assert_eq(kid.education.stage, "primary")
	assert_eq(kid.education.years_in_stage, 3)
	var teen := _migrated(14)
	assert_eq(teen.education.stage, "secondary")
	assert_eq(teen.education.years_in_stage, 2)
	var adult := _migrated(30)
	assert_eq(adult.education.stage, "")
	assert_eq(adult.education.degrees, ["high_school"] as Array[String])
	assert_null(adult.job)
	assert_false(adult.retired)
	assert_eq(adult.debt, 0)


func test_v1_save_migrates_through_v3() -> void:
	var v1 := {
		"version": 1, "year": 2010, "player": LifeCharacter.new().to_dict(),
		"rng": {"seed": "1", "state": "1"}, "life_log": [], "pending_events": [],
	}
	var s := GameState.from_dict(SaveIO.migrate(v1))
	assert_eq(s.education.stage, "")
	assert_null(s.job)


func test_round_trip_with_school_and_job() -> void:
	var s := GameState.new_life(8, 2000)
	s.player.age = 21
	s.education.stage = "university"
	s.education.major = "art"
	s.education.grades = 63
	s.education.years_in_stage = 2
	s.education.degrees.append("high_school")
	s.education.studied_this_year = true
	s.job = careers.hire(s, careers.get_career("cashier"))
	s.job.performance = 71
	s.job.style = Job.ALL_IN
	s.job.contender = 7
	s.job.news = {"text": "Someone left.", "person": 7}
	s.job.race = {"score": 55, "line": "Never late."}
	s.debt = 36000
	s.pension = 0
	s.applications.append("job:clerk")
	assert_eq(SaveIO.save(s, PATH), OK)
	var loaded := SaveIO.load_state(PATH)
	assert_eq(loaded.to_dict(), s.to_dict())
	assert_eq(loaded.job.career_id, "cashier")
	assert_eq(loaded.education.degrees, ["high_school"] as Array[String])


func test_save_and_reload_with_career_plays_out_identically() -> void:
	var straight := _session(generator.create(31, 2000))
	_advance(straight, 45)
	var reloaded := _session(generator.create(31, 2000))
	_advance(reloaded, 25)
	assert_eq(SaveIO.save(reloaded.state, PATH), OK)
	reloaded = _session(SaveIO.load_state(PATH))
	_advance(reloaded, 20)
	assert_eq(reloaded.state.to_dict(), straight.state.to_dict())
	var log_text := "\n".join(
			straight.state.life_log.map(func(e: Dictionary) -> String: return e["text"]))
	assert_string_contains(log_text, "primary school", "the routine went through school")


func _v2_save(age: int) -> Dictionary:
	var s := GameState.new_life(4, 2000)
	s.player.age = age
	var d := s.to_dict()
	for key: String in ["education", "job", "retired", "pension", "debt", "applications"]:
		d.erase(key)
	d["version"] = 2
	return d


func _migrated(age: int) -> GameState:
	var data: Dictionary = SaveIO.migrate(_v2_save(age))
	assert_eq(data["version"], GameState.SAVE_VERSION)
	return GameState.from_dict(data)


func _session(state: GameState) -> LifeSession:
	return LifeSession.new(state, EventEngine.new(), generator.people, Interactions.new(), careers,
			Assets.new())


# A fixed routine that uses school and work actions, driven by the session RNG.
func _advance(session: LifeSession, years: int) -> void:
	for i in years:
		if session.is_over():
			return
		session.age_up()
		var actions := session.work_actions().map(func(a: Dictionary) -> String: return a["id"])
		for action_id: String in ["study", "university", "find_job"]:
			if action_id in actions and session.state.rng.chance(0.6):
				var options := session.work_options(action_id).filter(
						func(o: Dictionary) -> bool: return not Minigames.is_minigame(o["id"]))
				if not options.is_empty():
					session.do_work_option(session.state.rng.pick(options)["id"])
