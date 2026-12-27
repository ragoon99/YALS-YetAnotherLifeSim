class_name PastimeSheets
extends RefCounted
## What parties, the diary, the time capsule and the fortune teller put on their sheets (see
## FunSheets for the sheet itself).

const FACE := 42
const FACES := 5
const FACE_OVERLAP := 12
const ROW_PICTURE := 30
const TILE_HEIGHT := 88
const TILE_PICTURE := 32
const BIG_CARD := Vector2(104, 150)
const SMALL_CARD := Vector2(78, 112)


## The parts of an event or a result made in core (see Pastimes.view): "rows", "chips", a diary's
## "paper" or a "page" with "text".
static func parts(body: Array) -> Array[Control]:
	var out: Array[Control] = []
	for part: Dictionary in body:
		if part.has("rows"):
			out.append(rows(part["rows"]))
		elif part.has("chips"):
			var chips: Array[Dictionary] = []
			chips.assign(part["chips"])
			out.append(FunSheets.pills(chips))
		elif part.has("paper"):
			out.append(DiaryPaper.new(part["paper"], part["text"]))
		else:
			out.append(page(part["page"], part["text"]))
	return out


## Things with what became of them: [{"icon", "name", "line"}].
static func rows(things: Array) -> VBoxContainer:
	var column := UiKit.vbox(8)
	column.name = "Things"
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for thing: Dictionary in things:
		if column.get_child_count() > 0:
			column.add_child(_rule())
		var row := UiKit.hbox(12)
		row.add_child(Icons.art_slot(thing["icon"], ROW_PICTURE, ROW_PICTURE))
		var words := UiKit.vbox(1)
		words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		words.add_child(UiKit.label(thing["name"], &"RowTitle", true))
		words.add_child(UiKit.label(thing["line"], &"Small", true))
		row.add_child(words)
		column.add_child(row)
	return column


static func _rule() -> ColorRect:
	var line := ColorRect.new()
	line.color = Palette.border
	line.custom_minimum_size.y = Palette.px(1)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return line


# Parties --------------------------------------------------------------------------------------

## The faces of who came, and "9 of 12 came".
static func faces(state: GameState, came: Array, of: int) -> HBoxContainer:
	var row := UiKit.hbox(8)
	row.name = "Faces"
	var crowd := HBoxContainer.new()
	crowd.mouse_filter = Control.MOUSE_FILTER_IGNORE
	crowd.add_theme_constant_override("separation", -Palette.px(FACE_OVERLAP))
	var shown := 0
	for id: int in came:
		var r := state.find_relation(id)
		if r != null and shown < FACES:
			crowd.add_child(Portrait.rect(r.person, FACE))
			shown += 1
	row.add_child(crowd)
	if came.size() > shown:
		var more := UiKit.label("+%d" % (came.size() - shown), &"StatLabel")
		more.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(more)
	var count := UiKit.label(TextFormat.line("%d of %d came") % [came.size(), of], &"Small")
	count.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	count.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	count.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(count)
	return row


# The diary ------------------------------------------------------------------------------------

## This year's page.
static func diary(state: GameState) -> DiaryPaper:
	var newest: Dictionary = state.leisure.diary[-1]
	return DiaryPaper.new(TextFormat.line("At %d") % newest["age"],
			QuietTime.page_text(state.pastime_data, newest))


## The pages before it, newest first; [] without any.
static func earlier_pages(state: GameState) -> Array[Control]:
	var pages := state.leisure.diary
	var data := state.pastime_data
	var out: Array[Control] = []
	if pages.size() > 1:
		out.append(UiKit.section(TextFormat.line("Earlier pages")))
	for i in range(pages.size() - 2, -1, -1):
		out.append(page(TextFormat.line("At %d") % pages[i]["age"],
				QuietTime.page_text(data, pages[i])))
	return out


static func page(head: String, text: String) -> HBoxContainer:
	var row := UiKit.hbox(12)
	var when := UiKit.label(head, &"StatLabel")
	when.add_theme_color_override("font_color", Palette.muted)
	when.custom_minimum_size.x = Palette.px(44)
	when.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	row.add_child(when)
	var words := UiKit.label(text, &"DiaryPage", true)
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(words)
	return row


## "3 pages so far. One has soup on it."
static func pages_line(count: int) -> String:
	if count == 1:
		return TextFormat.line("The first page. No soup on it yet.")
	return TextFormat.line("%d pages so far. One has soup on it.") % count


# The time capsule -----------------------------------------------------------------------------

## What goes in and for how long. picked: thing ids; on_thing gets the tapped id, on_years the years.
static func packing(state: GameState, picked: Array[String], years: int, on_thing: Callable,
		on_years: Callable) -> Array[Control]:
	var head := OptionSheets.heading(TextFormat.line("What goes in?"),
			TextFormat.line("%d of %d") % [picked.size(), TimeCapsule.THINGS])
	var grid := GridContainer.new()
	grid.name = "CapsuleTiles"
	grid.columns = 3
	grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for gap: String in ["h_separation", "v_separation"]:
		grid.add_theme_constant_override(gap, Palette.px(6))
	for thing in TimeCapsule.things(state):
		var on := String(thing["id"]) in picked
		var tile := _tile(thing, on, picked.size() >= TimeCapsule.THINGS and not on)
		tile.pressed.connect(on_thing.bind(String(thing["id"])))
		grid.add_child(tile)
	var bar := PanelContainer.new()
	bar.theme_type_variation = &"SegmentBar"
	var row := UiKit.hbox(4)
	row.name = "Years"
	var group := ButtonGroup.new()
	for choice in TimeCapsule.YEARS:
		var button := Button.new()
		button.theme_type_variation = &"SegmentButton"
		button.toggle_mode = true
		button.button_group = group
		button.button_pressed = choice == years
		button.text = TextFormat.line("%d years") % choice
		button.custom_minimum_size.y = Palette.px(48)
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.pressed.connect(on_years.bind(choice))
		row.add_child(button)
	bar.add_child(row)
	return [head, grid, UiKit.section(TextFormat.line("When do we open it?")), bar]


static func _tile(thing: Dictionary, on: bool, full: bool) -> Button:
	var button := Button.new()
	button.name = "Tile_" + String(thing["id"])
	button.toggle_mode = true
	button.disabled = full
	button.accessibility_name = thing["name"]
	button.custom_minimum_size.y = Palette.px(TILE_HEIGHT)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	PickRing.dress(button, on)
	button.add_theme_stylebox_override("disabled", PickRing.box(false, 0))
	var column := UiKit.vbox(4)
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE,
			Palette.px(4))
	var picture := Icons.art_slot(thing["icon"], TILE_PICTURE, TILE_PICTURE)
	if full:
		picture.modulate.a = OptionSheets.FADE
	column.add_child(picture)
	var name := UiKit.label(thing["name"], &"TileName", true)
	name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name.add_theme_color_override("font_color", Palette.accent_text if on
			else Palette.muted if full else Palette.ink)
	column.add_child(name)
	button.add_child(column)
	return button


## The one big button of a sheet, maybe with a line under it.
static func main_button(text: String, fact := "") -> Array[Control]:
	var button := Button.new()
	button.name = "MainButton"
	button.theme_type_variation = &"PrimaryButton"
	button.text = text
	button.custom_minimum_size.y = Palette.px(52)
	button.set_meta(ChoiceGrid.WHOLE_ROW, true)
	var out: Array[Control] = [button]
	if not fact.is_empty():
		button.accessibility_name = "%s, %s" % [text, fact]
		var line := UiKit.label(fact, &"Small", true)
		line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		out.append(line)
	return out


# The fortune teller ---------------------------------------------------------------------------

## Three cards face down. on_pick gets the index of the one I turn over.
static func table(options: Array[Dictionary], on_pick: Callable) -> HBoxContainer:
	var row := UiKit.hbox(14)
	row.name = "Table"
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	for i in options.size():
		var card := TarotCard.new(TarotCard.SIZE, "", options[i]["label"])
		card.name = "Card%d" % i
		card.pressed.connect(on_pick.bind(i))
		row.add_child(card)
	return row


## The card I turned over, and what it would mean. came_true: it's happening now.
static func fortune(card: Dictionary, came_true := false) -> HBoxContainer:
	var row := UiKit.hbox(16)
	row.name = "Fortune"
	row.add_child(TarotCard.new(SMALL_CARD if came_true else BIG_CARD, card["icon"],
			TextFormat.line(String(card["name"]))))
	var words := UiKit.vbox(8)
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	words.add_child(UiKit.label(TextFormat.line(String(card["means"])),
			&"Small" if came_true else &"SheetText", true))
	if not came_true:
		words.add_child(UiKit.label(TextFormat.line(
			"If she's right, I'll hear about it. If not, she said “or”."), &"Small", true))
	row.add_child(words)
	return row
