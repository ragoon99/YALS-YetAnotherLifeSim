class_name Ribbons
extends RefCounted
## Cosmetic per-life awards (ribbons.json), checked once when a life ends. Unlike milestones
## they pay nothing and can be earned again every life; the profile counts how often.
##
## Ribbon: {"id", "name", "description", "when" (condition, checked at death)}.

var defs: Array[Dictionary] = []

var _by_id: Dictionary = {}


## A missing or malformed file leaves the list empty (DataLoader reports the error).
func load_file(path: String) -> void:
	set_data(DataLoader.load_dict(path))


func set_data(data: Dictionary) -> void:
	defs.clear()
	_by_id.clear()
	var list: Array = data.get("ribbons", [])
	for def: Dictionary in list:
		defs.append(def)
		_by_id[def["id"]] = def


func get_def(id: String) -> Dictionary:
	return _by_id.get(id, {})


func name_of(id: String) -> String:
	return TextFormat.line(String(get_def(id).get("name", id)))


## Ribbon ids this life has earned (call when it ends).
func earned_by(state: GameState) -> Array[String]:
	var ctx := ConditionContext.new(state)
	var inputs := Conditions.inputs_for(state)
	var out: Array[String] = []
	for def in defs:
		if Conditions.evaluate(String(def.get("when", "")), state, ctx, inputs):
			out.append(String(def["id"]))
	return out


## Stores the finished life's ribbons on the state and counts them on the profile.
func award(state: GameState, profile: Profile) -> Array[String]:
	var ids := earned_by(state)
	state.ribbons = ids
	for id in ids:
		profile.ribbons[id] = int(profile.ribbons.get(id, 0)) + 1
	return ids


## For the Prestige screen: [{"name", "description", "count": int}], "???" until earned once.
func view(profile: Profile) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for def in defs:
		var count := int(profile.ribbons.get(def["id"], 0))
		out.append({
			"name": name_of(def["id"]) if count > 0 else "???",
			"description": TextFormat.line(String(def.get("description", ""))),
			"count": count,
		})
	return out


## Problems in ribbons.json data, for the content linter.
static func validate(data: Dictionary) -> Array[String]:
	var problems: Array[String] = []
	var ids := {}
	var list: Array = data.get("ribbons", [])
	if list.is_empty():
		problems.append("no ribbons")
	for def: Dictionary in list:
		var id := String(def.get("id", ""))
		if id.is_empty() or ids.has(id):
			problems.append("missing or duplicate ribbon id '%s'" % id)
		ids[id] = true
		for key: String in ["name", "description", "when"]:
			if String(def.get(key, "")).is_empty():
				problems.append("%s: missing %s" % [id, key])
		var error := Conditions.validate(String(def.get("when", "")))
		if not error.is_empty():
			problems.append("%s: bad when: %s" % [id, error])
	return problems
