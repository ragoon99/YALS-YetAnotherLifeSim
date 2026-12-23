class_name Careers
extends RefCounted
## Career, major and grad program definitions (careers.json, majors.json), plus the
## eligibility, fit and salary rules that use them.

const HIRE_BASE_CHANCE := 0.25
const HIRE_FIT_CHANCE := 0.6
## Fit above this raises salaries: +1% per 2 points.
const SALARY_FIT_THRESHOLD := 50
const SALARY_FIT_DIVISOR := 200.0

var careers: Array[Dictionary] = []
var majors: Array[Dictionary] = []
var grad_programs: Array[Dictionary] = []

var _careers_by_id: Dictionary = {}
var _majors_by_id: Dictionary = {}
var _programs_by_id: Dictionary = {}


## Missing or malformed files leave the lists empty (DataLoader reports the error).
func load_files(careers_path: String, majors_path: String) -> void:
	var career_defs: Array = DataLoader.load_dict(careers_path).get("careers", [])
	for def: Dictionary in career_defs:
		add_career(def)
	var major_data := DataLoader.load_dict(majors_path)
	var major_defs: Array = major_data.get("majors", [])
	for def: Dictionary in major_defs:
		add_major(def)
	var program_defs: Array = major_data.get("grad_programs", [])
	for def: Dictionary in program_defs:
		add_grad_program(def)


func add_career(def: Dictionary) -> void:
	careers.append(def)
	_careers_by_id[def["id"]] = def


func add_major(def: Dictionary) -> void:
	majors.append(def)
	_majors_by_id[def["id"]] = def


func add_grad_program(def: Dictionary) -> void:
	grad_programs.append(def)
	_programs_by_id[def["id"]] = def


func get_career(id: String) -> Dictionary:
	return _careers_by_id.get(id, {})


func get_major(id: String) -> Dictionary:
	return _majors_by_id.get(id, {})


func get_program(id: String) -> Dictionary:
	return _programs_by_id.get(id, {})


func career_name(id: String) -> String:
	return TextFormat.line(String(get_career(id).get("name", id)))


func major_name(id: String) -> String:
	return TextFormat.line(String(get_major(id).get("name", id)))


func program_name(id: String) -> String:
	return TextFormat.line(String(get_program(id).get("name", id)))


## Title of the job's current level.
func title(job: Job) -> String:
	var levels: Array = get_career(job.career_id).get("levels", [])
	if job.level < 1 or job.level > levels.size():
		return career_name(job.career_id)
	return TextFormat.line(String(levels[job.level - 1]["title"]))


func level_count(career_id: String) -> int:
	var levels: Array = get_career(career_id).get("levels", [])
	return levels.size()


## Education and major requirements only (not age or school status).
func meets_requirements(state: GameState, career: Dictionary) -> bool:
	var req: Dictionary = career.get("requires", {})
	var edu := state.education
	if not edu.has_degree(String(req.get("education", "none"))):
		return false
	var allowed: Array = req.get("majors", [])
	return allowed.is_empty() or edu.major in allowed


## Can apply now: old enough, qualified, not already in this career, and only
## part-time work while in school.
func is_eligible(state: GameState, career: Dictionary) -> bool:
	if state.player.age < int(career.get("min_age", 18)):
		return false
	if state.education.in_school() and not career.get("part_time", false):
		return false
	if state.job != null and state.job.career_id == career["id"]:
		return false
	return meets_requirements(state, career)


## Eligible careers, best fit first:
## [{"career": Dictionary, "fit": int, "stars": int, "salary": int}].
## "salary" is the entry salary this player would get.
func listings(state: GameState) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for career in careers:
		if not is_eligible(state, career):
			continue
		var f := player_fit(state, career)
		out.append({
			"career": career,
			"fit": f,
			"stars": Attributes.fit_stars(f),
			"salary": local_salary(state, career, 1, f),
		})
	out.sort_custom(_by_fit)
	return out


## The best-fit full-time careers, ignoring requirements (for career advice).
func top_careers(c: LifeCharacter, count: int = 3) -> Array[Dictionary]:
	var scored: Array[Dictionary] = []
	for career in careers:
		if not career.get("part_time", false):
			scored.append({"career": career, "fit": fit(c, career)})
	scored.sort_custom(_by_fit)
	var out: Array[Dictionary] = []
	for entry: Dictionary in scored.slice(0, count):
		out.append(entry["career"])
	return out


## Comma-separated names of top_careers().
func top_career_names(c: LifeCharacter, count: int = 3) -> String:
	var names := PackedStringArray()
	for career in top_careers(c, count):
		names.append(career_name(career["id"]))
	return ", ".join(names)


## A new job at level 1, with salary set for the player's fit.
func hire(state: GameState, career: Dictionary) -> Job:
	var job := Job.new()
	job.career_id = career["id"]
	job.salary = local_salary(state, career, 1, player_fit(state, career))
	job.started_age = state.player.age
	job.employer = Employer.pick(state, job.career_id, Employer.HIRED_CHANCE)
	state.jobs_held += 1
	return job


## salary() scaled by the player's country (see Countries.factor).
static func local_salary(state: GameState, career: Dictionary, level: int, fit_score: int) -> int:
	return roundi(salary(career, level, fit_score) * Countries.factor(state, "salary"))


static func fit(c: LifeCharacter, career: Dictionary) -> int:
	return Attributes.career_fit(c, career.get("weights", {}), career.get("minimums", {}))


## fit() plus the bonus from a related hobby (see Hobbies.fit_bonus), at most 100.
static func player_fit(state: GameState, career: Dictionary) -> int:
	var value := fit(state.player, career)
	if state.hobby_data != null:
		value += state.hobby_data.fit_bonus(state, String(career.get("id", "")))
	return mini(value, 100)


static func hire_chance(fit_value: int) -> float:
	return HIRE_BASE_CHANCE + HIRE_FIT_CHANCE * fit_value / 100.0


## Yearly gross salary at a 1-based level.
static func salary(career: Dictionary, level: int, fit_value: int) -> int:
	var levels: Array = career.get("levels", [])
	if levels.is_empty():
		return 0
	var base := float(levels[clampi(level, 1, levels.size()) - 1]["salary"])
	return roundi(base * (1.0 + maxi(0, fit_value - SALARY_FIT_THRESHOLD) / SALARY_FIT_DIVISOR))


# Highest fit first; ties by id so the order doesn't depend on sort stability.
static func _by_fit(a: Dictionary, b: Dictionary) -> bool:
	if a["fit"] != b["fit"]:
		return a["fit"] > b["fit"]
	return String(a["career"]["id"]) < String(b["career"]["id"])
