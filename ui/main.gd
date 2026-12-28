extends Control
## Root scene: swaps screens and connects their signals to GameManager.
## This year's events and court cases are answered on the Life page's card. The popup is shared
## by their outcomes, people, work, money, activities and the character sheet; _mode says which.
## Results list what changed (stats, money, closeness).
## Also handles the Android back button (handle_back) and keeps the UI inside the phone's
## safe area.

enum PopupMode { EVENT, PETS, PERSON, GIFTS, ACTIVITY, WORK, MONEY, CONFIRM, CHARACTER, HOBBIES, LOG,
		RAISE, OFFER, ASSET, ASSET_CONFIRM, SHOP, COURSE, FUN, SCENE, HERE, PEOPLE, SOCIAL, DESK }

const ASSETS_TAB := 3
const MAIN_MENU := preload("res://ui/main_menu.tscn")
const LIFE_SCREEN := preload("res://ui/life_screen.tscn")
# Loaded when first opened, so the menu shows sooner.
## How worn the paper is outside a life, like an adult's page, and on the obituary.
const MENU_WEAR := StartScreen.MENU_WEAR
const OBITUARY_WEAR := 0.77
const OBITUARY := "res://ui/obituary.tscn"
const PRESTIGE := "res://ui/prestige_screen.tscn"
const ORIGIN_PICKER := "res://ui/origin_picker.tscn"
const CUSTOM_LIFE := "res://ui/custom_life.tscn"
const NEW_LIFE_SHEET := "res://ui/new_life_sheet.tscn"
const FAMILY_TREE := "res://ui/family_tree.tscn"
const MINIGAMES := {
	"quiz": "res://ui/minigames/quiz_screen.tscn",
	"date": "res://ui/minigames/date_screen.tscn",
	"escape": "res://ui/minigames/escape_screen.tscn",
	"heist": "res://ui/minigames/heist_screen.tscn",
}
## Person interactions that can't be undone: the popup asks once more before doing them.
const CONFIRM_INTERACTIONS := {
	"break_up": "Break up with %s? There's no taking it back.",
	"divorce": "Divorce %s? Lawyers will be involved.",
}
## Activity -> what an event that came out of it says it's from.
const CAME_FROM := {
	"volunteer": "From volunteering",
	"oddjobs": "From my odd jobs",
}
# Android can deliver one back press as two requests a few ms apart; the second is ignored.
const BACK_DEBOUNCE_MS := 250
const PEOPLE_TAB := 1
## Holding Age Up for this many years ends in a recap.
const RECAP_YEARS := 2
const TURNED_CHIPS := 2
## The gifts a person can get, cheapest first, and the one row that opens them.
const GIFT_ACTIONS: Array[String] = ["gift_cheap", "gift", "gift_lavish"]
const GIFTS := "gifts"
## The raise talk: one row on the boss's sheet, then how much to ask for on its own sheet.
const RAISE_ACTIONS: Array[String] = ["ask_raise", "ask_raise_high"]
## After what we do together on somebody's page.
const BIG_STEPS: Array[String] = ["propose", "try_for_baby"]
const RAISE := "raise"
## Closeness from which a friend is a "Close friend" on the event card.
const CLOSE_FRIEND := 70

var _screen: Control
var _life: LifeScreen
var _mode := PopupMode.EVENT
var _person_id := 0
# Person actions, activity, work or money options shown in the popup.
var _options: Array[Dictionary] = []
# A minigame or the promotion race shown over the life screen, or null.
var _minigame: Control
var _last_back_ms := -BACK_DEBOUNCE_MS
# The interaction waiting for "yes" in PopupMode.CONFIRM.
var _confirm_interaction := ""
# Activity, work or money action whose options are in the popup.
var _source := ""
# The sheet that stays open: going out, kid games, the casino or an addiction.
var _desk: FunDesk
# The sheets about my pets.
var _pets: PetDesk
var _social: SocialDesk
var _sheets: Desk  # my gifts, or my love life
# The thing whose sheet is open (Money asset id), and its option waiting for "yes".
var _asset_id := ""
var _confirm_option: Dictionary = {}
# The degree whose page is open, from Work.options().
var _course: Dictionary = {}
# Last option picked, for the repeat pill: {"mode", "source", "person", "id"}; {} = none.
var _last_action: Dictionary = {}
# The current result came from the repeat pill, so closing it doesn't reopen the person.
var _repeating := false
# What I just did was kind, but doesn't count any more this year (see Kindness).
var _used_up := false
# Stats, money and closeness before the current choice, to list what changed on its result.
var _before: Dictionary = {}
# The page of the hobbies sheet (see _open_hobbies), and whether I'm asked if I want its job.
var _hobby := ""
var _going_pro := false
# How many events waited before the last choice, and the one that came out of it (see _open_here).
var _waiting := 0
var _here: Dictionary = {}
# The sheets I came through, the open one last: {"key", "name", "open": opens it again}.
var _trail: Array[Dictionary] = []
# The open list of people: who its buttons are, and what I looked for (see PeopleList.finders).
var _listed: Array[int] = []
var _look_for: Dictionary = {}
# My job, home, school and country before it: a sheet doesn't come back once I've moved on from it.
var _place: Array = []
# The answer just given, shown on the card until Next or the next year: {"event", "choice",
# "bond_change", what EventCard.show_done needs and "result": arguments of
# LifeScreen.show_result}; {} = none.
var _outcome: Dictionary = {}
# Events and notices of this year already dealt with.
var _handled := 0
var _next_notice := 0
# How I was at the last birthday, and when a held Age Up started ({} = not known).
var _birthday: Dictionary = {}
var _hold_start: Dictionary = {}
# Random / Custom life sheet over the obituary, or null.
var _sheet: Control  # over the obituary: a new life, or who to play on as
# The page behind every screen.
var _paper: Paper
var _motes: Motes


func _ready() -> void:
	ScrollReach.watch(get_tree())
	var from_start := _paper != null
	if from_start:
		add_child(_paper, false, Node.INTERNAL_MODE_FRONT)
	else:
		Settings.load_settings()
		Settings.apply_language()
		_paper = Paper.new()
		_motes = Motes.new()
		add_child(_paper, false, Node.INTERNAL_MODE_FRONT)
		SafeArea.fill(_paper)
		_paper.add_child(_motes)
	_apply_skin(Skins.DEFAULT)
	DisplayServer.set_system_theme_change_callback(_on_system_theme_changed)
	_apply_text_size()
	GameManager.signals.milestones_earned.connect(_on_milestones_earned)
	GameManager.signals.save_failed.connect(_on_save_failed)
	get_viewport().size_changed.connect(_apply_safe_area)
	_apply_safe_area()
	if from_start:
		add_child(_screen)
		_connect_menu(_screen as MainMenu)
		return
	HelpPage.greet(GameManager.has_save() or ProfileManager.has_profile())
	show_main_menu()


## Called before entering the tree: goes on with the page and menu of the start screen
## (ui/start.gd) instead of making its own.
func take_over(paper: Paper, motes: Motes, menu: MainMenu) -> void:
	_paper = paper
	_motes = motes
	_screen = menu


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_RESUMED:
		_on_system_theme_changed()  # the phone may have changed mode while we were away
		return
	if what != NOTIFICATION_WM_GO_BACK_REQUEST:
		return
	var now := Time.get_ticks_msec()
	if now - _last_back_ms < BACK_DEBOUNCE_MS:
		return
	_last_back_ms = now
	if not handle_back():
		SystemBars.leave(get_tree())


## Android back: closes a dismissable popup, returns to the Life tab, then to the menu
## (an event waiting for an answer is saved with the life).
## Returns false on the main menu (leave the game).
func handle_back() -> bool:
	if _screen.has_method("close_dialog") and bool(_screen.call("close_dialog")):
		return true
	if _sheet is BottomSheet:
		(_sheet as BottomSheet).closed.emit()  # over the menu, or back to the stork's questions
		return true
	if _screen is MainMenu:
		var menu := _screen as MainMenu
		return menu.go_back()
	if _sheet != null:
		_close_sheet()
		return true
	if _minigame is RaceScreen:
		_close_minigame()  # nothing is decided until a move is made
		return true
	if _minigame is AuctionScreen:
		(_minigame as AuctionScreen).go_back()
		return true
	if _minigame is QuizScreen:
		(_minigame as QuizScreen).go_back()
		return true
	if _minigame != null:
		return true  # a started minigame must be finished
	if _life == null:
		if _screen.has_signal("back_requested"):
			_screen.emit_signal("back_requested")
		else:
			show_main_menu()
		return true
	if _life.is_recap_open():
		_life.close_recap()
	elif _life.is_modal_open():
		if _life.is_showing_result() or _mode in [PopupMode.FUN, PopupMode.PETS,
				PopupMode.SOCIAL, PopupMode.DESK] \
				or not _life.has_back() \
				or not _go_back():
			_close_popup()
	elif _life.current_tab() != 0:
		_life.show_tab(0)
	else:
		show_main_menu()
	return true


func show_main_menu() -> void:
	_apply_skin(Skins.DEFAULT)
	var menu := _swap(MAIN_MENU) as MainMenu
	menu.set_continue(GameManager.save_preview())
	menu.set_prestige(_balance(), ProfileManager.profile.pure_life)
	menu.show_saved_settings()
	_connect_menu(menu)


func _connect_menu(menu: MainMenu) -> void:
	menu.new_life_requested.connect(_on_new_life)
	menu.continue_requested.connect(_on_continue)
	menu.prestige_requested.connect(show_prestige)
	menu.pure_life_toggled.connect(ProfileManager.set_pure_life)
	menu.vibration_toggled.connect(Settings.set_vibration)
	menu.time_slots_toggled.connect(Settings.set_time_slots)
	menu.gambling_toggled.connect(func(on: bool) -> void:
		Settings.set_gambling(on)
		GameManager.update_topics())
	menu.drugs_toggled.connect(func(on: bool) -> void:
		Settings.set_drugs(on)
		GameManager.update_topics())
	menu.after_dark_toggled.connect(func(on: bool) -> void:
		Settings.set_after_dark(on)
		GameManager.update_topics())
	menu.text_size_changed.connect(_on_text_size_changed)
	menu.language_changed.connect(_on_language_changed)
	menu.reduce_motion_toggled.connect(Settings.set_reduce_motion)
	menu.appearance_changed.connect(_on_appearance_changed)
	menu.crash_reports_toggled.connect(_on_crash_reports_toggled)
	menu.bug_written.connect(func(message: String, email: String, kind: String) -> void:
		menu.show_bug_sent(CrashReports.send_bug(
				message if kind == "bug" else "[%s] %s" % [kind, message], email, get_tree())))
	menu.news_read.connect(_on_news_read.bind(menu))
	menu.delete_requested.connect(_on_delete_requested)


func _on_news_read(menu: MainMenu) -> void:
	if Settings.seen_version != HelpPage.latest():
		Settings.set_seen_version(HelpPage.latest())
		menu.set_unread_news(false)


func _on_crash_reports_toggled(on: bool) -> void:
	Settings.set_crash_reports(on)
	CrashReports.apply_setting()


func _on_delete_requested() -> void:
	GameManager.delete_life()
	ProfileManager.delete_profile()
	show_main_menu()


func show_prestige(tab: int = PrestigeScreen.TREE) -> void:
	_apply_skin(Skins.DEFAULT)
	var screen := _swap(load(PRESTIGE) as PackedScene) as PrestigeScreen
	screen.show_tab(tab)
	screen.back_requested.connect(show_main_menu)
	screen.unlock_requested.connect(_on_unlock.bind(screen))
	screen.respec_requested.connect(_on_respec.bind(screen))
	_show_prestige_view(screen)


func _on_unlock(node_id: String, screen: PrestigeScreen) -> void:
	ProfileManager.unlock(node_id)
	_show_prestige_view(screen)


func _on_respec(screen: PrestigeScreen) -> void:
	ProfileManager.respec()
	_show_prestige_view(screen)


func _show_prestige_view(screen: PrestigeScreen) -> void:
	var view := PrestigeView.build(ProfileManager.profile, ProfileManager.milestones,
			ProfileManager.tree, ProfileManager.currency_short())
	view["ribbons"] = ProfileManager.ribbons.view(ProfileManager.profile)
	screen.show_view(view)


func _balance() -> String:
	return "%d %s" % [ProfileManager.profile.pp, ProfileManager.currency_short()]


func _on_milestones_earned(earned: Array[Dictionary]) -> void:
	if _life == null:
		return
	var lines := PackedStringArray()
	for m in earned:
		if GameManager.session.notices.any(func(n: Dictionary) -> bool:
				return (n.get("card", {}) as Dictionary).get("milestone", "") == m["id"]):
			continue  # it has a card
		lines.append(TextFormat.line("Milestone: %s (+%d %s)") % [
			m["name"],
			m["reward"],
			ProfileManager.currency_short(),
		])
	if not lines.is_empty():
		_life.show_toast("\n".join(lines))
	Haptics.milestone()


func _on_save_failed() -> void:
	if _life != null:
		_life.show_toast(TextFormat.line("Couldn't save your progress. Free up some storage space."))


## With the Origins "choose_country" skill, pick a birth place first. A custom life then
## shows the custom form.
func _on_new_life(custom: bool) -> void:
	if not _can_choose_country():
		if custom:
			_show_custom_life("", "")
		else:
			_start_life("", "")
		return
	_show_origin_picker(custom)


func _can_choose_country() -> bool:
	return GameManager.countries() != null \
			and Bonuses.flag(ProfileManager.bonuses_for_new_life(), "choose_country")


## country_id: the country to show picked again (back from the custom form).
func _show_origin_picker(custom: bool, country_id: String = "") -> void:
	var picker := _swap(load(ORIGIN_PICKER) as PackedScene) as OriginPicker
	picker.setup(GameManager.countries().choices(),
			Bonuses.flag(ProfileManager.bonuses_for_new_life(), "choose_city"))
	if custom:
		picker.set_next_step(true)
	if not country_id.is_empty():
		picker.select_country(country_id)
	picker.start_requested.connect(_show_custom_life if custom else _start_life)
	picker.back_requested.connect(show_main_menu)


func _show_custom_life(country_id: String, city_id: String) -> void:
	var form := _swap(load(CUSTOM_LIFE) as PackedScene) as CustomLife
	var can_choose := _can_choose_country()
	var place := ""
	if not country_id.is_empty():
		var countries := GameManager.countries()
		place = countries.short_name(country_id)
		if not city_id.is_empty():
			place = "%s, %s" % [countries.city_name(country_id, city_id), place]
	# Without a chosen place the stork picks now (still unseen), so rolled names and looks fit it.
	var stork: Array = GameManager.stork_place() if country_id.is_empty() else []
	var name_country: String = String(stork[0]) if not stork.is_empty() else country_id
	form.setup({"country": country_id, "name": place, "looks": name_country}, can_choose,
			LifeGenerator.MIN_BIRTH_YEAR, GameManager.current_year())
	form.name_roll_requested.connect(func(gender: String) -> void:
		var rolled := GameManager.random_name(name_country, gender)
		form.fill_name(String(rolled["first"]), String(rolled["last"])))
	form.start_requested.connect(func(options: Dictionary) -> void:
		options["country"] = country_id
		options["city"] = city_id
		if not stork.is_empty():
			options["stork_place"] = stork
		_begin_life(options))
	if can_choose:
		form.back_requested.connect(_show_origin_picker.bind(true, country_id))
		form.change_place_requested.connect(_show_origin_picker.bind(true, country_id))
	else:
		form.back_requested.connect(show_main_menu)


func _start_life(country_id: String, city_id: String) -> void:
	_begin_life({"country": country_id, "city": city_id})


# Before a life begins the stork may have questions, and with Three Storks there are three families.
func _begin_life(options: Dictionary) -> void:
	var asked := Origins.questions(ProfileManager.bonuses_for_new_life(), ProfileManager.profile.last_life)
	if not asked["siblings"] and not asked["trait"] and (asked["things"] as Array).is_empty():
		_choose_family(options)
		return
	_open_birth_sheet(BirthSheets.questions(asked, GameManager.traits(), _open_birth_sheet,
			func(picked: Dictionary) -> void:
				_choose_family(options.merged(picked, true))))


func _choose_family(options: Dictionary) -> void:
	if not Bonuses.flag(ProfileManager.bonuses_for_new_life(), "three_storks"):
		_be_born(-1, options)
		return
	_open_birth_sheet(BirthSheets.storks(GameManager.families(options), func(family: Dictionary) -> void:
		_be_born(int(family["seed"]), options)))


func _open_birth_sheet(sheet: BottomSheet, on_closed := _close_sheet) -> void:
	_close_sheet()
	_sheet = sheet
	add_child(sheet)
	sheet.closed.connect(on_closed)


func _be_born(seed_value: int, options: Dictionary) -> void:
	_close_sheet()
	_reset_life()
	GameManager.new_life(seed_value, options)
	_show_life()


func _show_new_life_sheet() -> void:
	_close_sheet()
	var sheet := (load(NEW_LIFE_SHEET) as PackedScene).instantiate() as NewLifeSheet
	_sheet = sheet
	add_child(sheet)  # over the whole screen, not inside the obituary's margins
	sheet.life_chosen.connect(_on_new_life)
	sheet.closed.connect(_close_sheet)


func _show_heirs() -> void:
	_close_sheet()
	var sheet := HeirSheet.new(GameManager.successors())
	_sheet = sheet
	add_child(sheet)
	sheet.heir_chosen.connect(_on_heir_chosen)
	sheet.closed.connect(_close_sheet)


func _close_sheet() -> void:
	if _sheet != null:
		remove_child(_sheet)  # out now, so the next screen is child 0
		_sheet.queue_free()
		_sheet = null


func _on_continue() -> void:
	_reset_life()
	if GameManager.continue_life():
		_show_life()
		_show_left()
	else:
		show_main_menu()


# Forgets what belonged to the life shown before.
func _reset_life() -> void:
	_last_action = {}
	_birthday = {}
	_hold_start = {}
	_start_year()


func _start_year() -> void:
	_waiting = GameManager.session.state.pending_events.size() if GameManager.session != null else 0
	_outcome = {}
	_handled = 0
	_next_notice = 0


func _show_life(tab: int = 0) -> void:
	_apply_life_skin()
	_life = _swap(LIFE_SCREEN) as LifeScreen
	_trail.clear()
	for tap: Signal in [_life.person_selected, _life.again_requested, _life.activity_selected,
			_life.work_action_selected, _life.money_action_selected]:
		tap.connect(_trail.clear.unbind(1))  # from a page: no sheet to go back to
	_life.age_up_requested.connect(_on_age_up)
	_life.choice_made.connect(_on_choice)
	_life.answer_made.connect(_on_answer)
	_life.notice_acknowledged.connect(_on_notice_acknowledged)
	_life.next_event_requested.connect(_on_next_event)
	_life.card_passed_by.connect(_on_card_passed_by)
	_life.hold_ended.connect(_on_hold_ended)
	_life.menu_requested.connect(show_main_menu)
	_life.log_requested.connect(_open_log)
	_life.gifts_requested.connect(_open_gift_box)
	_life.news_requested.connect(_open_news)
	_life.result_closed.connect(_on_result_closed)
	_life.person_selected.connect(_open_person)
	_life.again_requested.connect(_on_again)
	_life.activity_selected.connect(_open_activity)
	_life.work_action_selected.connect(_open_work)
	_life.work_style_selected.connect(_on_work_style)
	_life.money_action_selected.connect(_open_money)
	_life.family_tree_requested.connect(_show_family_tree)
	_life.people_requested.connect(_open_people)
	_life.pet_selected.connect(_open_pets)
	_life.repeat_requested.connect(_on_repeat)
	_life.character_requested.connect(_open_character)
	_life.books_requested.connect(func() -> void:
		_trail.clear()
		_open_books({}))
	_life.shop_picked.connect(_on_shop_pick)
	_life.modal_outside_pressed.connect(_close_popup)
	_life.show_tab(tab)
	_refresh()
	_next_step()


## A tap outside the sheet, or Back on one without a way back: a result counts as Continue, a
## confirm as "Never mind", other sheets just close.
func _close_popup() -> void:
	if _life.is_showing_result():
		_life.hide_modal()
		_on_result_closed()
	elif _mode == PopupMode.CONFIRM:
		_open_person(_person_id)
	elif _mode == PopupMode.ASSET_CONFIRM:
		_open_asset(_asset_id)
	elif _mode == PopupMode.COURSE:
		_open_work(_source)
	elif _mode == PopupMode.FUN:
		_desk.go_back()
	elif _mode == PopupMode.PETS:
		_pets.go_back()
	elif _mode == PopupMode.SOCIAL:
		_social.go_back()
	elif _mode == PopupMode.DESK:
		_sheets.go_back()
	else:
		_leave_sheet()


# A sheet opens. title: what the way back to it says, "" for one that nothing leads back to.
# open: how to come back to it. One I came through already drops those after it.
func _enter(key: String, title: String, open: Callable) -> void:
	var at := _trail.find_custom(func(step: Dictionary) -> bool: return step["key"] == key)
	if at >= 0:
		_trail.resize(at)
	elif not _trail.is_empty() and String(_trail[-1]["name"]).is_empty():
		_trail.pop_back()
	_trail.append({"key": key, "name": title, "open": open})


# The same for a sheet that always leads back to one certain sheet.
func _enter_under(parent: Array, key: String, title: String, open: Callable) -> void:
	_enter(parent[0], parent[1], parent[2])
	_enter(key, title, open)


# Puts the way back on the sheet just shown, if it was opened from another one.
func _show_back(end: Control = null) -> void:
	if _trail.size() > 1:
		_life.show_back(_trail[-2]["name"], _go_back, end)


func _go_back() -> bool:
	if _trail.size() < 2:
		return false
	_trail.pop_back()
	(_trail[-1]["open"] as Callable).call()
	return true


# Closes a sheet nothing was picked on, or no more.
func _leave_sheet() -> void:
	_life.hide_modal()
	if not _show_year_sheet():
		_show_news_for_me()


func _on_age_up() -> void:
	var session: LifeSession = GameManager.session
	if not _outcome.is_empty() and (session.has_pending() or session.in_court()):
		_on_next_event()  # Age Up on an answered card also means "next"
	elif _good_news_first():
		_on_notice_acknowledged()  # and so it does on good news before a question
		return
	if session.in_court() or session.has_pending():
		_point_to_card()
		return
	var state := session.state
	var before := session.snapshot()
	before["age"] = state.player.age
	before["log"] = state.log_dropped + state.life_log.size()
	if _life.is_fast_forward() and _hold_start.is_empty():
		_hold_start = before
	GameManager.age_up()
	_start_year()
	Haptics.tick()
	_refresh()
	_next_step()
	if session.is_over():
		return
	var aged := state.player.age != int(before["age"])
	if aged:
		_life.show_turned(state.player.age, _top_changes(_birthday))
		if not _life.is_fast_forward() \
				and Skins.for_age(int(before["age"])) != Skins.for_age(state.player.age):
			_show_stage_recap(before if _birthday.is_empty() else _birthday)
		_birthday = session.snapshot()
		_birthday["age"] = state.player.age
		_birthday["log"] = state.log_dropped + state.life_log.size()
	if not _life.is_fast_forward():
		_show_year_sheet()


# Age Up with something still to answer: show where.
func _point_to_card() -> void:
	var session: LifeSession = GameManager.session
	_life.scroll_to_card()
	if session.in_court():
		_life.show_toast(TextFormat.line("The court case comes first."))
		return
	var count := session.state.pending_events.size()
	_life.show_toast(TextFormat.line("1 event needs an answer first.") if count == 1
			else TextFormat.line("%d events need an answer first.") % count)


# Nothing else can be done while a court case is open.
func _court_first() -> bool:
	if not GameManager.session.in_court():
		return false
	_point_to_card()
	return true


## Age Up was let go after ageing: one recap for all the years that went by.
func _on_hold_ended(from_age: int) -> void:
	var start := _hold_start
	_hold_start = {}
	var session: LifeSession = GameManager.session
	if _life == null or session == null or session.is_over() or start.is_empty():
		return
	var age := session.state.player.age
	if age - from_age >= RECAP_YEARS:
		_life.show_recap({
			"kicker": TextFormat.line("You let go at"),
			"age": age,
			"stage": _stage_if_new(from_age, age),
			"title": TextFormat.line("%d years passed · ages %d–%d")
					% [age - from_age, from_age, age],
			"chips": _without_attributes(_changes_since(start)),
			"moments": _moments(int(start["log"])),
			"note": TextFormat.line("Holding stops early when an event needs an answer."),
			"button": TextFormat.line("Continue at %d") % age,
		})
	elif not _stage_if_new(from_age, age).is_empty():
		_show_stage_recap(start)
	_show_year_sheet()


## before: snapshot with "age" and "log" from a year ago.
func _show_stage_recap(before: Dictionary) -> void:
	var state: GameState = GameManager.session.state
	var age := state.player.age
	_life.show_recap({
		"kicker": TextFormat.line("New chapter · happy birthday, %s") % state.player.first_name,
		"age": age,
		"stage": Skins.stage_name(Skins.for_age(age)),
		"title": TextFormat.line("Your year at %d") % (age - 1),
		"chips": _without_attributes(_changes_since(before)),
		"moments": _moments(int(before["log"])),
		"note": "",
		"button": TextFormat.line("Start age %d") % age,
	})


func _stage_if_new(from_age: int, age: int) -> String:
	var stage := Skins.for_age(age)
	return "" if stage == Skins.for_age(from_age) else Skins.stage_name(stage)


# Photos of up to three log lines written since then, in the order they happened: a milestone, then
# the latest about somebody or something, then whatever else there was.
func _moments(since: int) -> Array[Control]:
	var state: GameState = GameManager.session.state
	var from := maxi(since - state.log_dropped, 0)
	var ranked: Array[Array] = [[], [], [], []]
	for i in range(state.life_log.size() - 1, from - 1, -1):
		var entry := state.life_log[i]
		var kind := String(entry.get("kind", ""))
		if Presents.is_secret(state, entry):
			continue  # its own sheet comes after this page
		if kind == "milestone":
			ranked[0 if ranked[0].is_empty() else 3].append(i)
		elif kind != "news":
			ranked[0 if kind == "present" else 1 if MomentPhoto.is_about(state, entry) else 2].append(i)
	var picked := (ranked[0] + ranked[1] + ranked[2] + ranked[3]).slice(0, RecapScreen.MAX_MOMENTS)
	picked.sort()
	var out: Array[Control] = []
	for i: int in picked:
		out.append(MomentPhoto.build(state, state.life_log[i], out.size()))
	return out


# The biggest changes since a birthday, for the tag on the room.
func _top_changes(before: Dictionary) -> Array[Dictionary]:
	var chips := _without_attributes(_changes_since(before))
	chips.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return absi(int(a["change"])) > absi(int(b["change"])))
	return chips.slice(0, TURNED_CHIPS)


# For whole years: attributes grow in every one of them, above all a child's.
static func _without_attributes(chips: Array[Dictionary]) -> Array[Dictionary]:
	return chips.filter(func(c: Dictionary) -> bool: return not c.has("attribute"))


# Daydreamer: I let this year's event pass by.
func _on_card_passed_by() -> void:
	var session: LifeSession = GameManager.session
	if not session.can_daydream():
		return
	var event := _card_event()
	_before = session.snapshot()
	_mode = PopupMode.EVENT
	_answered(event, TextFormat.line("Let it pass by"),
			{"text": GameManager.daydream(), "rolled": false, "success": true})


## An answer on the Life page's card: to a court case or this year's first event.
func _on_answer(index: int) -> void:
	var session: LifeSession = GameManager.session
	var event := _card_event()
	var options: Array = event["choices"]
	var choice := TextFormat.without_price(String((options[index] as Dictionary)["label"]))
	_mode = PopupMode.EVENT
	if session.in_court():
		_before = session.snapshot()
		var text := GameManager.do_court_option(String(session.court_options()[index]["id"]))
		_answered(event, choice, {"text": text, "rolled": false, "success": true,
				"card_chips": _changes_between(_before, session.after_verdict)})
		return
	var target := session.current_target()
	var office := String(session.current_event().get("office", ""))
	if office == "race":
		_open_race()
		return
	if office == "offer":
		_open_offer()
		return
	if session.current_event().has("scene"):
		_open_scene()
		return
	_before = session.snapshot(target)
	var result := GameManager.choose(index)
	if result.has("asks_again"):
		_refresh()
		_show_card()
		_life.follow_card()
		return
	_answered(event, choice, result, target)
	_name_new_pet(String(_outcome["text"]))
	if result.has("opens") and not session.is_over():
		_trail.clear()
		if result["opens"] == "jobs":
			_open_work("find_job")
		elif result["opens"] == "fling":
			_open_love(LoveDesk.FLING)
		else:
			_open_activity("doctor")


# An event with a sheet of its own, which stays unanswered when I close it.
func _open_scene() -> void:
	var session: LifeSession = GameManager.session
	_mode = PopupMode.SCENE
	_life.show_sheet(FunSheets.event(session.state, session.current_event(),
			session.current_target(), LifeLook.room(session.state)))


# An event that just came out of something I did, over the page I'm on; it waits on Life when I
# close it. activity: what I did, or "" with again, which opens the sheet I came from.
func _open_here(activity: String, again: Callable) -> void:
	var session: LifeSession = GameManager.session
	var state := session.state
	state.pending_events.push_front(state.pending_events.pop_back())
	_waiting = state.pending_events.size()
	_show_card()
	var data := session.current_event()
	if data.is_empty() or data.has("office"):
		return
	var target := session.current_target()
	var choices: Array = data["choices"]
	if data.has("body") or choices.any(func(c: Dictionary) -> bool: return c.has("treat")):
		_open_scene()
		return
	var event := _card_event()
	event["total"] = 1
	event.erase("can_pass")
	event["art"] = data.get("art", "")
	if data.has("scene"):
		event["text"] = FunSheets.say(state, data, data["text"], target)
		event["choices"] = FunSheets.card_choices(state, data, target)
	if CAME_FROM.has(activity):
		event["from"] = TextFormat.line(String(CAME_FROM[activity]))
	_mode = PopupMode.HERE
	_here = {"event": event, "activity": activity, "again": again}
	_life.show_event_here(event)


func _answer_here(index: int) -> void:
	var session: LifeSession = GameManager.session
	var event: Dictionary = _here["event"]
	var target := session.current_target()
	var options: Array = event["choices"]
	_before = session.snapshot(target)
	var result := GameManager.choose(index)
	if result.has("asks_again"):
		_here["event"] = _card_event()
		_life.show_event_here(_here["event"])
		return
	_answered(event, TextFormat.without_price(String((options[index] as Dictionary)["label"])),
			result, target)
	if session.is_over():
		return
	if session.in_court():
		_next_step()
		return
	_mode = PopupMode.HERE
	(_outcome["chips"] as Array).append_array(session.state.leisure.extra.get("chips", []) as Array)
	var info := _outcome.duplicate()
	info["next"] = false
	info["button"] = TextFormat.line("Continue")
	_life.show_event_here(info, true)


func _answer_scene(index: int) -> void:
	var session: LifeSession = GameManager.session
	var event := _card_event()
	var data := session.current_event()
	var target := session.current_target()
	var choice: Dictionary = data["choices"][index]
	_before = session.snapshot(target)
	var party := session.state.leisure.party
	if Party.is_waiting(session.state):  # its moment ends it: what the whole evening did
		var stats: Dictionary = _before["stats"]
		stats["happiness"] = int(stats["happiness"]) - int(party["change"]["happiness"])
		_before["money"] = int(_before["money"]) - int(party["change"]["money"])
	var result := GameManager.choose(index)
	_answered(event, FunSheets.say(session.state, data, choice["label"], target), result, target)
	if session.is_over():
		return
	_mode = PopupMode.EVENT
	var chips := _changes_since(_before)
	if target != null and target.closeness != int(_before["closeness"]):
		var change := target.closeness - int(_before["closeness"])
		chips.push_front(_chip(target.person.first_name, change, _signed(change)))
	chips.append_array((result.get("party", {}) as Dictionary).get("chips", []) as Array)
	chips.append_array(session.state.leisure.extra.get("chips", []) as Array)
	_life.show_sheet(FunSheets.event_result(session.state, data, choice, result, chips, target,
			LifeLook.room(session.state)))


# A promotion race or job offer, answered on its own screen; the outcome follows in the popup.
func _answer_office(index: int) -> void:
	var session: LifeSession = GameManager.session
	var event := _card_event()
	var data := session.current_event()
	var choice := StoryText.format(session.state, String(data["choices"][index]["label"]),
			session.current_target())
	var target := session.current_target()
	_close_minigame()
	_before = session.snapshot(target)
	var boss_before := Crew.boss(session.state)
	var result := GameManager.choose(index)
	_answered(event, choice, result, target)
	if session.is_over():
		return
	_mode = PopupMode.EVENT
	if String(result["title"]).is_empty():  # the offer, used to ask for a raise
		if boss_before != null and boss_before.is_alive():
			_person_id = boss_before.person.id
			_open_raise()
		return
	var face := result["person"] as LifeCharacter
	var chips: Array[Dictionary] = result["chips"]
	chips.append_array(_changes_since(_before))
	if target != null and target.closeness != int(_before["closeness"]) \
			and target.person != face:
		var change := target.closeness - int(_before["closeness"])
		chips.append(_chip(target.person.first_name, change, _signed(change)))
	_life.show_sheet(WorkSheets.outcome(face if face != null else session.state.player,
			face == null, result, chips, TextFormat.line(
				"Sit down" if face == null else "Back to work")))


func _open_race() -> void:
	var session: LifeSession = GameManager.session
	var data := session.current_event()
	var labels: Array[String] = []
	for choice: Dictionary in data["choices"]:
		labels.append(StoryText.format(session.state, choice["label"], session.current_target()))
	var race := RaceScreen.new()
	race.show_race(session.state, labels)
	race.move_chosen.connect(_answer_office)
	race.closed.connect(_close_minigame)
	_minigame = race
	_screen.hide()
	add_child(race)


func _open_offer() -> void:
	var session: LifeSession = GameManager.session
	_mode = PopupMode.OFFER
	var labels: Array[String] = []
	for choice: Dictionary in session.current_event()["choices"]:
		labels.append(TextFormat.line(String(choice["label"])))
	_life.show_sheet(WorkSheets.offer(session.state, labels))


# How much to ask the boss for, or not this year after all.
func _open_raise() -> void:
	var state: GameState = GameManager.session.state
	_mode = PopupMode.RAISE
	var shares: Array[float] = []
	for id in RAISE_ACTIONS:
		shares.append(float(GameManager.session.interactions.get_def(id)["share"]))
	_life.show_sheet(WorkSheets.raise_talk(state, state.find_relation(_person_id), shares))
	_enter_under(_person_step(), "raise", "", _open_raise)
	_show_back()


func _on_work_style(style: String) -> void:
	GameManager.set_work_style(style)
	_refresh()


func _answered(event: Dictionary, choice: String, result: Dictionary,
		target: Relationship = null) -> void:
	var more := {"choice": choice, "good": result["success"],
			"age": GameManager.session.state.player.age}
	var bond_change := 0
	if target != null:
		bond_change = target.closeness - int(_before["closeness"])
		if bond_change != 0:
			more.merge({"person": target.person, "before": _before["closeness"],
					"after": target.closeness})
		event["closeness"] = target.closeness
	_handled += 1
	var tag := _roll_tag(result)
	var chips := _changes_since(_before)
	if result.has("card_chips"):
		chips = result["card_chips"]
	if bond_change != 0:
		chips.push_front(_chip(target.person.first_name, bond_change,
				TextFormat.line("%s closeness") % _signed(bond_change)))
	if result.has("bond") and int(result["bond"]["change"]) != 0:
		var closer := int(result["bond"]["change"])
		chips.push_front(_chip(result["bond"]["who"], closer,
				TextFormat.line("%s closeness") % _signed(closer)))
	_outcome = {
		"event": event,
		"choice": choice,
		"bond_change": bond_change,
		"text": result["text"],
		"tag": tag,
		"good": result["success"],
		"chips": chips,
		"result": [result["text"], tag, _changes_since(_before), "", more],
	}
	_remember_event(event, choice, String(result["text"]), tag, bool(result["success"]), chips)
	_life.clear_turned()
	_refresh()
	if GameManager.session.is_over():
		_show_last_outcome()  # nothing on the page can be used any more
		return
	_show_card()
	_life.follow_card()


# The popup's Continue leads to the obituary.
func _show_last_outcome() -> void:
	_mode = PopupMode.EVENT
	var result: Array = _outcome["result"]
	var chips: Array[Dictionary] = result[2]
	var more: Dictionary = result[4]
	_life.show_result(String(result[0]), String(result[1]), chips, String(result[3]), more)


func _on_notice_acknowledged() -> void:
	var event := _card_event()
	_outcome = {"event": event, "choice": "", "bond_change": event["bond_change"]}
	var chips: Array[Dictionary] = event["chips"]
	_remember_event(event, "", "", "", true, chips)
	_handled += 1
	if _next_notice_leads_to_court() or _good_news_first():
		_outcome = {}  # its button goes straight to the case, or to the question
	_next_notice += 1
	_show_card()


func _remember_event(event: Dictionary, choice: String, outcome: String, tag: String,
		good: bool, chips: Array[Dictionary]) -> void:
	var person := event.get("person") as LifeCharacter
	var shown: Array[Dictionary] = []
	for chip in chips:
		shown.append({"kind": chip["kind"], "text": chip["text"]})
	var relation := String(event.get("relation", ""))
	if event.has("trend"):
		relation = "%s %s" % [(event["trend"] as Array)[0], relation]
	GameManager.remember_event({
		"age": GameManager.session.state.player.age,
		"text": event["text"],
		"name": person.first_name if person != null else String(event.get("kicker", "")),
		"relation": relation,
		"choice": choice,
		"outcome": outcome,
		"tag": tag,
		"good": good,
		"chips": shown,
	})


func _on_next_event() -> void:
	_outcome = {}
	_show_card()


# "$20" from "Small gift ($20)".
static func _price_of(label: String) -> String:
	return label.substr(label.rfind(" (") + 2).trim_suffix(")")


func _on_choice(index: int) -> void:
	_before = _snapshot()
	_place = _my_place()
	match _mode:
		PopupMode.ASSET:
			_on_asset_choice(index)
		PopupMode.ASSET_CONFIRM:
			if index == 0:
				_do_asset_option(_confirm_option["id"])
			else:
				_open_asset(_asset_id)
		PopupMode.PERSON:
			var interaction: String = _options[index]["id"]
			if interaction == GIFTS:
				_open_gifts()
				return
			if interaction in LoveDesk.WITH_LOVE:
				_open_love(interaction, _person_id, _person_step().slice(1))
				return
			if CONFIRM_INTERACTIONS.has(interaction):
				_ask_interaction(interaction, String(_options[index]["label"]))
				return
			if interaction == RAISE:
				_open_raise()
				return
			var at_work := _at_work()
			if not at_work:
				_remember(interaction)
			var result := GameManager.interact(_person_id, interaction)
			if at_work and result.has("title"):
				_show_outcome(result)
				return
			_show_result(result)
		PopupMode.RAISE:
			if index >= RAISE_ACTIONS.size():  # "Not this year"
				_open_person(_person_id)
				return
			_mode = PopupMode.PERSON
			_show_outcome(GameManager.interact(_person_id, RAISE_ACTIONS[index]))
		PopupMode.OFFER:
			_answer_office(index)
		PopupMode.SCENE:
			_answer_scene(index)
		PopupMode.FUN:
			_desk.choose(index)
		PopupMode.PEOPLE:
			if index < _listed.size():
				_open_person(_listed[index])
			else:
				_leave_sheet()
		PopupMode.PETS:
			_pets.choose(index)
		PopupMode.SOCIAL:
			_social.choose(index)
		PopupMode.DESK:
			_sheets.choose(index)
		PopupMode.GIFTS:
			_mode = PopupMode.PERSON
			_remember(_options[index]["id"])
			_show_result(GameManager.interact(_person_id, _options[index]["id"]))
		PopupMode.CONFIRM:
			if index == 0:
				_show_result(GameManager.interact(_person_id, _confirm_interaction))
			else:
				_open_person(_person_id)
		PopupMode.ACTIVITY:
			if index >= _options.size():  # "Cancel"
				_leave_sheet()
				return
			_remember(_options[index]["id"])
			if Minigames.is_minigame(_options[index]["id"]):
				_start_minigame(_options[index]["id"])
				return
			var text := GameManager.do_activity(_options[index]["id"])
			_refresh()
			_present(text, "")
		PopupMode.HOBBIES:
			_on_hobby_choice(index)
		PopupMode.HERE:
			_answer_here(index)
		PopupMode.WORK:
			if index >= _options.size():  # "Cancel" / "OK"
				_leave_sheet()
				return
			if _options[index].has("course"):
				_course = _options[index]
				_mode = PopupMode.COURSE
				_life.show_sheet(CourseSheets.page(GameManager.session.state, _course))
				_enter_under(["courses", TextFormat.line("Choose a course")
						if _source == "university" else TextFormat.line("Choose a program"),
						_open_work.bind(_source)], "course", "", Callable())
				_show_back()
				return
			_remember(_options[index]["id"])
			if Minigames.is_minigame(_options[index]["id"]):
				_start_minigame(_options[index]["id"])
				return
			if _options[index]["id"] == Study.BOOKS_OPTION:
				_study(Study.BOOKS_OPTION)
				return
			var text := GameManager.do_work_option(_options[index]["id"])
			_refresh()
			_present(text, "")
		PopupMode.COURSE:
			if index == 0:
				_open_work(_source)
				return
			_mode = PopupMode.WORK
			var text := GameManager.do_work_option(_course["id"])
			_refresh()
			_present(text, "")
		PopupMode.MONEY:
			if index >= _options.size():  # "Not now" / "OK"
				if not _go_back():
					_leave_sheet()
				return
			if _options[index].has("open"):  # a neighbourhood, then its homes
				_open_money(_options[index]["open"])
				return
			_remember(_options[index]["id"])
			var text := GameManager.do_money_option(_options[index]["id"])
			_refresh()
			_present(text, "")


func _ask_interaction(interaction: String, label: String) -> void:
	var r := GameManager.session.state.find_relation(_person_id)
	_mode = PopupMode.CONFIRM
	_confirm_interaction = interaction
	var prompt := TextFormat.line(String(CONFIRM_INTERACTIONS[interaction])) % r.person.first_name
	var labels: Array[String] = [label, TextFormat.line("Never mind")]
	_life.show_event(prompt, labels)
	_enter_under(_person_step(), "ask", "", _ask_interaction.bind(interaction, label))
	_show_back()


# The boss's answer, with a face and what changed.
func _show_outcome(result: Dictionary) -> void:
	_refresh()
	var chips: Array[Dictionary] = result["chips"]
	chips.append_array(_changes_since(_before))
	var face := result["person"] as LifeCharacter
	if not result["success"]:
		Haptics.fail()
	_life.show_sheet(WorkSheets.outcome(face, false, result, chips,
			TextFormat.line("Back to work")))


func _at_work() -> bool:
	var r := GameManager.session.state.find_relation(_person_id)
	return r != null and r.kind in Crew.KINDS


func _start_minigame(option_id: String) -> void:
	_life.hide_modal()
	var data := GameManager.minigame_setup(option_id)
	_minigame = (load(String(MINIGAMES[data["kind"]])) as PackedScene).instantiate()
	_screen.hide()  # only the paper shows behind the minigame
	add_child(_minigame)
	_minigame.call("setup", data)
	if _minigame is EscapeScreen:
		var state: GameState = GameManager.session.state
		(_minigame as EscapeScreen).show_sentence(LifeLook.progress(state), LifeLook.time_left(state))
	_minigame.connect("finished", _on_minigame_finished.bind(option_id))


func _on_minigame_finished(result: Dictionary, option_id: String) -> void:
	_close_minigame()
	var text := GameManager.finish_minigame(option_id, result)
	if option_id == Study.EXAM_OPTION:
		_show_studied()  # the report card told the rest
		return
	_refresh()
	if option_id == Work.ENTRANCE_EXAM and not GameManager.session.work_options(_source).is_empty():
		_open_work(_source)  # back to the courses, with my new odds
		return
	_present(text, "")


func _close_minigame() -> void:
	if _minigame != null:
		remove_child(_minigame)
		_minigame.queue_free()
		_minigame = null
		_screen.show()


func _show_result(result: Dictionary) -> void:
	_refresh()
	_used_up = result.get("used_up", false)
	_present(result["text"], _roll_tag(result), bool(result["success"]))


# "Success!" or "Failed" with a buzz for rolls, "" for plain choices.
func _roll_tag(result: Dictionary) -> String:
	if not result["rolled"]:
		return ""
	if result["success"]:
		Haptics.success()
		return TextFormat.line("Success!")
	Haptics.fail()
	return TextFormat.line("Failed")


# The result with chips for what changed since _before, and for repeated person actions a
# count and a note that each one counts for less this year.
func _present(text: String, tag: String, good := true, celebrate := {}) -> void:
	_life.clear_turned()
	var chips := _changes_since(_before)
	var r: Relationship = null
	if _in_person_mode():
		r = GameManager.session.state.find_relation(_person_id)
	if r != null and int(_before["closeness"]) >= 0:
		var change := r.closeness - int(_before["closeness"])
		chips.append(_chip(TextFormat.line("Closeness"), change,
				_signed(change) if change != 0 else "±0"))
		chips.append_array(_their_changes(r))
	var note := ""
	var good_year := r != null and _used_up
	_used_up = false
	if good_year:
		note = TextFormat.line("%s has had a good year with me already. "
				+ "Next year it counts again.") \
				% r.person.first_name
	# Asking for money always costs the same, so the note would be wrong there.
	if not good_year and r != null and r.interactions_this_year >= 2 \
			and r.last_interaction() != Interactions.ASK_MONEY:
		chips.append({"kind": "neutral", "text": TextFormat.line("%s time this year")
				% TextFormat.ordinal(r.interactions_this_year)})
		note = TextFormat.line("%s has seen a lot of you this year. Each visit counts for "
				+ "less until your next birthday.") % r.person.first_name
	_life.show_result(text, tag, chips, note, {"good": good, "celebrate": celebrate,
			"quiet_note": good_year})


# What it did to them, "Grace: Happiness +5".
func _their_changes(r: Relationship) -> Array[Dictionary]:
	var chips: Array[Dictionary] = []
	var before: Dictionary = _before["them"]
	for stat in Kindness.STATS:
		var change := r.person.get_stat(stat) - int(before.get(stat, r.person.get_stat(stat)))
		if change != 0:
			chips.append(_chip("%s: %s" % [r.person.first_name, TextFormat.line(stat.capitalize())],
					change, _signed(change)))
	return chips


func _in_person_mode() -> bool:
	return _mode in [PopupMode.PERSON, PopupMode.GIFTS, PopupMode.CONFIRM, PopupMode.RAISE]


func _snapshot() -> Dictionary:
	var session: LifeSession = GameManager.session
	_waiting = session.state.pending_events.size()
	return session.snapshot(
			session.state.find_relation(_person_id) if _in_person_mode() else null)


# Chips for stats, attributes and money that differ from a LifeSession.snapshot(), with the size of each
# change as "change" (money in steps that compare with stat points).
func _changes_since(before: Dictionary) -> Array[Dictionary]:
	var chips: Array[Dictionary] = []
	if before.is_empty() or GameManager.session == null:
		return chips
	return _changes_between(before, GameManager.session.snapshot())


static func _changes_between(before: Dictionary, after: Dictionary) -> Array[Dictionary]:
	var chips: Array[Dictionary] = []
	var before_stats: Dictionary = before["stats"]
	var after_stats: Dictionary = after["stats"]
	for key in LifeConst.BASIC_STATS:
		var change := int(after_stats[key]) - int(before_stats[key])
		if change != 0:
			chips.append(_chip(TextFormat.line(key.capitalize()), change, _signed(change)))
	for key in LifeConst.ATTRIBUTES:
		var grown := int(after["attributes"][key]) - int(before["attributes"][key])
		if grown != 0:
			var chip := _chip(Attributes.display_name(key), grown, _signed(grown))
			chip["attribute"] = true
			chips.append(chip)
	var money := int(after["money"]) - int(before["money"])
	if money != 0:
		var amount := ("+" if money > 0 else "−") + TextFormat.money(absi(money))
		var chip := _chip(TextFormat.line("Money"), money, amount)
		chip["change"] = signi(money)
		chips.append(chip)
	return chips


static func _chip(label: String, change: int, amount: String) -> Dictionary:
	var kind := "neutral" if change == 0 else ("positive" if change > 0 else "negative")
	return {"kind": kind, "text": "%s %s" % [label, amount], "change": change}


static func _signed(change: int) -> String:
	return "+%d" % change if change > 0 else "−%d" % -change


## Tapping the name: who the player is, their stats and attributes.
func _open_character() -> void:
	var state: GameState = GameManager.session.state
	var p := state.player
	_mode = PopupMode.CHARACTER
	var summary := GameManager.session.work_summary()
	var facts: Array = []
	var tab: String = summary["tab"]
	var schooling := tab in [TextFormat.line("School"), TextFormat.line("Studies")]
	facts.append([TextFormat.line("School") if schooling else TextFormat.line("Work"),
			summary["title"]])
	var side_job: Dictionary = summary.get("side_job", {})
	if not side_job.is_empty():
		facts.append([TextFormat.line("Job"), side_job["title"]])
	facts.append([TextFormat.line("Bank"), TextFormat.money(p.money)])
	if state.countries != null and not state.country.is_empty():
		facts.append([TextFormat.line("Home"), "%s, %s" % [
			state.countries.city_name(state.country, state.city),
			state.countries.short_name(state.country),
		]])
	if not p.traits.is_empty():
		var traits := PackedStringArray()
		for t in p.traits:
			traits.append(t.capitalize())
		facts.append([TextFormat.line("Traits"), ", ".join(traits)])
	var stats: Array = []
	for key in LifeConst.BASIC_STATS:
		stats.append([TextFormat.line(key.capitalize()), Attributes.value_of(p, key),
				StringName("StatBar_" + key), LifeScreen.STAT_ICONS[key]])
	var attributes: Array = []
	for key in LifeConst.ATTRIBUTES:
		attributes.append([TextFormat.line(key.capitalize()), Attributes.value_of(p, key)])
	_life.show_character({
		"person": p,
		"caption": TextFormat.line("Age %d · Generation %d") % [p.age, state.dynasty.generation],
		"facts": facts,
		"stats": stats,
		"attributes": attributes,
		"can": Abilities.rows(state),
	})


## Goes back to the sheet I picked something on, so I can keep going, or else to the page.
func _on_result_closed() -> void:
	var session: LifeSession = GameManager.session
	var repeated := _repeating
	_repeating = false
	if _mode != PopupMode.HERE and not session.is_over() and not session.in_court() \
			and session.state.pending_events.size() > _waiting:
		if _life.current_tab() == 0:  # its card is right here
			_next_step()
			return
		var after := Callable() if repeated else _sheet_again()
		_next_step()
		_open_here("", after)
		return
	if not repeated and not session.is_over() and not session.in_court():
		var open_again := _sheet_again()
		if open_again.is_valid():
			_show_card()
			open_again.call()
			return
	_next_step()


# Opens the sheet of the last choice; not valid when there is nothing more to pick on it.
func _sheet_again() -> Callable:
	var session: LifeSession = GameManager.session
	match _mode:
		PopupMode.PERSON, PopupMode.GIFTS, PopupMode.CONFIRM, PopupMode.RAISE:
			var r := session.state.find_relation(_person_id)
			if r != null and r.is_alive():
				return _open_person.bind(_person_id)
		PopupMode.ACTIVITY:
			if _has_id(session.activities(), _source) \
					and _can_pick_one(session.activity_options(_source)):
				return _open_activity.bind(_source)
		PopupMode.HOBBIES:
			return _open_hobbies.bind(_hobby)
		PopupMode.HERE:
			var activity: String = _here["activity"]
			if activity.is_empty():
				return _here["again"]
			if _has_id(session.activities(), activity) \
					and _can_pick_one(session.activity_options(activity)):
				return _open_activity.bind(activity)
		PopupMode.WORK:
			# Studying has no sheet: opening it is doing it.
			if _source != WorkPage.STUDY and _place == _my_place() \
					and _has_id(session.work_actions(), _source) \
					and _can_pick_one(session.work_options(_source)):
				return _open_work.bind(_source)
		PopupMode.MONEY:
			var action := _source.get_slice("@", 0)
			if action in ["invest", "withdraw", "mod"] and action != _source:
				return _asset_again()  # amounts or mods, from the sheet of something I own
			if _place == _my_place() and _has_id(session.money_actions(), action) \
					and (Shop.has_view(_source) or _can_pick_one(session.money_options(_source))):
				return _open_money.bind(_source)
		PopupMode.ASSET, PopupMode.ASSET_CONFIRM:
			return _asset_again()
		PopupMode.SHOP:
			if _source.begins_with("valuables:"):
				return _collection_again(_source.trim_prefix("valuables:"))
	return Callable()


func _asset_again() -> Callable:
	return Callable() if GameManager.session.money_sheet(_asset_id).is_empty() \
			else _open_asset.bind(_asset_id)


# what: the sheet a piece was bought or sold on.
func _collection_again(what: String) -> Callable:
	var state: GameState = GameManager.session.state
	match what:
		"dealer" when Collecting.can_collect(state):
			return _open_collection.bind("dealer")
		"flea" when Things.can_go(state):
			return _open_collection.bind("shops")
		_ when not state.finances.collection.pieces.is_empty():
			return _open_collection.bind("shelves")
	return Callable()


static func _can_pick_one(options: Array[Dictionary]) -> bool:
	return options.any(func(o: Dictionary) -> bool:
		return not o.get("off", false) and not o.get("short", false))


func _my_place() -> Array:
	var state: GameState = GameManager.session.state
	return [state.job, state.home, state.education.stage, state.country, state.legal.in_prison()]


func _open_news() -> void:
	_mode = PopupMode.LOG  # only read, like the log
	GameManager.read_news()
	_life.update_news()
	_trail.clear()
	_enter("news", TextFormat.line("World news"), _open_news)
	_life.show_news(GameManager.session.state)


func _open_log() -> void:
	_mode = PopupMode.LOG
	_life.show_log(GameManager.session.state)


# Where a sheet about a person leads back to, see _enter_under.
# Everybody in a section of the People page. A tap opens one, and Back leads here again, still
# showing what I looked for.
func _open_people(section: String) -> void:
	if _court_first():
		return
	_trail.clear()  # it's only on the page
	_look_for = {}
	_list_people(section)


func _list_people(section: String) -> void:
	var state: GameState = GameManager.session.state
	var people := PeoplePage.people_in(state, section)
	_mode = PopupMode.PEOPLE
	_listed.assign(people.map(func(r: Relationship) -> int: return r.person.id))
	_life.show_sheet(PeopleList.section(state, section, people, _look_for))
	_enter("people:" + section, TextFormat.line(String(PeopleList.TITLES[section])),
			_list_people.bind(section))


func _person_step() -> Array:
	var r := GameManager.session.state.find_relation(_person_id)
	return ["person:%d" % _person_id, r.person.first_name, _open_person.bind(_person_id)]


func _open_person(person_id: int) -> void:
	if _court_first():
		return
	var r := GameManager.session.state.find_relation(person_id)
	if r.kind in ["casual", "fling"] and not GameManager.session.state.legal.in_prison():
		_trail.clear()
		_open_love(LoveDesk.CASUAL if r.kind == "casual" else LoveDesk.FLING, person_id)
		return
	_mode = PopupMode.PERSON
	_person_id = person_id
	_enter("person:%d" % person_id, r.person.first_name, _open_person.bind(person_id))
	_options = _grouped_actions(r, GameManager.session.person_actions(person_id, true))
	var state: GameState = GameManager.session.state
	if r.kind in Crew.KINDS:
		_open_crew(r)
		_show_back()
		return
	var history: Array[Dictionary] = []
	for h in r.history:
		history.append({
			"age": h["age"],
			"icon": _journal_icon(h["id"]),
			"text": h["text"] if not String(h["text"]).is_empty()
					else StoryText.format(state, String(h["label"]), r),
			"delta": h["delta"],
		})
	var hints: Array[Dictionary] = []
	var icons: Array[String] = []
	var danger: Array[int] = []
	var opens: Array[int] = []
	var used: Array[int] = []
	for i in _options.size():
		var id := String(_options[i]["id"])
		var hint: Dictionary = _options[i]["hint"]
		hints.append({"text": hint.get("short", hint["text"]), "mood": hint["mood"],
				"room_for": hint.get("room_for", [])} if not hint.is_empty() else hint)
		icons.append(Icons.PERSON.get(id, Icons.ART_FALLBACK))
		if id in Icons.PERSON_DANGER:
			danger.append(i)
		if id == GIFTS:
			opens.append(i)
		if _options[i].get("used", false):
			used.append(i)
	var life := NpcLife.facts(state, r)
	if Kindness.is_unhappy(r):
		life.append({"chip": TextFormat.line("Unhappy"), "look": "ChipNegative"})
	var in_love := _is_in_love(r)
	if in_love:
		life.append({"chip": LoveDesk.mood_name(state, r), "look": "ChipGold"})
	var info := {
		"person": r.person,
		"role": "%s · %d" % [r.title(), r.person.age],
		"closeness": r.closeness,
		"bar": PeoplePage.closeness_bar(r.closeness),
		"history": history,
		"likes": GameManager.known_like(r),
		"life": life,
		"hints": hints,
		"icons": icons,
		"danger": danger,
		"opens": opens,
		"used": used,
		"again": _again(r, _options),
	}
	if in_love:
		Love.begin(state, r)
		info["wide"] = opens
		var years := state.player.age - r.together_age
		if years > 0:
			info["role"] += " · " + (TextFormat.line("1 year") if years == 1
					else TextFormat.line("%d years") % years)
	_life.show_person(info, _labels_plus(""))
	_show_back()


# Whether their page has what we do together.
func _is_in_love(r: Relationship) -> bool:
	var state: GameState = GameManager.session.state
	return r.is_romantic() and r.is_alive() and state.love_data != null \
			and not state.legal.in_prison()


static func _journal_icon(interaction_id: String) -> String:
	if interaction_id.begins_with("love:"):
		var love: Love = GameManager.session.state.love_data
		var icon := love.icon_of(interaction_id) if love != null else ""
		return icon if not icon.is_empty() else "heart"
	return Icons.PERSON.get(interaction_id, Icons.ART_FALLBACK)


# The last thing done with someone, to do it again: {"index" (in options), "icon", "label",
# "again": false when it is Chat instead, because the last thing was unkind or can't be done
# now, "note": "Last time: this year" or the price, "price"}; {} for nothing to offer.
func _again(r: Relationship, options: Array[Dictionary]) -> Dictionary:
	if r.history.is_empty():
		return {}
	var last: Dictionary = r.history[0]
	var id := String(last["id"])
	if id in GIFT_ACTIONS:
		id = GIFTS
	elif id.begins_with("love:"):
		id = LoveDesk.step_of(id)
	var again := id not in Icons.PERSON_DANGER and options.any(func(o: Dictionary) -> bool:
		return o["id"] == id and not o.get("used", false))
	if not again:
		id = "chat"
	for i in options.size():
		if options[i]["id"] != id:
			continue
		var label := String(options[i]["label"])
		var name_only := TextFormat.without_price(label)
		var price := _price_of(label) if name_only != label else ""
		var state: GameState = GameManager.session.state
		var what := PeoplePage.years_ago(state, int(last["age"])) if again \
				else TextFormat.without_price(StoryText.format(state, String(last["label"]), r))
		return {
			"index": i,
			"icon": Icons.PERSON.get(id, Icons.ART_FALLBACK),
			"label": TextFormat.line("%s again") % name_only if again else name_only,
			"again": again,
			"note": price if not price.is_empty() else TextFormat.line("Last time: %s") % what,
			"price": price,
		}
	return {}


# The Again button of a Recent row: the same as opening the person and picking it there, but
# the result leads back to the page.
func _on_again(person_id: int) -> void:
	if _court_first():
		return
	var r := GameManager.session.state.find_relation(person_id)
	var options := _grouped_actions(r, GameManager.session.person_actions(person_id))
	var again := _again(r, options)
	if again.is_empty():
		_open_person(person_id)
		return
	_mode = PopupMode.PERSON
	_person_id = person_id
	_options = options
	var index := int(again["index"])
	var id := String(options[index]["id"])
	_repeating = id != GIFTS and id not in LoveDesk.WITH_LOVE and not CONFIRM_INTERACTIONS.has(id)
	_on_choice(index)


# Someone at work: what to do with them this year, and what they remember.
func _open_crew(r: Relationship) -> void:
	var state: GameState = GameManager.session.state
	var actions: Array[Dictionary] = []
	for option in _options:
		var id := String(option["id"])
		actions.append({"label": option["label"], "hint": option["hint"],
				"icon": Icons.PERSON.get(id, Icons.ART_FALLBACK),
				"danger": id in Icons.PERSON_DANGER})
	var history: Array[Dictionary] = []
	for h in r.history:
		history.append({"age": h["age"], "label": StoryText.format(state, String(h["label"]), r),
				"delta": 0})
	_life.show_sheet(WorkSheets.person(state, r, actions, history))


# A person's actions with the gifts folded into one row, and the unkind ones last. With somebody I
# love, what we do together and the big steps come in between.
func _grouped_actions(r: Relationship, actions: Array[Dictionary]) -> Array[Dictionary]:
	var state: GameState = GameManager.session.state
	var in_love := _is_in_love(r) and not actions.is_empty()  # empty: no time left
	var steps: Array[Dictionary] = []
	var kind: Array[Dictionary] = []
	var unkind: Array[Dictionary] = []
	var gifts: Array[Dictionary] = []
	var raise: Dictionary = {}
	for action in actions:
		var id := String(action["id"])
		if id in BIG_STEPS and in_love:
			steps.append(_big_step(r, action))
		elif id in RAISE_ACTIONS:
			if raise.is_empty():
				raise = {"id": RAISE, "label": action["label"], "hint": action["hint"]}
				kind.push_front(raise)
		elif id in GIFT_ACTIONS:
			gifts.append(action)
		elif id in Icons.PERSON_DANGER:
			unkind.append(action)
		else:
			kind.append(action)
	if not gifts.is_empty():
		var prices := _price_of(gifts[0]["label"])
		if gifts.size() > 1:
			prices = TextFormat.line("%s to %s") % [prices, _price_of(gifts[-1]["label"])]
		kind.append({"id": GIFTS, "label": TextFormat.line("Give a gift"),
				"hint": {"text": prices, "mood": "plain"}})
	if in_love:
		for action in kind:
			if action["id"] == "chat":
				action["hint"] = {"text": LoveDesk.chat_hint(r), "mood": "plain"}
		kind.append_array(LoveDesk.actions(state, r))
	return kind + steps + unkind


# With its odds.
func _big_step(r: Relationship, action: Dictionary) -> Dictionary:
	var state: GameState = GameManager.session.state
	var step := action.duplicate()
	if action["id"] == "propose":
		step["hint"] = OptionSheets.odds_hint(roundi(EventEngine.success_chance(state,
				GameManager.session.interactions.get_def("propose"), r) * 100.0))
	else:
		step["hint"] = {"text": TextFormat.line("%d%% chance") % roundi(
				Family.baby_chance(state, r) * 100.0), "mood": "plain"}
	return step


# The gifts for the person whose sheet is open.
func _open_gifts() -> void:
	var state: GameState = GameManager.session.state
	var r := state.find_relation(_person_id)
	_mode = PopupMode.GIFTS
	_options = GameManager.session.person_actions(_person_id).filter(
			func(action: Dictionary) -> bool: return action["id"] in GIFT_ACTIONS)
	var gifts: Array[Dictionary] = []
	for option in _options:
		var label := String(option["label"])
		gifts.append({"name": TextFormat.without_price(label), "price": _price_of(label),
				"icon": Icons.PERSON.get(option["id"], Icons.ART_FALLBACK)})
	_life.show_gifts({
		"title": TextFormat.line("A gift for %s") % r.person.first_name,
		"likes": GameManager.known_like(r),
		"gifts": gifts,
	})
	_enter_under(_person_step(), "gifts", "", _open_gifts)
	_show_back(UiKit.label(TextFormat.line("Bank %s") % TextFormat.money(state.player.money),
			&"Caption"))


func _open_activity(activity_id: String) -> void:
	if _court_first():
		return
	if activity_id == "hobbies":
		_open_hobbies()
		return
	if activity_id == Activities.GET_PET:
		_open_pets(PetDesk.NEW if GameManager.session.state.pet_data.can_get_pet(
				GameManager.session.state) else PetDesk.ASK)
		return
	if FunDesk.handles(activity_id):
		_open_desk(activity_id)
		return
	if activity_id == SocialDesk.ID:
		_open_social()
		return
	var session: LifeSession = GameManager.session
	_mode = PopupMode.ACTIVITY
	_source = activity_id
	_options = session.activity_options(activity_id)
	_show_options(session.activities(), session.activity_prompt(activity_id),
			String(ActivitiesPage.look(activity_id)[0]))


# An activity whose sheet stays open after a choice.
func _open_desk(activity_id: String) -> void:
	var waiting := GameManager.session.state.pending_events.size()
	var was_party := Party.is_waiting(GameManager.session.state)
	_mode = PopupMode.FUN
	_desk = FunDesk.new(_life, _changes_since)
	_desk.changed.connect(_refresh)
	_desk.picked.connect(func(source: String, option_id: String) -> void:
		_mode = PopupMode.ACTIVITY  # so Repeat replays it like any other activity
		_source = source
		_remember(option_id)
		_mode = PopupMode.FUN)
	_desk.night_requested.connect(func() -> void:
		_open_love(LoveDesk.OUT, 0, [TextFormat.line("Go out"), _open_activity.bind(Outings.GO)]))
	_desk.closed.connect(func() -> void:
		_next_step()
		if GameManager.session.is_over():
			return
		if not was_party and Party.is_waiting(GameManager.session.state):
			_open_scene()  # it's still going on
		elif GameManager.session.state.pending_events.size() > waiting:
			_open_here(activity_id, Callable()))
	_desk.open(activity_id)


# Its sheets stay open after a choice too.
func _open_social() -> void:
	_trail.clear()
	_mode = PopupMode.SOCIAL
	_social = SocialDesk.new(_life, _changes_since)
	_social.changed.connect(_refresh)
	_social.picked.connect(func(source: String, option_id: String) -> void:
		_mode = PopupMode.ACTIVITY  # so Repeat replays it like any other activity
		_source = source
		_remember(option_id)
		_mode = PopupMode.SOCIAL)
	_social.closed.connect(_next_step)
	_social.dating_requested.connect(func() -> void:
		_open_love(LoveDesk.APP, 0, [TextFormat.line("My phone"), _open_social]))
	_social.open()


func _open_gift_box() -> void:
	if _court_first():
		return
	_trail.clear()
	_use_desk(GiftDesk.new(_life, _changes_since)).open(GiftDesk.BOX)


# From my things, and back there.
func _open_keepsakes() -> void:
	var desk := _use_desk(GiftDesk.new(_life, _changes_since))
	desk.from = [TextFormat.line("My things"), _open_collection.bind("shelves")]
	desk.open(GiftDesk.SHELF)


# step: see LoveDesk. from: [title, callable] of the sheet it was opened from.
func _open_love(step: String, person_id := 0, from: Array = []) -> void:
	if _court_first():
		return
	var desk := LoveDesk.new(_life, _changes_since)
	desk.from = from
	desk.play_requested.connect(func(option_id: String) -> void:
		_mode = PopupMode.ACTIVITY
		_start_minigame(option_id))
	desk.person_requested.connect(_open_person)
	_use_desk(desk).open(step, person_id)


func _use_desk(desk: Desk) -> Desk:
	_mode = PopupMode.DESK
	_sheets = desk
	desk.changed.connect(_refresh)
	desk.picked.connect(func(source: String, option_id: String) -> void:
		_mode = PopupMode.ACTIVITY  # so Repeat replays it like any other activity
		_source = source
		_remember(option_id)
		_mode = PopupMode.DESK)
	desk.closed.connect(_next_step)
	return desk


# step: see PetDesk. Its sheets stay open after a choice.
func _open_pets(step: String, pet_id := 0, told := "") -> void:
	if _court_first():
		return
	_trail.clear()
	_mode = PopupMode.PETS
	_pets = PetDesk.new(_life, _changes_since)
	_pets.changed.connect(_refresh)
	_pets.picked.connect(func(source: String, option_id: String) -> void:
		_mode = PopupMode.ACTIVITY  # so Repeat replays it like any other activity
		_source = source
		_remember(option_id)
		_mode = PopupMode.PETS)
	_pets.closed.connect(_next_step)
	_pets.open(step, pet_id, told)


# True if there is one. told: how it came to me.
func _name_new_pet(told := "") -> bool:
	for pet in GameManager.session.state.leisure.pets:
		if pet["new"]:
			_open_pets(PetDesk.NAME, pet["id"], told)
			return true
	return false


# The options of _source as picture cards. actions: the page's rows, one of which I tapped.
func _show_options(actions: Array[Dictionary], prompt: String, picture: String) -> void:
	var state: GameState = GameManager.session.state
	var title := ""
	for action in actions:
		if action["id"] == _source:
			title = TextFormat.without_price(String(action["label"]))
	match _source.get_slice("@", 0) if _source.contains("@") else "":
		"invest":
			title = TextFormat.line("Put more in")
		"withdraw":
			title = TextFormat.line("Cash out")
		"mod":
			title = TextFormat.line("Mod it")
	var sheet := OptionSheets.build(state, _source, title, prompt, picture, _options,
			LifeLook.room(state))
	if _mode == PopupMode.ACTIVITY and not _source.begins_with("prison:"):
		FunSheets.add_favorite(sheet, _source, _refresh)
	_life.show_sheet(sheet)


# A year of studying without a popup: the row on the page gets its stamp.
func _study(option_id: String) -> void:
	_before = _snapshot()
	GameManager.do_work_option(option_id)
	_show_studied()


func _show_studied() -> void:
	_life.hide_modal()
	_refresh()
	_next_step()
	_life.play_study()


## No options (e.g. already applied this year): the prompt explains why, with just an OK button.
func _open_work(action_id: String) -> void:
	if _court_first():
		return
	var session: LifeSession = GameManager.session
	_mode = PopupMode.WORK
	_source = action_id
	_options = session.work_options(action_id)
	if action_id == WorkPage.FIND_JOB and not _options.is_empty():
		_life.show_sheet(WorkSheets.find_job(session.work_prompt(action_id), _options))
		return
	if action_id == WorkPage.STUDY and _options.size() == 1:
		_remember(_options[0]["id"])
		_study(_options[0]["id"])
		return
	if action_id == WorkPage.STUDY and not _options.is_empty():
		_life.show_sheet(WorkSheets.final_year(session.work_prompt(action_id), _options))
		return
	if _options.any(func(o: Dictionary) -> bool: return o.has("course")):
		_life.show_sheet(CourseSheets.list(session.state, action_id, _options))
		return
	_show_options(session.work_actions(), session.work_prompt(action_id),
			Icons.WORK.get(action_id, Icons.ART_FALLBACK))


## Same as work: an empty option list shows the prompt (it says why) with just OK.
func _open_money(action_id: String) -> void:
	if _court_first():
		return
	var session: LifeSession = GameManager.session
	if action_id == "invest" and session.state.finances.stocks.is_open():
		_open_market()
		return
	if action_id == "write_will":
		_open_will("will")
		return
	if Shop.has_view(action_id):
		_open_shop(action_id)
		return
	_mode = PopupMode.MONEY
	_source = action_id
	_options = session.money_options(action_id)
	_show_options(session.money_actions(), session.money_prompt(action_id),
			AssetSheets.icon_for(action_id))
	_enter("money:" + action_id, "", _open_money.bind(action_id))
	_show_back()


## A buying screen: car lot, neighbourhoods and their homes, funds or fancy things.
func _open_shop(action_id: String) -> void:
	var shop := GameManager.session.shop_view(action_id)
	_mode = PopupMode.SHOP
	_source = action_id
	_life.show_shop(shop, Shop.first_mode(shop))
	_enter("money:" + action_id, shop["title"], _open_shop.bind(action_id))
	_show_back()


func _open_market() -> void:
	_mode = PopupMode.SHOP
	_source = "market"
	_life.show_market(GameManager.session.state)
	_enter("market", TextFormat.line("The market"), _open_market)
	_show_back()


## A company's sheet; closed again if it isn't on the market any more.
func _open_company(id: String, side := "buy", done := "") -> void:
	var state: GameState = GameManager.session.state
	if not state.finances.stocks.is_trading(id):
		_life.hide_modal()
		return
	_mode = PopupMode.SHOP
	_source = "company:" + id
	_life.show_company(state, id, side, done)
	if _trail.is_empty():
		_enter("market", TextFormat.line("The market"), _open_market)
	_enter("company:" + id, Stocks.row(state, state.assets, id)["name"], _open_company.bind(id))
	_show_back()


## Who runs a company, and their story so far.
func _open_boss(id: String) -> void:
	var state: GameState = GameManager.session.state
	var boss := CompanyStories.view(state, state.assets, id)
	if boss.is_empty():
		_life.hide_modal()
		return
	_mode = PopupMode.SHOP
	_source = "boss:" + id
	_life.show_sheet(BossSheet.sheet(boss, Stocks.row(state, state.assets, id)["mood"]))
	_enter("boss:" + id, "", _open_boss.bind(id))
	_show_back()


# A pick on the market, a company's sheet or My shares. False if it's none of them.
func _on_market_pick(pick: String) -> bool:
	var parts := pick.split(":")
	match parts[0]:
		"market":
			if not _court_first():
				_open_market()
		"company":
			if not _court_first():
				_open_company(parts[1])
		"boss":
			_open_boss(parts[1])
		"auto":
			GameManager.set_auto_invest(parts[1].to_int())
		"trade":
			var done := GameManager.trade(parts[1], parts[2], parts[3].to_int())
			_refresh()
			if _outcome.is_empty():
				_show_card()  # it may have been about these shares
			_open_company(parts[2], parts[1], done)
		_:
			return false
	return true


## A sheet about my things: "mine" (its last open tab, at first the mirror), "shelves" and "stuff"
## (that tab of it),
## "shops", "flea", "home" (from the flea market, with nothing), "copy" (done: who says it is one), or
## the collection's "offer" and "consign" (what to sell the dealer and at the auction), "dealer", "auction", "regulars", "odd" or "checked" (id: a lot), "piece", "sell",
## "where" or "least" (id: a piece).
## done: what just happened to the piece.
func _open_collection(what: String, id := "", done := "") -> void:
	var state: GameState = GameManager.session.state
	var assets := state.assets
	var c := state.finances.collection
	var on_pick := _life.shop_picked.emit
	var sheet := {}
	if what == "keepsakes":
		_open_keepsakes()
		return
	match what:
		"mine", "shelves", "stuff":
			var view := Things.section_view(state, assets)
			if not view.is_empty():
				var stuff := Things.stuff(state, assets)
				var mirror: MirrorPage = null
				if Wardrobe.can_open(state):
					mirror = MirrorPage.new(Wardrobe.view(state), _wear)
				var open := what
				if what == "mine":
					open = Settings.things_tab
					if open.is_empty() or (open == "wear" and mirror == null):
						open = "wear" if mirror != null \
								else "stuff" if c.pieces.is_empty() and not stuff.is_empty() \
								else "shelves"
				sheet = ThingsSheets.mine(view, Collecting.section_view(state, assets),
						Collecting.shelves(state, assets), stuff, Things.keepsakes(state),
						state.leisure.keepsakes.size(), _cover_info(), mirror, open, on_pick,
						Settings.set_things_tab)
		"shops" when Things.can_go(state):
			sheet = ThingsSheets.shops(Things.shops(state, assets), state.player.money, on_pick)
		"flea" when FleaMarket.is_open(state):
			sheet = FleaSheet.build(FleaMarket.view(state, assets), func() -> Dictionary:
				GameManager.flea("dig")
				return FleaMarket.view(state, assets), on_pick)
		"home":
			sheet = FleaSheet.over(on_pick)
		"flea":
			_life.show_toast(TextFormat.line("Nothing in Zoya's box is new to me this year.")
					if FleaMarket.has_nothing_new(state) else TextFormat.line(
					"Zoya has sold the box. She'll have a new one next year."))
			return
		"offer", "consign":
			if not c.pieces.is_empty():
				sheet = CollectionSheets.choose(Collecting.section_view(state, assets),
						Collecting.shelves(state, assets), "sell" if what == "offer" else "least", on_pick)
		"auction" when not c.live.is_empty() and Auction.can_bid(state):
			_open_lot("")
			return
		"auction", "regulars", "where", "least", "odd", "checked":
			sheet = _auction_sheet(what, id, on_pick)
		"dealer":
			if Collecting.can_collect(state):
				sheet = CollectionSheets.dealer(Collecting.offers(state, assets),
						Collecting.dealer_line(state, assets.valuables.hello), state.player.money,
						not c.pieces.is_empty(), on_pick)
		"copy" when c.has(id):
			sheet = CopySheets.mine(Collecting.piece_view(state, assets, id),
					Collecting.expert_view(state, assets, id), done, on_pick)
		"piece", "sell", "expert":
			var view := Collecting.piece_view(state, assets, id)
			if not view.is_empty():
				sheet = CollectionSheets.piece(view, done, on_pick) if what == "piece" \
						else CollectionSheets.sale(view, Collecting.dealer_line(state,
						assets.valuables.offers, view["paid"]), on_pick) if what == "sell" \
						else CollectionSheets.expert(Collecting.expert_view(state, assets, id), on_pick)
	if sheet.is_empty():
		_life.hide_modal()
		return
	_mode = PopupMode.SHOP
	_source = "valuables:" + what
	_life.show_collection(sheet)
	if what in ["mine", "shelves", "stuff"]:
		if _trail.is_empty() or _trail[0]["key"] != "books":
			_trail.clear()  # it's only on the page, and in My money
		if what != "mine":
			Settings.set_things_tab(what)  # the tab to come back to
		_enter("mine", TextFormat.line("My things"), _open_collection.bind("mine"))
		_show_back()
		return
	if what in ["home", "checked"] and not _trail.is_empty() \
			and _trail[-1]["key"] in ["flea", "odd"]:
		_trail.pop_back()  # the box is gone, or the lot isn't odd any more
	if what in ["piece", "copy"] and _trail.is_empty():
		_enter("mine", TextFormat.line("My things"), _open_collection.bind("mine"))
	var names := {"shops": TextFormat.line("Shops and sales"),
			"dealer": TextFormat.line("The dealer"), "auction": TextFormat.line("The auction"),
			"flea": TextFormat.line("The flea market"),
			"offer": TextFormat.line("What shall I sell?"),
			"consign": TextFormat.line("What shall I sell?"),
			"where": TextFormat.line("Where shall I sell it?")}
	_enter(what, assets.valuables.name_of(id) if what in ["piece", "odd"] else names.get(what, ""),
			_open_collection.bind(what, id))
	_show_back()


func _auction_sheet(what: String, id: String, on_pick: Callable) -> Dictionary:
	var state: GameState = GameManager.session.state
	var assets := state.assets
	var c := state.finances.collection
	if not Auction.can_bid(state):
		return {}
	match what:
		"auction":
			var view := Auction.lots_view(state, assets)
			var names := {}
			for rival in assets.valuables.rivals:
				names[rival["id"]] = TextFormat.line(String(rival["name"]))
			view["rivals"] = names
			var sale: Dictionary = view["sale"]
			return AuctionSheets.lots(view, "" if sale.is_empty()
					else assets.valuables.name_of(sale["id"]), on_pick)
		"odd" when not Copies.odd_lot(c, id).is_empty():
			return CopySheets.odd(Copies.odd_view(state, assets, id), on_pick)
		"checked" when c.lot_index(id) >= 0:
			return CopySheets.checked(Copies.checked_view(state, assets, id), on_pick)
		"regulars":
			return AuctionSheets.regulars(assets.valuables.rivals, on_pick)
		"where" when c.has(id):
			return AuctionSheets.where(Collecting.piece_view(state, assets, id),
					Auction.least_view(state, assets, id), Auction.can_sell(state), on_pick)
		"least" when c.has(id) and Auction.can_sell(state):
			return LeastSheet.build(Auction.least_view(state, assets, id),
					func(price: int) -> float: return Auction.sale_chance(c, assets.valuables, id, price),
					on_pick)
	return {}


# Sits down for a lot, or goes on with the one I was bidding on.
func _open_lot(id: String) -> void:
	var state: GameState = GameManager.session.state
	var c := state.finances.collection
	var steps: Array[Dictionary] = []
	if c.live.is_empty():
		steps = GameManager.auction("enter", id)
		if steps.is_empty():
			_open_collection("auction")
			return
	else:
		steps = [Auction.resume(state.assets, c.live)]
	_open_room(Auction.room_view(state, state.assets, c.live), state.player.money, steps)


# A piece of mine goes up: it's settled at once, and the room shows how it went.
func _put_in_sale(id: String, least: int) -> void:
	var state: GameState = GameManager.session.state
	var bank := state.player.money
	if not Auction.can_sell(state) or not state.finances.collection.has(id):
		_open_collection("auction")
		return
	var room := Auction.sale_room(state, state.assets, id, least)
	_open_room(room, bank, GameManager.auction("sell", id, least))


func _open_room(room: Dictionary, bank: int, steps: Array[Dictionary]) -> void:
	var state: GameState = GameManager.session.state
	_life.hide_modal()
	var screen := AuctionScreen.new(room, state.assets.valuables.rivals, state.player, bank)
	screen.acted.connect(func(verb: String, amount: int) -> void:
		_play_steps(screen, GameManager.auction(verb, "", amount)))
	screen.closed.connect(_on_auction_closed.bind(String(room["id"])))
	_minigame = screen
	_screen.hide()
	add_child(screen)
	_play_steps(screen, steps)


func _play_steps(screen: AuctionScreen, steps: Array[Dictionary]) -> void:
	var state: GameState = GameManager.session.state
	screen.play(steps, Auction.result_view(state, state.assets, screen.room)
			if not steps.is_empty() and int(steps[-1]["call"]) == Auction.HAMMER else {})


func _on_auction_closed(then: String, id: String) -> void:
	var state: GameState = GameManager.session.state
	_close_minigame()
	_refresh()
	if then == "full_set":
		_mode = PopupMode.SHOP
		_life.show_collection(CollectionSheets.full_set(Collecting.set_view(state, state.assets,
				state.assets.valuables.piece(id)["kind"]), _life.shop_picked.emit))
	else:
		_open_collection(then)


# What insuring the whole collection costs, {} if I can't.
func _cover_info() -> Dictionary:
	var state: GameState = GameManager.session.state
	if not Collecting.can_cover(state) or not Collecting.can_collect(state):
		return {}
	return {"on": state.finances.collection.covered,
			"cost": Collecting.cover_quote(state, state.assets)}


# A pick on a sheet about the collection. False if it's something else.
func _on_collection_pick(pick: String) -> bool:
	if not pick.begins_with(CollectionSheets.PICK):
		return false
	var parts := pick.trim_prefix(CollectionSheets.PICK).split(":")
	if parts[0] == "close":
		_leave_sheet()
	elif _court_first():
		pass
	elif parts[0] == "look":
		_life.show_tab(ASSETS_TAB)
		_open_collection("piece", parts[1])
	elif parts[0].begins_with("will") or parts[0] in ["gift", "who"]:
		_open_will(parts[0], parts[1] if parts.size() > 1 else "")
	elif parts[0] == "set":
		_write_will(parts[1], parts[2])
	elif parts[0] == "asset":
		_open_asset(":".join(parts.slice(1)))
	elif parts[0] == "part":
		_open_books_part(parts[1], parts[2].to_int())
	elif parts[0] == "fancy":
		_open_money("buy_item")
	elif parts[0] == "take":
		_take_find()
	elif parts[0] == "sell" and not GameManager.collect("show", parts[1]).is_empty():
		_refresh()
		_open_collection("copy", parts[1], TextFormat.line("Odile says"))
	elif parts[0] == "do":
		_do_collect(parts[1], parts[2])
	elif parts[0] in ["lot", "risk"]:
		_open_lot(parts[1])
	elif parts[0] == "put":
		_put_in_sale(parts[1], parts[2].to_int())
	else:
		_open_collection(parts[0], parts[1] if parts.size() > 1 else "")
	return true


# A new pet that needs a name, then something I've just earned: one at a time and only when nothing
# else is open.
func _show_news_for_me() -> void:
	var session: LifeSession = GameManager.session
	if _life == null or session == null or session.is_over() \
			or session.in_court() or _life.is_modal_open() or _life.is_recap_open() \
			or _life.is_fast_forward() or Party.is_waiting(session.state):
		return
	if _name_new_pet() or GameManager.new_clothes.is_empty():
		return
	var id: String = GameManager.new_clothes.pop_front()
	var slot := String(Outfit.piece(id)["slot"])
	var later := func() -> void:
		_life.hide_modal()
		_show_news_for_me()
	var put_on := func() -> void:
		if String(Outfit.worn(session.state.player)[slot]) != id:
			GameManager.wear(slot, id)
		_refresh()
		later.call()
	_mode = PopupMode.SHOP
	_life.show_collection(MirrorPage.earned_sheet(id,
			put_on if Wardrobe.can_open(session.state) else Callable(), later))


# A tap at the mirror, see MirrorPage.
func _wear(part: String, id: String) -> Array:
	var said := GameManager.wear(part, id)
	_refresh()
	return [Wardrobe.view(GameManager.session.state), said]


func _do_collect(verb: String, id: String) -> void:
	var state: GameState = GameManager.session.state
	var sets := state.finances.collection.full_sets.size()
	_before = _snapshot()
	var text := GameManager.collect(verb, id)
	_refresh()
	if text.is_empty():
		_life.hide_modal()
		return
	match verb:
		"buy" when state.finances.collection.full_sets.size() > sets:
			_mode = PopupMode.SHOP
			_life.show_collection(CollectionSheets.full_set(Collecting.set_view(state, state.assets,
					state.assets.valuables.piece(id)["kind"]), _life.shop_picked.emit))
		"buy":
			_present(text, "", true, {"icon": "valuables/" + id,
					"title": TextFormat.line("Mine now!")})
		"sell":
			_present(text, "")
		"expert":
			if Copies.is_known(state.finances.collection.pieces[id]):
				_open_collection("copy", id, TextFormat.line("The expert says"))
			else:
				_open_collection("expert", id)
		"check":
			_open_collection("checked", id)
		"cover":
			_open_collection("shelves")
		_:
			_open_collection("piece", id, text)


# Buys what I'm holding out of Zoya's box.
func _take_find() -> void:
	var state: GameState = GameManager.session.state
	var assets := state.assets
	var id := String(FleaMarket.view(state, assets).get("id", ""))
	var sets := state.finances.collection.full_sets.size()
	_before = _snapshot()
	var text := GameManager.flea("take")
	_refresh()
	if text.is_empty():
		_life.hide_modal()
	elif state.finances.collection.full_sets.size() > sets:
		_mode = PopupMode.SHOP
		_life.show_collection(CollectionSheets.full_set(Collecting.set_view(state, assets,
				assets.valuables.piece(id)["kind"]), _life.shop_picked.emit))
	else:
		_present(text, "", true, {"icon": "valuables/" + id,
				"title": TextFormat.line("Mine now!")})


## A sheet about my will (see WillSheets). what: for "who", what somebody gets.
func _open_will(page: String, what := "") -> void:
	var state: GameState = GameManager.session.state
	var assets := state.assets
	var on_pick := _life.shop_picked.emit
	var things := Collecting.section_view(state, assets)
	var sheet := {}
	match page:
		"willmoney":
			var mode := Will.money_mode(state)
			sheet = WillSheets.money(WillView.money_text(state, assets), WillView.family(state, assets),
					mode, (Will.entries(state)[0]["relation"] as Relationship).person
					if mode == Will.Mode.ONE else null, on_pick)
		"willthings" when not WillView.things_row(state, assets).is_empty():
			var one := Will.person(state, state.finances.will_things.to_int())
			sheet = WillSheets.things(WillView.things_text(things),
					state.living(["child"]).map(func(r: Relationship) -> LifeCharacter: return r.person),
					1 if one != null else 0 if state.finances.will_things == Will.FAIR
					and not state.living(["child"]).is_empty() else 2,
					one.person if one != null else null, on_pick)
		"willshares":
			sheet = WillSheets.shares(WillView.shares(state, assets), GameManager.set_share, on_pick)
		"gift":
			sheet = WillSheets.gift(Collecting.shelves(state, assets), WillView.gift_names(state), on_pick)
		"who":
			sheet = _who_sheet(what, on_pick)
		_:
			sheet = WillSheets.overview(WillView.overview(state, assets), on_pick)
	_mode = PopupMode.SHOP
	_source = "valuables:" + page
	_life.show_collection(sheet)
	var names := {"willmoney": TextFormat.line("Who gets my money?"),
			"willthings": TextFormat.line("What happens to my things?"),
			"willshares": TextFormat.line("My own shares"),
			"gift": TextFormat.line("Leave something special")}
	_enter("who" if page == "who" else page if names.has(page) else "will",
			names.get(page, TextFormat.line("My will")), _open_will.bind(page, what))
	_show_back()


func _who_sheet(what: String, on_pick: Callable) -> Dictionary:
	var state: GameState = GameManager.session.state
	var assets := state.assets
	var people := WillView.people(state, assets)
	match what:
		"money":
			var given := Will.entries(state)
			return WillSheets.who(what, TextFormat.line("Who gets all my money?"), null, people,
					(given[0]["relation"] as Relationship).person.id
					if Will.money_mode(state) == Will.Mode.ONE else 0, "willmoney", on_pick)
		"things":
			return WillSheets.who(what, TextFormat.line("Who gets all my things?"), null, people,
					state.finances.will_things.to_int(), "willthings", on_pick)
		"share":
			for part: String in people:
				people[part] = (people[part] as Array).filter(func(entry: Dictionary) -> bool:
					return not state.finances.will.has(str(entry["id"])))
			return WillSheets.who(what, TextFormat.line("Who gets a share?"), null, people, 0,
					"willshares", on_pick)
	var whole := Will.goes_with(state, assets, what).size() > 1
	var thing := WillView.thing(state, assets, what, whole)
	var now := Will.person(state, int(state.finances.gifts.get(what, 0)))
	return WillSheets.who(what, TextFormat.line("Who gets the set?") if whole
			else TextFormat.line("Who gets it?"), AuctionSheets.thing(thing["icon"], thing["name"],
			thing["sub"]), people, now.person.id if now != null else 0, "gift", on_pick)


# what: "money", "things", "share" or a piece. value: a person's id, 0 for nobody; for my things also
# "" (sell them) or Will.FAIR.
func _write_will(what: String, value: String) -> void:
	GameManager.write_will(what, value)
	_refresh()
	_trail.pop_back()  # that question is answered
	_open_will("willshares" if what == "share" else "will" if what in ["money", "things"] else "gift")


# What was left to me: shown once, when my life with it begins.
func _show_left() -> void:
	var state: GameState = GameManager.session.state
	var view := Heirlooms.left_view(state, state.assets)
	if view.is_empty() or GameManager.session.is_over():
		return
	GameManager.see_left()
	_trail.clear()
	_mode = PopupMode.SHOP
	_life.show_collection(CollectionSheets.left(view, _life.shop_picked.emit))


# What happened to my collection this year or while Age Up was held, the latest of each shown once
# over the new year: a birthday present, then a burglar. False when there's nothing (more).
func _show_year_sheet() -> bool:
	var session: LifeSession = GameManager.session
	if _life == null or session == null or session.in_court() or session.is_over():
		return false
	var state := session.state
	var c := state.finances.collection
	var present := Presents.view(state)
	var sheet := {}
	if not present.is_empty():
		GameManager.see_present()
		sheet = PresentSheet.build(present, _life.shop_picked.emit)
	elif not c.stolen.is_empty() and not c.stolen["seen"]:
		GameManager.see_theft()
		var left: Array[String] = []
		left.assign(c.pieces.keys().slice(0, 2))
		sheet = CollectionSheets.burglary(c.stolen, state.assets.valuables.name_of(c.stolen["id"]),
				left, _cover_info(), _life.shop_picked.emit)
	if sheet.is_empty():
		return false
	_trail.clear()
	_mode = PopupMode.SHOP
	_life.show_collection(sheet)
	return true


func _on_shop_pick(pick: String) -> void:
	if not _life.is_modal_open():
		_trail.clear()  # from a page
	if _on_market_pick(pick) or _on_collection_pick(pick):
		return
	if pick.begins_with(KindSheets.PICK):
		_open_kind(pick.trim_prefix(KindSheets.PICK))
		return
	if pick.begins_with("open:"):
		_open_money(pick.trim_prefix("open:"))
		return
	_before = _snapshot()
	_place = _my_place()
	_mode = PopupMode.MONEY  # so Repeat finds it among the money options
	_remember(pick)
	var text := GameManager.do_money_option(pick)
	_refresh()
	_present(text, "", true, _celebration(pick))


# The picture and headline for a purchase result ({} for none).
func _celebration(option_id: String) -> Dictionary:
	var parts := option_id.split(":")
	var title := ""
	match parts[0]:
		"car":
			title = "New wheels!"
		"buy":
			title = "Keys in hand!"
		"invest":
			title = "Money at work!"
		"item":
			title = "Treat yourself!"
		_:
			return {}
	return {"icon": Icons.BUY.get(parts[1], Icons.ART_FALLBACK), "title": TextFormat.line(title)}


## My money (see MoneySheet). at: the tab and the year it shows, to come back to.
func _open_books(at: Dictionary) -> void:
	if _court_first():
		return
	_mode = PopupMode.SHOP
	_source = ""
	_life.show_collection(MoneySheet.build(GameManager.session.state, GameManager.session.net_worth(),
			at, _life.shop_picked.emit))
	_enter("books", TextFormat.line("My money"), _open_books.bind(at))
	_show_back()


func _open_books_part(group: String, age: int) -> void:
	_mode = PopupMode.SHOP
	_life.show_collection(MoneySheet.parts(GameManager.session.state, group, age,
			_life.shop_picked.emit))
	_enter("part", "", Callable())
	_show_back()


## Everything I own of one kind, or a few things to arrange (see KindSheets).
func _open_kind(kind: String) -> void:
	if _court_first():
		return
	_mode = PopupMode.SHOP
	_source = ""
	var session: LifeSession = GameManager.session
	_life.show_tab(ASSETS_TAB, false)
	_life.show_kind(KindSheets.build(kind, session.state, session.state.assets,
			session.money_summary(), session.money_actions(), _life.shop_picked.emit))
	_enter(KindSheets.PICK + kind, KindSheets.title(kind), _open_kind.bind(kind))
	_show_back()
	if kind == AssetKinds.SHARES:
		GameManager.see_shares()


## The sheet of something I own: what it's worth and what I can do with it. Gone (sold this
## year): just close.
func _open_asset(asset_id: String) -> void:
	if _court_first():
		return
	var info := GameManager.session.money_sheet(asset_id)
	if info.is_empty():
		_life.hide_modal()
		return
	_mode = PopupMode.ASSET
	_asset_id = asset_id
	_source = "sheet:" + asset_id
	_options.assign(info["actions"])
	_life.show_sheet(AssetSheets.sheet(info))
	_enter("asset:" + asset_id, info["title"], _open_asset.bind(asset_id))
	_show_back()


func _on_asset_choice(index: int) -> void:
	var option := _options[index]
	if option.has("open"):  # amounts or mods to pick from
		_open_money(option["open"])
		return
	if option.has("confirm"):
		var ask: Dictionary = option["confirm"]
		_mode = PopupMode.ASSET_CONFIRM
		_confirm_option = option
		var labels: Array[String] = [ask["yes"], ask["no"]]
		_life.show_event("%s %s" % [ask["title"], ask["text"]], labels)
		_enter("ask", "", Callable())
		_show_back()
		return
	_do_asset_option(option["id"])


func _do_asset_option(option_id: String) -> void:
	var text := GameManager.do_money_option(option_id)
	_refresh()
	_present(text, "")


## After an action: the obituary when life is over, otherwise back to the page, with this
## year's card up to date.
func _next_step() -> void:
	_mode = PopupMode.EVENT
	if GameManager.session.is_over():
		_show_obituary()
		return
	if GameManager.session.in_court():
		_outcome = {}  # a case opened since: it comes first
	_life.hide_modal()
	_show_card()
	if GameManager.session.in_court():
		_life.scroll_to_card()
	_show_news_for_me.call_deferred()  # after whatever else the new year opens


# This year's card: the court case, the answer just given, the next event, something that
# happened by itself, or a quiet line.
func _show_card() -> void:
	var session: LifeSession = GameManager.session
	if session.is_over():
		return
	if not _outcome.is_empty():
		var info := _outcome.duplicate()
		info["next"] = not _card_event().is_empty()
		_life.show_card("done", info)
		return
	var event := _card_event()
	if event.is_empty():
		_life.show_card("quiet", _quiet_line())
	elif event.has("choices"):
		_life.show_card("event", {"event": event})
	else:
		_life.show_card("notice", {"event": event, "bond_change": event["bond_change"]})


func _next_notice_leads_to_court() -> bool:
	return GameManager.session.in_court() and _next_notice_has("court")


# Whether the card shows something big that asks nothing, before a question: good news comes after
# the bad, but before the year's events.
func _good_news_first() -> bool:
	var session: LifeSession = GameManager.session
	return _next_notice_has("first") and session.has_pending() and not session.in_court() \
			and not session.state.pending_events[0].has("moment")


func _next_notice_has(key: String) -> bool:
	var notices: Array[Dictionary] = GameManager.session.notices
	return _next_notice < notices.size() \
			and (notices[_next_notice].get("card", {}) as Dictionary).has(key)


# What the card shows next (see EventCard.show_event and show_notice), or {}.
func _card_event() -> Dictionary:
	var session: LifeSession = GameManager.session
	var state := session.state
	var waiting := state.pending_events.size()
	var notices := session.notices.size() - _next_notice
	var to_court := _next_notice_leads_to_court()
	if session.in_court() and not to_court:
		var options: Array[Dictionary] = []
		for o in session.court_options():
			options.append({"label": o["label"], "hint": o.get("hint", {})})
		return {"text": session.court_prompt(), "kicker": TextFormat.line("In court"),
				"choices": options, "position": 1, "total": 1}
	var event := {"position": _handled + 1,
			"total": _handled + waiting + notices}
	if waiting > 0 and not to_court and not _good_news_first():
		var data := session.current_event()
		var target := session.current_target()
		if data.has("card"):
			event.merge(data["card"])
			event["text"] = data["text"]
			event["choices"] = data["choices"]
			if data.has(SecondChance.KEY) and target != null:
				event.merge(_about(target), true)
			return event
		event["can_pass"] = session.can_daydream()
		event["text"] = FunSheets.say(state, data, data["text"], target)
		var choices: Array[Dictionary] = []
		if data.has("office"):
			# Its choices are on their own screen, which this one button opens.
			var open := TextFormat.line("See the race") if data["office"] == "race" \
					else TextFormat.line("Read the offer")
			choices.append({"label": open, "hint": {}})
			event["choices"] = choices
			event["kicker"] = TextFormat.line("Work")
			event["art"] = data.get("art", "")
			event.merge(_about(target))
			return event
		if data.has("scene"):
			var title := FunSheets.say(state, data, data["title"], target)
			var end := "" if title.right(1) in ["!", "?", "'"] else "."
			event["text"] = "%s%s %s" % [title, end, event["text"]]
			choices.append({"label": FunSheets.say(state, data, data["open"], target), "hint": {}})
			event["choices"] = choices
			event.merge(_about(target))
			return event
		for choice: Dictionary in data["choices"]:
			choices.append({
				"label": StoryText.format(state, choice["label"], target),
				"hint": _card_hint(EventEngine.choice_hint(state, choice, target)),
			})
		event["choices"] = choices
		event["art"] = data.get("art", "")
		if data.has("headline"):
			event["headline" if target != null else "kicker"] = StoryText.format(state, data["headline"], target)
		if data.has("tone"):
			event["tone"] = data["tone"]
		if data.has("aside"):
			event["relation"] = StoryText.format(state, data["aside"], target)
		if data.has("app"):  # something from the internet: "Yapper  2 million views"
			event["kicker"] = TextFormat.line(String(
					state.social_data.get_platform(data["app"]).get("name", "")))
			event["relation"] = TextFormat.line(String(data["reach"]))
		if data.get("mine", false):  # about me, whoever else it concerns
			event["person"] = state.player
			event["closeness"] = 0
		event.merge(_about(target))
		return event
	if notices <= 0:
		return {}
	var notice: Dictionary = session.notices[_next_notice]
	var before: Dictionary = notice["before"]
	var after: Dictionary = notice["after"]
	event["text"] = notice["text"]
	event["bond_change"] = int(after["closeness"]) - int(before["closeness"])
	if notice.has("card"):
		event.merge(notice["card"])
		var chips: Array[Dictionary] = []
		chips.assign((event["chips"] as Array) + _changes_between(before, after))
		event["chips"] = chips
	else:
		event["chips"] = _changes_between(before, after)
	event["art"] = notice.get("art", "")
	event.merge(_about(state.find_relation(int(notice["target"]))))
	return event


# On the card every answer says what it takes: without a roll that is "No check".
static func _card_hint(hint: Dictionary) -> Dictionary:
	if hint.is_empty():
		return {"text": TextFormat.line("No check"), "mood": "plain"}
	if hint["mood"] == "plain" and not hint.get("own", false):
		return {"text": "%s · %s" % [TextFormat.line("No check"), hint["text"]], "mood": "plain"}
	return hint


# Who an event is about: {"person", "relation", "closeness"}, or {} for nobody.
static func _about(r: Relationship) -> Dictionary:
	if r == null:
		return {}
	var relation := r.title()
	if Crew.GRUDGE in r.marks:
		relation = TextFormat.line("%s, holds a grudge") % relation
	if r.kind == "friend" and r.closeness >= CLOSE_FRIEND:
		relation = TextFormat.line("Close friend")
	return {"person": r.person, "relation": relation, "closeness": r.closeness}


func _quiet_line() -> Dictionary:
	var state: GameState = GameManager.session.state
	if state.legal.in_prison():
		return {"title": TextFormat.line("Another year inside"), "note":
				TextFormat.line("Nothing happened. Activities has things to do in here.")}
	var happened := state.life_log.any(func(entry: Dictionary) -> bool:
		return int(entry["age"]) == state.player.age and entry.get("kind", "") != "news")
	if happened:
		return {"title": TextFormat.line("All caught up"), "note":
				TextFormat.line("Try People or Activities, or move on.")}
	return {"title": TextFormat.line("A quiet year"),
			"note": TextFormat.line("Nothing happened. Try People or Activities.")}


func _show_obituary() -> void:
	_apply_skin("elder")
	_paper.wear = OBITUARY_WEAR
	var obituary := _swap(load(OBITUARY) as PackedScene) as Obituary
	obituary.show_summary(GameManager.summary())
	obituary.show_successors(GameManager.successors())
	obituary.new_life_requested.connect(_show_new_life_sheet)
	obituary.heir_chosen.connect(_on_heir_chosen)
	obituary.heirs_requested.connect(_show_heirs)
	obituary.family_tree_requested.connect(_show_family_tree)


func _on_heir_chosen(person_id: int) -> void:
	_close_sheet()
	_reset_life()
	GameManager.continue_as_heir(person_id)
	_show_life()
	_show_left()


## From the obituary or the People tab; Back returns there.
func _show_family_tree() -> void:
	var tree := _swap(load(FAMILY_TREE) as PackedScene) as FamilyTree
	tree.show_tree(GameManager.family_tree())
	tree.show_room(LifeLook.room(GameManager.session.state))
	if GameManager.session.is_over():
		tree.back_requested.connect(_show_obituary)
	else:
		tree.back_requested.connect(_show_life.bind(PEOPLE_TAB))


# The skin first: going into prison or out of it can happen in the middle of a year, and the room
# is drawn on the paper of the moment.
func _refresh() -> void:
	_apply_life_skin()
	var session: LifeSession = GameManager.session
	var again := {}
	for r in session.state.recent_relations():
		again[r.person.id] = _again(r, _grouped_actions(r, session.person_actions(r.person.id)))
	_life.show_state(session.state, again)
	var work := session.work_summary()
	_life.show_who(work["title"])
	_life.show_work(work, session.work_actions())
	_life.set_work_tab(work["tab"])
	_life.show_money(session.money_summary(), session.money_actions())
	var option := _repeat_option()
	_life.set_repeat("" if option.is_empty()
			else TextFormat.line("Repeat: %s") % _repeat_label(option))


# page: "" for my hobbies, HobbySheet.NEW, or the id of one. banner: see HobbySheet.one.
func _open_hobbies(page := "", banner := {}) -> void:
	var state: GameState = GameManager.session.state
	_mode = PopupMode.HOBBIES
	_source = "hobbies"
	_hobby = page
	_going_pro = false
	var hobbies := state.hobby_data.sheet(state)
	_trail.clear()
	_enter("hobbies", TextFormat.line("Hobbies"), _open_hobbies)
	if not page.is_empty():
		_enter("hobby", page, _open_hobbies.bind(page))
	if page.is_empty():
		_options = HobbySheet.list_options(hobbies)
		var sheet := HobbySheet.list(state, hobbies, banner, LifeLook.room(state))
		FunSheets.add_favorite(sheet, "hobbies", _refresh)
		_life.show_sheet(sheet)
	elif page == HobbySheet.NEW:
		_options = HobbySheet.new_options(hobbies)
		_life.show_sheet(HobbySheet.fresh(state, hobbies, banner, _open_hobbies))
	else:
		var hobby := _hobby_view(page)
		_options = HobbySheet.one_options(hobby)
		_life.show_sheet(HobbySheet.one(state, hobbies, hobby, banner, _open_hobbies))


func _hobby_view(id: String) -> Dictionary:
	var state: GameState = GameManager.session.state
	for hobby: Dictionary in state.hobby_data.sheet(state)["owned"]:
		if hobby["id"] == id:
			return hobby
	return {}


func _on_hobby_choice(index: int) -> void:
	if _going_pro:
		if index == 0:
			_open_hobbies(_hobby)
			return
		# Not remembered: Repeat would give up my job without asking.
		var text := GameManager.do_work_option("job:" + String(_hobby_view(_hobby)["pro"]["career"]))
		_refresh()
		_present(text, "")
	elif index >= _options.size():  # "Not now" / "Close"
		_leave_sheet()
	elif _options[index].get("open", "") == HobbySheet.PRO:
		_going_pro = true
		_enter("pro", "", Callable())
		_life.show_sheet(HobbySheet.go_pro(GameManager.session.state, _hobby_view(_hobby),
				_open_hobbies.bind(_hobby)))
	elif _options[index].has("open"):
		_open_hobbies(_options[index]["open"])
	else:
		_on_hobby_option(_options[index]["id"])


func _on_hobby_option(option_id: String) -> void:
	var leisure: Leisure = GameManager.session.state.leisure
	var id := option_id.get_slice(":", 2)
	var skill := leisure.skill(id)
	_mode = PopupMode.ACTIVITY  # so Repeat replays it like any other activity
	_source = "hobbies"
	_remember(option_id)
	var banner := {"text": GameManager.do_activity(option_id), "icon": Icons.HOBBIES.get(id, ""),
			"chip": ""}
	if leisure.skill(id) > skill:
		banner["chip"] = "%s +%d" % [GameManager.session.state.hobby_data.name_of(id).capitalize(),
				leisure.skill(id) - skill]
	_refresh()
	_open_hobbies(id if leisure.hobbies.has(id) else _hobby, banner)


func _remember(option_id: String) -> void:
	_last_action = {"mode": _mode, "source": _source, "person": _person_id, "id": option_id}


# The options the last action came from, as they are now ([] when no longer offered).
func _repeat_options() -> Array[Dictionary]:
	var session: LifeSession = GameManager.session
	if _last_action.is_empty() or session == null or session.is_over():
		return []
	var source: String = _last_action["source"]
	match _last_action["mode"]:
		PopupMode.PERSON:
			var r := session.state.find_relation(_last_action["person"])
			if r == null or not r.is_alive():
				return []
			return session.person_actions(_last_action["person"])
		PopupMode.ACTIVITY:
			return session.activity_options(source)
		# Once-a-year actions hide themselves from the tab when used; drop their options too.
		PopupMode.WORK:
			if not _has_id(session.work_actions(), source):
				return []
			return session.work_options(source)
		PopupMode.MONEY:
			if not _has_id(session.money_actions(), source):
				return []
			return session.money_options(source)
	return []


func _has_id(items: Array[Dictionary], id: String) -> bool:
	return items.any(func(item: Dictionary) -> bool: return item["id"] == id)


# The last picked option if it can be picked again right now, else {}.
func _repeat_option() -> Dictionary:
	if _last_action.get("mode") == PopupMode.WORK and not Work.is_repeatable(_last_action["id"]):
		return {}
	for o in _repeat_options():
		if o["id"] == _last_action["id"]:
			var out_of_reach := not GameManager.session.state.player.can_pay(
					int(o.get("cost", 0)))
			return {} if o.get("short", out_of_reach) or o.get("off", false) else o
	return {}


func _repeat_label(option: Dictionary) -> String:
	var label: String = option["label"]
	if _last_action["mode"] == PopupMode.PERSON:
		var r := GameManager.session.state.find_relation(_last_action["person"])
		return "%s · %s" % [label, r.person.first_name]
	return label


## The repeat pill: pick the last option again, as if chosen from its popup.
func _on_repeat() -> void:
	var options := _repeat_options()
	var index := -1
	for i in options.size():
		if options[i]["id"] == _last_action["id"]:
			index = i
	if _court_first():
		return
	if index < 0 or _repeat_option().is_empty() or _life.is_modal_open():
		_refresh()
		return
	_mode = _last_action["mode"]
	_source = _last_action["source"]
	_person_id = _last_action["person"]
	_options = options
	_repeating = true
	_on_choice(index)


## Option labels plus a last button (none when last is empty).
func _labels_plus(last: String) -> Array[String]:
	var labels: Array[String] = []
	for o in _options:
		labels.append(o["label"])
	if not last.is_empty():
		labels.append(last)
	return labels


func _swap(scene: PackedScene) -> Control:
	_close_minigame()
	if _screen:
		remove_child(_screen)
		_screen.queue_free()
	_life = null
	_close_sheet()
	_screen = scene.instantiate()
	add_child(_screen)
	return _screen


func _on_appearance_changed(index: int) -> void:
	Settings.set_appearance(index)
	if Settings.is_dark() != Palette.dark:
		show_main_menu()
		(_screen as MainMenu).show_settings()


# The phone switched between light and dark: follow it if the setting is System. Screens
# are rebuilt so colours set in code change too; a screen with a popup or minigame open
# keeps its look until it is next shown.
func _on_system_theme_changed() -> void:
	if Settings.is_dark() == Palette.dark:
		return
	_apply_skin(Palette.skin)
	if _screen is MainMenu:
		show_main_menu()
	elif _life != null and _minigame == null and not _life.is_modal_open() \
			and not _life.is_recap_open():
		_show_life(_life.current_tab())


func _apply_skin(skin: String) -> void:
	_paper.wear = MENU_WEAR
	if JournalTheme.put_on(get_tree().root, skin):
		_paper.queue_redraw()


# The paper of the current life: its stage (or prison), worn by age.
func _apply_life_skin() -> void:
	var state: GameState = GameManager.session.state
	_apply_skin(LifeLook.for_state(state))
	_paper.wear = state.player.age / 100.0
	_motes.set_mood(Attributes.value_of(state.player, "happiness"),
			Attributes.value_of(state.player, "health"))


# Text set from code was translated when it was built, so the menu is rebuilt.
func _on_language_changed(code: String) -> void:
	Settings.set_language(code)
	Settings.apply_language()
	show_main_menu()
	(_screen as MainMenu).show_settings()


func _on_text_size_changed(index: int) -> void:
	Settings.set_text_size(index)
	_apply_text_size()


# Scales the whole UI; the layout (containers + safe area) adapts to the smaller canvas.
func _apply_text_size() -> void:
	get_tree().root.content_scale_factor = Settings.text_scale()


func _apply_safe_area() -> void:
	SafeArea.apply(self)
