class_name Flags
extends RefCounted
## Country flags from one atlas (built by tools/build_flag_atlas.gd).

const ATLAS := preload("res://assets/flags/flags.png")
const RECTS_PATH := "res://assets/flags/flags.json"
const GLOBE := preload("res://assets/icons/globe.svg")

static var _rects: Dictionary = {}
static var _size := Vector2.ZERO
static var _cache: Dictionary = {}


## The flag for a country id, or null when there is none.
static func texture(country_id: String) -> AtlasTexture:
	if _cache.has(country_id):
		return _cache[country_id]
	_load_rects()
	if not _rects.has(country_id):
		return null
	var at: Array = _rects[country_id]
	var flag := AtlasTexture.new()
	flag.atlas = ATLAS
	flag.region = Rect2(Vector2(float(at[0]), float(at[1])), _size)
	_cache[country_id] = flag
	return flag


## A rounded flag of design_w x design_h px with a faint outline. "" gives the globe badge
## that stands for anywhere. The result ignores the mouse.
static func icon(country_id: String, design_w: int, design_h: int) -> Control:
	var box := Control.new()
	box.custom_minimum_size = Vector2(Palette.px(design_w), Palette.px(design_h))
	box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var image := TextureRect.new()
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var frame := PanelContainer.new()
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if country_id.is_empty():
		frame.theme_type_variation = &"GlobeBadge"
		image.texture = GLOBE
		image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		image.custom_minimum_size = Vector2.ONE * Palette.px(16)
		image.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		image.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		image.modulate = Palette.surface
	else:
		frame.theme_type_variation = &"FlagClip"
		frame.clip_children = CanvasItem.CLIP_CHILDREN_ONLY  # rounds the flag's corners
		image.texture = texture(country_id)
		image.stretch_mode = TextureRect.STRETCH_SCALE
	frame.add_child(image)
	box.add_child(frame)
	frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if not country_id.is_empty():
		var outline := Panel.new()
		outline.theme_type_variation = &"FlagOutline"
		outline.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_child(outline)
		outline.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return box


static func _load_rects() -> void:
	if not _rects.is_empty():
		return
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(RECTS_PATH))
	var size: Array = data["size"]
	_size = Vector2(float(size[0]), float(size[1]))
	_rects = data["flags"]
