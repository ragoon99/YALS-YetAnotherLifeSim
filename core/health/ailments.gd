class_name Ailments
extends RefCounted
## Ailment definitions (ailments.json): illnesses, injuries, mental health and addictions,
## how they start, what they do each year and how they are treated.
##
## Ailment: {"id", "name" (lower case, "the flu"), "kind" (see KINDS), "min_age",
## "chance" (yearly onset at min_age; 0 = only from events), "per_decade"? (onset multiplier
## per decade past min_age), "attr"? (high values protect), "mood"? (unhappiness raises the
## onset), "lifestyle"? (workouts and diets lower it), "risk"? ({ailment id: multiplier}),
## "hidden"? (unknown until diagnosed), "serious"? (it gets a card of its own), "health"/"happiness"/"looks"/"money"? (yearly, <= 0;
## money in the default economy), "recover" (yearly chance it goes away by itself),
## "fatal"? (yearly death chance), "death"? (cause of death), "onset" (log text),
## "treatments": [Treatment]}.
## Treatment: {"id", "name", "cost" (default economy), "success", "result": "cure"|"manage",
## "attr"? (scales success), "basic"? (offered in prison), "risk"? ({"ailment", "chance"}),
## "success_text", "fail_text"}.
## An addiction also has "habit" (log text of the first step), "worse" (of the last one), "title"
## and "line" (its own sheet), "clean" ("years without a bet"), "family" (yearly closeness, <= 0),
## and may have "deepen" (yearly chance that the habit becomes a problem by itself), "tries" (true:
## once isn't a habit yet, twice in two years is), "police" (yearly chance of an arrest for
## possession) and "topic" (what hides it, see GameState.shows).

const KINDS: Array[String] = ["illness", "injury", "mental", "addiction"]
const RESULTS: Array[String] = ["cure", "manage"]
const MAX_ONSET := 0.5
## Managed ailments do this share of their yearly harm and death chance.
const MANAGED_FACTOR := 0.25
const FIT_FACTOR := 0.7
const DIET_FACTOR := 0.8
const MAX_TREATMENT := 0.95
## Share of the price paid where healthcare is free (prescription fees).
const COPAY := 0.1
## A second time counts within this many years (see "tries").
const TRY_YEARS := 2
## Yearly harm of an addiction that is out of control, and what it takes off a try to quit.
const OUT_OF_CONTROL_FACTOR := 2.0
const OUT_OF_CONTROL_PENALTY := 0.1
## Someone who knows helps.
const HELP_BONUS := 0.15
const MIN_TREATMENT := 0.05

var defs: Array[Dictionary] = []

var _by_id: Dictionary = {}


## A missing or malformed file leaves the list empty (DataLoader reports the error).
func load_file(path: String) -> void:
	set_data(DataLoader.load_dict(path))


func set_data(data: Dictionary) -> void:
	defs.clear()
	_by_id.clear()
	var list: Array = data.get("ailments", [])
	for def: Dictionary in list:
		defs.append(def)
		_by_id[def["id"]] = def


func get_def(id: String) -> Dictionary:
	return _by_id.get(id, {})


func has_id(id: String) -> bool:
	return _by_id.has(id)


func name_of(id: String) -> String:
	return TextFormat.line(String(get_def(id).get("name", id)))


## The flu and the like, which pass a hardy person by.
static func is_small_illness(def: Dictionary) -> bool:
	return def["kind"] == "illness" and not bool(def.get("serious", false))


func is_addiction(id: String) -> bool:
	return String(get_def(id).get("kind", "")) == "addiction"


## Yearly chance that the player develops this ailment now.
func onset_chance(state: GameState, def: Dictionary) -> float:
	var p := state.player
	var health := state.health
	var min_age := int(def.get("min_age", 0))
	if p.age < min_age:
		return 0.0
	var chance := float(def.get("chance", 0.0))
	chance *= pow(float(def.get("per_decade", 1.0)), (p.age - min_age) / 10.0)
	if def.has("attr"):
		chance *= protect_factor(p.get_attr(String(def["attr"])))
	if bool(def.get("mood", false)):
		chance *= 1.0 + maxi(0, 50 - p.get_stat("happiness")) / 50.0
	if bool(def.get("lifestyle", false)):
		if health.fit(p.age):
			chance *= FIT_FACTOR
		if health.dieted(p.age):
			chance *= DIET_FACTOR
	var risk: Dictionary = def.get("risk", {})
	for other: String in risk:
		if health.has(other):
			chance *= float(risk[other])
	return minf(chance, MAX_ONSET)


## 1.5 at 0, 1.0 at 50, 0.5 at 100: a high attribute makes bad things less likely.
static func protect_factor(value: int) -> float:
	return 1.5 - value / 100.0


## Gives the player an ailment (no-op if they have it already). Addictions and other ailments
## with an "attr" are resisted by it when chance < 1. An addiction starts as a habit; the next
## time, in a later year, makes it a problem, and so does the first time after I quit.
## Returns true if it took hold or got a step worse.
func contract(state: GameState, id: String, chance: float = 1.0) -> bool:
	var def := get_def(id)
	var health := state.health
	if def.is_empty() or health.has(id) or not state.shows(def) \
			or (is_small_illness(def) and Perks.has(state, "hardy")):
		return false
	feed(state, id)
	if chance < 1.0:
		if def.has("attr"):
			chance *= protect_factor(state.player.get_attr(String(def["attr"])))
		if not state.rng.chance(chance):
			return false
	if is_addiction(id) and not health.sober.has(id):
		var age := state.player.age
		if not health.habits.has(id):
			if bool(def.get("tries", false)):
				var before := int(health.tried.get(id, Health.NEVER))
				health.tried[id] = age
				if age - before > TRY_YEARS:
					return false
			health.habits[id] = {"since": age, "last": age}
			state.log_entry(TextFormat.line(String(def.get("habit", ""))))
			return true
		if int(health.habits[id]["since"]) == age:
			return false
	var known := not bool(def.get("hidden", false))
	health.add(id, state.player.age, known)
	if known:
		tell(state, def, TextFormat.line(String(def.get("onset", ""))))
	return true


## Logs that I have it. A "serious" one is something big (see BigMoments).
func tell(state: GameState, def: Dictionary, text: String) -> void:
	if not bool(def.get("serious", false)):
		state.log_entry(text)
		return
	BigMoments.tell(state, "ill", text, {"name": TextFormat.upper_first(name_of(def["id"])),
			"sub": TextFormat.line("Diagnosis")})


## A habit doesn't fade in a year I gave in to it.
func feed(state: GameState, id: String) -> void:
	if state.health.habits.has(id):
		state.health.habits[id]["last"] = state.player.age


## Removes an ailment. Cured addictions start a sober streak (see HealthSystem relapses).
func cure(state: GameState, id: String) -> void:
	var health := state.health
	health.habits.erase(id)
	if not health.has(id):
		return
	health.remove(id)
	if is_addiction(id):
		health.sober[id] = 0


func treatments(id: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var list: Array = get_def(id).get("treatments", [])
	for t: Dictionary in list:
		out.append(t)
	return out


func get_treatment(id: String, treatment_id: String) -> Dictionary:
	for t in treatments(id):
		if t["id"] == treatment_id:
			return t
	return {}


## id: the ailment, to count who helps and how bad it is.
static func treatment_chance(state: GameState, treatment: Dictionary, id := "",
		bonus := 0.0) -> float:
	if quits_at_once(state, id):
		return 1.0
	var chance := float(treatment.get("success", 0.0))
	if treatment.has("attr"):
		chance *= 0.5 + state.player.get_attr(String(treatment["attr"])) / 100.0
	if state.health.helpers.has(id):
		chance += HELP_BONUS
	if state.health.stage_of(id) == Health.OUT_OF_CONTROL:
		chance -= OUT_OF_CONTROL_PENALTY
	return clampf(chance + bonus, MIN_TREATMENT, MAX_TREATMENT)


## The first try to quit something works, with Cold Turkey.
static func quits_at_once(state: GameState, id: String) -> bool:
	return Perks.is_ready(state, "cold_turkey") and state.ailments != null \
			and state.ailments.is_addiction(id)


## What the player pays for a price from the data: free for kids and prisoners, a small fee
## where healthcare is free, the country's prices elsewhere.
static func price(state: GameState, base: int) -> int:
	if state.player.age < 18 or state.legal.in_prison():
		return 0
	var amount := Countries.scale_money(state, base)
	if bool(Countries.law(state, "free_healthcare")):
		amount = roundi(amount * COPAY)
	return amount


## Problems in ailments.json data, for the content linter.
static func validate(data: Dictionary) -> Array[String]:
	var problems: Array[String] = []
	var ids := {}
	var list: Array = data.get("ailments", [])
	if list.is_empty():
		problems.append("no ailments")
	for def: Dictionary in list:
		var id := String(def.get("id", ""))
		if id.is_empty() or ids.has(id):
			problems.append("missing or duplicate ailment id '%s'" % id)
		ids[id] = true
	for def: Dictionary in list:
		problems.append_array(_validate_def(def, ids))
	return problems


static func _validate_def(def: Dictionary, ids: Dictionary) -> Array[String]:
	var problems: Array[String] = []
	var id := String(def.get("id", ""))
	for key: String in ["name", "onset"]:
		if String(def.get(key, "")).is_empty():
			problems.append("%s: missing %s" % [id, key])
	if String(def.get("kind", "")) not in KINDS:
		problems.append("%s: kind must be one of %s" % [id, KINDS])
	if def.has("attr") and String(def["attr"]) not in LifeConst.ATTRIBUTES:
		problems.append("%s: unknown attribute '%s'" % [id, def["attr"]])
	if String(def.get("kind", "")) == "addiction":
		for key: String in ["habit", "worse", "title", "line", "clean"]:
			if String(def.get(key, "")).is_empty():
				problems.append("%s: an addiction needs '%s'" % [id, key])
	for key: String in ["chance", "recover", "fatal", "deepen", "police"]:
		var value := float(def.get(key, 0.0))
		if value < 0.0 or value > 1.0:
			problems.append("%s: %s must be 0–1" % [id, key])
	if float(def.get("fatal", 0.0)) > 0.0 and String(def.get("death", "")).is_empty():
		problems.append("%s: fatal needs a death cause" % id)
	for key: String in ["health", "happiness", "looks", "money", "family"]:
		if int(def.get(key, 0)) > 0:
			problems.append("%s: yearly %s must be <= 0" % [id, key])
	var risk: Dictionary = def.get("risk", {})
	for other: String in risk:
		if not ids.has(other):
			problems.append("%s: risk names unknown ailment '%s'" % [id, other])
	var list: Array = def.get("treatments", [])
	if list.is_empty():
		problems.append("%s: no treatments" % id)
	for t: Dictionary in list:
		problems.append_array(_validate_treatment(id, t, ids))
	return problems


static func _validate_treatment(id: String, t: Dictionary, ids: Dictionary) -> Array[String]:
	var problems: Array[String] = []
	var where := "%s/%s" % [id, t.get("id", "?")]
	for key: String in ["id", "name", "success_text", "fail_text"]:
		if String(t.get(key, "")).is_empty():
			problems.append("%s: missing %s" % [where, key])
	if String(t.get("result", "")) not in RESULTS:
		problems.append("%s: result must be cure or manage" % where)
	var success := float(t.get("success", -1.0))
	if success <= 0.0 or success > 1.0:
		problems.append("%s: success must be above 0 and at most 1" % where)
	if int(t.get("cost", -1)) < 0:
		problems.append("%s: cost must be >= 0" % where)
	if t.has("attr") and String(t["attr"]) not in LifeConst.ATTRIBUTES:
		problems.append("%s: unknown attribute '%s'" % [where, t["attr"]])
	if t.has("risk"):
		var risk: Dictionary = t["risk"]
		if not ids.has(String(risk.get("ailment", ""))):
			problems.append("%s: risk names unknown ailment" % where)
	return problems
