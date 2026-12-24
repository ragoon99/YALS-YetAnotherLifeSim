extends GutTest
## Work actions and options by age and stage, the summary, and the LifeSession wrappers.

var careers: Careers
var state: GameState


func before_all() -> void:
	careers = Careers.new()
	careers.load_files("res://tests/fixtures/careers.json", "res://tests/fixtures/majors.json")


func before_each() -> void:
	state = GameState.new_life(5, 2000)
	state.careers = careers


func test_toddler_has_no_actions() -> void:
	state.player.age = 3
	assert_eq(_action_ids(), [])
	assert_eq(Work.summary(state, careers)["title"], "Too young for school")


func test_tab_name_follows_the_players_stage() -> void:
	state.player.age = 3
	assert_eq(Work.tab_label(state), "School", "before school starts")
	state.player.age = 8
	state.education.stage = "primary"
	assert_eq(Work.tab_label(state), "School")
	state.player.age = 19
	state.education.stage = "university"
	assert_eq(Work.tab_label(state), "Studies")
	state.education.stage = ""
	state.education.degrees.append("bachelor")
	assert_eq(Work.tab_label(state), "Work")
	state.retired = true
	assert_eq(Work.summary(state, careers)["tab"], "Retired")


func test_job_while_in_school_gets_its_own_card() -> void:
	state.player.age = 15
	state.education.stage = "secondary"
	state.job = careers.hire(state, careers.get_career("cashier"))
	var summary := Work.summary(state, careers)
	assert_eq(summary["title"], "Secondary school")
	var job: Dictionary = summary["side_job"]
	assert_eq(job["title"], careers.title(state.job))
	assert_string_contains(job["pay"], "a year")
	var notes: Array = summary["notes"]
	assert_false(notes.any(func(n: String) -> bool: return n.contains(job["title"])),
			"the job isn't repeated in the school card")


func test_primary_school_actions() -> void:
	state.player.age = 8
	state.education.stage = "primary"
	assert_eq(_action_ids(), ["study", "skip_class"])
	assert_eq(Work.summary(state, careers)["title"], "Primary school")


func test_secondary_school_actions_by_age() -> void:
	state.education.stage = "secondary"
	state.player.age = 15
	assert_eq(_action_ids(), ["study", "skip_class", "cheat", "run_president", "find_job"])
	state.player.age = 16
	assert_eq(_action_ids(),
			["study", "skip_class", "cheat", "run_president", "drop_out", "find_job"])


func test_study_once_per_year() -> void:
	state.player.age = 8
	state.education.stage = "primary"
	Work.do_option(state, careers, "study")
	assert_false(_action_ids().has("study"))


func test_skip_class_lowers_grades() -> void:
	state.player.age = 8
	state.education.stage = "primary"
	state.education.grades = 50
	Work.do_option(state, careers, "skip_class")
	assert_eq(state.education.grades, 47)


func test_graduate_actions() -> void:
	state.player.age = 18
	state.education.degrees.append("high_school")
	assert_eq(_action_ids(), ["university", "find_job"])
	assert_eq(Work.summary(state, careers)["title"], "Unemployed")


func test_university_options_list_majors() -> void:
	state.player.age = 18
	state.education.degrees.append("high_school")
	var options := Work.options(state, careers, "university")
	assert_eq(options.size(), 3, "two majors and the entrance exam")
	assert_eq(options[0]["id"], "minigame:quiz:entrance")
	assert_eq(options[1]["id"], "uni:computer_science")
	assert_string_contains(options[1]["label"], "$24,000")
	assert_string_contains(Work.prompt(state, careers, "university"), "%")


func test_bachelor_unlocks_grad_school() -> void:
	state.player.age = 22
	state.education.degrees.assign(["high_school", "bachelor"])
	state.education.grades = 80
	assert_eq(_action_ids(), ["grad_school", "find_job"])


func test_job_actions_and_options() -> void:
	state.player.age = 30
	state.education.degrees.append("high_school")
	var options := Work.options(state, careers, "find_job")
	assert_false(options.is_empty())
	var clerk: Array = options.filter(func(o: Dictionary) -> bool: return o["id"] == "job:clerk")
	assert_string_contains(clerk[0]["label"], "Junior Clerk · $")
	assert_string_contains(clerk[0]["label"], "★")
	var kinds := options.map(func(o: Dictionary) -> bool: return o["part_time"])
	var sorted := kinds.duplicate()
	sorted.sort()
	assert_eq(kinds, sorted, "full time first")
	state.job = careers.hire(state, careers.get_career("clerk"))
	var ids := _action_ids()
	assert_true(ids.has("quit"))
	assert_false(ids.has("retire"))
	state.player.age = 60
	assert_true(_action_ids().has("retire"))
	var summary := Work.summary(state, careers)
	assert_eq(summary["title"], "Junior Clerk")
	var lines: Array = summary["lines"]
	assert_has(lines, "Junior Clerk at level 1")
	assert_true(lines.any(func(l: String) -> bool: return l.begins_with("Salary")))


func test_set_style_and_quit() -> void:
	state.player.age = 30
	state.job = careers.hire(state, careers.get_career("clerk"))
	state.job.style_years = 1
	Work.set_style(state, Job.ALL_IN)
	assert_eq(state.job.style, Job.ALL_IN)
	assert_eq(state.job.style_years, 0, "a new style starts over")
	Work.set_style(state, Job.POLITICS)
	assert_push_error("can't work in style")
	assert_eq(state.job.style, Job.ALL_IN, "politics needs a boss")
	assert_string_contains(Work.do_option(state, careers, "quit"), "Junior Clerk")
	assert_null(state.job)


func test_retired_cannot_find_job() -> void:
	state.player.age = 66
	state.retired = true
	state.pension = 1000
	assert_eq(_action_ids(), [])
	var summary := Work.summary(state, careers)
	assert_eq(summary["title"], "Retired")
	var lines: Array = summary["lines"]
	assert_true(lines.any(func(l: String) -> bool: return l.begins_with("Pension")))


func test_enrolling_ends_full_time_job_but_not_part_time() -> void:
	state.player.age = 20
	state.education.degrees.append("high_school")
	state.education.grades = 100
	state.job = careers.hire(state, careers.get_career("cashier"))
	for seed_value in 20:
		if state.education.stage == "university":
			break
		state.applications.clear()
		Work.do_option(state, careers, "uni:art")
	assert_eq(state.education.stage, "university")
	assert_not_null(state.job, "part-time job kept")


func test_drop_out_of_university_clears_major() -> void:
	state.player.age = 20
	state.education.stage = "university"
	state.education.major = "art"
	Work.do_option(state, careers, "drop_out")
	assert_eq(state.education.stage, "")
	assert_eq(state.education.major, "")


func test_applications_are_not_repeatable() -> void:
	for id: String in ["job:cashier", "uni:cs", "grad:law", "minigame:quiz:entrance",
			"minigame:quiz:final", "books"]:
		assert_false(Work.is_repeatable(id), id)
	for id: String in ["study", "club:chess"]:
		assert_true(Work.is_repeatable(id), id)


func test_unavailable_option_is_rejected() -> void:
	assert_eq(Work.do_option(state, careers, "quit"), "")
	assert_push_error("isn't available")


func test_session_wrappers_log_results() -> void:
	var session := LifeSession.new(state, EventEngine.new(), People.new(), Interactions.new(),
			careers, Assets.new())
	assert_eq(state.careers, careers)
	state.player.age = 8
	state.education.stage = "primary"
	assert_eq(session.work_actions().size(), 2)
	assert_eq(session.work_options("study").size(), 1, "one way to study in a normal year")
	assert_ne(session.work_prompt("study"), "")
	var log_size := state.life_log.size()
	var text := session.do_work_option("study")
	assert_eq(state.life_log.size(), log_size + 1)
	assert_eq(state.life_log[-1]["text"], text)
	assert_eq(session.work_summary()["title"], "Primary school")
	assert_eq(session.work_options("study").size(), 0, "studying is once a year")


func test_stale_work_events_are_dropped_after_actions() -> void:
	var engine := EventEngine.new()
	engine.add_event({"id": "layoffs", "text": "Layoffs.", "when": "has_job()",
			"choices": [{"label": "Pack up", "effects": [{"fired": true}]}]})
	engine.add_event({"id": "review", "text": "Review.", "when": "has_job()",
			"choices": [{"label": "Smile", "effects": [{"performance": 5}]}]})
	var session := LifeSession.new(state, engine, People.new(), Interactions.new(), careers,
			Assets.new())
	state.player.age = 30
	state.job = careers.hire(state, careers.get_career("clerk"))
	state.pending_events.append({"id": "layoffs", "target": 0})
	state.pending_events.append({"id": "review", "target": 0})
	session.choose(0)
	assert_false(session.has_pending(), "review no longer applies without a job")
	state.job = careers.hire(state, careers.get_career("clerk"))
	state.pending_events.append({"id": "review", "target": 0})
	session.do_work_option("quit")
	assert_false(session.has_pending())


func _action_ids() -> Array:
	return Work.actions(state, careers).map(func(a: Dictionary) -> String: return a["id"])
