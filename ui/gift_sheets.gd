class_name GiftSheets
extends RefCounted
## The sheets about my birthday gifts, for EventModal.show_sheet: who gave me what, one gift and what
## I can do with it, who I pass it on to, and the shelf of the ones I kept. GiftDesk runs them.
## banner: {"text", "chips"} of what just happened, {} for none. back: see Desk._back().

const PICTURE := 40
const PLACE := 50
const FACE := 24
const LARGE := 60
const ROW := 58
const COLUMNS := 4
const CELL := 106


## view: GiftBox.box().
static func box(view: Dictionary, banner: Dictionary, back: Array) -> Dictionary:
	var column := _column(back)
	column.add_child(_title(view["title"]))
	column.add_child(UiKit.label(view["sub"], &"Tagline", true))
	var buttons: Array[Control] = []
	for gift: Dictionary in view["gifts"]:
		buttons.append(_gift_row(gift))
	var foot := UiKit.vbox(4)
	var thanks := Button.new()
	thanks.name = "Thank"
	thanks.theme_type_variation = &"PrimaryButton"
	thanks.custom_minimum_size.y = Palette.px(52)
	thanks.disabled = view["thanked"]
	var alone := buttons.size() == 1
	thanks.text = TextFormat.line("Thanked") if view["thanked"] \
			else TextFormat.line("Thank %s") % view["gifts"][0]["giver"] if alone \
			else TextFormat.line("Thank everyone")
	foot.add_child(thanks)
	foot.add_child(OptionSheets.close_link())
	return {"header": column, "body": _told(banner), "buttons": buttons, "footer": foot,
			"fade": true}


## view: GiftBox.view(), options: GiftBox.options().
static func gift(view: Dictionary, options: Array[Dictionary], back: Array) -> Dictionary:
	var column := _column(back)
	var top := UiKit.hbox(14)
	top.add_child(IconSticker.rect(view["icon"], LARGE))
	var words := UiKit.vbox(2)
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	words.add_child(_title(view["name"]))
	words.add_child(UiKit.label(view["from"], &"HintBad" if view["rude"] else &"Caption", true))
	top.add_child(words)
	column.add_child(top)
	column.add_child(UiKit.label("“%s”" % view["says"], &"Tagline", true))
	var buttons: Array[Control] = []
	for option in options:
		buttons.append(action(option["icon"], option["label"], option["hint"], option["mood"]))
		buttons[-1].name = "Gift_" + String(option["id"])
	var later := OptionSheets.not_now()
	later.text = TextFormat.line("Decide later")
	return {"header": column, "body": [] as Array[Control], "buttons": buttons, "footer": later}


## An open row: a picture, what I do and what it brings in the colour of its mood.
static func action(icon: String, title: String, hint: String, mood := "plain",
		trailing: Control = null) -> Button:
	var button := Button.new()
	button.accessibility_name = "%s, %s" % [title, hint] if not hint.is_empty() else title
	var parts := UiKit.list_row(button, Icons.art_slot(icon, 30, 36), title, hint,
			trailing if trailing != null else Icons.line_rect("chevron", 16, Palette.accent_text), ROW)
	var sub := parts["sub"] as Label
	if sub != null:
		sub.theme_type_variation = StringName("Hint" + mood.capitalize())
		sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		sub.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
	return button


## Who could get this gift from me.
static func takers(view: Dictionary, people: Array[Relationship], back: Array) -> Dictionary:
	var column := _column(back)
	var top := UiKit.hbox(12)
	top.add_child(IconSticker.rect(view["icon"], PICTURE))
	var words := UiKit.vbox(2)
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.add_child(_title(TextFormat.line("Who gets it?")))
	words.add_child(UiKit.label(TextFormat.line("Not %s. That would be memorable.") % view["giver"]
			if not people.is_empty() else TextFormat.line("There's nobody I could give it to."),
			&"Tagline", true))
	top.add_child(words)
	column.add_child(top)
	var buttons: Array[Control] = []
	for r in people:
		buttons.append(FunSheets.person_row(r, ""))
	return {"header": column, "body": [] as Array[Control], "buttons": buttons, "fade": true,
			"footer": OptionSheets.not_now()}


## My keepsakes. list: GiftBox.shelf(). incoming: the view of a gift that needs room, {} for just
## looking; on_pick then gets the index of what goes.
static func shelf(list: Array[Dictionary], incoming: Dictionary, on_pick: Callable,
		back: Array) -> Dictionary:
	var swapping := not incoming.is_empty()
	var column := UiKit.vbox(8)
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var count := UiKit.label(TextFormat.line("%d of %d") % [list.size(), GiftBox.ROOM], &"Small")
	if back.is_empty():
		column.add_child(count)
	else:
		column.add_child(UiKit.back_row(back[0], back[1], count))
	column.add_child(_title(TextFormat.line("What makes room?") if swapping
			else TextFormat.line("Keepsakes")))
	column.add_child(UiKit.label(TextFormat.line("The shelf is full. One of them goes in a drawer.")
			if swapping else TextFormat.line("Worth nothing. Not for sale."), &"Tagline", true))
	var swap := Button.new()
	swap.name = "Swap"
	swap.theme_type_variation = &"PrimaryButton"
	swap.text = TextFormat.line("Make room")
	swap.custom_minimum_size.y = Palette.px(52)
	swap.disabled = true
	var first := TextFormat.line("Tap the one that goes.") if swapping else TextFormat.line(
			"Nothing yet. On my birthday, I can keep a gift instead of using it.")
	var note := _note(list, first)
	var tell := func(at: int) -> void:
		for i in note.get_child_count():
			(note.get_child(i) as Control).modulate.a = float(i == at)
	var grid := GridContainer.new()
	grid.name = "Shelf"
	grid.columns = COLUMNS
	grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	grid.add_theme_constant_override("h_separation", Palette.px(4))
	grid.add_theme_constant_override("v_separation", Palette.px(6))
	var cells: Array[Button] = []
	for i in GiftBox.ROOM:
		if i >= list.size():
			grid.add_child(EmptyPlace.new())
			continue
		var cell := _cell(list[i])
		cell.name = "Kept_%d" % i
		cells.append(cell)
		cell.pressed.connect(func() -> void:
			for other in cells:
				_undress(other)
			PickRing.dress(cell, true)
			tell.call(i)
			swap.disabled = false
			if on_pick.is_valid():
				on_pick.call(i))
		grid.add_child(cell)
	for cell in cells:
		_undress(cell)
	var open := -1 if swapping else list.size() - 1
	tell.call(open if open >= 0 else list.size())
	if open >= 0:
		PickRing.dress(cells[open], true)
	var foot := UiKit.vbox(4)
	foot.add_child(note)  # stays in sight while the shelf scrolls
	if swapping:
		foot.add_child(swap)
		foot.add_child(OptionSheets.not_now())
	else:
		swap.free()
		foot.add_child(OptionSheets.close_link())
	return {"header": column, "body": [] as Array[Control], "buttons": [grid], "fade": true, "footer": foot}


# Parts -------------------------------------------------------------------------------------------

static func _column(back: Array) -> VBoxContainer:
	var column := UiKit.vbox(8)
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if not back.is_empty():
		column.add_child(UiKit.back_row(back[0], back[1], null))
	return column


static func _title(text: String) -> Label:
	var title := UiKit.label(text, &"CardTitle", true)
	title.name = "SheetTitle"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return title


static func _told(banner: Dictionary) -> Array[Control]:
	return [] as Array[Control] if banner.is_empty() else [FunSheets.told(banner)] as Array[Control]


# The thing, with whoever gave it at its corner.
static func _with_face(icon: String, person: LifeCharacter) -> Control:
	var place := Control.new()
	place.custom_minimum_size = Vector2(PLACE, PLACE) * Palette.SCALE
	place.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	place.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	place.mouse_filter = Control.MOUSE_FILTER_IGNORE
	place.add_child(IconSticker.rect(icon, PICTURE))
	if person != null:
		var face := Portrait.rect(person, FACE)
		place.add_child(face)
		face.position = Vector2.ONE * Palette.px(PLACE - FACE)
	return place


static func _gift_row(view: Dictionary) -> Button:
	var button := Button.new()
	button.name = "Gift_%d" % int(view["id"])
	var done := not String(view["done"]).is_empty()
	button.disabled = done or view["cash"]
	button.accessibility_name = "%s, %s" % [view["name"], view["from"]]
	if done:
		button.accessibility_name += ", " + TextFormat.line("Done")
	var end: Control = Icons.line_rect("check", 18, Palette.positive) if done or view["cash"] \
			else Icons.line_rect("chevron", 16, Palette.accent_text)
	var parts := UiKit.list_row(button, _with_face(view["icon"], view["person"]), view["name"],
			view["from"], end, 62)
	if view["rude"]:
		(parts["sub"] as Label).theme_type_variation = &"HintBad"
	return button


static func _cell(kept: Dictionary) -> Button:
	var button := Button.new()
	button.toggle_mode = true
	button.mouse_filter = Control.MOUSE_FILTER_PASS
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.custom_minimum_size.y = Palette.px(CELL)
	button.accessibility_name = "%s, %s, %s" % [kept["name"], kept["who"], kept["when"]]
	var column := UiKit.vbox(1)
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE,
			Palette.px(3))
	column.add_child(_with_face(kept["icon"], kept["person"]))
	for line: Array in [[kept["who"], &"TileName"], [kept["when"], &"Tiny"]]:
		var label := UiKit.label(line[0], line[1])
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		column.add_child(label)
	button.add_child(column)
	return button


static func _undress(cell: Button) -> void:
	cell.set_pressed_no_signal(false)
	for state: String in ["normal", "hover", "pressed", "hover_pressed"]:
		cell.add_theme_stylebox_override(state, StyleBoxEmpty.new())


# The notes lie over each other, all but one see-through: it's as tall as the longest, so nothing
# moves when I look at another thing. The last one is for nothing picked.
static func _note(list: Array[Dictionary], nothing: String) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.name = "KeepsakeNote"
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var look := StyleBoxFlat.new()
	look.bg_color = Palette.gold_tint
	look.set_corner_radius_all(Palette.px(12))
	look.set_content_margin_all(Palette.px(12))
	panel.add_theme_stylebox_override("panel", look)
	for kept: Dictionary in list + [{"icon": GiftBox.OTHER_ICON, "note": nothing}]:
		var row := UiKit.hbox(12)
		row.add_child(Icons.art_slot(kept["icon"], 30, 34))
		var text := UiKit.label(kept["note"], &"LogText", true)
		text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		text.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(text)
		panel.add_child(row)
	return panel


## A dashed place for something I could keep.
class EmptyPlace:
	extends Control

	const SIZE := Vector2(42, 52)


	func _init() -> void:
		custom_minimum_size.y = Palette.px(CELL)
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mouse_filter = Control.MOUSE_FILTER_IGNORE


	func _draw() -> void:
		var box := Rect2((size.x - Palette.px(SIZE.x)) / 2.0, Palette.px(4), Palette.px(SIZE.x),
				Palette.px(SIZE.y))
		var corners: Array[Vector2] = [box.position, box.position + Vector2(box.size.x, 0), box.end,
				box.position + Vector2(0, box.size.y)]
		for i in 4:
			draw_dashed_line(corners[i], corners[(i + 1) % 4], Palette.control, Palette.px(1.5),
					Palette.px(5))
