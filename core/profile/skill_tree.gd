class_name SkillTree
extends RefCounted
## Account-wide skill tree (skill_tree.json): branches of nodes bought with Prestige Points.
## Node cost comes from its tier; effects are combined and capped by Bonuses.

const MIN_TIER := 1

var tier_costs: Array[int] = []
var branches: Array[Dictionary] = []

var _nodes: Dictionary = {}  # node id -> node definition


## A missing or malformed file leaves the tree empty (DataLoader reports the error).
func load_file(path: String) -> void:
	set_data(DataLoader.load_dict(path))


func set_data(data: Dictionary) -> void:
	tier_costs.clear()
	branches.clear()
	_nodes.clear()
	var costs: Array = data.get("tier_costs", [])
	for c: Variant in costs:
		tier_costs.append(int(c))
	var branch_defs: Array = data.get("branches", [])
	for branch: Dictionary in branch_defs:
		branches.append(branch)
		var nodes: Array = branch.get("nodes", [])
		for node: Dictionary in nodes:
			_nodes[node["id"]] = node


func get_node_def(id: String) -> Dictionary:
	return _nodes.get(id, {})


func node_ids() -> Array[String]:
	var ids: Array[String] = []
	for id: String in _nodes:
		ids.append(id)
	return ids


func cost(id: String) -> int:
	var tier := int(get_node_def(id).get("tier", MIN_TIER))
	if tier < MIN_TIER or tier > tier_costs.size():
		return 0
	return tier_costs[tier - 1]


## Total cost of every node.
func total_cost() -> int:
	var total := 0
	for id: String in _nodes:
		total += cost(id)
	return total


## "" if the profile can buy the node now, otherwise the reason it can't.
func can_unlock(profile: Profile, id: String) -> String:
	var node := get_node_def(id)
	if node.is_empty():
		return TextFormat.line("Unknown skill.")
	if id in profile.unlocked:
		return TextFormat.line("Already unlocked.")
	var missing := PackedStringArray()
	var requires: Array = node.get("requires", [])
	for req: String in requires:
		if req not in profile.unlocked:
			missing.append(node_name(req))
	if not missing.is_empty():
		return TextFormat.line("Requires %s.") % ", ".join(missing)
	if profile.pp < cost(id):
		return TextFormat.line("Needs %d points.") % cost(id)
	return ""


## Buys the node. Returns false (and changes nothing) if can_unlock() refuses.
func unlock(profile: Profile, id: String) -> bool:
	if not can_unlock(profile, id).is_empty():
		return false
	profile.pp -= cost(id)
	profile.unlocked.append(id)
	return true


## Refunds every unlocked node. Returns the points refunded.
func respec(profile: Profile) -> int:
	var refund := 0
	for id in profile.unlocked:
		refund += cost(id)
	profile.pp += refund
	profile.unlocked.clear()
	return refund


## Combined, capped effects of the given nodes (unknown ids are ignored).
func bonuses(unlocked: Array[String]) -> Dictionary:
	var effect_list: Array[Dictionary] = []
	for id in unlocked:
		var effects: Dictionary = get_node_def(id).get("effects", {})
		effect_list.append(effects)
	return Bonuses.combine(effect_list)


func node_name(id: String) -> String:
	return TextFormat.line(String(get_node_def(id).get("name", id)))


## Problems in skill_tree.json data, for the content linter.
static func validate(data: Dictionary) -> Array[String]:
	var problems: Array[String] = []
	var costs: Array = data.get("tier_costs", [])
	if costs.is_empty():
		problems.append("tier_costs must be a non-empty list")
	for c: Variant in costs:
		if typeof(c) not in [TYPE_INT, TYPE_FLOAT] or int(c) <= 0:
			problems.append("tier_costs must be positive numbers")
	var ids := {}
	var branch_defs: Array = data.get("branches", [])
	if branch_defs.is_empty():
		problems.append("branches must be a non-empty list")
	for branch: Dictionary in branch_defs:
		var where := "branch %s" % branch.get("id", "?")
		if not branch.has("id") or not branch.has("name"):
			problems.append("%s: needs id and name" % where)
		var capstones := 0
		var nodes: Array = branch.get("nodes", [])
		for node: Dictionary in nodes:
			var id := String(node.get("id", ""))
			var at := "%s node %s" % [where, id]
			if id.is_empty() or ids.has(id):
				problems.append("%s: missing or duplicate id" % at)
			ids[id] = int(node.get("tier", 0))
			for key: String in ["name", "description"]:
				if String(node.get(key, "")).is_empty():
					problems.append("%s: missing %s" % [at, key])
			var tier := int(node.get("tier", 0))
			if tier < MIN_TIER or tier > costs.size():
				problems.append("%s: tier must be 1–%d" % [at, costs.size()])
			if node.get("capstone", false):
				capstones += 1
			for p in Bonuses.validate(node.get("effects")):
				problems.append("%s: %s" % [at, p])
		if capstones > 1:
			problems.append("%s: at most one capstone" % where)
	for branch: Dictionary in branch_defs:
		var nodes: Array = branch.get("nodes", [])
		for node: Dictionary in nodes:
			var requires: Array = node.get("requires", [])
			for req: Variant in requires:
				if not ids.has(String(req)):
					problems.append("node %s: unknown requirement '%s'" % [node.get("id"), req])
				elif int(ids[String(req)]) >= int(node.get("tier", 0)):
					# Requirements point to lower tiers, which also rules out cycles.
					problems.append("node %s: requirement '%s' must be a lower tier" % [
						node.get("id"),
						req,
					])
	return problems
