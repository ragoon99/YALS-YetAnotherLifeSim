class_name School
extends RefCounted
## School life: clubs (school.json), classmates and a teacher as people, cheating on a test
## and running for class president. Classmates and the teacher are made when a stage starts
## and leave when it ends; classmates who became friends (or partners) stay.
##
## Club: {"id", "name", "min_age", "stages": [stage ids], "attrs": {attribute: yearly XP}}.

const SCHOOL_KINDS: Array[String] = ["classmate", "teacher", "rival"]
## Classmates per stage, and the age spread around the player's age.
const CLASSMATES := {"primary": 4, "secondary": 4, "university": 3, "grad_school": 2}
const CLASSMATE_AGE_SPREAD := 1
const CLASSMATE_CLOSENESS: Array[int] = [25, 50]
const TEACHER_AGE: Array[int] = [26, 62]
const TEACHER_CLOSENESS: Array[int] = [40, 55]
## Grade target moves by (teacher closeness - 50) / TEACHER_GRADE_DIVISOR.
const TEACHER_GRADE_DIVISOR := 10.0
## A classmate at or below this closeness at year end becomes a rival.
const RIVAL_CLOSENESS := 5
const RIVAL_HAPPINESS := -2
const CLUB_HAPPINESS := 1
const CLUB_JOIN_HAPPINESS := 2
const CLUB_CLOSENESS := 3
## Cheating: chance = CHEAT_BASE + perception / CHEAT_DIVISOR, capped at CHEAT_MAX.
const CHEAT_BASE := 0.45
const CHEAT_DIVISOR := 200.0
const CHEAT_MAX := 0.85
const CHEAT_GRADES := 8
const CAUGHT_GRADES := -10
const CAUGHT_TEACHER := -20
const MIN_CHEAT_AGE := 10
## Class president: a Charisma check (debate club helps).
const PRESIDENT_DC := 50
const DEBATE_BONUS := 0.1
const PRESIDENT_STAGES: Array[String] = ["secondary", "university"]

var clubs: Array[Dictionary] = []

var _by_id: Dictionary = {}


## A missing or malformed file leaves the list empty (DataLoader reports the error).
func load_file(path: String) -> void:
	set_data(DataLoader.load_dict(path))


func set_data(data: Dictionary) -> void:
	clubs.clear()
	_by_id.clear()
	var list: Array = data.get("clubs", [])
	for def: Dictionary in list:
		clubs.append(def)
		_by_id[def["id"]] = def


func get_club(id: String) -> Dictionary:
	return _by_id.get(id, {})


func club_name(id: String) -> String:
	return TextFormat.line(String(get_club(id).get("name", id)))


## Clubs the player can join now (the current one excluded).
func open_clubs(state: GameState) -> Array[Dictionary]:
	var e := state.education
	return clubs.filter(func(c: Dictionary) -> bool:
		var stages: Array = c.get("stages", [])
		return e.stage in stages and state.player.age >= int(c.get("min_age", 0)) \
				and c["id"] != e.club)


## "Creativity, Charisma" for a club's option label.
func trains(id: String) -> String:
	var attrs: Dictionary = get_club(id).get("attrs", {})
	var names := PackedStringArray()
	for attr: Variant in attrs:
		names.append(Attributes.display_name(String(attr)))
	return ", ".join(names)


func join(state: GameState, club_id: String) -> String:
	state.education.club = club_id
	state.player.add_stat("happiness", CLUB_JOIN_HAPPINESS)
	return TextFormat.line("I joined the %s. I have a T-shirt now.") % club_name(club_id).to_lower()


func leave(state: GameState) -> String:
	var name := club_name(state.education.club).to_lower()
	state.education.club = ""
	return TextFormat.line("I quit the %s. They'll have to go on without me.") % name


static func can_cheat(state: GameState) -> bool:
	var e := state.education
	return e.in_school() and not e.cheated_this_year and state.player.age >= MIN_CHEAT_AGE


static func can_run(state: GameState) -> bool:
	var e := state.education
	return e.stage in PRESIDENT_STAGES and not e.ran_this_year and e.title.is_empty()


static func cheat_chance(state: GameState) -> float:
	return minf(CHEAT_BASE + state.player.get_attr("perception") / CHEAT_DIVISOR, CHEAT_MAX)


static func cheat(state: GameState) -> String:
	var e := state.education
	e.cheated_this_year = true
	if state.rng.chance(cheat_chance(state)):
		e.grades = clampi(e.grades + CHEAT_GRADES, 0, 100)
		state.player.add_stat("happiness", 1)
		return TextFormat.line("I wrote the answers on my arm. A+ for arm-based learning.")
	e.grades = clampi(e.grades + CAUGHT_GRADES, 0, 100)
	state.player.add_stat("happiness", -5)
	state.player.flags["caught_cheating"] = true
	var teacher := teacher_of(state)
	if teacher != null:
		teacher.add_closeness(CAUGHT_TEACHER)
	return TextFormat.line("I got caught cheating. The detention room has a strong smell of regret.")


static func president_chance(state: GameState) -> float:
	var chance := Attributes.check_chance(state.player.get_attr("charisma"), PRESIDENT_DC)
	if state.education.club == "debate":
		chance += DEBATE_BONUS
	return minf(chance, 0.95)


static func run_for_president(state: GameState) -> String:
	var e := state.education
	e.ran_this_year = true
	if state.rng.chance(president_chance(state)):
		e.title = "class_president"
		state.player.flags["class_president"] = true
		state.player.add_stat("happiness", 6)
		Attributes.add_xp(state.player, "charisma", 2.0)
		return TextFormat.line("I was elected class president. My first act: longer lunches.")
	state.player.add_stat("happiness", -3)
	return TextFormat.line("I lost the election to a kid who promised a pizza fountain.")


static func title_name(title: String) -> String:
	return TextFormat.line("Class president") if title == "class_president" else ""


static func teacher_of(state: GameState) -> Relationship:
	var teachers := state.living(["teacher"])
	return teachers[0] if not teachers.is_empty() else null


## "Ms. Novak".
static func teacher_name(teacher: Relationship) -> String:
	var name := TextFormat.line("Ms. %s") if teacher.person.gender == "female" \
			else TextFormat.line("Mr. %s")
	return name % teacher.person.last_name


## Who is in the picture of my class, the teacher first (null without one), as [{"person"}]; []
## when I don't go to school or know nobody there.
static func rows(state: GameState) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var teacher := teacher_of(state)
	var classmates := state.living(["classmate", "rival"])
	if not state.education.in_school() or (teacher == null and classmates.is_empty()):
		return out
	out.append({"person": teacher.person if teacher != null else null})
	for classmate in classmates:
		out.append({"person": classmate.person})
	return out


## Grade target bonus from the teacher's closeness (0 without a teacher).
static func teacher_bonus(state: GameState) -> int:
	var teacher := teacher_of(state)
	if teacher == null:
		return 0
	return roundi((teacher.closeness - 50) / TEACHER_GRADE_DIVISOR)


## Makes sure the school people match the stage: when it changed (or school ended), the old
## classmates, teacher and rivals leave, and a new class and teacher arrive.
static func sync_people(state: GameState, people: People) -> void:
	var e := state.education
	if e.people_stage == e.stage or not people.is_ready():
		return
	_leave_school_people(state)
	e.people_stage = e.stage
	e.club = ""
	e.title = ""
	if not e.in_school():
		return
	var age := state.player.age
	for i in int(CLASSMATES.get(e.stage, 3)):
		var c_age := maxi(age + state.rng.randi_range(-CLASSMATE_AGE_SPREAD, CLASSMATE_AGE_SPREAD),
				1)
		var classmate := people.make(state, people.random_gender(state.rng), c_age)
		state.add_relation(Relationship.create(classmate, "classmate",
				state.rng.randi_range(CLASSMATE_CLOSENESS[0], CLASSMATE_CLOSENESS[1]), age))
	var teacher := people.make(state, people.random_gender(state.rng),
			state.rng.randi_range(TEACHER_AGE[0], TEACHER_AGE[1]))
	state.add_relation(Relationship.create(teacher, "teacher",
			state.rng.randi_range(TEACHER_CLOSENESS[0], TEACHER_CLOSENESS[1]), age))


## Yearly, after grades: club XP and happiness, a club bond with a classmate, rivals.
func on_year(state: GameState) -> void:
	var e := state.education
	e.cheated_this_year = false
	e.ran_this_year = false
	if not e.club.is_empty() and e.in_school():
		var attrs: Dictionary = get_club(e.club).get("attrs", {})
		for attr: Variant in attrs:
			Attributes.add_xp(state.player, String(attr), float(attrs[attr]))
		state.player.add_stat("happiness", CLUB_HAPPINESS)
		var classmates := state.living(["classmate"])
		if not classmates.is_empty():
			(state.rng.pick(classmates) as Relationship).add_closeness(CLUB_CLOSENESS)
	for r in state.living(["classmate"]):
		if r.closeness <= RIVAL_CLOSENESS:
			make_rival(state, r)
			state.log_entry(TextFormat.line("%s and I are rivals now. It's official. We glare.")
					% r.person.first_name)
	if not state.living(["rival"]).is_empty():
		state.player.add_stat("happiness", RIVAL_HAPPINESS)


static func make_rival(state: GameState, r: Relationship) -> void:
	r.kind = "rival"
	r.person.flags["rival_since"] = state.player.age


static func _leave_school_people(state: GameState) -> void:
	var leaving := state.relations.filter(func(r: Relationship) -> bool:
		return r.kind in SCHOOL_KINDS and r.is_alive())
	for r: Relationship in leaving:
		state.relations.erase(r)
		state.recent_people.erase(r.person.id)
