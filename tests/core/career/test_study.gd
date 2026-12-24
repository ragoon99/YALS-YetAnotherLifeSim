extends GutTest
## Study: one tap a year, its surprises, the final exam, report cards and the scholarship.

var careers: Careers
var state: GameState
var system: EducationSystem


func before_all() -> void:
	careers = Careers.new()
	careers.load_files("res://data/careers.json", "res://data/majors.json")


func before_each() -> void:
	state = GameState.new_life(7, 2000)
	state.careers = careers
	state.player.age = 14
	state.education.stage = "secondary"
	state.education.grades = 60
	system = EducationSystem.new(careers)


func test_studying_raises_grades_at_once_and_only_once_a_year() -> void:
	assert_ne(Study.hit_books(state, careers, false), "")
	assert_eq(state.education.grades, 64)
	assert_eq(Study.hit_books(state, careers, false), "", "once a year")
	assert_eq(Study.finish_exam(state, careers, Study.report(state, 3)), "", "no exam after that")
	assert_eq(state.education.grades, 64)
	assert_eq(Study.row(state, careers), {"stamp": "Studied", "gain": 4, "final": false})
	assert_true(Study.options(state, careers).is_empty())
	system.on_year(state)
	assert_eq(Study.row(state, careers), {"stamp": "", "gain": 0, "final": false})


func test_gain_stops_at_a_hundred() -> void:
	state.education.grades = 98
	Study.hit_books(state, careers, false)
	assert_eq(state.education.grades, 100)
	assert_eq(state.education.study_gain, 2, "the row shows what really changed")


func test_surprises_come_about_one_year_in_four() -> void:
	var lev := _add("classmate", 40)
	var seen := {}
	for i in 2000:
		state.education.forget_studying()
		state.education.grades = 50
		lev.closeness = 40
		Study.hit_books(state, careers)
		var stamp := state.education.study_stamp
		seen[stamp] = int(seen.get(stamp, 0)) + 1
		assert_eq(state.education.grades, 58 if stamp == Study.CLICKED else 54)
		assert_eq(lev.closeness, 45 if stamp == Study.BUDDY else 40)
	assert_between(int(seen[Study.STUDIED]) / 2000.0, 0.70, 0.80)
	for stamp: String in Study.SURPRISES:
		assert_almost_eq(int(seen[stamp]) / 2000.0, float(Study.SURPRISES[stamp]), 0.03, stamp)


func test_no_study_buddy_without_classmates() -> void:
	for i in 300:
		state.education.forget_studying()
		Study.hit_books(state, careers)
		assert_ne(state.education.study_stamp, Study.BUDDY)


func test_final_year_is_the_one_that_ends_the_stage() -> void:
	# [stage, age, years in stage]
	for start: Array in [["primary", 5, 0], ["secondary", 12, 0], ["university", 18, 0],
			["grad_school", 23, 0]]:
		var e := state.education
		e.stage = start[0]
		state.player.age = start[1]
		e.years_in_stage = start[2]
		e.major = "math"
		e.program = "mba"
		for i in 10:
			e.grades = 100
			var last := Study.is_final_year(state, careers)
			state.player.age += 1
			system.on_year(state)
			assert_eq(e.stage != start[0], last, "%s, year %d" % [start[0], i + 1])
			if last:
				break


func test_repeating_the_final_year_brings_another_exam() -> void:
	var e := state.education
	e.stage = "university"
	e.major = "math"
	e.years_in_stage = 3
	e.grades = 10
	system.on_year(state)
	assert_eq(e.stage, "university", "failed")
	assert_true(Study.is_final_year(state, careers))


func test_final_year_offers_the_exam_or_the_books() -> void:
	state.player.age = 17
	var options := Study.options(state, careers)
	assert_eq(options.map(func(o: Dictionary) -> String: return o["id"]),
			["minigame:quiz:final", "books"])
	assert_string_contains(options[0]["hint"], "+12")
	assert_string_contains(options[0]["hint"], "half off university")
	assert_string_contains(Work.summary(state, careers)["kicker"], "the last one")
	for i in 50:
		state.education.forget_studying()
		Work.do_option(state, careers, "books")
		assert_eq(state.education.study_stamp, Study.STUDIED, "no surprises in a final year")
	state.education.stage = "primary"
	state.player.age = 11
	state.education.forget_studying()
	assert_false("university" in String(Study.options(state, careers)[0]["hint"]))


func test_exam_pays_per_right_answer_and_at_least_like_the_books() -> void:
	state.player.age = 17
	for pair: Array in [[0, 4], [1, 4], [2, 8], [3, 12]]:
		state.education.forget_studying()
		state.education.grades = 60
		var setup := Minigames.setup(_with_quiz(), Study.EXAM_OPTION)
		Minigames.finish(state, careers, Study.EXAM_OPTION, setup, {"score": pair[0]})
		assert_eq(state.education.grades, 60 + int(pair[1]), "%d right" % pair[0])
		assert_eq(Study.row(state, careers)["stamp"], "Exam %d/3" % pair[0])


func test_leaving_the_exam_counts_as_the_books() -> void:
	state.player.age = 17
	var setup := Minigames.setup(_with_quiz(), Study.EXAM_OPTION)
	assert_true(setup["leave"])
	Minigames.finish(state, careers, Study.EXAM_OPTION, setup, {"left": true})
	assert_eq(state.education.grades, 64)
	assert_eq(Study.row(state, careers)["stamp"], "Studied")
	assert_false(state.education.scholarship)


func test_one_hint_at_most() -> void:
	state.player.age = 17
	state.player.set_stat("smarts", 95)
	assert_eq(Minigames.setup(_with_quiz(), Study.EXAM_OPTION)["hints"], 1)
	state.player.set_stat("smarts", 20)
	assert_eq(Minigames.setup(state, Study.EXAM_OPTION)["hints"], 0)


func test_report_card_speaks_for_the_teacher_and_my_closest_parent() -> void:
	state.relations.clear()
	state.player.age = 17
	assert_eq(Study.report(state, 1)["from"], "The school writes")
	assert_eq(Study.report(state, 1)["says"], "", "nobody left to say it")
	var grandma := _add("grandmother", 90, 70)
	assert_eq(Study.report(state, 1)["says"], "Grandma says")
	_add("mother", 40, 45)
	var dad := _add("father", 60, 45)
	assert_eq(Study.report(state, 1)["says"], "Dad says", "the closer parent")
	var teacher := _add("teacher", 50, 45)
	assert_eq(Study.report(state, 1)["from"], School.teacher_name(teacher) + " writes")
	var card := Study.report(state, 3)
	assert_eq(card["closeness"], 3)
	Study.finish_exam(state, careers, card)
	assert_eq(dad.closeness, 63)
	assert_eq(grandma.closeness, 90)


func test_perfect_final_exam_halves_every_bachelor_year() -> void:
	state.player.age = 17
	assert_true(Study.report(state, 3)["scholarship"])
	assert_false(Study.report(state, 2)["scholarship"])
	Study.finish_exam(state, careers, Study.report(state, 3))
	assert_true(state.education.scholarship)
	assert_true(Education.from_dict(state.education.to_dict()).scholarship, "saved")
	state.education.stage = "university"
	state.education.major = "math"
	state.education.years_in_stage = 0
	state.education.grades = 100
	state.debt = 0
	system.on_year(state)
	assert_eq(state.debt, roundi(EducationSystem.tuition(state, 20000) * 0.5))
	var course: Dictionary = Courses.majors(state, careers)[1]
	assert_eq(course["fee"] * 2, course["full_fee"])
	state.education.stage = "grad_school"
	state.education.program = "mba"
	state.education.years_in_stage = 0
	state.debt = 0
	system.on_year(state)
	assert_eq(state.debt, EducationSystem.tuition(state, 60000), "not grad school")


func test_free_university_pays_the_scholarship_in_cash() -> void:
	state.player.age = 17
	state.bonuses = {"tuition_paid": true}
	var money := state.player.money
	var card := Study.report(state, 3)
	assert_false(card["scholarship"])
	assert_gt(int(card["grant"]), 0)
	assert_string_contains(Study.options(state, careers)[0]["hint"], "cash")
	Study.finish_exam(state, careers, card)
	assert_eq(state.player.money, money + int(card["grant"]))
	assert_false(state.education.scholarship)


func test_repeating_the_last_year_gives_no_second_prize() -> void:
	state.player.age = 17
	for free: bool in [true, false]:
		state.bonuses = {"tuition_paid": free}
		state.education.exam_prize = false
		state.education.forget_studying()
		Study.finish_exam(state, careers, Study.report(state, 3))
		state.education = Education.from_dict(state.education.to_dict())
		state.education.forget_studying()
		var money := state.player.money
		var card := Study.report(state, 3)
		assert_eq(card["prize"], "")
		assert_eq(String(Study.options(state, careers)[0]["hint"]).count("\n"), 0)
		Study.finish_exam(state, careers, card)
		assert_eq(state.player.money, money)
		assert_eq(state.education.scholarship, not free)


func test_only_secondary_school_gives_a_scholarship() -> void:
	for stage: String in ["primary", "university", "grad_school"]:
		state.education.stage = stage
		var card := Study.report(state, 3)
		assert_false(card["scholarship"], stage)
		assert_eq(card["grant"], 0, stage)


func test_old_save_shows_a_plain_stamp() -> void:
	var saved := state.education.to_dict()
	saved["studied_this_year"] = true
	saved.erase("study_stamp")
	saved.erase("study_gain")
	saved.erase("scholarship")
	state.education = Education.from_dict(saved)
	assert_eq(Study.row(state, careers), {"stamp": "Studied", "gain": 0, "final": false})


func test_courses_come_in_groups_with_real_pay() -> void:
	var courses := Courses.majors(state, careers)
	assert_eq(courses.size(), careers.majors.size())
	var groups: Array = []
	for course in courses:
		if groups.is_empty() or groups[-1] != course["group"]:
			groups.append(course["group"])
	assert_eq(groups, ["Sciences", "People and business", "Arts"])
	var nursing: Dictionary = courses.filter(
			func(c: Dictionary) -> bool: return c["course"] == "nursing")[0]
	assert_eq(nursing["leads"], "Nurse")
	var jobs: Array = nursing["jobs"]
	assert_eq(jobs.map(func(j: Dictionary) -> String: return j["name"]), ["Nurse", "Politician"])
	var nurse := careers.get_career("nurse")
	assert_eq(jobs[0]["salary"],
			Careers.local_salary(state, nurse, 1, Careers.player_fit(state, nurse)))
	assert_eq(courses[0]["leads"], "Software Engineer and 1 more")


func _add(kind: String, closeness: int, age := 14) -> Relationship:
	var person := LifeCharacter.new()
	person.id = 9000 + state.relations.size()
	person.age = age
	person.first_name = "Lev"
	person.last_name = "Novak"
	var r := Relationship.new()
	r.person = person
	r.kind = kind
	r.closeness = closeness
	state.relations.append(r)
	return r


func _with_quiz() -> GameState:
	if state.quiz_data == null:
		state.quiz_data = Quiz.new()
		state.quiz_data.load_file("res://data/quiz.json")
	return state
