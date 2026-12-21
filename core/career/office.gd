class_name Office
extends RefCounted
## Workplace texts and rules loaded from data/office.json: where each career works, moods,
## what people say, what bosses value and why people leave. See Crew for who works there.
##
## Mood: {"id", "kinds", "text", "tone": good/plain/risky/bad, "when"?: grudge, contender,
## owes_me, new or life ("life_" + an NpcLife change), "joke"?: at most one a year,
## and for bosses "raise" (added to the odds of a raise), "short" ("stressed") and "chip"}.

const OTHER_PLACE := "other"

var moods: Array[Dictionary] = []
var values: Array[Dictionary] = []

var _data: Dictionary = {}
var _moods_by_id: Dictionary = {}


## A missing or malformed file leaves the office closed: jobs then have no coworkers.
func load_file(path: String) -> void:
	_data = DataLoader.load_dict(path)
	moods.assign(_data.get("moods", []))
	values.assign(_data.get("values", []))
	_moods_by_id.clear()
	for mood in moods:
		_moods_by_id[mood["id"]] = mood


func is_ready() -> bool:
	return not moods.is_empty()


func mood(id: String) -> Dictionary:
	return _moods_by_id.get(id, {})


## Moods for one kind of person, for a mark ("grudge"...) or "" for an ordinary year.
func moods_for(kind: String, mark: String) -> Array[Dictionary]:
	return moods.filter(func(m: Dictionary) -> bool:
		var kinds: Array = m["kinds"]
		return kind in kinds and String(m.get("when", "")) == mark)


func value(id: String) -> Dictionary:
	for v in values:
		if v["id"] == id:
			return v
	return {}


## A list of texts by key ("leaving", "retiring", "race_lines").
func texts(key: String) -> Array[String]:
	var out: Array[String] = []
	out.assign(_data.get(key, []))
	return out


## What someone can say: key is "boss_good", "coworker_bad", "grudge"...
func sayings(key: String) -> Array[String]:
	var all: Dictionary = _data.get("sayings", {})
	var out: Array[String] = []
	out.assign(all.get(key, []))
	return out


## "office", "kitchen"... or OTHER_PLACE for careers without a picture of their own.
func place(career_id: String) -> String:
	var places: Dictionary = _data.get("places", {})
	for id: String in places:
		var careers: Array = places[id]
		if career_id in careers:
			return id
	return OTHER_PLACE


func makes_offers(career_id: String) -> bool:
	var never: Array = _data.get("no_offers", [])
	return career_id not in never


func companies(career_id: String) -> Array[String]:
	var all: Dictionary = _data.get("companies", {})
	var out: Array[String] = []
	out.assign(all.get(place(career_id), all.get(OTHER_PLACE, [])))
	return out
