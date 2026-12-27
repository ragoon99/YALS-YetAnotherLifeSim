class_name MoneySheet
extends VBoxContainer
## "My money" (see MoneyView), for EventModal.show_collection: a year as a $100 note, what's mine
## and what's the bank's, and my net worth over the years. Picks: see CollectionSheets, and
## "part:<group>:<age>" for what a piece of the note is made of.

const SHARE := 0.86  # of the screen
const TABS: Array[String] = ["year", "have", "life"]
const LEAST_HEIGHT := 260
const ROW := 48
const SWATCH := 14
const ROW_ICON := 28
const ICON_SLOT := 32
const BAR := 8

var _state: GameState
var _worth := 0
var _at: Dictionary
var _on_pick: Callable
var _pages := {}
var _year: VBoxContainer
var _place: VBoxContainer
var _age_label: Label
var _steps: Array[Button] = []
var _stepper: HBoxContainer


## at: {"tab", "age"}, where the sheet opens; it's kept up to date, so it can open there again.
func _init(state: GameState, worth: int, at: Dictionary, on_pick: Callable) -> void:
	name = "MoneySheet"
	_state = state
	_worth = worth
	_at = at
	_on_pick = on_pick
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", Palette.px(12))
	if not MoneyView.ages(state).has(int(at.get("age", -1))):
		at["age"] = state.player.age
	var is_grown := state.player.age >= FinanceSystem.ADULT_AGE
	if not is_grown or String(at.get("tab", "")) not in TABS:
		at["tab"] = "year"
	var top := UiKit.hbox(10)
	top.custom_minimum_size.y = Palette.px(ROW)
	var title := CollectionSheets.sheet_title(TextFormat.line("My money"), "")
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(title)
	_stepper = _build_stepper()
	top.add_child(_stepper)
	add_child(top)
	_place = UiKit.vbox(0)
	_place.name = "Pages"
	if is_grown:
		add_child(_tabs())
	_year = UiKit.vbox(10)
	_pages["year"] = _year
	if is_grown:
		_pages["have"] = _have_page()
		_pages["life"] = _life_page()
	for page: Control in _pages.values():
		_place.add_child(page)
	add_child(_place)
	_show_year()
	_show_tab(at["tab"])
	minimum_size_changed.connect(_keep_height)


func _ready() -> void:
	_keep_height()


## The sheet for EventModal.show_collection.
static func build(state: GameState, worth: int, at: Dictionary, on_pick: Callable) -> Dictionary:
	return {"body": MoneySheet.new(state, worth, at, on_pick), "share": SHARE, "buttons": [
		CollectionSheets.pick_button(TextFormat.line("Close"), "close", on_pick, &"ChoiceButton"),
	] as Array[Button]}


## What a piece of the note is made of.
static func parts(state: GameState, group: String, age: int, on_pick: Callable) -> Dictionary:
	var body := CollectionSheets.sheet_body(4)
	var title := ""
	var total := 0
	for piece: Dictionary in MoneyView.year(state, age)["pieces"]:
		if piece["group"] == group:
			title = piece["name"]
			total = piece["amount"]
	body.add_child(CollectionSheets.sheet_title(title, TextFormat.line("%s this year")
			% TextFormat.money(total) if age == state.player.age
			else TextFormat.line("%s at %d") % [TextFormat.money(total), age]))
	for part in MoneyView.parts(state, age, group):
		body.add_child(_row(null, part["name"], TextFormat.line("%d times") % int(part["times"])
				if int(part["times"]) > 1 else "", TextFormat.money(part["amount"])))
	return {"body": body, "buttons": [
		CollectionSheets.pick_button(TextFormat.line("OK"), "close", on_pick)] as Array[Button]}


func _build_stepper() -> HBoxContainer:
	var row := UiKit.hbox(0)
	row.name = "Years"
	for step: int in [-1, 1]:
		var button := Button.new()
		button.name = "Earlier" if step < 0 else "Later"
		button.theme_type_variation = &"IconButton"
		button.icon = Icons.named("back" if step < 0 else "chevron")
		button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		button.add_theme_constant_override("icon_max_width", Palette.px(18))
		button.custom_minimum_size = Vector2.ONE * Palette.px(ROW)
		button.pressed.connect(_step.bind(step))
		_steps.append(button)
		row.add_child(button)
	_age_label = UiKit.label("", &"Strong")
	_age_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_age_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_age_label.custom_minimum_size.x = Palette.px(52)
	row.add_child(_age_label)
	row.move_child(_age_label, 1)
	return row


func _step(step: int) -> void:
	_place.custom_minimum_size.y = maxf(_place.custom_minimum_size.y, _place.size.y)
	var ages := MoneyView.ages(_state)
	_at["age"] = ages[clampi(ages.find(int(_at["age"])) + step, 0, ages.size() - 1)]
	_show_year()


func _tabs() -> PanelContainer:
	var track := PanelContainer.new()
	track.name = "Tabs"
	track.theme_type_variation = &"SegmentBar"
	var row := UiKit.hbox(4)
	track.add_child(row)
	var group := ButtonGroup.new()
	var names := {"year": TextFormat.line("This year"), "have": TextFormat.line("What I have"),
			"life": TextFormat.line("My life")}
	for id in TABS:
		var segment := Button.new()
		segment.name = "Tab_" + id
		segment.theme_type_variation = &"SegmentButton"
		segment.text = names[id]
		segment.toggle_mode = true
		segment.button_group = group
		segment.button_pressed = id == _at["tab"]
		segment.custom_minimum_size.y = Palette.px(ROW)
		segment.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		segment.pressed.connect(_show_tab.bind(id))
		row.add_child(segment)
	return track


func _show_tab(tab: String) -> void:
	_at["tab"] = tab
	for id: String in _pages:
		(_pages[id] as Control).visible = id == tab
	# It keeps its place while it's away, so the title doesn't move.
	_stepper.modulate.a = 1.0 if tab == "year" else 0.0
	_show_steps()


func _show_steps() -> void:
	var ages := MoneyView.ages(_state)
	var index := ages.find(int(_at["age"]))
	_stepper.visible = ages.size() > 1
	for i in _steps.size():
		var next := index + (-1 if i == 0 else 1)
		var is_there: bool = next >= 0 and next < ages.size() and _at["tab"] == "year"
		_steps[i].disabled = not is_there
		_steps[i].focus_mode = Control.FOCUS_ALL if is_there else Control.FOCUS_NONE
		_steps[i].accessibility_name = TextFormat.line("At %d") % ages[next] if is_there else ""


# Always as tall as the sheet may get, so stepping through years and tabs doesn't move anything.
# A child has little to show: that sheet is as low as its year, and only never gets lower (see _step).
func _keep_height() -> void:
	if not is_inside_tree() or _pages.size() == 1:
		return
	var others := get_combined_minimum_size().y - _place.get_combined_minimum_size().y
	var room := maxf(floorf(get_viewport_rect().size.y * SHARE - others), Palette.px(LEAST_HEIGHT))
	if not is_equal_approx(_place.custom_minimum_size.y, room):
		_place.custom_minimum_size.y = room


func _show_year() -> void:
	UiKit.clear(_year)
	var age := int(_at["age"])
	var is_now := age == _state.player.age
	_age_label.text = TextFormat.line("At %d") % age
	_show_steps()
	if is_now and MoneyView.is_too_new(_state):
		_year.add_child(UiKit.label(TextFormat.line("I only just started writing things down. " +
				"My books begin on my next birthday."), &"CardText", true))
		return
	var year := MoneyView.year(_state, age)
	_year.add_child(UiKit.label(_headline(year, is_now), &"CardText", true))
	var from: Array[Dictionary] = year["from"]
	if not from.is_empty():
		var told: Array[String] = []
		for income in from:
			told.append("%s %s" % [income["name"], TextFormat.money(income["amount"])])
		_year.add_child(UiKit.label(TextFormat.line("%s came in: %s") % [
				TextFormat.money(year["made"]), ", ".join(told)], &"Small", true))
	_add_note(year, age)
	if is_now:
		_add_tip()
	var swaps: Array[Dictionary] = year["swaps"]
	if not swaps.is_empty():
		var list := UiKit.vbox(0)
		list.name = "Swaps"
		list.add_child(_heading(TextFormat.line("Not on the note: bought, sold or borrowed"), ""))
		for swap in swaps:
			list.add_child(_row(null, swap["name"], "", _signed(swap["amount"])))
		_year.add_child(list)


func _add_note(year: Dictionary, age: int) -> void:
	var pieces: Array[Dictionary] = year["pieces"]
	var kept := int(year["kept"])
	if pieces.is_empty() and kept <= 0:
		return
	var cut: Array[Dictionary] = []
	var spoken: Array[String] = []
	for piece in pieces:
		cut.append({"of_note": piece["of_note"], "color": Palette.NOTE[piece["group"]]})
		spoken.append("%s %s" % [piece["name"], TextFormat.money(piece["of_note"])])
	if kept > 0:
		cut.append({"of_note": year["kept_of_note"]})
		spoken.append("%s %s" % [TextFormat.line("Left for me"),
				TextFormat.money(year["kept_of_note"])])
	_year.add_child(NoteBar.new(cut, year["over"], ", ".join(spoken)))
	var list := UiKit.vbox(0)
	list.name = "Pieces"
	for piece in pieces:
		var pick := "part:%s:%d" % [piece["group"], age] if int(piece["parts"]) > 1 else ""
		list.add_child(_row(_swatch(Palette.NOTE[piece["group"]], false), piece["name"],
				piece["sub"], TextFormat.money(piece["amount"]), Palette.ink, pick, _on_pick))
	if kept > 0:
		list.add_child(_row(_swatch(Palette.positive, true), TextFormat.line("Left for me"), "",
				TextFormat.money(kept), Palette.positive))
	elif kept < 0 and int(year["made"]) > 0:
		list.add_child(_row(_swatch(Palette.NOTE_OVER, false), TextFormat.line("Too much"), "",
				TextFormat.money(-kept), Palette.negative))
	_year.add_child(list)


static func _headline(year: Dictionary, is_now: bool) -> String:
	var age := int(year["age"])
	var made := int(year["made"])
	var spent := int(year["spent"])
	if made == 0 and spent == 0:
		return TextFormat.line("Nothing came in and nothing went out. Very peaceful.")
	var note := TextFormat.money(MoneyView.NOTE)
	if made == 0:
		return TextFormat.line("I made nothing this year and spent %s.") % TextFormat.money(spent) \
				if is_now else TextFormat.line("I made nothing at %d and spent %s.") \
				% [age, TextFormat.money(spent)]
	if int(year["kept"]) < 0:
		var gone := TextFormat.money(MoneyView.NOTE + int(year["over"]))
		return TextFormat.line("For every %s I made this year, I spent %s.") % [note, gone] \
				if is_now else TextFormat.line("For every %s I made at %d, I spent %s.") \
				% [note, age, gone]
	var kept := TextFormat.money(year["kept_of_note"])
	return TextFormat.line("Of every %s I made this year, I kept %s.") % [note, kept] if is_now \
			else TextFormat.line("Of every %s I made at %d, I kept %s.") % [note, age, kept]


func _add_tip() -> void:
	var ahead := MoneyView.forecast(_state, _state.assets)
	if ahead.is_empty():
		return
	var amount := _about(ahead["amount"])
	var text := TextFormat.line("Next birthday, if nothing changes: about %s more.") if amount >= 0 \
			else TextFormat.line("Next birthday, if nothing changes: about %s less.")
	text = text % TextFormat.money(absi(amount)) if amount != 0 \
			else TextFormat.line("Next birthday, if nothing changes: about the same as now.")
	if not String(ahead["loan"]).is_empty():
		text += " " + TextFormat.line("Paid off in %s: %s.") % [
				MoneyView.years_text(ahead["years"]), ahead["loan"]]
	var card := PanelContainer.new()
	card.name = "Tip"
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var box := StyleBoxFlat.new()
	box.bg_color = Palette.gold_tint
	box.set_corner_radius_all(Palette.px(10))
	box.content_margin_left = Palette.px(14)
	box.content_margin_right = Palette.px(14)
	box.content_margin_top = Palette.px(10)
	box.content_margin_bottom = Palette.px(10)
	card.add_theme_stylebox_override("panel", box)
	var row := UiKit.hbox(12)
	row.add_child(Icons.art_slot("assets_pig", 30, 30))
	var words := UiKit.label(text, &"StoryText", true)
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(words)
	card.add_child(row)
	_year.add_child(card)


func _have_page() -> VBoxContainer:
	var view := MoneyView.holdings(_state, _state.assets)
	var page := UiKit.vbox(10)
	var worth := int(view["worth"])
	page.add_child(_hero(TextFormat.money(absi(worth)), TextFormat.line("is really mine")
			if worth >= 0 else TextFormat.line("more owed than owned"), worth))
	var have: Array[Dictionary] = view["have"]
	var debts: Array[Dictionary] = view["debts"]
	if have.any(func(row: Dictionary) -> bool: return int(row["loan"]) > 0):
		var legend := UiKit.hbox(16)
		for entry: Array in [[Palette.smarts, TextFormat.line("Mine")],
				[Palette.control, TextFormat.line("The bank's")]]:
			var item := UiKit.hbox(6)
			item.add_child(_swatch(entry[0], false))
			item.add_child(UiKit.label(entry[1], &"Small"))
			legend.add_child(item)
		page.add_child(legend)
	var list := UiKit.vbox(0)
	list.add_child(_heading(TextFormat.line("What I have"), TextFormat.money(view["own"])))
	for row in have:
		list.add_child(_holding(row))
	page.add_child(list)
	if not debts.is_empty():
		list = UiKit.vbox(0)
		list.add_child(_heading(TextFormat.line("What I owe"), _signed(view["owe"])))
		for row in debts:
			list.add_child(_holding(row))
		page.add_child(list)
	return page


func _holding(row: Dictionary) -> Control:
	var pick := String(row["id"])
	if pick not in ["", "market", "mine"]:
		pick = "asset:" + pick
	var amount := int(row["amount"])
	var button := _row(Icons.art_slot(row["icon"], ROW_ICON, ICON_SLOT), row["name"], row["sub"],
			TextFormat.money(amount) if amount >= 0 else _signed(amount), Palette.ink, pick, _on_pick)
	var loan := int(row["loan"])
	if loan <= 0:
		return button
	var mine := maxi(amount - loan, 0)
	var words := button.find_child("Words", true, false) as VBoxContainer
	var bar := UiKit.hbox(2)
	for part: Array in [[mine, Palette.smarts], [mini(loan, amount), Palette.control]]:
		if int(part[0]) <= 0:
			continue
		var piece := Panel.new()
		var box := StyleBoxFlat.new()
		box.bg_color = part[1]
		box.set_corner_radius_all(Palette.px(BAR / 2.0))
		piece.add_theme_stylebox_override("panel", box)
		piece.custom_minimum_size = Vector2(Palette.px(BAR), Palette.px(BAR))
		piece.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		piece.size_flags_stretch_ratio = float(part[0])
		piece.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bar.add_child(piece)
	words.add_child(bar)
	var split := TextFormat.line("%s mine · %s the bank's") % [TextFormat.money(mine),
			TextFormat.money(loan)]
	words.add_child(UiKit.label(split, &"Small", true))
	button.accessibility_name += ", " + split
	return button


func _life_page() -> VBoxContainer:
	var view := MoneyView.life(_state, _worth)
	var page := UiKit.vbox(10)
	page.add_child(_hero(TextFormat.money(_worth), TextFormat.line("net worth at %d")
			% _state.player.age, _worth))
	var line: Array[Dictionary] = view["line"]
	var moves: Array[Dictionary] = view["moves"]
	if line.size() > 1:
		page.add_child(WorthChart.new(line, moves))
	else:
		page.add_child(UiKit.label(TextFormat.line(
				"One dot doesn't make a line. It starts on my next birthday."), &"StoryText", true))
	if not moves.is_empty():
		var list := UiKit.vbox(0)
		list.name = "Moves"
		list.add_child(_heading(TextFormat.line("What moved it"), ""))
		for i in moves.size():
			var number := UiKit.label(str(i + 1), &"Strong")
			number.custom_minimum_size.x = Palette.px(ICON_SLOT)
			number.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			number.add_theme_color_override("font_color", Palette.accent_text)
			list.add_child(_row(number, moves[i]["name"], moves[i]["sub"],
					_signed(moves[i]["amount"])))
		page.add_child(list)
	if not MoneyView.is_too_new(_state):
		var since := int(view["since"])
		var list := UiKit.vbox(0)
		list.name = "Totals"
		list.add_child(_heading(TextFormat.line("In my whole life"),
				TextFormat.line("since %d") % since if since > 0 else "", &"Small"))
		for total: Dictionary in view["totals"]:
			list.add_child(_row(Icons.art_slot(total["icon"], ROW_ICON, ICON_SLOT), total["name"],
					"", TextFormat.money(total["amount"])))
		page.add_child(list)
	return page


static func _hero(amount: String, words: String, sign_of: int) -> HBoxContainer:
	var row := UiKit.hbox(10)
	var big := UiKit.label(amount, &"BigNumber")
	big.add_theme_color_override("font_color",
			Palette.negative if sign_of < 0 else Palette.positive)
	row.add_child(big)
	var small := UiKit.label(words, &"Caption", true)
	small.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	small.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(small)
	return row


static func _heading(text: String, amount: String, look := &"Strong") -> HBoxContainer:
	var row := UiKit.hbox(10)
	row.custom_minimum_size.y = Palette.px(32)
	var title := UiKit.section(text)
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(title)
	if not amount.is_empty():
		var total := UiKit.label(amount, look)
		total.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(total)
	return row


# A ruled row: a tap picks something, or, without a pick, it's only read.
static func _row(lead: Control, title: String, sub: String, value: String, color := Palette.ink,
		pick := "", on_pick := Callable()) -> Button:
	var button := Button.new()
	button.accessibility_name = ", ".join([title, sub, value].filter(
			func(text: String) -> bool: return not text.is_empty()))
	var has_lead := lead != null
	if not has_lead:
		lead = Control.new()
	var right := UiKit.hbox(8)
	var amount := UiKit.label(value, &"Strong")
	amount.add_theme_color_override("font_color", color)
	right.add_child(amount)
	if not pick.is_empty():
		right.add_child(Icons.line_rect("chevron", 16, Palette.accent_text))
	var words := UiKit.list_row(button, lead, title, sub, right, ROW)
	(words["title"] as Label).get_parent().name = "Words"
	if not has_lead:
		lead.get_parent().remove_child(lead)
		lead.free()
	var small := words["sub"] as Label
	if small != null:
		small.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		small.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
	if pick.is_empty():
		button.focus_mode = Control.FOCUS_NONE
		button.mouse_filter = Control.MOUSE_FILTER_IGNORE
	else:
		button.name = "Pick_" + pick.replace(":", "_")
		button.pressed.connect(on_pick.bind(pick if pick == "market"
				else CollectionSheets.PICK + pick))
	return button


static func _swatch(color: Color, is_empty: bool) -> Panel:
	var mark := Panel.new()
	var box := StyleBoxFlat.new()
	box.bg_color = Color(color, 0.0) if is_empty else color
	box.set_corner_radius_all(Palette.px(4))
	if is_empty or Palette.dark:
		box.border_color = color if is_empty else Palette.muted
		box.set_border_width_all(Palette.px(1.5 if is_empty else 1.0))
	mark.add_theme_stylebox_override("panel", box)
	mark.custom_minimum_size = Vector2.ONE * Palette.px(SWATCH)
	mark.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return mark


static func _signed(amount: int) -> String:
	return ("+" if amount > 0 else "−") + TextFormat.money(absi(amount))


# Two digits are all a guess is good for: 763 -> 760.
static func _about(amount: int) -> int:
	var step := 1
	while absi(amount) / step >= 100:
		step *= 10
	return roundi(float(amount) / step) * step
