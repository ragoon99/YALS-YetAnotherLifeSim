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
## The nearest hair the old figures have; what isn't here is short.
const _OLD_STYLES := {"bob": "long", "long": "long", "waves": "long", "braids": "long", "bun": "bun",
		"pigtails": "pigtails", "puffs": "pigtails"}

const _BACKS := {
	"long": '<path d="M9.5 16c0-8 4-11.5 8.5-11.5s8.5 3.5 8.5 11.5v8c-2 .8-3.5 0-4-1H13.5c-.5 1-2 1.800-4 1z" fill="%s"/>',
	"bun": '<circle cx="18" cy="5" r="3.6" fill="%s"/>',
	"pigtails": '<path d="M10.500 14c-5 .5-7.500 5-6.500 10.500 3.500-.5 6-3.500 6.500-7.500z M25.500 14c5 .5 7.500 5 6.500 10.500-3.500-.5-6-3.500-6.500-7.500z" fill="%s"/>',
	"short": '<g fill="%s"/>',
}
const _OPEN_EYES := '<g fill="#33231B"><circle cx="15.3" cy="16.5" r="1"/><circle cx="20.7" cy="16.5" r="1"/></g>'
const _GLASSES := '<g fill="none" stroke="#3A2E24" stroke-width="0.9"><circle cx="15.3" cy="16.5" r="2.5"/><circle cx="20.7" cy="16.5" r="2.5"/></g>'
const _BUST := '<svg xmlns="http://www.w3.org/2000/svg" width="36" height="36" viewBox="0 0 36 36">{figure}{eyes}</svg>'
const _GROWN := '<path d="M6 37c0-9 5-13 12-13s12 4 12 13z" fill="{coat}"/><rect x="15" y="20" width="6" height="7" rx="2.5" fill="{neck}"/><ellipse cx="18" cy="16" rx="7" ry="8" fill="{skin}"/><path d="M10.6 15c.6-7 4-9.5 7.800-9.5s6.800 2.5 7 7.800c-4-2.600-9.400-2.600-14.800 1.700z" fill="{hair}"/>{eyes}{glasses}<path d="M15.5 20q2.5 2 5 0" fill="none" stroke="#7A4A33" stroke-width="1.1" stroke-linecap="round"/>'
const _CHILD := '<path d="M8 37c0-7 4-10.500 10-10.500s10 3.500 10 10.500z" fill="{coat}"/><rect x="15.5" y="22" width="5" height="6" rx="2.300" fill="{neck}"/><ellipse cx="18" cy="17" rx="7.800" ry="7.900" fill="{skin}"/><path d="M10 16.500c.2-7 4-9.800 8.200-9.800s7.600 2.600 7.800 9c-2-2.700-3.600-3.700-5.200-4-3.400 2.400-7.400 2.600-10.800 4.800z" fill="{hair}"/>{eyes}<path d="M15.600 20.800q2.400 2 4.800 0" fill="none" stroke="#7A4A33" stroke-width="1.100" stroke-linecap="round"/>'
const _BABY := '<path d="M8.500 37c0-8 3.500-11.500 9.500-11.500s9.500 3.500 9.500 11.500z" fill="{coat}"/><circle cx="9.300" cy="19" r="1.700" fill="{neck}"/><circle cx="26.700" cy="19" r="1.700" fill="{neck}"/><ellipse cx="18" cy="18" rx="8.800" ry="8.500" fill="{skin}"/><path d="M16 10.400c-.6-2.600 1.600-4.400 3.200-3 1.200 1.100.2 2.500-.9 2" fill="none" stroke="{hair}" stroke-width="1.500" stroke-linecap="round"/><g fill="#E58C7A" opacity="0.45"><circle cx="12.600" cy="20.600" r="1.600"/><circle cx="23.400" cy="20.600" r="1.600"/></g>{eyes}<path d="M16.200 21.600q1.800 1.500 3.600 0" fill="none" stroke="#7A4A33" stroke-width="1.100" stroke-linecap="round"/>'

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


## How someone looks when things are "good", "plain", "risky" or "bad" for them at work.
static func mood_of(tone: String) -> String:
	return {"good": "happy", "bad": "angry"}.get(tone, "calm")


## The old figure without a frame, for the auction room.
static func bust(person: LifeCharacter, me := false) -> Texture2D:
	var l := look(person, me)
	var key := "bust|%s" % l
	if not _cache.has(key):
		var back: String = _BACKS[old_style(l)]
		var figure := back % l["hair"] + (_CHILD if l["face"] == "child" else _GROWN).format({
			"coat": l["coat"],
			"neck": neck_of(l),
			"skin": l["skin"],
			"hair": l["hair"],
			"eyes": "",
			"glasses": _GLASSES if l["glasses"] else "",
		})
		var svg := _BUST.replace("{figure}", figure).replace("{eyes}", _OPEN_EYES)
		if StickerArt.is_dark(String(l["skin"])):
			svg = svg.replace("#33231B", StickerArt.DARK_INK).replace("#7A4A33", mouth_of(l))
		var image := Image.new()
		image.load_svg_from_string(svg, 6.0)
		image.generate_mipmaps()
		_cache[key] = ImageTexture.create_from_image(image)
	return _cache[key]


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


## Which of the old figures' hairstyles is nearest.
static func old_style(l: Dictionary) -> String:
	return _OLD_STYLES.get(l["style"], "short")


static func neck_of(l: Dictionary) -> String:
	return StickerArt.mix(String(l["skin"]), "#7A3E33", 0.15)


static func mouth_of(l: Dictionary) -> String:
	return StickerArt.DARK_LIPS if StickerArt.is_dark(String(l["skin"])) else "#7A4A33"


## A baby's or child's head and hair alone, on the 36 x 36 grid, without eyes or mouth: the
## room draws those on the player, so the figure there matches this portrait.
static func head_svg(l: Dictionary) -> String:
	var figure := String(_BABY if l["face"] == "baby" else _CHILD)
	figure = figure.substr(figure.find("/>") + 2)  # the body: the room draws its own
	figure = figure.left(figure.rfind("<path"))  # the mouth
	var back: String = _BACKS[old_style(l)]
	return back % l["hair"] + figure.format({"neck": neck_of(l), "skin": l["skin"],
			"hair": l["hair"], "eyes": ""})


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
