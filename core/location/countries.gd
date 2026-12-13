class_name Countries
extends RefCounted
## Countries and their cities (countries.json): economy factors, laws, visas and name pools.
## Money stays in one internal unit everywhere; a country only scales prices and salaries and
## changes the currency symbol shown. The static helpers take a GameState and return neutral
## values (factor 1.0, default laws) when it has no country data, so tests without data and
## old behavior are unchanged.

## Multipliers on the default (United States) economy.
const FACTORS: Array[String] = ["salary", "cost", "housing", "tuition"]
## Law key -> value used when a country doesn't set it (or there is no country data).
const DEFAULT_LAWS := {
	"drinking_age": 18, "gambling": true, "death_penalty": false, "free_healthcare": false,
}
## What a visa application needs besides the money: nothing, any degree past high school,
## or a job.
const VISA_NEEDS: Array[String] = ["", "degree", "job"]

var defs: Array[Dictionary] = []
var default_id := ""

var _by_id: Dictionary = {}


## A missing or malformed file leaves the list empty (DataLoader reports the error).
func load_file(path: String) -> void:
	set_data(DataLoader.load_dict(path))


func set_data(data: Dictionary) -> void:
	defs.clear()
	_by_id.clear()
	var list: Array = _country_list(data)
	for def: Dictionary in list:
		defs.append(def)
		_by_id[def["id"]] = def
	default_id = String(data.get("default", ""))
	if not _by_id.has(default_id) and not defs.is_empty():
		default_id = defs[0]["id"]


func has(id: String) -> bool:
	return _by_id.has(id)


func get_country(id: String) -> Dictionary:
	return _by_id.get(id, {})


func ids() -> Array[String]:
	var out: Array[String] = []
	for def in defs:
		out.append(def["id"])
	return out


func cities(country_id: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var list: Array = get_country(country_id).get("cities", [])
	for c: Dictionary in list:
		out.append(c)
	return out


func city(country_id: String, city_id: String) -> Dictionary:
	for c in cities(country_id):
		if c["id"] == city_id:
			return c
	return {}


func name_of(country_id: String) -> String:
	return TextFormat.line(String(get_country(country_id).get("name", country_id)))


func short_name(country_id: String) -> String:
	return TextFormat.line(String(get_country(country_id).get("short", country_id)))


func city_name(country_id: String, city_id: String) -> String:
	return TextFormat.line(String(city(country_id, city_id).get("name", city_id)))


## The city's state, province or region; "" where the country has none (Singapore).
func state_name(country_id: String, city_id: String) -> String:
	var state := String(city(country_id, city_id).get("state", ""))
	return "" if state.is_empty() else TextFormat.line(state)


## For the birth picker: [{"id", "name", "blurb", "cities": [{"id", "name"}]}].
func choices() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for def in defs:
		var city_list: Array[Dictionary] = []
		for c in cities(def["id"]):
			city_list.append({"id": c["id"], "name": city_name(def["id"], c["id"])})
		out.append({
			"id": def["id"],
			"name": name_of(def["id"]),
			"short": short_name(def["id"]),
			"blurb": TextFormat.line(String(def.get("blurb", ""))),
			"cities": city_list,
		})
	return out


## Weighted by country "weight", then by city "weight". Returns [country_id, city_id].
func pick_birth(rng: LifeRng) -> Array[String]:
	var weights: Array = defs.map(func(d: Dictionary) -> int: return int(d.get("weight", 1)))
	var country_id: String = defs[rng.weighted_index(weights)]["id"]
	return [country_id, pick_city(rng, country_id)]


func pick_city(rng: LifeRng, country_id: String) -> String:
	var list := cities(country_id)
	if list.is_empty():
		return ""
	var weights: Array = list.map(func(c: Dictionary) -> int: return int(c.get("weight", 1)))
	return list[rng.weighted_index(weights)]["id"]


## Country factor for the player's current country; "housing" also includes the city's.
static func factor(state: GameState, key: String) -> float:
	var def := _current(state)
	var value := float(def.get(key, 1.0))
	if key == "housing":
		value *= float(_current_city(state).get("housing", 1.0))
	return value


## An amount from event data (written for the default economy) in this country's prices.
## Event text ($ amounts) and money effects both go through this, so they always agree.
static func scale_money(state: GameState, amount: int) -> int:
	return roundi(amount * factor(state, "cost"))


## City job market: scales the chance of getting hired.
static func jobs_factor(state: GameState) -> float:
	return float(_current_city(state).get("jobs", 1.0))


static func tax_rate(state: GameState) -> float:
	return float(_current(state).get("tax", FinanceSystem.TAX_RATE))


static func law(state: GameState, key: String) -> Variant:
	var laws: Dictionary = _current(state).get("laws", {})
	return laws.get(key, DEFAULT_LAWS.get(key))


static func symbol(state: GameState) -> String:
	return String(_current(state).get("symbol", "$"))


## Name pool region for people born in a country ("" = the default pool).
static func region(state: GameState, country_id: String) -> String:
	if state.countries == null:
		return ""
	return String(state.countries.get_country(country_id).get("names", ""))


## Problems in countries.json data, for the content linter.
static func validate(data: Dictionary) -> Array[String]:
	var problems: Array[String] = []
	var list: Array = _country_list(data)
	if list.is_empty():
		problems.append("no countries")
		return problems
	var seen := {}
	for def: Dictionary in list:
		var id := String(def.get("id", ""))
		if id.is_empty() or seen.has(id):
			problems.append("missing or duplicate country id '%s'" % id)
		seen[id] = true
		for key: String in ["name", "short", "symbol", "blurb"]:
			if String(def.get(key, "")).is_empty():
				problems.append("%s: missing %s" % [id, key])
		for key in FACTORS:
			if not def.has(key) or float(def[key]) < 0.0:
				problems.append("%s: %s must be a number >= 0" % [id, key])
		var tax := float(def.get("tax", -1.0))
		if tax < 0.0 or tax > 0.6:
			problems.append("%s: tax must be between 0 and 0.6" % id)
		if int(def.get("weight", 0)) <= 0:
			problems.append("%s: weight must be positive" % id)
		var laws: Dictionary = def.get("laws", {})
		for key: String in laws:
			if not DEFAULT_LAWS.has(key):
				problems.append("%s: unknown law '%s'" % [id, key])
			elif typeof(laws[key]) != typeof(DEFAULT_LAWS[key]) \
					and not (DEFAULT_LAWS[key] is int and laws[key] is float):
				problems.append("%s: law '%s' has the wrong type" % [id, key])
		var visa: Dictionary = def.get("visa", {})
		var chance := float(visa.get("chance", -1.0))
		if chance <= 0.0 or chance > 1.0:
			problems.append("%s: visa chance must be in (0, 1]" % id)
		if String(visa.get("needs", "")) not in VISA_NEEDS:
			problems.append("%s: visa needs must be one of %s" % [id, VISA_NEEDS])
		var cities_list: Array = def.get("cities", [])
		if cities_list.is_empty():
			problems.append("%s: no cities" % id)
		var city_ids := {}
		for c: Dictionary in cities_list:
			var cid := String(c.get("id", ""))
			if cid.is_empty() or city_ids.has(cid):
				problems.append("%s: missing or duplicate city id '%s'" % [id, cid])
			city_ids[cid] = true
			for key: String in ["housing", "jobs"]:
				if float(c.get(key, 0.0)) <= 0.0:
					problems.append("%s/%s: %s must be positive" % [id, cid, key])
			if String(c.get("name", "")).is_empty() or int(c.get("weight", 0)) <= 0:
				problems.append("%s/%s: needs a name and a positive weight" % [id, cid])
			if c.has("state") and (typeof(c["state"]) != TYPE_STRING or String(c["state"]).is_empty()):
				problems.append("%s/%s: state must be a non-empty string (leave it out if none)"
						% [id, cid])
	if not seen.has(String(data.get("default", ""))):
		problems.append("default country '%s' doesn't exist" % data.get("default", ""))
	return problems


static func _country_list(data: Dictionary) -> Array:
	return data.get("countries", []) if typeof(data.get("countries")) == TYPE_ARRAY else []


static func _current(state: GameState) -> Dictionary:
	if state.countries == null:
		return {}
	return state.countries.get_country(state.country)


static func _current_city(state: GameState) -> Dictionary:
	if state.countries == null:
		return {}
	return state.countries.city(state.country, state.city)
