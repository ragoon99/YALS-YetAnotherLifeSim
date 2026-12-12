class_name LifeScreen
extends Control
## Main play screen. Life (header, yearly feed, nav with Age Up) is home; People, Work, Money
## and Activities open as full pages with a back header. Also owns the popup and toasts.

signal age_up_requested
signal choice_made(index: int)
signal result_closed
signal person_selected(person_id: int)
signal activity_selected(activity_id: String)
signal work_action_selected(action_id: String)
signal money_action_selected(action_id: String)
signal family_tree_requested
signal repeat_requested

const TOAST_SECONDS := 2.5
## Oldest feed lines are dropped past this many nodes, so long lives stay fast on phones
## (the whole log is still saved).
const MAX_FEED_NODES := 300
const PAGE_TITLES: Array[String] = ["", "People", "Work", "Money", "Activities"]
const FEED_JOIN := {&"FeedSingle": &"FeedTop", &"FeedBottom": &"FeedMid"}
const STAT_BAR_HEIGHT := 15
# Holding Age Up: first extra year after HOLD_DELAY, then one every HOLD_REPEAT seconds.
const HOLD_DELAY := 0.45
const HOLD_REPEAT := 0.3
const FEED_BOTTOM := 30
# Motion: stat change badges, page slides, toast fades.
const DELTA_SECONDS := 2.5
const BAR_SECONDS := 0.4
const PAGE_SLIDE_SECONDS := 0.18
const TOAST_FADE_SECONDS := 0.2
# Feed scrolled up by more than this (px) shows the "Latest" button.
const LATEST_THRESHOLD := 300
# The floating buttons sit above the nav; the "Latest" one stacks over "Repeat" when both show.
const FLOAT_BOTTOM := -76
const FLOAT_STEP := 90
const FEED_BOTTOM_WITH_PILL := 170

var _toast_tween: Tween
var _tab := 0
var _hold_timer: Timer
var _hold_fired := false  # the hold already aged up, so the release press is ignored
var _repeat_text := ""
var _bars: Dictionary = {}  # stat key -> {"value": Label, "bar": ProgressBar}
var _need_bars: Dictionary = {}  # time-slot need -> {"value": Label, "bar": ProgressBar}
var _slots := ""  # "Spring · 2 of 3 slots left" in time-slot mode
var _rendered_entries := 0
var _last_feed_age := -1
var _last_line: Label  # newest feed line, joined into one card with its year's next line
var _follow_feed := false  # scroll to the newest entry once the layout has grown
var _player: LifeCharacter
var _place := ""  # "City, Country", or "" without country data
var _status := ""  # "In prison (3 years left)", "On death row" or ""

@onready var _avatar: Label = %AvatarLabel
@onready var _name: Label = %NameLabel
@onready var _info: Label = %InfoLabel
@onready var _bank: Label = %BankLabel
@onready var _header: Control = %Header
@onready var _page_header: Control = %PageHeader
@onready var _page_title: Label = %PageTitle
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
# Index into _pages for each nav button; Life (0) has none, it is where the nav lives.
@onready var _tabs: Dictionary = {1: %PeopleTab, 2: %WorkTab, 3: %MoneyTab, 4: %ActivitiesTab}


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
	(%BackButton as Button).pressed.connect(show_tab.bind(0))
	_family_link.pressed.connect(family_tree_requested.emit)
	_scroll.get_v_scroll_bar().changed.connect(_on_feed_range_changed)
	_modal.choice_selected.connect(choice_made.emit)
	_modal.dismissed.connect(result_closed.emit)
	_people.person_selected.connect(person_selected.emit)
	_people.family_tree_requested.connect(family_tree_requested.emit)
	_work.work_action_selected.connect(work_action_selected.emit)
	_money.money_action_selected.connect(money_action_selected.emit)
	_activities.activity_selected.connect(activity_selected.emit)
	for i: int in _tabs:
		(_tabs[i] as Button).pressed.connect(show_tab.bind(i))
	show_tab(0)
	_modal.hide()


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


func show_tab(index: int) -> void:
	if index != _tab and is_inside_tree() and not Settings.reduce_motion:
		_slide_in(_pages[index], 1 if index != 0 else -1)
	_tab = index
	for i in _pages.size():
		_pages[i].visible = i == index
	var home := index == 0
	_header.visible = home
	_nav.visible = home
	_page_header.visible = not home
	_page_title.text = TextFormat.line(PAGE_TITLES[index]) if not home else ""
	_family_link.visible = index == 1
	_update_repeat()
	_update_latest()


## Text for the floating repeat pill ("" hides it). Shown on the Life tab only.
func set_repeat(text: String) -> void:
	_repeat_text = text
	_update_repeat()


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
	_append_feed(state.life_log)
	_people.show_people(state)
	_work.show_attributes(p)
	_activities.show_activities(Activities.available(state))


## Work data comes from the session (it needs the careers catalog), so main.gd passes it down.
func show_work(summary: Dictionary, actions: Array[Dictionary]) -> void:
	_work.show_work(summary, actions)


## Money data also comes from the session (it needs the assets catalog).
func show_money(summary: Dictionary, actions: Array[Dictionary]) -> void:
	_money.show_money(summary, actions)


func show_event(text: String, labels: Array[String]) -> void:
	_modal.show_event(text, labels)


func show_person(info: Dictionary, labels: Array[String]) -> void:
	_modal.show_person(info, labels)


func show_result(text: String, tag: String) -> void:
	_modal.show_result(text, tag)


func hide_modal() -> void:
	_modal.hide()


# "Age 30 · Spring · 2 of 3 slots left · Port Hustle, Amerigo" (prison status replaces the place).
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


func _append_feed(entries: Array[Dictionary]) -> void:
	if _rendered_entries > entries.size():  # a different life was loaded
		for child in _feed.get_children():
			child.queue_free()
		_rendered_entries = 0
		_last_feed_age = -1
		_last_line = null
	for i in range(_rendered_entries, entries.size()):
		var entry := entries[i]
		var line := Label.new()
		line.text = entry["text"]
		line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		if entry["age"] != _last_feed_age or _last_line == null:
			_last_feed_age = entry["age"]
			var header := Label.new()
			header.text = TextFormat.line("Age %d") % _last_feed_age
			header.theme_type_variation = &"AgeLabel"
			_feed.add_child(header)
			line.theme_type_variation = &"FeedSingle"
		else:
			# Same year: join the previous line's card and close it at the bottom.
			_last_line.theme_type_variation = FEED_JOIN[_last_line.theme_type_variation]
			line.theme_type_variation = &"FeedBottom"
		_feed.add_child(line)
		_last_line = line
	_rendered_entries = entries.size()
	var extra := _feed.get_child_count() - MAX_FEED_NODES
	for i in maxi(extra, 0):
		var old_node := _feed.get_child(0)
		_feed.remove_child(old_node)
		old_node.queue_free()
	_reopen_first_card()
	_follow_feed = true


# After trimming, the oldest card may start mid-year: give it a top edge again.
func _reopen_first_card() -> void:
	if _feed.get_child_count() == 0:
		return
	var first := _feed.get_child(0) as Label
	match first.theme_type_variation:
		&"FeedMid":
			first.theme_type_variation = &"FeedTop"
		&"FeedBottom":
			first.theme_type_variation = &"FeedSingle"


# New labels only change the scroll range after layout, so scroll when the range updates.
func _on_feed_range_changed() -> void:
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
		value.add_theme_color_override("font_color", Palette.MUTED)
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
		if Palette.STAT_COLORS.has(key):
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
	# Room under the newest feed card so the pill doesn't cover it.
	(%LifePage as MarginContainer).add_theme_constant_override("margin_bottom",
			FEED_BOTTOM_WITH_PILL if _repeat.visible else FEED_BOTTOM)
	_update_latest()


func _on_feed_scrolled() -> void:
	_update_latest()


func _update_latest() -> void:
	var bar := _scroll.get_v_scroll_bar()
	var behind := bar.max_value - bar.page - _scroll.scroll_vertical
	_latest.visible = _tab == 0 and behind > LATEST_THRESHOLD
	var bottom := FLOAT_BOTTOM - (FLOAT_STEP if _repeat.visible else 0)
	_latest.offset_bottom = bottom
	_latest.offset_top = bottom - Palette.px(40)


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
			Palette.POSITIVE if value > old else Palette.NEGATIVE)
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
