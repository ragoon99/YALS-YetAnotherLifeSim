extends Control
## Root scene: swaps screens and connects their signals to GameManager.
## The life screen's popup is shared by events, people, work, money, activities and court;
## _mode says which. Also handles the Android back button (handle_back) and keeps the UI
## inside the phone's safe area.

enum PopupMode { EVENT, PERSON, ACTIVITY, WORK, MONEY, COURT, CONFIRM }

const MAIN_MENU := preload("res://ui/main_menu.tscn")
const LIFE_SCREEN := preload("res://ui/life_screen.tscn")
const OBITUARY := preload("res://ui/obituary.tscn")
const PRESTIGE := preload("res://ui/prestige_screen.tscn")
const ORIGIN_PICKER := preload("res://ui/origin_picker.tscn")
const FAMILY_TREE := preload("res://ui/family_tree.tscn")
const MINIGAMES := {
	"quiz": preload("res://ui/minigames/quiz_screen.tscn"),
	"date": preload("res://ui/minigames/date_screen.tscn"),
	"escape": preload("res://ui/minigames/escape_screen.tscn"),
	"heist": preload("res://ui/minigames/heist_screen.tscn"),
}
## Person interactions that can't be undone: the popup asks once more before doing them.
const CONFIRM_INTERACTIONS := {
	"break_up": "Break up with %s? There's no taking it back.",
	"divorce": "Divorce %s? Lawyers will be involved.",
}
# Android can deliver one back press as two requests a few ms apart; the second is ignored.
const BACK_DEBOUNCE_MS := 250
const PEOPLE_TAB := 1

var _screen: Control
var _life: LifeScreen
var _mode := PopupMode.EVENT
var _person_id := 0
# Person actions, activity, work or money options shown in the popup.
var _options: Array[Dictionary] = []
# A minigame screen shown over the life screen, or null.
var _minigame: Control
var _last_back_ms := -BACK_DEBOUNCE_MS
# The interaction waiting for "yes" in PopupMode.CONFIRM.
var _confirm_interaction := ""
# Activity, work or money action whose options are in the popup.
var _source := ""
# Last option picked, for the repeat pill: {"mode", "source", "person", "id"}; {} = none.
var _last_action: Dictionary = {}
# The current result came from the repeat pill, so closing it doesn't reopen the person.
var _repeating := false


func _ready() -> void:
	Settings.load_settings()
	_apply_text_size()
	GameManager.milestones_earned.connect(_on_milestones_earned)
	get_viewport().size_changed.connect(_apply_safe_area)
	_apply_safe_area()
	show_main_menu()


func _notification(what: int) -> void:
	if what != NOTIFICATION_WM_GO_BACK_REQUEST:
		return
	var now := Time.get_ticks_msec()
	if now - _last_back_ms < BACK_DEBOUNCE_MS:
		return
	_last_back_ms = now
	if not handle_back():
		get_tree().quit()


## Android back: closes a dismissable popup, returns to the Life tab, then to the menu.
## Returns false on the main menu (the app should quit). Choices that must be made
## (events, court) ignore it.
func handle_back() -> bool:
	if _screen is MainMenu:
		return false
	if _minigame != null:
		return true  # a started minigame must be finished
	if _life == null:
		if _screen.has_signal("back_requested"):
			_screen.emit_signal("back_requested")
		else:
			show_main_menu()
		return true
	if _life.is_showing_result():
		_life.hide_modal()
		_on_result_closed()
	elif _life.is_modal_open():
		if _mode not in [PopupMode.EVENT, PopupMode.COURT]:
			_life.hide_modal()
	elif _life.current_tab() != 0:
		_life.show_tab(0)
	else:
		show_main_menu()
	return true


func show_main_menu() -> void:
	var menu := _swap(MAIN_MENU) as MainMenu
	menu.set_continue(GameManager.save_preview())
	menu.set_prestige(_balance(), ProfileManager.profile.pure_life)
	menu.new_life_requested.connect(_on_new_life)
	menu.continue_requested.connect(_on_continue)
	menu.prestige_requested.connect(show_prestige)
	menu.pure_life_toggled.connect(ProfileManager.set_pure_life)
	menu.set_vibration(Settings.vibration)
	menu.vibration_toggled.connect(Settings.set_vibration)
	menu.set_time_slots(Settings.time_slots)
	menu.time_slots_toggled.connect(Settings.set_time_slots)
	menu.set_display(Settings.text_size, Settings.reduce_motion)
	menu.text_size_changed.connect(_on_text_size_changed)
	menu.reduce_motion_toggled.connect(Settings.set_reduce_motion)


func show_prestige(tab: int = PrestigeScreen.TREE) -> void:
	var screen := _swap(PRESTIGE) as PrestigeScreen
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
		lines.append(TextFormat.line("Milestone: %s (+%d %s)") % [
			m["name"],
			m["reward"],
			ProfileManager.currency_short(),
		])
	_life.show_toast("\n".join(lines))
	Haptics.milestone()


## With the Origins "choose_country" skill, pick a birth place first.
func _on_new_life() -> void:
	var bonuses := ProfileManager.bonuses_for_new_life()
	if not Bonuses.flag(bonuses, "choose_country") or GameManager.countries() == null:
		_start_life("", "")
		return
	var picker := _swap(ORIGIN_PICKER) as OriginPicker
	picker.setup(GameManager.countries().choices(), Bonuses.flag(bonuses, "choose_city"))
	picker.start_requested.connect(_start_life)
	picker.back_requested.connect(show_main_menu)


func _start_life(country_id: String, city_id: String) -> void:
	_last_action = {}
	GameManager.new_life(-1, {"country": country_id, "city": city_id})
	_show_life()


func _on_continue() -> void:
	_last_action = {}
	if GameManager.continue_life():
		_show_life()
	else:
		show_main_menu()


func _show_life(tab: int = 0) -> void:
	_life = _swap(LIFE_SCREEN) as LifeScreen
	_life.age_up_requested.connect(_on_age_up)
	_life.choice_made.connect(_on_choice)
	_life.result_closed.connect(_on_result_closed)
	_life.person_selected.connect(_open_person)
	_life.activity_selected.connect(_open_activity)
	_life.work_action_selected.connect(_open_work)
	_life.money_action_selected.connect(_open_money)
	_life.family_tree_requested.connect(_show_family_tree)
	_life.repeat_requested.connect(_on_repeat)
	_life.show_tab(tab)
	_refresh()
	_next_step()


func _on_age_up() -> void:
	GameManager.age_up()
	_refresh()
	_next_step()


func _on_choice(index: int) -> void:
	match _mode:
		PopupMode.EVENT:
			_show_result(GameManager.choose(index))
		PopupMode.PERSON:
			if index >= _options.size():  # "Close"
				_life.hide_modal()
				return
			var interaction: String = _options[index]["id"]
			if CONFIRM_INTERACTIONS.has(interaction):
				_ask_interaction(interaction, String(_options[index]["label"]))
				return
			_remember(interaction)
			_show_result(GameManager.interact(_person_id, interaction))
		PopupMode.CONFIRM:
			if index == 0:
				_show_result(GameManager.interact(_person_id, _confirm_interaction))
			else:
				_open_person(_person_id)
		PopupMode.ACTIVITY:
			if index >= _options.size():  # "Cancel"
				_life.hide_modal()
				return
			_remember(_options[index]["id"])
			if Minigames.is_minigame(_options[index]["id"]):
				_start_minigame(_options[index]["id"])
				return
			var text := GameManager.do_activity(_options[index]["id"])
			_refresh()
			_life.show_result(text, "")
		PopupMode.WORK:
			if index >= _options.size():  # "Cancel" / "OK"
				_life.hide_modal()
				return
			_remember(_options[index]["id"])
			if Minigames.is_minigame(_options[index]["id"]):
				_start_minigame(_options[index]["id"])
				return
			var text := GameManager.do_work_option(_options[index]["id"])
			_refresh()
			_life.show_result(text, "")
		PopupMode.MONEY:
			if index >= _options.size():  # "Cancel" / "OK"
				_life.hide_modal()
				return
			_remember(_options[index]["id"])
			var text := GameManager.do_money_option(_options[index]["id"])
			_refresh()
			_life.show_result(text, "")
		PopupMode.COURT:
			var text := GameManager.do_court_option(_options[index]["id"])
			_refresh()
			_life.show_result(text, "")


func _ask_interaction(interaction: String, label: String) -> void:
	var r := GameManager.session.state.find_relation(_person_id)
	_mode = PopupMode.CONFIRM
	_confirm_interaction = interaction
	var prompt := TextFormat.line(String(CONFIRM_INTERACTIONS[interaction])) % r.person.first_name
	var labels: Array[String] = [label, TextFormat.line("Never mind")]
	_life.show_event(prompt, labels)


func _start_minigame(option_id: String) -> void:
	_life.hide_modal()
	var data := GameManager.minigame_setup(option_id)
	var scene: PackedScene = MINIGAMES[data["kind"]]
	_minigame = scene.instantiate()
	add_child(_minigame)
	_minigame.call("setup", data)
	_minigame.connect("finished", _on_minigame_finished.bind(option_id))


func _on_minigame_finished(result: Dictionary, option_id: String) -> void:
	_close_minigame()
	var text := GameManager.finish_minigame(option_id, result)
	_refresh()
	_life.show_result(text, "")


func _close_minigame() -> void:
	if _minigame != null:
		remove_child(_minigame)
		_minigame.queue_free()
		_minigame = null


func _show_result(result: Dictionary) -> void:
	_refresh()
	var tag := ""
	if result["rolled"]:
		tag = TextFormat.line("Success!" if result["success"] else "Failed")
		if result["success"]:
			Haptics.success()
		else:
			Haptics.fail()
	_life.show_result(result["text"], tag)


## After a person interaction, return to that person so the player can keep going.
func _on_result_closed() -> void:
	var session: LifeSession = GameManager.session
	var repeated := _repeating
	_repeating = false
	if not repeated and _mode in [PopupMode.PERSON, PopupMode.CONFIRM] and not session.is_over():
		var r := session.state.find_relation(_person_id)
		if r != null and r.is_alive():
			_open_person(_person_id)
			return
	_next_step()


func _open_person(person_id: int) -> void:
	var r := GameManager.session.state.find_relation(person_id)
	_mode = PopupMode.PERSON
	_person_id = person_id
	_options = GameManager.session.person_actions(person_id)
	var info := {
		"name": r.person.full_name(),
		"role": "%s · %d" % [r.title(), r.person.age],
		"closeness": r.closeness,
		"bar": PeoplePage.closeness_bar(r.closeness),
	}
	_life.show_person(info, _labels_plus(TextFormat.line("Close")))


func _open_activity(activity_id: String) -> void:
	var session: LifeSession = GameManager.session
	_mode = PopupMode.ACTIVITY
	_source = activity_id
	_options = session.activity_options(activity_id)
	_life.show_event(session.activity_prompt(activity_id), _labels_plus(TextFormat.line("Cancel")))


## No options (e.g. already applied this year): the prompt explains why, with just an OK button.
func _open_work(action_id: String) -> void:
	var session: LifeSession = GameManager.session
	_mode = PopupMode.WORK
	_source = action_id
	_options = session.work_options(action_id)
	var close := TextFormat.line("OK" if _options.is_empty() else "Cancel")
	_life.show_event(session.work_prompt(action_id), _labels_plus(close))


## Same as work: an empty option list shows the prompt (it says why) with just OK.
func _open_money(action_id: String) -> void:
	var session: LifeSession = GameManager.session
	_mode = PopupMode.MONEY
	_source = action_id
	_options = session.money_options(action_id)
	var close := TextFormat.line("OK" if _options.is_empty() else "Cancel")
	_life.show_event(session.money_prompt(action_id), _labels_plus(close))


## After an action: show the obituary, the court case, the next pending event, or return
## to the page.
func _next_step() -> void:
	var session: LifeSession = GameManager.session
	_mode = PopupMode.EVENT
	if session.is_over():
		_show_obituary()
	elif session.in_court():
		# No cancel button: the case must be settled.
		_mode = PopupMode.COURT
		_options = session.court_options()
		_life.show_event(session.court_prompt(), _labels_plus(""))
	elif session.has_pending():
		var ev := session.current_event()
		var labels: Array[String] = []
		for choice: Dictionary in ev["choices"]:
			labels.append(TextFormat.format(session.state, choice["label"],
					session.current_target()))
		var text := TextFormat.format(session.state, ev["text"], session.current_target())
		_life.show_event(text, labels)
	else:
		_life.hide_modal()


func _show_obituary() -> void:
	var obituary := _swap(OBITUARY) as Obituary
	obituary.show_summary(GameManager.summary())
	obituary.show_successors(GameManager.successors())
	obituary.new_life_requested.connect(_on_new_life)
	obituary.heir_chosen.connect(_on_heir_chosen)
	obituary.family_tree_requested.connect(_show_family_tree)


func _on_heir_chosen(person_id: int) -> void:
	_last_action = {}
	GameManager.continue_as_heir(person_id)
	_show_life()


## From the obituary or the People tab; Back returns there.
func _show_family_tree() -> void:
	var tree := _swap(FAMILY_TREE) as FamilyTree
	tree.show_tree(GameManager.family_tree())
	if GameManager.session.is_over():
		tree.back_requested.connect(_show_obituary)
	else:
		tree.back_requested.connect(_show_life.bind(PEOPLE_TAB))


func _refresh() -> void:
	var session: LifeSession = GameManager.session
	_life.show_state(session.state)
	_life.show_work(session.work_summary(), session.work_actions())
	_life.show_money(session.money_summary(), session.money_actions())
	var option := _repeat_option()
	_life.set_repeat("" if option.is_empty()
			else TextFormat.line("Repeat: %s") % _repeat_label(option))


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
		PopupMode.WORK:
			return session.work_options(source)
		PopupMode.MONEY:
			return session.money_options(source)
	return []


# The last picked option if it can be picked again right now, else {}.
func _repeat_option() -> Dictionary:
	for o in _repeat_options():
		if o["id"] == _last_action["id"]:
			return o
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
	if index < 0 or _life.is_modal_open():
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
	_screen = scene.instantiate()
	add_child(_screen)
	return _screen


func _on_text_size_changed(index: int) -> void:
	Settings.set_text_size(index)
	_apply_text_size()


# Scales the whole UI; the layout (containers + safe area) adapts to the smaller canvas.
func _apply_text_size() -> void:
	get_tree().root.content_scale_factor = Settings.text_scale()


func _apply_safe_area() -> void:
	SafeArea.apply(self)
