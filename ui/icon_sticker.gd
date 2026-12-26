class_name IconSticker
extends RefCounted
## An icon as a sticker: the picture with a white edge around it.

## The width of the edge, as a share of the icon's.
const EDGE := 0.045
const STEPS := 20  # copies of the shape that make the edge round
const MAX_CACHE := 24

static var _cache: Dictionary = {}  # icon -> [sticker, its white shape]


## [the sticker, its white shape alone], for StickerPeel and a shadow. Both are larger than the
## icon by the edge on every side.
static func pair(icon: String) -> Array[Texture2D]:
	if not _cache.has(icon):
		if _cache.size() >= MAX_CACHE:
			_cache.erase(_cache.keys()[0])
		_cache[icon] = _make(icon)
	var made: Array[Texture2D] = _cache[icon]
	return made


## How much larger than the icon its sticker is.
static func grown() -> float:
	return 1.0 + 2.0 * EDGE


static func _make(icon: String) -> Array[Texture2D]:
	var picture := Icons.art(icon).get_image()
	if picture.is_compressed():
		picture.decompress()
	picture.clear_mipmaps()
	picture.convert(Image.FORMAT_RGBA8)
	var pad := roundi(picture.get_width() * EDGE)
	var all := Rect2i(Vector2i.ZERO, picture.get_size())
	var paper := Image.create_empty(all.size.x, all.size.y, false, Image.FORMAT_RGBA8)
	paper.fill(Color.WHITE)
	var white := Image.create_empty(all.size.x + 2 * pad, all.size.y + 2 * pad, false,
			Image.FORMAT_RGBA8)
	white.fill(Color(1, 1, 1, 0))  # clear, but white, or the edge would darken when drawn smaller
	for i in STEPS:
		var to := Vector2.from_angle(TAU * i / STEPS) * pad
		white.blend_rect_mask(paper, picture, all, Vector2i(to.round()) + Vector2i.ONE * pad)
	white.blend_rect_mask(paper, picture, all, Vector2i.ONE * pad)
	var sticker := white.duplicate() as Image
	sticker.blend_rect(picture, all, Vector2i.ONE * pad)
	white.generate_mipmaps()
	sticker.generate_mipmaps()
	return [ImageTexture.create_from_image(sticker), ImageTexture.create_from_image(white)]
