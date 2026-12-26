extends GutTest
## What I put on at the mirror: what I can wear, what stays on, and that it changes only my looks.

var _state: GameState


func before_each() -> void:
	var generator := LifeGenerator.new()
	generator.load_data("res://data/names.json", "res://data/traits.json")
	generator.load_countries("res://data/countries.json")
	_state = generator.create(7, 1990, {"gender": "female",
			"look": {"skin": 1, "hair": "brown", "curl": 2, "cut": "curls"}})
	_state.player.age = 30


func _own(id: String) -> void:
	_state.finances.collection.pieces[id] = {}


func _part(id: String) -> Dictionary:
	var parts: Array = Wardrobe.view(_state)["parts"]
	return parts.filter(func(part: Dictionary) -> bool: return part["id"] == id)[0]


func _on(part: String) -> Array:
	return (_part(part)["options"] as Array).filter(
			func(option: Dictionary) -> bool: return option["on"]).map(
			func(option: Dictionary) -> String: return option["id"])


func _look(age := 0) -> Dictionary:
	if age > 0:
		_state.player.age = age
	return StickerRoom.my_look(_state.player,
			StickerSets.stage_data(Skins.for_age(_state.player.age))["me"] as Dictionary)


func test_nothing_changes_until_i_choose() -> void:
	assert_eq(_on("cut"), ["curls"])
	assert_eq(_on("top"), ["shirt"])
	assert_eq(_on("glasses"), [])
	assert_eq(_look()["style"], "curls")
	assert_eq(_look()["wear"], "shirt")
	for stage: Array in Skins.STAGES:
		var age := mini(int(stage[1]), 90)
		if age >= Outfit.MIN_AGE:
			assert_eq(Wardrobe.default_top(age),
					(StickerSets.stage_data(stage[0])["me"] as Dictionary)["wear"], stage[0])


func test_putting_on_and_taking_off() -> void:
	Wardrobe.wear(_state, "hat", "woolly")
	assert_eq(_on("hat"), ["woolly"])
	assert_eq(Wardrobe.wear(_state, "hat", "woolly"), "Back on the sheet.")
	assert_eq(_on("hat"), [])
	assert_eq(_state.player.outfit, {})
	Wardrobe.wear(_state, "top", "roll")
	Wardrobe.wear(_state, "top", "roll")
	assert_eq(_on("top"), ["roll"], "never without a top")
	Wardrobe.wear(_state, "cut", "bun")
	Wardrobe.wear(_state, "cut", "bun")
	assert_eq(_on("cut"), ["bun"])


func test_glasses_i_took_off_stay_off() -> void:
	_state.player.age = 45
	assert_eq(_on("glasses"), ["round"])
	Wardrobe.wear(_state, "glasses", "round")
	assert_eq(_look(50)["glasses"], "")


func test_special_pieces_only_when_they_are_mine() -> void:
	assert_string_contains(Wardrobe.wear(_state, "hat", "crown"), "Not mine yet")
	assert_eq(_on("hat"), [])
	_own("small_crown")
	_own("sequin_jacket")
	Wardrobe.wear(_state, "hat", "crown")
	Wardrobe.wear(_state, "top", "sequins")
	Wardrobe.wear(_state, "jewels", "beads")
	Collecting.lose(_state, "small_crown")
	assert_eq(_on("hat"), [], "sold off my head")
	assert_eq(_on("top"), ["sequins"])
	FinanceSystem.declare_bankruptcy(_state)
	assert_eq(_on("top"), ["shirt"])
	assert_eq(_on("jewels"), ["beads"], "nobody wants those")


func test_closed_hats_tuck_my_hair_in() -> void:
	_own("tiara")
	Wardrobe.wear(_state, "hat", "woolly")
	assert_eq(_look()["style"], "short")
	Wardrobe.wear(_state, "hat", "tiara")
	assert_eq(_look()["style"], "curls")
	Wardrobe.wear(_state, "cut", "bun")
	Wardrobe.wear(_state, "hat", "woolly")
	assert_eq(_look()["style"], "bob")
	Wardrobe.wear(_state, "hat", "woolly")
	assert_eq(_look()["style"], "bun")


func test_dye_greys_and_is_not_inherited() -> void:
	var born := _state.player.look.duplicate()
	Wardrobe.wear(_state, "dye", "teal")
	Wardrobe.wear(_state, "cut", "short")
	assert_eq(_look()["hair"], StickerArt.mix(StickerArt.HAIRS["teal"], "#000000", 0.0))
	assert_ne(_look(70)["hair"], StickerArt.mix(StickerArt.GREY_HAIR, "#000000", 0.0))
	assert_ne(_look(70)["hair"], _look(30)["hair"])
	assert_eq(_state.player.look, born, "what my children get")
	Wardrobe.wear(_state, "dye", "")
	assert_eq(_look(30)["hair"], StickerArt.mix(StickerArt.HAIRS["brown"], "#000000", 0.0))


func test_my_own_colour_is_there_once_until_i_turn_grey() -> void:
	var ids := func() -> Array:
		return (Wardrobe.view(_state)["colours"] as Array).map(
				func(colour: Dictionary) -> String: return colour["id"])
	assert_eq(ids.call(), ["", "black", "ginger", "blonde", "teal"])
	_state.player.age = 60
	assert_eq(ids.call(), ["", "brown", "black", "ginger", "blonde", "teal"])


func test_children_and_prisoners_have_no_mirror() -> void:
	Wardrobe.wear(_state, "hat", "woolly")
	Wardrobe.wear(_state, "dye", "teal")
	_state.legal.prison_years = 2
	assert_false(Wardrobe.can_open(_state))
	assert_eq(Wardrobe.wear(_state, "hat", "woolly"), "")
	_state.legal.prison_years = 0
	var skin := Palette.skin
	Palette.skin = Skins.PRISON
	var inside := _look()
	Palette.skin = skin
	assert_eq(inside.get("hat", ""), "")
	assert_eq(inside["hair"], _look()["hair"], "I keep my hair")
	assert_eq(_look()["hat"], "woolly")
	_state.player.age = 12
	assert_false(Wardrobe.can_open(_state))
	assert_eq(_look()["hat"], "")


func test_saved_with_me_and_nobody_else_wears_it() -> void:
	Wardrobe.wear(_state, "hat", "woolly")
	Wardrobe.wear(_state, "dye", "teal")
	var saved: Dictionary = JSON.parse_string(JSON.stringify(_state.player.to_dict()))
	assert_eq(LifeCharacter.from_dict(saved).outfit, {"hat": "woolly", "dye": "teal"})
	saved["outfit"] = {"hat": "sun", "top": "", "cut": "mullet", "dye": "pink", "glasses": "", "x": "y"}
	assert_eq(LifeCharacter.from_dict(saved).outfit, {"glasses": ""}, "only what exists")
	saved.erase("outfit")
	assert_eq(LifeCharacter.from_dict(saved).outfit, {}, "an old save")
	assert_false(StickerRoom.look_of(_state.player).has("hat"), "as others are drawn")


func test_a_surprise_uses_what_i_have_and_no_luck_of_my_life() -> void:
	_own("tiara")
	var dice := str(_state.rng.to_dict())
	for i in 200:
		Wardrobe.surprise(_state)
		for part: String in Outfit.SLOTS:
			var needs := String(Outfit.piece(_state.player.outfit.get(part, "")).get("needs", "tiara"))
			assert_true(needs == "tiara", needs)
		assert_ne(_state.player.outfit["cut"], "")
	assert_eq(str(_state.rng.to_dict()), dice)


# Earned clothes ------------------------------------------------------------------------------

func _earned() -> Array[String]:
	return EarnedClothes.new_ones(_state, _state.earned_clothes)


func test_every_earned_piece_has_its_words_and_a_condition_that_runs() -> void:
	var count := 0
	for def: Dictionary in Outfit.data()["pieces"]:
		if not def.has("earn"):
			continue
		count += 1
		var earned: Dictionary = def["earn"]
		assert_eq(Conditions.validate(earned["when"]), "", def["id"])
		assert_string_contains(def["missing"], "Not mine yet. ")
		for key: String in ["title", "why"]:
			assert_ne(String(earned[key]), "", def["id"])
	assert_eq(count, 12)
	assert_eq(_earned(), [] as Array[String], "none for just being 30")


func test_what_each_piece_is_earned_with() -> void:
	var spouse := Relationship.create(LifeCharacter.new(), "spouse", 80, 30)
	spouse.person.id = 77
	var deeds := {
		"gradcap": func() -> void: _state.education.add_degree("law"),
		"chef": func() -> void: _state.tally["kitchen"] = 5,
		"party": func() -> void: _state.tally["guests"] = 10,
		"flowers": func() -> void: _state.leisure.helped["park"] = 5,
		"nightcap": func() -> void: _state.player.age = 80,
		"cinema": func() -> void: _state.tally["cinema"] = 5,
		"monocle": func() -> void: _state.count("auction"),
		"stripes": func() -> void: _state.count("served"),
		"vest": func() -> void: _state.player.flags["marathon"] = true,
		"medal": func() -> void: _state.leisure.hobbies["guitar"] = 95.0,
		"bow": func() -> void: _state.add_relation(spouse),
		"scarf": func() -> void: _state.countries_lived.append("japan"),
	}
	for id: String in deeds:
		(deeds[id] as Callable).call()
		assert_eq(_earned(), [id] as Array[String])
		assert_string_contains(Wardrobe.wear(_state, Outfit.piece(id)["slot"], id), "Not mine yet")
		_state.earned_clothes.append(id)
		Wardrobe.wear(_state, Outfit.piece(id)["slot"], id)
		assert_eq(_on(Outfit.piece(id)["slot"]), [id])


func test_school_and_a_degree_i_came_with_earn_nothing() -> void:
	_state.education.add_degree("high_school")
	assert_eq(_earned(), [] as Array[String])
	_state.education.add_degree("bachelor")
	_state.player.flags["came_with_degree"] = true
	assert_eq(_earned(), [] as Array[String])
	_state.education.add_degree("mba")
	assert_eq(_earned(), ["gradcap"] as Array[String])


func test_children_wait_until_they_have_a_mirror() -> void:
	_state.tally["cinema"] = 9
	_state.player.age = 12
	assert_eq(_earned(), [] as Array[String])
	_state.player.age = 13
	assert_eq(_earned(), ["cinema"] as Array[String])


func test_the_years_and_visits_are_counted_and_saved() -> void:
	var careers := Careers.new()
	careers.load_files("res://data/careers.json", "res://data/majors.json")
	for id in CareerSystem.KITCHENS:
		assert_false(careers.get_career(id).is_empty(), id)
	_state.legal.imprison(1)
	CrimeSystem.new(Crimes.new())._serve_year(_state)
	assert_eq(_state.tally, {"served": 1})
	_state.legal.imprison(3)
	Prison.escaped(_state)
	assert_eq(_state.tally, {"served": 1}, "running away isn't serving")
	var saved: Dictionary = JSON.parse_string(JSON.stringify(_state.to_dict()))
	assert_eq(GameState.from_dict(saved).tally, {"served": 1})
	saved.erase("tally")
	assert_eq(GameState.from_dict(saved).tally, {}, "an old save")
