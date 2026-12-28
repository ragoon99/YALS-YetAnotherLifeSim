class_name LifeLog
extends VBoxContainer
## The whole life log, newest first: each year with how it went, its lines (the latest on top) with
## a small dot each, the world's headlines in italics. Years are added a few at a time as the list is scrolled.

## My birthday's line was tapped while its gifts can be opened (see GiftBox).
signal gifts_requested

## Log lines added per page (whole years).
const PAGE_LINES := 60
const PICTURE := 36  # design px
# Design px: between years, between a year's lines, under its heading, and how far its lines are in.
const YEAR_GAP := 22
const LINE_GAP := 10
const HEAD_GAP := 5
const INDENT := 16
const DOT := 8

var _state: GameState
var _next := 0  # index after the last entry not shown yet


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", Palette.px(YEAR_GAP))


func show_log(state: GameState) -> void:
	UiKit.clear(self)
	_state = state
	_next = state.life_log.size()
	load_more()


func has_more() -> bool:
	return _next > 0


## Adds the next page of older years.
func load_more() -> void:
	var log := _state.life_log
	var added := 0
	while _next > 0 and added < PAGE_LINES:
		var age := int(log[_next - 1]["age"])
		var start := _next
		while start > 0 and int(log[start - 1]["age"]) == age:
			start -= 1
		var lines := log.slice(start, _next)
		lines.reverse()
		_add_year(age, lines)
		added += _next - start
		_next = start


## How a year went, from how much the basic stats moved.
static func tone(score: int) -> Color:
	if score > 2:
		return Palette.tone_good
	return Palette.tone_hard if score < -2 else Palette.tone_quiet


static func tone_word(score: int) -> String:
	if score > 2:
		return TextFormat.line("a good year")
	return TextFormat.line("a hard year") if score < -2 else TextFormat.line("a quiet year")


## The stamp for an award line, or null.
static func stamp(entry: Dictionary) -> Control:
	if entry.get("kind", "") != "milestone":
		return null
	var box := PanelContainer.new()
	box.theme_type_variation = &"Stamp"
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var label := UiKit.label(TextFormat.line("Milestone"), &"StampSmall")
	label.uppercase = true  # like a rubber stamp
	box.add_child(label)
	return tilted(box, -4.0)


## A real present is shown beside its line (see Presents), and so is whoever or whatever a big
## moment was about (see BigMoments). Null for the other lines.
static func picture(entry: Dictionary, state: GameState) -> Control:
	var big := is_big(entry)
	if not big and entry.get("kind", "") != "present":
		return null
	var r := state.find_relation(int(entry["person"])) if big and entry.has("person") else null
	if r == null and not entry.has("art"):
		return null
	var out: Control = Portrait.rect(r.person, PICTURE) if r != null \
			else IconSticker.rect(entry["art"], PICTURE)
	out.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	return out


## My birthday with small pictures of what I got; it opens while it's this year's.
static func birthday(entry: Dictionary, state: GameState, on_open: Callable) -> Button:
	var opens := GiftBox.is_open(state) and int(entry["age"]) == state.player.age
	var row := Button.new()
	row.name = "Birthday%d" % int(entry["age"])
	row.disabled = not opens
	row.accessibility_name = "%s, %s" % [entry["title"], entry["note"]]
	var end := UiKit.hbox(3)
	for icon: String in entry["icons"]:
		end.add_child(Icons.art_slot(icon, 24, 26))
	if opens:
		row.pressed.connect(on_open)
		end.add_child(Icons.line_rect("chevron", 16, Palette.accent_text))
	else:
		row.focus_mode = Control.FOCUS_NONE
	var parts := UiKit.list_row(row, Control.new(), entry["title"], entry["note"], end, 52)
	row.get_node("Margin/Content").get_child(0).free()  # no picture
	(parts["title"] as Label).theme_type_variation = &"LogTextNow" if opens else &"LogText"
	for look: String in ["normal", "disabled"]:
		row.add_theme_stylebox_override(look, StyleBoxEmpty.new())
	return row


## Lines about something big stand out.
static func is_big(entry: Dictionary) -> bool:
	return entry.get("kind", "") == BigMoments.LOG_KIND


## A container resets its children's rotation, so the tilted control sits in a plain one.
static func tilted(control: Control, degrees: float) -> Control:
	var holder := Control.new()
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	holder.add_child(control)
	var fit := func() -> void:
		var needed := control.get_combined_minimum_size()
		holder.custom_minimum_size = needed
		control.size = needed
		control.pivot_offset = needed / 2.0
	control.minimum_size_changed.connect(fit)
	control.theme_changed.connect(fit)
	control.ready.connect(fit)
	control.rotation_degrees = degrees
	return holder


## The line to show for an entry: the stamp already says "Milestone".
static func text_of(entry: Dictionary) -> String:
	var text := String(entry["text"])
	if entry.get("kind", "") == "milestone":
		return text.trim_prefix(
				TextFormat.line("Milestone: %s (+%d %s)").get_slice("%s", 0))
	return text


func _add_year(age: int, entries: Array[Dictionary]) -> void:
	var score := _state.year_score(age)
	var year := UiKit.vbox(HEAD_GAP)
	year.name = "Year%d" % age
	var head := UiKit.hbox(INDENT - DOT)
	head.add_child(UiKit.dot(tone(score), DOT))
	var title := UiKit.label(TextFormat.line("Age %d") % age, &"LogYear")
	head.add_child(title)
	if age < _state.year_marks.size() and _state.year_marks[age] != GameState.UNKNOWN_YEAR:
		head.add_child(UiKit.label("· " + tone_word(score), &"LogYearTone"))
	year.add_child(head)
	var lines := UiKit.vbox(LINE_GAP)
	lines.name = "Lines"
	lines.draw.connect(func() -> void:
		TimelineRow.draw_entry_dots(lines, lines, Palette.px(DOT) / 2.0))
	lines.sort_children.connect(lines.queue_redraw)
	year.add_child(lines)
	for entry in entries:
		if entry.has("icons"):
			lines.add_child(_indented(birthday(entry, _state, gifts_requested.emit)))
			continue
		var news: bool = entry.get("kind", "") == "news"
		var row := UiKit.hbox(8)
		if news:
			var icon := Icons.art_rect("news", 17)
			icon.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
			icon.accessibility_name = TextFormat.line("News")
			row.add_child(icon)
		var shown := picture(entry, _state)
		if shown != null and not is_big(entry):
			row.add_child(shown)
		var line := UiKit.label(text_of(entry), &"NewsText" if news
				else &"LogTextBig" if is_big(entry) else &"LogText", true)
		line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(line)
		if shown != null and is_big(entry):
			row.add_child(shown)
		var mark := stamp(entry)
		if mark != null:
			row.add_child(mark)
		if news:  # its icon stands where the dot would
			row.set_meta(&"no_dot", true)
			lines.add_child(row)
		else:
			lines.add_child(_indented(row))
	add_child(year)


static func _indented(row: Control) -> MarginContainer:
	var box := MarginContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_theme_constant_override("margin_left", Palette.px(INDENT))
	box.add_child(row)
	return box
