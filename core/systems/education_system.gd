class_name EducationSystem
extends LifeSystem
## Yearly schooling: enrollment, grades, study XP, tuition and graduation.

const PRIMARY_AGE := 5
const SECONDARY_AGE := 12
const SECONDARY_END_AGE := 18
const DIPLOMA_GRADES := 35
const PASS_GRADES := 50
## Graduating a degree with grades at or above this sets the "honors" flag.
const HONORS_GRADES := 85
const BACHELOR_YEARS := 4
## Failed final years allowed before the school expels the student.
const MAX_REPEATS := 2
## Grades move this share of the way toward the target each year.
const GRADE_PULL := 0.3
const GRADE_NOISE := 5
## XP per year of study for each of the major's or program's attributes.
const YEARLY_STUDY_XP := 2.0

var careers: Careers
## Makes classmates and teachers (see School). Null in tests that don't need them.
var people: People


func _init(career_data: Careers, people_factory: People = null) -> void:
	careers = career_data
	people = people_factory


func on_year(state: GameState) -> void:
	var e := state.education
	if state.school_data != null:
		state.school_data.on_year(state)
	if e.in_school():
		_finish_school_year(state)
	elif state.player.age == PRIMARY_AGE and e.degrees.is_empty():
		e.stage = "primary"
		e.years_in_stage = 0
		state.log_entry(TextFormat.line("I started primary school. Nap time is over."))
	if people != null:
		School.sync_people(state, people)


func money_part() -> String:
	return "study"


## Where grades head this year: 0.6 * Smarts + 0.4 * Logic, plus a bonus for a
## teacher who likes the player (or minus one who doesn't). Studying adds to grades at once (Study).
static func grade_target(state: GameState) -> int:
	var p := state.player
	var target := 0.6 * p.get_stat("smarts") + 0.4 * p.get_attr("logic")
	var bonus := Bonuses.whole(state.bonuses, "grades")
	return roundi(target) + bonus + School.teacher_bonus(state)


static func next_grades(state: GameState) -> int:
	var e := state.education
	var drift := roundi((grade_target(state) - e.grades) * GRADE_PULL)
	return clampi(e.grades + drift + state.rng.randi_range(-GRADE_NOISE, GRADE_NOISE), 0, 100)


## Attributes trained by the current major or grad program (Logic in primary/secondary).
static func study_attrs(careers: Careers, e: Education) -> Array[String]:
	var raw: Array = ["logic"]
	match e.stage:
		"university":
			raw = careers.get_major(e.major).get("attrs", [])
		"grad_school":
			raw = careers.get_program(e.program).get("attrs", [])
	var out: Array[String] = []
	for attr: Variant in raw:
		out.append(String(attr))
	return out


## A year of tuition in the player's country (data prices are for the default country);
## 0 with the "tuition_paid" bonus.
static func tuition(state: GameState, base: int) -> int:
	if Bonuses.flag(state.bonuses, "tuition_paid"):
		return 0
	return roundi(base * Countries.factor(state, "tuition"))


## How long a degree takes me: a year less with Bookworm.
static func degree_years(state: GameState, years: int) -> int:
	return maxi(1, years - 1) if Perks.has(state, "bookworm") else years


func _finish_school_year(state: GameState) -> void:
	var e := state.education
	e.grades = next_grades(state)
	e.years_in_stage += 1
	if e.stage in ["university", "grad_school"]:
		for attr: String in study_attrs(careers, e):
			var xp := YEARLY_STUDY_XP * Bonuses.xp_multiplier(state.bonuses, "study")
			Attributes.add_xp(state.player, attr, xp)
	e.forget_studying()
	match e.stage:
		"primary":
			if state.player.age >= SECONDARY_AGE:
				e.stage = "secondary"
				e.years_in_stage = 0
				state.log_entry(TextFormat.line(
						"I started secondary school. " +
						"The lockers are bigger and so are the bullies."))
		"secondary":
			if state.player.age >= SECONDARY_END_AGE:
				_finish_secondary(state)
		"university":
			var major := careers.get_major(e.major)
			_advance_degree(state, degree_years(state, BACHELOR_YEARS), "bachelor",
					Study.bachelor_fee(state, int(major.get("tuition", 0))))
		"grad_school":
			var program := careers.get_program(e.program)
			_advance_degree(state, degree_years(state, int(program.get("years", 3))),
					String(program.get("degree", "")),
					tuition(state, int(program.get("tuition", 0))))


func _finish_secondary(state: GameState) -> void:
	var e := state.education
	e.stage = ""
	e.years_in_stage = 0
	if e.grades >= DIPLOMA_GRADES:
		e.add_degree("high_school")
		BigMoments.tell(state, "graduated", TextFormat.line(
				"I graduated from secondary school. Mom cried. I think from relief."),
				{"name": TextFormat.line("Graduated"), "sub": Work.degree_name("high_school")})
	else:
		state.player.add_stat("happiness", -5)
		state.log_entry(TextFormat.line(
				"I finished secondary school without a diploma. " +
				"The diploma and I just weren't a good fit."))


## Graduates after `years` with passing grades; otherwise adds the next year's fee
## to the student debt.
## Low final grades repeat the final year (years_in_stage keeps counting), up to MAX_REPEATS.
func _advance_degree(state: GameState, years: int, degree: String, fee: int) -> void:
	var e := state.education
	if e.years_in_stage < years:
		state.debt += fee
		Ledger.move(state, "study", -fee)
		return
	if e.grades < PASS_GRADES:
		if e.years_in_stage - years >= MAX_REPEATS + Bonuses.whole(state.bonuses, "extra_repeats"):
			_expel(state)
			return
		state.debt += fee
		Ledger.move(state, "study", -fee)
		state.player.add_stat("happiness", -4)
		state.log_entry(TextFormat.line(
				"I failed my final year and have to repeat it. Tuition, however, did not fail."))
		return
	e.add_degree(degree)
	if e.grades >= HONORS_GRADES:
		state.player.flags["honors"] = true
	e.stage = ""
	e.program = ""
	e.years_in_stage = 0
	BigMoments.tell(state, "graduated",
			TextFormat.line("I graduated: %s! Now to find out what it's for.") % Work.degree_name(degree),
			{"name": TextFormat.line("Graduated"), "sub": Work.degree_name(degree),
			"chips": BigMoments.feel(state, 6)})


func _expel(state: GameState) -> void:
	var e := state.education
	if e.stage == "university":
		e.major = ""
	e.stage = ""
	e.program = ""
	e.years_in_stage = 0
	state.player.add_stat("happiness", -8)
	state.log_entry(TextFormat.line(
			"I failed my final year once too often and got expelled. Politely, then not."))
