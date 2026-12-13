extends GutTest
## School life: classmates and teacher, clubs, cheating, class president, rivals.

var careers: Careers
var people: People
var school: School
var state: GameState


func before_all() -> void:
	careers = Careers.new()
	careers.load_files("res://tests/fixtures/careers.json", "res://tests/fixtures/majors.json")
	people = People.new()
	people.load_names("res://data/names.json")
	school = School.new()
	school.load_file("res://data/school.json")


func before_each() -> void:
	state = GameState.new_life(7, 2000)
	state.careers = careers
	state.school_data = school
	state.player.age = 14
	state.education.stage = "secondary"


func test_sync_makes_class_and_teacher() -> void:
	School.sync_people(state, people)
	assert_eq(state.living(["classmate"]).size(), School.CLASSMATES["secondary"])
	assert_eq(state.living(["teacher"]).size(), 1)
	for r in state.living(["classmate"]):
		assert_almost_eq(r.person.age, 14, School.CLASSMATE_AGE_SPREAD)
	School.sync_people(state, people)
	assert_eq(state.living(["teacher"]).size(), 1, "same stage: nothing new")


func test_stage_change_replaces_class_but_keeps_friends() -> void:
	School.sync_people(state, people)
	var friend := state.living(["classmate"])[0]
	friend.kind = "friend"
	state.education.club = "drama"
	state.education.stage = "university"
	School.sync_people(state, people)
	assert_has(state.relations, friend, "befriended classmates stay")
	assert_eq(state.living(["classmate"]).size(), School.CLASSMATES["university"])
	assert_eq(state.education.club, "", "clubs end with the stage")
	state.education.stage = ""
	School.sync_people(state, people)
	assert_eq(state.living(["classmate", "teacher", "rival"]).size(), 0)


func test_clubs_by_stage_and_age() -> void:
	var ids := school.open_clubs(state).map(func(c: Dictionary) -> String: return c["id"])
	assert_has(ids, "debate")
	assert_does_not_have(ids, "greek", "university only")
	state.education.stage = "primary"
	state.player.age = 6
	assert_eq(school.open_clubs(state).size(), 0, "too young")


func test_work_actions_and_club_join() -> void:
	var ids := _action_ids()
	assert_has(ids, "clubs")
	assert_has(ids, "cheat")
	assert_has(ids, "run_president")
	var options := Work.options(state, careers, "clubs")
	assert_gt(options.size(), 0)
	Work.do_option(state, careers, "club:chess")
	assert_eq(state.education.club, "chess")
	var option_ids := Work.options(state, careers, "clubs").map(
			func(o: Dictionary) -> String: return o["id"])
	assert_has(option_ids, "leave_club")
	assert_does_not_have(option_ids, "club:chess")
	var chips: Array = Work.summary(state, careers)["chips"]
	assert_eq(String(chips[0]["text"]), "Chess club")


func test_cheat_once_a_year_and_getting_caught() -> void:
	School.sync_people(state, people)
	var caught := false
	for i in 40:
		state.education.cheated_this_year = false
		state.education.grades = 50
		var teacher := School.teacher_of(state)
		teacher.closeness = 50
		Work.do_option(state, careers, "cheat")
		assert_false(School.can_cheat(state), "once a year")
		if state.education.grades < 50:
			caught = true
			assert_eq(teacher.closeness, 50 + School.CAUGHT_TEACHER)
			assert_true(state.player.has_flag("caught_cheating"))
	assert_true(caught, "sometimes caught")


func test_president_title_and_chip() -> void:
	state.player.set_attr("charisma", 100)
	for i in 20:
		if not School.can_run(state):
			break
		Work.do_option(state, careers, "run_president")
		state.education.ran_this_year = false
	assert_eq(state.education.title, "class_president")
	assert_true(state.player.has_flag("class_president"))
	assert_false(School.can_run(state), "already president")
	assert_eq(Work.options(state, careers, "run_president").size(), 0, "no Repeat after running")


func test_cheat_option_once_a_year() -> void:
	assert_eq(Work.options(state, careers, "cheat").size(), 1)
	Work.do_option(state, careers, "cheat")
	assert_eq(Work.options(state, careers, "cheat").size(), 0, "no Repeat after cheating")


func test_teacher_closeness_moves_grade_target() -> void:
	School.sync_people(state, people)
	var teacher := School.teacher_of(state)
	teacher.closeness = 50
	var neutral := EducationSystem.grade_target(state)
	teacher.closeness = 100
	assert_eq(EducationSystem.grade_target(state), neutral + 5)
	teacher.closeness = 0
	assert_eq(EducationSystem.grade_target(state), neutral - 5)


func test_cold_classmate_becomes_rival() -> void:
	School.sync_people(state, people)
	var r := state.living(["classmate"])[0]
	r.closeness = 0
	school.on_year(state)
	assert_eq(r.kind, "rival")
	assert_eq(int(r.person.flags["rival_since"]), 14)
	assert_eq(r.title(), "Rival")


func test_club_trains_attributes_yearly() -> void:
	Work.do_option(state, careers, "club:chess")
	var before := state.player.get_attr("logic") * 1000 + int(state.player.attr_progress.get("logic", 0))
	school.on_year(state)
	var after := state.player.get_attr("logic") * 1000 + int(state.player.attr_progress.get("logic", 0))
	assert_gt(after, before)


func test_education_school_fields_round_trip() -> void:
	var e := state.education
	e.club = "band"
	e.title = "class_president"
	e.cheated_this_year = true
	e.people_stage = "secondary"
	var back := Education.from_dict(e.to_dict())
	assert_eq(back.club, "band")
	assert_eq(back.title, "class_president")
	assert_true(back.cheated_this_year)
	assert_eq(back.people_stage, "secondary")


func test_school_interactions() -> void:
	var interactions := Interactions.new()
	interactions.load_file("res://data/interactions.json")
	School.sync_people(state, people)
	var classmate := state.living(["classmate"])[0]
	var ids := interactions.available(state, classmate).map(
			func(a: Dictionary) -> String: return a["id"])
	assert_has(ids, "befriend")
	assert_has(ids, "study_together")
	assert_does_not_have(ids, "suck_up")
	var grades := state.education.grades
	interactions.perform(state, people, classmate, "study_together")
	assert_eq(state.education.grades, grades + 2)


func _action_ids() -> Array:
	return Work.actions(state, careers).map(func(a: Dictionary) -> String: return a["id"])
