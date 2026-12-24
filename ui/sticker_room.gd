class_name StickerRoom
extends RefCounted
## The grown-up Life room in the sticker style: a quiet flat room, with a white edge only on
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
## Where the desk hides the bottom of the people behind it.
const DESK_TOP := 95.5
const MY_X := 137.0
const GUEST_X := 224.0
## Head and shoulders on the 100 grid, with room for the edge.
const PERSON := Rect2(6, -4, 88, 116)
## Per face: size in the room, and the height on the 100 grid that touches the desk.
const SIZES := {"grown": [0.66, 106.0], "man": [0.66, 106.0], "child": [0.58, 95.0],
		"baby": [0.5, 87.0]}
## White edge of a sticker, both sides together, in grid units of the room.
const EDGE := 2.8
const SMALL_EDGE := 2.6
## The window per season (see RoomScene.SKIES) and at night in dark mode: three bands of sky,
## sun or moon, cloud, far and near houses.
const SKIES := [
	["#C9DEEA", "#DDE6EC", "#EFE8E4", "#FBF0D3", "#FBFCFD", "#BCCBD8", "#A3B6C8"],
	["#BFDCEC", "#D2E6F0", "#E6EFF1", "#FBE9B4", "#FBFCFD", "#B4C8D8", "#9AB2C8"],
	["#D3CFE2", "#EBCDC6", "#F4DCBF", "#FBEBC8", "#F1EEF2", "#C9BFD0", "#B0A8C6"],
	["#566089", "#6B729B", "#8480A6", "#F3EACB", "#6E769F", "#4A5279", "#3D456B"],
]
const NIGHT := ["#2B3352", "#373F63", "#474A70", "#E6DDBE", "#4A5278", "#232A45", "#1B2138"]
const WALLS := {false: ["#E4EAF0", "#CFD8E1", "#C2CCD8"], true: ["#262D38", "#1E242E", "#465164"]}
## The game's hair and coat colours, softer.
const HAIRS := {"#3B2A22": "#4F3A33", "#6B4226": "#7A4E3A", "#4A3A2E": "#5E4A3E",
		"#C98B4A": "#CC7743", "#2A1E18": "#363A52", "#5A3A2A": "#6B4636", "#C08A3E": "#D9B871",
		Portrait.GREY_HAIR: StickerArt.GREY_HAIR}
const COATS := {"#7E5AA8": "#9480BE", "#3F8FA8": "#5F9CB0", "#8A6A3E": "#A98D62",
		"#C9506A": "#CB7059", "#4E9A5F": "#74AE93", "#3F68C8": "#5C86BC", "#D88A22": "#D9A84C"}
const MY_COAT := "#5C86BC"
## What can be stuck on: RoomScene.show_room's info keys.
const THINGS: Array[String] = ["degree", "wedding", "car", "cat"]
const THING_AREAS := {
	"degree": Rect2(178, 27, 32, 28),
	"wedding": Rect2(51, 19, 50, 43),
	"car": Rect2(303, 74, 34, 23),
	"cat": Rect2(280, 62, 34, 36),
}
const TAIL_AREA := Rect2(300, 78, 16, 18)
const TAIL_ROOT := Vector2(303.2, 91.0)

var _player: LifeCharacter
var _back: Texture2D  # wall, floor and sky
var _cloud: Texture2D
var _front: Texture2D  # houses, window bars, lamp and plant
var _near: Texture2D  # the desk and what stands on it
var _me: Array[Texture2D] = []  # sticker, edge
var _guest: Array[Texture2D] = []
var _guest_face := "grown"
var _guest_mood := "calm"
var _my_mood := "calm"
var _things: Dictionary = {}  # thing -> [sticker, edge]
var _tail: Array[Texture2D] = []
var _coming: Dictionary = {}  # thing or "guest" -> seconds since it began to be stuck on
var _going: Dictionary = {}  # the same, being peeled off
var _guest_x := GUEST_X
var _old_guest: Dictionary = {}  # the guest being peeled off: "textures", "face", "mood", "x"


## info: see RoomScene.show_room. Whatever this life has that it didn't have the last time gets
## stuck on, and what it lost comes off; the first picture of a life shows everything in place.
func show_life(info: Dictionary, dark: bool) -> void:
	var player := info["player"] as LifeCharacter
	var known := player == _player
	_player = player
	if not known:
		_coming.clear()
		_going.clear()
		_old_guest = {}
	var sky: Array = NIGHT if dark else SKIES[int(info["season"]) % SKIES.size()]
	_back = _texture(_back_svg(sky, WALLS[dark] as Array))
	_cloud = _texture(_cloud_svg(sky), Rect2(290, 28, 44, 18))
	_front = _texture(_front_svg(sky, WALLS[dark] as Array))
	_near = _texture(_desk_svg(), Rect2(90, 72, 168, 52))
	_show_me(info)
	for thing in THINGS:
		if not info[thing]:
			if _things.has(thing) and known and not Settings.reduce_motion:
				if not _going.has(thing):
					_going[thing] = -WAIT
			else:
				_things.erase(thing)
			_coming.erase(thing)
			continue
		if known and (not _things.has(thing) or _going.has(thing)) and not Settings.reduce_motion:
			_coming[thing] = -WAIT
		_going.erase(thing)
		var art := StickerArt.new(EDGE if thing == "cat" else SMALL_EDGE)
		match thing:
			"degree":
				_draw_degree(art)
			"wedding":
				_draw_wedding(art, info)
			"car":
				_draw_car(art)
			"cat":
				_draw_cat(art)
		_things[thing] = _pair(art, THING_AREAS[thing] as Rect2)
	if _things.has("cat"):
		var tail := StickerArt.new(EDGE)
		tail.open("translate(282 66) scale(.62)")
		tail.line("M34 41C42 41 44 34 40 28.500", "#626D88", 4.4, false)
		tail.close()
		_tail = _pair(tail, TAIL_AREA)


## Whoever the event is about sits down beside me. arrived: they weren't here yet.
func seat_guest(person: LifeCharacter, mood: String, arrived: bool) -> void:
	if arrived:
		clear_guest()
	var look := look_of(person)
	_guest_face = look["face"]
	_guest_mood = mood
	_guest = _person(look, mood)
	if arrived and not Settings.reduce_motion:
		_coming["guest"] = 0.0 if _old_guest.is_empty() else -PEEL_SECONDS


func has_guest() -> bool:
	return not _guest.is_empty()


func clear_guest() -> void:
	if has_guest() and not Settings.reduce_motion and float(_coming.get("guest", 0.0)) >= 0.0:
		_old_guest = {"textures": _guest, "face": _guest_face, "mood": _guest_mood, "x": _guest_x}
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
	var drift := 5.0 * sin(time * TAU / 28.0)
	canvas.draw_texture_rect(_cloud, Rect2(290.0 + drift, 28, 44, 18), false)


## Everything inside. shift: how far the guest sits from their place.
func draw_inside(canvas: CanvasItem, page: Transform2D, time: float, shift: float) -> void:
	canvas.draw_texture_rect(_front, AREA, false)
	for thing: String in ["degree", "wedding"]:
		_draw_thing(canvas, page, thing)
	var breath := 1.006 - 0.006 * cos(time * TAU / 3.8)
	_draw_person(canvas, page, {"textures": _me, "face": "grown", "mood": _my_mood, "x": MY_X},
			breath, time, 0.5 if has_guest() else 0.0, "")
	var guest_breath := 1.006 - 0.006 * cos((time + 1.7) * TAU / 3.8)
	if not _old_guest.is_empty():
		_draw_person(canvas, page, _old_guest, guest_breath, time + 2.0, -0.5, "guest", _going)
	if has_guest():
		_guest_x = GUEST_X + shift
		_draw_person(canvas, page, {"textures": _guest, "face": _guest_face, "mood": _guest_mood,
				"x": _guest_x}, guest_breath, time + 2.0, -0.5, "guest")
	canvas.draw_set_transform_matrix(page)
	canvas.draw_texture_rect(_near, Rect2(90, 72, 168, 52), false)
	_draw_thing(canvas, page, "car")
	var swing := deg_to_rad(5.0 * cos(time * TAU / 2.6) - 5.0)
	_draw_thing(canvas, page, "cat", Transform2D(swing, TAIL_ROOT) * Transform2D(0.0, -TAIL_ROOT))
	canvas.draw_set_transform_matrix(page)


## Where the guest's words and feelings go: beside the head, higher for a grown-up.
func bubble_spot() -> Vector2:
	match _guest_face:
		"child":
			return Vector2(-5, 14)
		"baby":
			return Vector2(-6, 26)
	return Vector2.ZERO


## The layers of a person (see StickerArt.person), from the look they have everywhere else.
static func look_of(person: LifeCharacter, me := false) -> Dictionary:
	var look := Portrait.look(person)
	var face := String(look["face"])
	if face == "grown" and person.gender != "female":
		face = "man"
	var hair := String(look["hair"])
	var coat := String(look["coat"])
	return {
		"face": face,
		"style": "bob" if me and look["style"] in ["long", "bun"] else String(look["style"]),
		"hair": String(HAIRS.get(hair, hair)),
		"coat": MY_COAT if me else String(COATS.get(coat, coat)),
		"glasses": look["glasses"],
		"wear": "shirt" if me else "",
	}


func _show_me(info: Dictionary) -> void:
	var look := look_of(_player, true)
	var happy := int(info["happiness"])
	_my_mood = "happy" if happy >= 65 else ("calm" if happy >= 35 else "sad")
	if int(info["health"]) < RoomScene.LOW_STAT:
		_my_mood = "tired"
		look["wear"] = "blanket"
	_me = _person(look, _my_mood)


static func _person(look: Dictionary, mood: String) -> Array[Texture2D]:
	var size := float((SIZES[look["face"]] as Array)[0])
	var art := StickerArt.new(EDGE / size)
	art.person(look, mood)
	return _pair(art, PERSON, RASTER * size)


# who: "textures", "face", "mood" and "x". moves: where their name stands if they're not
# simply there.
func _draw_person(canvas: CanvasItem, page: Transform2D, who: Dictionary, breath: float,
		clock: float, glance: float, thing: String, moves := _coming) -> void:
	var face := String(who["face"])
	var size := float((SIZES[face] as Array)[0])
	var foot := float((SIZES[face] as Array)[1])
	var spot := Transform2D(0.0, Vector2(size, size * breath), 0.0,
			Vector2(float(who["x"]) - 50.0 * size, DESK_TOP - foot * size * breath))
	var textures: Array[Texture2D] = who["textures"]
	var peel: StickerPeel = null
	if moves.has(thing):
		if float(moves[thing]) < 0.0 and is_same(moves, _coming):
			return
		peel = _peel(thing, PERSON.size * size, moves)
		peel.bottom = DESK_TOP + 2.0
		peel.add(textures, PERSON, spot)
		canvas.draw_set_transform_matrix(page)
		peel.draw_front(canvas, SHADOW, SHADOW_FALL)
	else:
		_draw_sticker(canvas, page * spot, textures, PERSON, SHADOW_FALL / size)
	if who["mood"] != "tired":
		_draw_eyes(canvas, page, who, spot, clock, glance, peel)
	if peel != null:
		canvas.draw_set_transform_matrix(page)
		peel.draw_back(canvas)


func _draw_eyes(canvas: CanvasItem, page: Transform2D, who: Dictionary, spot: Transform2D,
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
		canvas.draw_circle(Vector2.ZERO, eye.x, Color(StickerArt.INK), true, -1.0, true)


# tail: how the cat's tail is turned.
func _draw_thing(canvas: CanvasItem, page: Transform2D, thing: String,
		tail := Transform2D.IDENTITY) -> void:
	if not _things.has(thing):
		return
	var area: Rect2 = THING_AREAS[thing]
	var textures: Array[Texture2D] = _things[thing]
	var moves := _going if _going.has(thing) else _coming
	if not moves.has(thing):
		if thing == "cat":
			_draw_sticker(canvas, page * tail, _tail, TAIL_AREA, SHADOW_FALL)
		_draw_sticker(canvas, page, textures, area, SHADOW_FALL)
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
static func _draw_sticker(canvas: CanvasItem, at: Transform2D, textures: Array[Texture2D],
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
		canvas.draw_line(from, from + way * 5.0, Color(Color(MY_COAT), 1.0 - since), 1.5, true)


# How far along a sticker is, 0 to 1.
func _share(thing: String, moves: Dictionary) -> float:
	return clampf(float(moves[thing]) / (STICK_SECONDS if is_same(moves, _coming) else PEEL_SECONDS), 0.0, 1.0)


# The bend of a sticker on its way on or off. It never leaves its place: it unrolls from its
# first corner, its loose part opens out and at last lies flat. Coming off, it rolls up.
func _peel(thing: String, size: Vector2, moves: Dictionary) -> StickerPeel:
	var share := _share(thing, moves)
	var stuck := 1.0 - smoothstep(0.0, 1.0, share)
	if is_same(moves, _coming):
		stuck = pow(minf(share / PRESS_FROM, 1.0), 1.4)
	var angle := lerpf(StickerPeel.ROLLED, 2.65, smoothstep(0.1, 0.55, stuck)) - 1.7 * pow(stuck, 4.0)
	var way := WAY
	var span := THING_SPAN
	if thing == "guest":
		span = GUEST_SPAN
		if is_same(moves, _going):
			way = -WAY
			span = Vector2.ONE - Vector2(span.y, span.x)
	return StickerPeel.new(way, lerpf(span.x, span.y, stuck), angle,
			size.length() * 0.11 * smoothstep(0.0, 0.3, stuck))


# It gives a little as it is pressed.
func _press(thing: String, middle: Vector2) -> Transform2D:
	if not _coming.has(thing):
		return Transform2D.IDENTITY
	var pressed := clampf(inverse_lerp(PRESS_FROM, 1.0, _share(thing, _coming)), 0.0, 1.0)
	return Transform2D(0.0, Vector2.ONE * (1.0 - 0.04 * sin(PI * pressed)), 0.0, middle) \
			* Transform2D(0.0, -middle)


static func _texture(svg: String, area := AREA) -> Texture2D:
	return RoomScene.texture_of(svg, area, RASTER, true)


# The clear parts are white too, or the edge would darken when it is drawn smaller.
static func _pair(art: StickerArt, area: Rect2, raster := RASTER) -> Array[Texture2D]:
	var clear := '<rect x="%.1f" y="%.1f" width="%.1f" height="%.1f" fill="#FFFFFF" fill-opacity="0.005"/>' % [
			area.position.x, area.position.y, area.size.x, area.size.y]
	return [RoomScene.texture_of(clear + art.svg(), area, raster, true),
			RoomScene.texture_of(clear + art.edge_svg(), area, raster, true)]


static func _back_svg(sky: Array, wall: Array) -> String:
	var svg := '<clipPath id="r"><rect width="350" height="132" rx="14"/></clipPath><g clip-path="url(#r)"><rect width="350" height="132" fill="%s"/><rect y="111" width="350" height="21" fill="%s"/></g>' % [wall[0], wall[1]]
	return svg + ('<rect x="217" y="6" width="122" height="90" rx="3" fill="%s"/><path d="M223 12H333V92H223z" fill="%s"/>' % [wall[2], sky[0]]
			+ '<path d="M223 40C250 35 280 45 333 38V92H223z" fill="%s"/><path d="M223 62C250 57 280 67 333 60V92H223z" fill="%s"/>' % [sky[1], sky[2]]
			+ '<circle cx="304" cy="60" r="11" fill="%s"/>' % sky[3])


static func _cloud_svg(sky: Array) -> String:
	return '<path d="M307 40C304 40 303 36 306 35 306 30 313 29 315 33 319 31 323 34 322 37 325 38 324 40 321 40z" fill="%s"/>' % sky[4]


static func _front_svg(sky: Array, wall: Array) -> String:
	var svg := '<path d="M223 92V80H232V76H243V92zM284 92V80H296V72H309V92zM320 92V78H333V92z" fill="%s"/><path d="M247 92V74H259V64H262V56L266.500 50 271 56V64H274V92z" fill="%s"/>' % [sky[5], sky[6]]
	svg += '<path d="M276 12H280.500V92H276z" fill="%s"/><rect x="212" y="92" width="132" height="7.500" rx="2.500" fill="%s"/>' % [wall[2], wall[2]]
	var art := StickerArt.new()
	art.line("M166 0V13", "#8492A8", 1.3)
	art.shape("M160.500 27C160.500 30.500 163 32.500 166 32.500S171.500 30.500 171.500 27z", "#FFF4D2")
	art.part("M151 27C151 19 157 13 166 13S181 19 181 27z", "#8FA3BE", 151, 181)
	for leaf: String in ["M44 92C41 78 33 74 27 74 27 83 32 90 44 92z",
			"M46 90C44 75 47 66 53 61 58 69 56 81 46 90z", "M48 93C50 84 57 79 65 79 64 87 58 92 48 93z"]:
		art.shape(leaf, "#A3BDAE")
	art.part("M34 92H60L57 115C56.900 116.200 56 117 55 117H39C38 117 37.100 116.200 37 115z",
			"#C9A493", 34, 60)
	art.part(StickerArt.box(32, 88.5, 30, 6, 1.5), "#C9A493", 32, 62)
	return svg + art.svg()


static func _desk_svg() -> String:
	var art := StickerArt.new()
	art.part(StickerArt.box(98, 102, 24, 20, 1.5), "#AE947C", 98, 122)
	art.line("M99.200 112H120.800M108.500 107H111.500M108.500 117H111.500", "#8A725C", 1.2)
	art.part(StickerArt.box(242, 102, 6, 20, 1), "#AE947C", 242, 248)
	art.part(StickerArt.box(150, 77, 37, 20, 2.5), "#AAB5C6", 150, 187)
	art.shape(StickerArt.disc(168.5, 87, 2.2), "#E4EAF0")
	art.part("M103 86H112V95.500H103z", "#C9B27E", 103, 112)
	art.line("M112 88H114A2.500 2.500 0 0 1 114 93H112", "#C9B27E", 1.5)
	art.shape(StickerArt.box(92, 95.5, 164, 7, 2), "#C4AA90")
	return art.svg()


static func _draw_degree(art: StickerArt) -> void:
	art.shape(StickerArt.box(183, 32, 22, 17, 1.5), "#FFFDF6")
	art.line("M187.500 37.500H197M187.500 42H192", "#9A95A0", 1.1)
	art.shape(StickerArt.disc(199, 43, 2), "#D9A84C", true)


# The two of us, as we look today.
func _draw_wedding(art: StickerArt, info: Dictionary) -> void:
	art.shape(StickerArt.box(56, 24, 40, 32, 1.5), "#FFFFFF")
	art.shape(StickerArt.box(57, 25, 38, 30, 1), "#D5E1EC", true)
	var pair := StickerArt.new()
	var spouse := info.get("spouse") as LifeCharacter
	if spouse != null:
		pair.open("translate(66 25.500) scale(.3)")
		pair.person(look_of(spouse), "happy", true)
		pair.close()
	pair.open("translate(54 25.500) scale(.3)")
	pair.person(look_of(_player, true), "happy", true)
	pair.close()
	art.picture("M57 25H95V55H57z", pair.svg())


func _draw_car(art: StickerArt) -> void:
	art.part("M308 92V87C308 85 309 84 311 84L314 79H324L328 84C331 84 332 85 332 87V92z",
			"#C4606A", 308, 332)
	art.shape("M314 84L316 80.800H322.500L325 84z", "#E3EDF3", true)
	for x: float in [314.0, 327.0]:
		art.shape(StickerArt.disc(x, 91.5, 2.7), StickerArt.INK)
		art.shape(StickerArt.disc(x, 91.5, 1), "#FFFFFF", true)


static func _draw_cat(art: StickerArt) -> void:
	var fur := "#7D88A2"
	var dark := "#626D88"
	art.open("translate(282 66) scale(.62)")
	art.part("M14 44.500C12 32 17 25 24 25S36 32 34 44.500z", fur, 12, 36)
	art.part("M11 17C11 11 12 6 13 3.500L19 8.300C22 7.400 26 7.400 29 8.300L35 3.500C36 6 37 11 37 17 37 24 31 28 24 28S11 24 11 17z",
			fur, 11, 37)
	art.shape("M20.300 44.500C19.300 37 21 32 24 32S28.700 37 27.700 44.500z", "#EEF0F4", true)
	art.shape("M14.300 7.300L18 10.200 14.300 13zM33.700 7.300L30 10.200 33.700 13z", "#E3A3A3", true)
	art.line("M24 9V12.500M20.700 9.500L21.200 12M27.300 9.500L26.800 12", dark, 1.5)
	for x: float in [18.3, 29.7]:
		art.shape(StickerArt.disc(x, 17.8, 2.5), "#F0C65A", true)
		art.line("M%.1f 16.700V18.900" % x, "#232A3F", 1.7)
	art.shape("M22.900 21.300H25.100L24 22.600z", "#C9757A", true)
	art.line("M24 22.600C23.600 24.200 21.900 24.300 21.200 23.400M24 22.600C24.400 24.200 26.100 24.300 26.800 23.400",
			"#232A3F", 0.9)
	art.line("M19 44V41.800M29 44V41.800", dark, 1.2)
	art.close()
