class_name Headlines
extends RefCounted
## World news (headlines.json): a line when the economy turns, rare shocks with real effects,
## and a yearly headline picked by economy, country and calendar year.
##
## Headline: {"id", "text", "economy"?: [phases], "countries"?: [ids], "min_year"?, "max_year"?,
## "weight"?}. Shock: {"id", "text", "economy"?: phase it forces, "investments"?: change
## (-0.3 = -30%), "housing"?: change to the housing index, "stats"?: {stat: add}, "min_year"?}.

const DEFAULT_WEIGHT := 10.0
const BREAKING := "BREAKING:"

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


## The headlines of my life so far (life_log entries), newest first.
static func told(state: GameState) -> Array[Dictionary]:
	var out: Array[Dictionary] = state.life_log.filter(
			func(entry: Dictionary) -> bool: return entry.get("kind", "") == "news")
	out.reverse()
	return out


## This year's headline, or "" for none or once I've opened the news.
static func unread(state: GameState) -> String:
	if state.world.news_read_age >= state.player.age:
		return ""
	for i in range(state.life_log.size() - 1, -1, -1):
		var entry := state.life_log[i]
		if int(entry["age"]) != state.player.age:
			break
		if entry.get("kind", "") == "news":
			return String(entry["text"])
	return ""


## "A town elects a cat as mayor." from a headline that goes on.
static func first_sentence(text: String) -> String:
	var plain := text.trim_prefix(BREAKING).strip_edges()
	var end := _first_end(plain)
	return plain if end < 0 else plain.left(end)


## What comes after first_sentence(), or "".
static func after_first(text: String) -> String:
	var plain := text.trim_prefix(BREAKING).strip_edges()
	var end := _first_end(plain)
	return "" if end < 0 else plain.substr(end).strip_edges()


static func _first_end(text: String) -> int:
	for i in text.length() - 1:
		if text[i] in [".", "!", "?"] and text[i + 1] == " ":
			return i + 1
	return -1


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
