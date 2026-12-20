class_name Legal
extends RefCounted
## The player's standing with the law: heat, unsolved crimes, convictions, an open court case
## and prison time. Saved inside GameState.

const MAX_HEAT := 100
const MAX_BEHAVIOR := 100
const START_BEHAVIOR := 50
## Unsolved crimes kept for later arrests (oldest dropped first).
const MAX_UNSOLVED := 10

## Police attention, 0–100. Rises with crimes, fades every year (see CrimeSystem).
var heat: int = 0
## Crime ids committed without being caught; a later arrest charges the worst one.
var unsolved: Array[String] = []
## Convictions: {"crime": String, "age": int, "years": int}.
var record: Array[Dictionary] = []
## Open court case: {} or {"crime": String} (Crimes id or "murder"). Blocks Age Up until resolved.
var case: Dictionary = {}
## Prison years left; 0 = free. Death row has no end date (see death_row).
var prison_years: int = 0
var sentence: int = 0
var served: int = 0
var behavior: int = START_BEHAVIOR
var gang: bool = false
var death_row: bool = false
## Escaped and not caught yet.
var fugitive: bool = false
## Successful escapes in this life.
var escapes: int = 0
## Crimes pulled off without getting caught, in this life.
var crimes_done: int = 0
## Prison actions used this year ("behave", "parole", "escape"…), reset by CrimeSystem.
var used_this_year: Array[String] = []


func in_prison() -> bool:
	return prison_years > 0 or death_row


## "In prison, 3 years left", "On death row" or "" when free.
func status() -> String:
	if death_row:
		return TextFormat.line("On death row")
	if prison_years == 1:
		return TextFormat.line("In prison, 1 year left")
	if prison_years > 0:
		return TextFormat.line("In prison, %d years left") % prison_years
	return ""


func has_record() -> bool:
	return not record.is_empty()


## True if any conviction was for a violent crime (see Crimes.is_violent).
func violent_record(crimes: Crimes) -> bool:
	if crimes == null:
		return false
	return record.any(func(r: Dictionary) -> bool: return crimes.is_violent(String(r["crime"])))


func add_heat(amount: int) -> void:
	heat = clampi(heat + amount, 0, MAX_HEAT)


func add_behavior(amount: int) -> void:
	behavior = clampi(behavior + amount, 0, MAX_BEHAVIOR)


func add_unsolved(crime_id: String) -> void:
	unsolved.append(crime_id)
	while unsolved.size() > MAX_UNSOLVED:
		unsolved.remove_at(0)


## Starts a sentence of `years` (0 years = released with a fine, nothing to serve).
func imprison(years: int) -> void:
	prison_years = years
	sentence = years
	served = 0
	behavior = START_BEHAVIOR
	gang = false
	used_this_year.clear()


func release() -> void:
	prison_years = 0
	sentence = 0
	served = 0
	death_row = false
	gang = false
	used_this_year.clear()


func to_dict() -> Dictionary:
	return {
		"heat": heat,
		"unsolved": unsolved.duplicate(),
		"record": record.duplicate(true),
		"case": case.duplicate(),
		"prison_years": prison_years,
		"sentence": sentence,
		"served": served,
		"behavior": behavior,
		"gang": gang,
		"death_row": death_row,
		"fugitive": fugitive,
		"escapes": escapes,
		"crimes_done": crimes_done,
		"used_this_year": used_this_year.duplicate(),
	}


static func from_dict(d: Dictionary) -> Legal:
	var l := Legal.new()
	l.heat = int(d.get("heat", 0))
	var saved_unsolved: Array = d.get("unsolved", [])
	for id: Variant in saved_unsolved:
		l.unsolved.append(String(id))
	var saved_record: Array = d.get("record", [])
	for r: Dictionary in saved_record:
		l.record.append({
			"crime": String(r.get("crime", "")),
			"age": int(r.get("age", 0)),
			"years": int(r.get("years", 0)),
		})
	var saved_case: Dictionary = d.get("case", {})
	if not saved_case.is_empty():
		l.case = {"crime": String(saved_case.get("crime", ""))}
	l.prison_years = int(d.get("prison_years", 0))
	l.sentence = int(d.get("sentence", 0))
	l.served = int(d.get("served", 0))
	l.behavior = int(d.get("behavior", START_BEHAVIOR))
	l.gang = bool(d.get("gang", false))
	l.death_row = bool(d.get("death_row", false))
	l.fugitive = bool(d.get("fugitive", false))
	l.escapes = int(d.get("escapes", 0))
	l.crimes_done = int(d.get("crimes_done", 0))
	var saved_used: Array = d.get("used_this_year", [])
	for u: Variant in saved_used:
		l.used_this_year.append(String(u))
	return l
