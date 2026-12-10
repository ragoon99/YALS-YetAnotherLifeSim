class_name Dynasty
extends RefCounted
## The family line across generations: past lives (ancestors), the generation number and the
## family's reputation. Saved inside GameState and passed on to the heir.

const MIN_REPUTATION := -100
const MAX_REPUTATION := 100
## Reputation changes at each death (see record_death). Older generations fade by half.
const RICH := 1000000
const VERY_RICH := 10000000
const RICH_REP := 10
const VERY_RICH_REP := 20
const TOP_CAREER_REP := 10
const RECORD_REP := -25
const VIOLENT_REP := -15
const FAMOUS_REP := 10
## Two or more scandals in a life cost the family this much.
const SCANDAL_REP := -10
## Hiring chance multiplier per reputation point: ±10% at ±100.
const HIRE_PER_POINT := 0.001
## First-impression closeness per 10 reputation points.
const IMPRESSION_DIVISOR := 10

var family_name: String = ""
## 1 for the first life of the family.
var generation: int = 1
var reputation: int = 0
## Past lives, oldest first: {"name", "gender", "born", "died", "age", "cause", "career",
## "net_worth", "record": bool, "top": bool, "fame": int (peak fame), "ribbons": Array}.
var ancestors: Array[Dictionary] = []


## Adds the life that just ended to the ancestors and updates the reputation.
func record_death(state: GameState) -> void:
	var entry := life_entry(state)
	ancestors.append(entry)
	var worth := int(entry["net_worth"])
	var top := bool(entry["top"])
	var legal := state.legal
	var delta := 0
	if worth >= VERY_RICH:
		delta += VERY_RICH_REP
	elif worth >= RICH:
		delta += RICH_REP
	if top:
		delta += TOP_CAREER_REP
	if int(entry["fame"]) >= Fame.FAMOUS:
		delta += FAMOUS_REP
	if state.fame.scandals >= 2:
		delta += SCANDAL_REP
	if legal.has_record():
		delta += RECORD_REP
		if legal.violent_record(state.crimes):
			delta += VIOLENT_REP
	reputation = clampi(reputation / 2 + delta, MIN_REPUTATION, MAX_REPUTATION)


## A family tree entry for the player's life so far (see ancestors).
static func life_entry(state: GameState) -> Dictionary:
	var p := state.player
	return {
		"name": p.full_name(),
		"gender": p.gender,
		"born": state.year - p.age,
		"died": state.year if not p.alive else 0,
		"age": p.age,
		"cause": String(p.flags.get("death_cause", "")),
		"career": state.last_career,
		"net_worth": Estate.net_worth(state, state.assets),
		"record": state.legal.has_record(),
		"top": p.has_flag("reached_top"),
		"fame": state.fame.peak_fame,
		"ribbons": state.ribbons.duplicate(),
	}


## For the family tree screen: {"family_name", "generation", "reputation", "entries"}, with
## the ancestors and then the current life, each with a "career_name" for display.
static func tree_view(state: GameState) -> Dictionary:
	var dyn := state.dynasty
	var entries: Array[Dictionary] = []
	for a in dyn.ancestors:
		entries.append(a.duplicate())
	entries.append(life_entry(state))
	for e in entries:
		var id := String(e["career"])
		e["career_name"] = state.careers.career_name(id) \
				if state.careers != null and not id.is_empty() else id
	return {
		"family_name": dyn.family_name,
		"generation": dyn.generation,
		"reputation": dyn.reputation,
		"entries": entries,
	}


## Generations in a row, ending with this life, with the same career (0 without one).
## The current life counts when its last career matches.
func career_streak(current_career: String) -> int:
	if current_career.is_empty():
		return 0
	var streak := 1
	for i in range(ancestors.size() - 1, -1, -1):
		if String(ancestors[i]["career"]) != current_career:
			break
		streak += 1
	return streak


## Famous generations in a row, ending with this life (0 if this life isn't famous yet).
func famous_streak(current_fame: int) -> int:
	if current_fame < Fame.FAMOUS:
		return 0
	var streak := 1
	for i in range(ancestors.size() - 1, -1, -1):
		if int(ancestors[i].get("fame", 0)) < Fame.FAMOUS:
			break
		streak += 1
	return streak


func hire_factor() -> float:
	return 1.0 + reputation * HIRE_PER_POINT


func impression_bonus() -> int:
	return reputation / IMPRESSION_DIVISOR


func to_dict() -> Dictionary:
	return {
		"family_name": family_name,
		"generation": generation,
		"reputation": reputation,
		"ancestors": ancestors.duplicate(true),
	}


static func from_dict(d: Dictionary) -> Dynasty:
	var dyn := Dynasty.new()
	dyn.family_name = String(d.get("family_name", ""))
	dyn.generation = maxi(1, int(d.get("generation", 1)))
	dyn.reputation = int(d.get("reputation", 0))
	var saved: Array = d.get("ancestors", [])
	for a: Dictionary in saved:
		dyn.ancestors.append({
			"name": String(a.get("name", "")),
			"gender": String(a.get("gender", "")),
			"born": int(a.get("born", 0)),
			"died": int(a.get("died", 0)),
			"age": int(a.get("age", 0)),
			"cause": String(a.get("cause", "")),
			"career": String(a.get("career", "")),
			"net_worth": int(a.get("net_worth", 0)),
			"record": bool(a.get("record", false)),
			"top": bool(a.get("top", false)),
			"fame": int(a.get("fame", 0)),
			"ribbons": (a.get("ribbons", []) as Array).map(func(r: Variant) -> String:
				return String(r)),
		})
	return dyn
