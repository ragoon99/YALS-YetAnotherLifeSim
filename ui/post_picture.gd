class_name PostPicture
extends Control
## The picture of a post: whoever or whatever it's about in front of a plain sky. A pet wears its
## raincoat, and people are cut off by the edge of the picture.

const ART := 92  # design px
const FACE := 96
const PET := 88
const COAT := Color("#F2C65A")
const ZIP := Color("#C4922C")
const RAIN := Color(1, 1, 1, 0.75)
## [sky, ground] by style.
const SKIES := {
	"warm": [Color("#F6DFC0"), Color("#E2B98C")],
	"craft": [Color("#CFE3D2"), Color("#93B99C")],
	"bold": [Color("#F2CFCB"), Color("#D39A97")],
	"smart": [Color("#D6DAEE"), Color("#A3ABD0")],
	"rant": [Color("#C9CFDA"), Color("#8E98AA")],
	"look": [Color("#F0D3E1"), Color("#CB9BB6")],
}
const WET: Array[Color] = [Color("#BCD3E6"), Color("#8FA6BB")]
const HORIZON := 0.62

var _sky: Color
var _ground: Color
var _is_wet := false
var _has_coat := false


func _init(state: GameState, shown: Dictionary, design_height: int) -> void:
	custom_minimum_size.y = Palette.px(design_height)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var idea := state.social_data.get_idea(shown["idea"])
	var about := state.find_relation(int(shown["person"]))
	_has_coat = idea.get("year", "") == "pet"
	_is_wet = _has_coat or idea.get("trend", "") == "rain"
	var sky: Array = WET if _is_wet else SKIES[idea["style"]]
	_sky = sky[0]
	_ground = sky[1]
	var row := UiKit.hbox(0)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(row)
	if about != null and about.person.age >= Social.COMMENT_AGE:
		var mood := "happy" if shown["good"] else "calm"
		if idea["year"] != "birthday":
			row.add_child(_at_edge(Portrait.cut(state.player, FACE, true, mood)))
		row.add_child(_at_edge(Portrait.cut(about.person, FACE, false, mood)))
	else:
		var size_of := PET if _has_coat else ART
		var art := IconSticker.rect(shown["icon"], size_of)
		art.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(art)
		if _has_coat:
			row.offset_bottom = -Palette.px(18)


static func _at_edge(face: Control) -> Control:
	face.size_flags_vertical = Control.SIZE_SHRINK_END
	return face


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), _sky)
	var edge := size.y * HORIZON
	draw_rect(Rect2(0, edge, size.x, size.y - edge), _ground)
	if _is_wet:
		for i in 14:
			var at := Vector2(size.x * fmod(0.07 + i * 0.236, 1.0), size.y * fmod(0.08 + i * 0.37, 0.9))
			draw_line(at, at + Vector2(-Palette.px(2), Palette.px(9)), RAIN, Palette.px(2), true)
	if _has_coat:
		var wide := float(Palette.px(84))
		var top := size.y * 0.72
		var coat := StyleBoxFlat.new()
		coat.bg_color = COAT
		coat.corner_radius_top_left = Palette.px(34)
		coat.corner_radius_top_right = Palette.px(34)
		draw_style_box(coat, Rect2((size.x - wide) / 2.0, top, wide, size.y - top))
		draw_line(Vector2(size.x / 2.0, top), Vector2(size.x / 2.0, size.y), ZIP, Palette.px(3))
