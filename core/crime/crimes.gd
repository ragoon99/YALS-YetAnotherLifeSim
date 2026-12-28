class_name Crimes
extends RefCounted
## Crime definitions (crimes.json) and committing one from the Activities tab.
##
## Crime: {"id", "name" (the action), "charge" (in court), "min_age", "attrs" (averaged for
## the check), "dc", "payout": [min, max] (default economy, scaled by the country's salary
## factor), "heat", "caught" (chance of arrest after a failed attempt), "sentence": [min, max]
## years, "violent"?, "murder_chance"?, "flag"? (set on success), "success" (one %s for the
## money), "escape", "murder"?}.
## "murder", "insider", "copy" and "possession" (top level) hold the charge and sentence of crimes that aren't
## picked from the list: a killing, using a secret on the market (InsiderTips), selling a copy
## as a real one (Copies) and being caught with drugs (HealthSystem).

const MURDER := "murder"
const INSIDER := "insider"
const COPY := "copy"
const POSSESSION := "possession"
const UNLISTED: Array[String] = [MURDER, INSIDER, COPY, POSSESSION]
const ARREST_HAPPINESS := -8
const MAX_SUCCESS := 0.95
## Heat makes a failed attempt more likely to end in arrest: + heat / HEAT_CAUGHT_DIVISOR.
const HEAT_CAUGHT_DIVISOR := 400.0
## A killing is reported far more often than a missing wallet.
const MURDER_CAUGHT := 0.8
const MURDER_HEAT := 40
const CRIME_XP := 1.0

var defs: Array[Dictionary] = []

var _by_id: Dictionary = {}


## A missing or malformed file leaves the list empty (DataLoader reports the error).
func load_file(path: String) -> void:
	set_data(DataLoader.load_dict(path))


func set_data(data: Dictionary) -> void:
	defs.clear()
	_by_id.clear()
	var list: Array = data.get("crimes", [])
	for def: Dictionary in list:
		defs.append(def)
		_by_id[def["id"]] = def
	for id in UNLISTED:
		_by_id[id] = data.get(id, {})


func get_crime(id: String) -> Dictionary:
	return _by_id.get(id, {})


## What the player is charged with in court ("burglary"), lower case.
func charge_of(id: String) -> String:
	return TextFormat.line(String(get_crime(id).get("charge", id)))


func is_violent(id: String) -> bool:
	return id == MURDER or bool(get_crime(id).get("violent", false))


## [min, max] prison years for a conviction (before the country and bonuses).
func sentence_range(id: String) -> Array[int]:
	var range_value: Array = get_crime(id).get("sentence", [0, 0])
	return [int(range_value[0]), int(range_value[1])]


## The crime with the longest possible sentence among ids ("" for an empty list).
func worst(ids: Array[String]) -> String:
	var best := ""
	for id in ids:
		if best.is_empty() or sentence_range(id)[1] > sentence_range(best)[1]:
			best = id
	return best


## Crimes the player is old enough for, outside prison.
func available(state: GameState) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for def in defs:
		if state.player.age >= int(def.get("min_age", 18)) and state.shows(def):
			out.append(def)
	return out


static func success_chance(state: GameState, def: Dictionary) -> float:
	if is_sure(state, def):
		return 1.0
	var attrs: Array = def.get("attrs", [])
	var total := 0
	for key: String in attrs:
		total += state.player.get_attr(key)
	var value := total / maxi(attrs.size(), 1)
	var chance := Attributes.check_chance(value, int(def.get("dc", 50)))
	return minf(chance + Bonuses.number(state.bonuses, "crime_success"), MAX_SUCCESS)


## Small thefts ("small" in the data) never go wrong with Light Fingers.
static func is_sure(state: GameState, def: Dictionary) -> bool:
	return bool(def.get("small", false)) and Perks.has(state, "light_fingers")


## Payout in the current country.
static func payout(state: GameState, def: Dictionary) -> int:
	var range_value: Array = def.get("payout", [0, 0])
	var base := state.rng.randi_range(int(range_value[0]), int(range_value[1]))
	return roundi(base * Countries.factor(state, "salary"))


## Attempts a crime. Success pays out and adds heat (and maybe a later arrest); a failure can
## end in arrest, which opens a court case (see Court). Violent crimes can turn into murder.
## mods (from a heist plan) add to "success", "heat", "caught", "murder" and multiply
## "payout". Nobody finds out about my first one with Innocent Face. Returns the result text.
func commit(state: GameState, crime_id: String, mods: Dictionary = {}) -> String:
	var def := get_crime(crime_id)
	var legal := state.legal
	var p := state.player
	var attrs: Array = def.get("attrs", [])
	for key: String in attrs:
		Attributes.add_xp(p, key, CRIME_XP * Bonuses.xp_multiplier(state.bonuses))
	var odds := success_chance(state, def)
	if mods.has("success"):
		odds = clampf(odds + float(mods["success"]), Heist.MIN_SUCCESS, MAX_SUCCESS)
	var success := state.rng.chance(odds)
	var murder_chance := float(def.get("murder_chance", 0.0)) + float(mods.get("murder", 0.0))
	var heat := maxi(int(def.get("heat", 0)) + int(mods.get("heat", 0)), 0)
	var unseen := Perks.is_ready(state, "innocent_face") and legal.crimes_done == 0
	if unseen:
		Perks.use(state, "innocent_face")
	if state.rng.chance(murder_chance):
		return _murder(state, def, unseen)
	if success:
		var amount := roundi(payout(state, def) * float(mods.get("payout", 1.0)))
		p.money += amount
		if not unseen and not is_sure(state, def):
			legal.add_heat(heat)
			legal.add_unsolved(crime_id)
		legal.crimes_done += 1
		if def.has("flag"):
			p.flags[String(def["flag"])] = true
		p.add_stat("happiness", 2)
		var text := TextFormat.line(String(def.get("success", "")))
		return text % TextFormat.money(amount) if "%s" in text else text
	if unseen:
		p.add_stat("happiness", -2)
		return TextFormat.line(String(def.get("escape", "")))
	legal.add_heat(heat / 2)
	var caught := float(def.get("caught", 0.5)) + legal.heat / HEAT_CAUGHT_DIVISOR \
			+ float(mods.get("caught", 0.0))
	if state.rng.chance(caught):
		return arrest(state, crime_id)
	p.add_stat("happiness", -2)
	return TextFormat.line(String(def.get("escape", "")))


## Opens a court case for the crime. Returns the arrest text.
func arrest(state: GameState, crime_id: String) -> String:
	open_case(state, crime_id)
	state.player.add_stat("happiness", ARREST_HAPPINESS)
	return TextFormat.line("The police arrested me for %s. I'll be in court shortly.") \
			% charge_of(crime_id)


## Only the court case, for a crime that tells of the arrest itself.
func open_case(state: GameState, crime_id: String) -> void:
	state.legal.case = {"crime": crime_id}
	state.legal.unsolved.erase(crime_id)
	state.legal.fugitive = false


## Problems in crimes.json data, for the content linter.
static func validate(data: Dictionary) -> Array[String]:
	var problems: Array[String] = []
	var ids := {}
	var list: Array = data.get("crimes", [])
	if list.is_empty():
		problems.append("no crimes")
	for def: Dictionary in list:
		var id := String(def.get("id", ""))
		if id.is_empty() or ids.has(id):
			problems.append("missing or duplicate crime id '%s'" % id)
		ids[id] = true
		for key: String in ["name", "charge"]:
			if String(def.get(key, "")).is_empty():
				problems.append("%s: missing %s" % [id, key])
		var attrs: Array = def.get("attrs", [])
		if attrs.is_empty():
			problems.append("%s: no attrs" % id)
		for key: Variant in attrs:
			if String(key) not in LifeConst.ATTRIBUTES:
				problems.append("%s: unknown attribute '%s'" % [id, key])
		problems.append_array(_validate_range(id, "payout", def.get("payout")))
		problems.append_array(_validate_range(id, "sentence", def.get("sentence")))
		var caught := float(def.get("caught", -1.0))
		if caught < 0.0 or caught > 1.0:
			problems.append("%s: caught must be 0–1" % id)
		var has_money := int((def.get("payout", [0, 0]) as Array)[1]) > 0
		if ("%s" in String(def.get("success", ""))) != has_money:
			problems.append("%s: success text needs %%s exactly when the payout is above 0" % id)
		if String(def.get("escape", "")).is_empty():
			problems.append("%s: missing escape text" % id)
		if float(def.get("murder_chance", 0.0)) > 0.0 and String(def.get("murder", "")).is_empty():
			problems.append("%s: murder_chance needs murder text" % id)
	for id in UNLISTED:
		var def: Dictionary = data.get(id, {})
		if String(def.get("charge", "")).is_empty():
			problems.append("%s: missing charge" % id)
		problems.append_array(_validate_range(id, "sentence", def.get("sentence")))
	return problems


func _murder(state: GameState, def: Dictionary, unseen: bool) -> String:
	var legal := state.legal
	var text := TextFormat.line(String(def.get("murder", "")))
	state.player.add_stat("happiness", -15)
	if not unseen:
		if state.rng.chance(MURDER_CAUGHT):
			return text + "\n" + arrest(state, MURDER)
		legal.add_heat(MURDER_HEAT)
		legal.add_unsolved(MURDER)
	return text + "\n" + TextFormat.line("Somehow, nobody saw a thing. I'll carry it anyway.")


static func _validate_range(id: String, key: String, value: Variant) -> Array[String]:
	var problems: Array[String] = []
	if typeof(value) != TYPE_ARRAY or (value as Array).size() != 2:
		problems.append("%s: %s must be [min, max]" % [id, key])
		return problems
	var pair: Array = value
	if int(pair[0]) < 0 or int(pair[0]) > int(pair[1]):
		problems.append("%s: %s must be 0 <= min <= max" % [id, key])
	return problems
