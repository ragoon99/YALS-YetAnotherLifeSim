class_name EventEngine
extends RefCounted
## Loads events from data, picks eligible ones each year, and resolves the player's choice.
##
## Event: {"id", "text", "when"?, "weight"?, "once"?, "cooldown"?, "effects"? | "choices"?}
## "cooldown" is the number of years before a repeatable event can fire again.
## Choice: {"label", "text"?, "effects"?}, or a roll with
##   "check": {"attr": "agility", "dc": 55} or "chance": 0.3,
##   and "success" / "fail" outcomes, each {"text"?, "effects"?}.
## Events without choices apply their effects at once and log their text.

const DEFAULT_WEIGHT := 10.0
const DEFAULT_COOLDOWN := 4

var events: Array[Dictionary] = []
var _by_id: Dictionary = {}


func load_dir(dir: String) -> void:
	for path in DataLoader.json_files(dir):
		var data: Variant = DataLoader.load_json(path)
		if typeof(data) == TYPE_DICTIONARY:
			for ev: Dictionary in data.get("events", []):
				add_event(ev)


func add_event(ev: Dictionary) -> void:
	assert(not _by_id.has(ev["id"]), "duplicate event id " + ev["id"])
	events.append(ev)
	_by_id[ev["id"]] = ev


func get_event(id: String) -> Dictionary:
	return _by_id.get(id, {})


func eligible(state: GameState) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for ev in events:
		if ev.get("once", false) and state.seen_events.has(ev["id"]):
			continue
		if state.event_last_age.has(ev["id"]) and \
				state.player.age - int(state.event_last_age[ev["id"]]) < int(ev.get("cooldown", DEFAULT_COOLDOWN)):
			continue
		if Conditions.evaluate(ev.get("when", ""), state):
			out.append(ev)
	return out


## Picks up to `count` distinct eligible events, weighted, and marks them seen.
func roll(state: GameState, count: int) -> Array[Dictionary]:
	var pool := eligible(state)
	var picked: Array[Dictionary] = []
	while picked.size() < count and not pool.is_empty():
		var weights := pool.map(func(ev: Dictionary) -> float: return float(ev.get("weight", DEFAULT_WEIGHT)))
		var i := state.rng.weighted_index(weights)
		if i < 0:
			break
		picked.append(pool[i])
		pool.remove_at(i)
	for ev in picked:
		state.seen_events[ev["id"]] = int(state.seen_events.get(ev["id"], 0)) + 1
		state.event_last_age[ev["id"]] = state.player.age
	return picked


static func has_choices(ev: Dictionary) -> bool:
	return not ev.get("choices", []).is_empty()


## For events without choices: applies effects and logs the text.
func apply_auto(state: GameState, ev: Dictionary) -> String:
	var text := TextFormat.format(state, ev.get("text", ""))
	if not text.is_empty():
		state.log_entry(text)
	Effects.apply_all(state, ev.get("effects", []))
	return text


## Applies the chosen option. Returns {"text": String, "success": bool, "rolled": bool}.
func resolve(state: GameState, ev: Dictionary, choice_index: int) -> Dictionary:
	var choice: Dictionary = ev["choices"][choice_index]
	var outcome := choice
	var rolled := false
	var success := true
	if choice.has("check") or choice.has("chance"):
		rolled = true
		success = state.rng.chance(success_chance(state, choice))
		outcome = choice.get("success" if success else "fail", {})
	var text := TextFormat.format(state, outcome.get("text", ""))
	if not text.is_empty():
		state.log_entry(text)
	Effects.apply_all(state, outcome.get("effects", []))
	return {"text": text, "success": success, "rolled": rolled}


static func success_chance(state: GameState, choice: Dictionary) -> float:
	if choice.has("check"):
		var check: Dictionary = choice["check"]
		return Attributes.check_chance(state.player.get_attr(check["attr"]), int(check["dc"]))
	return float(choice.get("chance", 1.0))
