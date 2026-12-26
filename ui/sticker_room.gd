class_name StickerRoom
extends RefCounted
## The Life room in the sticker style, or my cell in prison: a quiet flat room, with a white edge only on
## people, pets and things I own. Something new is stuck on, and what goes is peeled off.
## RoomScene keeps the tapping, the weather and the tags, and calls these draw functions in
## its own _draw.

const AREA := Rect2(0, 0, RoomScene.WIDTH, RoomScene.HEIGHT)
## Pixels per grid unit: a sticker's edge has to stay sharp on a phone's full width.
const RASTER := 4.0
## Seconds it takes to stick something on and to peel it off, and to wait before that so it
## isn't missed.
const STICK_SECONDS := 1.15
const PEEL_SECONDS := 0.7
const WAIT := 0.35
## Seconds the little marks around a new sticker stay once it's on.
const MARKS_SECONDS := 0.3
## The share of the time after which it's all smoothed down and gets pressed.
const PRESS_FROM := 0.86
## The way a sticker is smoothed down: from its lower left to its upper right corner. A thing
## comes off the way back, a guest again from the lower left.
const WAY := Vector2(0.78, -0.625)
## The corners are empty: how far along that way the picture starts and ends.
const THING_SPAN := Vector2(0.16, 1.0)
const GUEST_SPAN := Vector2(0.05, 0.8)
const SHADOW := Color(0.133, 0.188, 0.302, 0.2)
const SHADOW_FALL := 1.4
## Where the desk hides the bottom of the people behind it. My own seat can be lower.
const DESK_TOP := 95.5
const MY_X := 137.0
const GUEST_X := 224.0
## Further to the right a guest would lean out over the end of the desk.
const MAX_SHIFT := 5.0
## Head and shoulders on the 100 grid, with room for the edge.
const PERSON := Rect2(6, -4, 88, 116)
const HAT_ROOM := 3.0  # above a hat, for its edge
## Per face: size in the room, and the height on the 100 grid that touches the desk.
const SIZES := {"grown": [0.66, 106.0], "man": [0.66, 106.0], "child": [0.6, 87.0],
		"baby": [0.52, 81.0]}
## White edge of a sticker, both sides together, in grid units of the room.
const EDGE := 2.8
const SMALL_EDGE := 2.6
## The window per season and at night in dark mode: three bands of sky,
## sun or moon, cloud, far and near houses.
const SKIES := [
	["#C9DEEA", "#DDE6EC", "#EFE8E4", "#FBF0D3", "#FBFCFD", "#BCCBD8", "#A3B6C8"],
	["#BFDCEC", "#D2E6F0", "#E6EFF1", "#FBE9B4", "#FBFCFD", "#B4C8D8", "#9AB2C8"],
	["#D3CFE2", "#EBCDC6", "#F4DCBF", "#FBEBC8", "#F1EEF2", "#C9BFD0", "#B0A8C6"],
	["#566089", "#6B729B", "#8480A6", "#F3EACB", "#6E769F", "#4A5279", "#3D456B"],
]
const NIGHT := ["#2B3352", "#373F63", "#474A70", "#E6DDBE", "#4A5278", "#232A45", "#1B2138"]
## The game's coat colours, softer.
const COATS := {"#7E5AA8": "#9480BE", "#3F8FA8": "#5F9CB0", "#8A6A3E": "#A98D62",
		"#C9506A": "#CB7059", "#4E9A5F": "#74AE93", "#3F68C8": "#5C86BC", "#D88A22": "#D9A84C"}
const MARKS := "#5C86BC"
## Things on the windowsill, in front of the furniture. The others are behind me.
const ON_SILL: Array[String] = ["robot", "birdhouse", "car", "cat"]
const NEAR := Rect2(90, 72, 172, 52)
## The years in which my hair turns grey.
const GREYING := Vector2(35, Portrait.GREY_AGE)
const DYE_GREYS := 0.5  # how much of that shows in dyed hair
const WEDDING_AGE := 30
const MOST_MARKS := 40  # two rows on the wall
const CLOUD := Rect2(290, 28, 44, 18)
const TAIL_AREA := Rect2(300, 78, 16, 18)
const TAIL_ROOT := Vector2(303.2, 91.0)

var _player: LifeCharacter
var _stage := ""
var _my_seat := {}  # "size" and "cut", see _draw_person
var _back: Texture2D  # wall, floor and sky
var _cloud: Texture2D  # null in my cell
var _front: Texture2D  # houses, window bars, lamp and furniture
var _near: Texture2D  # what I sit at or in, and what stands on it
var _guest: Array[Texture2D] = []  # sticker, edge
var _guest_face := "grown"
var _guest_mood := "calm"
var _guest_ink := StickerArt.INK
var _things: Dictionary = {}  # thing -> [sticker, edge]
var _tail: Array[Texture2D] = []
var _coming: Dictionary = {}  # thing or "guest" -> seconds since it began to be stuck on
var _going: Dictionary = {}  # the same, being peeled off
var _guest_x := GUEST_X
var _my_x := MY_X
var _guest_place := GUEST_X  # where a guest I'm close to sits
var _old_guest: Dictionary = {}  # the guest being peeled off, see draw_person


## info: see RoomScene.show_room. Whatever this life has that it didn't have the last time gets
## stuck on, and what it lost comes off; the first picture of a life or stage shows everything in
## place, and so does any without animate.
func show_life(info: Dictionary, dark: bool, animate := true) -> void:
	var player := info["player"] as LifeCharacter
	var stage := Skins.PRISON if info["skin"] == Skins.PRISON else Skins.for_age(player.age)
	var known := player == _player and stage == _stage
	_player = player
	_stage = stage
	if not known:
		_things.clear()
		_coming.clear()
		_going.clear()
		_old_guest = {}
	var set_up := StickerSets.stage_data(stage)
	var sky := sky_of(int(info["season"]), dark)
	var walls: Array = (set_up["walls"] as Dictionary)["dark" if dark else "light"]
	var me: Dictionary = set_up["me"]
	var behind := drawing(StickerSets.steps(set_up, "behind", dark))
	if stage == Skins.PRISON:  # the window is in the drawing
		me = me.merged(StickerSets.stage_data(Skins.for_age(player.age))["me"] as Dictionary)
		me["cut"] = DESK_TOP
		_back = texture(walls_svg(walls))
		_cloud = null
		_front = texture(behind + _years_svg(set_up, int(info.get("served", 0))))
	else:
		_back = texture(walls_svg(walls) + window_svg(sky, walls))
		_cloud = cloud(sky)
		_front = texture(houses_svg(sky, walls) + behind)
	_near = texture(drawing(StickerSets.steps(set_up, "in_front", dark)), NEAR)
	_my_x = float(set_up.get("x", MY_X))
	_guest_place = float(set_up.get("guest_x", GUEST_X))
	_show_me(info, me)
	var wanted := StickerSets.things(stage, info)
	var moving := known and animate and not Settings.reduce_motion
	for thing: String in _things.keys():
		if thing in wanted:
			continue
		_coming.erase(thing)
		if not moving:
			_things.erase(thing)
		elif not _going.has(thing):
			_going[thing] = -WAIT
	for thing in wanted:
		if moving and (not _things.has(thing) or _going.has(thing)):
			_coming[thing] = -WAIT - (PEEL_SECONDS if _is_taken(thing) else 0.0)
		_going.erase(thing)
		_things[thing] = pair(_draw_mine(thing, info), StickerSets.area(thing, stage))
	if _things.has("cat"):
		_tail = cat_tail()


## Whoever the event is about sits down beside me. arrived: they weren't here yet.
func seat_guest(person: LifeCharacter, mood: String, arrived: bool) -> void:
	if arrived:
		clear_guest()
	var look := look_of(person)
	_guest_face = look["face"]
	_guest_mood = mood
	_guest_ink = StickerArt.ink_on(String(look["skin"]))
	_guest = person(look, mood, float((SIZES[_guest_face] as Array)[0]))
	if arrived and not Settings.reduce_motion:
		_coming["guest"] = 0.0 if _old_guest.is_empty() else -PEEL_SECONDS


func has_guest() -> bool:
	return not _guest.is_empty()


func clear_guest() -> void:
	if has_guest() and not Settings.reduce_motion and float(_coming.get("guest", 0.0)) >= 0.0:
		_old_guest = {"textures": _guest, "face": _guest_face, "mood": _guest_mood, "ink": _guest_ink,
				"x": _guest_x}
		_going["guest"] = 0.0
	_guest = []
	_coming.erase("guest")


## Whether this thing is still being stuck on.
func is_coming(thing: String) -> bool:
	return _coming.has(thing)


## Whether this thing is still being peeled off.
func is_going(thing: String) -> bool:
	return _going.has(thing)


func tick(delta: float) -> void:
	for thing: String in _coming.keys():
		_coming[thing] = float(_coming[thing]) + delta
		if float(_coming[thing]) >= STICK_SECONDS + MARKS_SECONDS:
			_coming.erase(thing)
	for thing: String in _going.keys():
		_going[thing] = float(_going[thing]) + delta
		if float(_going[thing]) >= PEEL_SECONDS:
			_going.erase(thing)
			if thing == "guest":
				_old_guest = {}
			else:
				_things.erase(thing)


## The wall and the sky; the weather comes on top of it.
func draw_outside(canvas: CanvasItem, time: float) -> void:
	canvas.draw_texture_rect(_back, AREA, false)
	if _cloud != null:
		draw_cloud(canvas, _cloud, time)


static func sky_of(season: int, dark: bool) -> Array:
	return NIGHT if dark else SKIES[season % SKIES.size()]


static func cloud(sky: Array) -> Texture2D:
	return texture(_cloud_svg(sky), CLOUD)


static func draw_cloud(canvas: CanvasItem, picture: Texture2D, time: float) -> void:
	var drift := 5.0 * sin(time * TAU / 28.0)
	canvas.draw_texture_rect(picture, Rect2(CLOUD.position + Vector2(drift, 0), CLOUD.size), false)


static func cat_tail() -> Array[Texture2D]:
	var tail := StickerArt.new(EDGE)
	tail.open("translate(282 66) scale(.62)")
	tail.line("M34 41C42 41 44 34 40 28.500", "#626D88", 4.4, false)
	tail.close()
	return pair(tail, TAIL_AREA)


## How the cat's tail is turned.
static func tail_swing(time: float) -> Transform2D:
	return Transform2D(deg_to_rad(5.0 * cos(time * TAU / 2.6) - 5.0), TAIL_ROOT) \
			* Transform2D(0.0, -TAIL_ROOT)


## Everything inside. shift: how far the guest sits from their place.
func draw_inside(canvas: CanvasItem, page: Transform2D, time: float, shift: float) -> void:
	canvas.draw_texture_rect(_front, AREA, false)
	for thing: String in _things:
		if thing not in ON_SILL:
			_draw_thing(canvas, page, thing)
	var breath := 1.006 - 0.006 * cos(time * TAU / 3.8)
	_draw_person(canvas, page, _my_seat, breath, time, 0.5 if has_guest() else 0.0, "")
	var guest_breath := 1.006 - 0.006 * cos((time + 1.7) * TAU / 3.8)
	if not _old_guest.is_empty():
		_draw_person(canvas, page, _old_guest, guest_breath, time + 2.0, -0.5, "guest", _going)
	if has_guest():
		_guest_x = _guest_place + minf(shift, MAX_SHIFT)
		_draw_person(canvas, page, {"textures": _guest, "face": _guest_face, "mood": _guest_mood,
				"ink": _guest_ink, "x": _guest_x}, guest_breath, time + 2.0, -0.5, "guest")
	canvas.draw_set_transform_matrix(page)
	canvas.draw_texture_rect(_near, NEAR, false)
	for thing in ON_SILL:
		_draw_thing(canvas, page, thing, tail_swing(time))
	canvas.draw_set_transform_matrix(page)


## Where the guest's words and feelings go: beside the head, higher for a grown-up.
func bubble_spot() -> Vector2:
	var place := Vector2(_guest_place - GUEST_X, 0)
	match _guest_face:
		"child":
			return place + Vector2(-5, 14)
		"baby":
			return place + Vector2(-6, 26)
	return place


## Where I am, for tapping me.
func my_area() -> Rect2:
	var size := float(_my_seat["size"]) / float((SIZES["grown"] as Array)[0])
	var tall := minf(64.0 * size, float(_my_seat["cut"]))
	return Rect2(_my_x - 27.0, float(_my_seat["cut"]) - tall, 54, tall)


## The layers of a person (see StickerArt.person), from the look they have everywhere else.
static func look_of(person: LifeCharacter) -> Dictionary:
	var look := Portrait.look(person)
	var face := String(look["face"])
	if face == "grown" and person.gender != "female":
		face = "man"
	var coat := String(look["coat"])
	return {
		"face": face,
		"style": look["style"],
		"skin": look["skin"],
		"hair": look["hair"],
		"coat": String(COATS.get(coat, coat)),
		"glasses": "round" if look["glasses"] else "",
		"old": look["glasses"],
		"wear": "",
	}


## The same for me: dressed for my stage (its "me" in sticker_rooms.json), greying, and with what I
## picked at the mirror. In prison I only keep my hair.
static func my_look(person: LifeCharacter, stage_me: Dictionary) -> Dictionary:
	var look := look_of(person)
	look["coat"] = stage_me["coat"]
	look["wear"] = stage_me.get("wear", "")
	look["hair"] = my_hair(person, look["hair"])
	var worn := Outfit.worn(person)
	if not String(worn["cut"]).is_empty():
		look["style"] = worn["cut"]
	look["glasses"] = "round" if person.age > Outfit.GLASSES_AGE else ""
	if Palette.skin == Skins.PRISON:
		return look
	for part: String in ["glasses", "hat", "jewels"]:
		look[part] = worn[part]
	look.merge(top_of(worn["top"], stage_me), true)
	if not String(look["hat"]).is_empty():
		if look["wear"] == "hoodie":
			look["wear"] = "hood"
		if Outfit.piece(look["hat"]).has("closed"):
			look["style"] = Outfit.under_hat(look["style"])
	return look


## My "coat" and "wear" in that top. What my stage wears anyway has my stage's colour.
static func top_of(top: String, stage_me: Dictionary) -> Dictionary:
	var usual := {"coat": stage_me["coat"], "wear": stage_me.get("wear", "")}
	var piece := Outfit.piece(top)
	return usual if piece.is_empty() or top == usual["wear"] \
			else {"coat": piece["coat"], "wear": piece["wear"]}


## My hair at my age, natural or dyed.
static func my_hair(person: LifeCharacter, natural: String) -> String:
	var grey := clampf(inverse_lerp(GREYING.x, GREYING.y, person.age), 0.0, 1.0)
	var dye := String(Outfit.worn(person)["dye"])
	if not dye.is_empty():
		natural = StickerArt.HAIRS[dye]
		grey *= DYE_GREYS
	return StickerArt.mix(natural, StickerArt.GREY_HAIR, grey)


static func my_mood(info: Dictionary) -> String:
	if int(info["health"]) < RoomScene.LOW_STAT:
		return "tired"
	var happy := int(info["happiness"])
	return "happy" if happy >= 65 else ("calm" if happy >= 35 else "sad")


## How big I am at my desk: a child grows through their stage.
static func my_size(player: LifeCharacter, stage_me: Dictionary) -> float:
	var sizes: Array = stage_me["size"]
	var years: Array = RoomScene.GROWTH.get(Skins.for_age(player.age), [0, 1])
	return lerpf(sizes[0], sizes[1],
			clampf(inverse_lerp(years[0], years[1], player.age), 0.0, 1.0))


func _show_me(info: Dictionary, stage_me: Dictionary) -> void:
	var look := my_look(_player, stage_me)
	var mood := my_mood(info)
	if mood == "tired":
		look["wear"] = "blanket"
		look["jewels"] = ""
	var size := my_size(_player, stage_me)
	_my_seat = {"textures": person(look, mood, size), "face": look["face"], "mood": mood,
			"area": area_of(look), "hidden": hides_eyes(look), "ink": StickerArt.ink_on(String(look["skin"])),
			"x": _my_x, "size": size, "cut": stage_me.get("cut", DESK_TOP)}


# Whether something that is just coming off still sticks where this goes.
func _is_taken(thing: String) -> bool:
	var place := StickerSets.area(thing, _stage)
	return _going.keys().any(func(other: String) -> bool:
		return other not in ["guest", thing] and StickerSets.area(other, _stage).intersects(place))


## A person's sticker and its edge, to draw with draw_person. hat: drawing steps on their grid.
static func person(look: Dictionary, mood: String, size: float, hat := []) -> Array[Texture2D]:
	var art := StickerArt.new(EDGE / size)
	art.person(look, mood)
	art.draw(hat)
	return pair(art, area_of(look), RASTER * size)


## Whether nobody can see their eyes blink.
static func hides_eyes(look: Dictionary) -> bool:
	return Outfit.piece(look["glasses"]).has("dark")


## How much of the 100 grid somebody takes: more under a tall hat.
static func area_of(look: Dictionary) -> Rect2:
	var top := float(Outfit.piece(look.get("hat", "")).get("top", 0.0)) - HAT_ROOM
	return PERSON.expand(Vector2(PERSON.position.x, top))


## who: "textures", "face", "mood", "ink" (their eyes) and "x"; "size", where they're "cut" off and
## "area" (see area_of) and whether their eyes are "hidden" if not as usual at my desk.
static func draw_person(canvas: CanvasItem, page: Transform2D, who: Dictionary, breath: float,
		clock: float, glance := 0.0) -> void:
	var spot := _spot_of(who, breath)
	var textures: Array[Texture2D] = who["textures"]
	draw_sticker(canvas, page * spot, textures, who.get("area", PERSON) as Rect2, SHADOW_FALL / spot.get_scale().x)
	if who["mood"] != "tired" and not who.get("hidden", false):
		_draw_eyes(canvas, page, who, spot, clock, glance, null)


# From a person's grid to the picture's.
static func _spot_of(who: Dictionary, breath: float) -> Transform2D:
	var usual: Array = SIZES[who["face"]]
	var size := float(who.get("size", usual[0]))
	return Transform2D(0.0, Vector2(size, size * breath), 0.0, Vector2(float(who["x"]) - 50.0 * size,
			float(who.get("cut", DESK_TOP)) - float(usual[1]) * size * breath))


# The same, for someone who may be coming or going. moves: where their name (thing) stands then.
func _draw_person(canvas: CanvasItem, page: Transform2D, who: Dictionary, breath: float,
		clock: float, glance: float, thing: String, moves := _coming) -> void:
	if not moves.has(thing):
		draw_person(canvas, page, who, breath, clock, glance)
		return
	if float(moves[thing]) < 0.0 and is_same(moves, _coming):
		return
	var spot := _spot_of(who, breath)
	var textures: Array[Texture2D] = who["textures"]
	var peel := _peel(thing, PERSON.size * spot.get_scale().x, moves)
	peel.bottom = float(who.get("cut", DESK_TOP)) + 2.0
	peel.add(textures, PERSON, spot)
	canvas.draw_set_transform_matrix(page)
	peel.draw_front(canvas, SHADOW, SHADOW_FALL)
	if who["mood"] != "tired":
		_draw_eyes(canvas, page, who, spot, clock, glance, peel)
	canvas.draw_set_transform_matrix(page)
	peel.draw_back(canvas)


static func _draw_eyes(canvas: CanvasItem, page: Transform2D, who: Dictionary, spot: Transform2D,
		clock: float, glance: float, peel: StickerPeel) -> void:
	var small := String(who["face"]) in ["child", "baby"]
	var beat := fmod(clock / 4.6, 1.0)
	var lid := 1.0 if beat < 0.94 else maxf(absf(beat - 0.97) / 0.03, 0.1)
	var eye := StickerArt.EYE_SIZE * spot.get_scale().x
	for place in StickerArt.EYES:
		var middle := spot * (place + Vector2(glance, 0.4 if small else 0.0))
		if peel != null:
			if not peel.faces_me(middle):
				continue
			middle = peel.place(middle)
		canvas.draw_set_transform_matrix(page * Transform2D(0.0, Vector2(1.0, eye.y / eye.x * lid),
				0.0, middle))
		canvas.draw_circle(Vector2.ZERO, eye.x, Color(String(who["ink"])), true, -1.0, true)


# tail: how the cat's tail is turned.
func _draw_thing(canvas: CanvasItem, page: Transform2D, thing: String,
		tail := Transform2D.IDENTITY) -> void:
	if not _things.has(thing):
		return
	var area := StickerSets.area(thing, _stage)
	var textures: Array[Texture2D] = _things[thing]
	var moves := _going if _going.has(thing) else _coming
	if not moves.has(thing):
		if thing == "cat":
			draw_sticker(canvas, page * tail, _tail, TAIL_AREA, SHADOW_FALL)
		draw_sticker(canvas, page, textures, area, SHADOW_FALL)
		return
	if float(moves[thing]) < 0.0 and is_same(moves, _coming):
		return
	var peel := _peel(thing, area.size, moves)
	peel.add(textures, area, Transform2D.IDENTITY)
	if thing == "cat":
		peel.add(_tail, TAIL_AREA, tail)
	canvas.draw_set_transform_matrix(page * _press(thing, area.get_center()))
	peel.draw_front(canvas, SHADOW, SHADOW_FALL)
	peel.draw_back(canvas)
	canvas.draw_set_transform_matrix(page)
	if is_same(moves, _coming):
		_draw_marks(canvas, thing, area)


# The shadow is the white shape again, dark, a little lower.
static func draw_sticker(canvas: CanvasItem, at: Transform2D, textures: Array[Texture2D],
		area: Rect2, shadow: float) -> void:
	canvas.draw_set_transform_matrix(at)
	canvas.draw_texture_rect(textures[1], Rect2(area.position + Vector2(0, shadow), area.size), false,
			SHADOW)
	canvas.draw_texture_rect(textures[0], area, false)


# Four short lines fly out once the sticker is pressed.
func _draw_marks(canvas: CanvasItem, thing: String, area: Rect2) -> void:
	var pressed := STICK_SECONDS * PRESS_FROM
	var since := (float(_coming[thing]) - pressed) / (STICK_SECONDS - pressed + MARKS_SECONDS)
	if since <= 0.0 or since >= 1.0:
		return
	var reach := Vector2(area.size.x * 0.5, area.size.y * 0.5) + Vector2.ONE * (1.0 + 4.0 * since)
	for angle: float in [-2.6, -1.9, -1.24, -0.54]:
		var way := Vector2(cos(angle), sin(angle))
		var from := area.get_center() + way * reach
		canvas.draw_line(from, from + way * 5.0, Color(Color(MARKS), 1.0 - since), 1.5, true)


# How far along a sticker is, 0 to 1.
func _share(thing: String, moves: Dictionary) -> float:
	return clampf(float(moves[thing]) / (STICK_SECONDS if is_same(moves, _coming) else PEEL_SECONDS), 0.0, 1.0)


func _peel(thing: String, size: Vector2, moves: Dictionary) -> StickerPeel:
	var share := _share(thing, moves)
	var stuck := 1.0 - smoothstep(0.0, 1.0, share)
	if is_same(moves, _coming):
		stuck = pow(minf(share / PRESS_FROM, 1.0), 1.4)
	var way := WAY
	var span := THING_SPAN
	if thing == "guest":
		span = GUEST_SPAN
		if is_same(moves, _going):
			way = -WAY
			span = Vector2.ONE - Vector2(span.y, span.x)
	return bend(stuck, size, way, span)


## The bend of a sticker on its way on or off. It never leaves its place: it unrolls from its
## first corner, its loose part opens out and at last lies flat. Coming off, it rolls up.
static func bend(stuck: float, size: Vector2, way := WAY, span := THING_SPAN) -> StickerPeel:
	var angle := lerpf(StickerPeel.ROLLED, 2.65, smoothstep(0.1, 0.55, stuck)) - 1.7 * pow(stuck, 4.0)
	return StickerPeel.new(way, lerpf(span.x, span.y, stuck), angle,
			size.length() * 0.11 * smoothstep(0.0, 0.3, stuck))


# It gives a little as it is pressed.
func _press(thing: String, middle: Vector2) -> Transform2D:
	if not _coming.has(thing):
		return Transform2D.IDENTITY
	var pressed := clampf(inverse_lerp(PRESS_FROM, 1.0, _share(thing, _coming)), 0.0, 1.0)
	return Transform2D(0.0, Vector2.ONE * (1.0 - 0.04 * sin(PI * pressed)), 0.0, middle) \
			* Transform2D(0.0, -middle)


static func texture(svg: String, area := AREA) -> Texture2D:
	return RoomScene.texture_of(svg, area, RASTER, true)


# The clear parts are white too, or the edge would darken when it is drawn smaller.
static func pair(art: StickerArt, area: Rect2, raster := RASTER) -> Array[Texture2D]:
	var clear := '<rect x="%.1f" y="%.1f" width="%.1f" height="%.1f" fill="#FFFFFF" fill-opacity="0.005"/>' % [
			area.position.x, area.position.y, area.size.x, area.size.y]
	return [RoomScene.texture_of(clear + art.svg(), area, raster, true),
			RoomScene.texture_of(clear + art.edge_svg(), area, raster, true)]


## The wall and floor. inside: more of the background, also within the round corners.
static func walls_svg(wall: Array, inside := "") -> String:
	return '<clipPath id="r"><rect width="350" height="132" rx="14"/></clipPath><g clip-path="url(#r)"><rect width="350" height="132" fill="%s"/><rect y="111" width="350" height="21" fill="%s"/>%s</g>' % [
			wall[0], wall[1], inside]


## The window with its sky; the clouds and the weather come before the houses.
static func window_svg(sky: Array, wall: Array) -> String:
	return ('<rect x="217" y="6" width="122" height="90" rx="3" fill="%s"/><path d="M223 12H333V92H223z" fill="%s"/>' % [wall[2], sky[0]]
			+ '<path d="M223 40C250 35 280 45 333 38V92H223z" fill="%s"/><path d="M223 62C250 57 280 67 333 60V92H223z" fill="%s"/>' % [sky[1], sky[2]]
			+ '<circle cx="304" cy="60" r="11" fill="%s"/>' % sky[3])


static func _cloud_svg(sky: Array) -> String:
	return '<path d="M307 40C304 40 303 36 306 35 306 30 313 29 315 33 319 31 323 34 322 37 325 38 324 40 321 40z" fill="%s"/>' % sky[4]


## The houses outside and the window's bars.
static func houses_svg(sky: Array, wall: Array) -> String:
	var svg := '<path d="M223 92V80H232V76H243V92zM284 92V80H296V72H309V92zM320 92V78H333V92z" fill="%s"/><path d="M247 92V74H259V64H262V56L266.500 50 271 56V64H274V92z" fill="%s"/>' % [sky[5], sky[6]]
	svg += '<path d="M276 12H280.500V92H276z" fill="%s"/><rect x="212" y="92" width="132" height="7.500" rx="2.500" fill="%s"/>' % [wall[2], wall[2]]
	return svg


static func drawing(steps: Array) -> String:
	var art := StickerArt.new()
	art.draw(steps)
	return art.svg()


func _draw_mine(thing: String, info: Dictionary) -> StickerArt:
	var art := StickerArt.new(EDGE if thing in ["cat", "robot", "birdhouse", "teddy", "blocks",
			"backpack"] else SMALL_EDGE)
	match thing:
		"wedding":
			_draw_wedding(art, info)
		"memory":
			art.shape(StickerArt.box(20, 14, 26, 30, 1.5), "#FFFFFF")
			art.shape(StickerArt.box(21, 15, 24, 28, 1), "#D5E1EC", true)
			var face := StickerArt.new()
			face.open("translate(13 17.500) scale(.4)")
			face.person(look_of(info["memory"] as LifeCharacter), "happy", true)
			face.close()
			art.picture("M21 15H45V43H21z", face.svg())
		_:
			art.draw(StickerSets.thing_data(thing)["drawing"] as Array)
	return art


# In the cell: one mark on the wall for every year, and a mouse after the first.
static func _years_svg(cell: Dictionary, served: int) -> String:
	var marks := ""
	for year in mini(served, MOST_MARKS):
		@warning_ignore("integer_division")
		var five := year / 5
		@warning_ignore("integer_division")
		var corner := Vector2i(24 + five % 4 * 22, 14 + five / 4 * 16)
		if year % 5 == 4:
			marks += "M%d %dl18 -7" % [corner.x - 3, corner.y + 9]
		else:
			marks += "M%d %dv11" % [corner.x + year % 5 * 4, corner.y]
	var art := StickerArt.new()
	if not marks.is_empty():
		art.line(marks, "#7C8696", 1.5)
	if served > 0:
		art.draw(cell["mouse"] as Array)
	return art.svg()


# The two of us, as we looked when we were young.
func _draw_wedding(art: StickerArt, info: Dictionary) -> void:
	var spot := StickerSets.wedding_spot(_stage)
	art.open("translate(%.2f %.2f) scale(%.2f)" % [spot.x, spot.y, spot.z])
	art.shape(StickerArt.box(56, 24, 40, 32, 1.5), "#FFFFFF")
	art.shape(StickerArt.box(57, 25, 38, 30, 1), "#D5E1EC", true)
	var pair := StickerArt.new()
	var spouse := info.get("spouse") as LifeCharacter
	if spouse != null:
		pair.open("translate(66 25.500) scale(.3)")
		pair.person(look_of(_young(spouse)), "happy", true)
		pair.close()
	pair.open("translate(54 25.500) scale(.3)")
	pair.person(my_look(_young(_player), StickerSets.stage_data("adult")["me"] as Dictionary),
			"happy", true)
	pair.close()
	art.picture("M57 25H95V55H57z", pair.svg())
	art.close()


static func _young(person: LifeCharacter) -> LifeCharacter:
	var young := LifeCharacter.from_dict(person.to_dict())
	young.age = mini(person.age, WEDDING_AGE)
	young.outfit = {}
	return young
