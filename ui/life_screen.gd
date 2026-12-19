class_name LifeScreen
extends Control
## Main play screen. The Life page shows my room, how I'm doing, the latest lines of the life
## log and this year's event card; the bar below opens Work, Assets, People and Activities, with
## Age Up (or the way back to Life) in its middle. A right swipe on a page also goes back.
## Tapping the name opens the character sheet. Also owns the popup, toasts and birthday screen.

signal age_up_requested
## Years went by while Age Up was held; from_age is the age it started at.
signal hold_ended(from_age: int)
signal menu_requested
## An option picked in the popup.
signal choice_made(index: int)
## An answer to this year's event.
signal answer_made(index: int)
signal notice_acknowledged
signal outcome_requested
signal next_event_requested
signal result_closed
signal person_selected(person_id: int)
signal activity_selected(activity_id: String)
signal work_action_selected(action_id: String)
signal money_action_selected(action_id: String)
signal family_tree_requested
signal repeat_requested
signal character_requested
signal log_requested
signal modal_outside_pressed
## An action on the hobbies sheet, by option id.
signal hobby_option_selected(option_id: String)

const TOAST_SECONDS := 2.5
const PAGE_TITLES: Array[String] = ["", "People", "Work", "Assets", "Activities"]
const STAT_ICONS := {"health": "heart", "happiness": "happy", "smarts": "spark", "looks": "looks"}
# Latest log lines on the page; one fewer while an event needs room.
const LOG_ROWS := 3
const LOG_AGE_WIDTH := 58
# Money from here on is shortened ("$2.4M").
const SHORT_MONEY := 1_000_000
const LOW_NEED := 35
# Holding Age Up: first extra year after HOLD_DELAY, then one every HOLD_REPEAT seconds.
const HOLD_DELAY := 0.45
const HOLD_REPEAT := 0.3
# Motion: stat change badges, page slides, toast fades.
const DELTA_SECONDS := 2.5
const BAR_SECONDS := 0.7
const PAGE_SLIDE_SECONDS := 0.18
const TOAST_FADE_SECONDS := 0.2
const ROLL_SECONDS := 0.45
# The Age Up arrow hops when the year is done: [share of the loop, design px, ...].
const NUDGE_SECONDS := 3.6
const NUDGE: Array[float] = [0, 0, 0.12, -4, 0.22, 1, 0.3, 0]
const TAB_ICON := 20
const TAB_ICON_OPEN := 25
const TAB_FADE := 0.72
# By page index; the first is the book button.
const TAB_ICONS: Array[String] = ["book", "people", "work", "assets", "act"]
const TAB_NAMES: Array[String] = ["Life", "People", "Work", "Assets", "Activities"]
# Swipe back: a drag this far (design px) to the right, mostly sideways, starts it; letting
# go past this share of the width goes back to Life.
const SWIPE_START := 16
const SWIPE_BACK_SHARE := 0.33
# Space under the page for the floating Repeat button.
const REPEAT_ROOM := 60
const PAGE_BOTTOM := 12

## Folded to one line by the player; kept while the app runs.
static var log_folded := false

var _toast_tween: Tween
var _tab := 0
var _hold_timer: Timer
var _hold_fired := false  # the hold already aged up, so the release press is ignored
var _repeat_text := ""
var _bars: Dictionary = {}  # stat key -> {"value": Label, "bar": ProgressBar}
var _need_bars: Dictionary = {}  # time-slot need -> {"value": Label, "bar": ProgressBar}
var _slots := ""  # "Spring · 2 of 3 slots left" in time-slot mode
var _player: LifeCharacter
var _state: GameState
var _place := ""  # "City, Country", or "" without country data
var _status := ""  # "In prison (3 years left)", "On death row" or ""
var _work_name := "Work"  # the Work tab's name for the player's stage (School, Studies...)
var _tab_parts: Array[Dictionary] = []  # per tab: {"icon", "label"}; {} for Life
var _hold_from := -1  # age when the current hold started ageing, or -1
var _turned := -1  # age the log's "Age N begins" line shows, or -1
var _recap: RecapScreen
var _log_parts: Dictionary = {}  # the fold button's {"count", "latest", "arrow"}
var _tap_start := Vector2.INF  # press on the name or initials, to tell a tap from a drag
var _swipe_start := Vector2.INF
var _swiping := false
var _swipe_tween: Tween
var _nudge: Tween
var _page_turn: PageTurn
var _log_queued := false
var _unfilled: Dictionary[Control, Callable] = {}  # hidden pages and what fills them

@onready var _name: Label = %NameLabel
@onready var _age: Label = %AgeLabel
@onready var _age_clip: Control = %AgeClip
@onready var _who: Label = %WhoLabel
@onready var _info: Label = %InfoLabel
@onready var _bank_box: Control = %Bank
@onready var _bank_caption: Label = %BankCaption
@onready var _bank: Label = %BankLabel
@onready var _menu: Button = %MenuButton
@onready var _page_title: Label = %PageTitle
@onready var _stage_pill: Control = %StagePill
@onready var _stage: Label = %StageLabel
@onready var _name_row: Control = %NameRow
@onready var _swipe_arrow: Control = %SwipeArrow
@onready var _family_link: Button = %FamilyTreeLink
@onready var _page_area: Control = %Pages
@onready var _scroll: ScrollContainer = %LifePage
@onready var _room: RoomScene = %Room
@onready var _feed: VBoxContainer = %FeedList
@onready var _log_toggle: Button = %LogToggle
@onready var _stats: GridContainer = %StatsGrid
@onready var _needs: GridContainer = %NeedsGrid
@onready var _card: EventCard = %EventCard
@onready var _age_up: Button = %AgeUpButton
@onready var _badge: Control = %AgeUpBadge
@onready var _repeat: Button = %RepeatButton
@onready var _modal: EventModal = %EventModal
@onready var _toast: Control = %Toast
@onready var _toast_label: Label = %ToastLabel
@onready var _people: PeoplePage = %PeoplePage
@onready var _work: WorkPage = %WorkPage
@onready var _money: MoneyPage = %MoneyPage
@onready var _activities: ActivitiesPage = %ActivitiesPage
@onready var _pages: Array[Control] = [%LifePage, _people, _work, _money, _activities]
# Tab bar buttons by page index (the bar's order is Work, Assets, Life, People, Activities).
@onready var _tabs: Array[Button] = [%LifeTab, %PeopleTab, %WorkTab, %MoneyTab, %ActivitiesTab]


func _ready() -> void:
	for key in LifeConst.BASIC_STATS:
		_build_stat(key)
	for key in Slots.NEEDS:
		_build_need(key)
	_build_log_toggle()
	_hold_timer = Timer.new()
	_hold_timer.one_shot = true
	_hold_timer.timeout.connect(_on_hold_tick)
	add_child(_hold_timer)
	_age_up.pressed.connect(_on_age_up_pressed)
	_age_up.button_down.connect(_on_age_up_down)
	_age_up.button_up.connect(_on_age_up_released)
	_repeat.pressed.connect(repeat_requested.emit)
	_menu.pressed.connect(menu_requested.emit)
	(%NameBox as Control).gui_input.connect(_on_identity_input)
	_name_row.resized.connect(_fit_name)
	_log_toggle.pressed.connect(_on_log_toggled)
	(%LogAll as Button).pressed.connect(log_requested.emit)
	_card.choice_pressed.connect(answer_made.emit)
	_card.notice_acknowledged.connect(notice_acknowledged.emit)
	_card.outcome_pressed.connect(outcome_requested.emit)
	_card.next_pressed.connect(next_event_requested.emit)
	_family_link.pressed.connect(family_tree_requested.emit)
	SafeArea.extend_down(%NavArea as PanelContainer)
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
		_tab_parts.append({} if i == 0 else _build_tab(_tabs[i], TAB_ICONS[i], TAB_NAMES[i]))
		_tabs[i].pressed.connect(show_tab.bind(i))
	show_tab(0)
	_modal.hide()


# Swipe back: on a section page, a sideways drag to the right moves the page with the finger
# over Life; letting go far enough goes to Life. Vertical drags stay with the page's scroll.
func _input(event: InputEvent) -> void:
	if _tab == 0 or is_modal_open() or is_recap_open() or not is_visible_in_tree():
		return
	var press := event as InputEventMouseButton
	if press != null and press.button_index == MOUSE_BUTTON_LEFT:
		if press.pressed:
			_swiping = false
			_swipe_start = press.position \
					if _page_area.get_global_rect().has_point(press.position) else Vector2.INF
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


## Brief non-blocking message above the tab bar (e.g. milestones earned).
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
	var fill: Callable = _unfilled.get(_pages[index], Callable())
	_unfilled.erase(_pages[index])
	if fill.is_valid():
		fill.call()
	if animate and index != _tab and is_inside_tree() and not Settings.reduce_motion:
		_slide_in(_pages[index], 1 if index > _tab else -1)
	_tab = index
	for i in _pages.size():
		_pages[i].visible = i == index
	var home := index == 0
	_menu.visible = home
	_page_title.visible = not home
	_page_title.text = _page_name(index) if not home else ""
	_family_link.visible = index == 1
	_stage_pill.visible = index != 1
	_age_up.visible = home
	_tabs[0].visible = not home
	for i in range(1, _tab_parts.size()):
		_style_tab(i, i == index)
	_update_repeat()
	_fit_info()
	_show_room(index)


## Text for the floating repeat pill ("" hides it). Shown on the Life tab only.
func set_repeat(text: String) -> void:
	_repeat_text = text
	_update_repeat()


## The Work tab's name for the player's stage: "School" and "Studies" get a school icon.
func set_work_tab(tab_name: String) -> void:
	_work_name = tab_name
	var parts := _tab_parts[2]
	(parts["label"] as Label).text = tab_name
	(parts["icon"] as TabIcon).icon = Icons.work_tab(tab_name)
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


func is_recap_open() -> bool:
	return _recap != null


## True while this year's event needs an answer before the next year.
func needs_answer() -> bool:
	return _card.needs_answer()


## True when the popup shows an outcome with just "Continue".
func is_showing_result() -> bool:
	return _modal.visible and _modal.is_result()


func show_state(state: GameState) -> void:
	var p := state.player
	_state = state
	_player = p
	_name.text = p.full_name()
	_show_age(p.age)
	_stage.text = Skins.stage_name(Skins.for_state(state))
	_place = ""
	if state.countries != null and not state.country.is_empty():
		_place = "%s, %s" % [
			state.countries.city_name(state.country, state.city),
			state.countries.short_name(state.country),
		]
	_status = _legal_status(state.legal)
	_slots = Slots.status(state)
	_update_info()
	_show_bank(p)
	# Again for every state: the stage may have changed the buttons' colours.
	UiKit.lead_icon(_age_up, Icons.named("ageup"), 18)
	UiKit.lead_icon(_tabs[0], Icons.art("book"), 22, false)
	_needs.visible = state.slots.enabled
	for key: String in _need_bars:
		_set_need(_need_bars[key], roundi(state.slots.needs[key]))
	_age_up.text = TextFormat.line("Next season") if state.slots.enabled \
			else TextFormat.line("Age %d") % (p.age + 1)
	_age_up.accessibility_name = TextFormat.line("Go to the next season") \
			if state.slots.enabled else TextFormat.line("Age up one year")
	for key: String in _bars:
		_set_stat(_bars[key], Attributes.value_of(p, key))
	_queue_log_rows()
	_show_room(_tab)
	_card.decorate({"child": "tape", "midlife": "ribbon"}.get(Palette.skin, ""))
	_fill_page(_people, _people.show_people.bind(state))
	_fit_name()
	_fill_page(_activities, func() -> void:
		_activities.show_activities(Activities.available(state)))


## "Senior Developer · Married to Pavel · 1 cat" under the name.
func show_who(text: String) -> void:
	_who.text = text


## This year's card: kind "event", "notice", "done" or "quiet" with the matching arguments of
## EventCard's methods in info. left: events still to answer, for the badge on Age Up.
func show_card(kind: String, info: Dictionary, left := 0) -> void:
	match kind:
		"event":
			_card.show_event(info["event"])
		"notice":
			_card.show_notice(info["event"])
		"done":
			_card.show_done(info["event"], info["choice"], info["next"], info["ready"])
		"quiet":
			_card.show_quiet(info["title"], info["note"])
	_badge.visible = left > 1
	_nudge_arrow(not _card.needs_answer())
	(%AgeUpCount as Label).text = str(left)
	var event: Dictionary = info.get("event", {})
	var person := event.get("person") as LifeCharacter
	if person == null:
		_room.clear_visitor()
	elif kind == "done":
		_room.show_reaction(person, int(event["closeness"]), int(info["bond_change"]))
	else:
		_room.show_visitor(person, int(event["closeness"]))
	_queue_log_rows()


## Brings the event that needs an answer into view.
func scroll_to_card() -> void:
	show_tab(0)
	_scroll.ensure_control_visible(_card)


## A birthday: the "Turned N" tag on the room, the age rolling up and a new year in the log.
func show_turned(age: int, chips: Array[Dictionary]) -> void:
	_turned = age
	_scroll.scroll_vertical = 0
	_room.show_turned(age, chips)
	_queue_log_rows()
	if Settings.reduce_motion or not is_inside_tree():
		return
	if not is_fast_forward():
		_turn_page(age)
	_age.position.y = _age_clip.size.y
	create_tween().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK) \
			.tween_property(_age, "position:y", 0.0, ROLL_SECONDS)


func clear_turned() -> void:
	_turned = -1
	_room.clear_turned()
	_queue_log_rows()


## The full-screen birthday (see RecapScreen); it closes itself.
func show_recap(info: Dictionary) -> void:
	_close_recap()
	_recap = RecapScreen.new()
	_recap.show_recap(info)
	_recap.closed.connect(_close_recap)
	add_child(_recap)


func close_recap() -> void:
	_close_recap()


## Work data comes from the session (it needs the careers catalog), so main.gd passes it down.
func show_work(summary: Dictionary, actions: Array[Dictionary]) -> void:
	_fill_page(_work, _work.show_work.bind(summary, actions))


## Money data also comes from the session (it needs the assets catalog).
func show_money(summary: Dictionary, actions: Array[Dictionary]) -> void:
	_fill_page(_money, _money.show_money.bind(summary, actions))


## A prompt with options in the popup. hints: see EventModal.show_event.
func show_event(text: String, labels: Array[String], hints: Array[Dictionary] = []) -> void:
	_modal.show_event(text, labels, hints)


func show_person(info: Dictionary, labels: Array[String]) -> void:
	_modal.show_person(info, labels)


## See EventModal.show_result.
func show_result(text: String, tag: String, chips: Array[Dictionary] = [], note := "",
		more: Dictionary = {}) -> void:
	_modal.show_result(text, tag, chips, note, more)


func show_log(state: GameState) -> void:
	_modal.show_log(state)


func show_hobbies(info: Dictionary, banner: String) -> void:
	_modal.show_hobbies(info, banner)


func show_character(info: Dictionary) -> void:
	_modal.show_character(info)


func hide_modal() -> void:
	_modal.hide()


func _nudge_arrow(on: bool) -> void:
	if _nudge != null:
		_nudge.kill()
		_nudge = null
	_age_up.queue_redraw()  # puts the arrow back in its place
	if not on or Settings.reduce_motion or not is_inside_tree():
		return
	_nudge = create_tween().set_loops()
	_nudge.tween_method(_move_arrow, 0.0, 1.0, NUDGE_SECONDS)


func _move_arrow(at: float) -> void:
	var arrow := _age_up.get_node_or_null("LeadIcon") as Control
	if arrow != null:
		arrow.position.y = (_age_up.size.y - arrow.size.y) / 2.0 \
				+ TabIcon.sample(NUDGE, at) * Palette.SCALE


# Covers the pages, not the header and tab bar; the sparks fly off Age Up.
func _turn_page(age: int) -> void:
	var mine := get_global_transform().affine_inverse()
	var button := _age_up.get_global_rect()
	if is_instance_valid(_page_turn):
		_page_turn.queue_free()  # the next year came before the last page landed
	_page_turn = PageTurn.new(age, mine * _page_area.get_global_rect(),
			mine * Vector2(button.get_center().x, button.position.y))
	add_child(_page_turn)
	move_child(_page_turn, _toast.get_index())  # under the toast and the popup


# Hidden pages wait until they're opened: rebuilding all of them made every year stutter.
func _fill_page(page: Control, fill: Callable) -> void:
	if page.visible:
		_unfilled.erase(page)
		fill.call()
	else:
		_unfilled[page] = fill


# The place, or the prison status or season in its stead.
func _update_info() -> void:
	_info.text = _place
	if not _status.is_empty():
		_info.text = _status
	elif not _slots.is_empty():
		_info.text = "%s · %s" % [_slots, _place] if _place.is_empty() else _slots
	_info.theme_type_variation = &"PlaceLocked" if not _status.is_empty() else &"Place"
	_fit_info()


# The place takes what the title and stage leave, ending in "…".
func _fit_info() -> void:
	var font := _info.get_theme_font("font")
	var width := ceilf(font.get_string_size(_info.text, HORIZONTAL_ALIGNMENT_LEFT, -1,
			_info.get_theme_font_size("font_size")).x)
	var row := _info.get_parent() as HBoxContainer
	var room := get_viewport_rect().size.x - Palette.px(40)
	for child in row.get_children():
		var control := child as Control
		if control != _info and control.visible:
			room -= control.get_combined_minimum_size().x + row.get_theme_constant("separation")
	_info.custom_minimum_size.x = clampf(width, 0.0, maxf(room, 0.0))


func _show_age(age: int) -> void:
	_age.text = str(age)
	_age_clip.custom_minimum_size = _age.get_combined_minimum_size()


# Children have a piggy bank, babies nothing.
func _show_bank(p: LifeCharacter) -> void:
	var stage := Skins.for_age(p.age)
	_bank_box.visible = stage != "baby"
	_bank_caption.text = TextFormat.line({"child": "Piggy bank", "teen": "Savings",
			"elder": "Savings"}.get(stage, "Bank"))
	_bank.text = TextFormat.money(p.money) if absi(p.money) < SHORT_MONEY \
			else TextFormat.money_short(p.money)
	_bank.add_theme_color_override("font_color",
			Palette.negative if p.money < 0 else Palette.positive)


# The same things stand in every page's room; only the open page's is drawn.
func _show_room(tab: int) -> void:
	var state := _state
	if state == null:
		return
	var info := RoomScene.describe(state)
	match tab:
		0:
			_room.show_room("life", info)
		1:
			_page_room(_people).show_room("people", info)
		2:
			var icon := Icons.work_tab(Work.tab_label(state))
			_page_room(_work).show_room(
					{"school": "school", "retired": "life"}.get(icon, "work"), info)
		3:
			_page_room(_money).show_room("assets", info)
		4:
			_page_room(_activities).show_room("activities", info)


static func _page_room(page: Control) -> RoomScene:
	return page.get_node("%Room") as RoomScene


static func _legal_status(legal: Legal) -> String:
	if legal.death_row:
		return TextFormat.line("On death row")
	if legal.prison_years == 1:
		return TextFormat.line("In prison (1 year left)")
	if legal.prison_years > 0:
		return TextFormat.line("In prison (%d years left)") % legal.prison_years
	return ""


func _build_log_toggle() -> void:
	var row := UiKit.hbox(10)
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var book := Icons.art_rect("book", 24)
	book.custom_minimum_size.x = Palette.px(28)
	row.add_child(book)
	var column := UiKit.vbox(0)
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var title := UiKit.hbox(4)
	title.add_child(UiKit.label(TextFormat.line("Life log"), &"LogTitle"))
	var count := UiKit.label("", &"LogCount")
	title.add_child(count)
	column.add_child(title)
	var latest := UiKit.label("", &"Small")
	latest.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	column.add_child(latest)
	row.add_child(column)
	var arrow := Icons.line_rect("chevron_down", 20, Palette.accent_text)
	row.add_child(arrow)
	_log_toggle.add_child(row)
	_log_parts = {"count": count, "latest": latest, "arrow": arrow}


# One tap can change the log, the card and the year: build the rows once, after all of them.
func _queue_log_rows() -> void:
	if not _log_queued:
		_log_queued = true
		_show_log_rows.call_deferred()


# The latest lines, newest first; the world's headlines are only in the whole log.
func _show_log_rows() -> void:
	_log_queued = false
	if _state == null:
		return
	var rows := LOG_ROWS - 1 if _card.needs_answer() else LOG_ROWS
	var latest: Array[Dictionary] = []
	for i in range(_state.life_log.size() - 1, -1, -1):
		if latest.size() >= rows:
			break
		if _state.life_log[i].get("kind", "") != "news":
			latest.append(_state.life_log[i])
	(_log_parts["count"] as Label).text = "· " + _entries(_state.log_dropped
			+ _state.life_log.size())
	var line := _log_parts["latest"] as Label
	line.visible = log_folded
	line.text = TextFormat.line("Nothing yet.") if latest.is_empty() else "%s · %s" % [
			TextFormat.line("Age %d") % int(latest[0]["age"]), LifeLog.text_of(latest[0])]
	var arrow := _log_parts["arrow"] as TextureRect
	arrow.flip_v = not log_folded
	arrow.modulate = Palette.accent_text
	_log_toggle.accessibility_name = TextFormat.line("Show the life log") if log_folded \
			else TextFormat.line("Fold the life log")
	_feed.visible = not log_folded
	UiKit.clear(_feed)
	if _turned >= 0:
		_feed.add_child(_new_year_row(_turned))
	for entry in latest:
		_feed.add_child(_log_row(entry))


# "•Age 34   I won the remote." with the year's tone; this year's lines stand out.
func _log_row(entry: Dictionary) -> HBoxContainer:
	var age := int(entry["age"])
	var now := age == _player.age
	var row := UiKit.hbox(6)
	var left := UiKit.hbox(6)
	left.custom_minimum_size.x = Palette.px(LOG_AGE_WIDTH)
	left.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	left.add_child(UiKit.dot(LifeLog.tone(_state.year_score(age)), 7))
	left.add_child(UiKit.label(TextFormat.line("Age %d") % age,
			&"LogAgeNow" if now else &"LogAge"))
	row.add_child(left)
	var text := UiKit.label(LifeLog.text_of(entry), &"LogTextNow" if now else &"LogText",
			not _card.needs_answer())
	if _card.needs_answer():  # one line each, so the event fits
		text.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(text)
	var stamp := LifeLog.stamp(entry)
	if stamp != null:
		row.add_child(stamp)
	return row


func _new_year_row(age: int) -> HBoxContainer:
	var row := UiKit.hbox(8)
	for side in 2:
		var rule := HSeparator.new()
		rule.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		rule.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(rule)
	var label := UiKit.section(TextFormat.line("Age %d begins") % age)
	row.add_child(label)
	row.move_child(label, 1)
	row.add_child(UiKit.dot(LifeLog.tone(_state.year_score(age - 1)), 7))
	row.move_child(row.get_child(3), 2)
	return row


static func _entries(count: int) -> String:
	return TextFormat.line("1 entry") if count == 1 else TextFormat.line("%d entries") % count


func _on_log_toggled() -> void:
	log_folded = not log_folded
	_show_log_rows()


# An illustrated icon beside "Health  +3  82" over a thin bar in the stat's colour.
func _build_stat(key: String) -> void:
	var cell := UiKit.hbox(10)
	cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cell.add_child(Icons.art_rect(String(STAT_ICONS[key]), 24))
	var column := UiKit.vbox(5)
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var row := UiKit.hbox(5)
	var label := UiKit.label(TextFormat.line(key.capitalize()), &"LifeStat")
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var delta := UiKit.label("", &"StatDelta")
	delta.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	delta.modulate.a = 0.0
	var value := UiKit.label("", &"LifeStat")
	for part: Control in [label, delta, value]:
		row.add_child(part)
	column.add_child(row)
	var bar := UiKit.bar(0, StringName("StatBar_" + key), 5)
	column.add_child(bar)
	cell.add_child(column)
	_stats.add_child(cell)
	_bars[key] = {"value": value, "bar": bar, "delta": delta, "shown": -1}


func _build_need(key: String) -> void:
	var column := UiKit.vbox(4)
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var row := UiKit.hbox(4)
	var label := UiKit.label(TextFormat.line(key.capitalize()), &"NeedLabel")
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var value := UiKit.label("", &"NeedLabel")
	row.add_child(label)
	row.add_child(value)
	column.add_child(row)
	var bar := UiKit.bar(0, StringName("StatBar_" + key), 4)
	column.add_child(bar)
	_needs.add_child(column)
	_need_bars[key] = {"value": value, "bar": bar}


static func _set_need(cell: Dictionary, value: int) -> void:
	(cell["bar"] as ProgressBar).value = value
	var label := cell["value"] as Label
	label.text = str(value)
	label.add_theme_color_override("font_color",
			Palette.negative if value < LOW_NEED else Palette.ink)


func _update_repeat() -> void:
	_repeat.text = _repeat_text
	_repeat.visible = _tab == 0 and not _repeat_text.is_empty()
	_fit_repeat()
	(%Margin as MarginContainer).add_theme_constant_override("margin_bottom",
			Palette.px(REPEAT_ROOM if _repeat.visible else PAGE_BOTTOM))


# The Repeat pill hugs its text, shortened with "…" when the screen is too narrow.
func _fit_repeat() -> void:
	var room := get_viewport_rect().size.x - Palette.px(40)
	_repeat.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
	var wide := _repeat.get_combined_minimum_size().x > room
	if wide:
		_repeat.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_repeat.custom_minimum_size.x = room if wide else 0.0
	_repeat.reset_size()
	_repeat.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM,
			Control.PRESET_MODE_MINSIZE, Palette.px(8))


# The name hugs its text so the age follows it; long names end in "…", the age never does.
func _fit_name() -> void:
	var font := _name.get_theme_font("font")
	var width := font.get_string_size(_name.text, HORIZONTAL_ALIGNMENT_LEFT, -1,
			_name.get_theme_font_size("font_size")).x
	var room := _name_row.size.x - _age_clip.custom_minimum_size.x \
			- (_name_row.get_node("Comma") as Control).get_combined_minimum_size().x
	_name.custom_minimum_size.x = minf(ceilf(width), maxf(room, 0.0))


func _page_name(index: int) -> String:
	return _work_name if index == 2 else TextFormat.line(PAGE_TITLES[index])


# Tab content: an illustrated icon over its label.
func _build_tab(button: Button, icon: String, tab_name: String) -> Dictionary:
	var column := UiKit.vbox(4)
	column.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	var image := TabIcon.new()
	image.icon = icon
	image.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var label := UiKit.label(TextFormat.line(tab_name), &"NavTab")
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(image)
	column.add_child(label)
	button.add_child(column)
	return {"icon": image, "label": label}


func _style_tab(index: int, open: bool) -> void:
	var parts := _tab_parts[index]
	var icon := parts["icon"] as TabIcon
	icon.active = open
	icon.custom_minimum_size = Vector2(Palette.px(TAB_ICON_OPEN),
			Palette.px(TAB_ICON_OPEN if open else TAB_ICON))
	icon.modulate.a = 1.0 if open else TAB_FADE
	(parts["label"] as Label).theme_type_variation = &"NavTabActive" if open else &"NavTab"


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
	(cell["value"] as Label).text = str(value)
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


# A tap (not a drag) on the name opens the character sheet.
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
	_hold_from = -1
	_hold_timer.start(HOLD_DELAY)


func _on_age_up_released() -> void:
	_hold_timer.stop()
	var from := _hold_from
	_hold_from = -1
	if from >= 0 and _player.age > from:
		hold_ended.emit(from)


func _on_age_up_pressed() -> void:
	if _hold_fired:
		_hold_fired = false
		return
	age_up_requested.emit()


# Keeps ageing while held; stops as soon as a popup or an event that needs an answer opens.
func _on_hold_tick() -> void:
	if not _age_up.is_pressed() or not _can_hold() or not _age_up.is_visible_in_tree():
		return
	_hold_fired = true
	if _hold_from < 0:
		_hold_from = _player.age
	age_up_requested.emit()
	if is_inside_tree() and _can_hold():
		_hold_timer.start(HOLD_REPEAT)


## True while a held Age Up has already aged a year: birthdays wait for the release.
func is_fast_forward() -> bool:
	return _hold_from >= 0


func _can_hold() -> bool:
	return not is_modal_open() and not is_recap_open() and not needs_answer()


func _close_recap() -> void:
	if _recap != null:
		_recap.queue_free()
		_recap = null
