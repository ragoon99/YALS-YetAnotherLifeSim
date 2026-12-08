extends GutTest
## Condition functions, effects and text placeholders for school and work.

var careers: Careers
var state: GameState


func before_all() -> void:
	careers = Careers.new()
	careers.load_files("res://tests/fixtures/careers.json", "res://tests/fixtures/majors.json")


func before_each() -> void:
	state = GameState.new_life(2, 2000)
	state.careers = careers
	state.player.first_name = "Kai"
	state.player.age = 30


func test_conditions_without_school_or_job() -> void:
	assert_true(Conditions.evaluate("not in_school() and school_stage() == ''", state))
	assert_true(Conditions.evaluate("not has_job() and career() == '' and job_level() == 0", state))
	assert_true(Conditions.evaluate("performance() == 0 and not retired()", state))
	assert_false(Conditions.evaluate("has_degree('bachelor')", state))


func test_conditions_with_school_and_job() -> void:
	state.education.stage = "university"
	state.education.grades = 77
	state.education.degrees.append("high_school")
	_hire("cashier")
	state.job.performance = 64
	assert_true(Conditions.evaluate(
			"in_school() and school_stage() == 'university' and grades() > 70", state))
	assert_true(Conditions.evaluate("has_degree('high_school') and not has_degree('law')", state))
	assert_true(Conditions.evaluate(
			"has_job() and career() == 'cashier' and job_level() == 1", state))
	assert_true(Conditions.evaluate("performance() >= 60", state))
	state.retired = true
	assert_true(Conditions.evaluate("retired()", state))


func test_new_functions_pass_validation() -> void:
	assert_eq(Conditions.validate("in_school() and grades() > 50 and has_degree('mba')"), "")
	assert_eq(Conditions.validate(
			"has_job() and career() == 'x' and job_level() > 1 and performance() < 30"), "")
	assert_eq(Conditions.validate("school_stage() == 'primary' or retired()"), "")


func test_grades_effect() -> void:
	state.education.stage = "secondary"
	state.education.grades = 95
	Effects.apply(state, {"grades": 10})
	assert_eq(state.education.grades, 100)
	Effects.apply(state, {"grades": -30})
	assert_eq(state.education.grades, 70)


func test_grades_effect_needs_school() -> void:
	Effects.apply(state, {"grades": 5})
	assert_push_error("needs the player in school")
	assert_eq(state.education.grades, 50)


func test_job_effects() -> void:
	_hire("clerk")
	Effects.apply(state, {"performance": 15})
	assert_eq(state.job.performance, 65)
	Effects.apply(state, {"fired": true})
	assert_null(state.job)
	Effects.apply(state, {"performance": 5})
	assert_push_error("needs the player to have a job")


func test_debt_effect_never_negative() -> void:
	Effects.apply(state, {"debt": 3000})
	assert_eq(state.debt, 3000)
	Effects.apply(state, {"debt": -5000})
	assert_eq(state.debt, 0)


func test_validate_new_effects() -> void:
	assert_eq(Effects.validate({"grades": -5}), "")
	assert_eq(Effects.validate({"performance": 10}), "")
	assert_eq(Effects.validate({"fired": true}), "")
	assert_eq(Effects.validate({"debt": 1000}), "")
	assert_ne(Effects.validate({"grades": "a lot"}), "")
	assert_ne(Effects.validate({"fired": false}), "")
	assert_ne(Effects.validate({"fired": "yes"}), "")
	assert_true(Effects.needs_school({"grades": 1}))
	assert_true(Effects.needs_job({"fired": true}))
	assert_true(Effects.needs_job({"performance": 1}))
	assert_false(Effects.needs_job({"debt": 1}) or Effects.needs_school({"debt": 1}))


func test_text_placeholders() -> void:
	state.education.major = "computer_science"
	_hire("clerk")
	var text := TextFormat.format(state, "{first_name} the {job_title} ({career}), {major} grad.")
	assert_eq(text, "Kai the Junior Clerk (Office Clerk), Computer Science grad.")


func test_text_placeholders_empty_without_job() -> void:
	assert_eq(TextFormat.format(state, "[{job_title}|{career}|{major}]"), "[||]")


func test_top_careers_placeholder() -> void:
	for attr: String in LifeConst.ATTRIBUTES:
		state.player.set_attr(attr, 20)
	state.player.set_attr("logic", 95)
	state.player.set_attr("perception", 95)
	state.player.set_attr("creativity", 95)
	var text := TextFormat.format(state, "Try: {top_careers}.")
	assert_string_starts_with(text, "Try: Software Engineer, ")
	assert_eq(text.count(","), 2)


func _hire(career_id: String) -> void:
	state.job = careers.hire(state, careers.get_career(career_id))
