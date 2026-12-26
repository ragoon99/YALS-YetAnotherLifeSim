class_name MirrorPage
extends VBoxContainer
## The mirror among my things: me, and stickers to put on and to take off again.

const PICTURE := Vector2(372, 206)
const LEAST_HEIGHT := 130  # on short screens
const CORNER := 14.0
const RASTER := 3.0
const GLASS := Rect2(113, 15, 146, 168)
const ME := "translate(123.5 52) scale(1.25)"
const ME_SPOT := Transform2D(0.0, Vector2(1.25, 1.25), 0.0, Vector2(123.5, 52))
const EDGE := 3.4
const TABLE := "M-300 172H672V206H-300z"
const TABLE_EDGE := "M-300 172H672V177H-300z"
## Wall, table and its edge.
const LIGHT: Array[String] = ["#E4EAF0", "#C4AA90", "#D3BBA2"]
const DARK: Array[String] = ["#272E3C", "#4B4038", "#5A4D43"]
const PER_ROW := 5  # fewer with large text
const TILE_ROOM := 60  # a tile needs at least this much of the width
const TILE := Vector2(66, 62)
const HEAD_SIZE := 54.0
const HEAD_VIEW := [14, 4.5, 72]
const TOP_VIEW := [8, 47, 84]
const TILE_EDGE := 0.075  # of the picture's size
const DOT := 28.0
const EARNED := 150.0  # the picture of something I've just earned

var _on_wear: Callable
var _me := Glass.new()
var _look: Dictionary = {}
var _note := UiKit.label("", &"StoryText", true)
var _tabs: Dictionary = {}  # part -> Button
var _rows: Dictionary = {}  # part -> Control
var _tiles: Dictionary = {}  # "part_id" -> Tile
var _colours: Array[Dot] = []
var _colour_row := HFlowContainer.new()  # large text needs a second line
var _notes: Dictionary = {}  # part -> about what I have on there


## view: Wardrobe.view(). on_wear: takes a part and an id ("" and "" = surprise me), puts it on and
## returns [the new view, what I think of it].
func _init(view: Dictionary, on_wear: Callable) -> void:
	name = "MirrorPage"
	add_theme_constant_override("separation", Palette.px(10))
	_on_wear = on_wear
	_me.name = "Me"
	_me.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_me.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_me.accessibility_name = TextFormat.line("Me in the mirror")
	_me.custom_minimum_size.y = Palette.px(int(PICTURE.y))
	_me.resized.connect(func() -> void:
		if _me.size.y > 0.0:
			_me.room = _room(_me.size.x / _me.size.y)
			_me.queue_redraw())
	add_child(_me)
	var bar := UiKit.hbox(0)
	add_child(bar)
	var place := UiKit.vbox(0)
	add_child(place)
	var group := ButtonGroup.new()
	for part: Dictionary in view["parts"]:
		var id := String(part["id"])
		_tabs[id] = _tab(id, part["name"], group)
		bar.add_child(_tabs[id] as Button)
		_rows[id] = _row(id, part["options"] as Array)
		place.add_child(_rows[id] as Control)
	_fill_colours((view["colours"] as Array).size())
	_colour_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_colour_row.add_theme_constant_override("h_separation", 0)
	(_rows["cut"] as Control).add_child(_colour_row)
	_note.name = "MirrorNote"
	_note.custom_minimum_size.y = Palette.px(46)  # two lines, so a short one moves nothing
	_note.accessibility_live = AccessibilityServer.LIVE_POLITE
	add_child(_note)
	# Hair is the tallest: the others keep its height, so nothing below them moves.
	var hair := _rows["cut"] as Control
	hair.minimum_size_changed.connect(func() -> void:
		place.custom_minimum_size.y = hair.get_combined_minimum_size().y)
	_show(view)
	_open("cut")


## The sheet for something I've just earned: {"body", "buttons"}. on_wear: Callable()
## when I can't get to the mirror.
static func earned_sheet(id: String, on_wear: Callable, on_later: Callable) -> Dictionary:
	var piece := Outfit.piece(id)
	var earned: Dictionary = piece["earn"]
	var body := CollectionSheets.sheet_body(10)
	var picture := TextureRect.new()
	picture.texture = _picture(piece["slot"], {"id": id, "on": false, "mine": true}, {},
			{"coat": "", "wear": ""}, EARNED)
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	picture.custom_minimum_size.y = Palette.px(int(EARNED))
	body.add_child(picture)
	var title := UiKit.label(TextFormat.line(String(earned["title"])), &"StatValue", true)
	title.name = "SheetTitle"
	var why := UiKit.label(TextFormat.line("%s It's mine now, in this life and every other one.")
			% TextFormat.line(String(earned["why"])), &"Tagline", true)
	for label: Label in [title, why]:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		body.add_child(label)
	var chip := FunSheets.pills([{"kind": "positive", "text": TextFormat.line("New in my wardrobe")}])
	chip.alignment = FlowContainer.ALIGNMENT_CENTER
	body.add_child(chip)
	var buttons: Array[Button] = [_button("Later", TextFormat.line("Later"), &"ChoiceButton", on_later)]
	if on_wear.is_valid():
		buttons.append(_button("PutOn", TextFormat.line("Put it on"), &"PrimaryButton", on_wear))
		buttons[1].size_flags_stretch_ratio = 1.4
	return {"body": body, "buttons": buttons}


static func _button(id: String, text: String, look: StringName, on_press: Callable) -> Button:
	var button := CollectionSheets.pick_button(text, id, func(_pick: String) -> void: on_press.call(), look)
	button.name = id
	return button


func surprise() -> void:
	_wear("", "")


## Makes the picture as low as it has to be for the whole sheet to fit. share: how much of the
## screen body may take, place: where in it I'm shown.
func fit_in(body: Control, place: Control, share: float) -> void:
	if not is_visible_in_tree():
		return
	var others := body.get_combined_minimum_size().y - place.get_combined_minimum_size().y \
			+ get_combined_minimum_size().y - _me.custom_minimum_size.y
	_me.custom_minimum_size.y = clampf(floorf(get_viewport_rect().size.y * share - others),
			Palette.px(LEAST_HEIGHT), Palette.px(int(PICTURE.y)))


func _wear(part: String, id: String) -> void:
	var before := _look
	var after: Array = _on_wear.call(part, id)
	_show(after[0] as Dictionary)
	if part in ["glasses", "hat", "jewels"] and before.get(part, "") != _look.get(part, ""):
		_stick(part, before[part])
	_note.text = after[1]


# What I just put on is stuck on, or what I took off (old) peeled off.
func _stick(part: String, old: String) -> void:
	if Settings.reduce_motion:
		return
	var coming := not String(_look[part]).is_empty()
	var without := _look.duplicate()
	without[part] = ""
	var id := String(_look[part]) if coming else old
	var view: Array = Outfit.piece(id)["view"]
	var area := Rect2(float(view[0]), float(view[1]), float(view[2]), float(view[2])).grow(3.0)
	var art := StickerArt.new(EDGE)
	art.draw(Outfit.drawing(id))
	_me.stick(_in_glass(without) if coming else _me.me,
			StickerRoom.pair(art, area), area, coming)


func _open(part: String) -> void:
	for id: String in _rows:
		(_rows[id] as Control).visible = id == part
		(_tabs[id] as Button).set_pressed_no_signal(id == part)
		(_tabs[id] as Button).queue_redraw()
	var thought := String(_notes[part])
	_note.text = thought if not thought.is_empty() \
			else TextFormat.line("Tap a sticker to wear it. Tap it again to take it off.")


func _show(view: Dictionary) -> void:
	var player := view["player"] as LifeCharacter
	var stage_me: Dictionary = StickerSets.stage_data(Skins.for_age(player.age))["me"]
	_look = StickerRoom.my_look(player, stage_me)
	_me.me = _in_glass(_look)
	_me.queue_redraw()
	for part: Dictionary in view["parts"]:
		_notes[part["id"]] = part["note"]
		for option: Dictionary in part["options"]:
			(_tiles["%s_%s" % [part["id"], option["id"]]] as Tile).show_option(option,
					_picture(part["id"], option, _look, stage_me), part["id"] == "cut")
	var colours: Array = view["colours"]
	for i in colours.size():
		var colour: Dictionary = colours[i]
		var id := String(colour["id"])
		var natural := LifeCharacter.from_dict(player.to_dict())
		if id.is_empty():
			natural.outfit.erase("dye")
		else:
			natural.outfit["dye"] = id
		_colours[i].show_colour(id, colour["name"], StickerRoom.my_hair(natural,
				StickerRoom.look_of(natural)["hair"]), colour["on"])


func _tab(id: String, title: String, group: ButtonGroup) -> Button:
	var tab := Button.new()
	tab.name = "Part_" + id
	tab.theme_type_variation = &"TextButton"
	tab.add_theme_font_size_override("font_size", Palette.px(16))
	tab.text = title
	tab.toggle_mode = true
	tab.button_group = group
	tab.custom_minimum_size.y = Palette.px(48)
	tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tab.pressed.connect(_open.bind(id))
	tab.draw.connect(func() -> void:
		if tab.button_pressed:
			var words := tab.get_theme_font("font").get_string_size(tab.text,
					HORIZONTAL_ALIGNMENT_LEFT, -1, tab.get_theme_font_size("font_size")).x + Palette.px(12)
			tab.draw_rect(Rect2((tab.size.x - words) / 2.0, tab.size.y - Palette.px(5), words,
					Palette.px(3)), Palette.accent_text))
	return tab


func _row(part: String, options: Array) -> VBoxContainer:
	var row := UiKit.vbox(6)
	var grid := GridContainer.new()
	grid.columns = PER_ROW
	grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	grid.add_theme_constant_override("h_separation", 0)
	grid.add_theme_constant_override("v_separation", Palette.px(8))
	row.add_child(grid)
	row.resized.connect(func() -> void:
		grid.columns = clampi(int(row.size.x / Palette.px(TILE_ROOM)), 3, PER_ROW))
	for i in maxi(options.size(), PER_ROW):
		if i >= options.size():
			var empty := Control.new()  # so that a few aren't spread out
			empty.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			grid.add_child(empty)
			continue
		var id := String((options[i] as Dictionary)["id"])
		var tile := Tile.new()
		tile.name = "Wear_" + id
		tile.pressed.connect(_wear.bind(part, id))
		_tiles["%s_%s" % [part, id]] = tile
		grid.add_child(tile)
	return row


func _fill_colours(count: int) -> void:
	var title := UiKit.label(TextFormat.line("Colour"), &"Small")
	title.custom_minimum_size.x = Palette.px(52)
	title.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_colour_row.add_child(title)
	for i in count:
		var dot := Dot.new()
		dot.pressed.connect(func() -> void: _wear("dye", dot.id))
		_colours.append(dot)
		_colour_row.add_child(dot)


# The mirror and what stands around it. A lower picture shows more wall at the sides.
static func _room(ratio: float) -> Texture2D:
	var paint := DARK if Palette.dark else LIGHT
	var inside := StickerArt.new()
	inside.shape("M-300 0H672V206H-300z", paint[0])
	inside.shape(TABLE, paint[1])
	inside.shape(TABLE_EDGE, paint[2])
	inside.draw(Outfit.data()["mirror"] as Array)
	var all := StickerArt.new()
	var area := Rect2((PICTURE.x - PICTURE.y * ratio) / 2.0, 0, PICTURE.y * ratio, PICTURE.y)
	# The parts' names must differ between the pictures.
	all.picture(StickerArt.box(area.position.x, 0, area.size.x, area.size.y, CORNER),
			inside.svg().replace('id="c', 'id="in').replace("url(#c", "url(#in"))
	return RoomScene.texture_of(all.svg(), area, RASTER, true)


# Me, as far as the glass shows me.
static func _in_glass(look: Dictionary) -> Texture2D:
	var me := StickerArt.new(EDGE)
	me.open(ME)
	me.person(look, "happy", true)
	me.close()
	var all := StickerArt.new()
	all.picture(Outfit.data()["glass"], '<g opacity=".2" transform="translate(0 1.6)">%s</g>%s' % [
			me.edge_svg().replace("#FFFFFF", "#22304D"), me.svg()])
	return RoomScene.texture_of(all.svg(), GLASS, RASTER, true)


# A sticker to take, the grey shape it leaves when I have it on, or a pale one if it isn't mine.
static func _picture(part: String, option: Dictionary, look: Dictionary,
		stage_me: Dictionary, tall := TILE.y) -> Texture2D:
	var id := String(option["id"])
	var view: Array = HEAD_VIEW if part == "cut" else TOP_VIEW if part == "top" \
			else Outfit.piece(id)["view"]
	var side := float(view[2])
	var art := StickerArt.new(side * TILE_EDGE)
	match part:
		"cut":
			var head := look.duplicate()
			head["style"] = id
			art.head(head)
		"top":
			var clothes := StickerRoom.top_of(id, stage_me)
			art.top(clothes["coat"], "hood" if clothes["wear"] == "hoodie" else clothes["wear"])
		_:
			art.draw(Outfit.drawing(id))
	var svg := ""
	if part != "cut" and (option["on"] or not option["mine"]):
		var shade := Palette.track if option["on"] else Palette.border
		svg = art.edge_svg().replace("#FFFFFF", "#" + shade.to_html(false))
	else:
		svg = '<g opacity=".2" transform="translate(0 %.2f)">%s</g>%s' % [side * 0.028,
				art.edge_svg().replace("#FFFFFF", "#22304D"), art.svg()]
	var area := Rect2(float(view[0]), float(view[1]), side, side).grow(side * Tile.MARGIN)
	return RoomScene.texture_of(svg, area, RASTER * tall / side, true)


## The picture with me in it. A piece can be on its way on or off, over me without it.
class Glass extends Control:
	const ON_SECONDS := 0.55
	const OFF_SECONDS := 0.4

	var room: Texture2D
	var me: Texture2D
	var _without: Texture2D
	var _piece: Array[Texture2D] = []
	var _area := Rect2()
	var _stuck := 0.0
	var _tween: Tween

	func stick(without: Texture2D, piece: Array[Texture2D], area: Rect2, coming: bool) -> void:
		_without = without
		_piece = piece
		_area = area
		if _tween != null:
			_tween.kill()
		_tween = create_tween()
		_tween.tween_method(_bend, 0.0 if coming else 1.0, 1.0 if coming else 0.0,
				ON_SECONDS if coming else OFF_SECONDS).set_trans(Tween.TRANS_SINE)
		_tween.tween_callback(func() -> void:
			_piece = []
			queue_redraw())

	func _bend(stuck: float) -> void:
		_stuck = stuck
		queue_redraw()

	func _draw() -> void:
		if room == null:
			return
		draw_texture_rect(room, Rect2(Vector2.ZERO, size), false)
		var zoom := size.y / PICTURE.y
		draw_set_transform_matrix(Transform2D(0.0, Vector2.ONE * zoom, 0.0,
				Vector2((size.x - PICTURE.x * zoom) / 2.0, 0)))
		draw_texture_rect(me if _piece.is_empty() else _without, GLASS, false)
		if not _piece.is_empty():
			var peel := StickerRoom.bend(_stuck, _area.size * ME_SPOT.get_scale())
			peel.add(_piece, _area, ME_SPOT)
			peel.draw_front(self, StickerRoom.SHADOW, StickerRoom.SHADOW_FALL)
			peel.draw_back(self)
		draw_set_transform_matrix(Transform2D.IDENTITY)


## A sticker to tap, with its name and whether it's mine.
class Tile extends Button:
	const MARGIN := 0.08  # the picture reaches over its place by this much

	var _texture: Texture2D
	var _side := TILE.y
	var _gap := Control.new()
	var _title := UiKit.label("", &"Small")
	var _state := UiKit.label("", &"Small")

	func _init() -> void:
		flat = true
		mouse_filter = Control.MOUSE_FILTER_PASS
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		custom_minimum_size.x = Palette.px(48)
		for style: String in ["normal", "hover", "pressed", "hover_pressed"]:
			add_theme_stylebox_override(style, StyleBoxEmpty.new())
		var words := UiKit.vbox(0)
		words.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
		for part: Control in [_gap, _title, _state]:
			words.add_child(part)
		for label: Label in [_title, _state]:
			label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		add_child(words)
		words.minimum_size_changed.connect(func() -> void:
			custom_minimum_size.y = words.get_combined_minimum_size().y)

	## is_hair: always free, so it only shows which one I have.
	func show_option(option: Dictionary, picture: Texture2D, is_hair: bool) -> void:
		_texture = picture
		_side = HEAD_SIZE if is_hair else TILE.y
		_gap.custom_minimum_size.y = Palette.px(int(_side) + 7)
		var on := bool(option["on"])
		_title.text = option["name"]
		_title.theme_type_variation = &"LinkLabel" if on and is_hair \
				else &"StatLabel" if option["mine"] else &"CapsMuted"
		_state.visible = not is_hair
		_state.text = TextFormat.line("On me") if on else TextFormat.line("Not yet") \
				if not option["mine"] else TextFormat.line("Mine") if option["special"] \
				else TextFormat.line("Free")
		_state.theme_type_variation = &"LinkLabel" if on \
				else &"HintGood" if option["special"] and option["mine"] else &"Small"
		accessibility_name = "%s, %s" % [_title.text, TextFormat.line("On me") if on else _state.text]
		queue_redraw()

	func _draw() -> void:
		var place := _side * (1.0 + 2.0 * MARGIN) * Palette.SCALE
		var middle := Vector2(size.x / 2.0, _side / 2.0 * Palette.SCALE)
		draw_texture_rect(_texture, Rect2(middle - Vector2.ONE * place / 2.0, Vector2.ONE * place), false)


## A hair colour to tap, ringed when I have it.
class Dot extends Button:
	var id := ""
	var _colour := Color.WHITE

	func _init() -> void:
		flat = true
		toggle_mode = true
		custom_minimum_size = Vector2.ONE * Palette.px(48)
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		for style: String in ["normal", "hover", "pressed", "hover_pressed"]:
			add_theme_stylebox_override(style, StyleBoxEmpty.new())

	func show_colour(colour_id: String, title: String, colour: String, on: bool) -> void:
		id = colour_id
		name = "Dye_" + (id if not id.is_empty() else "own")
		accessibility_name = title
		_colour = Color(colour)
		set_pressed_no_signal(on)
		queue_redraw()

	func _draw() -> void:
		var radius := DOT / 2.0 * Palette.SCALE
		draw_circle(size / 2.0, radius, _colour, true, -1.0, true)
		if button_pressed:
			draw_circle(size / 2.0, radius + 4.2 * Palette.SCALE, Palette.accent_text, false,
					2.5 * Palette.SCALE, true)
		elif Palette.dark:
			draw_circle(size / 2.0, radius, Palette.control, false, Palette.SCALE, true)
