class_name Headlines
extends RefCounted
## World news (headlines.json): a line when the economy turns, rare shocks with real effects,
## and a yearly headline picked by economy, country and calendar year.
##
## Headline: {"id", "text", "economy"?: [phases], "countries"?: [ids], "min_year"?, "max_year"?,
## "weight"?}. Shock: {"id", "text", "economy"?: phase it forces, "investments"?: change
## (-0.3 = -30%), "housing"?: change to the housing index, "stats"?: {stat: add}, "min_year"?}.

const DEFAULT_WEIGHT := 10.0

var phase_lines: Dictionary = {}  # phase -> Array of texts
var shocks: Array[Dictionary] = []
var headlines: Array[Dictionary] = []


func load_file(path: String) -> void:
	set_data(DataLoader.load_dict(path))


func set_data(data: Dictionary) -> void:
	phase_lines = data.get("phase_lines", {})
	shocks.clear()
	headlines.clear()
	var shock_defs: Array = data.get("shocks", [])
	for def: Dictionary in shock_defs:
		shocks.append(def)
	var defs: Array = data.get("headlines", [])
	for def: Dictionary in defs:
		headlines.append(def)


func is_ready() -> bool:
	return not headlines.is_empty()


## A text for the economy turning to `phase`, or "".
func phase_line(rng: LifeRng, phase: String) -> String:
	var lines: Array = phase_lines.get(phase, [])
	return String(rng.pick(lines)) if not lines.is_empty() else ""


## Shocks possible this year.
func eligible_shocks(state: GameState) -> Array[Dictionary]:
	return shocks.filter(func(s: Dictionary) -> bool: return _year_ok(state, s))


## An unseen headline for this year, or {} when none is left.
func pick(state: GameState) -> Dictionary:
	var pool: Array[Dictionary] = headlines.filter(func(h: Dictionary) -> bool:
		return String(h["id"]) not in state.world.seen and fits(state, h))
	if pool.is_empty():
		return {}
	var weights: Array = pool.map(
			func(h: Dictionary) -> float: return float(h.get("weight", DEFAULT_WEIGHT)))
	return pool[state.rng.weighted_index(weights)]


## True if a headline suits the current economy, country and year.
static func fits(state: GameState, h: Dictionary) -> bool:
	var phases: Array = h.get("economy", [])
	if not phases.is_empty() and state.world.economy not in phases:
		return false
	var countries: Array = h.get("countries", [])
	if not countries.is_empty() and state.country not in countries:
		return false
	return _year_ok(state, h)


static func _year_ok(state: GameState, d: Dictionary) -> bool:
	return state.year >= int(d.get("min_year", 0)) and state.year <= int(d.get("max_year", 99999))
