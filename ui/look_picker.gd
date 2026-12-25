class_name LookPicker
extends VBoxContainer
## "My look" on the custom life form: skin, hair and cut to pick, and what comes of it: me grown
## up, with my parents behind me.

const PICTURE := Vector2(112, 146)
const LEAST_WIDTH := 92  # of the picture, beside the rows
const LABEL_WIDTH := 30
const RASTER := 3.5
const CORNER := 14.0
const BACKGROUND := "#E4EAF0"
const MARK := Vector2(48, 48)
const DOT := 28.0
const HEAD := Rect2(18, 4, 64, 72)  # on the grid of StickerArt.person
const HEAD_SIZE := Vector2(34, 38)
const _COATS: Array[String] = ["#CB7059", "#74AE93", "#5C86BC"]  # mother, father, me
const _SPOTS: Array[String] = ["translate(-8 3) scale(.7)", "translate(50 3) scale(.7)",
		"translate(6 45)"]

var _look := {}
var _gender := "female"
var _picture := TextureRect.new()
var _skins: Array[Mark] = []
var _hairs: Array[Mark] = []
var _cuts: Array[Mark] = []
var _cut_row: HBoxContainer


func _init() -> void:
	add_theme_constant_override("separation", Palette.px(8))
	add_child(UiKit.label(TextFormat.line("My look"), &"SectionLabel"))
	var body := HFlowContainer.new()  # with large text the picture goes above the rows
	body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for gap: String in ["h_separation", "v_separation"]:
		body.add_theme_constant_override(gap, Palette.px(6))
	add_child(body)
	_picture.custom_minimum_size = Vector2(LEAST_WIDTH, PICTURE.y) * Palette.SCALE
	_picture.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_picture.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_picture.accessibility_name = TextFormat.line("Me when I grow up, with my parents behind me")
	body.add_child(_picture)
	var rows := UiKit.vbox(0)
	rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_child(rows)
	var skin_row := _row(rows, TextFormat.line("Skin"))
	var skin_names: Array[String] = [TextFormat.line("Fair skin"), TextFormat.line("Light brown skin"),
			TextFormat.line("Brown skin"), TextFormat.line("Dark brown skin"),
			TextFormat.line("Deep brown skin")]
	for i in Looks.SKINS:
		_skins.append(_mark(skin_row, skin_names[i], _change.bind("skin", i)))
	var hair_row := _row(rows, TextFormat.line("Hair"))
	var hair_names := {"brown": TextFormat.line("Brown hair"), "black": TextFormat.line("Black hair"),
			"ginger": TextFormat.line("Ginger hair"), "blonde": TextFormat.line("Blonde hair"),
			"dark": TextFormat.line("Dark brown hair")}
	for hair in Looks.HAIRS:
		_hairs.append(_mark(hair_row, hair_names[hair], _change.bind("hair", hair)))
	_cut_row = _row(rows, TextFormat.line("Cut"))


## look: see Looks. gender decides which cuts there are.
func show_look(look: Dictionary, gender: String) -> void:
	_gender = gender
	_look = FamilyLooks.with_cut(look, FamilyLooks.cut_for(look, gender))
	for mark in _cuts:
		_cut_row.remove_child(mark)
		mark.queue_free()
	_cuts.clear()
	for cut: String in FamilyLooks.CUTS[gender]:
		_cuts.append(_mark(_cut_row, cut_name(cut), _change.bind("cut", cut)))
	_refresh()


func get_look() -> Dictionary:
	return _look


static func cut_name(cut: String) -> String:
	match cut:
		"bob":
			return TextFormat.line("Bob")
		"long":
			return TextFormat.line("Long")
		"waves":
			return TextFormat.line("Waves")
		"curls":
			return TextFormat.line("Curls")
		"braids":
			return TextFormat.line("Braids")
		"crop":
			return TextFormat.line("Very short")
		"afro":
			return TextFormat.line("Afro")
	return TextFormat.line("Short")


func _change(key: String, value: Variant) -> void:
	if key == "cut":
		_look = FamilyLooks.with_cut(_look, value)
	else:
		_look[key] = value
	_refresh()


func _refresh() -> void:
	for i in _skins.size():
		_skins[i].show_colour(StickerArt.SKINS[i], _look["skin"] == i)
	for i in _hairs.size():
		var hair := Looks.HAIRS[i]
		_hairs[i].show_colour(StickerArt.HAIRS[hair] as String, _look["hair"] == hair)
	var cuts: Array = FamilyLooks.CUTS[_gender]
	for i in _cuts.size():
		var art := StickerArt.new(3.0 if Palette.dark else 0.0)  # dark hair on dark paper
		art.head(_drawn(FamilyLooks.with_cut(_look, cuts[i]), _gender, ""))
		_cuts[i].show_head(_texture(art.svg(), HEAD, RASTER * HEAD_SIZE.x / HEAD.size.x),
				_look["cut"] == cuts[i])
	_picture.texture = _texture(_family_svg(), Rect2(Vector2.ZERO, PICTURE), RASTER)


# Each of us is a sticker of our own, one in front of the other, within rounded corners.
func _family_svg() -> String:
	var folks := FamilyLooks.parents(_look)
	folks.append(_look)
	var genders: Array[String] = ["female", "male", _gender]
	var frame := StickerArt.box(0, 0, PICTURE.x, PICTURE.y, CORNER)
	var svg := ""
	for i in folks.size():
		var art := StickerArt.new(4.6)
		art.open(_SPOTS[i])
		if i < 2:  # a longer body: only I end at the picture's edge
			art.shape("M12 105H88V230H12z", _COATS[i])
			art.shape("M64 105H88V230H64z", StickerArt.mix(_COATS[i], StickerArt.SHADE, 0.2), true)
		var look := _drawn(folks[i], genders[i], _COATS[i])
		look["wear"] = "shirt" if i == 2 else "plain"
		art.person(look, "happy", true)
		art.close()
		# The parts' names must differ between the three.
		svg += art.svg().replace('id="c', 'id="c%d_' % i).replace("url(#c", "url(#c%d_" % i)
	var all := StickerArt.new()
	all.shape(frame, "#" + Palette.surface_alt.to_html(false) if Palette.dark else BACKGROUND)
	all.picture(frame, svg)
	return all.svg()


static func _drawn(look: Dictionary, gender: String, coat: String) -> Dictionary:
	return {"face": "grown" if gender == "female" else "man", "style": look["cut"],
			"skin": StickerArt.SKINS[int(look["skin"])], "hair": StickerArt.HAIRS[look["hair"]],
			"coat": coat, "glasses": false, "old": false, "wear": ""}


static func _texture(svg: String, area: Rect2, raster: float) -> Texture2D:
	var image := Image.new()
	image.load_svg_from_string(
			'<svg xmlns="http://www.w3.org/2000/svg" width="%s" height="%s" viewBox="%s %s %s %s">%s</svg>' % [
			area.size.x, area.size.y, area.position.x, area.position.y, area.size.x, area.size.y, svg],
			raster)
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)


static func _row(rows: VBoxContainer, title: String) -> HBoxContainer:
	var row := UiKit.hbox(0)
	var name_label := UiKit.label(title, &"Small")
	name_label.custom_minimum_size.x = Palette.px(LABEL_WIDTH)
	name_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(name_label)
	rows.add_child(row)
	return row


static func _mark(row: HBoxContainer, title: String, pressed: Callable) -> Mark:
	var mark := Mark.new()
	mark.accessibility_name = title
	mark.tooltip_text = title
	mark.pressed.connect(pressed)
	row.add_child(mark)
	return mark


## A colour or a cut to tap, ringed when it's mine.
class Mark extends Button:
	var _colour := ""
	var _head: Texture2D

	func _init() -> void:
		flat = true
		toggle_mode = true
		custom_minimum_size = MARK * Palette.SCALE
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		for state: String in ["normal", "hover", "pressed", "hover_pressed"]:
			add_theme_stylebox_override(state, StyleBoxEmpty.new())

	func show_colour(colour: String, on: bool) -> void:
		_colour = colour
		_show(on)

	func show_head(head: Texture2D, on: bool) -> void:
		_head = head
		_show(on)

	func _show(on: bool) -> void:
		set_pressed_no_signal(on)
		queue_redraw()

	func _draw() -> void:
		var middle := size / 2.0
		var pen := 2.5 * Palette.SCALE
		if _head == null:
			var radius := DOT / 2.0 * Palette.SCALE
			draw_circle(middle, radius, Color(_colour), true, -1.0, true)
			if button_pressed:
				draw_circle(middle, radius + 4.2 * Palette.SCALE, Palette.accent_text, false, pen, true)
			elif Palette.dark:
				draw_circle(middle, radius, Palette.control, false, Palette.SCALE, true)
			return
		var place := HEAD_SIZE * Palette.SCALE
		draw_texture_rect(_head, Rect2(middle - place / 2.0, place), false)
		if button_pressed:
			var ring := StyleBoxFlat.new()
			ring.draw_center = false
			ring.border_color = Palette.accent_text
			ring.set_border_width_all(roundi(pen))
			ring.set_corner_radius_all(Palette.px(12))
			var box := Vector2(minf(42.0 * Palette.SCALE, size.x), 45.0 * Palette.SCALE)
			draw_style_box(ring, Rect2(middle - box / 2.0, box))
