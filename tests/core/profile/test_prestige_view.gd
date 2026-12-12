extends GutTest
## PrestigeView: balance, milestone rows (hidden, ranked, earned) and node states.

var milestones: Milestones
var tree: SkillTree
var profile: Profile


func before_each() -> void:
	milestones = Milestones.new()
	milestones.add({"id": "a", "name": "Alpha", "tier": "bronze", "reward": 2, "check": "year",
		"when": "age > 1", "description": "Do alpha."})
	milestones.add({"id": "h", "name": "???", "hidden": true, "reveal_name": "Hidden",
		"hint": "Hmm.", "tier": "gold", "reward": 9, "check": "year", "when": "age > 1",
		"description": "Secret."})
	milestones.add({"id": "r", "name": "Ranked", "check": "year", "description": "Climb.",
		"ranks": [
		{"tier": "bronze", "reward": 1, "when": "age > 1"},
		{"tier": "silver", "reward": 3, "when": "age > 2"},
	]})
	tree = SkillTree.new()
	tree.set_data({"tier_costs": [3, 6], "branches": [{"id": "b", "name": "Body", "nodes": [
		{"id": "n1", "name": "One", "tier": 1, "requires": [], "description": "d", "effects": {}},
		{"id": "n2", "name": "Two", "tier": 2, "requires": ["n1"], "description": "d",
			"effects": {}},
	]}]})
	profile = Profile.new()


func test_fresh_profile() -> void:
	profile.pp = 4
	var view := PrestigeView.build(profile, milestones, tree, "PP")
	assert_eq(view["balance"], "4 PP")
	assert_eq(view["earned"], "0 of 4 milestones earned")
	var names: Array = (view["milestones"] as Array).map(
			func(m: Dictionary) -> String: return m["name"])
	assert_eq(names, ["Alpha", "Ranked I", "???"], "grouped by tier")
	var nodes: Array[Dictionary] = view["branches"][0]["nodes"]
	assert_eq(nodes[0]["state"], "available")
	assert_eq(nodes[0]["cost"], "3 PP")
	assert_eq(nodes[1]["state"], "locked")
	assert_string_contains(nodes[1]["reason"], "Requires One")


func test_progress_shows_next_rank_and_reveals() -> void:
	profile.earned = {"h": 1, "r": 1}
	profile.unlocked.assign(["n1"])
	var view := PrestigeView.build(profile, milestones, tree, "PP")
	assert_eq(view["earned"], "2 of 4 milestones earned")
	var rows: Array[Dictionary] = view["milestones"]
	var by_name := {}
	for row in rows:
		by_name[row["name"]] = row
	assert_true(by_name.has("Ranked II"), "next rank shown")
	assert_false(by_name["Ranked II"]["earned"])
	assert_true(by_name["Hidden"]["earned"])
	assert_eq(by_name["Hidden"]["description"], "Secret.")
	assert_eq(view["branches"][0]["nodes"][0]["state"], "owned")
