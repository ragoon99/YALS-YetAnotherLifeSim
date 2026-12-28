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
const ENTRANCE_EXAM := "minigame:quiz:entrance"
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
const STYLE_NAMES := {
	Job.COAST: "Coast",
	Job.STEADY: "Steady",
	Job.ALL_IN: "All in",
	Job.POLITICS: "Politics",
}


## {"title": String, "lines": Array[String]} describing school and job. The Work page's card
## also gets "kicker" (career or school year), "figure_label"/"figure" (salary or grades,
## "" for none), "meter_label"/"meter" (performance or grades 0-100, -1 for none) and "notes"
## (the lines those don't cover). In school, "study" is the study row (Study.row). "tab" names the tab for the player's stage (School, Studies,
## Work, Retired); "side_job" ({"title", "pay", "performance"}) is a job held while in school,
## shown in its own card. With a job, "style" is how I work: {"on", "note", "mood",
## "options": [[id, label]]}; with coworkers also "crew" (Crew.rows) and "news"; at a
## company on the market "employer" (Employer.view). "school": true while school leads the tab
## (Education first).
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
		card["kicker"] = (TextFormat.line("Year %d, the last one")
				if Study.is_final_year(state, careers) else TextFormat.line("Year %d")) \
				% (e.years_in_stage + 1)
		card["meter_label"] = TextFormat.line("Grades")
		card["meter"] = e.grades
		card["chips"] = _school_chips(state)
		if not state.legal.in_prison():
			card["study"] = Study.row(state, careers)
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
			card["employer"] = Employer.view(state)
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
		card["style"] = _style(state)
		if job.crew:
			card["crew"] = Crew.rows(state)
			card["news"] = _news(state)
		var next := _next_step(state, careers)
		if not card.has("side_job") and not next.is_empty():
			notes.append(next)
	var legal := state.legal
	if legal.in_prison():
		if not title.is_empty():
			lines.insert(0, title)
			notes.insert(0, title)
		title = legal.status()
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
		var school := state.school_data
		if school != null and (not school.open_clubs(state).is_empty() or not e.club.is_empty()):
			out.append({"id": "clubs", "label": TextFormat.line("Clubs")})
		if School.can_cheat(state):
			out.append({"id": "cheat", "label": TextFormat.line("Cheat on a test")})
		if School.can_run(state):
			out.append({"id": "run_president", "label": TextFormat.line("Run for president")})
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
		out.append({"id": "quit", "label": TextFormat.line("Quit my job")})
		if age >= RETIRE_AGE:
			out.append({"id": "retire", "label": TextFormat.line("Retire")})
	return out


## [{"id", "label"}] options for one action.
static func options(state: GameState, careers: Careers, action_id: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	match action_id:
		"study":
			out = Study.options(state, careers)
		"skip_class":
			out.append({"id": "skip_class", "label": TextFormat.line("Ditch class")})
		"clubs":
			var school := state.school_data
			if school != null:
				for club in school.open_clubs(state):
					var id := String(club["id"])
					out.append({"id": "club:" + id, "label": TextFormat.line("%s · trains %s")
							% [school.club_name(id), school.trains(id)],
							"name": school.club_name(id),
							"fact": TextFormat.line("Trains %s") % school.trains(id)})
				if not state.education.club.is_empty():
					out.append({"id": "leave_club", "label": TextFormat.line("Leave the %s")
							% school.club_name(state.education.club).to_lower()})
		"cheat":
			if School.can_cheat(state):
				out.append({"id": "cheat", "label": TextFormat.line("Write the answers on my arm")})
		"run_president":
			if School.can_run(state):
				out.append({"id": "run_president",
						"label": TextFormat.line("Give a campaign speech")})
		"drop_out":
			out.append({"id": "drop_out", "label": TextFormat.line("Walk out for good")})
		"university":
			if "uni" not in state.applications:
				if not Minigames.took_entrance_exam(state):
					out.append({"id": ENTRANCE_EXAM, "label": TextFormat.line("Entrance exam")})
				out.append_array(Courses.majors(state, careers))
		"grad_school":
			if "grad" not in state.applications:
				out = Courses.programs(state, careers, _open_programs(state, careers))
		"find_job":
			for listing in careers.listings(state):
				var career: Dictionary = listing["career"]
				if "job:" + String(career["id"]) in state.applications:
					continue
				var title := careers.level_title(String(career["id"]), listing["level"])
				var label := "%s · %s · %s" % [
					title,
					TextFormat.money(listing["salary"]),
					stars(listing["stars"]),
				]
				out.append({
					"id": "job:" + String(career["id"]),
					"label": label,
					"career": String(career["id"]),
					"title": title,
					"pay": TextFormat.money(listing["salary"]),
					"stars": int(listing["stars"]),
					"part_time": bool(career.get("part_time", false)),
				})
				var hobby := String(listing["hobby"])
				if not hobby.is_empty():
					out[-1]["skill"] = state.leisure.skill(hobby)
					out[-1]["hobby_name"] = state.hobby_data.name_of(hobby).capitalize()
			# What my hobbies open first, then full time; each kind keeps its order, best match first.
			var kind := func(o: Dictionary) -> int:
				return 0 if o.has("skill") else 2 if o["part_time"] else 1
			var sorted: Array[Dictionary] = []
			for i in 3:
				sorted.append_array(out.filter(func(o: Dictionary) -> bool: return kind.call(o) == i))
			out = sorted
		"quit":
			out.append({"id": "quit", "label": TextFormat.line("Hand in my notice")})
		"retire":
			var pension := TextFormat.money(FinanceSystem.pension_for(state.job.salary))
			out.append({
				"id": "retire",
				"label": TextFormat.line("Retire with a pension of %s a year") % pension,
			})
	return out


## False for applications (jobs, degrees, entrance exam) and the choice of a final year: the
## Repeat pill skips them.
static func is_repeatable(option_id: String) -> bool:
	for prefix: String in ["job:", "uni:", "grad:", ENTRANCE_EXAM, Study.EXAM_OPTION, Study.BOOKS_OPTION]:
		if option_id.begins_with(prefix):
			return false
	return true


## Short description shown above the options.
static func prompt(state: GameState, careers: Careers, action_id: String) -> String:
	match action_id:
		"study":
			if state.education.studied_this_year:
				return TextFormat.line("I already studied this year. My eyes need a rest.")
			if Study.is_final_year(state, careers):
				return Study.final_prompt(state)
			return TextFormat.line(
					"My grades are %d/100. They could be worse. They could also be better."
			) % state.education.grades
		"skip_class":
			return TextFormat.line("The sun is out and the teacher is boring.")
		"clubs":
			var club := state.education.club
			if club.is_empty() or state.school_data == null:
				return TextFormat.line("Every club meets after school. Pick one and get a T-shirt.")
			return TextFormat.line("I'm in the %s. Switching means a new T-shirt.") \
					% state.school_data.club_name(club).to_lower()
		"cheat":
			return TextFormat.line("Big test tomorrow. My odds of not getting caught: about %d%%.") \
					% roundi(100.0 * School.cheat_chance(state))
		"run_president":
			return TextFormat.line("The election is next week. My odds: about %d%%.") \
					% roundi(100.0 * School.president_chance(state))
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
			if options(state, careers, action_id).is_empty():
				if state.applications.any(func(a: String) -> bool: return a.begins_with("job:")):
					return TextFormat.line("I've applied for every job I can get this year.")
				return TextFormat.line("Nobody is hiring someone like me right now.")
			if state.education.in_school():
				return TextFormat.line("Only part-time work fits around school.")
			return TextFormat.line("Stars show how well each job suits me.")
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
	if option_id.begins_with("club:") and state.school_data != null and state.education.in_school():
		return state.school_data.join(state, option_id.trim_prefix("club:"))
	var needs_job := option_id in ["quit", "retire"]
	var needs_school := option_id in ["study", Study.BOOKS_OPTION, "skip_class", "drop_out", "leave_club", "cheat",
			"run_president"]
	if (needs_job and state.job == null) or (needs_school and not state.education.in_school()):
		push_error("Work: %s isn't available now" % option_id)
		return ""
	match option_id:
		"study", Study.BOOKS_OPTION:
			return Study.hit_books(state, careers, option_id == "study")
		"skip_class":
			return _skip_class(state)
		"drop_out":
			return _drop_out(state)
		"leave_club":
			return state.school_data.leave(state) if state.school_data != null else ""
		"cheat":
			return School.cheat(state)
		"run_president":
			return School.run_for_president(state)
		"quit":
			return _quit(state, careers)
		"retire":
			return _retire(state)
	push_error("Work: unknown option " + option_id)
	return ""


static func set_style(state: GameState, style: String) -> void:
	if state.job == null or style not in _styles(state):
		push_error("Work: can't work in style " + style)
		return
	if state.job.style != style:
		state.job.style = style
		state.job.style_years = 0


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
	e.forget_studying()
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
	_enroll(state, careers, "university", Study.bachelor_fee(state, int(major.get("tuition", 0))))
	state.education.major = major_id
	return text


static func _apply_grad_school(state: GameState, careers: Careers, program_id: String) -> String:
	var program := careers.get_program(program_id)
	if program.is_empty() or program not in _open_programs(state, careers) \
			or not can_apply_grad_school(state, careers):
		push_error("Work: can't apply to grad program " + program_id)
		return ""
	state.applications.append("grad")
	_enroll(state, careers, "grad_school",
			EducationSystem.tuition(state, int(program.get("tuition", 0))))
	state.education.program = program_id
	return TextFormat.line("I was accepted to %s. Sleep is now optional.") \
			% careers.program_name(program_id)


# Starts a degree; the first year's fee goes on the student debt. A full-time job ends, but not with
# Scholar.
static func _enroll(state: GameState, careers: Careers, stage: String, fee: int) -> void:
	var e := state.education
	e.stage = stage
	e.years_in_stage = 0
	e.forget_studying()
	state.debt += fee
	Ledger.move(state, "study", -fee)
	if state.job == null or Perks.has(state, "scholar"):
		return
	if not bool(careers.get_career(state.job.career_id).get("part_time", false)):
		state.job = null


static func _apply_job(state: GameState, careers: Careers, career_id: String) -> String:
	var career := careers.get_career(career_id)
	if career.is_empty() or not careers.is_eligible(state, career):
		push_error("Work: not eligible for career " + career_id)
		return ""
	state.applications.append("job:" + career_id)
	if not state.rng.chance(Careers.apply_chance(state, career)):
		var friend := _best_friend(state)
		if friend != null and Perks.is_ready(state, "networker"):
			Perks.use(state, "networker")
			return "%s %s" % [TextFormat.line("The %s job went to the manager's nephew. Then %s made one phone call.")
					% [careers.career_name(career_id), friend.person.first_name],
					start_job(state, careers, career_id)]
		return TextFormat.line("The %s job went to the manager's nephew.") \
				% careers.career_name(career_id)
	return start_job(state, careers, career_id)


static func _best_friend(state: GameState) -> Relationship:
	var best: Relationship = null
	for r in state.living(["friend"]):
		if best == null or r.closeness > best.closeness:
			best = r
	return best


## Begins a job I already have the yes for.
static func start_job(state: GameState, careers: Careers, career_id: String) -> String:
	state.job = careers.hire(state, careers.get_career(career_id))
	state.last_career = career_id
	state.player.add_stat("happiness", 5)
	if not state.job.employer.is_empty():
		return TextFormat.line("I got hired as %s at %s for %s a year!") % [careers.title(state.job),
				state.assets.companies.name_of(state.job.employer),
				TextFormat.money(state.job.salary)]
	return TextFormat.line("I got hired as %s for %s a year!") % [
		careers.title(state.job),
		TextFormat.money(state.job.salary),
	]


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


# Chips on the school card: [{"icon", "text"}] for the club, a title and the teacher.
static func _school_chips(state: GameState) -> Array[Dictionary]:
	var e := state.education
	var chips: Array[Dictionary] = []
	if not e.club.is_empty() and state.school_data != null:
		chips.append({"icon": "hobbies", "text": state.school_data.club_name(e.club)})
	if not e.title.is_empty():
		chips.append({"icon": "star", "text": School.title_name(e.title)})
	var teacher := School.teacher_of(state)
	if teacher != null:
		chips.append({"icon": "people",
				"text": "%s · %d" % [School.teacher_name(teacher), teacher.closeness]})
	return chips


# This year's change at work: {"text", "person": LifeCharacter or null}, or {}.
static func _news(state: GameState) -> Dictionary:
	var news := state.job.news
	if news.is_empty():
		return {}
	var r := state.find_relation(int(news["person"]))
	return {"text": news["text"], "person": r.person if r != null else null}


# Office politics takes an office.
static func _styles(state: GameState) -> Array[String]:
	var out: Array[String] = [Job.COAST, Job.STEADY, Job.ALL_IN]
	if state.job.crew:
		out.append(Job.POLITICS)
	return out


static func _style(state: GameState) -> Dictionary:
	var job := state.job
	var options: Array = []
	for id in _styles(state):
		options.append([id, TextFormat.line(String(STYLE_NAMES[id]))])
	var out := {"on": job.style, "options": options, "mood": "plain", "note": ""}
	match job.style:
		Job.COAST:
			out["note"] = TextFormat.line("Less stress, worse reviews. Stays like this until I change it.")
		Job.STEADY:
			out["note"] = TextFormat.line("Performance creeps up. Stays like this until I change it.")
		Job.POLITICS:
			out["note"] = TextFormat.line("My boss likes me more, my coworkers like me less.")
		Job.ALL_IN:
			out["note"] = TextFormat.line("Better reviews, less sleep. Fine for two years.")
			if job.style_years >= CareerSystem.SAFE_YEARS:
				out["mood"] = "bad"
				out["note"] = TextFormat.line("%d years of All in. I could burn out any day.") \
						% job.style_years
			elif job.style_years == CareerSystem.SAFE_YEARS - 1:
				out["mood"] = "risky"
				out["note"] = TextFormat.line("Second year of All in. Burnout is close.")
	return out


# "Next: Senior Clerk. Needs 80% and 1 more year.", "" at the top.
static func _next_step(state: GameState, careers: Careers) -> String:
	var job := state.job
	if job.level >= careers.level_count(job.career_id):
		return ""
	var next := Job.new()
	next.career_id = job.career_id
	next.level = job.level + 1
	var title := careers.title(next)
	var fit := Careers.player_fit(state, careers.get_career(job.career_id))
	var years := CareerSystem.promotion_years(fit) - job.years_in_level
	var needs := CareerSystem.PROMOTION_PERFORMANCE
	if years > 1:
		return TextFormat.line("Next: %s. Needs %d%% and %d more years.") % [title, needs, years]
	if years == 1:
		return TextFormat.line("Next: %s. Needs %d%% and 1 more year.") % [title, needs]
	return TextFormat.line("Next: %s. Needs %d%%.") % [title, needs]
