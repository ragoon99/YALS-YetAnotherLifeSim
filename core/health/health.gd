class_name Health
extends RefCounted
## The player's medical record: current ailments, addictions in recovery and fitness habits.
## Saved inside GameState. Rules live in Ailments, Clinic and HealthSystem.

## Recovering addicts stop risking a relapse after this many sober years.
const SOBER_SAFE_YEARS := 10

## Current ailments: {"id": String, "since": int (age), "known": bool, "managed": bool}.
## Unknown (hidden) ailments still do harm until a checkup or symptoms reveal them.
var ailments: Array[Dictionary] = []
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


func add(id: String, age: int, is_known: bool) -> void:
	if has(id):
		return
	ailments.append({"id": id, "since": age, "known": is_known, "managed": false})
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


static func from_dict(d: Dictionary) -> Health:
	var h := Health.new()
	var saved_ailments: Array = d.get("ailments", [])
	for a: Dictionary in saved_ailments:
		h.ailments.append({
			"id": String(a.get("id", "")),
			"since": int(a.get("since", 0)),
			"known": bool(a.get("known", true)),
			"managed": bool(a.get("managed", false)),
		})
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
