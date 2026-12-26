class_name Health
extends RefCounted
## The player's medical record: current ailments, addictions in recovery and fitness habits.
## Saved inside GameState. Rules live in Ailments, Addiction, Clinic and HealthSystem.

## Recovering addicts stop risking a relapse after this many sober years.
const SOBER_SAFE_YEARS := 10
## How far an addiction has come. A habit isn't an ailment yet (see habits).
const NONE := 0
const HABIT := 1
const PROBLEM := 2
const OUT_OF_CONTROL := 3
const NEVER := -100

## Current ailments: {"id": String, "since": int (age), "known": bool, "managed": bool,
## "stage": PROBLEM or OUT_OF_CONTROL (addictions), "calm": age it was last held back (the start
## of the problem, or the latest try to quit)}.
## Unknown (hidden) ailments still do harm until a checkup or symptoms reveal them.
var ailments: Array[Dictionary] = []
## Addictions on their way, which do no harm yet: id -> {"since", "last"} (ages: the first and the
## latest time).
var habits: Dictionary = {}
## Tried once, not a habit yet: id -> age.
var tried: Dictionary = {}
## Who helps with my next try to quit: ailment id -> person id.
var helpers: Dictionary = {}
## No casino lets me in before this age.
var casino_ban: int = NEVER
## Addictions cured by treatment: id -> sober years so far.
var sober: Dictionary = {}
## Every ailment id this life has had, in order of first onset.
var history: Array[String] = []
## Ailment ids cured by a treatment at least once.
var cured: Array[String] = []
## Years with at least one workout, and the age of the latest one (-1 = never).
var workout_years: int = 0
var last_workout: int = -1
var last_diet: int = -1
var surgeries: int = 0
## Money paid for doctors, treatments and surgery (local currency).
var spent: int = 0
## Clinic actions used this year ("gym", "checkup", "treat:<ailment>"…), reset by HealthSystem.
var used_this_year: Array[String] = []


func has(id: String) -> bool:
	return ailments.any(func(a: Dictionary) -> bool: return a["id"] == id)


func get_ailment(id: String) -> Dictionary:
	for a in ailments:
		if a["id"] == id:
			return a
	return {}


func known() -> Array[Dictionary]:
	return ailments.filter(func(a: Dictionary) -> bool: return bool(a["known"]))


## NONE, HABIT, PROBLEM or OUT_OF_CONTROL.
func stage_of(id: String) -> int:
	if has(id):
		return int(get_ailment(id)["stage"])
	return HABIT if habits.has(id) else NONE


func add(id: String, age: int, is_known: bool) -> void:
	if has(id):
		return
	ailments.append({"id": id, "since": age, "known": is_known, "managed": false,
			"stage": PROBLEM, "calm": age})
	habits.erase(id)
	if id not in history:
		history.append(id)
	sober.erase(id)


func remove(id: String) -> void:
	ailments.assign(ailments.filter(func(a: Dictionary) -> bool: return a["id"] != id))


## True when the latest workout was this year or last year.
func fit(age: int) -> bool:
	return last_workout >= 0 and age - last_workout <= 1


func dieted(age: int) -> bool:
	return last_diet >= 0 and age - last_diet <= 1


func to_dict() -> Dictionary:
	return {
		"ailments": ailments.duplicate(true),
		"habits": habits.duplicate(true),
		"tried": tried.duplicate(),
		"helpers": helpers.duplicate(),
		"casino_ban": casino_ban,
		"sober": sober.duplicate(),
		"history": history.duplicate(),
		"cured": cured.duplicate(),
		"workout_years": workout_years,
		"last_workout": last_workout,
		"last_diet": last_diet,
		"surgeries": surgeries,
		"spent": spent,
		"used_this_year": used_this_year.duplicate(),
	}


## age: the player's, for what older saves don't know.
static func from_dict(d: Dictionary, age := 0) -> Health:
	var h := Health.new()
	var saved_ailments: Array = d.get("ailments", [])
	for a: Dictionary in saved_ailments:
		h.ailments.append({
			"id": String(a.get("id", "")),
			"since": int(a.get("since", 0)),
			"known": bool(a.get("known", true)),
			"managed": bool(a.get("managed", false)),
			# Saves from before the stages: every addiction is a problem, and starts counting now.
			"stage": int(a.get("stage", PROBLEM)),
			"calm": int(a.get("calm", age)),
		})
	var saved_habits: Dictionary = d.get("habits", {})
	for id: String in saved_habits:
		h.habits[id] = DataLoader.int_values(saved_habits[id])
	h.tried = DataLoader.int_values(d.get("tried", {}))
	h.helpers = DataLoader.int_values(d.get("helpers", {}))
	h.casino_ban = int(d.get("casino_ban", NEVER))
	h.sober = DataLoader.int_values(d.get("sober", {}))
	var saved_history: Array = d.get("history", [])
	for id: Variant in saved_history:
		h.history.append(String(id))
	var saved_cured: Array = d.get("cured", [])
	for id: Variant in saved_cured:
		h.cured.append(String(id))
	h.workout_years = int(d.get("workout_years", 0))
	h.last_workout = int(d.get("last_workout", -1))
	h.last_diet = int(d.get("last_diet", -1))
	h.surgeries = int(d.get("surgeries", 0))
	h.spent = int(d.get("spent", 0))
	var saved_used: Array = d.get("used_this_year", [])
	for u: Variant in saved_used:
		h.used_this_year.append(String(u))
	return h
