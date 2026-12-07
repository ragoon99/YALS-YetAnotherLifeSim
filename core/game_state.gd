class_name GameState
extends RefCounted
## Everything needed to resume a life. Serializes to a JSON-safe Dictionary.

const SAVE_VERSION := 1

var year: int = 2000
var player: LifeCharacter = LifeCharacter.new()
var rng: LifeRng = LifeRng.new()
var life_log: Array[Dictionary] = []  # {"age": int, "text": String}
var seen_events: Dictionary = {}  # event id -> times seen
var event_last_age: Dictionary = {}  # event id -> player age when last seen
var pending_events: Array[String] = []  # choice events waiting for the player, saved so app kills lose nothing


static func new_life(seed_value: int, birth_year: int) -> GameState:
	var s := GameState.new()
	s.rng = LifeRng.new(seed_value)
	s.year = birth_year
	return s


func log_entry(text: String) -> void:
	life_log.append({"age": player.age, "text": text})


func to_dict() -> Dictionary:
	return {
		"version": SAVE_VERSION,
		"year": year,
		"player": player.to_dict(),
		"rng": rng.to_dict(),
		"life_log": life_log.duplicate(true),
		"seen_events": seen_events.duplicate(),
		"event_last_age": event_last_age.duplicate(),
		"pending_events": pending_events.duplicate(),
	}


static func from_dict(d: Dictionary) -> GameState:
	var s := GameState.new()
	s.year = int(d.get("year", 2000))
	s.player = LifeCharacter.from_dict(d.get("player", {}))
	s.rng = LifeRng.from_dict(d.get("rng", {}))
	for e in d.get("life_log", []):
		s.life_log.append({"age": int(e.get("age", 0)), "text": String(e.get("text", ""))})
	for k in d.get("seen_events", {}):
		s.seen_events[k] = int(d["seen_events"][k])
	for k in d.get("event_last_age", {}):
		s.event_last_age[k] = int(d["event_last_age"][k])
	for id in d.get("pending_events", []):
		s.pending_events.append(String(id))
	return s
