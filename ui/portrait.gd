class_name Portrait
extends RefCounted
## Small round faces for people, drawn like the figures in the room. The hair and clothes come
## from the person's id and name, so someone keeps their look without saving anything.

## Pixels per design px the SVG is rasterised at; mipmaps cover smaller screens.
const RASTER := 4.0
const GREY_AGE := 58
const GREY_HAIR := "#CFC8BD"
const HAIRS: Array[String] = ["#3B2A22", "#6B4226", "#4A3A2E", "#C98B4A", "#2A1E18", "#5A3A2A",
		"#C08A3E"]
const COATS: Array[String] = ["#7E5AA8", "#3F8FA8", "#8A6A3E", "#C9506A", "#4E9A5F", "#3F68C8",
		"#D88A22"]
const LONG_STYLES: Array[String] = ["long", "bun", "long"]

const _BACKS := {
	"long": '<path d="M9.5 16c0-8 4-11.5 8.5-11.5s8.5 3.5 8.5 11.5v8c-2 .8-3.5 0-4-1H13.5c-.5 1-2 1.800-4 1z" fill="%s"/>',
	"bun": '<circle cx="18" cy="5" r="3.6" fill="%s"/>',
	"pigtails": '<path d="M10.500 14c-5 .5-7.500 5-6.500 10.500 3.500-.5 6-3.500 6.500-7.500z M25.500 14c5 .5 7.500 5 6.500 10.500-3.500-.5-6-3.500-6.500-7.500z" fill="%s"/>',
	"short": '<g fill="%s"/>',
}
## Mouths of grown faces.
const SMILE := "M15.5 20q2.5 2 5 0"
const FLAT := "M15.7 20.8h4.6"
const SAD := "M15.5 21.5q2.5 -2 5 0"
const _OPEN_EYES := '<g fill="#33231B"><circle cx="15.3" cy="16.5" r="1"/><circle cx="20.7" cy="16.5" r="1"/></g>'
const _SHUT_EYES := '<path d="M14 16.800q1.300 1 2.600 0 M19.400 16.800q1.300 1 2.600 0" fill="none" stroke="#33231B" stroke-width="1"/>'
const _GLASSES := '<g fill="none" stroke="#3A2E24" stroke-width="0.9"><circle cx="15.3" cy="16.5" r="2.5"/><circle cx="20.7" cy="16.5" r="2.5"/></g>'
const _FRAME := '<svg xmlns="http://www.w3.org/2000/svg" width="36" height="36" viewBox="0 0 36 36"><clipPath id="c"><circle cx="18" cy="18" r="18"/></clipPath><g clip-path="url(#c)"><rect width="36" height="36" fill="{pale}"/>{back}{figure}</g></svg>'
const _BUST := '<svg xmlns="http://www.w3.org/2000/svg" width="36" height="36" viewBox="0 0 36 36">{figure}{eyes}</svg>'
const _GROWN := '<path d="M6 37c0-9 5-13 12-13s12 4 12 13z" fill="{coat}"/><rect x="15" y="20" width="6" height="7" rx="2.5" fill="{neck}"/><ellipse cx="18" cy="16" rx="7" ry="8" fill="{skin}"/><path d="M10.6 15c.6-7 4-9.5 7.800-9.5s6.800 2.5 7 7.800c-4-2.600-9.400-2.600-14.800 1.700z" fill="{hair}"/>{eyes}{glasses}<path d="M15.5 20q2.5 2 5 0" fill="none" stroke="#7A4A33" stroke-width="1.1" stroke-linecap="round"/>'
const _CHILD := '<path d="M8 37c0-7 4-10.500 10-10.500s10 3.500 10 10.500z" fill="{coat}"/><rect x="15.5" y="22" width="5" height="6" rx="2.300" fill="{neck}"/><ellipse cx="18" cy="17" rx="7.800" ry="7.900" fill="{skin}"/><path d="M10 16.500c.2-7 4-9.800 8.200-9.800s7.600 2.600 7.800 9c-2-2.700-3.600-3.700-5.200-4-3.400 2.400-7.400 2.600-10.800 4.800z" fill="{hair}"/>{eyes}<path d="M15.600 20.800q2.400 2 4.800 0" fill="none" stroke="#7A4A33" stroke-width="1.100" stroke-linecap="round"/>'
const _BABY := '<path d="M8.500 37c0-8 3.500-11.500 9.500-11.500s9.500 3.500 9.500 11.500z" fill="{coat}"/><circle cx="9.300" cy="19" r="1.700" fill="{neck}"/><circle cx="26.700" cy="19" r="1.700" fill="{neck}"/><ellipse cx="18" cy="18" rx="8.800" ry="8.500" fill="{skin}"/><path d="M16 10.400c-.6-2.600 1.600-4.400 3.200-3 1.200 1.100.2 2.500-.9 2" fill="none" stroke="{hair}" stroke-width="1.500" stroke-linecap="round"/><g fill="#E58C7A" opacity="0.45"><circle cx="12.600" cy="20.600" r="1.600"/><circle cx="23.400" cy="20.600" r="1.600"/></g>{eyes}<path d="M16.200 21.600q1.800 1.500 3.600 0" fill="none" stroke="#7A4A33" stroke-width="1.100" stroke-linecap="round"/>'

static var _cache: Dictionary = {}  # look key -> Texture2D


## {"hair", "style", "coat", "glasses", "face"} for a person at their age. Hair and coat
## colours last a lifetime; babies have next to no hair and girls wear pigtails.
## me: the player, who wears their life stage's colour and ages from midlife on, as in the room.
static func look(person: LifeCharacter, me := false) -> Dictionary:
	var pick := absi(("%d%s%s" % [person.id, person.first_name, person.last_name]).hash())
	var style := LONG_STYLES[pick % LONG_STYLES.size()] if person.gender == "female" else "short"
	var old := person.age >= GREY_AGE
	var stage := Skins.for_age(person.age)
	var face := String({"baby": "baby", "child": "child"}.get(stage, "grown"))
	if face == "baby":
		style = "short"
	elif face == "child" and person.gender == "female":
		style = "pigtails"
	var l := {
		"hair": GREY_HAIR if old else HAIRS[(pick / 3) % HAIRS.size()],
		"style": style,
		"coat": COATS[(pick / 31) % COATS.size()],
		"glasses": old,
		"face": face,
	}
	if not me:
		return l
	l["coat"] = String(((Skins.DATA[stage] as Dictionary)["light"] as Dictionary)["accent"])
	if stage == "midlife" and not old:
		l["hair"] = "#" + Color(String(l["hair"])).lerp(Color(GREY_HAIR), 0.3).to_html(false)
	l["glasses"] = stage in ["midlife", "elder"]
	if face == "grown" and person.gender == "female":
		l["style"] = "bun" if stage == "elder" else "long"
	return l


## A round portrait, design_size px across. me: see look().
## mouth: SMILE, FLAT or SAD (grown faces only).
static func rect(person: LifeCharacter, design_size: int, me := false,
		mouth := SMILE) -> TextureRect:
	var image := TextureRect.new()
	image.texture = texture(person, me, mouth)
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	image.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	image.custom_minimum_size = Vector2.ONE * Palette.px(design_size)
	image.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	image.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return image


## The figure without the round frame, for a place in a scene.
static func bust(person: LifeCharacter, me := false) -> Texture2D:
	var l := look(person, me)
	var key := "bust|%s|%s|%s|%s" % [l["hair"], l["style"], l["coat"], l["face"] + str(l["glasses"])]
	if not _cache.has(key):
		var svg := _BUST.replace("{figure}", body_svg(l, SMILE)).replace("{eyes}", _OPEN_EYES)
		var image := Image.new()
		image.load_svg_from_string(svg, RASTER * 1.5)
		image.generate_mipmaps()
		_cache[key] = ImageTexture.create_from_image(image)
	return _cache[key]


static func texture(person: LifeCharacter, me := false, mouth := SMILE) -> Texture2D:
	var l := look(person, me)
	var key := "%s|%s|%s|%s|%s|%s" % [l["hair"], l["style"], l["coat"],
			l["face"] + str(l["glasses"]), person.alive, mouth]
	if not _cache.has(key):
		_cache[key] = _render(l, person.alive, mouth)
	return _cache[key]


## The figure alone on its 36 x 36 grid, without eyes: WorkplaceScene draws those, so they blink.
static func body_svg(l: Dictionary, mouth: String) -> String:
	var back: String = _BACKS[l["style"]]
	return back % l["hair"] + (_CHILD if l["face"] == "child" else _GROWN).replace(SMILE, mouth) \
			.format({"coat": l["coat"], "neck": "#D9A27F", "skin": "#E2AE8A", "hair": l["hair"],
					"eyes": "", "glasses": _GLASSES if l["glasses"] else ""})


## A baby's or child's head and hair alone, on the 36 x 36 grid, without eyes or mouth: the
## room draws those on the player, so the figure there matches this portrait.
static func head_svg(l: Dictionary) -> String:
	var figure := String(_BABY if l["face"] == "baby" else _CHILD)
	figure = figure.substr(figure.find("/>") + 2)  # the body: the room draws its own
	figure = figure.left(figure.rfind("<path"))  # the mouth
	var back: String = _BACKS[l["style"]]
	return back % l["hair"] + figure.format({"neck": "#D9A27F", "skin": "#E2AE8A",
			"hair": l["hair"], "eyes": ""})


static func _render(l: Dictionary, alive: bool, mouth: String) -> Texture2D:
	var coat := Color(String(l["coat"]))
	var back: String = _BACKS[l["style"]]
	var figure := String({"baby": _BABY, "child": _CHILD}.get(l["face"],
			_GROWN.replace(SMILE, mouth)))
	var svg := _FRAME.replace("{figure}", figure).format({
		"pale": "#" + coat.lerp(Color.WHITE, 0.72).to_html(false),
		"back": back % l["hair"],
		"coat": l["coat"],
		"neck": "#D9A27F",
		"skin": "#E2AE8A",
		"hair": l["hair"],
		"eyes": _OPEN_EYES if alive else _SHUT_EYES,
		"glasses": _GLASSES if l["glasses"] else "",
	})
	var image := Image.new()
	image.load_svg_from_string(svg, RASTER)
	if not alive:
		image.adjust_bcs(1.0, 1.0, 0.0)
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)
