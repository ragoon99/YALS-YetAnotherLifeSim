class_name Work
extends RefCounted
## School and job actions for the Work tab. Same shape as Activities:
## actions() -> options() -> do_option() returns the result text.

const MIN_SCHOOL_AGE := 5
const DROP_OUT_AGE := 16
const MIN_WORK_AGE := 14
const UNIVERSITY_AGE := 17
const RETIRE_AGE := 60
const STUDY_XP := 1.5
const SKIP_CLASS_GRADES := -3
const STAGE_NAMES := {
	"primary": "Primary school",
	"secondary": "Secondary school",
	"university": "University",
	"grad_school": "Grad school",
}
const DEGREE_NAMES := {
	"high_school": "High school diploma",
	"bachelor": "Bachelor's degree",
	"law": "Law degree",
	"medical": "Medical degree",
	"mba": "MBA",
}


## {"title": String, "lines": Array[String]} describing school and job. The Work page's card
## also gets "kicker" (career or school year), "figure_label"/"figure" (salary or grades,
## "" for none), "meter_label"/"meter" (performance or grades 0-100, -1 for none) and "notes"
## (the lines those don't cover). "tab" names the tab for the player's stage (School, Studies,
## Work, Retired); "side_job" ({"title", "pay", "performance"}) is a job held while in school,
## shown in its own card. "school": true while school leads the tab (Education first).
static func summary(state: GameState, careers: Careers) -> Dictionary:
	var e := state.education
	var job := state.job
	var lines: Array[String] = []
	var notes: Array[String] = []
	var title := ""
	var card := {"kicker": "", "figure_label": "", "figure": "", "meter_label": "", "meter": -1}
	if e.in_school():
		title = _school_name(e, careers)
		lines.append(TextFormat.line("Grades: %d/100") % e.grades)
		lines.append(TextFormat.line("Year %d") % (e.years_in_stage + 1))
		card["kicker"] = TextFormat.line("Year %d") % (e.years_in_stage + 1)
		card["meter_label"] = TextFormat.line("Grades")
		card["meter"] = e.grades
	if job != null:
		var job_title := TextFormat.line("%s at level %d") % [careers.title(job), job.level]
		if title.is_empty():
			title = careers.title(job)
			lines.append(job_title)
			card["kicker"] = careers.career_name(job.career_id)
			card["figure_label"] = TextFormat.line("Salary")
			card["figure"] = TextFormat.money(job.salary)
			card["meter_label"] = TextFormat.line("Performance")
			card["meter"] = job.performance
		else:
			lines.append(job_title)
			card["side_job"] = {
				"title": careers.title(job),
				"pay": TextFormat.line("%s a year") % TextFormat.money(job.salary),
				"performance": job.performance,
			}
		lines.append(TextFormat.line("Career: %s") % careers.career_name(job.career_id))
		lines.append(TextFormat.line("Salary: %s a year") % TextFormat.money(job.salary))
		lines.append(TextFormat.line("Performance: %d/100") % job.performance)
	var legal := state.legal
	if legal.in_prison():
		if not title.is_empty():
			lines.insert(0, title)
			notes.insert(0, title)
		title = TextFormat.line("On death row") if legal.death_row \
				else TextFormat.line("In prison, %d years left") % legal.prison_years
	if title.is_empty():
		if state.retired:
			title = TextFormat.line("Retired")
		elif state.player.age < MIN_SCHOOL_AGE:
			title = TextFormat.line("Too young for school")
		else:
			title = TextFormat.line("Unemployed")
	if state.retired:
		lines.append(TextFormat.line("Pension: %s a year") % TextFormat.money(state.pension))
		card["figure_label"] = TextFormat.line("Pension")
		card["figure"] = TextFormat.money(state.pension)
	if not e.degrees.is_empty():
		var names := PackedStringArray()
		for d in e.degrees:
			names.append(degree_name(d))
		lines.append(TextFormat.line("Education: %s") % ", ".join(names))
		notes.append(lines[-1])
	if state.debt > 0:
		lines.append(TextFormat.line("Student debt: %s") % TextFormat.money(state.debt))
		notes.append(lines[-1])
	var out := {"title": title, "lines": lines, "notes": notes, "tab": tab_label(state),
			"school": e.in_school() or (state.player.age < MIN_WORK_AGE and e.degrees.is_empty())}
	out.merge(card)
	return out


## The Work tab's name for the player's stage: School (until school ends, including before it
## starts), Studies (university and grad school), Retired, or Work.
static func tab_label(state: GameState) -> String:
	var e := state.education
	if e.in_school():
		return TextFormat.line("Studies") if e.stage in ["university", "grad_school"] \
				else TextFormat.line("School")
	if state.retired:
		return TextFormat.line("Retired")
	if state.player.age < MIN_WORK_AGE and e.degrees.is_empty():
		return TextFormat.line("School")
	return TextFormat.line("Work")


## [{"id", "label"}] actions available right now.
static func actions(state: GameState, careers: Careers) -> Array[Dictionary]:
	var age := state.player.age
	var e := state.education
	var out: Array[Dictionary] = []
	if state.legal.in_prison():
		return out
	if e.in_school():
		if not e.studied_this_year:
			out.append({"id": "study", "label": TextFormat.line("Study harder")})
		out.append({"id": "skip_class", "label": TextFormat.line("Skip class")})
		var can_drop_out := e.stage in ["university", "grad_school"] \
				or (e.stage == "secondary" and age >= DROP_OUT_AGE)
		if can_drop_out:
			out.append({"id": "drop_out", "label": TextFormat.line("Drop out")})
	if can_apply_university(state):
		out.append({"id": "university", "label": TextFormat.line("Apply to university")})
	if can_apply_grad_school(state, careers):
		out.append({"id": "grad_school", "label": TextFormat.line("Apply to grad school")})
	if age >= MIN_WORK_AGE and not state.retired:
		out.append({"id": "find_job", "label": TextFormat.line("Find a job")})
	if state.job != null:
		if not state.job.worked_hard_this_year:
			out.append({"id": "work_hard", "label": TextFormat.line("Work hard")})
		out.append({"id": "quit", "label": TextFormat.line("Quit my job")})
		if age >= RETIRE_AGE:
			out.append({"id": "retire", "label": TextFormat.line("Retire")})
	return out


## [{"id", "label"}] options for one action.
static func options(state: GameState, careers: Careers, action_id: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	match action_id:
		"study":
			out.append({"id": "study", "label": TextFormat.line("Hit the books")})
			out.append({"id": "minigame:quiz:study",
					"label": TextFormat.line("Take a practice exam (play)")})
		"skip_class":
			out.append({"id": "skip_class", "label": TextFormat.line("Ditch class")})
		"drop_out":
			out.append({"id": "drop_out", "label": TextFormat.line("Walk out for good")})
		"university":
			if "uni" not in state.applications:
				for major in careers.majors:
					var label := TextFormat.line("%s · %s/yr") % [
						careers.major_name(major["id"]),
						TextFormat.money(EducationSystem.tuition(state,
							int(major.get("tuition", 0)))),
					]
					out.append({"id": "uni:" + String(major["id"]), "label": label})
				if not Minigames.took_entrance_exam(state):
					out.append({"id": "minigame:quiz:entrance",
							"label": TextFormat.line("Take the entrance exam first (play)")})
		"grad_school":
			if "grad" not in state.applications:
				for program in _open_programs(state, careers):
					var label := TextFormat.line("%s · %s/yr") % [
						careers.program_name(program["id"]),
						TextFormat.money(EducationSystem.tuition(state,
							int(program.get("tuition", 0)))),
					]
					out.append({"id": "grad:" + String(program["id"]), "label": label})
		"find_job":
			for listing in careers.listings(state):
				var career: Dictionary = listing["career"]
				if "job:" + String(career["id"]) in state.applications:
					continue
				var levels: Array = career.get("levels", [])
				var label := "%s · %s · %s" % [
					TextFormat.line(String(levels[0]["title"])),
					TextFormat.money(listing["salary"]),
					stars(listing["stars"]),
				]
				out.append({"id": "job:" + String(career["id"]), "label": label})
		"work_hard":
			out.append({"id": "work_hard", "label": TextFormat.line("Put in the extra hours")})
		"quit":
			out.append({"id": "quit", "label": TextFormat.line("Hand in my notice")})
		"retire":
			var pension := TextFormat.money(FinanceSystem.pension_for(state.job.salary))
			out.append({
				"id": "retire",
				"label": TextFormat.line("Retire with a pension of %s a year") % pension,
			})
	return out


## Short description shown above the options.
static func prompt(state: GameState, careers: Careers, action_id: String) -> String:
	match action_id:
		"study":
			return TextFormat.line(
					"My grades are %d/100. They could be worse. They could also be better."
			) % state.education.grades
		"skip_class":
			return TextFormat.line("The sun is out and the teacher is boring.")
		"drop_out":
			return TextFormat.line(
					"Leave school for good? Some billionaires did. " +
					"Most dropouts aren't billionaires."
			)
		"university":
			if "uni" in state.applications:
				return TextFormat.line(
						"I already applied this year. " +
						"The admissions office has stopped answering my calls."
				)
			var grades := state.education.grades
			return TextFormat.line(
					"With grades of %d/100, my odds of getting in are about %d%%."
			) % [
				grades,
				roundi(100.0 * university_chance(state)),
			]
		"grad_school":
			if "grad" in state.applications:
				return TextFormat.line("I already applied this year.")
			if _open_programs(state, careers).is_empty():
				return TextFormat.line(
						"My grades of %d/100 don't meet any program's minimum."
				) % state.education.grades
			return TextFormat.line("More school, more debt, more letters after my name.")
		"find_job":
			if state.education.in_school():
				return TextFormat.line("Only part-time work fits around school.")
			return TextFormat.line("Stars show how well each job suits me.")
		"work_hard":
			return TextFormat.line(
					"My performance is %d/100. The boss is watching. Probably."
			) % state.job.performance
		"quit":
			return TextFormat.line(
					"Quit as %s? There's no severance for dramatic exits."
			) % careers.title(state.job)
		"retire":
			return TextFormat.line("Time to trade the office for a garden and strong opinions.")
	return ""


static func do_option(state: GameState, careers: Careers, option_id: String) -> String:
	if option_id.begins_with("uni:"):
		return _apply_university(state, careers, option_id.trim_prefix("uni:"))
	if option_id.begins_with("grad:"):
		return _apply_grad_school(state, careers, option_id.trim_prefix("grad:"))
	if option_id.begins_with("job:"):
		return _apply_job(state, careers, option_id.trim_prefix("job:"))
	var needs_job := option_id in ["work_hard", "quit", "retire"]
	var needs_school := option_id in ["study", "skip_class", "drop_out"]
	if (needs_job and state.job == null) or (needs_school and not state.education.in_school()):
		push_error("Work: %s isn't available now" % option_id)
		return ""
	match option_id:
		"study":
			return _study(state, careers)
		"skip_class":
			return _skip_class(state)
		"drop_out":
			return _drop_out(state)
		"work_hard":
			return _work_hard(state)
		"quit":
			return _quit(state, careers)
		"retire":
			return _retire(state)
	push_error("Work: unknown option " + option_id)
	return ""


static func can_apply_university(state: GameState) -> bool:
	var e := state.education
	return state.player.age >= UNIVERSITY_AGE and e.has_degree("high_school") \
			and not e.has_degree("bachelor") and e.stage not in ["university", "grad_school"]


static func can_apply_grad_school(state: GameState, careers: Careers) -> bool:
	var e := state.education
	if not e.has_degree("bachelor") or e.in_school():
		return false
	for program in careers.grad_programs:
		if not e.has_degree(String(program.get("degree", ""))):
			return true
	return false


## acceptance_chance plus this year's entrance exam result.
static func university_chance(state: GameState) -> float:
	return clampf(acceptance_chance(state.education.grades) + Minigames.entrance_bonus(state),
			0.05, 0.95)


static func acceptance_chance(grades: int) -> float:
	return clampf((grades - 40) / 50.0, 0.05, 0.95)


## "★★★☆☆" for 3 stars.
static func stars(count: int) -> String:
	return "★".repeat(count) + "☆".repeat(5 - count)


static func degree_name(id: String) -> String:
	return TextFormat.line(String(DEGREE_NAMES.get(id, id)))


static func _school_name(e: Education, careers: Careers) -> String:
	match e.stage:
		"university":
			return TextFormat.line("University · %s") % careers.major_name(e.major)
		"grad_school":
			return careers.program_name(e.program)
	return TextFormat.line(String(STAGE_NAMES.get(e.stage, e.stage)))


## Grad programs the player qualifies for and hasn't finished.
static func _open_programs(state: GameState, careers: Careers) -> Array[Dictionary]:
	var e := state.education
	var out: Array[Dictionary] = []
	for program in careers.grad_programs:
		var unfinished := not e.has_degree(String(program.get("degree", "")))
		if unfinished and e.grades >= int(program.get("min_grades", 0)):
			out.append(program)
	return out


static func _study(state: GameState, careers: Careers) -> String:
	var e := state.education
	e.studied_this_year = true
	for attr: String in EducationSystem.study_attrs(careers, e):
		var xp := STUDY_XP * Bonuses.xp_multiplier(state.bonuses, "study")
		Attributes.add_xp(state.player, attr, xp)
	return TextFormat.line("I studied like my future depended on it. Apparently it does.")


static func _skip_class(state: GameState) -> String:
	var e := state.education
	e.grades = clampi(e.grades + SKIP_CLASS_GRADES, 0, 100)
	state.player.add_stat("happiness", 2)
	return TextFormat.line("I skipped class. Best day ever, until report cards.")


static func _drop_out(state: GameState) -> String:
	var e := state.education
	if e.stage == "university":
		e.major = ""
	e.stage = ""
	e.program = ""
	e.years_in_stage = 0
	e.studied_this_year = false
	state.player.add_stat("happiness", 3)
	return TextFormat.line("I dropped out. Freedom smells a lot like uncertainty.")


static func _apply_university(state: GameState, careers: Careers, major_id: String) -> String:
	var major := careers.get_major(major_id)
	if major.is_empty() or not can_apply_university(state):
		push_error("Work: can't apply to university for " + major_id)
		return ""
	state.applications.append("uni")
	if not state.rng.chance(university_chance(state)):
		state.player.add_stat("happiness", -5)
		return TextFormat.line("Every university rejected me. Their loss. Mostly mine.")
	var text := TextFormat.line(
			"I got into university to study %s. My bank account is already crying."
	) % careers.major_name(major_id)
	_enroll(state, careers, "university", int(major.get("tuition", 0)))
	state.education.major = major_id
	return text


static func _apply_grad_school(state: GameState, careers: Careers, program_id: String) -> String:
	var program := careers.get_program(program_id)
	if program.is_empty() or program not in _open_programs(state, careers) \
			or not can_apply_grad_school(state, careers):
		push_error("Work: can't apply to grad program " + program_id)
		return ""
	state.applications.append("grad")
	_enroll(state, careers, "grad_school", int(program.get("tuition", 0)))
	state.education.program = program_id
	return TextFormat.line("I was accepted to %s. Sleep is now optional.") \
			% careers.program_name(program_id)


# Starts a degree and charges the first year's tuition. A full-time job ends.
static func _enroll(state: GameState, careers: Careers, stage: String, tuition: int) -> void:
	var e := state.education
	e.stage = stage
	e.years_in_stage = 0
	e.studied_this_year = false
	EducationSystem.charge_tuition(state, tuition)
	if state.job == null:
		return
	if not bool(careers.get_career(state.job.career_id).get("part_time", false)):
		state.job = null


static func _apply_job(state: GameState, careers: Careers, career_id: String) -> String:
	var career := careers.get_career(career_id)
	if career.is_empty() or not careers.is_eligible(state, career):
		push_error("Work: not eligible for career " + career_id)
		return ""
	state.applications.append("job:" + career_id)
	var fit := Careers.player_fit(state, career)
	var chance := Careers.hire_chance(fit) * Countries.jobs_factor(state) \
			* Court.hire_factor(state) * state.dynasty.hire_factor() \
			* Social.hire_factor(state, career_id)
	if not state.rng.chance(minf(chance, 1.0)):
		return TextFormat.line("The %s job went to the manager's nephew.") \
				% careers.career_name(career_id)
	state.job = careers.hire(state, career)
	state.last_career = career_id
	state.player.add_stat("happiness", 5)
	return TextFormat.line("I got hired as %s for %s a year!") % [
		careers.title(state.job),
		TextFormat.money(state.job.salary),
	]


static func _work_hard(state: GameState) -> String:
	state.job.worked_hard_this_year = true
	state.player.add_stat("happiness", -2)
	return TextFormat.line("I worked late every night. My boss noticed. My plants died.")


static func _quit(state: GameState, careers: Careers) -> String:
	var title := careers.title(state.job)
	state.job = null
	return TextFormat.line("I quit my job as %s. I left a strongly worded sticky note.") % title


static func _retire(state: GameState) -> String:
	state.pension = FinanceSystem.pension_for(state.job.salary)
	state.retired = true
	state.job = null
	state.player.add_stat("happiness", 8)
	return TextFormat.line(
			"I retired with a pension of %s a year. " +
			"Time for golf, or at least for complaining about golf."
	) % TextFormat.money(state.pension)
