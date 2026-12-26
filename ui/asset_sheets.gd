class_name AssetSheets
extends RefCounted
## Builds the sheet of one thing I own (Money.sheet) for EventModal.show_sheet: what it is,
## what it's worth and how that changed, its condition or last years' returns, a few facts,
## then what I can do with it.

const ICON := 34
const ICON_CIRCLE := 56
const ACTION_ICON := 24
const ACTION_SLOT := 28
const ACTION_HEIGHT := 48
const FACT_HEIGHT := 40
const BAR_WIDTH := 22
const BAR_MAX := 50  # design px for the tallest bar
const BAR_SCALE := 5.0  # design px per percent


## info: from Money.sheet(). Buttons follow info["actions"] in order.
static func sheet(info: Dictionary) -> Dictionary:
	var body: Array[Control] = [_worth(info)]
	var condition := int(info.get("condition", -1))
	if condition >= 0:
		body.append(UiKit.meter(TextFormat.line("Condition"), condition,
				PeoplePage.closeness_bar(condition), 4))
	var returns: Array = info.get("returns", [])
	if not returns.is_empty():
		body.append(_returns(returns))
	var facts: Array = info.get("facts", [])
	if not facts.is_empty():
		body.append(_facts(facts))
	var actions: Array = info.get("actions", [])
	var buttons: Array[Button] = []
	if not actions.is_empty():
		body.append(UiKit.section(TextFormat.line("What to do with it")))
	for a: Dictionary in actions:
		buttons.append(UiKit.choice(a["label"], _hint(a), Icons.art_slot(icon_for(a["id"]),
				ACTION_ICON, ACTION_SLOT), &"RowButton", ACTION_HEIGHT, bool(a.get("danger", false))))
	return {
		"header": _header(info),
		"body": body,
		"buttons": buttons,
		"gap": 0,
	}


## Hint for an option's line below its label: {} when it has none.
static func hint_of(option: Dictionary) -> Dictionary:
	return _hint(option)


## Illustrated icon for a money option or action id ("insure:car:0", "invest@stocks").
static func icon_for(id: String) -> String:
	var key := id.get_slice(":", 0).get_slice("@", 0)
	if key == "withdraw" and id.contains("@"):
		key = "cash_out"
	return Icons.MONEY.get(key, Icons.ART_FALLBACK)


static func _hint(option: Dictionary) -> Dictionary:
	var text := String(option.get("hint", ""))
	if text.is_empty():
		return {}
	var mood := "plain"
	match String(option.get("tone", "")):
		"good":
			mood = "good"
		"bad":
			mood = "bad"
		"risky":
			mood = "risky"
	return {"text": text, "mood": mood}


static func _header(info: Dictionary) -> HBoxContainer:
	var circle := PanelContainer.new()
	var round := StyleBoxFlat.new()
	round.bg_color = Palette.primary_tint
	round.set_corner_radius_all(JournalTheme.PILL)
	circle.add_theme_stylebox_override("panel", round)
	circle.custom_minimum_size = Vector2.ONE * Palette.px(ICON_CIRCLE)
	circle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var art := Icons.art_rect(Icons.ASSETS.get(info["mark"], Icons.ART_FALLBACK), ICON)
	art.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	art.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	circle.add_child(art)
	var row := UiKit.hbox(14)
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(circle)
	var text := UiKit.vbox(2)
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var title := UiKit.label(info["title"], &"StatValue", true)
	title.name = "AssetName"
	text.add_child(title)
	text.add_child(UiKit.label(info["sub"], &"Caption", true))
	row.add_child(text)
	return row


# "$54,000 ▲ $2,100 this year"
static func _worth(info: Dictionary) -> HBoxContainer:
	var row := UiKit.hbox(10)
	var delta_box := UiKit.hbox(4)
	delta_box.size_flags_vertical = Control.SIZE_SHRINK_END
	var value := UiKit.label(info["value"], &"BigNumber")
	value.add_theme_color_override("font_color", Palette.ink)
	row.add_child(value)
	var change := String(info.get("change", ""))
	var trend := int(info.get("trend", 0))
	if not change.is_empty():
		var text := change if trend == 0 else "%s %s" % ["▲" if trend > 0 else "▼", change]
		var delta := UiKit.label(text, &"HintPlain" if trend == 0
				else &"HintGood" if trend > 0 else &"HintBad")
		delta_box.add_child(delta)
	var note := String(info.get("change_note", ""))
	if not change.is_empty() and not note.is_empty():
		delta_box.add_child(UiKit.label(note, &"Small"))
	row.add_child(delta_box)
	return row


# One bar per year, up green or down red, with the percent above and the age below.
static func _returns(returns: Array) -> VBoxContainer:
	var box := UiKit.vbox(4)
	box.add_child(UiKit.section(TextFormat.line("Last year") if returns.size() == 1
			else TextFormat.line("Last %d years") % returns.size()))
	# Each half is as tall as its tallest bar, so a drop draws to the same scale as a rise.
	var up := 0
	var down := 0
	for year: Dictionary in returns:
		var bp := int(year["bp"])
		if bp >= 0:
			up = maxi(up, _bar_height(bp))
		else:
			down = maxi(down, _bar_height(bp))
	var row := UiKit.hbox(6)
	var spoken: Array[String] = []
	for year: Dictionary in returns:
		var bp := int(year["bp"])
		var percent := "%s%.1f%%" % ["+" if bp >= 0 else "−", absi(bp) / 100.0]
		spoken.append(percent)
		var column := UiKit.vbox(3)
		column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var label := UiKit.label(percent, &"HintGood" if bp >= 0 else &"HintBad")
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		column.add_child(label)
		var height := _bar_height(bp)
		column.add_child(_bar_slot(height if bp >= 0 else 0, Palette.positive, up))
		var axis := ColorRect.new()
		axis.color = Palette.muted
		axis.custom_minimum_size.y = 2
		axis.mouse_filter = Control.MOUSE_FILTER_IGNORE
		column.add_child(axis)
		column.add_child(_bar_slot(height if bp < 0 else 0, Palette.negative, down, true))
		var age := UiKit.label(TextFormat.line("Age %d") % int(year["age"]), &"Small")
		age.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		column.add_child(age)
		row.add_child(column)
	row.accessibility_name = TextFormat.line("Last years: %s") % ", ".join(spoken)
	box.add_child(row)
	return box


# Design px for a year's return in basis points: at least 2, so a tiny change still shows.
static func _bar_height(bp: int) -> int:
	return clampi(roundi(absi(bp) / 100.0 * BAR_SCALE), 2, BAR_MAX)


# A fixed-height slot with a bar of height design px at its bottom (or top, for drops).
static func _bar_slot(height: int, color: Color, slot: int, from_top := false) -> Control:
	var holder := VBoxContainer.new()
	holder.custom_minimum_size.y = Palette.px(slot)
	holder.alignment = BoxContainer.ALIGNMENT_BEGIN if from_top else BoxContainer.ALIGNMENT_END
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if height > 0:
		var bar := ColorRect.new()
		bar.color = color
		bar.custom_minimum_size = Vector2(Palette.px(BAR_WIDTH), Palette.px(mini(height, slot)))
		bar.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		holder.add_child(bar)
	return holder


# Open ruled rows: name on the left, value on the right.
static func _facts(facts: Array) -> VBoxContainer:
	var box := UiKit.vbox(0)
	for fact: Dictionary in facts:
		box.add_child(_rule())
		var row := UiKit.hbox(12)
		row.custom_minimum_size.y = Palette.px(FACT_HEIGHT)
		var name := UiKit.label(fact["name"], &"RowTitle")
		name.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(name)
		var trend := int(fact.get("trend", 0))
		var value := UiKit.label(fact["value"], &"SheetText" if trend == 0
				else &"HintGood" if trend > 0 else &"HintBad", true)
		value.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		value.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		row.add_child(value)
		box.add_child(row)
	return box


static func _rule() -> ColorRect:
	var line := ColorRect.new()
	line.color = Palette.line
	line.custom_minimum_size.y = 2
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return line
