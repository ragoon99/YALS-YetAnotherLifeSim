class_name NpcLife
extends RefCounted
## The lives of the people the player knows: jobs, promotions, firing and retirement;
## dating, weddings, divorce and kids; moving away and back; serious illness.
## advance() returns changes as {"type", "text"} (the feed line, written when it happened) so
## the yearly system can log the closest ones and queue reactions.
## Children's babies become the player's grandchildren.

## Change types (also the keys of LINES and NpcLifeSystem.REACTIONS).
const HIRED := "hired"
const PROMOTED := "promoted"
const FIRED := "fired"
const RETIRED := "retired"
const DATING := "dating"
const MARRIED := "married"
const DIVORCED := "divorced"
const BABY := "baby"
const MOVED_AWAY := "moved_away"
const MOVED_BACK := "moved_back"
const FELL_ILL := "fell_ill"
const RECOVERED := "recovered"

## Valid "target_life" tags for events (see Relationship.life_tags).
const TAGS: Array[String] = [
	"employed", "unemployed", "retired", "married", "dating", "single", "parent", "away", "ill",
]
## Kinds whose love life, kids and moves are simulated. Everyone adult can work and fall ill,
## except teachers and people at my work, who already have a job.
const SOCIAL_KINDS: Array[String] = [
	"sibling", "child", "grandchild", "friend", "ex", "classmate", "rival", "boss", "coworker",
]
## The people I work with have my workplace's career; Crew decides when they leave it.
const NO_CAREER_KINDS: Array[String] = ["teacher", "boss", "coworker"]
## Fields events can change with {"set_life": ...} (see Effects).
const SETTABLE: Array[String] = ["away", "ill", "job"]
const ADULT_AGE := 18
const RETIRE_AGE := 62
const FORCED_RETIRE_AGE := 70
const HIRE_CHANCE := 0.3
const PROMOTE_CHANCE := 0.15
const FIRE_CHANCE := 0.04
const RETIRE_CHANCE := 0.25
const FIND_PARTNER_CHANCE := 0.12
const MARRY_CHANCE := 0.22
const SPLIT_CHANCE := 0.12
const DIVORCE_CHANCE := 0.02
const BABY_CHANCE_MARRIED := 0.14
const BABY_CHANCE_DATING := 0.04
const FERTILE_MIN := 20
const FERTILE_MAX := 42
const MAX_KIDS := 4
const MOVE_AWAY_CHANCE := 0.03
const MOVE_BACK_CHANCE := 0.12
const ILL_BASE_CHANCE := 0.01
## Extra illness chance per year of age above 40.
const ILL_AGE_CHANCE := 0.001
const RECOVER_CHANCE := 0.5
const ILL_HEALTH_LOSS := 10
## Extra closeness lost each year by someone living far away.
const AWAY_DECAY := 2

## Feed line per change: "%s" is "my brother Sam"; the job lines take the title second.
const LINES := {
	HIRED: "%s got hired as %s.",
	PROMOTED: "%s was promoted to %s.",
	FIRED: "%s got fired.",
	RETIRED: "%s retired.",
	DATING: "%s is seeing someone new, %s.",
	MARRIED: "%s married %s.",
	DIVORCED: "%s and %s got divorced.",
	BABY: "%s had a baby.",
	MOVED_AWAY: "%s moved far away.",
	MOVED_BACK: "%s moved back to town.",
	FELL_ILL: "%s is seriously ill.",
	RECOVERED: "%s got better.",
}


## Fills in a life for someone's current age without logging anything: newly met adults
## (and people from older saves) arrive with a job, a partner and kids already.
static func seed_life(state: GameState, r: Relationship, people: People) -> void:
	r.life_seeded = true
	var age := r.person.age
	if age < ADULT_AGE:
		return
	if r.kind not in NO_CAREER_KINDS and state.careers != null:
		if age >= RETIRE_AGE + 3:
			r.retired = true
		elif state.rng.chance(0.8):
			r.career = _pick_career(state, r)
			if not r.career.is_empty():
				var top := _level_count(state, r.career)
				r.career_level = clampi(1 + int((age - 22) / 8.0), 1, top)
	if r.kind in ["mother", "father", "grandmother", "grandfather"]:
		_seed_parent_couple(state, r)
		return
	if r.kind not in SOCIAL_KINDS:
		return
	var settled := clampf((age - 20) / 20.0, 0.0, 0.75)
	if state.rng.chance(settled):
		r.partner_name = _partner_name(state, r, people)
		r.married = state.rng.chance(0.7)
		if age >= 24 and r.married:
			r.kids = state.rng.randi_range(0, mini(3, int((age - 20) / 5.0)))


## Advances one person by a year. Returns [{"type", "text"}], in order.
## A child's baby is also added to the player's relations as a grandchild.
static func advance(state: GameState, r: Relationship, people: People) -> Array[Dictionary]:
	var changes: Array[Dictionary] = []
	if not r.life_seeded:
		seed_life(state, r, people)
		return changes
	_advance_health(state, r, changes)
	if r.person.age < ADULT_AGE:
		return changes
	if r.kind not in NO_CAREER_KINDS and state.careers != null:
		_advance_career(state, r, changes)
	if r.kind in SOCIAL_KINDS:
		_advance_love(state, r, people, changes)
		if r.kind not in Crew.KINDS:
			_advance_home(state, r, changes)
	return changes


## Feed line for a change, e.g. "My sister Mia married Tom."
static func line(state: GameState, r: Relationship, change: String) -> String:
	var who := describe(r)
	match change:
		HIRED, PROMOTED:
			return TextFormat.line(LINES[change]) % [who, job_title(state, r)]
		DATING, MARRIED, DIVORCED:
			return TextFormat.line(LINES[change]) % [who, r.partner_name]
	return TextFormat.line(LINES[change]) % who


## "My granddaughter Lily was born." for a new grandchild.
static func grandchild_line(baby: Relationship, parent: Relationship) -> String:
	return TextFormat.line("%s had a baby. My %s %s was born.") % [
			describe(parent), baby.title().to_lower(), baby.person.first_name,
	]


## Applies a {"set_life": field, "value": on} effect. "job" hires them if they have none.
static func set_life(state: GameState, r: Relationship, field: String, on: bool) -> void:
	match field:
		"away":
			r.away = on
		"ill":
			r.ill = on
		"job":
			if r.career.is_empty() and not r.retired and state.careers != null:
				r.career = _pick_career(state, r)
				r.career_level = 1 if not r.career.is_empty() else 0


## "My brother Sam", "My friend Ana", "Ana" for exes and rivals.
static func describe(r: Relationship) -> String:
	if r.kind in ["ex", "rival", "classmate"]:
		return r.person.first_name
	return TextFormat.line("My %s %s") % [r.title().to_lower(), r.person.first_name]


## Their job title ("" when none), e.g. "Senior Nurse".
static func job_title(state: GameState, r: Relationship) -> String:
	if r.career.is_empty() or state.careers == null:
		return ""
	var job := Job.new()
	job.career_id = r.career
	job.level = r.career_level
	return state.careers.title(job)


## Someone's life for the person sheet (chips) and People cards (note), in order: job, love,
## kids, far away, ill. [{"icon", "chip": "Married to Tom", "note": "married"}]. Love and kids
## only for SOCIAL_KINDS (a parent's partner is the other parent); no job part for teachers,
## children or people not seeded yet.
static func facts(state: GameState, r: Relationship) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if r.life_seeded and r.person.age >= ADULT_AGE and r.kind not in NO_CAREER_KINDS:
		var job := job_title(state, r)
		if r.retired:
			job = TextFormat.line("Retired")
		elif job.is_empty():
			job = TextFormat.line("Between jobs")
		out.append({"icon": "job", "chip": job, "note": job})
	if r.kind in SOCIAL_KINDS:
		if not r.partner_name.is_empty():
			if r.married:
				out.append({"icon": "ring",
						"chip": TextFormat.line("Married to %s") % r.partner_name,
						"note": TextFormat.line("married")})
			else:
				out.append({"icon": "ring",
						"chip": TextFormat.line("Dating %s") % r.partner_name,
						"note": TextFormat.line("dating %s") % r.partner_name})
		if r.kids > 0:
			var kids := TextFormat.line("1 kid") if r.kids == 1 \
					else TextFormat.line("%d kids") % r.kids
			out.append({"icon": "kids", "chip": kids, "note": kids})
	if r.away:
		out.append({"icon": "plane", "chip": TextFormat.line("Lives far away"),
				"note": TextFormat.line("far away")})
	if r.ill:
		out.append({"icon": "doctor", "chip": TextFormat.line("Seriously ill"),
				"note": TextFormat.line("seriously ill")})
	return out


## People card note: "Head Chef · married · 2 kids · far away" ("" when nothing to say).
static func note(state: GameState, r: Relationship) -> String:
	var parts := PackedStringArray()
	for fact in facts(state, r):
		parts.append(String(fact["note"]))
	return " · ".join(parts)


static func _advance_health(state: GameState, r: Relationship,
		changes: Array[Dictionary]) -> void:
	var c := r.person
	if r.ill:
		c.add_stat("health", -ILL_HEALTH_LOSS)
		if state.rng.chance(RECOVER_CHANCE):
			r.ill = false
			_note(state, r, RECOVERED, changes)
		return
	var p := ILL_BASE_CHANCE + maxi(0, c.age - 40) * ILL_AGE_CHANCE
	if c.age >= ADULT_AGE and state.rng.chance(p):
		r.ill = true
		_note(state, r, FELL_ILL, changes)


static func _advance_career(state: GameState, r: Relationship,
		changes: Array[Dictionary]) -> void:
	if r.retired:
		return
	var age := r.person.age
	if not r.career.is_empty():
		if age >= FORCED_RETIRE_AGE or (age >= RETIRE_AGE and state.rng.chance(RETIRE_CHANCE)):
			_note(state, r, RETIRED, changes)
			r.retired = true
			r.career = ""
			r.career_level = 0
		elif state.rng.chance(FIRE_CHANCE * World.fire_factor(state)):
			_note(state, r, FIRED, changes)
			r.career = ""
			r.career_level = 0
		elif r.career_level < _level_count(state, r.career) and state.rng.chance(PROMOTE_CHANCE):
			r.career_level += 1
			_note(state, r, PROMOTED, changes)
		return
	if age < RETIRE_AGE and state.rng.chance(HIRE_CHANCE * World.hire_factor(state)):
		r.career = _pick_career(state, r)
		if not r.career.is_empty():
			r.career_level = 1
			_note(state, r, HIRED, changes)


static func _advance_love(state: GameState, r: Relationship, people: People,
		changes: Array[Dictionary]) -> void:
	var age := r.person.age
	if r.partner_name.is_empty():
		if age <= 70 and state.rng.chance(FIND_PARTNER_CHANCE):
			r.partner_name = _partner_name(state, r, people)
			_note(state, r, DATING, changes)
		return
	if r.married:
		if state.rng.chance(DIVORCE_CHANCE):
			_note(state, r, DIVORCED, changes)
			r.married = false
			r.partner_name = ""
			return
	elif state.rng.chance(MARRY_CHANCE):
		r.married = true
		_note(state, r, MARRIED, changes)
	elif state.rng.chance(SPLIT_CHANCE):
		r.partner_name = ""
		return
	if age < FERTILE_MIN or age > FERTILE_MAX or r.kids >= MAX_KIDS:
		return
	if state.rng.chance(BABY_CHANCE_MARRIED if r.married else BABY_CHANCE_DATING):
		r.kids += 1
		if r.kind == "child" and people != null and people.is_ready():
			var baby := _add_grandchild(state, r, people)
			changes.append({"type": BABY, "text": grandchild_line(baby, r)})
		else:
			_note(state, r, BABY, changes)


static func _advance_home(state: GameState, r: Relationship,
		changes: Array[Dictionary]) -> void:
	if r.away:
		r.add_closeness(-AWAY_DECAY)
		if state.rng.chance(MOVE_BACK_CHANCE):
			r.away = false
			_note(state, r, MOVED_BACK, changes)
	elif r.person.age <= 60 and state.rng.chance(MOVE_AWAY_CHANCE):
		r.away = true
		_note(state, r, MOVED_AWAY, changes)


static func _note(state: GameState, r: Relationship, change: String,
		changes: Array[Dictionary]) -> void:
	changes.append({"type": change, "text": line(state, r, change)})


static func _add_grandchild(state: GameState, parent: Relationship,
		people: People) -> Relationship:
	var baby := people.make(state, people.random_gender(state.rng), 0, parent.person.last_name)
	FamilyLooks.inherit(baby, Looks.of(parent.person), {})
	var r := Relationship.create(baby, "grandchild",
			state.rng.randi_range(40, 60) + roundi(parent.closeness / 5.0), state.player.age)
	r.life_seeded = true
	return state.add_relation(r)


# Parents and grandparents are couples: the partner is the other parent or grandparent.
static func _seed_parent_couple(state: GameState, r: Relationship) -> void:
	var other := {
		"mother": "father", "father": "mother",
		"grandmother": "grandfather", "grandfather": "grandmother",
	}
	for o in state.living([String(other[r.kind])]):
		if o.person.last_name == r.person.last_name:
			r.partner_name = o.person.first_name
			r.married = true
			return


# A career among the person's five best fits, so NPCs' jobs suit them.
static func _pick_career(state: GameState, r: Relationship) -> String:
	var options := state.careers.top_careers(r.person, 5)
	if options.is_empty():
		return ""
	var career: Dictionary = state.rng.pick(options)
	return String(career.get("id", ""))


static func _level_count(state: GameState, career_id: String) -> int:
	return maxi(1, state.careers.level_count(career_id))


static func _partner_name(state: GameState, r: Relationship, people: People) -> String:
	var gender := "male" if r.person.gender == "female" else "female"
	if state.rng.chance(0.08):
		gender = r.person.gender
	if people == null or not people.is_ready():
		return "Alex"
	return people.random_first_name(state.rng, gender, Countries.region(state, state.country))
