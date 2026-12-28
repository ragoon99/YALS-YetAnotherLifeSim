class_name LifeScreen
extends Control
## Main play screen. The Life page shows my room (it stays in place), how I'm doing and my years
## as a timeline, this one first with its event card; the bar below opens Work, Assets, People and Activities, with
## Age Up (or the way back to Life) in its middle. A right swipe on a page also goes back.
## Tapping the underlined name opens the character sheet. A scrolled page gets a button back to
## its top; tapping the open tab does the same. Also owns the popup, toasts and birthday screen.

signal age_up_requested
## Years went by while Age Up was held; from_age is the age it started at.
signal hold_ended(from_age: int)
signal menu_requested
## An option picked in the popup.
signal choice_made(index: int)
## An answer to this year's event.
signal answer_made(index: int)
signal card_passed_by
signal notice_acknowledged
signal next_event_requested
signal result_closed
signal person_selected(person_id: int)
## Again on a person in Recent.
signal again_requested(person_id: int)
signal activity_selected(activity_id: String)
signal work_action_selected(action_id: String)
signal work_style_selected(style: String)
signal money_action_selected(action_id: String)
signal family_tree_requested
## See PeoplePage.all_requested.
signal people_requested(section: String)
## See PeoplePage.pet_selected.
signal pet_selected(step: String, pet_id: int)
signal repeat_requested
signal character_requested
## A tap on my money.
signal books_requested
signal log_requested
## My birthday gifts, from the log.
signal gifts_requested
signal news_requested
signal modal_outside_pressed
signal shop_picked(pick: String)

const TOAST_SECONDS := 2.5
const PAGE_TITLES: Array[String] = ["", "People", "Work", "Assets", "Activities"]
const STAT_ICONS := {"health": "heart", "happiness": "happy", "smarts": "spark", "looks": "looks"}
# Latest log lines on the page.
const LOG_ROWS := 6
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
const TAB_ICON := 25
const TAB_FADE := 0.72
# By page index; the first is the book button.
const TAB_ICONS: Array[String] = ["book", "people", "work", "assets", "act"]
const TAB_NAMES: Array[String] = ["Life", "People", "Work", "Assets", "Activities"]
# Swipe back: a drag this far (design px) to the right, mostly sideways, starts it; letting
# go past this share of the width goes back to Life.
const SWIPE_START := 16
const SWIPE_BACK_SHARE := 0.33
# A sideways drag this long (design px) on the event card shows the event before or after.
const LOOK_DRAG := 48
# Space under the page for the floating Repeat button.
const REPEAT_ROOM := 60
const PAGE_BOTTOM := 12
# The Back to top button shows once a page is scrolled this far, and the page's end clears it.
const TOP_AFTER := 120
const TOP_ROOM := 72
const TOP_SECONDS := 0.25
const NAME_LINE := 1.5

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
var _status := ""  # "3 years left", "On death row" or ""
var _work_name := "Work"  # the Work tab's name for the player's stage (School, Studies...)
var _tab_parts: Array[Dictionary] = []  # per tab: {"icon", "label"}; {} for Life
var _hold_from := -1  # age when the current hold started ageing, or -1
var _recap: RecapScreen
var _tap_start := Vector2.INF  # press on the name or initials, to tell a tap from a drag
var _swipe_start := Vector2.INF
var _swiping := false
var _looking := 0  # events back from now on the card; 0 = this year's card
var _news_dot: Panel
var _card_kind := ""  # this year's card, to come back to
var _card_info: Dictionary = {}
# What this year's card said, whatever is on it while looking back.
var _now_waiting := false
var _now_done := false
var _now_told: Array[String] = []
var _swipe_tween: Tween
var _top_tween: Tween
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
@onready var _bank: Label = %BankLabel
@onready var _menu: Button = %MenuButton
@onready var _page_title: Label = %PageTitle
@onready var _stage_box: Control = %StageBox
@onready var _stage_line: StageLine = %StageLine
@onready var _stage: Label = %StageLabel
@onready var _name_row: Control = %NameRow
@onready var _swipe_arrow: Control = %SwipeArrow
@onready var _top: Button = %TopButton
@onready var _page_area: Control = %Pages
@onready var _scroll: ScrollContainer = %LifeScroll
@onready var _fade: TextureRect = %Fade
@onready var _room: RoomScene = %Room
@onready var _feed: VBoxContainer = %FeedList
@onready var _year: Label = %YearLabel
@onready var _stats: GridContainer = %StatsGrid
@onready var _needs: GridContainer = %NeedsGrid
@onready var _card: EventCard = %EventCard
@onready var _age_up: Button = %AgeUpButton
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
	_hold_timer = Timer.new()
	_hold_timer.one_shot = true
	_hold_timer.timeout.connect(_on_hold_tick)
	add_child(_hold_timer)
	_age_up.pressed.connect(_on_age_up_pressed)
	_age_up.button_down.connect(_on_age_up_down)
	_age_up.button_up.connect(_on_age_up_released)
	_repeat.pressed.connect(repeat_requested.emit)
	_menu.pressed.connect(menu_requested.emit)
	(%NameBox as Control).gui_input.connect(_on_identity_input.bind(character_requested))
	_bank_box.gui_input.connect(_on_identity_input.bind(books_requested))
	_name_row.resized.connect(_fit_name)
	_name.draw.connect(_underline_name)
	(%LogAll as Button).pressed.connect(_on_log_all)
	_build_news_button()
	_room.news_pressed.connect(news_requested.emit)
	_card.choice_pressed.connect(answer_made.emit)
	_card.passed_by.connect(card_passed_by.emit)
	_card.notice_acknowledged.connect(notice_acknowledged.emit)
	_card.next_pressed.connect(next_event_requested.emit)
	SafeArea.extend_down(%NavArea as PanelContainer)
	_modal.choice_selected.connect(choice_made.emit)
	_modal.dismissed.connect(result_closed.emit)
	_modal.visibility_changed.connect(_hold_stickers)
	_modal.outside_pressed.connect(modal_outside_pressed.emit)
	_modal.shop_picked.connect(shop_picked.emit)
	_modal.gifts_requested.connect(gifts_requested.emit)
	_people.person_selected.connect(person_selected.emit)
	_people.family_tree_requested.connect(family_tree_requested.emit)
	_people.all_requested.connect(people_requested.emit)
	_people.pet_selected.connect(pet_selected.emit)
	_money.pets_picked.connect(pet_selected.emit.bind(PetDesk.COSTS, 0))
	_people.again_requested.connect(again_requested.emit)
	_work.work_action_selected.connect(work_action_selected.emit)
	_work.work_style_selected.connect(work_style_selected.emit)
	_work.person_selected.connect(person_selected.emit)
	_work.company_selected.connect(func(id: String) -> void: shop_picked.emit("company:" + id))
	_money.money_action_selected.connect(money_action_selected.emit)
	_money.picked.connect(shop_picked.emit)
	_money.books_picked.connect(books_requested.emit)
	_activities.activity_selected.connect(activity_selected.emit)
	for i in _tabs.size():
		_tab_parts.append({} if i == 0 else _build_tab(_tabs[i], TAB_ICONS[i], TAB_NAMES[i]))
		_tabs[i].pressed.connect(_on_tab_pressed.bind(i))
		if i > 0:
			(_pages[i] as ScrollContainer).get_v_scroll_bar().value_changed.connect(
					_update_top_button.unbind(1))
	_top.pressed.connect(_scroll_to_top)
	show_tab(0)
	_modal.hide()


# Swipe back: on a section page, a sideways drag to the right moves the page with the finger
# over Life; letting go far enough goes to Life. Vertical drags stay with the page's scroll.
# On Life, a sideways drag over the event card looks back at earlier events (right) or
# forward again (left).
func _input(event: InputEvent) -> void:
	if is_modal_open() or is_recap_open() or not is_visible_in_tree():
		return
	var press := event as InputEventMouseButton
	if press != null and press.button_index == MOUSE_BUTTON_LEFT:
		if press.pressed:
			_swiping = false
			_swipe_start = press.position if _can_swipe_from(press.position) else Vector2.INF
		elif _swipe_start != Vector2.INF:
			if _swiping:
				get_viewport().set_input_as_handled()
				var distance := press.position.x - _swipe_start.x
				if _tab == 0:
					_end_look(distance)
				else:
					_end_swipe(distance)
				_swiping = false
			_swipe_start = Vector2.INF
		return
	var motion := event as InputEventMouseMotion
	if motion == null or _swipe_start == Vector2.INF:
		return
	var moved := motion.position - _swipe_start
	if not _swiping:
		var start := float(Palette.px(SWIPE_START))
		var sideways := absf(moved.x) > start and absf(moved.x) > absf(moved.y) * 2.0
		if sideways and _tab == 0:
			_swiping = true
			_card.release_touch()
		elif sideways and moved.x > 0.0:
			_begin_swipe()
		elif absf(moved.y) > start or moved.x < -start:
			_swipe_start = Vector2.INF  # a scroll, not a swipe
			return
	if _swiping:
		get_viewport().set_input_as_handled()
		if _tab == 0:
			# Nothing more that way: the words barely give.
			var step := 1 if moved.x > 0.0 else -1
			_card.drag_words(moved.x if _can_look(step) else moved.x * 0.15)
		else:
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
	if index != 0 and _looking > 0:  # Life opens on this year again
		_looking = 0
		_card.stop_words()
		_fill_card()
		_show_year()
	for i in _pages.size():
		_pages[i].visible = i == index
	var home := index == 0
	_menu.visible = home
	_page_title.visible = not home
	_page_title.text = _page_name(index) if not home else ""
	_age_up.visible = home
	_tabs[0].visible = not home
	for i in range(1, _tab_parts.size()):
		_style_tab(i, i == index)
	_update_repeat()
	_update_top_button()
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
	return _now_waiting


## True when the popup shows an outcome with just "Continue".
func is_showing_result() -> bool:
	return _modal.visible and _modal.is_result()


## again: see PeoplePage.show_people.
func show_state(state: GameState, again := {}) -> void:
	var p := state.player
	_state = state
	_player = p
	_name.text = p.full_name()
	_name.queue_redraw()  # the line follows the stage's accent
	_show_age(p.age)
	_stage.text = Skins.stage_name(LifeLook.for_state(state))
	_stage_line.share = LifeLook.progress(state)
	_stage_box.accessibility_name = LifeLook.describe_stage(state)
	_show_year()
	(%YearRow as Control).queue_redraw()
	(%CardRow as Control).queue_redraw()
	_show_fade()
	_place = ""
	if state.countries != null and not state.country.is_empty():
		_place = "%s, %s" % [
			state.countries.city_name(state.country, state.city),
			state.countries.short_name(state.country),
		]
	_status = LifeLook.time_left(state)
	_slots = Slots.status(state)
	_update_info()
	_show_bank(p)
	# Again for every state: the stage may have changed the buttons' colours.
	_style_age_up()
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
	_fill_page(_people, _people.show_people.bind(state, again))
	_fit_name()
	_fill_page(_activities, func() -> void:
		_activities.show_activities(Activities.available(state),
				p.age < Outings.ALONE_AGE))


## My job or school under the name.
func show_who(text: String) -> void:
	_who.text = text


## This year's card: kind "event", "notice", "done" or "quiet" with the matching arguments of
## EventCard's methods in info.
func show_card(kind: String, info: Dictionary) -> void:
	_card_kind = kind
	_card_info = info
	_looking = 0
	_card.stop_words()
	_fill_card()
	_now_waiting = _card.needs_answer()
	_now_done = _card.is_year_done()
	_now_told = _card.told()
	_show_year()
	_style_age_up()
	_nudge_arrow(not _now_waiting)
	var event: Dictionary = info.get("event", {})
	var person := event.get("person") as LifeCharacter
	if person == null or EventCard.has_sticker(event):
		_room.clear_visitor(person if kind == "event" else null)
	elif kind == "done":
		_room.show_reaction(person, int(event["closeness"]), int(info["bond_change"]))
	else:
		_room.show_visitor(person, int(event["closeness"]))
	_queue_log_rows()


## Brings the event that needs an answer into view.
func scroll_to_card() -> void:
	show_tab(0)
	if _looking > 0:
		_look_at(0)
	_scroll.ensure_control_visible(_card)


## Once the card has its new height: brings all of it into view.
func follow_card() -> void:
	if is_inside_tree():
		await get_tree().process_frame
	if is_inside_tree():
		_scroll.ensure_control_visible(_card)


## A birthday: the "Turned N" tag on the room and the age rolling up.
func show_turned(age: int, chips: Array[Dictionary]) -> void:
	_scroll.scroll_vertical = 0
	_room.show_turned(age, chips)
	if Settings.reduce_motion or not is_inside_tree():
		return
	if not is_fast_forward():
		_turn_page(age)
	_age.position.y = _age_clip.size.y
	create_tween().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK) \
			.tween_property(_age, "position:y", 0.0, ROLL_SECONDS)


func clear_turned() -> void:
	_room.clear_turned()


## The full-screen birthday (see RecapScreen); it closes itself.
func show_recap(info: Dictionary) -> void:
	_close_recap()
	_recap = RecapScreen.new()
	_recap.show_recap(info)
	_recap.closed.connect(_close_recap)
	add_child(_recap)
	_hold_stickers()


func close_recap() -> void:
	_close_recap()


## Work data comes from the session (it needs the careers catalog), so main.gd passes it down.
func show_work(summary: Dictionary, actions: Array[Dictionary]) -> void:
	_fill_page(_work, _work.show_work.bind(summary, actions))


## See WorkPage.play_study.
func play_study() -> void:
	_work.play_study()


## Money data also comes from the session (it needs the assets catalog).
func show_money(summary: Dictionary, actions: Array[Dictionary]) -> void:
	_fill_page(_money, _money.show_money.bind(summary, actions))


## A prompt with options in the popup. hints: see EventModal.show_event.
func show_event(text: String, labels: Array[String], hints: Array[Dictionary] = []) -> void:
	_modal.show_event(text, labels, hints)


func show_person(info: Dictionary, labels: Array[String]) -> void:
	_modal.show_person(info, labels)


func show_gifts(info: Dictionary) -> void:
	_modal.show_gifts(info)


## See EventModal.show_result.
func show_result(text: String, tag: String, chips: Array[Dictionary] = [], note := "",
		more: Dictionary = {}) -> void:
	_modal.show_result(text, tag, chips, note, more)


## See EventModal.show_sheet.
func show_sheet(sheet: Dictionary) -> void:
	_modal.show_sheet(sheet)


## See EventModal.show_back.
func show_back(to: String, on_back: Callable, end: Control = null) -> void:
	_modal.show_back(to, on_back, end)


func has_back() -> bool:
	return _modal.has_back()


## See EventModal.show_card.
func show_event_here(event: Dictionary, answered := false) -> void:
	_modal.show_card(event, answered)


func show_log(state: GameState) -> void:
	_modal.show_log(state)


func show_news(state: GameState) -> void:
	_modal.show_news(state)


## This year's headline on the room and a dot on News, until it's been read.
func update_news() -> void:
	_room.set_news(Headlines.first_sentence(Headlines.unread(_state)))
	_show_news_button()


func show_market(state: GameState) -> void:
	_modal.show_market(state)


## See EventModal.show_collection.
func show_collection(sheet: Dictionary) -> void:
	_modal.show_collection(sheet)


## See EventModal.show_list.
func show_list(sheet: Dictionary) -> void:
	_modal.show_list(sheet)


## See EventModal.show_kind. The page behind it is at its top, so what I have in the bank and
## what I'm worth can still be read.
func show_kind(sheet: Dictionary) -> void:
	_money.scroll_vertical = 0
	_modal.show_kind(sheet, _money.figures_bottom)


## See EventModal.show_company.
func show_company(state: GameState, id: String, side: String, done: String) -> void:
	_modal.show_company(state, id, side, done)


## See EventModal.show_shop.
func show_shop(shop: Dictionary, mode: int) -> void:
	_modal.show_shop(shop, mode)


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
	_page_turn.tree_exited.connect(_hold_stickers)
	_hold_stickers()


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


func _show_age(age: int) -> void:
	_age.text = str(age)
	_age_clip.custom_minimum_size = _age.get_combined_minimum_size()


# Babies have no money to show.
func _show_bank(p: LifeCharacter) -> void:
	_bank_box.visible = Skins.for_age(p.age) != "baby"
	_bank.text = TextFormat.money(p.money) if absi(p.money) < SHORT_MONEY \
			else TextFormat.money_short(p.money)
	_bank.accessibility_name = "%s: %s" % [TextFormat.line("Money"), TextFormat.money(p.money)]
	_bank.add_theme_color_override("font_color",
			Palette.negative if p.money < 0 else Palette.positive)


# Solid once the year has nothing more to ask; pale while the card has the main button.
func _style_age_up() -> void:
	_age_up.theme_type_variation = &"AgeUpReady" if _now_done else &"AgeUpButton"
	UiKit.lead_icon(_age_up, Icons.named("ageup"), 18)


# The page fades out above the tab bar, so cut-off lines say there is more.
func _show_fade() -> void:
	if _fade.texture != null and _fade.get_meta(&"paper") == Palette.bg:
		return
	_fade.set_meta(&"paper", Palette.bg)
	_fade.texture = UiKit.fade()


# The same things stand in every page's room; only the open page's is drawn.
func _show_room(tab: int) -> void:
	var state := _state
	if state == null:
		return
	var info := LifeLook.room(state)
	match tab:
		0:
			_room.show_room("life", info)
			_room.set_news(Headlines.first_sentence(Headlines.unread(state)))
		1:
			_page_room(_people).show_room("people", info)
		2:
			var icon := Icons.work_tab(Work.tab_label(state))
			_page_room(_work).show_room(
					{"school": "school", "retired": "life"}.get(icon, "work"), info)
			_work.show_place(state, info)
		3:
			_page_room(_money).show_room("assets", info)
		4:
			_page_room(_activities).show_room("activities", info)


static func _page_room(page: Control) -> RoomScene:
	return page.get_node("%Room") as RoomScene


# One tap can change the log, the card and the year: build the rows once, after all of them.
func _queue_log_rows() -> void:
	if not _log_queued:
		_log_queued = true
		_show_log_rows.call_deferred()


# The latest lines, newest first: the rest of this year under its card, then the years before.
# The world's headlines are only in the whole log, and what the card tells isn't told twice.
func _show_log_rows() -> void:
	_log_queued = false
	if _state == null:
		return
	UiKit.clear(_feed)
	var told := _now_told
	var group: VBoxContainer = null
	var group_age := -1
	var row: TimelineRow = null
	var shown := 0
	for i in range(_state.life_log.size() - 1, -1, -1):
		if shown >= LOG_ROWS:
			break
		var entry := _state.life_log[i]
		if entry.get("kind", "") == "news":
			continue
		var age := int(entry["age"])
		var now := age == _player.age
		if now and String(entry["text"]) in told:
			continue
		shown += 1
		if group == null or age != group_age:
			row = TimelineRow.new()
			row.gap = LifeLog.YEAR_GAP
			var year := UiKit.vbox(LifeLog.HEAD_GAP)
			group = UiKit.vbox(LifeLog.LINE_GAP)
			row.entries = group
			group_age = age
			if not now:
				row.mark = TimelineRow.Mark.DOT
				row.dot_color = LifeLog.tone(_state.year_score(age))
				year.add_child(UiKit.label(TextFormat.line("Age %d") % age, &"LogAge"))
			year.add_child(group)
			row.add_child(year)
			_feed.add_child(row)
		group.add_child(_log_line(entry, now))


# "I won the remote.", with the stamp for a milestone; this year's lines stand out.
func _log_line(entry: Dictionary, now: bool) -> Control:
	if entry.has("icons"):
		return LifeLog.birthday(entry, _state, gifts_requested.emit)
	var line := UiKit.hbox(6)
	var picture := LifeLog.picture(entry, _state)
	if picture != null and not LifeLog.is_big(entry):
		line.add_child(picture)
	var text := UiKit.label(LifeLog.text_of(entry), &"LogTextBig" if LifeLog.is_big(entry)
			else &"LogTextNow" if now else &"LogText", true)
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_child(text)
	if picture != null and LifeLog.is_big(entry):
		line.add_child(picture)
	var stamp := LifeLog.stamp(entry)
	if stamp != null:
		line.add_child(stamp)
	return line


# An illustrated icon beside a thin bar in the stat's colour over "Health  +3  82".
func _build_stat(key: String) -> void:
	var cell := UiKit.hbox(8)
	cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cell.add_child(Icons.art_rect(String(STAT_ICONS[key]), 24))
	var column := UiKit.vbox(2)
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var row := UiKit.hbox(5)
	var label := UiKit.label(TextFormat.line("Happy") if key == "happiness"
			else TextFormat.line(key.capitalize()), &"LifeStat")
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var delta := UiKit.label("", &"StatDelta")
	delta.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	delta.modulate.a = 0.0
	var value := UiKit.label("", &"LifeStat")
	for part: Control in [label, delta, value]:
		row.add_child(part)
	var bar := UiKit.bar(0, StringName("StatBar_" + key), 4)
	column.add_child(bar)
	column.add_child(row)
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
	var bar := UiKit.bar(0, StringName("StatBar_" + key), 4)
	column.add_child(bar)
	column.add_child(row)
	_needs.add_child(column)
	_need_bars[key] = {"value": value, "bar": bar}


static func _set_need(cell: Dictionary, value: int) -> void:
	(cell["bar"] as ProgressBar).value = value
	var label := cell["value"] as Label
	label.text = str(value)
	label.add_theme_color_override("font_color",
			Palette.negative if value < LOW_NEED else Palette.muted)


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


# The line under the name says it can be tapped.
func _underline_name() -> void:
	var line := NAME_LINE * Palette.SCALE
	_name.draw_rect(Rect2(0, _name.size.y - line, _name.size.x, line), Palette.accent_text)


func _on_tab_pressed(index: int) -> void:
	if index == _tab:
		_scroll_to_top()
	else:
		show_tab(index)


func _update_top_button() -> void:
	var page := _pages[_tab] as ScrollContainer
	_top.visible = _tab > 0 and page.scroll_vertical > Palette.px(TOP_AFTER)
	if _tab > 0:
		(page.get_node("Margin") as MarginContainer).add_theme_constant_override("margin_bottom",
				Palette.px(TOP_ROOM if _top.visible else PAGE_BOTTOM))


func _scroll_to_top() -> void:
	var page := _pages[_tab] as ScrollContainer
	if _top_tween != null:
		_top_tween.kill()
	if Settings.reduce_motion:
		page.scroll_vertical = 0
		return
	_top_tween = create_tween().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	_top_tween.tween_property(page, "scroll_vertical", 0, TOP_SECONDS)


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
	icon.custom_minimum_size = Vector2.ONE * Palette.px(TAB_ICON)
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


# A tap (not a drag) on the name opens the character sheet, one on my money its books.
func _on_identity_input(event: InputEvent, tapped: Signal) -> void:
	var press := event as InputEventMouseButton
	if press == null or press.button_index != MOUSE_BUTTON_LEFT:
		return
	if press.pressed:
		_tap_start = press.global_position
	elif _tap_start != Vector2.INF:
		if press.global_position.distance_to(_tap_start) < Palette.px(SWIPE_START):
			tapped.emit()
		_tap_start = Vector2.INF


func _can_swipe_from(at: Vector2) -> bool:
	if _tab == 0:
		return _state != null and not _past().is_empty() and _card.get_global_rect().has_point(at) \
				and _page_area.get_global_rect().has_point(at)
	return _page_area.get_global_rect().has_point(at)


# The events to look back at, newest last: not the one whose outcome is on this year's card.
func _past() -> Array[Dictionary]:
	return _state.past_events.slice(0, -1) if _card_kind == "done" else _state.past_events


func _can_look(step: int) -> bool:
	return _looking + step >= 0 and _looking + step <= _past().size()


func _end_look(distance: float) -> void:
	var step := 1 if distance > 0.0 else -1
	if absf(distance) >= Palette.px(LOOK_DRAG) and _can_look(step):
		_look_at(_looking + step)
	else:
		_card.settle_words()


# Older events come in from the left, like turning pages back.
func _look_at(back: int) -> void:
	var side := 1 if back > _looking else -1
	_looking = back
	_card.swap_words(side, _fill_card)
	_show_year()


func _fill_card() -> void:
	if _looking > 0:
		_card.show_past(_past()[-_looking])
		return
	match _card_kind:
		"event":
			_card.show_event(_card_info["event"])
		"notice":
			_card.show_notice(_card_info["event"])
		"done":
			_card.show_done(_card_info)
		"quiet":
			_card.show_quiet(_card_info["title"], _card_info["note"])


# "Age 34 ... See all" over the card, or "Age 33 · last year ... Now" while looking back.
func _show_year() -> void:
	if _looking > 0:
		var age := int(_past()[-_looking]["age"])
		_year.text = "%s · %s" % [TextFormat.line("Age %d") % age, PeoplePage.years_ago(_state, age)]
	elif _state != null:
		_year.text = TextFormat.line("Age %d") % _state.player.age
	_year.theme_type_variation = &"LogAge" if _looking > 0 else &"LogAgeNow"
	(%YearRow as TimelineRow).quiet = _looking > 0
	_show_news_button()
	(%LogAll as Button).text = TextFormat.line("Now") if _looking > 0 \
			else TextFormat.line("See all")


# A newspaper, "News" and a dot, as wide as they need.
func _build_news_button() -> void:
	var button := %NewsButton as Button
	var content := UiKit.hbox(6)
	content.alignment = BoxContainer.ALIGNMENT_CENTER
	content.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	content.add_child(Icons.art_slot("news", 20, 20))
	var text := UiKit.label(TextFormat.line("News"), &"LinkLabel")
	text.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	content.add_child(text)
	_news_dot = UiKit.dot(Palette.stamp, 8)
	content.add_child(_news_dot)
	button.add_child(content)
	var fit := func() -> void:
		button.custom_minimum_size.x = maxf(Palette.px(48),
				content.get_combined_minimum_size().x + 2 * Palette.px(12))
	content.minimum_size_changed.connect(fit)
	fit.call()
	button.pressed.connect(news_requested.emit)


# There from my first headline on; hidden while the row is about an earlier year.
func _show_news_button() -> void:
	var shown := _state != null and _looking == 0 and not Headlines.told(_state).is_empty()
	var button := %NewsButton as Button
	button.visible = shown
	(%NewsLine as ColorRect).visible = shown
	(%NewsLine as ColorRect).color = Palette.line  # follows the life stage
	if not shown:
		return
	_news_dot.visible = not Headlines.unread(_state).is_empty()
	button.accessibility_name = TextFormat.line("World news, 1 new") if _news_dot.visible \
			else TextFormat.line("World news")


func _on_log_all() -> void:
	if _looking > 0:
		_look_at(0)
	else:
		log_requested.emit()


func _begin_swipe() -> void:
	_swiping = true
	_top.hide()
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
		_update_top_button()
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
		_hold_stickers()


# Something new in the room lands once nothing covers it any more.
func _hold_stickers() -> void:
	var turning := is_instance_valid(_page_turn) and not _page_turn.is_queued_for_deletion()
	var covered := _modal.visible or _recap != null or turning
	_room.hold_stickers(covered)
	_card.hold_stickers(covered)
