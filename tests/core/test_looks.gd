extends GutTest
## How people look: by country, between their parents, and the same for life.

var _generator: LifeGenerator


func before_all() -> void:
	_generator = LifeGenerator.new()
	_generator.load_data("res://data/names.json", "res://data/traits.json")
	_generator.load_countries("res://data/countries.json")


func _born(seed_value: int, look := {}, country := "") -> GameState:
	var options := {"look": look, "gender": "female"}
	if not country.is_empty():
		options["stork_place"] = [country, ""]
	return _generator.create(seed_value, 1990, options)


func _family(state: GameState, kind: String) -> Array[LifeCharacter]:
	var out: Array[LifeCharacter] = []
	for r in state.living([kind]):
		out.append(r.person)
	return out


func _within(look: Dictionary, mother: Dictionary, father: Dictionary) -> bool:
	for key: String in ["skin", "curl"]:
		var ends: Array = [mother[key], father[key]]
		if look[key] < ends.min() or look[key] > ends.max():
			return false
	return look["hair"] in [mother["hair"], father["hair"]]


func test_every_country_has_looks() -> void:
	var ids := _generator.countries.defs.map(func(c: Dictionary) -> String: return c["id"])
	assert_gt(ids.size(), 190)
	var data := DataLoader.load_dict(Looks.PATH)
	assert_eq(FamilyLooks.validate(data, ids), [] as Array[String])
	(data["countries"] as Dictionary).erase("se")
	(data["countries"] as Dictionary)["no"] = {"martian": 100}
	assert_eq(FamilyLooks.validate(data, ids).size(), 2)


func test_strangers_fit_their_country() -> void:
	var skins := {"se": 0.0, "in": 0.0, "ng": 0.0}
	for country: String in skins:
		for i in 300:
			var look := Looks.pick(country, "female", i)
			assert_eq(Looks.from_dict(look), look)
			skins[country] += int(look["skin"]) / 300.0
	assert_lt(skins["se"], 0.5)
	assert_between(skins["in"], 1.3, 2.4)
	assert_gt(skins["ng"], 3.0)
	assert_eq(Looks.pick("br", "male", 7), Looks.pick("br", "male", 7), "the same every time")


func test_parents_are_close_but_never_a_copy() -> void:
	for gender: String in FamilyLooks.CUTS:
		for skin in Looks.SKINS:
			for hair in Looks.HAIRS:
				for cut: String in FamilyLooks.CUTS[gender]:
					var me := FamilyLooks.with_cut({"skin": skin, "hair": hair, "curl": 0, "cut": ""}, cut)
					var folks := FamilyLooks.parents(me)
					assert_true(_within(me, folks[0], folks[1]), str(me))
					for parent in folks:
						assert_ne(parent["cut"], cut, str(me))
						assert_eq(Looks.from_dict(parent), parent)


func test_a_family_belongs_together() -> void:
	var siblings := 0
	for seed_value in 60:
		var state := _born(seed_value)
		var mother := _family(state, "mother")[0].look
		var father := _family(state, "father")[0].look
		assert_eq([mother, father], FamilyLooks.parents(state.player.look))
		assert_true(state.player.look["cut"] in FamilyLooks.CUTS["female"])
		for sibling in _family(state, "sibling"):
			siblings += 1
			assert_true(_within(sibling.look, mother, father))
	assert_gt(siblings, 10)


func test_children_take_after_both_parents() -> void:
	var skins := {}
	for i in 80:
		var child := LifeCharacter.new()
		child.id = i
		child.gender = ["female", "male"][i % 2]
		var ginger := {"skin": 0, "hair": "ginger", "curl": 1, "cut": "waves"}
		var dark := {"skin": 3, "hair": "black", "curl": 2, "cut": "crop"}
		FamilyLooks.inherit(child, ginger, dark)
		assert_true(_within(child.look, ginger, dark))
		skins[child.look["skin"]] = true
	assert_eq(skins.size(), 4, "anything in between")


func test_a_child_never_wears_a_parents_cut() -> void:
	var cuts: Array[String] = ["crop"]
	cuts.assign(cuts + Looks.CURLS.keys())
	for gender: String in Looks.WORN:
		for one in cuts:
			for other in cuts:
				for curl in 3:
					var child := LifeCharacter.new()
					child.id = curl
					child.gender = gender
					FamilyLooks.inherit(child, {"skin": 1, "hair": "dark", "curl": curl, "cut": one},
							{"skin": 1, "hair": "dark", "curl": curl, "cut": other})
					assert_false(child.look["cut"] in [one, other], "%s: %s, %s" % [gender, one, other])
					assert_eq(Looks.from_dict(child.look), child.look)


func test_people_i_meet_differ_and_wear_cuts_for_their_gender() -> void:
	var state := _born(8, {}, "br")
	var seen := {}
	for i in 40:
		var gender: String = ["female", "male"][i % 2]
		var person := _generator.people.make(state, gender, 30)
		assert_true(person.look["cut"] in (Looks.WORN[gender] as Array)[person.look["curl"]])
		seen[str(person.look)] = true
	assert_gt(seen.size(), 12)


func test_the_look_i_pick_is_mine_and_changes_nothing_else() -> void:
	var look := {"skin": 4, "hair": "ginger", "curl": 2, "cut": "afro"}
	var mine := _born(5, look)
	var other := _born(5)
	assert_eq(mine.player.look, look)
	assert_ne(other.player.look, look)
	assert_eq(mine.player.full_name(), other.player.full_name())
	assert_eq(mine.player.stats, other.player.stats)
	assert_eq(mine.relations.size(), other.relations.size())
	assert_eq(_born(5, {"skin": 9, "hair": "green"}).player.look, other.player.look, "nonsense")


func test_looks_are_saved_and_old_saves_get_them() -> void:
	var state := _born(11, {}, "ng")
	var saved: Dictionary = JSON.parse_string(JSON.stringify(state.to_dict()))
	var loaded := GameState.from_dict(saved)
	assert_eq(loaded.player.look, state.player.look)
	for i in state.relations.size():
		assert_eq(loaded.relations[i].person.look, state.relations[i].person.look)
	(saved["player"] as Dictionary).erase("look")
	for r: Dictionary in saved["relations"]:
		(r["person"] as Dictionary).erase("look")
	var old := GameState.from_dict(saved)
	var preview := LifeCharacter.from_dict(saved["player"] as Dictionary)
	assert_eq(old.player.look, Looks.of(preview), "the menu shows the same person")
	assert_gt(int(old.player.look["skin"]), 1)
	var folks := FamilyLooks.parents(old.player.look)
	for r in old.relations:
		assert_false(r.person.look.is_empty(), r.kind)
	assert_eq([_family(old, "mother")[0].look, _family(old, "father")[0].look], folks)


func test_an_heir_keeps_their_look() -> void:
	var state := _born(3)
	state.player.age = 60
	var child := _generator.people.make(state, "male", 30, state.player.last_name)
	FamilyLooks.inherit(child, state.player.look, {})
	state.add_relation(Relationship.create(child, "child", 70, 30))
	var heir := _generator.create_heir(state, child.id)
	assert_eq(heir.player.look, child.look)
	assert_eq(_family(heir, "mother")[0].look, state.player.look)
	for kid in _family(heir, "child"):
		assert_true(_within(kid.look, heir.player.look, _family(heir, "spouse")[0].look))
