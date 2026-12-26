class_name Paper
extends Control
## The journal page behind every screen: the skin's paper colour and pattern, yellowing with
## age. Fills the whole display, under the notch and the system bars too (see SafeArea).

## Pattern tiles are drawn at 4 px per design px.
const TILE_SCALE := 4.0
const DIR := "res://assets/paper/%s.svg"
const MARGIN_RULE := Color("#F0D2CB")
const MARGIN_X := 10.5
## Design px: the rounded top corners of a bottom sheet, kept clear of the pattern.
const SHEET_RADIUS := 22

# Kept here: a draw command doesn't hold on to its texture, and a freed one paints white.
static var _tiles: Dictionary = {}
static var _vignette: GradientTexture2D

## 0 (new page) to 1 (a hundred years old).
var wear := 0.0:
	set(value):
		wear = clampf(value, 0.0, 1.0)
		queue_redraw()


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	set_anchors_preset(Control.PRESET_FULL_RECT)


func _draw() -> void:
	draw_page(self, Rect2(Vector2.ZERO, size))
	if wear > 0.0:
		var stain := Color(0, 0, 0, 0.12 * wear) if Palette.dark \
				else Color(0.84, 0.71, 0.43, 0.10 * wear)
		draw_rect(Rect2(Vector2.ZERO, size), stain)
		var edges := Color(0, 0, 0, 0.35 * wear) if Palette.dark \
				else Color(0.55, 0.39, 0.16, 0.22 * wear)
		draw_texture_rect(_edges(), Rect2(Vector2.ZERO, size), false, edges)


# Clear in the middle, solid in the corners; tinted where it's drawn.
static func _edges() -> Texture2D:
	if _vignette == null:
		var gradient := Gradient.new()
		gradient.offsets = PackedFloat32Array([0.55, 1.0])
		gradient.colors = PackedColorArray([Color(1, 1, 1, 0), Color.WHITE])
		_vignette = GradientTexture2D.new()
		_vignette.gradient = gradient
		_vignette.fill = GradientTexture2D.FILL_RADIAL
		_vignette.fill_from = Vector2(0.5, 0.45)
		_vignette.fill_to = Vector2(1.0, 1.0)
		_vignette.width = 128
		_vignette.height = 256
	return _vignette



## Draws the paper's pattern on a bottom sheet's panel, down to the display's bottom edge. Ruled
## paper stays blank there: its lines would run through the words.
static func cover_sheet(panel: PanelContainer) -> void:
	panel.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	for child in panel.get_children():
		(child as CanvasItem).texture_repeat = CanvasItem.TEXTURE_REPEAT_DISABLED
	panel.draw.connect(_draw_sheet.bind(panel))


static func _draw_sheet(panel: PanelContainer) -> void:
	if Palette.paper == "ruled":
		return
	var radius := float(Palette.px(SHEET_RADIUS))
	var bottom := panel.size.y + float(SafeArea.current["bottom"])
	_draw_pattern(panel, Rect2(radius, 0, panel.size.x - 2.0 * radius, radius))
	_draw_pattern(panel, Rect2(0, radius, panel.size.x, bottom - radius))


## Paints the current paper into rect on any canvas item with texture repeat enabled.
static func draw_page(item: CanvasItem, rect: Rect2, fill := true) -> void:
	if fill:
		item.draw_rect(rect, Palette.bg)
	_draw_pattern(item, rect)
	if Palette.paper == "ruled":
		var x := float(Palette.px(MARGIN_X))
		item.draw_line(rect.position + Vector2(x, 0), Vector2(rect.position.x + x, rect.end.y),
				MARGIN_RULE, 2.0)


# Lined up with the item's origin, so neighbouring rects join.
static func _draw_pattern(item: CanvasItem, rect: Rect2) -> void:
	if not _tiles.has(Palette.paper):
		_tiles[Palette.paper] = load(DIR % Palette.paper)
	var scale := TILE_SCALE / Palette.SCALE
	item.draw_texture_rect_region(_tiles[Palette.paper] as Texture2D, rect,
			Rect2(rect.position * scale, rect.size * scale))
