extends GutTest
## Careers data, eligibility, listings, salaries, and CareerSystem promotion/firing.

var careers: Careers
var state: GameState


func before_all() -> void:
	careers = Careers.new()
	careers.load_files("res://tests/fixtures/careers.json", "res://tests/fixtures/majors.json")


func before_each() -> void:
	state = GameState.new_life(3, 2000)
	state.careers = careers
	state.player.age = 25


func test_loads_fixture_data() -> void:
	assert_eq(careers.careers.size(), 5)
	assert_eq(careers.majors.size(), 2)
	assert_eq(careers.grad_programs.size(), 2)
	assert_eq(careers.career_name("clerk"), "Office Clerk")


func test_missing_files_leave_lists_empty() -> void:
	var empty := Careers.new()
	empty.load_files("res://tests/fixtures/nope.json", "res://tests/fixtures/nope2.json")
	assert_push_error("nope.json")
	assert_push_error("nope2.json")
	assert_true(empty.careers.is_empty())
	assert_true(empty.majors.is_empty())


func test_eligibility_by_education() -> void:
	assert_eq(_listed_ids().has("clerk"), true)
	assert_true(_listed_ids().has("athlete"), "no requirement")
	assert_false(_listed_ids().has("software_engineer"))
	state.education.degrees.assign(["high_school", "bachelor"])
	state.education.major = "art"
	assert_false(_listed_ids().has("software_engineer"), "wrong major")
	state.education.major = "computer_science"
	assert_true(_listed_ids().has("software_engineer"))
	assert_false(_listed_ids().has("lawyer"))
	state.education.degrees.append("law")
	assert_true(_listed_ids().has("lawyer"))
	state.player.age = 23
	assert_false(_listed_ids().has("lawyer"), "min_age")


func test_teens_and_students_get_part_time_only() -> void:
	state.player.age = 13
	assert_eq(_listed_ids(), [])
	state.player.age = 15
	state.education.stage = "secondary"
	assert_eq(_listed_ids(), ["cashier"])
	state.player.age = 20
	state.education.stage = "university"
	assert_eq(_listed_ids(), ["cashier"])


func test_current_career_not_listed() -> void:
	state.job = careers.hire(state, careers.get_career("clerk"))
	assert_false(_listed_ids().has("clerk"))


func test_listings_sorted_by_fit_with_stars() -> void:
	_set_attrs(30)
	state.player.set_attr("strength", 90)
	state.player.set_attr("agility", 90)
	var list := careers.listings(state)
	assert_eq(list[0]["career"]["id"], "athlete")
	for i in list.size() - 1:
		assert_gte(int(list[i]["fit"]), int(list[i + 1]["fit"]))
	for l in list:
		assert_eq(l["stars"], Attributes.fit_stars(l["fit"]))


func test_top_careers_ignores_requirements_and_part_time() -> void:
	_set_attrs(20)
	state.player.set_attr("logic", 95)
	state.player.set_attr("perception", 95)
	state.player.set_attr("creativity", 95)
	var top := careers.top_careers(state.player)
	assert_eq(top.size(), 3)
	assert_eq(top[0]["id"], "software_engineer")
	for c in top:
		assert_false(c.get("part_time", false))
	assert_string_contains(careers.top_career_names(state.player), "Software Engineer, ")


func test_salary_fit_bonus() -> void:
	var se := careers.get_career("software_engineer")
	assert_eq(Careers.salary(se, 1, 50), 62000)
	assert_eq(Careers.salary(se, 1, 30), 62000, "no penalty below 50")
	assert_eq(Careers.salary(se, 1, 90), 74400, "+20% at fit 90")
	assert_eq(Careers.salary(se, 2, 70), 93500)
	assert_eq(Careers.salary(se, 9, 50), 160000, "level is clamped")


func test_hire_chance() -> void:
	assert_almost_eq(Careers.hire_chance(0), 0.25, 0.001)
	assert_almost_eq(Careers.hire_chance(100), 0.85, 0.001)


func test_hiring_through_work() -> void:
	_set_attrs(80)
	var hired := 0
	for seed_value in 100:
		var s := GameState.new_life(seed_value, 2000)
		s.player.age = 25
		for attr: String in LifeConst.ATTRIBUTES:
			s.player.set_attr(attr, 80)
		Work.do_option(s, careers, "job:clerk")
		if s.job != null:
			hired += 1
			assert_eq(s.job.career_id, "clerk")
			assert_eq(s.job.level, 1)
			assert_eq(s.job.salary, Careers.salary(careers.get_career("clerk"), 1, 80))
		assert_true("job:clerk" in s.applications)
	assert_between(hired, 60, 95, "hire chance 0.73 at fit 80")


func test_applying_twice_in_a_year_is_blocked() -> void:
	Work.do_option(state, careers, "job:athlete")
	var ids := Work.options(state, careers, "find_job").map(
			func(o: Dictionary) -> String: return o["id"])
	assert_false(ids.has("job:athlete"))


func test_find_a_job_says_why_the_list_is_empty() -> void:
	var nobody := Careers.new()
	assert_string_contains(Work.prompt(state, nobody, "find_job"), "Nobody is hiring")
	for listing in careers.listings(state):
		state.applications.append("job:" + String((listing["career"] as Dictionary)["id"]))
	assert_string_contains(Work.prompt(state, careers, "find_job"), "applied for every job")


func test_ineligible_job_is_rejected() -> void:
	assert_eq(Work.do_option(state, careers, "job:lawyer"), "")
	assert_push_error("not eligible")
	assert_null(state.job)


func test_promotion_years_by_fit() -> void:
	assert_eq(CareerSystem.promotion_years(70), 2)
	assert_eq(CareerSystem.promotion_years(69), 3)
	assert_eq(CareerSystem.promotion_years(40), 3)
	assert_eq(CareerSystem.promotion_years(39), 4)


func test_can_promote_rules() -> void:
	var job := Job.new()
	job.performance = 80
	job.years_in_level = 2
	assert_true(CareerSystem.can_promote(job, 75, 3))
	assert_false(CareerSystem.can_promote(job, 50, 3), "fit 50 needs 3 years")
	job.performance = 79
	assert_false(CareerSystem.can_promote(job, 75, 3))
	job.performance = 90
	job.level = 3
	assert_false(CareerSystem.can_promote(job, 75, 3), "already top level")


func test_boom_raises_and_recession_freeze() -> void:
	_set_attrs(50)
	state.job = careers.hire(state, careers.get_career("clerk"))
	state.job.performance = 60
	var base := state.job.salary
	state.world.set_phase(World.BOOM)
	CareerSystem.new(careers).on_year(state)
	assert_eq(state.job.salary, roundi(base * 1.03))
	assert_string_contains(state.life_log[-1]["text"], "raise")
	var raised := state.job.salary
	state.world.set_phase(World.RECESSION)
	state.job.performance = 60
	# Layoffs are random: try until the job survives the year.
	for i in 50:
		if state.job == null:
			state.job = careers.hire(state, careers.get_career("clerk"))
			state.job.salary = raised
		CareerSystem.new(careers).on_year(state)
		if state.job != null:
			break
	assert_eq(state.job.salary, raised, "pay is frozen")


func test_recession_layoff_pays_severance() -> void:
	_set_attrs(50)
	state.world.set_phase(World.RECESSION)
	# Layoffs are random: try until one happens.
	for i in 500:
		state.job = careers.hire(state, careers.get_career("clerk"))
		state.job.performance = 60
		var salary := state.job.salary
		var money := state.player.money
		CareerSystem.new(careers).on_year(state)
		if state.job == null:
			assert_eq(state.player.money - money, roundi(salary * CareerSystem.SEVERANCE_SHARE))
			assert_string_contains(state.life_log[-1]["text"], "severance")
			return
	fail_test("no layoff in 500 recession years")


func test_promotion_never_cuts_pay() -> void:
	_set_attrs(80)
	state.job = careers.hire(state, careers.get_career("clerk"))
	state.job.performance = 95
	state.job.years_in_level = 1
	state.job.salary = 10_000_000
	CareerSystem.new(careers).on_year(state)
	assert_eq(state.job.level, 2)
	assert_eq(state.job.salary, 10_000_000)


func test_yearly_promotion() -> void:
	_set_attrs(80)
	state.job = careers.hire(state, careers.get_career("clerk"))
	state.job.performance = 95
	state.job.years_in_level = 1
	CareerSystem.new(careers).on_year(state)
	assert_eq(state.job.level, 2)
	assert_eq(state.job.performance, 60)
	assert_eq(state.job.years_in_level, 0)
	assert_eq(state.job.salary, Careers.salary(careers.get_career("clerk"), 2, 80))
	assert_string_contains(state.life_log[-1]["text"], "Clerk")


func test_all_in_adds_performance() -> void:
	_set_attrs(50)
	var a := GameState.new_life(9, 2000)
	var b := GameState.new_life(9, 2000)
	for s: GameState in [a, b]:
		s.player.age = 30
		for attr: String in LifeConst.ATTRIBUTES:
			s.player.set_attr(attr, 50)
		s.job = careers.hire(s, careers.get_career("clerk"))
	b.job.style = Job.ALL_IN
	var system := CareerSystem.new(careers)
	system.on_year(a)
	system.on_year(b)
	assert_eq(b.job.performance - a.job.performance, int(CareerSystem.STYLES[Job.ALL_IN]["performance"])
			- int(CareerSystem.STYLES[Job.STEADY]["performance"]))
	assert_eq(b.job.style, Job.ALL_IN, "kept until changed")


func test_low_performance_gets_fired_about_half_the_time() -> void:
	var fired := 0
	var system := CareerSystem.new(careers)
	for seed_value in 200:
		var s := GameState.new_life(seed_value, 2000)
		s.player.age = 30
		for attr: String in LifeConst.ATTRIBUTES:
			s.player.set_attr(attr, 0)
		s.job = careers.hire(s, careers.get_career("clerk"))
		s.job.performance = 0
		system.on_year(s)
		if s.job == null:
			fired += 1
	assert_between(fired, 70, 130)


func test_good_performance_never_fired() -> void:
	var system := CareerSystem.new(careers)
	_set_attrs(60)
	state.job = careers.hire(state, careers.get_career("clerk"))
	for i in 20:
		state.job.performance = 50
		system.on_year(state)
		assert_not_null(state.job)


func test_work_xp_goes_to_top_attributes() -> void:
	assert_eq(CareerSystem.top_attributes(careers.get_career("software_engineer"), 2),
			["logic", "creativity"] as Array[String])
	assert_eq(CareerSystem.top_attributes(careers.get_career("athlete"), 2),
			["agility", "strength"] as Array[String], "looks is a stat")


func _listed_ids() -> Array:
	return careers.listings(state).map(func(l: Dictionary) -> String: return l["career"]["id"])


func _set_attrs(value: int) -> void:
	for attr: String in LifeConst.ATTRIBUTES:
		state.player.set_attr(attr, value)
