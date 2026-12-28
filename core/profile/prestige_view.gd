class_name PrestigeView
extends RefCounted
## Display data for the Prestige screen, built from the profile, milestones and skill tree.

const TIER_NAMES := {
	"bronze": "Bronze", "silver": "Silver", "gold": "Gold", "legendary": "Legendary",
}


## {"balance": String, "earned": String, "milestones": [...], "branches": [...]}.
## milestones: [{"name", "description", "tier", "earned": bool, "reward": String}],
## grouped bronze -> legendary (ranked milestones are listed under their next rank's tier).
## branches: [{"name", "nodes": [{"id", "name", "description", "cost", "tier", "state",
## "reason"}]}],
## state is "owned", "available" or "locked"; reason says why a node is locked.
static func build(profile: Profile, milestones: Milestones, tree: SkillTree,
		currency_short: String) -> Dictionary:
	return {
		"balance": TextFormat.line("%d %s") % [profile.pp, currency_short],
		"earned": TextFormat.line("%d of %d milestones earned") % [
			_earned_count(profile, milestones),
			_rank_count(milestones),
		],
		"milestones": _milestones(profile, milestones, currency_short),
		"branches": _branches(profile, tree, currency_short),
	}


static func _milestones(profile: Profile, milestones: Milestones,
		currency_short: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for tier in Milestones.TIERS:
		for def in milestones.defs:
			var ranks := Milestones.ranks(def)
			var earned := profile.rank_of(def["id"])
			var shown := mini(earned, ranks.size() - 1)  # next rank, or the last one when done
			if ranks[shown]["tier"] != tier:
				continue
			var done := earned >= ranks.size()
			out.append({
				"name": milestones.display_name(def, profile, shown + 1 if ranks.size() > 1 else 0),
				"description": milestones.display_description(def, profile),
				"tier": TextFormat.line(String(TIER_NAMES[tier])),
				"earned": done,
				"reward": TextFormat.line("+%d %s") % [int(ranks[shown]["reward"]), currency_short],
			})
	return out


static func _branches(profile: Profile, tree: SkillTree,
		currency_short: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for branch in tree.branches:
		var nodes: Array[Dictionary] = []
		var defs: Array = branch.get("nodes", [])
		for node: Dictionary in defs:
			var id: String = node["id"]
			var reason := tree.can_unlock(profile, id)
			var state := "available"
			if id in profile.unlocked:
				state = "owned"
				reason = ""
			elif not reason.is_empty():
				state = "locked"
			nodes.append({
				"id": id,
				"name": tree.node_name(id),
				"description": TextFormat.line(String(node.get("description", ""))),
				"cost": TextFormat.line("%d %s") % [tree.cost(id), currency_short],
				"tier": int(node.get("tier", 1)),
				"state": state,
				"reason": reason,
			})
		var count := func(state: String) -> int:
			return nodes.filter(func(n: Dictionary) -> bool: return n["state"] == state).size()
		out.append({"id": branch["id"], "name": TextFormat.line(String(branch.get("name", ""))),
				"icon": branch.get("icon", ""), "about": TextFormat.line(String(branch.get("about", ""))),
				"nodes": nodes, "owned": count.call("owned"), "ready": count.call("available")})
	return out


static func _earned_count(profile: Profile, milestones: Milestones) -> int:
	var count := 0
	for def in milestones.defs:
		count += mini(profile.rank_of(def["id"]), Milestones.ranks(def).size())
	return count


static func _rank_count(milestones: Milestones) -> int:
	var count := 0
	for def in milestones.defs:
		count += Milestones.ranks(def).size()
	return count
