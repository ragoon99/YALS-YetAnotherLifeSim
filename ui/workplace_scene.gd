class_name WorkplaceScene
extends Control
## The picture on the Work page of a full-time job: where I work, with me and the people there.
## Their bubbles show their mood. Also draws the chair of a promotion race. Only decoration.

const WIDTH := RoomScene.WIDTH
const HEIGHT := RoomScene.HEIGHT
const BOX := Rect2(0, 0, WIDTH, HEIGHT)
## Drawings of one figure: its 36 x 36 grid, longer for someone who stands.
const FIGURE_SIZE := Vector2(36, 72)
const BUBBLE := Rect2(0, 0, 32, 22)
const LEGS := "#3D4452"
const RACE := "race"
const PUPIL_AGE := 9
const DESK := '<rect x="{x}" y="96" width="{w}" height="7" rx="2" fill="#8F6E4B"/><rect x="{l}" y="103" width="5" height="18" fill="#8F6E4B"/><rect x="{r}" y="103" width="5" height="18" fill="#8F6E4B"/>'
const PLANT := '<path d="M{0} 110l2 14h14l2-14z" fill="#B0683E"/><path d="M{1} 110c-10-4-11-16-7-22 6 4 9 12 7 22zM{1} 110c8-4 11-14 8-24-6 5-10 13-8 24z" fill="#4E9A5F"/>'
const LAPTOP := '<path d="M{0} 96l5-15h26l-4 15z" fill="#3D4452"/><path d="M{1} 93l4-10h20l-3 10z" fill="#9FD3C6"/>'
const KITCHEN_BACK := '<rect x="20" y="20" width="90" height="6" fill="#8F6E4B"/><path d="M30 26v14M52 26v18M74 26v12" stroke="#7D8794" stroke-width="3"/><circle cx="30" cy="44" r="7" fill="#5E6875"/><circle cx="52" cy="50" r="9" fill="#7D8794"/>'
const KITCHEN_FRONT := '<rect x="110" y="94" width="220" height="38" fill="#B8C2CC"/><path d="M128 94v-9h26v9z" fill="#5E6875"/><path d="M136 80q4-5 0-10M146 80q4-5 0-10" stroke="#FFFFFF" stroke-width="2.5" fill="none"/>'
const CHEF_HAT := '<path d="M160 50c-6-12 4-18 10-14 4-6 14-4 14 2 8 0 8 10 2 13z" fill="#FFFFFF" stroke="#D5DEE8"/>'
const WARD_BACK := '<path d="M36 40h34M53 23v34" stroke="#C9506A" stroke-width="9"/>'
const WARD_FRONT := '<rect x="216" y="84" width="112" height="14" rx="4" fill="#FFFFFF" stroke="#B8C2CC"/><rect x="222" y="98" width="5" height="24" fill="#7D8794"/><rect x="316" y="98" width="5" height="24" fill="#7D8794"/><circle cx="300" cy="78" r="8" fill="#E2AE8A"/><path d="M216 86h72v12h-72z" fill="#9FC3E0"/>'
const BOARD := '<rect x="90" y="14" width="170" height="60" rx="3" fill="#3E6B57" stroke="#8F6E4B" stroke-width="4"/><path d="M104 32h52M104 44h36M180 34h60M180 46l20 14 20-14" stroke="#E8F0E6" stroke-width="2" fill="none"/>'
const SITE_BACK := '<rect x="180" y="30" width="130" height="80" fill="#C9A88A"/><path d="M180 50h130M180 70h130M180 90h130M212 30v80M246 30v80M280 30v80" stroke="#A8805E" stroke-width="2"/><path d="M40 110V10h90" stroke="#E2A33B" stroke-width="6" fill="none"/><path d="M112 12v34" stroke="#5E6875" stroke-width="2"/><rect x="100" y="46" width="24" height="14" fill="#B0683E"/>'
const MY_HELMET := '<path d="M152 51a13 11 0 0 1 26 0z" fill="#F4C542"/>'
const HELMET := '<path d="M238 51a13 11 0 0 1 26 0z" fill="#FFFFFF" stroke="#D5DEE8"/>'
const STAGE_BACK := '<rect width="350" height="110" fill="#3A2A4A"/><path d="M0 0h50c0 50-14 80-34 110H0zM350 0h-50c0 50 14 80 34 110h16z" fill="#A43E56"/><path d="M175 0l-60 110h120z" fill="#F6D48A" opacity="0.35"/>'
const STAGE_FRONT := '<path d="M190 120V68" stroke="#B8C2CC" stroke-width="3"/><circle cx="190" cy="66" r="5" fill="#5E6875"/>'
const CHAIR := '<path d="M157 66h36v30h-36z" fill="#A43E56"/><rect x="151" y="90" width="48" height="10" rx="3" fill="#C9506A"/><path d="M175 100v14M160 120l15-8 15 8" stroke="#5E6875" stroke-width="3.5" fill="none"/>'
const BUBBLES := {
	"dots": '<g fill="#3F68C8"><circle cx="9" cy="8" r="1.7"/><circle cx="15" cy="8" r="1.7"/><circle cx="21" cy="8" r="1.7"/></g>',
	"bang": '<path d="M15 3.5v5.5" stroke="#B4493A" stroke-width="2.6" stroke-linecap="round"/><circle cx="15" cy="12.5" r="1.5" fill="#B4493A"/>',
	"heart": '<path d="M15 13c-5-3-6-5.500-5-7.500s4-2 5 .5c1-2.500 4-2.500 5-.5s0 4.500-5 7.500z" fill="#C9506A"/>',
	"storm": '<path d="M9 9a3 3 0 0 1 1-5.800 4.500 4.500 0 0 1 8.500 1A2.800 2.800 0 0 1 19.500 9z" fill="#7D8794"/><path d="M15 9l-2 3h2.500L14 15" stroke="#E2A33B" stroke-width="1.5" fill="none"/>',
}
const BUBBLE_BACK := '<rect x="0.5" y="0.5" width="29" height="15" rx="6" fill="#FFFFFF" stroke="#D5DEE8"/><path d="M10 15l-4 5 9-5z" fill="#FFFFFF"/>'
## Walls and floors that aren't my room's: [wall, floor].
const COLORS := {
	"hospital": ["#E6F0F2", "#C5D5DA"],
	"site": ["#CFE0EC", "#C2A47C"],
	"stage": ["#3A2A4A", "#8A572A"],
}
const MOUTHS := {"bad": Portrait.SAD, "good": Portrait.SMILE, "risky": Portrait.FLAT,
		"plain": Portrait.SMILE}

# Drawn in order: {"texture", "region"} or a figure {"texture", "at", "scale", "clock"}.
var _layers: Array[Dictionary] = []
var _info: Dictionary = {}
var _crew: Array = []
var _time := 0.0
var _since_frame := 0.0


func _init() -> void:
	custom_minimum_size.y = Palette.px(HEIGHT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(func() -> void: custom_minimum_size.y = roundf(HEIGHT * size.x / WIDTH))


func _process(delta: float) -> void:
	if Settings.reduce_motion or not is_visible_in_tree():
		return
	_time += delta
	_since_frame += delta
	if _since_frame >= RoomScene.FRAME_SECONDS:
		_since_frame = 0.0
		queue_redraw()


func _draw() -> void:
	var k := size.x / WIDTH
	var page := Transform2D(0.0, Vector2(k, k), 0.0, Vector2.ZERO)
	for layer in _layers:
		draw_set_transform_matrix(page)
		if layer.has("region"):
			draw_texture_rect(layer["texture"] as Texture2D, layer["region"] as Rect2, false)
		else:
			_draw_figure(page, layer)
	draw_set_transform_matrix(Transform2D.IDENTITY)
	draw_style_box(get_theme_stylebox("panel", "RoomFrame"), Rect2(Vector2.ZERO, size))


## place: an Office place, or RACE. info: see RoomScene.describe. crew: Crew.rows(), the first
## ones are in the picture (for a race: only the rival).
func show_place(place: String, info: Dictionary, crew: Array) -> void:
	_info = info
	_crew = crew
	_layers.clear()
	var colors: Array = COLORS.get(place, [])
	var wall := Palette.wall
	var ground := Palette.floor
	if not colors.is_empty():
		wall = Color(String(colors[0]))
		ground = Color(String(colors[1]))
		if Palette.dark:
			wall = wall.lerp(Palette.bg, 0.7)
			ground = ground.lerp(Palette.bg, 0.5)
	_still(('<clipPath id="r"><rect width="350" height="132" rx="14"/></clipPath>'
			+ '<g clip-path="url(#r)"><rect width="350" height="132" fill="#%s"/>'
			+ '<rect y="110" width="350" height="22" fill="#%s"/>%s</g>')
			% [wall.to_html(false), ground.to_html(false),
			STAGE_BACK if place == "stage" else SITE_BACK if place == "site" else ""])
	match place:
		"kitchen":
			_still(_lamp(175, "#C9506A") + KITCHEN_BACK)
			_me(Vector2(146, 40), 1.5, 0, CHEF_HAT)
			_member(0, Vector2(240, 44), 1.45, Vector2(284, 34))
			_still(KITCHEN_FRONT)
		"hospital":
			_still(WARD_BACK + _window())
			_me(Vector2(104, 28), 1.4, 122)
			_member(0, Vector2(164, 30), 1.4, Vector2(204, 18), 122)
			_still(WARD_FRONT)
		"classroom":
			_still(BOARD)
			_me(Vector2(28, 26), 1.45, 122)
			for i in 3:
				_figure(_pupil(i), false, Vector2(120 + i * 72, 70), 1.05, 0, Portrait.SMILE, "", i)
				_still('<rect x="%d" y="104" width="56" height="6" rx="2" fill="#A8703A"/>'
						% (112 + i * 72))
		"site":
			_me(Vector2(140, 34), 1.4, 120, MY_HELMET)
			_member(1, Vector2(226, 34), 1.4, Vector2(270, 24), 120, HELMET)
		"stage":
			_me(Vector2(146, 24), 1.6, 120)
			_member(1, Vector2(80, 36), 1.35, Vector2(120, 26), 120)
			_member(2, Vector2(224, 36), 1.35, Vector2(264, 26), 120)
			_still(STAGE_FRONT)
		RACE:
			_still(_lamp(175))
			_me(Vector2(70, 24), 1.5, 122)
			_member(0, Vector2(226, 24), 1.5, Vector2.INF, 122)
			_still(CHAIR)
		_:
			_still(_window() + _lamp(62) + _lamp(176))
			_member(0, Vector2(2, 47), 1.35, Vector2(44, 38))
			_me(Vector2(86, 47), 1.35)
			_member(1, Vector2(166, 47), 1.35, Vector2(206, 30))
			_member(2, Vector2(256, 47), 1.35, Vector2(296, 38))
			_still(_desk(4, 66) + _desk(84, 136) + _desk(252, 70) + LAPTOP.format([116, 120])
					+ LAPTOP.format([184, 188])
					+ '<rect x="262" y="84" width="10" height="12" rx="2" fill="#F7F5F0"/>'
					+ '<path d="M14 96v-9h16v9z" fill="#F3E3C3"/>' + PLANT.format([328, 337]))
	queue_redraw()


func _draw_figure(page: Transform2D, figure: Dictionary) -> void:
	var grown := float(figure["scale"])
	var clock := _time + float(figure["clock"])
	var breath := 1.006 - 0.006 * cos(clock * TAU / 3.8)
	var at: Vector2 = figure["at"]
	var body := page * Transform2D(0.0, Vector2(grown, grown * breath), 0.0,
			at + Vector2(0, 36.0 * grown * (1.0 - breath)))
	draw_set_transform_matrix(body)
	draw_texture_rect(figure["texture"] as Texture2D, Rect2(Vector2(0, -8), FIGURE_SIZE), false)
	var beat := fmod(clock / 4.6, 1.0)
	var open := 1.0 if beat < 0.94 else maxf(absf(beat - 0.97) / 0.03, 0.1)
	draw_set_transform_matrix(body * Transform2D(0.0, Vector2(1, open), 0.0,
			Vector2(0, 16.5 * (1.0 - open))))
	for x: float in [15.3, 20.7]:
		draw_circle(Vector2(x, 16.5), 1.0, RoomScene.EYE, true, -1.0, true)


func _still(svg: String, region := BOX) -> void:
	_layers.append({"texture": RoomScene.texture_of(svg, BOX), "region": region})


func _me(at: Vector2, grown: float, to := 0, hat := "") -> void:
	var happy := int(_info["happiness"])
	_figure(_info["player"] as LifeCharacter, true, at, grown, to,
			Portrait.SMILE if happy >= 35 else Portrait.SAD, hat, 0)


# One of the crew by place in the list, with their mood in a bubble.
func _member(index: int, at: Vector2, grown: float, bubble: Vector2, to := 0, hat := "") -> void:
	if index >= _crew.size():
		return
	var row: Dictionary = _crew[index]
	_figure(row["person"] as LifeCharacter, false, at, grown, to, MOUTHS[row["tone"]], hat,
			index + 1)
	var mood := String(row["bubble"])
	if bubble != Vector2.INF and not mood.is_empty():
		_layers.append({
			"texture": RoomScene.texture_of(BUBBLE_BACK + String(BUBBLES[mood]), BUBBLE),
			"region": Rect2(bubble, BUBBLE.size),
		})


# to: where standing feet are on the picture's grid, 0 for someone behind a desk.
# hat: drawn on the picture's grid too.
func _figure(person: LifeCharacter, me: bool, at: Vector2, grown: float, to: int, mouth: String,
		hat: String, clock: int) -> void:
	var look := Portrait.look(person, me)
	var svg := ""
	if to > 0:
		var end := (to - at.y) / grown
		var hip := 36.5 + (end - 36.5) * 0.5
		svg = '<rect x="6" y="36" width="24" height="%.1f" fill="%s"/>' % [hip - 36.0, look["coat"]]
		svg += '<path d="M8 %.1fh20v%.1fh-8v-%.1fh-4v%.1fh-8z" fill="%s"/>' % [hip, end - hip,
				(end - hip) * 0.75, (end - hip) * 0.75, LEGS]
	svg += Portrait.body_svg(look, mouth)
	if not hat.is_empty():
		svg += '<g transform="scale(%f) translate(%f %f)">%s</g>' % [1.0 / grown, -at.x, -at.y, hat]
	_layers.append({"texture": RoomScene.texture_of(svg, Rect2(Vector2(0, -8), FIGURE_SIZE)),
			"at": at, "scale": grown, "clock": clock * 1.3})


# The same children every year; nobody the player knows.
func _pupil(index: int) -> LifeCharacter:
	var pupil := LifeCharacter.new()
	pupil.id = index + 1
	pupil.first_name = "pupil"
	pupil.gender = "female" if index % 2 == 1 else "male"
	pupil.age = PUPIL_AGE
	return pupil


# My room's window, smaller and moved to the right wall.
func _window() -> String:
	var sky := RoomScene.sky_of(int(_info["season"]))
	var frame := Palette.frame.to_html(false)
	return ('<g transform="translate(122 0) scale(0.62)">'
			+ '<rect x="222" y="12" width="112" height="82" rx="3" fill="%s"/>' % sky[0]
			+ '<circle cx="314" cy="%d" r="%d" fill="%s"/>' % [sky[3], sky[4], sky[2]]
			+ RoomScene.city_svg(sky)
			+ '<rect x="218" y="8" width="120" height="90" rx="5" fill="none" stroke="#%s" stroke-width="5"/>' % frame
			+ '<path d="M278 10v86" stroke="#%s" stroke-width="3.5"/>' % frame
			+ '<rect x="214" y="93" width="128" height="7" rx="2" fill="#%s"/></g>' % frame)


func _lamp(x: int, color := "") -> String:
	if color.is_empty():
		color = "#" + Palette.primary.to_html(false)
	return ('<circle cx="%d" cy="26" r="40" fill="#F6D48A" opacity="%s"/>' % [x,
				"0.16" if Palette.dark else "0.35"]
			+ '<path d="M%d 0v14" stroke="#6B5A48" stroke-width="1.5"/>' % x
			+ '<path d="M%d 24l4-10h12l4 10z" fill="%s"/>' % [x - 10, color])


static func _desk(x: int, width: int) -> String:
	return DESK.format({"x": x, "w": width, "l": x + 6, "r": x + width - 11})
