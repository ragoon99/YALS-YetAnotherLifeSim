extends GutTest
## EducationSystem: enrollment, grades, graduation, university, grad school and tuition.

var careers: Careers
var state: GameState
var system: EducationSystem


func before_all() -> void:
	careers = Careers.new()
	careers.load_files("res://tests/fixtures/careers.json", "res://tests/fixtures/majors.json")


func before_each() -> void:
	state = GameState.new_life(7, 2000)
	state.careers = careers
	system = EducationSystem.new(careers)


func test_enrolls_in_primary_at_five() -> void:
	state.player.age = 4
	system.on_year(state)
	assert_eq(state.education.stage, "")
	state.player.age = 5
	system.on_year(state)
	assert_eq(state.education.stage, "primary")
	assert_eq(state.education.years_in_stage, 0)


func test_moves_to_secondary_at_twelve() -> void:
	state.education.stage = "primary"
	state.player.age = 11
	system.on_year(state)
	assert_eq(state.education.stage, "primary")
	state.player.age = 12
	system.on_year(state)
	assert_eq(state.education.stage, "secondary")


func test_grade_target_and_drift() -> void:
	_set_brains(80, 50)
	assert_eq(EducationSystem.grade_target(state), 68)
	state.education.grades = 40
	for i in 20:
		var g := EducationSystem.next_grades(state)
		assert_between(g, 40 + 8 - 5, 40 + 8 + 5, "moves 30% toward the target, ±5")
	state.education.studied_this_year = true
	assert_eq(EducationSystem.grade_target(state), 78)
	for i in 20:
		assert_between(EducationSystem.next_grades(state), 40 + 11 - 5, 40 + 11 + 5)


func test_grades_converge_over_years() -> void:
	_set_brains(90, 70)
	state.education.stage = "primary"
	state.education.grades = 20
	state.player.age = 5
	for i in 6:
		state.player.age += 1
		system.on_year(state)
	assert_gt(state.education.grades, 60)


func test_secondary_graduation_with_diploma() -> void:
	_set_brains(90, 60)
	state.education.stage = "secondary"
	state.education.grades = 70
	state.player.age = 18
	system.on_year(state)
	assert_eq(state.education.stage, "")
	assert_true(state.education.has_degree("high_school"))
	assert_string_contains(state.life_log[-1]["text"], "graduated")


func test_secondary_ends_without_diploma_on_low_grades() -> void:
	_set_brains(0, 0)
	state.education.stage = "secondary"
	state.education.grades = 10
	state.player.age = 18
	system.on_year(state)
	assert_eq(state.education.stage, "")
	assert_false(state.education.has_degree("high_school"))


func test_no_reenrollment_after_dropping_out() -> void:
	state.player.age = 17
	system.on_year(state)
	assert_eq(state.education.stage, "")


func test_acceptance_chance() -> void:
	assert_almost_eq(Work.acceptance_chance(90), 0.95, 0.001)
	assert_almost_eq(Work.acceptance_chance(65), 0.5, 0.001)
	assert_almost_eq(Work.acceptance_chance(20), 0.05, 0.001)


func test_university_acceptance_depends_on_grades() -> void:
	assert_gt(_accept_rate(95), 0.85)
	assert_lt(_accept_rate(20), 0.15)


func test_one_university_application_per_year() -> void:
	state.player.age = 18
	state.education.degrees.append("high_school")
	state.education.grades = 10
	assert_false(Work.options(state, careers, "university").is_empty())
	Work.do_option(state, careers, "uni:art")
	assert_true(Work.options(state, careers, "university").is_empty())
	CareerSystem.new(careers).on_year(state)
	assert_false(Work.options(state, careers, "university").is_empty(), "can reapply next year")


func test_tuition_adds_debt_and_bachelor_after_four_years() -> void:
	_set_brains(100, 100)
	_enroll_cs()
	assert_eq(state.debt, 24000, "first year charged on enrollment")
	for i in 3:
		state.player.age += 1
		system.on_year(state)
		assert_eq(state.education.stage, "university")
	assert_eq(state.debt, 96000)
	state.player.age += 1
	system.on_year(state)
	assert_eq(state.education.stage, "")
	assert_true(state.education.has_degree("bachelor"))
	assert_eq(state.education.major, "computer_science", "major is kept after graduating")
	assert_eq(state.debt, 96000)


func test_low_grades_repeat_final_year() -> void:
	_enroll_cs()
	_set_brains(0, 0)
	state.education.grades = 10
	for i in 4:
		state.player.age += 1
		system.on_year(state)
	assert_eq(state.education.stage, "university")
	assert_eq(state.education.years_in_stage, 4)
	assert_false(state.education.has_degree("bachelor"))
	assert_eq(state.debt, 5 * 24000)


func test_failing_final_year_too_often_expels() -> void:
	_enroll_cs()
	_set_brains(0, 0)
	state.education.grades = 10
	for i in EducationSystem.BACHELOR_YEARS + EducationSystem.MAX_REPEATS - 1:
		state.player.age += 1
		system.on_year(state)
	assert_eq(state.education.stage, "university", "still repeating")
	state.player.age += 1
	system.on_year(state)
	assert_false(state.education.in_school())
	assert_eq(state.education.major, "")
	assert_false(state.education.has_degree("bachelor"))
	assert_eq(state.debt, 6 * 24000, "4 years plus 2 repeats, nothing after expulsion")


func test_studying_gives_major_xp() -> void:
	_enroll_cs()
	var before := _perception_thousandths(state)
	Work.do_option(state, careers, "study")
	var after := _perception_thousandths(state)
	assert_gt(after, before)
	assert_true(state.education.studied_this_year)


func test_grad_school_needs_bachelor_and_min_grades() -> void:
	state.player.age = 22
	state.education.degrees.assign(["high_school"])
	state.education.grades = 90
	assert_false(Work.can_apply_grad_school(state, careers))
	state.education.degrees.append("bachelor")
	assert_true(Work.can_apply_grad_school(state, careers))
	state.education.grades = 65
	var ids := Work.options(state, careers, "grad_school").map(
			func(o: Dictionary) -> String: return o["id"])
	assert_eq(ids, ["grad:business_school"], "law needs 70")


func test_grad_school_awards_degree() -> void:
	_set_brains(100, 100)
	state.player.age = 22
	state.education.degrees.assign(["high_school", "bachelor"])
	state.education.grades = 90
	Work.do_option(state, careers, "grad:law_school")
	assert_eq(state.education.stage, "grad_school")
	assert_eq(state.debt, 45000)
	for i in 3:
		state.player.age += 1
		system.on_year(state)
	assert_true(state.education.has_degree("law"))
	assert_eq(state.education.stage, "")
	assert_eq(state.debt, 3 * 45000)


func _set_brains(smarts: int, logic: int) -> void:
	state.player.set_stat("smarts", smarts)
	state.player.set_attr("logic", logic)


func _accept_rate(grades: int) -> float:
	var accepted := 0
	for seed_value in 200:
		var s := GameState.new_life(seed_value, 2000)
		s.player.age = 18
		s.education.degrees.append("high_school")
		s.education.grades = grades
		Work.do_option(s, careers, "uni:computer_science")
		if s.education.stage == "university":
			accepted += 1
	return accepted / 200.0


func _enroll_cs() -> void:
	state.player.age = 18
	state.education.degrees.append("high_school")
	state.education.grades = 100
	Work.do_option(state, careers, "uni:computer_science")
	assert_eq(state.education.stage, "university")
	assert_eq(state.education.major, "computer_science")


# Perception level and XP progress as one comparable number.
func _perception_thousandths(gs: GameState) -> int:
	return gs.player.get_attr("perception") * 1000 + int(gs.player.attr_progress["perception"])
