class_name StickerArt
extends RefCounted
## Builds one drawing in the sticker style: flat shapes with a shaded right side, on a white
## edge. The white shape alone (edge_svg) also serves as the shadow. People are put together
## from layers (hair, body, face, glasses) on a grid of 100, cut off below the shoulders.

const INK := "#2B3350"
const SHADE := "#1C2440"
const DARK_INK := "#120D18"  # eyes and lips on dark skin
const DARK_LIPS := "#3A1518"
## Fair to deep, see Looks.
const SKINS: Array[String] = ["#F0C9AE", "#DDA982", "#B27C5A", "#7D5140", "#5F3D30"]
const HAIRS := {"brown": "#7A4E3A", "black": "#363A52", "ginger": "#CC7743", "blonde": "#D9B871",
		"dark": "#4F352C", "teal": "#4F9A97"}
const GREY_HAIR := "#DCDAE2"
const HEADPHONES := "#CB7059"
## Where the open eyes go on the 100 grid; the room draws them, so they can blink.
const EYES: Array[Vector2] = [Vector2(43.8, 41.7), Vector2(56.2, 41.7)]
const EYE_SIZE := Vector2(1.35, 1.95)

const EARS_OUT := {"child": 0.8, "baby": 2.0}  # how much further out they are than an adult's

const _FACES := {
	"grown": "M35 36C35 46 36.500 52 40 57 43 61 46.500 63 50 63S57 61 60 57C63.500 52 65 46 65 36 65 26 59 20 50 20S35 26 35 36z",
	"man": "M35 36L35.600 49C36 55 40 59.500 44 62.300 47 64.300 53 64.300 56 62.300 60 59.500 64 55 64.400 49L65 36C65 26 59 20 50 20S35 26 35 36z",
	"child": "M33.500 42C33.500 53 40.500 60 50 60S66.500 53 66.500 42C66.500 28 59.500 20.500 50 20.500S33.500 28 33.500 42z",
	"baby": "M32 43C32 53.500 40 60 50 60S68 53.500 68 43C68 28 60.500 20 50 20S32 28 32 43z",
}
const _FACE_SHADE := "M53 16H70V68H50C54 62 57 59 55 54L54 50.500 51 51C52 47 51.500 43 52.500 39 55 32 52 24 53 16z"
const _BODY := "M12 106C12 91 16 83.500 27 80L43 74.500C46 78.500 54 78.500 57 74.500L73 80C84 83.500 88 91 88 106z"
const _BODY_SHADE := "M61 60H100V110H64C66 98 60 90 61 60z"
const _NECK := "M43.500 55V74.500C43.500 80.500 56.500 80.500 56.500 74.500V55z"
const _NECK_SHADE := "M43.500 60C46 65 54 65 56.500 60V66C53 70.500 47 70.500 43.500 66z"
## Children have a short, thin neck between a round head and narrow shoulders; babies hardly any.
const _CHILD_NECK := "M45 53V67.500C45 71.500 55 71.500 55 67.500V53z"
const _CHILD_NECK_SHADE := "M45 58.500C48 60.500 52 60.500 55 58.500V62.500C52 65 48 65 45 62.500z"
const _BABY_NECK := "M45.500 53V64.500C45.500 67.500 54.500 67.500 54.500 64.500V53z"
const _HAIR_SHADE := "M54 0H100V110H57C60 96 53 84 58 74 62 60 57 40 60 28 61 18 55 10 54 0z"
const _PARTED := "M35 41C36 32 42 27.500 50 25 58 27.500 64 32 65 41 69 33.500 68 23.500 63 18.200 59.500 14.500 55 13 50 13S40.500 14.500 37 18.200C32 23.500 31 33.500 35 41z"
## Hair behind the head, then in front of it.
const _HAIR := {
	"bob": ["M50 12.500C36 12.500 29.500 22 29.500 36 29.500 48 28.200 57 30 65 34 68.500 40 68 43 66H57C60 68 66 68.500 70 65 71.800 57 70.500 48 70.500 36 70.500 22 64 12.500 50 12.500z",
			"M35 43C35 34 39 29.500 45 26.500 50 24 54 21.500 56 18.800 60.500 22.500 64.500 30 65 43 68 40 69.600 36 69.200 30 68 19 60 12.500 50 12.500 39.500 12.500 30.800 19 30.800 31 30.800 36 32.500 40.500 35 43z"],
	"long": ["M50 12.500C35 12.500 29 23 29 38V77C33 80 39 80 42 77H58C61 80 67 80 71 77V38C71 23 65 12.500 50 12.500z",
			"M35 45C35 38 37 34 41 31 45.500 27.500 49 23.500 50 19 51 23.500 54.500 27.500 59 31 63 34 65 38 65 45 69 39 69.800 31 67.600 25 64.500 17 58 12.500 50 12.500S35.500 17 32.400 25C30.200 31 31 39 35 45z"],
	"short": ["M32.800 24C31.500 32 33 39 35.500 44H64.500C67 39 68 31 66 24z",
			"M34.600 41C33 35.500 33.500 31.500 36 29 43 31.500 55 30.500 61 25.500 64 29 65.400 35 65.400 41 68.600 34.500 69 25 64.500 19.500 60 14 53 12.800 47 14.300 41 13.200 34.500 16.500 32.500 22 30 28.500 31.500 36 34.600 41z"],
	"pigtails": ["M33 38C25 37 21 45 23.500 53 24.500 57.500 27.500 60 31 61 31 54 33 49 36 46zM67 38C75 37 79 45 76.500 53 75.500 57.500 72.500 60 69 61 69 54 67 49 64 46z",
			_PARTED],
	"bun": ["M50 1.500C55 1.500 58.500 5 58.500 9.500S55 17.500 50 17.500 41.500 14 41.500 9.500 45 1.500 50 1.500z",
			_PARTED],
	"waves": ["M50 12.500C35 12.500 29.500 22 29.500 34 26 40 31 45 28 51 25.500 57 30.500 62 27.500 68 26 74 30 78.500 36 78.500 40 78.500 43 76 43 72H57C57 76 60 78.500 64 78.500 70 78.500 74 74 72.500 68 69.500 62 74.500 57 72 51 69 45 74 40 70.500 34 70.500 22 65 12.500 50 12.500z",
			"M35 45C35 38 37 34 41 31 45.500 27.500 49 23.500 50 19 51 23.500 54.500 27.500 59 31 63 34 65 38 65 45 69 39 69.800 31 67.600 25 64.500 17 58 12.500 50 12.500S35.500 17 32.400 25C30.200 31 31 39 35 45z"],
	"crop": ["",
			"M34.300 39C32 21 40.500 13.500 50 13.500S68 21 65.700 39C65.400 34.500 64.400 31 62.300 28.500 55 26.300 45 26.300 37.700 28.500 35.600 31 34.600 34.500 34.300 39z"],
	"curls": ["M71.0 33.0Q76.9 39.3 68.6 42.3Q70.7 50.5 61.9 49.5Q59.8 57.7 52.5 52.9Q46.7 59.2 42.6 51.7Q34.3 54.7 34.3 46.3Q25.5 45.3 29.6 37.8Q22.3 33.0 29.6 28.2Q25.5 20.7 34.3 19.7Q34.3 11.3 42.6 14.3Q46.7 6.8 52.5 13.1Q59.8 8.3 61.9 16.5Q70.7 15.5 68.6 23.7Q76.9 26.7 71.0 33.0z",
			"M34.7 38.8Q37.0 36.2 35.1 33.3Q38.6 31.7 38.3 28.5Q42.2 28.3 43.6 25.2Q47.2 26.3 50.0 24.0Q52.8 26.3 56.4 25.2Q57.8 28.3 61.7 28.5Q61.4 31.7 64.9 33.3Q63.0 36.2 65.3 38.8C71 36 70 24 64 18 56 11.500 44 11.500 36 18 30 24 29 36 34.600 39z"],
	"afro": ["M75.0 30.0Q82.4 36.1 73.1 39.0Q77.4 47.2 67.7 46.6Q68.3 55.8 59.6 51.7Q56.4 60.4 50.0 53.5Q43.6 60.4 40.4 51.7Q31.7 55.8 32.3 46.6Q22.6 47.2 26.9 39.0Q17.6 36.1 25.0 30.0Q17.6 23.9 26.9 21.0Q22.6 12.8 32.3 13.4Q31.7 4.2 40.4 8.3Q43.6 -0.4 50.0 6.5Q56.4 -0.4 59.6 8.3Q68.3 4.2 67.7 13.4Q77.4 12.8 73.1 21.0Q82.4 23.9 75.0 30.0z",
			"M34.7 38.8Q37.0 36.2 35.1 33.3Q38.6 31.7 38.3 28.5Q42.2 28.3 43.6 25.2Q47.2 26.3 50.0 24.0Q52.8 26.3 56.4 25.2Q57.8 28.3 61.7 28.5Q61.4 31.7 64.9 33.3Q63.0 36.2 65.3 38.8C71 36 70 24 64 18 56 11.500 44 11.500 36 18 30 24 29 36 34.600 39z"],
	"puffs": ["M38.5 21.0Q40.8 25.3 36.3 27.1Q35.3 31.9 30.6 30.4Q26.8 33.3 24.2 29.2Q19.4 29.1 20.1 24.2Q16.5 21.0 20.1 17.8Q19.4 12.9 24.2 12.8Q26.8 8.7 30.6 11.6Q35.3 10.1 36.3 14.9Q40.8 16.7 38.5 21.0zM80.5 21.0Q82.8 25.3 78.3 27.1Q77.3 31.9 72.6 30.4Q68.8 33.3 66.2 29.2Q61.4 29.1 62.1 24.2Q58.5 21.0 62.1 17.8Q61.4 12.9 66.2 12.8Q68.8 8.7 72.6 11.6Q77.3 10.1 78.3 14.9Q82.8 16.7 80.5 21.0z",
			_PARTED],
	"braids": ["M50 12.500C36 12.500 28.500 22 28 36V77a2.750 3 0 0 0 5.500 0a2.750 3 0 0 0 5.500 1.500a2.750 3 0 0 0 5.500 0H55.500a2.750 3 0 0 0 5.500 0a2.750 3 0 0 0 5.500 -1.500a2.750 3 0 0 0 5.500 0V36C71.500 22 64 12.500 50 12.500z",
			_PARTED],
	"none": ["", ""],
}
## Hair that covers the ears.
const _LONG: Array[String] = ["bob", "long", "waves", "braids"]
const _STRANDS := "M33.500 40V76M39 58V77M61 58V77M66.500 40V76"  # between braids
const _MOUTHS := {
	"calm": "M45.600 55.400C48 57 52 57 54.400 55.400",
	"sad": "M46 57.200C48 55 52 55 54 57.200",
	"tired": "M46.300 56.200H53.700",
	"angry": "M46 56.800C48.500 55.500 51.500 55.500 54 56.800",
}
const _SMILE := "M45 54.200C47 59 53 59 55 54.200z"
## Heights of an eyebrow's outer end, middle and inner end.
const _BROWS := {
	"happy": [37.0, 34.4, 35.8],
	"calm": [37.6, 35.5, 36.7],
	"sad": [38.4, 36.6, 34.2],
	"tired": [37.8, 36.9, 37.5],
	"angry": [34.8, 36.2, 38.7],
}

var _edge_width := 0.0
var _edge := ""
var _art := ""
var _clips := 0


## edge_width: how far the white edge reaches, both sides together, in the drawing's units.
func _init(edge_width := 0.0) -> void:
	_edge_width = edge_width


## The white shape behind the drawing.
func edge_svg() -> String:
	return _edge


## The whole sticker, or the drawing alone when it has no edge.
func svg() -> String:
	return _edge + _art


## A filled shape. inside: it stays within another shape, so the edge doesn't need it.
func shape(d: String, colour: String, inside := false) -> void:
	_art += '<path d="%s" fill="%s"/>' % [d, colour]
	if _edge_width > 0.0 and not inside:
		_edge += '<path d="%s" fill="#FFFFFF" stroke="#FFFFFF" stroke-width="%.2f" stroke-linejoin="round"/>' % [
				d, _edge_width]


func line(d: String, colour: String, width: float, inside := true) -> void:
	var stroke := '<path d="%s" fill="none" stroke="%s" stroke-width="%.2f" stroke-linecap="round" stroke-linejoin="round"/>'
	_art += stroke % [d, colour, width]
	if _edge_width > 0.0 and not inside:
		_edge += stroke % [d, "#FFFFFF", width + _edge_width]


## Another drawing's svg, cut off at the outline d.
func picture(d: String, drawing: String) -> void:
	_clips += 1
	_art += '<clipPath id="p%d"><path d="%s"/></clipPath><g clip-path="url(#p%d)">%s</g>' % [
			_clips, d, _clips, drawing]


## A shape whose right side, from two thirds between left and right, lies in shadow.
func part(d: String, colour: String, left: float, right: float, inside := false) -> void:
	shape(d, colour, inside)
	var width := right - left
	_shade(d, "M%.1f -30H%.1fV140H%.1fz" % [left + width * 0.64, right + 5.0, left + width * 0.58],
			SHADE, 0.12)


## Everything drawn until close() is moved and scaled.
func open(transform: String) -> void:
	_art += '<g transform="%s">' % transform
	if _edge_width > 0.0:
		_edge += '<g transform="%s">' % transform


func close() -> void:
	_art += "</g>"
	if _edge_width > 0.0:
		_edge += "</g>"


## A drawing from data/sticker_rooms.json: the calls above, each as [name, its arguments...].
func draw(steps: Array) -> void:
	for step: Array in steps:
		callv(String(step[0]), step.slice(1))


## Head and shoulders on the 100 grid.
## look: {"face": "grown", "man", "child" or "baby", "style": see _HAIR, "hair", "coat",
## "skin", "old": bool, "wear": "shirt", "hoodie" (with headphones), "hood" (without), "roll",
## "blanket", "blazer", "sequins", "stripes", "vest" or "", and pieces of an Outfit: "glasses", and if they have any
## "hat" and "jewels"}. mood: "happy", "calm", "sad", "tired" or "angry".
## eyes: draws them too, for pictures that don't blink.
func person(look: Dictionary, mood: String, eyes := false) -> void:
	var skin := String(look["skin"])
	_hair_behind(look)
	_person_body(look)
	var jewels := Outfit.piece(look.get("jewels", ""))
	if not jewels.has("over_hair"):
		draw(jewels.get("drawing", []) as Array)
	_bare_face(look)
	_person_mood(mood, skin, String(look["hair"]), bool(look["old"]))
	if eyes and mood != "tired":
		for at in EYES:
			shape(oval(at.x, at.y, EYE_SIZE.x, EYE_SIZE.y), ink_on(skin), true)
	_hair_in_front(look)
	draw(Outfit.drawing(look["glasses"]))
	if jewels.has("over_hair"):
		draw(jewels["drawing"] as Array)
	if look["wear"] == "hoodie":
		line("M30.500 40C28 5 72 5 69.500 40", HEADPHONES, 4, false)
		for x: float in [26.0, 65.5]:
			part(box(x, 35, 8.5, 16, 3.5), HEADPHONES, x, x + 8.5)
	draw(Outfit.drawing(look.get("hat", "")))


## Only the clothes, to pick a top.
func top(coat: String, wear: String) -> void:
	_torso(coat, wear)
	_details(coat, wear)


## Only the hair around an empty face, to pick a cut. look: "face", "style", "skin" and "hair".
func head(look: Dictionary) -> void:
	_hair_behind(look)
	_bare_face(look)
	_hair_in_front(look)


## A rounded rectangle as path data.
static func box(x: float, y: float, w: float, h: float, r: float) -> String:
	return "M%.2f %.2fh%.2fa%.2f %.2f 0 0 1 %.2f %.2fv%.2fa%.2f %.2f 0 0 1 %.2f %.2fh%.2fa%.2f %.2f 0 0 1 %.2f %.2fv%.2fa%.2f %.2f 0 0 1 %.2f %.2fz" % [
			x + r, y, w - 2.0 * r, r, r, r, r, h - 2.0 * r, r, r, -r, r, 2.0 * r - w, r, r, -r, -r,
			2.0 * r - h, r, r, r, -r]


## An ellipse as path data.
static func oval(x: float, y: float, rx: float, ry: float) -> String:
	return "M%.2f %.2fa%.2f %.2f 0 1 0 %.2f 0a%.2f %.2f 0 1 0 %.2f 0z" % [
			x - rx, y, rx, ry, 2.0 * rx, rx, ry, -2.0 * rx]


static func disc(x: float, y: float, r: float) -> String:
	return oval(x, y, r, r)


static func _style_of(look: Dictionary) -> String:
	return "none" if look["face"] == "baby" else String(look["style"])


func _hair_behind(look: Dictionary) -> void:
	var style := _style_of(look)
	var hair := String(look["hair"])
	var behind := String((_HAIR[style] as Array)[0])
	if behind.is_empty():
		return
	shape(behind, hair)
	_shade(behind, _HAIR_SHADE, SHADE, 0.22)
	if style == "braids":
		line(_STRANDS, mix(hair, "#FFFFFF", 0.28), 1.1)


func _bare_face(look: Dictionary) -> void:
	var skin := String(look["skin"])
	var face := String(look["face"])
	if not _style_of(look) in _LONG:
		for x: float in [34.5, 65.5]:
			shape(oval(x + signf(x - 50.0) * float(EARS_OUT.get(face, 0.0)), 43.0, 2.7, 3.2),
					mix(skin, "#7A3E33", 0.1))
	var outline: String = _FACES[face]
	shape(outline, skin)
	_shade(outline, _FACE_SHADE, "#8A3F33", 0.24)


func _hair_in_front(look: Dictionary) -> void:
	var hair := String(look["hair"])
	var front := String((_HAIR[_style_of(look)] as Array)[1])
	if look["face"] == "baby":
		line("M47 23.500C46 16.500 55 15.500 55.500 21 55.800 23.800 52 24.500 51.500 22", hair, 1.3)
	elif not front.is_empty():
		shape(front, hair)
		_shade(front, _HAIR_SHADE, SHADE, 0.2)


func _person_body(look: Dictionary) -> void:
	var face := String(look["face"])
	var coat := String(look["coat"])
	var wear := String(look["wear"])
	var small := face == "child" or face == "baby"
	if small:
		open("translate(50 68) scale(.72) translate(-50 -76)" if face == "child"
				else "translate(50 65) scale(.6) translate(-50 -76)")
	_torso(coat, wear)
	if small:
		if wear == "blanket":
			_blanket()
		close()
	var neck := mix(String(look["skin"]), "#7A3E33", 0.22)
	if face == "baby":
		shape(_BABY_NECK, neck)
		return
	if face == "child":
		shape(_CHILD_NECK, neck)
		_art += '<path d="%s" fill="#7A3E33" opacity=".25"/>' % _CHILD_NECK_SHADE
		return
	shape(_NECK, neck)
	_art += '<path d="%s" fill="#7A3E33" opacity=".25"/>' % _NECK_SHADE
	_details(coat, wear)


func _torso(coat: String, wear: String) -> void:
	if wear in ["hoodie", "hood"]:
		shape("M30 85C32 71 39 66.500 50 66.500S68 71 70 85C62 81 57 79 50 86 43 79 38 81 30 85z",
				mix(coat, "#000000", 0.16))
	shape(_BODY, coat)
	_shade(_BODY, _BODY_SHADE, SHADE, 0.2)


func _details(coat: String, wear: String) -> void:
	match wear:
		"shirt":
			for collar: String in ["M43 73L50 83 44 88 38.500 76z", "M57 73L50 83 56 88 61.500 76z"]:
				shape(collar, mix(coat, "#FFFFFF", 0.3), true)
			line("M50 84V105", mix(coat, SHADE, 0.45), 1.1)
			line("M50 92V92.100M50 100V100.100", mix(coat, SHADE, 0.6), 2.2)
		"blanket":
			_blanket()
		"blazer":
			shape("M43 74L50 106 57 74C54 78.500 46 78.500 43 74z", "#F4F1EC", true)
			shape("M48.500 82H51.500L53 98 50 103 47 98z", "#CB7059", true)
			for lapel: String in ["M42.500 74.500L33 78.200 36 89 49 106 43 84z",
					"M57.500 74.500L67 78.200 64 89 51 106 57 84z"]:
				shape(lapel, mix(coat, "#000000", 0.14), true)
		"sequins":
			draw(Outfit.drawing(wear))
		"stripes", "vest":
			var pattern := StickerArt.new()
			pattern.draw(Outfit.drawing(wear))
			picture(_BODY, pattern.svg())
		_:
			line("M26 95V105M74 95V105", mix(coat, SHADE, 0.45), 1.1)
	if wear == "roll":
		shape("M42.500 65H57.500V77C54 80 46 80 42.500 77z", mix(coat, "#FFFFFF", 0.14))
		line("M46 67.500V77M50 67.500V78M54 67.500V77", mix(coat, SHADE, 0.45), 0.9)
	elif wear in ["hoodie", "hood"]:
		line("M45 81V91M55 81V90", mix(coat, SHADE, 0.45), 1.5)


func _blanket() -> void:
	var wool := "M10 107C10 88 18 80 34 76L42 73.500C45 82 55 82 58 73.500L66 76C82 80 90 88 90 107z"
	shape(wool, "#A9B8C9")
	_shade(wool, _BODY_SHADE, SHADE, 0.16)
	line("M17 90C36 97 64 97 83 90M13 99C36 106 64 106 87 99", "#8495AB", 1.6)


func _person_mood(mood: String, skin: String, hair: String, old: bool) -> void:
	var dark := is_dark(skin)
	var brow := mix(hair, DARK_INK, 0.7) if dark else mix(hair, "#5A3A35", 0.4)
	if old:
		brow = "#9A9298"
	var tall: Array = _BROWS[mood]
	var outer: float = tall[0]
	var middle: float = tall[1]
	var inner: float = tall[2]
	for side: float in [-1.0, 1.0]:
		shape("M%.2f %.2fQ%.2f %.2f %.2f %.2fL%.2f %.2fQ%.2f %.2f %.2f %.2fz" % [
				50.0 + 10.8 * side, outer, 50.0 + 7.0 * side, middle - 0.75,
				50.0 + 2.8 * side, inner - 0.75, 50.0 + 2.7 * side, inner + 0.75,
				50.0 + 7.0 * side, middle + 0.5, 50.0 + 10.8 * side, outer], brow, true)
	if mood == "tired":
		line("M40.800 42C42.500 43.500 45 43.500 46.700 42M53.300 42C55 43.500 57.500 43.500 59.200 42",
				ink_on(skin), 1.3)
	if mood == "happy":
		shape(_SMILE, "#FFFFFF", true)
	else:
		line(_MOUTHS[mood], DARK_LIPS if dark else mix(skin, "#7A2F2C", 0.75), 1.4)
	if old:
		line("M39.500 50C40 52 41 53.500 42.300 54.500M60.500 50C60 52 59 53.500 57.700 54.500",
				mix(skin, "#8A3F33", 0.5), 1)


func _shade(within: String, d: String, colour: String, strength: float) -> void:
	_clips += 1
	_art += '<clipPath id="c%d"><path d="%s"/></clipPath><g clip-path="url(#c%d)"><path d="%s" fill="%s" opacity="%.2f"/></g>' % [
			_clips, within, _clips, d, colour, strength]


## The colour for eyes that stand out on that skin.
static func ink_on(skin: String) -> String:
	return DARK_INK if is_dark(skin) else INK


static func is_dark(skin: String) -> bool:
	return Color(skin).r < 0.55


static func mix(from: String, to: String, share: float) -> String:
	return "#" + Color(from).lerp(Color(to), share).to_html(false)
