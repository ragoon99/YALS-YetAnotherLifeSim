class_name LifeScreen
extends Control
## Main play screen: header, tabbed pages (Life, People, Work, Money, Activities) and the popup.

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

var _toast_tween: Tween
var _tab := 0
var _bars: Dictionary = {}  # stat/attribute key -> {"label": Label, "bar": ProgressBar}
var _need_bars: Dictionary = {}  # time-slot need -> {"label": Label, "bar": ProgressBar}
var _slots := ""  # "Spring · 2 of 3 slots left" in time-slot mode
var _needs_enabled := false
var _rendered_entries := 0
var _last_feed_age := -1
var _follow_feed := false  # scroll to the newest entry once the layout has grown
var _player: LifeCharacter
var _net_worth := 0
var _place := ""  # "City, Country", or "" without country data
var _status := ""  # "In prison (3 years left)", "On death row" or ""

@onready var _avatar: Label = %AvatarLabel
@onready var _name: Label = %NameLabel
@onready var _info: Label = %InfoLabel
@onready var _scroll: ScrollContainer = %FeedScroll
@onready var _feed: VBoxContainer = %FeedList
@onready var _stats: GridContainer = %StatsGrid
@onready var _attributes: GridContainer = %AttributesGrid
@onready var _needs: GridContainer = %NeedsGrid
@onready var _age_up: Button = %AgeUpButton
@onready var _attributes_toggle: Button = %AttributesToggle
@onready var _modal: EventModal = %EventModal
@onready var _toast: Control = %Toast
@onready var _toast_label: Label = %ToastLabel
@onready var _people: PeoplePage = %PeoplePage
@onready var _work: WorkPage = %WorkPage
@onready var _money: MoneyPage = %MoneyPage
@onready var _activities: ActivitiesPage = %ActivitiesPage
@onready var _pages: Array[Control] = [%LifePage, _people, _work, _money, _activities]
@onready var _tabs: Array[Button] = [%LifeTab, %PeopleTab, %WorkTab, %MoneyTab, %ActivitiesTab]


func _ready() -> void:
	_build_bars(_stats, LifeConst.BASIC_STATS, _bars)
	_build_bars(_attributes, LifeConst.ATTRIBUTES, _bars)
	_build_bars(_needs, Slots.NEEDS, _need_bars)
	_age_up.pressed.connect(age_up_requested.emit)
	_attributes_toggle.toggled.connect(_on_attributes_toggled)
	_scroll.get_v_scroll_bar().changed.connect(_on_feed_range_changed)
	_modal.choice_selected.connect(choice_made.emit)
	_modal.dismissed.connect(result_closed.emit)
	_people.person_selected.connect(person_selected.emit)
	_people.family_tree_requested.connect(family_tree_requested.emit)
	_work.work_action_selected.connect(work_action_selected.emit)
	_money.money_action_selected.connect(money_action_selected.emit)
	_activities.activity_selected.connect(activity_selected.emit)
	var group := ButtonGroup.new()
	for i in _tabs.size():
		_tabs[i].button_group = group
		_tabs[i].pressed.connect(show_tab.bind(i))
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
	_tabs[index].button_pressed = true
	_update_header_bars()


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
	_needs_enabled = state.slots.enabled
	_update_header_bars()
	for key: String in _need_bars:
		var need := roundi(state.slots.needs[key])
		_need_bars[key]["bar"].value = need
		_need_bars[key]["label"].text = "%s %d" % [TextFormat.line(key.capitalize()), need]
	_age_up.text = TextFormat.line("Next season ›") if state.slots.enabled \
			else TextFormat.line("Age Up +")
	for key: String in _bars:
		var value := Attributes.value_of(p, key)
		_bars[key]["bar"].value = value
		_bars[key]["label"].text = "%s %d" % [key.capitalize(), value]
	_append_feed(state.life_log)
	_people.show_people(state)
	_activities.show_activities(Activities.available(state))


## Work data comes from the session (it needs the careers catalog), so main.gd passes it down.
func show_work(summary: Dictionary, actions: Array[Dictionary]) -> void:
	_work.show_work(summary, actions)


## Money data also comes from the session (it needs the assets catalog).
func show_money(summary: Dictionary, actions: Array[Dictionary]) -> void:
	_net_worth = summary["net_worth"]
	_money.show_money(summary, actions)
	_update_info()


func show_event(text: String, labels: Array[String]) -> void:
	_modal.show_event(text, labels)


func show_result(text: String, tag: String) -> void:
	_modal.show_result(text, tag)


func hide_modal() -> void:
	_modal.hide()


# "Age 30 · Port Hustle, Amerigo · $12,000 cash · $250,000 net worth", then traits on
# their own line.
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
	if _net_worth == _player.money:
		parts.append(TextFormat.money(_player.money))
	else:
		parts.append(TextFormat.line("%s cash") % TextFormat.money(_player.money))
		parts.append(TextFormat.line("%s net worth") % TextFormat.money(_net_worth))
	var traits := PackedStringArray()
	for t in _player.traits:
		traits.append(t.capitalize())
	_info.text = "  ·  ".join(parts)
	if not traits.is_empty():
		_info.text += "\n" + ", ".join(traits)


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
	for i in range(_rendered_entries, entries.size()):
		var entry := entries[i]
		if entry["age"] != _last_feed_age:
			_last_feed_age = entry["age"]
			var header := Label.new()
			header.text = "Age %d" % _last_feed_age
			header.theme_type_variation = &"AgeLabel"
			_feed.add_child(header)
		var line := Label.new()
		line.theme_type_variation = &"FeedLine"
		line.text = entry["text"]
		line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_feed.add_child(line)
	_rendered_entries = entries.size()
	var extra := _feed.get_child_count() - MAX_FEED_NODES
	for i in maxi(extra, 0):
		var old_node := _feed.get_child(0)
		_feed.remove_child(old_node)
		old_node.queue_free()
	_follow_feed = true


# New labels only change the scroll range after layout, so scroll when the range updates.
func _on_feed_range_changed() -> void:
	if _follow_feed:
		_follow_feed = false
		_scroll.scroll_vertical = int(_scroll.get_v_scroll_bar().max_value)


# Each cell is a label over a thin bar; stats and needs get their own bar colour.
func _build_bars(grid: GridContainer, keys: Array[String], into: Dictionary) -> void:
	for key in keys:
		var cell := VBoxContainer.new()
		cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cell.add_theme_constant_override("separation", 6)
		var label := Label.new()
		label.theme_type_variation = &"StatLabel"
		var bar := ProgressBar.new()
		bar.max_value = LifeConst.STAT_MAX
		bar.show_percentage = false
		bar.custom_minimum_size = Vector2(0, 14)
		if Palette.STAT_COLORS.has(key):
			bar.theme_type_variation = StringName("StatBar_" + key)
		cell.add_child(label)
		cell.add_child(bar)
		grid.add_child(cell)
		into[key] = {"label": label, "bar": bar}


# Stat bars only show on the Life tab, so the other tabs get the room.
func _update_header_bars() -> void:
	var on_life := _tab == 0
	_stats.visible = on_life
	_needs.visible = on_life and _needs_enabled
	_attributes_toggle.visible = on_life
	_attributes.visible = on_life and _attributes_toggle.button_pressed


func _on_attributes_toggled(_on: bool) -> void:
	_update_header_bars()


static func _initials(full_name: String) -> String:
	var letters := ""
	for word in full_name.split(" ", false):
		letters += word.left(1).to_upper()
	return letters.left(2)
