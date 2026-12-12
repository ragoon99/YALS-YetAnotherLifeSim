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

const TOAST_SECONDS := 2.5
## Oldest feed lines are dropped past this many nodes, so long lives stay fast on phones
## (the whole log is still saved).
const MAX_FEED_NODES := 300
const PAGE_TITLES: Array[String] = ["", "People", "Work", "Money", "Activities"]
const FEED_JOIN := {&"FeedSingle": &"FeedTop", &"FeedBottom": &"FeedMid"}
const STAT_BAR_HEIGHT := 15

var _toast_tween: Tween
var _tab := 0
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
	_age_up.pressed.connect(age_up_requested.emit)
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
	_toast_tween = create_tween()
	_toast_tween.tween_interval(TOAST_SECONDS)
	_toast_tween.tween_callback(_toast.hide)


func show_tab(index: int) -> void:
	_tab = index
	for i in _pages.size():
		_pages[i].visible = i == index
	var home := index == 0
	_header.visible = home
	_nav.visible = home
	_page_header.visible = not home
	_page_title.text = TextFormat.line(PAGE_TITLES[index]) if not home else ""
	_family_link.visible = index == 1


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
		_set_bar(_bars[key], Attributes.value_of(p, key))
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
		row.add_child(label)
		row.add_child(value)
		var bar := ProgressBar.new()
		bar.max_value = LifeConst.STAT_MAX
		bar.show_percentage = false
		bar.custom_minimum_size = Vector2(0, STAT_BAR_HEIGHT)
		if Palette.STAT_COLORS.has(key):
			bar.theme_type_variation = StringName("StatBar_" + key)
		cell.add_child(row)
		cell.add_child(bar)
		grid.add_child(cell)
		into[key] = {"value": value, "bar": bar}


static func _set_bar(cell: Dictionary, value: int) -> void:
	(cell["bar"] as ProgressBar).value = value
	(cell["value"] as Label).text = "%d%%" % value


static func _initials(full_name: String) -> String:
	var letters := ""
	for word in full_name.split(" ", false):
		letters += word.left(1).to_upper()
	return letters.left(2)
