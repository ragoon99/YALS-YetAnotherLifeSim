class_name Portrait
extends RefCounted
## Small sticker portraits, drawn like the people in the room. Skin and hair are the person's own
## (see Looks); the clothes come from their id and name.

## Pixels per design px the SVG is rasterised at; mipmaps cover smaller screens.
const RASTER := 2.0
const LARGE_RASTER := 4.0  # from LARGE on
const LARGE := 50
const MAX_CACHE := 120
## How far the sticker reaches over its place, as a share of it: at each side, above and below.
const OVER := Vector3(0.075, 0.209, 0.125)
const EDGE := 5.5
## Children are cut off at the same height as adults, and a little enlarged: where their body
## ends on the person's grid, and how much larger they are.
const SMALL := {"child": [89.6, 1.08], "baby": [83.0, 1.2]}
const TALLEST := 114.0  # from the bottom to the top of the highest hat that fits, on that grid
const SHADOW := "#22304D"
const _STICKER := '<svg xmlns="http://www.w3.org/2000/svg" width="98" height="113.6" viewBox="1 1 98 113.6"><g transform="translate(50 100) scale(.94) translate(-50 -100)"><g opacity=".2" transform="translate(0 2.2)">%s</g>%s</g></svg>'
const GREY_AGE := 58
const COATS: Array[String] = ["#7E5AA8", "#3F8FA8", "#8A6A3E", "#C9506A", "#4E9A5F", "#3F68C8",
		"#D88A22"]
static var _cache: Dictionary = {}  # look key -> Texture2D


## {"skin", "hair", "style", "coat", "glasses", "face"} for a person at their age. Skin, hair and
## coat colours last a lifetime; babies have next to no hair and girls wear pigtails or puffs.
## me: the player, who wears their life stage's colour and ages from midlife on, as in the room.
static func look(person: LifeCharacter, me := false) -> Dictionary:
	var pick := absi(("%d%s%s" % [person.id, person.first_name, person.last_name]).hash())
	var own := Looks.of(person)
	var style := String(own["cut"])
	var old := person.age >= GREY_AGE
	var stage := Skins.for_age(person.age)
	var face := String({"baby": "baby", "child": "child"}.get(stage, "grown"))
	if face == "baby":
		style = "short"
	elif face == "child" and person.gender == "female":
		if int(own["curl"]) < 2:
			style = "pigtails"
		elif style != "braids":
			style = "puffs"
	var l := {
		"skin": StickerArt.SKINS[int(own["skin"])],
		"hair": StickerArt.GREY_HAIR if old else String(StickerArt.HAIRS[own["hair"]]),
		"style": style,
		"coat": COATS[(pick / 31) % COATS.size()],
		"glasses": old,
		"face": face,
	}
	if not me:
		return l
	l["coat"] = String(((Skins.DATA[stage] as Dictionary)["light"] as Dictionary)["accent"])
	if stage == "midlife" and not old:
		l["hair"] = "#" + Color(String(l["hair"])).lerp(Color(StickerArt.GREY_HAIR), 0.3).to_html(false)
	var worn := Outfit.worn(person)
	if not String(worn["dye"]).is_empty():
		l["hair"] = StickerRoom.my_hair(person, "")
	if not String(worn["cut"]).is_empty():
		l["style"] = worn["cut"]
	l["glasses"] = stage in ["midlife", "elder"]
	return l


## A portrait design_size px across: a sticker of someone's head and shoulders, a little larger
## than its place. me: see look(). mood: see StickerArt.person.
static func rect(person: LifeCharacter, design_size: int, me := false, mood := "happy") -> Control:
	var place := Control.new()
	place.custom_minimum_size = Vector2.ONE * Palette.px(design_size)
	place.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	place.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	place.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var image := TextureRect.new()
	image.texture = texture(person, me, mood, LARGE_RASTER if design_size >= LARGE else RASTER)
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	image.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	image.anchor_left = -OVER.x
	image.anchor_top = -OVER.y
	image.anchor_right = 1.0 + OVER.x
	image.anchor_bottom = 1.0 + OVER.z
	place.add_child(image)
	return place


## A portrait that is cut off straight at the bottom, to stand on a shelf or at the edge of a photo.
static func cut(person: LifeCharacter, design_size: int, me := false, mood := "happy") -> Control:
	var place := rect(person, design_size, me, mood)
	var image := place.get_child(0) as TextureRect
	var whole := image.texture.get_size()
	var part := AtlasTexture.new()
	part.atlas = image.texture
	part.region = Rect2(0, 0, whole.x, whole.y * (1.0 + OVER.y) / (1.0 + OVER.y + OVER.z))
	image.texture = part
	image.anchor_bottom = 1.0
	return place


## How someone looks when things are "good", "plain", "risky" or "bad" for them at work.
static func mood_of(tone: String) -> String:
	return {"good": "happy", "bad": "angry"}.get(tone, "calm")


## The sticker: grey and with closed eyes for someone who died.
static func texture(person: LifeCharacter, me := false, mood := "happy",
		raster := RASTER) -> Texture2D:
	var l := StickerRoom.look_of(person)
	if me:
		var clothes: Dictionary = StickerSets.stage_data(Skins.for_age(person.age))["me"]
		l = StickerRoom.my_look(person, clothes)
	if not person.alive:
		mood = "tired"
	var key := "%s|%s|%s|%s" % [l, person.alive, mood, raster]
	if not _cache.has(key):
		if _cache.size() >= MAX_CACHE:
			_cache.erase(_cache.keys()[0])
		_cache[key] = _render(l, person.alive, mood, raster)
	return _cache[key]


static func _render(l: Dictionary, alive: bool, mood: String, raster: float) -> Texture2D:
	var art := StickerArt.new(EDGE)
	if SMALL.has(l["face"]):
		var fit: Array = SMALL[l["face"]]
		art.open("translate(50 106) scale(%.2f) translate(-50 -%.1f)" % [fit[1], fit[0]])
		art.person(l, mood, true)
		art.close()
	else:
		var tall := 106.0 + EDGE / 2.0 - float(Outfit.piece(l.get("hat", "")).get("top", 0.0))
		art.open("translate(50 106) scale(%.2f) translate(-50 -106)" % minf(1.0, (TALLEST - EDGE / 2.0) / tall))
		art.person(l, mood, true)
		art.close()
	var svg := _STICKER % [art.edge_svg().replace("#FFFFFF", SHADOW), art.svg()]
	var image := Image.new()
	image.load_svg_from_string(svg, raster)
	if not alive:
		image.adjust_bcs(1.0, 1.0, 0.0)
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)
