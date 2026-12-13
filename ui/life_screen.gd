class_name LifeScreen
extends Control
## Main play screen. A tab bar switches between Life (header, yearly feed, floating Age Up) and
## the People, Work, Money and Activities pages; a right swipe on a page goes back to Life.
## Tapping the name opens the character sheet. Also owns the popup and toasts.

signal age_up_requested
signal choice_made(index: int)
signal result_closed
signal person_selected(person_id: int)
signal activity_selected(activity_id: String)
signal work_action_selected(action_id: String)
signal money_action_selected(action_id: String)
signal family_tree_requested
signal repeat_requested
signal character_requested
signal modal_outside_pressed
## An action on the hobbies sheet, by option id.
signal hobby_option_selected(option_id: String)

const TOAST_SECONDS := 2.5
## Oldest feed years are dropped past this many nodes, so long lives stay fast on phones.
const MAX_FEED_NODES := 300
## Log lines shown when a life opens (back to the start of that year); scrolling near the top
## loads earlier years in pages of about FEED_PAGE_ENTRIES lines.
const FIRST_FEED_ENTRIES := 120
const FEED_PAGE_ENTRIES := 80
# Feed scrolled to within this (px) of the top loads earlier years.
const LOAD_EARLIER_THRESHOLD := 200
const PAGE_TITLES: Array[String] = ["", "People", "Work", "Money", "Activities"]
const FEED_JOIN := {&"FeedSingle": &"FeedTop", &"FeedBottom": &"FeedMid"}
const STAT_BAR_HEIGHT := 15
# Holding Age Up: first extra year after HOLD_DELAY, then one every HOLD_REPEAT seconds.
const HOLD_DELAY := 0.45
const HOLD_REPEAT := 0.3
# Room under the newest feed card for the floating Age Up row.
const FEED_BOTTOM := 190
# Motion: stat change badges, page slides, toast fades.
const DELTA_SECONDS := 2.5
const BAR_SECONDS := 0.4
const PAGE_SLIDE_SECONDS := 0.18
const TOAST_FADE_SECONDS := 0.2
# Feed scrolled up by more than this (px) shows the "Latest" button.
const LATEST_THRESHOLD := 300
# Floating row on Life: Repeat on the left, Age Up on the right, 20/12 design px from the edges.
const FLOAT_SIDE := 20
const FLOAT_GAP := 12
# Tab bar: a tinted pill behind the open tab's icon.
const TAB_ICON := 21
const TAB_PILL := Vector2i(52, 30)
const TAB_ICONS: Array[Texture2D] = [
	preload("res://assets/icons/heart.svg"),
	preload("res://assets/icons/people.svg"),
	preload("res://assets/icons/work.svg"),
	preload("res://assets/icons/home.svg"),
	preload("res://assets/icons/activities.svg"),
]
const TAB_NAMES: Array[String] = ["Life", "People", "Work", "Assets", "Activities"]
const SCHOOL_ICON := preload("res://assets/icons/school.svg")
const NEWS_ICON := preload("res://assets/icons/news.svg")
# Swipe back: a drag this far (design px) to the right, mostly sideways, starts it; letting
# go past this share of the width goes back to Life.
const SWIPE_START := 16
const SWIPE_BACK_SHARE := 0.33

var _toast_tween: Tween
var _tab := 0
var _hold_timer: Timer
var _hold_fired := false  # the hold already aged up, so the release press is ignored
var _repeat_text := ""
var _bars: Dictionary = {}  # stat key -> {"value": Label, "bar": ProgressBar}
var _need_bars: Dictionary = {}  # time-slot need -> {"value": Label, "bar": ProgressBar}
var _slots := ""  # "Spring · 2 of 3 slots left" in time-slot mode
var _log: Array[Dictionary] = []
var _log_base := 0  # life_log lines dropped before _log[0]; feed indexes count them in
var _rendered_start := 0  # index of the first line in the feed (always a year's first line)
var _rendered_end := 0  # index after the last line in the feed
var _anchor: Control  # kept in place on screen while earlier years are added above it
var _anchor_offset := 0.0
var _last_feed_age := -1
var _last_line: Label  # newest feed line, joined into one card with its year's next line
var _follow_feed := false  # scroll to the newest entry once the layout has grown
var _player: LifeCharacter
var _place := ""  # "City, Country", or "" without country data
var _status := ""  # "In prison (3 years left)", "On death row" or ""
var _work_name := "Work"  # the Work tab's name for the player's stage (School, Studies...)
var _tab_parts: Array[Dictionary] = []  # per tab: {"pill", "icon", "label"}
var _gender_icon: TextureRect
var _tap_start := Vector2.INF  # press on the name or initials, to tell a tap from a drag
var _swipe_start := Vector2.INF
var _swiping := false
var _swipe_tween: Tween

@onready var _avatar: Label = %AvatarLabel
@onready var _name: Label = %NameLabel
@onready var _info: Label = %InfoLabel
@onready var _bank: Label = %BankLabel
@onready var _header: Control = %Header
@onready var _page_header: Control = %PageHeader
@onready var _page_title: Label = %PageTitle
@onready var _name_row: Control = %NameRow
@onready var _swipe_arrow: Control = %SwipeArrow
@onready var _family_link: Button = %FamilyTreeLink
@onready var _nav: Control = %NavArea
@onready var _scroll: ScrollContainer = %FeedScroll
@onready var _feed: VBoxContainer = %FeedList
@onready var _stats: GridContainer = %StatsGrid
@onready var _needs: GridContainer = %NeedsGrid
@onready var _age_up: Button = %AgeUpButton
@onready var _repeat: Button = %RepeatButton
@onready var _latest: Button = %LatestButton
@onready var _modal: EventModal = %EventModal
@onready var _toast: Control = %Toast
@onready var _toast_label: Label = %ToastLabel
@onready var _people: PeoplePage = %PeoplePage
@onready var _work: WorkPage = %WorkPage
@onready var _money: MoneyPage = %MoneyPage
@onready var _activities: ActivitiesPage = %ActivitiesPage
@onready var _pages: Array[Control] = [%LifePage, _people, _work, _money, _activities]
# Tab bar buttons by page index (the bar's order is Life, Work, Assets, People, Activities).
@onready var _tabs: Array[Button] = [%LifeTab, %PeopleTab, %WorkTab, %MoneyTab, %ActivitiesTab]


func _ready() -> void:
	_build_bars(_stats, LifeConst.BASIC_STATS, _bars)
	_build_bars(_needs, Slots.NEEDS, _need_bars)
	_hold_timer = Timer.new()
	_hold_timer.one_shot = true
	_hold_timer.timeout.connect(_on_hold_tick)
	add_child(_hold_timer)
	_age_up.pressed.connect(_on_age_up_pressed)
	_age_up.button_down.connect(_on_age_up_down)
	_age_up.button_up.connect(_hold_timer.stop)
	_repeat.pressed.connect(repeat_requested.emit)
	_latest.pressed.connect(_scroll_to_latest)
	_scroll.get_v_scroll_bar().value_changed.connect(_on_feed_scrolled.unbind(1))
	for control: Control in [%Avatar, %NameBox]:
		control.gui_input.connect(_on_identity_input)
	_name_row.resized.connect(_fit_name)
	# Icons are white strokes: tint them for the current palette (light or dark).
	(_name_row.get_node("NameChevron") as CanvasItem).self_modulate = Palette.faint
	(_age_up.get_node("AgeUpIcon") as CanvasItem).modulate = Palette.surface
	(%LifePage as MarginContainer).add_theme_constant_override("margin_bottom", FEED_BOTTOM)
	(_age_up.get_parent() as Control).resized.connect(_fit_repeat)
	_family_link.pressed.connect(family_tree_requested.emit)
	_scroll.get_v_scroll_bar().changed.connect(_on_feed_range_changed)
	_modal.choice_selected.connect(choice_made.emit)
	_modal.dismissed.connect(result_closed.emit)
	_modal.outside_pressed.connect(modal_outside_pressed.emit)
	_modal.option_selected.connect(hobby_option_selected.emit)
	_people.person_selected.connect(person_selected.emit)
	_people.family_tree_requested.connect(family_tree_requested.emit)
	_work.work_action_selected.connect(work_action_selected.emit)
	_money.money_action_selected.connect(money_action_selected.emit)
	_activities.activity_selected.connect(activity_selected.emit)
	for i in _tabs.size():
		_tab_parts.append(_build_tab(_tabs[i], TAB_ICONS[i], TAB_NAMES[i]))
		_tabs[i].pressed.connect(show_tab.bind(i))
	show_tab(0)
	_modal.hide()


# Swipe back: on a section page, a sideways drag to the right moves the page with the finger
# over Life; letting go far enough goes to Life. Vertical drags stay with the page's scroll.
func _input(event: InputEvent) -> void:
	if _tab == 0 or is_modal_open() or not is_visible_in_tree():
		return
	var press := event as InputEventMouseButton
	if press != null and press.button_index == MOUSE_BUTTON_LEFT:
		if press.pressed:
			var pages := _age_up.get_parent() as Control
			_swiping = false
			_swipe_start = press.position \
					if pages.get_global_rect().has_point(press.position) else Vector2.INF
		elif _swipe_start != Vector2.INF:
			if _swiping:
				get_viewport().set_input_as_handled()
				_end_swipe(press.position.x - _swipe_start.x)
			_swipe_start = Vector2.INF
		return
	var motion := event as InputEventMouseMotion
	if motion == null or _swipe_start == Vector2.INF:
		return
	var moved := motion.position - _swipe_start
	if not _swiping:
		var start := float(Palette.px(SWIPE_START))
		if moved.x > start and absf(moved.x) > absf(moved.y) * 2.0:
			_begin_swipe()
		elif absf(moved.y) > start or moved.x < -start:
			_swipe_start = Vector2.INF  # a scroll, not a swipe
			return
	if _swiping:
		get_viewport().set_input_as_handled()
		_drag_swipe(maxf(moved.x, 0.0))


## Brief non-blocking message at the top (e.g. milestones earned).
func show_toast(text: String) -> void:
	_toast_label.text = text
	_toast.show()
	if _toast_tween != null:
		_toast_tween.kill()
	var fade := 0.0 if Settings.reduce_motion else TOAST_FADE_SECONDS
	_toast.modulate.a = 0.0 if fade > 0.0 else 1.0
	_toast_tween = create_tween()
	_toast_tween.tween_property(_toast, "modulate:a", 1.0, fade)
	_toast_tween.tween_interval(TOAST_SECONDS)
	_toast_tween.tween_property(_toast, "modulate:a", 0.0, fade)
	_toast_tween.tween_callback(_toast.hide)


func show_tab(index: int, animate := true) -> void:
	if animate and index != _tab and is_inside_tree() and not Settings.reduce_motion:
		_slide_in(_pages[index], 1 if index > _tab else -1)
	_tab = index
	for i in _pages.size():
		_pages[i].visible = i == index
	var home := index == 0
	_header.visible = home
	_age_up.visible = home
	_page_header.visible = not home
	_page_title.text = _page_name(index) if not home else ""
	for i in _tab_parts.size():
		_style_tab(i, i == index)
	_family_link.visible = index == 1
	_update_repeat()
	_update_latest()


## Text for the floating repeat pill ("" hides it). Shown on the Life tab only.
func set_repeat(text: String) -> void:
	_repeat_text = text
	_update_repeat()


## The Work tab's name for the player's stage: "School" and "Studies" get a school icon.
func set_work_tab(tab_name: String) -> void:
	_work_name = tab_name
	var parts := _tab_parts[2]
	(parts["label"] as Label).text = tab_name
	(parts["icon"] as TextureRect).texture = SCHOOL_ICON \
			if tab_name in [TextFormat.line("School"), TextFormat.line("Studies")] else TAB_ICONS[2]
	_tabs[2].accessibility_name = tab_name
	if _tab == 2:
		_page_title.text = tab_name


## True while Age Up is held down and the hold keeps ageing.
func is_holding_age_up() -> bool:
	return not _hold_timer.is_stopped()


## 0 = Life, then People, Work, Money, Activities.
func current_tab() -> int:
	return _tab


func is_modal_open() -> bool:
	return _modal.visible


## True when the popup shows an outcome with just "OK".
func is_showing_result() -> bool:
	return _modal.visible and _modal.is_result()


func show_state(state: GameState) -> void:
	var p := state.player
	_player = p
	_name.text = p.full_name()
	_avatar.text = _initials(p.full_name())
	_show_gender(p.gender)
	_place = ""
	if state.countries != null and not state.country.is_empty():
		_place = "%s, %s" % [
			state.countries.city_name(state.country, state.city),
			state.countries.short_name(state.country),
		]
	_status = _legal_status(state.legal)
	_slots = Slots.status(state)
	_update_info()
	_bank.text = TextFormat.money(p.money)
	_needs.visible = state.slots.enabled
	for key: String in _need_bars:
		_set_bar(_need_bars[key], roundi(state.slots.needs[key]))
	_age_up.text = TextFormat.line("Next season") if state.slots.enabled \
			else TextFormat.line("Age Up")
	for key: String in _bars:
		_set_stat(_bars[key], Attributes.value_of(p, key))
	_append_feed(state.life_log, state.log_dropped)
	_people.show_people(state)
	_fit_name()
	_activities.show_activities(Activities.available(state))


## Work data comes from the session (it needs the careers catalog), so main.gd passes it down.
func show_work(summary: Dictionary, actions: Array[Dictionary]) -> void:
	_work.show_work(summary, actions)


## Money data also comes from the session (it needs the assets catalog).
func show_money(summary: Dictionary, actions: Array[Dictionary]) -> void:
	_money.show_money(summary, actions)


## important: an event that must be answered (no notch, no drag down, no tap outside).
func show_event(text: String, labels: Array[String], important := false) -> void:
	_modal.show_event(text, labels, important, TextFormat.line("Age %d") % _player.age)


func show_person(info: Dictionary, labels: Array[String]) -> void:
	_modal.show_person(info, labels)


## chips: [{"text", "kind"}] ("positive", "negative", "neutral") for what changed.
func show_result(text: String, tag: String, chips: Array[Dictionary] = [], note := "") -> void:
	_modal.show_result(text, tag, chips, note)


func show_hobbies(info: Dictionary, banner: String) -> void:
	_modal.show_hobbies(info, banner)


func show_character(info: Dictionary) -> void:
	_modal.show_character(info)


func hide_modal() -> void:
	_modal.hide()


# "Age 30 · Spring · 2 of 3 slots left · New York City, United States" (prison status replaces the place).
func _update_info() -> void:
	if _player == null:
		return
	var parts := PackedStringArray([TextFormat.line("Age %d") % _player.age])
	if not _slots.is_empty():
		parts.append(_slots)
	if not _status.is_empty():
		parts.append(_status)
	elif not _place.is_empty():
		parts.append(_place)
	_info.text = " · ".join(parts)


static func _legal_status(legal: Legal) -> String:
	if legal.death_row:
		return TextFormat.line("On death row")
	if legal.prison_years == 1:
		return TextFormat.line("In prison (1 year left)")
	if legal.prison_years > 0:
		return TextFormat.line("In prison (%d years left)") % legal.prison_years
	return ""


func _append_feed(entries: Array[Dictionary], base: int) -> void:
	_log = entries
	_log_base = base
	var total := base + entries.size()
	if _rendered_end > total:  # a different life was loaded
		for child in _feed.get_children():
			child.queue_free()
		_rendered_end = 0
		_last_feed_age = -1
		_last_line = null
	var from := clampi(_rendered_end - base, 0, entries.size())
	if _rendered_end == 0:
		from = _year_start(entries, maxi(0, entries.size() - FIRST_FEED_ENTRIES))
		_rendered_start = base + from
	for i in range(from, entries.size()):
		_add_feed_entry(entries[i], base + i)
	_rendered_end = total
	_trim_feed()
	_follow_feed = true


# Adds one log line at the bottom: a year header when the age changes, then a news row or a
# line joined into the year's card.
func _add_feed_entry(entry: Dictionary, index: int) -> void:
	if entry["age"] != _last_feed_age:
		_last_feed_age = entry["age"]
		_last_line = null
		var header := Label.new()
		header.text = TextFormat.line("Age %d") % _last_feed_age
		header.theme_type_variation = &"AgeLabel"
		header.set_meta(&"entry", index)  # marks a year's start for trimming and paging
		_feed.add_child(header)
	if entry.get("kind", "") == "news":
		# The year's headline sits between the header and the card, so the next line
		# starts a new card.
		_feed.add_child(_news_row(entry["text"]))
		_last_line = null
		return
	var line := Label.new()
	line.text = entry["text"]
	line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if _last_line == null:
		line.theme_type_variation = &"FeedSingle"
	else:
		# Same year: join the previous line's card and close it at the bottom.
		_last_line.theme_type_variation = FEED_JOIN[_last_line.theme_type_variation]
		line.theme_type_variation = &"FeedBottom"
	_feed.add_child(line)
	_last_line = line


# Drops whole years from the top past MAX_FEED_NODES (the newest year always stays).
func _trim_feed() -> void:
	while _feed.get_child_count() > MAX_FEED_NODES:
		var next := 1
		while next < _feed.get_child_count() and not _feed.get_child(next).has_meta(&"entry"):
			next += 1
		if next >= _feed.get_child_count():
			return
		for i in next:
			var old_node := _feed.get_child(0)
			_feed.remove_child(old_node)
			old_node.queue_free()
		_rendered_start = int(_feed.get_child(0).get_meta(&"entry"))


# Adds the years before the feed's first one on top, keeping what's on screen in place.
func _load_earlier() -> void:
	var end := _rendered_start - _log_base
	if end <= 0 or _feed.get_child_count() == 0:
		return
	var start := _year_start(_log, maxi(0, end - FEED_PAGE_ENTRIES))
	_anchor = _feed.get_child(0) as Control
	_anchor_offset = _anchor.position.y - _scroll.scroll_vertical
	# Build at the bottom with a fresh card state, then move the new nodes to the top.
	var saved_age := _last_feed_age
	var saved_line := _last_line
	_last_feed_age = -1
	_last_line = null
	var before := _feed.get_child_count()
	for i in range(start, end):
		_add_feed_entry(_log[i], _log_base + i)
	for k in _feed.get_child_count() - before:
		_feed.move_child(_feed.get_child(before + k), k)
	_last_feed_age = saved_age
	_last_line = saved_line
	_rendered_start = _log_base + start


# Index of the first line of the year that holds entries[i].
static func _year_start(entries: Array[Dictionary], i: int) -> int:
	while i > 0 and entries[i - 1]["age"] == entries[i]["age"]:
		i -= 1
	return i


# "Markets hit record highs…": newspaper icon and muted italic text, outside the year's card.
func _news_row(text: String) -> MarginContainer:
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", Palette.px(4))
	margin.add_theme_constant_override("margin_right", Palette.px(4))
	margin.add_theme_constant_override("margin_bottom", Palette.px(8))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", Palette.px(8))
	var icon := TextureRect.new()
	icon.texture = NEWS_ICON
	icon.modulate = Palette.muted
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.custom_minimum_size = Vector2.ONE * Palette.px(16)
	icon.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	icon.accessibility_name = TextFormat.line("News")
	row.add_child(icon)
	var label := UiKit.label(text, &"NewsText", true)
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(label)
	margin.add_child(row)
	return margin


# New labels only change the scroll range after layout, so scroll when the range updates.
func _on_feed_range_changed() -> void:
	if is_instance_valid(_anchor):
		# Earlier years grew the feed above: keep the anchor where it was on screen.
		_scroll.scroll_vertical = roundi(_anchor.position.y - _anchor_offset)
	if _follow_feed:
		_follow_feed = false
		_scroll.scroll_vertical = int(_scroll.get_v_scroll_bar().max_value)
	_update_latest()


# Each cell: "Health" and "82%" on one row over a thin bar in the stat's colour.
func _build_bars(grid: GridContainer, keys: Array[String], into: Dictionary) -> void:
	for key in keys:
		var cell := VBoxContainer.new()
		cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cell.add_theme_constant_override("separation", Palette.px(4))
		var row := HBoxContainer.new()
		var label := Label.new()
		label.theme_type_variation = &"StatLabel"
		label.text = TextFormat.line(key.capitalize())
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var value := Label.new()
		value.theme_type_variation = &"StatLabel"
		value.add_theme_color_override("font_color", Palette.muted)
		var delta := Label.new()
		delta.theme_type_variation = &"StatLabel"
		delta.modulate.a = 0.0
		row.add_child(label)
		row.add_child(delta)
		row.add_child(value)
		row.add_theme_constant_override("separation", Palette.px(6))
		var bar := ProgressBar.new()
		bar.max_value = LifeConst.STAT_MAX
		bar.show_percentage = false
		bar.custom_minimum_size = Vector2(0, STAT_BAR_HEIGHT)
		if Palette.stat_colors.has(key):
			bar.theme_type_variation = StringName("StatBar_" + key)
		cell.add_child(row)
		cell.add_child(bar)
		grid.add_child(cell)
		into[key] = {"value": value, "bar": bar, "delta": delta, "shown": -1}


static func _set_bar(cell: Dictionary, value: int) -> void:
	(cell["bar"] as ProgressBar).value = value
	(cell["value"] as Label).text = "%d%%" % value


static func _initials(full_name: String) -> String:
	var letters := ""
	for word in full_name.split(" ", false):
		letters += word.left(1).to_upper()
	return letters.left(2)


func _update_repeat() -> void:
	_repeat.text = _repeat_text
	_repeat.visible = _tab == 0 and not _repeat_text.is_empty()
	_fit_repeat()
	_update_latest()


# The Repeat pill hugs its text but stops short of Age Up, shortening the text with "…".
func _fit_repeat() -> void:
	var age_up_size := _age_up.get_combined_minimum_size()
	var room := (_age_up.get_parent() as Control).size.x - age_up_size.x \
			- Palette.px(FLOAT_SIDE * 2 + FLOAT_GAP)
	_repeat.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
	var natural := _repeat.get_combined_minimum_size().x
	if natural > room:
		_repeat.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_repeat.offset_right = _repeat.offset_left + minf(natural, maxf(room, 0.0))
	# The pill's middle lines up with Age Up's.
	var height := _repeat.get_combined_minimum_size().y
	var middle := _age_up.offset_bottom - age_up_size.y / 2.0
	_repeat.offset_bottom = middle + height / 2.0
	_repeat.offset_top = _repeat.offset_bottom - height


# The name hugs its text so the chevron sits right after it; long names end in "…".
# Gender-tinted initials tile, and the ♂/♀ icon between the name and the chevron.
func _show_gender(gender: String) -> void:
	var look := PeoplePage.avatar_look(gender, &"Avatar")
	(%Avatar as Control).theme_type_variation = look[0]
	_avatar.theme_type_variation = look[1]
	if _gender_icon != null:
		_gender_icon.queue_free()
	_gender_icon = PeoplePage.gender_icon(gender)
	if _gender_icon != null:
		_gender_icon.custom_minimum_size = Vector2.ONE * Palette.px(18)
		_name_row.add_child(_gender_icon)
		_name_row.move_child(_gender_icon, _name.get_index() + 1)
	_fit_name()


func _fit_name() -> void:
	var font := _name.get_theme_font("font")
	var width := font.get_string_size(_name.text, HORIZONTAL_ALIGNMENT_LEFT, -1,
			_name.get_theme_font_size("font_size")).x
	var room := _name_row.size.x - Palette.px(18) \
			- float(_name_row.get_theme_constant("separation"))
	if is_instance_valid(_gender_icon) and not _gender_icon.is_queued_for_deletion():
		room -= _gender_icon.custom_minimum_size.x \
				+ float(_name_row.get_theme_constant("separation"))
	_name.custom_minimum_size.x = minf(ceilf(width), maxf(room, 0.0))


func _page_name(index: int) -> String:
	return _work_name if index == 2 else TextFormat.line(PAGE_TITLES[index])


# Tab content: icon over its label, with a pill behind the icon when the tab is open.
func _build_tab(button: Button, icon: Texture2D, tab_name: String) -> Dictionary:
	var column := UiKit.vbox(3)
	column.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	var pill := PanelContainer.new()
	pill.theme_type_variation = &"NavPill"
	pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pill.custom_minimum_size = Vector2(Palette.px(TAB_PILL.x), Palette.px(TAB_PILL.y))
	pill.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	pill.self_modulate.a = 0.0
	var image := TextureRect.new()
	image.texture = icon
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	image.custom_minimum_size = Vector2(Palette.px(TAB_ICON), Palette.px(TAB_ICON))
	image.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	image.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pill.add_child(image)
	var label := UiKit.label(TextFormat.line(tab_name), &"NavTab")
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(pill)
	column.add_child(label)
	button.add_child(column)
	return {"pill": pill, "icon": image, "label": label}


func _style_tab(index: int, open: bool) -> void:
	var parts := _tab_parts[index]
	(parts["pill"] as Control).self_modulate.a = 1.0 if open else 0.0
	(parts["icon"] as Control).modulate = Palette.primary_pressed if open else Palette.muted
	var label := parts["label"] as Label
	label.theme_type_variation = &"NavTabActive" if open else &"NavTab"


func _on_feed_scrolled() -> void:
	_update_latest()
	if _anchor != null:
		return
	if _scroll.scroll_vertical < LOAD_EARLIER_THRESHOLD and _rendered_start > _log_base:
		_load_earlier()
		# Layout settles over a few frames; then the anchor lets go.
		await get_tree().create_timer(0.25).timeout
		_anchor = null


func _update_latest() -> void:
	var bar := _scroll.get_v_scroll_bar()
	var behind := bar.max_value - bar.page - _scroll.scroll_vertical
	_latest.visible = _tab == 0 and behind > LATEST_THRESHOLD


func _scroll_to_latest() -> void:
	var target := int(_scroll.get_v_scroll_bar().max_value)
	if Settings.reduce_motion:
		_scroll.scroll_vertical = target
		return
	create_tween().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC) \
			.tween_property(_scroll, "scroll_vertical", target, PAGE_SLIDE_SECONDS * 2)


# The new page slides in from the right (deeper) or left (back to Life) and fades in.
func _slide_in(page: Control, direction: int) -> void:
	# Offsets (not position) so a page shown before the first layout still ends full size.
	var shift := direction * get_viewport_rect().size.x * 0.25
	page.offset_left = shift
	page.offset_right = shift
	page.modulate.a = 0.0
	var tween := create_tween().set_parallel().set_ease(Tween.EASE_OUT) \
			.set_trans(Tween.TRANS_CUBIC)
	tween.tween_property(page, "offset_left", 0.0, PAGE_SLIDE_SECONDS)
	tween.tween_property(page, "offset_right", 0.0, PAGE_SLIDE_SECONDS)
	tween.tween_property(page, "modulate:a", 1.0, PAGE_SLIDE_SECONDS)


# Stat cell: the bar grows to the new value and a "+3" / "−5" badge shows for a moment.
# The first value (a new screen) is set without animation.
func _set_stat(cell: Dictionary, value: int) -> void:
	var old: int = cell["shown"]
	cell["shown"] = value
	var bar := cell["bar"] as ProgressBar
	(cell["value"] as Label).text = "%d%%" % value
	if old < 0 or old == value or not is_inside_tree():
		bar.value = value
		return
	var delta := cell["delta"] as Label
	delta.text = "%+d" % (value - old) if value > old else "−%d" % (old - value)
	delta.add_theme_color_override("font_color",
			Palette.positive if value > old else Palette.negative)
	if cell.has("tween"):
		(cell["tween"] as Tween).kill()
	delta.modulate.a = 1.0
	var calm := Settings.reduce_motion  # badge still shows; the bar jumps and nothing fades
	var tween := create_tween()
	tween.tween_property(bar, "value", float(value), 0.0 if calm else BAR_SECONDS) \
			.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tween.tween_interval(DELTA_SECONDS)
	tween.tween_property(delta, "modulate:a", 0.0, 0.0 if calm else TOAST_FADE_SECONDS)
	cell["tween"] = tween


# A tap (not a drag) on the initials or the name opens the character sheet.
func _on_identity_input(event: InputEvent) -> void:
	var press := event as InputEventMouseButton
	if press == null or press.button_index != MOUSE_BUTTON_LEFT:
		return
	if press.pressed:
		_tap_start = press.global_position
	elif _tap_start != Vector2.INF:
		if press.global_position.distance_to(_tap_start) < Palette.px(SWIPE_START):
			character_requested.emit()
		_tap_start = Vector2.INF


func _begin_swipe() -> void:
	_swiping = true
	if _swipe_tween != null:
		_swipe_tween.kill()
	var page := _pages[_tab]
	# Life shows underneath; the page gets a solid background and a shadow while it moves.
	_pages[0].visible = true
	var box := StyleBoxFlat.new()
	box.bg_color = Palette.bg
	box.shadow_color = Color(0, 0, 0, 0.2)
	box.shadow_size = Palette.px(12)
	page.add_theme_stylebox_override("panel", box)
	_swipe_arrow.show()


func _drag_swipe(distance: float) -> void:
	var page := _pages[_tab]
	page.offset_left = distance
	page.offset_right = distance
	var progress := clampf(distance / (page.size.x * SWIPE_BACK_SHARE), 0.0, 1.0)
	_swipe_arrow.modulate.a = progress
	_swipe_arrow.scale = Vector2.ONE * lerpf(0.6, 1.0, progress)
	_swipe_arrow.pivot_offset = _swipe_arrow.size / 2.0


func _end_swipe(distance: float) -> void:
	_swiping = false
	var page := _pages[_tab]
	var back := distance >= page.size.x * SWIPE_BACK_SHARE
	var target := page.size.x if back else 0.0
	var seconds := 0.0 if Settings.reduce_motion else PAGE_SLIDE_SECONDS
	_swipe_tween = create_tween().set_parallel().set_ease(Tween.EASE_OUT) \
			.set_trans(Tween.TRANS_CUBIC)
	_swipe_tween.tween_property(page, "offset_left", target, seconds)
	_swipe_tween.tween_property(page, "offset_right", target, seconds)
	_swipe_tween.tween_property(_swipe_arrow, "modulate:a", 0.0, seconds)
	_swipe_tween.chain().tween_callback(_finish_swipe.bind(page, back))


func _finish_swipe(page: Control, back: bool) -> void:
	page.offset_left = 0.0
	page.offset_right = 0.0
	page.remove_theme_stylebox_override("panel")
	_swipe_arrow.hide()
	if back:
		show_tab(0, false)
	else:
		_pages[0].visible = false


func _on_age_up_down() -> void:
	_hold_fired = false
	_hold_timer.start(HOLD_DELAY)


func _on_age_up_pressed() -> void:
	if _hold_fired:
		_hold_fired = false
		return
	age_up_requested.emit()


# Keeps ageing while held; stops as soon as a popup (event, court, result) opens.
func _on_hold_tick() -> void:
	if not _age_up.is_pressed() or is_modal_open() or not _age_up.is_visible_in_tree():
		return
	_hold_fired = true
	age_up_requested.emit()
	if is_inside_tree() and not is_modal_open():
		_hold_timer.start(HOLD_REPEAT)
