class_name Milestones
extends RefCounted
## Milestone definitions (milestones.json) and the check that awards them. Each rank pays
## its Prestige Points once per account.

const TIERS: Array[String] = ["bronze", "silver", "gold", "legendary"]
## Allowed reward range per tier, inclusive (legendary has no upper limit).
const TIER_REWARDS := {"bronze": [1, 2], "silver": [3, 5], "gold": [8, 12], "legendary": [20, 999]}
const MOMENTS: Array[String] = ["year", "death"]
const RANK_NAMES: Array[String] = ["I", "II", "III", "IV", "V"]

var defs: Array[Dictionary] = []
var currency_short := "PP"

var _by_id: Dictionary = {}


## A missing or malformed file leaves the list empty (DataLoader reports the error).
func load_file(path: String) -> void:
	var list: Array = DataLoader.load_dict(path).get("milestones", [])
	for def: Dictionary in list:
		add(def)


func add(def: Dictionary) -> void:
	defs.append(def)
	_by_id[def["id"]] = def


func get_def(id: String) -> Dictionary:
	return _by_id.get(id, {})


## Ranks of a milestone, lowest first; an unranked milestone is one rank.
## Each: {"tier": String, "reward": int, "when": String}.
static func ranks(def: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var list: Array = def.get("ranks", [])
	if list.is_empty():
		list = [def]
	for r: Dictionary in list:
		out.append({
			"tier": String(r.get("tier", "")),
			"reward": int(r.get("reward", 0)),
			"when": String(r.get("when", "")),
		})
	return out


## Name shown to the player: "???" while a hidden milestone isn't earned, "Mogul II" for ranks.
func display_name(def: Dictionary, profile: Profile, rank: int = 0) -> String:
	var earned := profile.rank_of(def["id"])
	if def.get("hidden", false) and earned == 0:
		return "???"
	var name := TextFormat.line(String(def.get("reveal_name", def.get("name", def["id"]))))
	if def.has("ranks") and rank > 0:
		return "%s %s" % [name, RANK_NAMES[mini(rank, RANK_NAMES.size()) - 1]]
	return name


## Description, or the hint while a hidden milestone isn't earned.
func display_description(def: Dictionary, profile: Profile) -> String:
	if def.get("hidden", false) and profile.rank_of(def["id"]) == 0:
		return TextFormat.line(String(def.get("hint", "")))
	return TextFormat.line(String(def.get("description", "")))


## Awards every milestone rank met now and not yet earned on this account, lowest rank first.
## moment "year" checks "year" milestones; "death" checks all of them.
## Returns [{"id", "rank", "name", "reward", "tier"}] and logs each one.
func check(state: GameState, profile: Profile, moment: String) -> Array[Dictionary]:
	var ctx := ConditionContext.new(state)
	ctx.lives = profile.lives_played
	var inputs := Conditions.inputs_for(state)
	var out: Array[Dictionary] = []
	for def in defs:
		if moment == "year" and String(def.get("check", "year")) != "year":
			continue
		var all_ranks := ranks(def)
		var earned := profile.rank_of(def["id"])
		var reached := earned
		for i in range(all_ranks.size() - 1, earned - 1, -1):
			if Conditions.evaluate(all_ranks[i]["when"], state, ctx, inputs):
				reached = i + 1
				break
		for rank in range(earned + 1, reached + 1):
			out.append(_award(state, profile, def, rank, all_ranks[rank - 1]))
	return out


## Problems in milestones.json data, for the content linter.
static func validate(data: Dictionary) -> Array[String]:
	var problems: Array[String] = []
	var ids := {}
	var list: Array = data.get("milestones", [])
	if list.is_empty():
		problems.append("milestones must be a non-empty list")
	for def: Dictionary in list:
		var id := String(def.get("id", ""))
		var where := "milestone %s" % id
		if id.is_empty() or ids.has(id):
			problems.append("%s: missing or duplicate id" % where)
		ids[id] = true
		for key: String in ["name", "description"]:
			if String(def.get(key, "")).is_empty():
				problems.append("%s: missing %s" % [where, key])
		if String(def.get("check", "")) not in MOMENTS:
			problems.append("%s: check must be one of %s" % [where, MOMENTS])
		if def.get("hidden", false):
			for key: String in ["hint", "reveal_name"]:
				if String(def.get(key, "")).is_empty():
					problems.append("%s: hidden milestones need %s" % [where, key])
		if def.has("ranks"):
			var list_ranks: Array = def["ranks"]
			if list_ranks.size() < 2 or list_ranks.size() > RANK_NAMES.size():
				problems.append("%s: ranks needs 2–%d entries" % [where, RANK_NAMES.size()])
			for key: String in ["tier", "reward", "when"]:
				if def.has(key):
					problems.append("%s: '%s' belongs inside ranks" % [where, key])
		for r in ranks(def):
			problems.append_array(_validate_rank(where, r))
	return problems


static func _validate_rank(where: String, r: Dictionary) -> Array[String]:
	var problems: Array[String] = []
	var tier: String = r["tier"]
	if tier not in TIERS:
		problems.append("%s: tier must be one of %s" % [where, TIERS])
	else:
		var limits: Array = TIER_REWARDS[tier]
		var reward: int = r["reward"]
		if reward < int(limits[0]) or reward > int(limits[1]):
			problems.append("%s: %s reward must be %d–%d" % [where, tier, limits[0], limits[1]])
	var when: String = r["when"]
	if when.strip_edges().is_empty():
		problems.append("%s: missing when" % where)
	else:
		var error := Conditions.validate(when)
		if not error.is_empty():
			problems.append("%s: when '%s': %s" % [where, when, error])
	return problems


func _award(state: GameState, profile: Profile, def: Dictionary, rank: int,
		rank_def: Dictionary) -> Dictionary:
	var reward: int = rank_def["reward"]
	profile.pp += reward
	profile.earned[def["id"]] = rank
	var entry := {
		"id": def["id"],
		"rank": rank,
		"name": display_name(def, profile, rank),
		"reward": reward,
		"tier": rank_def["tier"],
	}
	state.milestones_this_life.append(entry)
	state.log_entry(TextFormat.line("Milestone: %s (+%d %s)") % [
			entry["name"], reward, currency_short,
	], "milestone")
	return entry
