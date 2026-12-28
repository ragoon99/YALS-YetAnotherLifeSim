class_name Hobbies
extends RefCounted
## Hobby definitions (hobbies.json) and the Hobbies activity. Two hobbies go on by themselves every
## year, the others are on a break; what I do with them is in Projects. Option ids start with "hobby:".
## Skill (0-100) is never shown as a number. It rusts on a break (LeisureSystem) and helps related
## careers (fit_bonus).
##
## Hobby: {"id", "name" (lower case), "start" (label), "attrs" (trained), "min_age", "from_year"? (first
## calendar year it can start), "cost" (equipment, default economy; free for kids), "careers"? (ids of
## careers it helps), "pro" (the career it can become, see pro_skill), "go_pro" (label), "compete"
## (label), "win" (text, %s = prize), "lose" (text), "prize": [min, max], "idle" and "rust" (texts:
## nothing planned, and long on a break), and what Projects describes}.

const AT_A_TIME := 2
## Those that go on in prison.
const INSIDE: Array[String] = ["writing", "chess", "painting"]
const PRACTICE_GAIN := 4.8
## How much slower it gets near the top.
const STEEP := 1.8
const START_SKILL := 2.0
const YEAR_JOY := 1
## Kinds of hobby ("field") and the perk that makes my first one easy.
const FIELDS := {"sport": "born_athlete", "art": "doodler"}
const HOBBY_XP := 1.1
## What I'm called from these skills on, best first. Up to there I'm a beginner.
const LEVELS := {90: "Master", 70: "Expert", 35: "Skilled"}
const GIFTED_SKILL := 50.0
## My first first (see Projects).
const FIRST_SKILL := 12
## Years without practice before skill starts to rust, and how fast.
const RUST_AFTER := 2
const RUST := 1.0
## Career fit bonus at these skill levels.
const FIT_SKILL := 70
const FIT_BONUS := 5
const EXPERT_SKILL := 90
const EXPERT_FIT_BONUS := 10
## From this skill a hobby opens its career, and from the next one I start a step higher.
const PRO_SKILL := 70
const PRO_HEAD_START := 90
var defs: Array[Dictionary] = []
## What people say when something is for them, by kind.
var takers: Dictionary = {}

var _by_id: Dictionary = {}


## A missing or malformed file leaves the list empty (DataLoader reports the error).
func load_file(path: String) -> void:
	set_data(DataLoader.load_dict(path))


func set_data(data: Dictionary) -> void:
	defs.clear()
	_by_id.clear()
	takers = data.get("takers", {})
	var list: Array = data.get("hobbies", [])
	for def: Dictionary in list:
		defs.append(def)
		_by_id[def["id"]] = def


func get_def(id: String) -> Dictionary:
	return _by_id.get(id, {})


func name_of(id: String) -> String:
	return TextFormat.line(String(get_def(id).get("name", id)))


## Extra career fit from a related hobby (the best one counts).
func fit_bonus(state: GameState, career_id: String) -> int:
	var best := 0
	for id: String in state.leisure.hobbies:
		var careers: Array = get_def(id).get("careers", [])
		if career_id not in careers and career_id != String(get_def(id).get("pro", "")):
			continue
		var skill := state.leisure.skill(id)
		if skill >= EXPERT_SKILL:
			best = maxi(best, EXPERT_FIT_BONUS)
		elif skill >= FIT_SKILL:
			best = maxi(best, FIT_BONUS)
	return best


## My best hobby that can become this career, "" when none is good enough.
func pro_hobby(state: GameState, career_id: String) -> String:
	var best := ""
	for id: String in state.leisure.hobbies:
		if String(get_def(id).get("pro", "")) == career_id and state.leisure.skill(id) >= PRO_SKILL \
				and (best.is_empty() or state.leisure.skill(id) > state.leisure.skill(best)):
			best = id
	return best


## Its skill, 0 when none is good enough.
func pro_skill(state: GameState, career_id: String) -> int:
	return state.leisure.skill(pro_hobby(state, career_id))


## The chance to be taken for what I can do: 44% at skill 70, 74% at 100.
static func pro_chance(skill: int) -> float:
	return (skill - 26) / 100.0


## Whether it goes on by itself. The one that is my job does too, and takes no place.
func goes_on(state: GameState, id: String) -> bool:
	return (id in state.leisure.on_the_go or _is_job(state, id)) \
			and (not state.legal.in_prison() or id in INSIDE)


func has_room(state: GameState) -> bool:
	return places(state).size() < AT_A_TIME


## The ones on the go that take a place.
func places(state: GameState) -> Array[String]:
	return state.leisure.on_the_go.filter(func(id: String) -> bool: return not _is_job(state, id))


func _is_job(state: GameState, id: String) -> bool:
	return state.job != null and state.leisure.hobbies.has(id) \
			and state.job.career_id == String(get_def(id).get("pro", ""))


## Starting one or a contest takes a time slot; what goes on by itself took its own already.
static func takes_slot(option_id: String) -> bool:
	return option_id.get_slice(":", 1) in ["start", "resume", "contest"]


## A year of the ones on the go.
func on_year(state: GameState) -> void:
	while places(state).size() > AT_A_TIME:  # one was my job until now
		state.leisure.on_the_go.erase(places(state)[-1])
	var went_on := 0
	for id: String in state.leisure.hobbies.keys():
		if not goes_on(state, id):
			continue
		train(state, id)
		state.player.add_stat("happiness", YEAR_JOY)
		Projects.on_year(state, id)
		went_on += int(not _is_job(state, id))
	if state.slots.enabled:
		state.slots.left = maxi(state.slots.left - went_on, 0)


## [{"id", "label"}] options for the Hobbies activity: a new one, one on a break, something to work on
## and the contests.
func options(state: GameState) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for id: String in state.leisure.hobbies:
		if not goes_on(state, id):
			if has_room(state) and not id in state.leisure.on_the_go:
				out.append({"id": "hobby:resume:" + id, "label": name_of(id).capitalize()})
			continue
		for choice in Projects.choices(state, id):
			if not choice["off"] and not choice["who"]:
				out.append({"id": choice["id"], "label": choice["name"]})
	if has_room(state):
		for fresh in new_ones(state):
			out.append({"id": fresh["id"], "label": fresh["label"]})
	return out


## The ones I could take up: [{"id": option id, "hobby", "name", "label", "sub", "note": its price}].
func new_ones(state: GameState) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for def in defs:
		var id := String(def["id"])
		if state.leisure.hobbies.has(id) or state.player.age < int(def.get("min_age", 0)) \
				or not state.launched(def) or (state.legal.in_prison() and id not in INSIDE):
			continue
		var cost := price(state, int(def.get("cost", 0)))
		out.append({"id": "hobby:start:" + id, "hobby": id, "name": name_of(id).capitalize(),
				"label": TextFormat.line(String(def["start"])),
				"sub": TextFormat.line("First: %s") % Projects.within(def["firsts"][0]),
				"note": TextFormat.line("Free") if cost <= 0 else TextFormat.money(cost)})
	return out


## The ones I have, best first: [{"id", "name", "skill", "level", "since" ("" when I don't remember),
## "goes_on", "work": what I'm working on, "" for nothing, "sub", "pro": see _pro_view}].
func sheet(state: GameState) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for id: String in state.leisure.hobbies:
		if not get_def(id).is_empty():
			out.append(view(state, id))
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return int(a["skill"]) > int(b["skill"]) if a["skill"] != b["skill"] else a["name"] < b["name"])
	return out


## One of sheet().
func view(state: GameState, id: String) -> Dictionary:
	var def := get_def(id)
	var leisure := state.leisure
	var skill := leisure.skill(id)
	var going := goes_on(state, id)
	var work := Projects.title(state, id)
	var idle := state.player.age - int(leisure.last_practice.get(id, state.player.age))
	var sub := TextFormat.line(String(def["idle"]))
	if not going:
		sub = TextFormat.line("Waits until I'm out") if id in leisure.on_the_go \
				else TextFormat.line("On a break") if idle < 1 \
				else TextFormat.line("One year off") if idle == 1 \
				else TextFormat.line("%d years off") % idle
		if idle > RUST_AFTER:
			sub += ". " + TextFormat.line(String(def["rust"]))
	elif not work.is_empty():
		sub = "%s · %s" % [work, TextFormat.lower_first(Projects.when_done(state, id))]
	return {
		"id": id,
		"name": name_of(id).capitalize(),
		"skill": skill,
		"level": TextFormat.line(level(skill)),
		"since": TextFormat.line("since I was %d") % leisure.since[id] if leisure.since.has(id) else "",
		"goes_on": going,
		"work": work,
		"sub": sub,
		"pro": _pro_view(state, def, skill),
	}


func prompt(state: GameState) -> String:
	if state.leisure.hobbies.is_empty():
		return TextFormat.line("None yet. Scrolling doesn't count, apparently.")
	return TextFormat.line("Two at a time. They go on while I live my life.")


## "start" and "resume" may end with the hobby that takes a break for it, "work" and "give" with a
## person's id.
func do_option(state: GameState, option_id: String) -> String:
	var parts := option_id.split(":")
	var verb := parts[1] if parts.size() > 1 else ""
	var id := parts[2] if parts.size() > 2 else ""
	var more := parts[3] if parts.size() > 3 else ""
	if verb == "give":
		return Projects.give(state, int(id), int(more))
	if verb == "sell":
		return Projects.sell(state, int(id))
	if get_def(id).is_empty():
		push_error("Hobbies: unknown option " + option_id)
		return ""
	match verb:
		"start":
			return _start(state, id, more)
		"resume":
			return _resume(state, id, more)
		"rest":
			state.leisure.on_the_go.erase(id)
			return TextFormat.line("A break from %s. It'll wait. It's good at that.") % name_of(id)
		"work":
			return Projects.start(state, id, more, int(parts[4]) if parts.size() > 4 else 0)
		"stop":
			return Projects.stop(state, id)
		"contest":
			Projects.enter_contest(state, id)
			return ""
	push_error("Hobbies: unknown option " + option_id)
	return ""


## Adds skill and attribute XP for a year of practice. Returns nothing; used by events too.
func train(state: GameState, id: String, scale: float = 1.0) -> void:
	var p := state.player
	var attrs: Array = get_def(id).get("attrs", [])
	learn(state, id, scale)
	state.leisure.last_practice[id] = p.age
	var xp_mult := Bonuses.xp_multiplier(state.bonuses)
	for attr: String in attrs:
		Attributes.add_xp(p, attr, HOBBY_XP * scale * xp_mult)


## Only the skill, so many times a year's worth.
func learn(state: GameState, id: String, years: float) -> void:
	state.leisure.add_skill(id, _gain(state, id) * years)


## Problems in hobbies.json data, for the content linter (career_ids: valid career ids).
static func validate(data: Dictionary, career_ids: Dictionary) -> Array[String]:
	var problems: Array[String] = []
	var ids := {}
	var list: Array = data.get("hobbies", [])
	if list.is_empty():
		problems.append("no hobbies")
	for def: Dictionary in list:
		var id := String(def.get("id", ""))
		if id.is_empty() or ids.has(id):
			problems.append("missing or duplicate hobby id '%s'" % id)
		ids[id] = true
		for key: String in ["name", "start", "compete", "win", "lose", "go_pro",
				"idle", "rust"]:
			if String(def.get(key, "")).is_empty():
				problems.append("%s: missing %s" % [id, key])
		if "%s" not in String(def.get("win", "")):
			problems.append("%s: win text needs %%s for the prize" % id)
		if def.has("from_year") and typeof(def["from_year"]) not in [TYPE_INT, TYPE_FLOAT]:
			problems.append("%s: from_year must be a number" % id)
		var attrs: Array = def.get("attrs", [])
		if attrs.is_empty():
			problems.append("%s: no attrs" % id)
		for attr: Variant in attrs:
			if String(attr) not in LifeConst.ATTRIBUTES:
				problems.append("%s: unknown attribute '%s'" % [id, attr])
		var careers: Array = def.get("careers", [])
		for c: Variant in careers:
			if not career_ids.is_empty() and not career_ids.has(String(c)):
				problems.append("%s: unknown career '%s'" % [id, c])
		if not career_ids.is_empty() and not career_ids.has(String(def.get("pro", ""))):
			problems.append("%s: unknown pro career '%s'" % [id, def.get("pro", "")])
		var prize: Variant = def.get("prize")
		if typeof(prize) != TYPE_ARRAY or (prize as Array).size() != 2 \
				or int(prize[0]) < 0 or int(prize[0]) > int(prize[1]):
			problems.append("%s: prize must be [min, max]" % id)
		if int(def.get("cost", -1)) < 0:
			problems.append("%s: cost must be >= 0" % id)
		problems.append_array(Projects.validate(def))
	for kind: String in ["spouse", "partner", "mother", "father", "sibling", "child", "grandparent",
			"friend"]:
		if String((data.get("takers", {}) as Dictionary).get(kind, "")).is_empty():
			problems.append("takers: missing %s" % kind)
	return problems


# The job a hobby can become: {"career", "name", "label" (what I'd do), "closed" (why I can't try
# now, "" when I can), "locked" (my skill is missing), "odds" (percent), "title" and "salary"
# (where I'd start)}.
func _pro_view(state: GameState, def: Dictionary, skill: int) -> Dictionary:
	var id := String(def["pro"])
	if state.careers == null or state.careers.get_career(id).is_empty():
		return {}
	var career := state.careers.get_career(id)
	var closed := ""
	if state.job != null and state.job.career_id == id:
		closed = TextFormat.line("That's my job now")
	elif skill < PRO_SKILL:
		closed = TextFormat.line("When I'm an expert")
	elif state.player.age < int(career["min_age"]):
		closed = TextFormat.line("From age %d") % int(career["min_age"])
	elif state.education.in_school():
		closed = TextFormat.line("After school")
	elif state.retired:
		closed = TextFormat.line("I'm retired")
	elif "job:" + id in state.applications:
		closed = TextFormat.line("I tried this year")
	var level := state.careers.start_level(state, career)
	return {
		"career": id,
		"name": state.careers.career_name(id),
		"label": TextFormat.line(String(def["go_pro"])),
		"closed": closed,
		"locked": skill < PRO_SKILL,
		"odds": roundi(Careers.apply_chance(state, career) * 100),
		"title": state.careers.level_title(id, level),
		"salary": Careers.local_salary(state, career, level, Careers.player_fit(state, career)),
	}


# Fast at first, slow near the top.
func _gain(state: GameState, id: String) -> float:
	var attrs: Array = get_def(id).get("attrs", [])
	var total := 0
	for attr: String in attrs:
		total += state.player.get_attr(attr)
	var avg := total / maxi(attrs.size(), 1)
	var skill := float(state.leisure.hobbies.get(id, 0.0))
	return PRACTICE_GAIN * (0.6 + avg / 100.0) * pow(1.0 - skill / 100.0, STEEP)


## "Beginner" and up: a key, to translate.
static func level(skill: int) -> String:
	for from: int in LEVELS:
		if skill >= from:
			return LEVELS[from]
	return "Beginner"


## My parents pay while I'm a child.
func price(state: GameState, base: int) -> int:
	return 0 if state.player.age < Attributes.ADULT_AGE else Countries.scale_money(state, base)


## How good I am when I begin: already skilled at my first sport with Athletic Lineage, and at my first
## art or music with Doodler ("field" in the data).
func start_skill(state: GameState, id: String) -> float:
	var perk: String = FIELDS.get(get_def(id).get("field", ""), "")
	if perk.is_empty() or not Perks.is_ready(state, perk):
		return START_SKILL
	Perks.use(state, perk)
	return GIFTED_SKILL


func _start(state: GameState, id: String, resting: String) -> String:
	var cost := price(state, int(get_def(id).get("cost", 0)))
	if not state.player.can_pay(cost):
		return TextFormat.line("I can't afford the gear. I'll admire it through the shop window.")
	if not _make_room(state, resting):
		return ""
	state.player.money -= cost
	state.leisure.take_up(id, start_skill(state, id), state.player.age, true)
	Projects.meet_teacher(state, id)
	train(state, id)
	state.player.add_stat("happiness", 3)
	return TextFormat.line("I took up %s. Everyone I know has been told.") % name_of(id)


func _resume(state: GameState, id: String, resting: String) -> String:
	if id in state.leisure.on_the_go or not state.leisure.hobbies.has(id) \
			or not _make_room(state, resting):
		return ""
	state.leisure.on_the_go.append(id)
	return TextFormat.line("Back to %s. It pretended not to have noticed I was gone.") % name_of(id)


func _make_room(state: GameState, resting: String) -> bool:
	if has_room(state):
		return true
	if resting not in places(state):
		return false
	state.leisure.on_the_go.erase(resting)
	while not has_room(state):
		state.leisure.on_the_go.erase(places(state)[-1])
	return true
