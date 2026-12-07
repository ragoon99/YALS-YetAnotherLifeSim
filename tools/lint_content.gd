extends SceneTree
## Validates game data. Exits with code 1 if any problem is found.
## Run: godot --headless --path . -s tools/lint_content.gd
## Data may be malformed here, so values are type-checked before each cast.

const EVENTS_DIR := "res://data/events"
const INTERACTIONS_PATH := "res://data/interactions.json"

var _errors: Array[String] = []


func _init() -> void:
	_lint_events()
	_lint_interactions()
	_lint_traits()
	_lint_names()
	if _errors.is_empty():
		print("lint_content: OK")
	else:
		for e in _errors:
			printerr("lint_content: " + e)
		printerr("lint_content: %d problem(s)" % _errors.size())
	quit(0 if _errors.is_empty() else 1)


func _lint_events() -> void:
	var ids := {}
	var count := 0
	for path in DataLoader.json_files(EVENTS_DIR):
		var data := DataLoader.load_dict(path)
		if typeof(data.get("events")) != TYPE_ARRAY:
			_err(path, "expected {\"events\": [...]}")
			continue
		var file_events: Array = data["events"]
		for item: Variant in file_events:
			count += 1
			if typeof(item) != TYPE_DICTIONARY:
				_err(path, "event is not an object")
				continue
			var ev: Dictionary = item
			var id := String(ev.get("id", ""))
			var where := "%s:%s" % [path.get_file(), id if not id.is_empty() else "?"]
			if id.is_empty():
				_err(where, "missing id")
			elif ids.has(id):
				_err(where, "duplicate id (also in %s)" % ids[id])
			else:
				ids[id] = path.get_file()
			_lint_event(where, ev)
	print("lint_content: checked %d events" % count)


func _lint_event(where: String, ev: Dictionary) -> void:
	if String(ev.get("text", "")).is_empty():
		_err(where, "missing text")
	var has_target := ev.has("target")
	if has_target:
		var target := _array_or_empty(ev["target"])
		if target.is_empty():
			_err(where, "target must be a non-empty list of relation kinds")
		for kind: Variant in target:
			if kind not in Effects.RELATION_KINDS:
				_err(where, "unknown target kind '%s'" % kind)
	if ev.has("target_age"):
		if not has_target:
			_err(where, "target_age without target")
		elif _array_or_empty(ev["target_age"]).size() != 2:
			_err(where, "target_age must be [min, max]")
	var cond_error := Conditions.validate(String(ev.get("when", "")))
	if not cond_error.is_empty():
		_err(where, "bad 'when': " + cond_error)
	if ev.has("weight") and float(ev["weight"]) < 0.0:
		_err(where, "negative weight")
	if ev.has("cooldown") and int(ev["cooldown"]) < 0:
		_err(where, "negative cooldown")
	var choices := _array_or_empty(ev.get("choices", []))
	if choices.is_empty():
		_lint_effects(where, ev.get("effects", []), has_target)
		return
	if ev.has("effects"):
		_err(where, "has both 'effects' and 'choices'; put effects inside the choices")
	for i in choices.size():
		var choice_where := "%s choice %d" % [where, i]
		if typeof(choices[i]) != TYPE_DICTIONARY:
			_err(choice_where, "choice is not an object")
			continue
		_lint_choice(choice_where, choices[i], has_target)


func _lint_interactions() -> void:
	var data := DataLoader.load_dict(INTERACTIONS_PATH)
	if typeof(data.get("interactions")) != TYPE_ARRAY:
		_err(INTERACTIONS_PATH, "expected {\"interactions\": [...]}")
		return
	var defs: Array = data["interactions"]
	var ids := {}
	for item: Variant in defs:
		if typeof(item) != TYPE_DICTIONARY:
			_err(INTERACTIONS_PATH, "interaction is not an object")
			continue
		var i: Dictionary = item
		var id := String(i.get("id", "?"))
		var where := "interactions.json:%s" % id
		if ids.has(id):
			_err(where, "duplicate id")
		ids[id] = true
		for kind: Variant in _array_or_empty(i.get("kinds", [])):
			if kind not in Effects.RELATION_KINDS:
				_err(where, "unknown kind '%s'" % kind)
		if i.has("special"):
			if i["special"] != "try_for_baby":
				_err(where, "unknown special '%s'" % i["special"])
			if String(i.get("label", "")).is_empty():
				_err(where, "missing label")
			continue
		_lint_choice(where, i, true)
	print("lint_content: checked %d interactions" % ids.size())


func _lint_choice(where: String, choice: Dictionary, has_target: bool) -> void:
	if String(choice.get("label", "")).is_empty():
		_err(where, "missing label")
	var rolled := choice.has("check") or choice.has("chance")
	if choice.has("check"):
		if typeof(choice["check"]) != TYPE_DICTIONARY:
			_err(where, "check must be an object")
		else:
			var check: Dictionary = choice["check"]
			if check.has("closeness"):
				if not has_target:
					_err(where, "closeness check needs an event target")
			elif check.get("attr") not in LifeConst.ATTRIBUTES:
				_err(where, "check uses unknown attribute '%s'" % check.get("attr"))
			if typeof(check.get("dc")) not in [TYPE_INT, TYPE_FLOAT]:
				_err(where, "check needs a numeric dc")
	if choice.has("chance") and not (float(choice["chance"]) > 0.0 and float(choice["chance"]) < 1.0):
		_err(where, "chance must be between 0 and 1 (exclusive)")
	if rolled:
		for branch: String in ["success", "fail"]:
			if typeof(choice.get(branch)) != TYPE_DICTIONARY:
				_err(where, "rolled choice missing '%s'" % branch)
			else:
				var outcome: Dictionary = choice[branch]
				_lint_effects("%s %s" % [where, branch], outcome.get("effects", []), has_target)
		if choice.has("effects"):
			_err(where, "rolled choice has top-level effects; move them into success/fail")
	else:
		_lint_effects(where, choice.get("effects", []), has_target)


func _lint_effects(where: String, effects: Variant, has_target: bool) -> void:
	if typeof(effects) != TYPE_ARRAY:
		_err(where, "effects must be a list")
		return
	var list: Array = effects
	for item: Variant in list:
		if typeof(item) != TYPE_DICTIONARY:
			_err(where, "effect is not an object")
			continue
		var effect: Dictionary = item
		var problem := Effects.validate(effect)
		if not problem.is_empty():
			_err(where, problem)
		elif Effects.needs_target(effect) and not has_target:
			_err(where, "%s needs an event target" % effect)


func _lint_traits() -> void:
	var defs := _array_or_empty(DataLoader.load_dict("res://data/traits.json").get("traits"))
	if defs.is_empty():
		_err("traits.json", "missing or empty 'traits'")
	for item: Variant in defs:
		if typeof(item) != TYPE_DICTIONARY:
			_err("traits.json", "trait is not an object")
			continue
		var t: Dictionary = item
		var bias: Dictionary = t.get("potential", {})
		for attr: String in bias:
			if attr not in LifeConst.ATTRIBUTES:
				_err("traits.json:%s" % t.get("id", "?"), "unknown attribute '%s'" % attr)


func _lint_names() -> void:
	var data := DataLoader.load_dict("res://data/names.json")
	var first: Dictionary = data.get("first", {}) if typeof(data.get("first")) == TYPE_DICTIONARY else {}
	if first.is_empty() or _array_or_empty(data.get("last")).is_empty():
		_err("names.json", "needs non-empty 'first' and 'last'")
		return
	for gender: String in first:
		if _array_or_empty(first[gender]).is_empty():
			_err("names.json", "no first names for '%s'" % gender)


func _array_or_empty(value: Variant) -> Array:
	return value if typeof(value) == TYPE_ARRAY else []


func _err(where: String, msg: String) -> void:
	_errors.append("%s: %s" % [where, msg])
