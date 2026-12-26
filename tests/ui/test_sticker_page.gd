extends GutTest
## The sticker pictures of the other tabs, the class and the workplaces, and the portraits.

const AGES := {"baby": 2, "child": 9, "teen": 16, "adult": 30, "midlife": 45, "elder": 75}
const PLACES: Array[String] = ["office", "kitchen", "hospital", "classroom", "site", "stage"]


func after_each() -> void:
	Palette.use(false)


func _person(id: int, gender: String, age: int) -> LifeCharacter:
	var person := LifeCharacter.new()
	person.id = id
	person.first_name = "Sam"
	person.last_name = "Stone"
	person.gender = gender
	person.age = age
	return person


func _info(age: int, things := {}) -> Dictionary:
	var info := RoomScene.cover(_person(1, "female", age))
	info["skin"] = Skins.for_age(age)
	info["cat"] = false
	info.merge(things, true)
	return info


func _crew(count: int, bubble := "") -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for i in count:
		out.append({"person": _person(10 + i, "male", 40), "tone": "plain", "bubble": bubble})
	return out


func _room() -> PageRoom:
	var room := PageRoom.new()
	add_child_autofree(room)
	room.size = Vector2(700, 264)
	return room


func test_every_page_draws_at_every_age_by_day_and_night() -> void:
	var room := _room()
	var family: Array[LifeCharacter] = []
	for i in 6:
		family.append(_person(20 + i, "male", 12 * i))
	for dark: bool in [false, true]:
		Palette.use(dark)
		for stage: String in AGES:
			for page: String in ["people", "assets", "activities"]:
				room.show_room(page, _info(AGES[stage] as int, {"people": family, "cat": true}))
				await wait_process_frames(1)
				assert_true(Rect2(0, 0, RoomScene.WIDTH, RoomScene.HEIGHT).encloses(room._my_area()),
						"%s on %s" % [stage, page])
				assert_eq(room._cat_button.visible, page != "activities", page)
				assert_eq(room._lamp_button.visible, page == "activities", page)


func test_every_tab_has_a_place_in_prison() -> void:
	var room := _room()
	for dark: bool in [false, true]:
		Palette.use(dark)
		for stage: String in ["child", "teen", "adult", "elder"]:
			for visitor: LifeCharacter in [null, _person(5, "male", 70), _person(6, "female", 3)]:
				for page: String in ["people", "assets", "activities"]:
					room.show_room(page, _info(AGES[stage] as int,
							{"skin": Skins.PRISON, "closest": visitor, "cat": true, "served": 2}))
					await wait_process_frames(1)
					assert_true(Rect2(0, 0, RoomScene.WIDTH, RoomScene.HEIGHT).encloses(room._my_area()))
					assert_eq(room._me_button.visible, page != "assets", "%s in prison" % page)
					assert_false(room._cat_button.visible or room._lamp_button.visible, page)
					assert_eq(room._picture._seats.size(),
							2 if page == "people" and visitor != null else 1, page)
	room.show_room("assets", _info(30))
	assert_true(room._me_button.visible, "free again")


func test_only_what_i_have_is_on_the_sideboard() -> void:
	var counts := {}
	for have: Dictionary in [{}, {"car": true, "keys": true}, {"home": true, "keys": true},
			{"home": true, "keys": true, "car": true, "cat": true}]:
		var picture := StickerPage.new()
		picture.show_page("assets", _info(30, have), [], false)
		counts[have.keys()] = picture._stuck.size()
	assert_eq(counts.values(), [1, 3, 4, 6], "the piggy bank is always there")


func test_photos_of_the_people_i_have() -> void:
	for count: int in [0, 2, 6]:
		var family: Array[LifeCharacter] = []
		for i in count:
			family.append(_person(20 + i, "female", 30))
		var picture := StickerPage.new()
		picture.show_page("people", _info(30, {"people": family}), [], false)
		assert_eq(picture._stuck.size(), mini(count, 4))


func test_every_workplace_with_any_crew() -> void:
	var scene := WorkplaceScene.new()
	add_child_autofree(scene)
	scene.size = Vector2(700, 264)
	for dark: bool in [false, true]:
		Palette.use(dark)
		for place: String in PLACES + ([Office.OTHER_PLACE] as Array[String]):
			for count in 4:
				scene.show_place(place, _info(30), _crew(count))
				await wait_process_frames(1)
				assert_gt(scene._picture._seats.size(), 0, place)
				assert_eq(scene._picture._seats.filter(
						func(who: Dictionary) -> bool: return who["me"]).size(), 1, place)


func test_the_bubbles() -> void:
	for bubble: String in ["dots", "bang", "heart", "storm"]:
		var picture := StickerPage.new()
		picture.show_page("office", _info(30), _crew(3, bubble), false)
		var said := picture._seats.filter(func(who: Dictionary) -> bool: return who.has("bubble"))
		assert_eq(said.size(), 3, bubble)
		var image := ((said[0] as Dictionary)["bubble"] as Texture2D).get_image()
		assert_gt(image.get_used_rect().size.x, 60, bubble)
	var quiet := StickerPage.new()
	quiet.show_page("office", _info(30), _crew(3), false)
	assert_false(quiet._seats.any(func(who: Dictionary) -> bool: return who.has("bubble")))


func test_the_promotion_race_seats_me_and_my_rival() -> void:
	var picture := StickerPage.new()
	picture.show_page("race", _info(30), _crew(1), false)
	assert_eq(picture._seats.size(), 2)


func test_my_class() -> void:
	var state := GameState.new()
	state.player = _person(1, "female", 12)
	assert_eq(School.rows(state), [] as Array[Dictionary], "not at school")
	state.education.stage = "secondary"
	assert_true(state.education.in_school())
	assert_eq(School.rows(state), [] as Array[Dictionary], "nobody I know there")
	var classmate := _relation(state, "classmate", _person(3, "male", 12))
	assert_eq(School.rows(state), [{"person": null}, {"person": classmate}] as Array[Dictionary])
	var picture := StickerPage.new()
	picture.show_page("school", _info(12), School.rows(state), false)
	assert_eq(picture._seats.size(), 2, "me and them, no teacher")
	var teacher := _relation(state, "teacher", _person(4, "female", 50))
	assert_eq(School.rows(state)[0]["person"], teacher)
	picture.show_page("school", _info(12), School.rows(state), false)
	assert_eq(picture._seats.size(), 3)


func test_nothing_is_cut_off_by_its_own_place() -> void:
	var family: Array[LifeCharacter] = [_person(20, "male", 40)]
	var all := {"people": family, "cat": true, "car": true, "home": true, "keys": true}
	for page: String in ["people", "assets", "activities", "school", "race"] + PLACES:
		for age: int in AGES.values():
			var picture := StickerPage.new()
			picture.show_page(page, _info(age, all), _crew(3), false)
			for thing: Dictionary in picture._stuck + picture._last:
				_check_edges(thing["textures"] as Array[Texture2D], true, "%s %s" % [page, thing["area"]])
			for who in picture._seats:
				_check_edges(who["textures"] as Array[Texture2D], false, "%s at %d" % [page, age])


func test_every_hair_fits_under_a_hat_and_on_a_portrait() -> void:
	for face: String in ["grown", "man", "child", "baby"]:
		for style: String in StickerArt._HAIR:
			for wear: String in ["", "hoodie", "blazer"]:
				var look := {"face": face, "style": style, "hair": "#443322",
						"skin": StickerArt.SKINS[4], "coat": "#5C86BC", "glasses": "round", "old": true, "wear": wear}
				var image := Portrait._render(look, true, "happy", 2.0).get_image()
				var most := 0.0
				for x in image.get_width():
					most = maxf(most, image.get_pixel(x, 0).a)
				for y in image.get_height():
					most = maxf(most, maxf(image.get_pixel(0, y).a,
							image.get_pixel(image.get_width() - 1, y).a))
				assert_lt(most, 0.1, "%s with %s in a %s" % [face, style, wear])


# Its picture must end before its place does; people may be cut at the bottom.
func _check_edges(textures: Array[Texture2D], bottom: bool, about: String) -> void:
	var image := textures[1].get_image()
	var last := image.get_size() - Vector2i.ONE
	var most := 0.0
	for x in image.get_width():
		most = maxf(most, maxf(image.get_pixel(x, 0).a, image.get_pixel(x, last.y).a if bottom else 0.0))
	for y in image.get_height():
		most = maxf(most, maxf(image.get_pixel(0, y).a, image.get_pixel(last.x, y).a))
	assert_lt(most, 0.1, about)


func test_skin_and_hair_show_on_every_kind_of_portrait() -> void:
	var person := _person(3, "female", 30)
	var pictures: Array[PackedByteArray] = []
	for skin in Looks.SKINS:
		person.look = {"skin": skin, "hair": "black", "curl": 2, "cut": "braids"}
		pictures.append(Portrait.texture(person).get_image().get_data())
	for i in pictures.size():
		assert_eq(pictures.find(pictures[i]), i)
	person.age = 7
	assert_eq(Portrait.look(person)["style"], "braids")
	person.look["cut"] = "afro"
	assert_eq(Portrait.look(person)["style"], "puffs")


func test_a_mood_shows_on_a_portrait() -> void:
	var person := _person(3, "male", 40)
	assert_eq([Portrait.mood_of("bad"), Portrait.mood_of("good"), Portrait.mood_of("risky")],
			["angry", "happy", "calm"])
	assert_same(Portrait.texture(person), Portrait.texture(person), "drawn once")
	assert_not_same(Portrait.texture(person), Portrait.texture(person, false, "angry"))
	var alive := Portrait.texture(person, false, "tired").get_image()
	person.alive = false
	var dead := Portrait.texture(person).get_image()
	assert_ne(alive.get_data(), dead.get_data())
	for y in range(0, dead.get_height(), 9):
		for x in range(0, dead.get_width(), 9):
			assert_almost_eq(dead.get_pixel(x, y).s, 0.0, 0.02)


func test_a_portrait_keeps_its_place_in_a_row() -> void:
	var portrait := Portrait.rect(_person(3, "male", 40), 40)
	add_child_autofree(portrait)
	assert_eq(portrait.get_combined_minimum_size(), Vector2.ONE * Palette.px(40))
	assert_gt((portrait.get_child(0) as Control).size.y, portrait.size.y, "a little larger")


func _relation(state: GameState, kind: String, person: LifeCharacter) -> LifeCharacter:
	var relation := Relationship.new()
	relation.kind = kind
	relation.person = person
	state.relations.append(relation)
	return person
