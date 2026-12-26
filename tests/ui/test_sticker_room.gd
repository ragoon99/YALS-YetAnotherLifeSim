extends GutTest
## The Life room in the sticker style, at every stage of life: who and what is in it, and things
## being stuck on and peeled off.

## An age in each stage.
const AGES := {"baby": 2, "child": 9, "teen": 16, "adult": 30, "midlife": 45, "elder": 75}


func before_each() -> void:
	Settings.reduce_motion = false


func after_each() -> void:
	Settings.reduce_motion = false


func _person(id: int, gender: String, age: int) -> LifeCharacter:
	var person := LifeCharacter.new()
	person.id = id
	person.first_name = "Sam"
	person.last_name = "Stone"
	person.gender = gender
	person.age = age
	return person


func _info(player: LifeCharacter, things := {}) -> Dictionary:
	var info := RoomScene.cover(player)
	info["skin"] = "adult"
	info["cat"] = false
	info.merge(things, true)
	return info


func _room() -> RoomScene:
	var room := RoomScene.new()
	add_child_autofree(room)
	room.size = Vector2(700, 264)
	return room


func test_draws_everyone_at_every_age() -> void:
	for gender: String in ["female", "male"]:
		for age: int in [0, 3, 8, 16, 30, 70]:
			for id in 6:
				var look := StickerRoom.look_of(_person(id, gender, age))
				for mood: String in ["happy", "calm", "sad", "tired"]:
					var art := StickerArt.new(4.0)
					art.person(look, mood, true)
					var image := Image.new()
					assert_eq(image.load_svg_from_string(
							'<svg xmlns="http://www.w3.org/2000/svg" width="100" height="112">%s</svg>' % art.svg()), OK)
					assert_gt(image.get_pixel(50, 50).a, 0.9, "a face for %s, %d" % [gender, age])
					assert_gt(image.get_pixel(50, 79).a, 0.9, "shoulders for %s, %d" % [gender, age])


func test_has_every_hair_and_coat_colour() -> void:
	for hair in Looks.HAIRS:
		assert_true(StickerArt.HAIRS.has(hair), hair)
	for coat in Portrait.COATS:
		assert_true(StickerRoom.COATS.has(coat), coat)


func test_only_new_things_are_stuck_on() -> void:
	var me := _person(1, "female", 30)
	var stickers := StickerRoom.new()
	stickers.show_life(_info(me, {"cat": true}), false)
	assert_false(stickers.is_coming("cat"), "already here when the life is opened")
	stickers.show_life(_info(me, {"cat": true, "car": true, "degree": true, "wedding": true}), false)
	assert_false(stickers.is_coming("cat"))
	for thing: String in ["car", "degree", "wedding"]:
		assert_true(stickers.is_coming(thing), thing)
	stickers.tick(StickerRoom.WAIT + StickerRoom.STICK_SECONDS + StickerRoom.MARKS_SECONDS + 0.01)
	assert_false(stickers.is_coming("car"), "it is on")
	stickers.show_life(_info(me), false)
	stickers.show_life(_info(me, {"cat": true}), false)
	assert_true(stickers.is_coming("cat"), "a new cat after the last one")
	stickers.show_life(_info(_person(2, "male", 40), {"cat": true, "car": true}), false)
	assert_false(stickers.is_coming("car"), "someone else's life")


func test_nothing_moves_with_reduced_motion() -> void:
	Settings.reduce_motion = true
	var me := _person(1, "male", 30)
	var stickers := StickerRoom.new()
	stickers.show_life(_info(me), true)
	stickers.show_life(_info(me, {"cat": true}), true)
	stickers.seat_guest(_person(3, "female", 9), "calm", true)
	assert_false(stickers.is_coming("cat"))
	assert_false(stickers.is_coming("guest"))
	assert_true(stickers.has_guest())


func test_what_goes_is_peeled_off_first() -> void:
	var me := _person(1, "female", 30)
	var stickers := StickerRoom.new()
	stickers.show_life(_info(me, {"cat": true, "car": true}), false)
	stickers.show_life(_info(me, {"car": true}), false)
	assert_true(stickers.is_going("cat"))
	assert_true(stickers._things.has("cat"), "still there while it is peeled off")
	assert_false(stickers.is_going("car"))
	stickers.tick(StickerRoom.WAIT + StickerRoom.PEEL_SECONDS + 0.01)
	assert_false(stickers.is_going("cat"))
	assert_false(stickers._things.has("cat"))
	stickers.show_life(_info(me), false)
	stickers.show_life(_info(me, {"car": true}), false)
	assert_false(stickers.is_going("car"), "it came back")
	assert_true(stickers.is_coming("car"))
	stickers.show_life(_info(me), false)
	stickers.show_life(_info(_person(2, "male", 40)), false)
	assert_false(stickers.is_going("car"), "someone else's life")


func test_the_next_guest_waits_for_the_last_one_to_go() -> void:
	var stickers := StickerRoom.new()
	stickers.show_life(_info(_person(1, "female", 30)), false)
	stickers.seat_guest(_person(3, "male", 33), "calm", true)
	stickers.tick(5.0)
	stickers.seat_guest(_person(4, "female", 50), "calm", true)
	assert_true(stickers.is_going("guest"))
	stickers.tick(StickerRoom.PEEL_SECONDS + 0.01)
	assert_false(stickers.is_going("guest"))
	assert_true(stickers._old_guest.is_empty())
	assert_true(stickers.is_coming("guest"))
	stickers.tick(5.0)
	stickers.clear_guest()
	assert_false(stickers.has_guest())
	assert_true(stickers.is_going("guest"))


func test_a_peel_bends_only_the_loose_part() -> void:
	var textures: Array[Texture2D] = [null, null]
	var flat := StickerPeel.new(Vector2.RIGHT, 1.0, 2.5, 5.0)
	flat.add(textures, Rect2(0, 0, 100, 40), Transform2D.IDENTITY)
	assert_eq(flat.place(Vector2(99, 20)), Vector2(99, 20))
	var half := StickerPeel.new(Vector2.RIGHT, 0.5, PI, 5.0)
	half.add(textures, Rect2(0, 0, 100, 40), Transform2D.IDENTITY)
	assert_eq(half.place(Vector2(40, 20)), Vector2(40, 20))
	assert_true(half.faces_me(Vector2(40, 20)))
	assert_false(half.faces_me(Vector2(90, 20)), "bent over")
	assert_almost_eq(half.place(Vector2(90, 20)).x, 50.0 - (40.0 - 5.0 * PI), 0.01)
	assert_eq(half._cut([Vector2(0, 0), Vector2(100, 0), Vector2(100, 40), Vector2(0, 40)], 50.0, 1.0).size(), 4)


func test_my_cell() -> void:
	var room := _room()
	var mine := {"skin": Skins.PRISON, "cat": true, "car": true, "degree": true, "wedding": true}
	for stage: String in AGES:
		var me := _person(1, "female", AGES[stage] as int)
		room.show_room("life", _info(me))
		assert_eq(room._stickers._stage, stage)
		assert_true(room._lamp_button.visible)
		for served: int in [0, 1, 7, 90]:
			room.show_room("life", _info(me, mine.merged({"served": served})))
			room.show_visitor(_person(3, "male", 40), 90)
			await wait_process_frames(1)
			assert_eq(room._stickers._stage, Skins.PRISON, stage)
			assert_true(room._stickers._things.is_empty(), "my things aren't allowed in")
			assert_false(room._lamp_button.visible or room._cat_button.visible)
		room.clear_visitor()


func test_a_mark_a_year_on_the_wall() -> void:
	var cell := StickerSets.stage_data(Skins.PRISON)
	assert_eq(StickerRoom._years_svg(cell, 0), "")
	var one := StickerRoom._years_svg(cell, 1)
	assert_eq(one.count("v11"), 1)
	assert_gt(one.count("<path"), 1, "the mouse moved in")
	assert_eq(StickerRoom._years_svg(cell, 5).count("v11"), 4, "the fifth goes across")
	assert_eq(StickerRoom._years_svg(cell, 90), StickerRoom._years_svg(cell, 40), "the wall is full")


func test_every_drawing_fits_its_place() -> void:
	var both := {"cat": true, "car": true, "degree": true, "wedding": true,
			"spouse": _person(5, "male", 40), "memory": _person(6, "female", 80)}
	for stage: String in AGES:
		var me := _person(1, "female", AGES[stage] as int)
		for things: Dictionary in [{}, both]:
			var stickers := StickerRoom.new()
			stickers.show_life(_info(me, things), false)
			assert_eq(stickers._things.keys(), StickerSets.things(stage, _info(me, things)), stage)
			for thing: String in stickers._things:
				var art := (stickers._things[thing] as Array[Texture2D])[1].get_image()
				var last := art.get_size() - Vector2i.ONE
				var seen := art.get_used_rect().size
				assert_gt(seen.x * seen.y, 0, thing)
				var most := 0.0
				for x in art.get_width():
					most = maxf(most, maxf(art.get_pixel(x, 0).a, art.get_pixel(x, last.y).a))
				for y in art.get_height():
					most = maxf(most, maxf(art.get_pixel(0, y).a, art.get_pixel(last.x, y).a))
				assert_lt(most, 0.1, "%s is cut off, %s" % [thing, stage])


func test_a_new_stage_shows_its_room_at_once() -> void:
	var stickers := StickerRoom.new()
	var me := _person(1, "female", 4)
	stickers.show_life(_info(me), false)
	assert_true(stickers._things.has("teddy"))
	me.age = 5
	stickers.show_life(_info(me, {"cat": true}), false)
	assert_false(stickers._things.has("teddy"))
	assert_true(stickers._things.has("backpack"))
	assert_true(stickers._coming.is_empty() and stickers._going.is_empty())
	var small := stickers.my_area()
	me.age = 12
	stickers.show_life(_info(me, {"cat": true}), false)
	assert_gt(stickers.my_area().size.y, small.size.y, "I grow")


func test_a_car_waits_until_the_robot_is_off_the_windowsill() -> void:
	var stickers := StickerRoom.new()
	var me := _person(1, "female", 18)
	stickers.show_life(_info(me), false)
	stickers.show_life(_info(me, {"car": true}), false)
	assert_true(stickers.is_going("robot"))
	stickers.tick(StickerRoom.WAIT + StickerRoom.PEEL_SECONDS + 0.01)
	assert_false(stickers.is_going("robot"))
	assert_almost_eq(float(stickers._coming["car"]), 0.01, 0.001)
	stickers.tick(5.0)
	stickers.show_life(_info(me), false)
	assert_true(stickers.is_going("car"))
	assert_true(stickers.is_coming("robot"), "back once the car is gone")


func test_my_hair_greys_with_the_years() -> void:
	var clothes := {"coat": "#CB7059"}
	var last := -1.0
	for age: int in [35, 45, 57]:
		var hair := Color(String(StickerRoom.my_look(_person(1, "female", age), clothes)["hair"]))
		assert_gt(hair.get_luminance(), last, "at %d" % age)
		last = hair.get_luminance()
	assert_eq(Color(String(StickerRoom.my_look(_person(1, "female", 70), clothes)["hair"])),
			Color(StickerArt.GREY_HAIR))


func test_the_closest_of_my_dead_is_remembered() -> void:
	var state := GameState.new()
	state.player = _person(1, "female", 70)
	assert_null(LifeLook.room(state)["memory"])
	for row: Array in [["father", 60, false], ["mother", 80, false], ["friend", 100, false],
			["affair", 95, false], ["sibling", 90, true]]:
		var relation := Relationship.new()
		relation.kind = row[0]
		relation.closeness = row[1]
		relation.person = _person(state.relations.size() + 2, "female", 80)
		relation.person.alive = row[2]
		state.relations.append(relation)
	assert_eq(LifeLook.room(state)["memory"], state.relations[1].person)


func test_a_visitor_sits_down_and_leaves() -> void:
	var room := _room()
	room.show_visitor(_person(3, "male", 33), 70)
	room.show_room("life", _info(_person(1, "female", 30)))
	assert_true(room._stickers.has_guest(), "also when they came before the room was drawn")
	assert_false(room._stickers.is_coming("guest"))
	room.show_visitor(_person(4, "female", 5), 40)
	assert_true(room._stickers.is_coming("guest"))
	room.show_reaction(_person(4, "female", 5), 40, -5)
	await wait_process_frames(3)
	room.clear_visitor()
	assert_false(room._stickers.has_guest())


func test_new_things_wait_until_nothing_covers_the_room() -> void:
	var room := _room()
	var me := _person(1, "female", 30)
	room.show_room("life", _info(me))
	room.hold_stickers(true)
	room.show_room("life", _info(me, {"cat": true}))
	room._process(5.0)
	assert_true(room._stickers.is_coming("cat"), "still to come")
	room.hold_stickers(false)
	room._process(5.0)
	assert_false(room._stickers.is_coming("cat"))


func test_things_are_not_stuck_on_again_at_work() -> void:
	var room := _room()
	var me := _person(1, "female", 30)
	room.show_room("work", _info(me))
	room.show_room("work", _info(me, {"cat": true}))
	assert_true(room._stickers._things.has("cat"))
	assert_false(room._stickers.is_coming("cat"))


func test_drawings_are_kept_until_there_are_too_many() -> void:
	RoomScene._cache.clear()
	RoomScene._cache_size = 0
	var svg := '<rect width="350" height="%d" fill="#FFFFFF"/>'
	var first := RoomScene.texture_of(svg % 1, StickerRoom.AREA, 4.0, true)
	var second := RoomScene.texture_of(svg % 2, StickerRoom.AREA, 4.0, true)
	var room_for := RoomScene.MAX_CACHE / RoomScene._bytes_of(first)
	for i in room_for - 1:
		RoomScene.texture_of(svg % (i + 3), StickerRoom.AREA, 4.0, true)
		assert_same(RoomScene.texture_of(svg % 1, StickerRoom.AREA, 4.0, true), first, "in use")
	assert_lte(RoomScene._cache_size, RoomScene.MAX_CACHE)
	assert_not_same(RoomScene.texture_of(svg % 2, StickerRoom.AREA, 4.0, true), second,
			"the longest unused one is gone")


func test_the_wedding_photo_shows_my_spouse_not_a_parent() -> void:
	var state := GameState.new()
	state.player = _person(1, "female", 30)
	var mother := _person(2, "female", 60)
	var husband := _person(3, "male", 31)
	for pair: Array in [["mother", mother], ["spouse", husband]]:
		var relation := Relationship.new()
		relation.kind = pair[0]
		relation.person = pair[1]
		state.relations.append(relation)
	var info := LifeLook.room(state)
	assert_eq((info["people"] as Array)[0], mother, "relatives come in their own order")
	assert_eq(info["spouse"], husband)
	var stickers := StickerRoom.new()
	var photo := StickerArt.new()
	stickers.show_life(info, false)
	stickers._draw_wedding(photo, info)
	var with_husband := photo.svg()
	info["people"] = [] as Array[LifeCharacter]
	photo = StickerArt.new()
	stickers._draw_wedding(photo, info)
	assert_eq(photo.svg(), with_husband, "the relatives don't matter")
	husband.id = 4
	photo = StickerArt.new()
	stickers._draw_wedding(photo, info)
	assert_ne(photo.svg(), with_husband, "the husband does")


func test_a_guest_goes_on_and_off_from_the_lower_left() -> void:
	var stickers := StickerRoom.new()
	var textures: Array[Texture2D] = [null, null]
	var area := Rect2(0, 0, 60, 80)
	var lower_left := Vector2(6, 74)
	var upper_right := Vector2(46, 20)
	stickers._coming["guest"] = StickerRoom.STICK_SECONDS * 0.5
	var on := stickers._peel("guest", area.size, stickers._coming)
	on.add(textures, area, Transform2D.IDENTITY)
	assert_eq(on.place(lower_left), lower_left, "already on")
	assert_ne(on.place(upper_right), upper_right, "still loose")
	stickers._going["guest"] = StickerRoom.PEEL_SECONDS * 0.5
	var off := stickers._peel("guest", area.size, stickers._going)
	off.add(textures, area, Transform2D.IDENTITY)
	assert_ne(off.place(lower_left), lower_left, "already loose")
	assert_eq(off.place(upper_right), upper_right, "still on")


func test_a_peel_is_cut_off_at_its_bottom() -> void:
	var peel := StickerPeel.new(Vector2.RIGHT, 1.0, 1.0, 5.0)
	peel.bottom = 30.0
	var points := PackedVector2Array([Vector2(0, 0), Vector2(10, 0), Vector2(10, 40), Vector2(0, 40)])
	var uvs := PackedVector2Array([Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)])
	peel._cut_bottom(points, uvs)
	assert_eq(points, PackedVector2Array([Vector2(0, 0), Vector2(10, 0), Vector2(10, 30), Vector2(0, 30)]))
	assert_eq(uvs[2], Vector2(1, 0.75))


func test_the_room_waits_for_the_page_to_turn() -> void:
	var life := (load("res://ui/life_screen.tscn") as PackedScene).instantiate() as LifeScreen
	add_child_autofree(life)
	assert_false(life._room._stickers_held)
	life._turn_page(30)
	assert_true(life._room._stickers_held, "the page covers the room")
	life._turn_page(31)
	await wait_process_frames(2)
	assert_true(life._room._stickers_held, "the next page does too")
	life._page_turn.queue_free()
	await wait_process_frames(2)
	assert_false(life._room._stickers_held)
