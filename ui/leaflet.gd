class_name Leaflet
extends Control
## A risky coin's leaflet, a little crooked, with what I wrote under each of its claims.

const TILT := -0.8  # degrees
const MARGIN := Vector2(4, 4)
const ARROW := Vector2(20, 18)

var _paper: PanelContainer


## view: from WildMarket.leaflet().
func _init(view: Dictionary) -> void:
	name = "Leaflet"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_paper = PanelContainer.new()
	_paper.theme_type_variation = &"Leaflet"
	_paper.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_paper)
	var box := UiKit.vbox(8)
	_paper.add_child(box)
	var title := UiKit.label(view["title"], &"LeafletTitle", true)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)
	for claim: Dictionary in view["claims"]:
		var pair := UiKit.vbox(1)
		pair.add_child(UiKit.label(claim["says"], &"LeafletClaim", true))
		var row := UiKit.hbox(6)
		row.add_child(PenArrow.new())
		var note := UiKit.label(claim["note"], &"PenNote", true)
		note.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(note)
		pair.add_child(row)
		box.add_child(pair)
	resized.connect(_fit)
	_paper.minimum_size_changed.connect(_fit)


func _ready() -> void:
	_fit()


# A container would undo the tilt, so the paper is placed by hand.
func _fit() -> void:
	var margin := MARGIN * Palette.SCALE
	var wide := size.x - 2.0 * margin.x
	if wide <= 0.0:
		return
	_paper.size.x = wide
	var tall := _paper.get_combined_minimum_size().y
	_paper.size = Vector2(wide, tall)
	_paper.position = margin
	_paper.pivot_offset = _paper.size / 2.0
	_paper.rotation_degrees = TILT
	custom_minimum_size.y = tall + 2.0 * margin.y


## A hand-drawn arrow from the claim to my note.
class PenArrow:
	extends Control

	func _init() -> void:
		custom_minimum_size = ARROW * Palette.SCALE
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var curve := Curve2D.new()
		curve.add_point(Vector2(3, 3), Vector2.ZERO, Vector2(0, 7))
		curve.add_point(Vector2(16, 12), Vector2(-9, 0))
		var stem := curve.tessellate()
		for i in stem.size():
			stem[i] *= Palette.SCALE
		var width := Palette.px(1.6)
		draw_polyline(stem, Palette.accent_text, width, true)
		draw_polyline(PackedVector2Array([Vector2(12, 8) * Palette.SCALE,
				Vector2(16, 12) * Palette.SCALE, Vector2(12, 16) * Palette.SCALE]),
				Palette.accent_text, width, true)
