class_name StickerPage
extends RefCounted
## A picture in the sticker style where everything is simply in place: my room on the People,
## Assets and Activities tabs, my class and the places I work at. Only the furniture is drawn
## there; who sits where, and what I have, comes from data/sticker_pages.json.

const PATH := "res://data/sticker_pages.json"
const PHOTO := Vector2(30, 34)
const PHOTO_EDGE := 2.6
const BUBBLE := Rect2(-1, -1, 30, 22)
const PUPIL_AGE := 9
const STRANGER_AGE := 40

static var _data: Dictionary = {}

var _page: Dictionary = {}
var _back: Texture2D  # wall, floor and sky
var _cloud: Texture2D  # null without my big window
var _front: Texture2D  # window bars and what stands behind the people
var _near: Texture2D  # what stands in front of them
var _stuck: Array[Dictionary] = []  # "textures", "area"
var _last: Array[Dictionary] = []  # the same, in front of everything
var _seats: Array[Dictionary] = []  # see StickerRoom.draw_person; also "bubble", "say"
var _tail: Array[Texture2D] = []


## page: a name in the data's "pages". info: see RoomScene.show_room. people: who sits in the
## numbered seats, as [{"person": LifeCharacter or null, "tone", "bubble"}] (see Crew.rows).
func show_page(page: String, info: Dictionary, people: Array, dark: bool) -> void:
	_page = (_all()["pages"] as Dictionary)[page]
	var player := info["player"] as LifeCharacter
	var stage_walls: Dictionary = StickerSets.stage_data(Skins.for_age(player.age))["walls"]
	var walls: Array = (_page.get("walls", stage_walls) as Dictionary)["dark" if dark else "light"]
	var sky := StickerRoom.sky_of(int(info["season"]), dark)
	var behind := StickerRoom.drawing(StickerSets.steps(_page, "behind", dark))
	_cloud = null
	if _page.get("window") is String:
		_back = StickerRoom.texture(StickerRoom.walls_svg(walls) + StickerRoom.window_svg(sky, walls))
		_cloud = StickerRoom.cloud(sky)
		_front = StickerRoom.texture(StickerRoom.houses_svg(sky, walls) + behind)
	else:
		_back = StickerRoom.texture(StickerRoom.walls_svg(walls, _small_window(sky, walls) + _beam(dark) + behind))
		_front = null
	_near = null
	if _page.has("in_front"):
		_near = StickerRoom.texture(StickerRoom.drawing(StickerSets.steps(_page, "in_front", dark)))
	_stuck = _stickers("stuck", info)
	_last = _stickers("last", info)
	_hang_photos(info)
	if has_cat(info):
		var cat := StickerSets.thing_data("cat")
		_add_sticker(_stuck, cat["drawing"] as Array, StickerRoom.EDGE, cat["area"] as Array)
		_stuck[-1]["cat"] = true
		_tail = StickerRoom.cat_tail()
	_seats.clear()
	for seat: Dictionary in _page["seats"]:
		_seat(seat, info, people)


func draw_outside(canvas: CanvasItem, time: float) -> void:
	canvas.draw_texture_rect(_back, StickerRoom.AREA, false)
	if _cloud != null:
		StickerRoom.draw_cloud(canvas, _cloud, time)


## Everything inside. page: from the picture's grid to the canvas.
func draw_inside(canvas: CanvasItem, page: Transform2D, time: float) -> void:
	if _front != null:
		canvas.draw_texture_rect(_front, StickerRoom.AREA, false)
	for thing in _stuck:
		_draw_stuck(canvas, page, thing, time)
	for i in _seats.size():
		var clock := time + 1.3 * i
		StickerRoom.draw_person(canvas, page, _seats[i], 1.006 - 0.006 * cos(clock * TAU / 3.8), clock)
	canvas.draw_set_transform_matrix(page)
	if _near != null:
		canvas.draw_texture_rect(_near, StickerRoom.AREA, false)
	for seat in _seats:
		if seat.has("bubble"):
			canvas.draw_texture_rect(seat["bubble"] as Texture2D,
					Rect2((seat["say"] as Vector2) + BUBBLE.position, BUBBLE.size), false)
	for thing in _last:
		_draw_stuck(canvas, page, thing, time)
	canvas.draw_set_transform_matrix(page)


func has_lamp() -> bool:
	return _page.get("lamp", false)


## Where the cat sits, moved from its place in the Life room.
func cat_shift() -> Vector2:
	var shift: Array = _page.get("cat", [0, 0])
	return Vector2(shift[0], shift[1])


## Where I am, for tapping me.
func my_area() -> Rect2:
	for seat in _seats:
		if seat["me"]:
			var size := float(seat["size"])
			var bottom := minf(float(seat["cut"]), RoomScene.HEIGHT)
			var top := float(seat["cut"]) - 97.0 * size
			return Rect2(float(seat["x"]) - 41.0 * size, top, 82.0 * size, bottom - top)
	return Rect2()


## Whether my cat is in this picture.
func has_cat(info: Dictionary) -> bool:
	return _page.has("cat") and bool(info["cat"])


func _seat(seat: Dictionary, info: Dictionary, people: Array) -> void:
	var player := info["player"] as LifeCharacter
	var spot: Variant = seat["who"]
	var me: bool = spot is String and spot == "me"
	var look := {}
	var mood := String(seat.get("mood", "calm"))
	var row := {}
	if me:
		var stage_me: Dictionary = StickerSets.stage_data(Skins.for_age(player.age))["me"]
		look = StickerRoom.my_look(player, stage_me)
		mood = StickerRoom.my_mood(info)
		row = {"size": StickerRoom.my_size(player, stage_me)}
	elif spot is String and String(spot).begins_with("stranger"):
		look = StickerRoom.look_of(_nobody(int(String(spot).trim_prefix("stranger")), player.country,
				STRANGER_AGE))
	elif spot is String:
		look = StickerRoom.look_of(_nobody(int(String(spot).trim_prefix("pupil")), player.country,
				PUPIL_AGE))
	else:
		if int(spot) >= people.size() or (people[int(spot)] as Dictionary)["person"] == null:
			return
		row = people[int(spot)]
		look = StickerRoom.look_of(row["person"] as LifeCharacter)
		mood = String(seat.get("mood", Portrait.mood_of(String(row.get("tone", "plain")))))
	for key: String in ["coat", "wear"]:
		look[key] = seat.get(key, look[key])
	var hat: Array = []
	if seat.has("hat"):
		hat = (_all()["hats"] as Dictionary)[seat["hat"]]
		look["style"] = Outfit.under_hat(look["style"])
		look["hat"] = ""  # the job's comes first
	var usual: Array = StickerRoom.SIZES[look["face"]]
	var size := float(row.get("size", usual[0])) * float(seat["size"])
	var who := {"textures": StickerRoom.person(look, mood, size, hat), "face": look["face"],
			"ink": StickerArt.ink_on(String(look["skin"])),
			"mood": mood, "area": StickerRoom.area_of(look),
			"hidden": StickerRoom.hides_eyes(look), "x": float(seat["x"]), "size": size, "cut": float(seat["cut"]), "me": me}
	var said := String(row.get("bubble", ""))
	if seat.has("say") and not said.is_empty():
		var place: Array = seat["say"]
		who["say"] = Vector2(place[0], place[1])
		who["bubble"] = StickerRoom.texture(StickerRoom.drawing(
				(_all()["bubbles"] as Dictionary)[said] as Array), BUBBLE)
	_seats.append(who)


# The things in this list I have: all without an "if", else info says so.
func _stickers(list: String, info: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for thing: Dictionary in _page.get(list, []):
		if not thing.has("if") or info.get(thing["if"], false):
			_add_sticker(out, thing["drawing"] as Array, float(thing["edge"]), thing["area"] as Array)
	return out


static func _add_sticker(to: Array[Dictionary], drawing: Array, edge: float, area: Array) -> void:
	var art := StickerArt.new(edge)
	art.draw(drawing)
	var place := Rect2(area[0], area[1], area[2], area[3])
	to.append({"textures": StickerRoom.pair(art, place), "area": place})


# The people closest to me, on the wall.
func _hang_photos(info: Dictionary) -> void:
	var spots: Array = _page.get("photos", [])
	var people: Array = info["people"]
	for i in mini(spots.size(), people.size()):
		var spot: Array = spots[i]
		var at := Vector2(spot[0], spot[1])
		var art := StickerArt.new(PHOTO_EDGE)
		art.shape(StickerArt.box(at.x, at.y, PHOTO.x, PHOTO.y, 1.5), "#FFFFFF")
		var picture := StickerArt.box(at.x + 1, at.y + 1, PHOTO.x - 2, PHOTO.y - 2, 1)
		art.shape(picture, "#D5E1EC", true)
		var face := StickerArt.new()
		face.open("translate(%.2f %.2f) scale(.36)" % [at.x - 3, at.y + 3])
		face.person(StickerRoom.look_of(people[i] as LifeCharacter), "happy", true)
		face.close()
		art.picture(picture, face.svg())
		var place := Rect2(at, PHOTO).grow(3)
		_stuck.append({"textures": StickerRoom.pair(art, place), "area": place})


func _draw_stuck(canvas: CanvasItem, page: Transform2D, thing: Dictionary, time: float) -> void:
	var textures: Array[Texture2D] = thing["textures"]
	var spot := page
	if thing.has("cat"):
		spot = page * Transform2D(0.0, cat_shift())
		StickerRoom.draw_sticker(canvas, spot * StickerRoom.tail_swing(time), _tail,
				StickerRoom.TAIL_AREA, StickerRoom.SHADOW_FALL)
	StickerRoom.draw_sticker(canvas, spot, textures, thing["area"] as Rect2, StickerRoom.SHADOW_FALL)


# My room's window, smaller and further left. It has no weather.
func _small_window(sky: Array, walls: Array) -> String:
	if not _page.has("window"):
		return ""
	var place: Array = _page["window"]
	return '<g transform="translate(%.2f %.2f) scale(%.2f)">%s</g>' % [place[0], place[1], place[2],
			StickerRoom.window_svg(sky, walls) + StickerRoom.houses_svg(sky, walls)]


# The lamp's light on the chair in a promotion race.
func _beam(dark: bool) -> String:
	if not _page.has("beam"):
		return ""
	return '<path d="%s" fill="#FFFFFF" fill-opacity="%s"/>' % [_page["beam"], 0.12 if dark else 0.45]


# The same people every year; nobody I know.
static func _nobody(index: int, country: String, age: int) -> LifeCharacter:
	var somebody := LifeCharacter.new()
	somebody.id = index + 1
	somebody.first_name = "pupil"
	somebody.country = country
	somebody.gender = "female" if index % 2 == 1 else "male"
	somebody.age = age
	return somebody


## A picture's data by its name.
static func page(name: String) -> Dictionary:
	return (_all()["pages"] as Dictionary)[name]


static func _all() -> Dictionary:
	if _data.is_empty():
		_data = JsonFile.read_json(PATH)
	return _data
