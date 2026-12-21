class_name Crew
extends RefCounted
## The people at my full-time job: a boss and a few coworkers, kept as Relationships. They come
## with the job and leave with it (close ones stay as friends). Each year they get a mood, some
## leave, and they help or hurt my performance. Needs Office data; without it jobs have no crew.

const BOSS := "boss"
const COWORKER := "coworker"
const KINDS: Array[String] = [BOSS, COWORKER]
## Things someone remembers (Relationship.marks).
const GRUDGE := "grudge"
const OWES_ME := "owes_me"
const VALUES_KNOWN := "values_known"
const MARKS: Array[String] = [GRUDGE, OWES_ME, VALUES_KNOWN]
const VALUE_PREFIX := "value:"
const LIFE_PREFIX := "life_"
const COWORKERS := 3
const NAME_TRIES := 5
const BOSS_OLDER: Array[int] = [6, 20]
const COWORKER_SPREAD := 10
const MIN_AGE := 19
const RETIRE_AGE := 65
const START_CLOSENESS: Array[int] = [30, 55]
## From this closeness someone stays a friend when one of us leaves.
const FRIEND_CLOSENESS := 70
const BOSS_LEAVES := 0.05
const COWORKER_LEAVES := 0.06
const INSIDE_HIRE := 0.5
## Yearly performance: (boss closeness - 50) / BOSS_DIVISOR, sabotage and returned favours.
const BOSS_DIVISOR := 15.0
const SABOTAGE_CHANCE := 0.35
const SABOTAGE := -6
const FAVOUR_CHANCE := 0.4
const FAVOUR := 6
const VALUE_CLOSENESS := 4
const GOOD_RESULTS := 70
const FORGIVE_CLOSENESS := 45
## From this performance on a coworker wants my next promotion too.
const CONTENDER_PERFORMANCE := 60


## True when the current job has coworkers.
static func works_here(state: GameState) -> bool:
	if state.job == null or state.careers == null or state.office_data == null \
			or not state.office_data.is_ready():
		return false
	return not bool(state.careers.get_career(state.job.career_id).get("part_time", false))


static func boss(state: GameState) -> Relationship:
	var bosses := state.living([BOSS])
	return bosses[0] if not bosses.is_empty() else null


static func coworkers(state: GameState) -> Array[Relationship]:
	return state.living([COWORKER])


## The coworker after the same promotion as me, or null.
static func contender(state: GameState) -> Relationship:
	if state.job == null or state.job.contender == 0:
		return null
	var r := state.find_relation(state.job.contender)
	return r if r != null and r.is_alive() and r.kind == COWORKER else null


## Gives a new job its people, and takes them away once I've left it.
static func sync(state: GameState, people: People) -> void:
	if not works_here(state) or people == null or not people.is_ready():
		_leave(state)
		return
	if state.job.crew:
		return
	_leave(state)
	state.job.crew = true
	_hire(state, people, BOSS)
	for i in COWORKERS:
		_hire(state, people, COWORKER)
	for r in state.living(KINDS):
		_set_mood(state, r, false)


## A year at work before my review: helps and hurts. Returns the performance change.
static func year_effect(state: GameState) -> int:
	var delta := 0
	var job := state.job
	var b := boss(state)
	if b != null:
		delta += roundi((b.closeness - 50) / BOSS_DIVISOR)
		if _likes_my_work(b, job):
			b.add_closeness(VALUE_CLOSENESS)
	for r in state.living(KINDS):
		if GRUDGE in r.marks:
			if r.closeness >= FORGIVE_CLOSENESS:
				r.marks.erase(GRUDGE)
			elif state.rng.chance(SABOTAGE_CHANCE):
				delta += SABOTAGE
				state.log_entry(TextFormat.line(
						"%s told the whole office about my worst mistake. With slides.")
						% r.person.first_name)
		elif OWES_ME in r.marks and state.rng.chance(FAVOUR_CHANCE):
			r.marks.erase(OWES_ME)
			delta += FAVOUR
			state.log_entry(TextFormat.line("%s paid me back: they saved my project at the last minute.")
					% r.person.first_name)
	return delta


## After my review: who left, who is new, who wants my promotion, and everyone's mood.
## quiet: nobody leaves this year (a promotion race is on).
static func on_year(state: GameState, people: People, quiet: bool) -> void:
	var job := state.job
	job.news = {}
	if not job.crew or people == null or not people.is_ready():
		return
	if not quiet:
		_turnover(state, people)
	if boss(state) == null:
		_new_boss(state, people)
	while coworkers(state).size() < COWORKERS:
		_hire(state, people, COWORKER)
	_pick_contender(state)
	var joked := false
	for r in state.living(KINDS):
		if state.office_data.mood(r.mood).get("when", "") == "life" and r.mood_fresh:
			r.mood_fresh = false
			continue
		_set_mood(state, r, joked)
		joked = joked or bool(state.office_data.mood(r.mood).get("joke", false))


## Something happened in their own life (an NpcLife change): it's their mood this year.
static func note_life(state: GameState, r: Relationship, change: String) -> void:
	var id := LIFE_PREFIX + change
	if state.office_data != null and not state.office_data.mood(id).is_empty():
		r.mood = id
		r.mood_fresh = true


## A coworker takes over as my boss; the old one is gone.
static func make_boss(state: GameState, r: Relationship) -> void:
	for old in state.living([BOSS]):
		_remove(state, old)
	r.kind = BOSS
	r.marks.erase(OWES_ME)
	_give_value(state, r)
	if state.job.contender == r.person.id:
		state.job.contender = 0
	_set_mood(state, r, false)


static func mark(r: Relationship, id: String, on := true) -> void:
	if not on:
		r.marks.erase(id)
	elif id not in r.marks:
		r.marks.append(id)


## What the boss values, as an Office value, or {} for anyone else.
static func value_of(state: GameState, r: Relationship) -> Dictionary:
	return state.office_data.value(_value_id(r)) if state.office_data != null else {}


## The line under someone's name: {"text", "tone"}.
static func mood_line(state: GameState, r: Relationship) -> Dictionary:
	var mood := state.office_data.mood(r.mood)
	if mood.is_empty():
		return {"text": "", "tone": "plain"}
	return {"text": TextFormat.format(state, mood["text"], r), "tone": mood["tone"]}


## Who the Work page lists: the boss, whoever is after my promotion, then the others.
static func rows(state: GameState) -> Array[Dictionary]:
	var people := state.living(KINDS)
	var wants := contender(state)
	var rank := func(r: Relationship) -> int: return 0 if r.kind == BOSS else 1 if r == wants else 2
	var order := people.duplicate()
	order.sort_custom(func(a: Relationship, b: Relationship) -> bool:
		var ra := int(rank.call(a))
		var rb := int(rank.call(b))
		return ra < rb or (ra == rb and people.find(a) < people.find(b)))
	var out: Array[Dictionary] = []
	for r: Relationship in order:
		var line := mood_line(state, r)
		out.append({"id": r.person.id, "person": r.person, "name": r.person.first_name,
				"role": role(state, r), "text": line["text"], "tone": line["tone"],
				"closeness": r.closeness, "bubble": _bubble(state, r)})
	return out


## "Boss", "Coworker", or "New" in someone's first year (not in mine).
static func role(state: GameState, r: Relationship) -> String:
	return TextFormat.line("New") if _is_new(state, r) else r.title()


## Pills on their sheet: [{"text", "kind": positive, negative, gold or neutral}].
static func chips(state: GameState, r: Relationship) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var wants := contender(state)
	if GRUDGE in r.marks:
		out.append({"text": TextFormat.line("Holds a grudge"), "kind": "negative"})
	elif wants != null and wants == r:
		out.append({"text": TextFormat.line("After my promotion"), "kind": "gold"})
	elif OWES_ME in r.marks:
		out.append({"text": TextFormat.line("Owes me one"), "kind": "positive"})
	var mood := state.office_data.mood(r.mood)
	if mood.has("chip"):
		out.append({"text": TextFormat.line(mood["chip"]), "kind": {"good": "positive",
				"bad": "negative"}.get(mood["tone"], "neutral")})
	if r.kind == BOSS and VALUES_KNOWN in r.marks:
		out.append({"text": TextFormat.line(value_of(state, r)["chip"]), "kind": "neutral"})
	if r.kind == COWORKER and r.partner_name.is_empty():
		out.append({"text": TextFormat.line("Single"), "kind": "neutral"})
	return out


## What they say when I walk up: the same all year, without touching the dice.
static func saying(state: GameState, r: Relationship) -> String:
	var tone := String(state.office_data.mood(r.mood).get("tone", "plain"))
	var key := "%s_%s" % [r.kind, "plain" if tone == "risky" else tone]
	var wants := contender(state)
	if GRUDGE in r.marks:
		key = GRUDGE
	elif wants != null and wants == r:
		key = "contender"
	elif OWES_ME in r.marks:
		key = OWES_ME
	var lines := state.office_data.sayings(key)
	if lines.is_empty():
		return ""
	return TextFormat.line(lines[(r.person.id + state.player.age) % lines.size()])


# The picture in their bubble: "storm", "bang", "dots", "heart" or "" (nothing to say).
static func _bubble(state: GameState, r: Relationship) -> String:
	if GRUDGE in r.marks:
		return "bang"
	match String(state.office_data.mood(r.mood).get("tone", "plain")):
		"bad":
			return "storm" if r.kind == BOSS else "bang"
		"risky":
			return "dots"
		"good":
			return "heart"
	return ""


static func _likes_my_work(b: Relationship, job: Job) -> bool:
	match _value_id(b):
		"effort":
			return job.style == Job.ALL_IN
		"calm":
			return job.style in [Job.STEADY, Job.COAST]
		"charm":
			return job.style == Job.POLITICS
		"results":
			return job.performance >= GOOD_RESULTS
	return false


static func _value_id(r: Relationship) -> String:
	for m in r.marks:
		if m.begins_with(VALUE_PREFIX):
			return m.trim_prefix(VALUE_PREFIX)
	return ""


static func _give_value(state: GameState, r: Relationship) -> void:
	if _value_id(r).is_empty() and not state.office_data.values.is_empty():
		var picked: Dictionary = state.rng.pick(state.office_data.values)
		r.marks.append(VALUE_PREFIX + String(picked["id"]))


static func _is_new(state: GameState, r: Relationship) -> bool:
	return r.kind == COWORKER and state.job != null and r.met_age == state.player.age \
			and r.met_age > state.job.started_age


static func _hire(state: GameState, people: People, kind: String) -> Relationship:
	var rng := state.rng
	var my_age := state.player.age
	var age := my_age + rng.randi_range(BOSS_OLDER[0], BOSS_OLDER[1]) if kind == BOSS \
			else my_age + rng.randi_range(-COWORKER_SPREAD, COWORKER_SPREAD)
	var taken := state.living(KINDS).map(func(r: Relationship) -> String: return r.person.first_name)
	var person := people.make(state, people.random_gender(rng), clampi(age, MIN_AGE, RETIRE_AGE - 2))
	for i in NAME_TRIES:  # two Li Nas at one desk would be confusing
		if person.first_name not in taken:
			break
		person.first_name = people.random_first_name(rng, person.gender,
				Countries.region(state, state.country))
	var r := Relationship.create(person, kind,
			rng.randi_range(START_CLOSENESS[0], START_CLOSENESS[1]), my_age)
	var job := state.job
	r.career = job.career_id
	r.career_level = mini(job.level + int(kind == BOSS),
			maxi(1, state.careers.level_count(job.career_id)))
	if kind == BOSS:
		_give_value(state, r)
	return state.add_relation(r)


# At most one goodbye a year. The news line says who left and who came.
static func _turnover(state: GameState, people: People) -> void:
	var leaver: Relationship = null
	for r in state.living(KINDS):
		var chance := BOSS_LEAVES if r.kind == BOSS else COWORKER_LEAVES
		if r.person.age >= RETIRE_AGE or state.rng.chance(chance):
			leaver = r
			break
	if leaver == null:
		return
	var office := state.office_data
	var lines := office.texts("retiring" if leaver.person.age >= RETIRE_AGE else "leaving")
	var parts := PackedStringArray([TextFormat.format(state, state.rng.pick(lines), leaver)])
	var was_boss := leaver.kind == BOSS
	_remove(state, leaver)
	var next := _new_boss(state, people) if was_boss else _hire(state, people, COWORKER)
	if not was_boss:
		parts.append(TextFormat.line("%s is new.") % next.person.first_name)
	elif GRUDGE in next.marks:
		parts.append(TextFormat.line("%s is my boss now, and hasn't forgiven me.")
				% next.person.first_name)
	else:
		parts.append(TextFormat.line("%s is my boss now.") % next.person.first_name)
	state.job.news = {"text": " ".join(parts), "person": next.person.id}


static func _new_boss(state: GameState, people: People) -> Relationship:
	var inside := coworkers(state)
	if not inside.is_empty() and state.rng.chance(INSIDE_HIRE):
		var r: Relationship = state.rng.pick(inside)
		make_boss(state, r)
		return r
	return _hire(state, people, BOSS)


static func _pick_contender(state: GameState) -> void:
	var job := state.job
	if job.performance < CONTENDER_PERFORMANCE \
			or job.level >= state.careers.level_count(job.career_id):
		job.contender = 0
	elif contender(state) == null:
		var picked: Relationship = state.rng.pick(coworkers(state))
		job.contender = picked.person.id


# joked: someone already has this year's joke.
static func _set_mood(state: GameState, r: Relationship, joked: bool) -> void:
	var office := state.office_data
	var wants := contender(state)
	var why := ""
	if GRUDGE in r.marks:
		why = GRUDGE
	elif wants != null and wants == r:
		why = "contender"
	elif OWES_ME in r.marks:
		why = OWES_ME
	elif _is_new(state, r):
		why = "new"
	var pool := office.moods_for(r.kind, why).filter(func(m: Dictionary) -> bool:
		return m["id"] != r.mood and not (joked and bool(m.get("joke", false))))
	if not pool.is_empty():
		var picked: Dictionary = state.rng.pick(pool)
		r.mood = picked["id"]


static func _leave(state: GameState) -> void:
	for r in state.living(KINDS):
		_remove(state, r)


# Close ones stay in my life as friends.
static func _remove(state: GameState, r: Relationship) -> void:
	r.mood = ""
	if r.closeness >= FRIEND_CLOSENESS:
		r.kind = "friend"
		r.marks.clear()
		return
	state.relations.erase(r)
	state.recent_people.erase(r.person.id)
