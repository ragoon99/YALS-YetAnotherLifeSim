class_name FunDesk
extends RefCounted
## Runs the activity sheets that stay open after a choice (see FunSheets and CasinoSheets): keeps
## what's on them, passes choices to GameManager and shows what came of it. main.gd gives it the
## life screen, and choose() the index of the button that was tapped.

const PICKERS: Array[String] = [Outings.GO, Outings.WALK]

## The life changed: the pages need a refresh.
signal changed
## An option was picked, for the repeat pill.
signal picked(activity_id: String, option_id: String)
## The sheet is done with.
signal closed

var _life: LifeScreen
# Gives chips for what changed since a LifeSession.snapshot().
var _changes: Callable
var _activity := ""
var _options: Array[Dictionary] = []
var _banner: Dictionary = {}
# Everybody on the list I'm picking from, or [].
var _people: Array[Relationship] = []
# At the casino: the stake (index of Casino.STAKES), the last game, the hand that just ended, and
# how often I failed to leave.
var _size := 1
var _has_picked_stake := false
var _game := ""
var _over: Dictionary = {}
var _tries := 0


static func handles(activity_id: String) -> bool:
	return activity_id in Outings.ACTIVITIES or activity_id == Casino.ID \
			or PlayTime.is_activity(activity_id) or Addiction.is_activity(activity_id)


func _init(life: LifeScreen, changes: Callable) -> void:
	_life = life
	_changes = changes


func open(activity_id: String) -> void:
	_activity = activity_id
	_banner = {}
	_over = {}
	_game = ""
	_tries = 0
	_show()


## The button at index was tapped.
func choose(index: int) -> void:
	if not _people.is_empty():
		var who := _people[index] if index < _people.size() else null
		_people = []
		if who != null:
			GameManager.pick_company(_activity, who.person.id)
		_show()
		return
	if _activity == Casino.ID:
		_choose_at_casino(index)
		return
	if index >= _options.size():
		_close()
		return
	var option_id := String(_options[index]["id"])
	picked.emit(_activity, option_id)
	_do(option_id)


## Back or a tap outside: false when that closes the sheet, true when it went back a step.
func go_back() -> bool:
	if _activity == Casino.ID and _is_tempted() and _state().leisure.hand.is_empty():
		_leave()  # the same as "Walk away"
		return true
	if _people.is_empty():
		_close()
		return false
	_people = []
	_show()
	return true


func _state() -> GameState:
	return GameManager.session.state


func _close() -> void:
	_life.hide_modal()
	closed.emit()


func _do(option_id: String) -> void:
	var state := _state()
	var before := GameManager.session.snapshot()
	var who: Relationship = Outings.company(state, _activity) if _activity in PICKERS \
			else PlayTime.my_kid(state) if PlayTime.is_activity(_activity) else null
	if who == null and option_id.get_slice(":", 0) in ["hide", "fort"]:
		who = PlayTime.playmate(state)
	var closeness := who.closeness if who != null else 0
	var text := GameManager.do_activity(option_id)
	var chips: Array[Dictionary] = _changes.call(before)
	if who != null and who.closeness != closeness:
		var change := who.closeness - closeness
		chips.append({"kind": "positive" if change > 0 else "negative",
				"text": "%s %s%d" % [who.person.first_name, "+" if change > 0 else "−",
				absi(change)]})
	_banner = {"text": text, "chips": chips}
	changed.emit()
	if GameManager.session.is_over() or GameManager.session.in_court() or not _still_there():
		_close()
		return
	_show()


# An addiction I've beaten, or relapsed into, has another sheet.
func _still_there() -> bool:
	if not Addiction.is_activity(_activity):
		return true
	var id := Addiction.ailment_of(_activity)
	if _activity.begins_with(Addiction.PROBLEM_PREFIX) and not _state().health.has(id):
		_activity = Addiction.CLEAN_PREFIX + id
	return _state().health.has(id) or _state().health.sober.has(id)


func _show() -> void:
	if _activity == Casino.ID:
		_show_casino()
		return
	var state := _state()
	var info := LifeLook.room(state)
	var prompt := GameManager.session.activity_prompt(_activity)
	var title := ""
	for row in GameManager.session.activities():
		if row["id"] == _activity:
			title = row["label"]
	_options = GameManager.session.activity_options(_activity)
	var parts: Array[Control] = []
	var chip: Control = null
	if _activity in PICKERS:
		parts.append(FunSheets.company(state, _activity, _on_company, _show_everybody))
	match _activity:
		Outings.GO:
			if state.player.age >= Outings.ALONE_AGE:
				chip = OptionSheets.pill("coin", TextFormat.money(state.player.money), &"ChipGold",
						&"ChipGoldText")
		Outings.WALK:
			chip = FunSheets.left_chip(state.outing_data.walks_left(state),
					TextFormat.line("1 walk left"), TextFormat.line("No walks left"))
		Outings.LIBRARY:
			var books := state.outing_data.books_left(state)
			chip = FunSheets.left_chip(books, TextFormat.line("%d of %d books left")
					% [books, Outings.BOOKS], TextFormat.line("No books left"))
	if PlayTime.is_activity(_activity):
		chip = FunSheets.left_chip(PlayTime.afternoons_left(state), PlayTime.afternoons_text(state),
				TextFormat.line("No afternoons left"))
		if _activity == "fort":
			parts.append(FunSheets.fort(state))
	elif Addiction.is_activity(_activity):
		var id := Addiction.ailment_of(_activity)
		if _activity.begins_with(Addiction.PROBLEM_PREFIX):
			info["scene_mood"] = "tired"
			parts = FunSheets.addiction(state, id)
			if not _options.is_empty():
				_options = FunSheets.ways_out(state, _activity)
			if not _options.any(func(o: Dictionary) -> bool:
				return String(o["id"]).begins_with("health:")):
				parts.append(UiKit.label(TextFormat.line("I've had this year's try."), &"Small", true))
		else:
			info["scene_mood"] = "happy"
			for option in _options:
				option.erase("cost")
			parts.append(FunSheets.clean_years(state, id))
			parts.append(OptionSheets.heading(TextFormat.line("This year"),
					TextFormat.line("pick one") if not _options.is_empty()
					else TextFormat.line("Done this year")))
	var sheet := FunSheets.build(state, _activity, title, prompt, _options, _banner, parts, chip,
			info)
	if not Addiction.is_activity(_activity):
		FunSheets.add_favorite(sheet, _activity, changed.emit)
	elif not _options.is_empty() and state.health.stage_of(Addiction.ailment_of(_activity)) \
			== Health.OUT_OF_CONTROL:
		(sheet["buttons"] as Array[Control]).append(UiKit.label(TextFormat.line(
				"If it doesn't work, it still gets one step better."), &"Small", true))
	_life.show_sheet(sheet)


func _on_company(person_id: int) -> void:
	GameManager.pick_company(_activity, person_id)
	_show()


func _show_everybody() -> void:
	_people = Outings.known(_state(), _activity)
	_life.show_sheet(FunSheets.everybody(_state(), _activity))


# The casino -----------------------------------------------------------------------------------

func _show_casino() -> void:
	var state := _state()
	var info := LifeLook.room(state)
	if not _has_picked_stake:
		while _size > 0 and state.player.money < Casino.stake(state, _size):
			_size -= 1  # the middle one, or the highest I can afford
	if not state.leisure.hand.is_empty():
		_life.show_sheet(CasinoSheets.hand_sheet(state, info))
		return
	if not _over.is_empty():
		_life.show_sheet(CasinoSheets.after_sheet(state, _over, _banner, _size, info))
		return
	var prompt := GameManager.session.activity_prompt(Casino.ID)
	if _is_tempted():
		info["scene_mood"] = "tired"
		_life.show_sheet(CasinoSheets.tempted_sheet(state, _banner, _tries, prompt, info))
		return
	_options = CasinoSheets.games(state, _size)
	var sheet := CasinoSheets.floor_sheet(state, _size, _banner, _on_stake, prompt, info)
	if _banner.is_empty() and not Casino.has_problem(state):
		FunSheets.add_favorite(sheet, Casino.ID, changed.emit)
	_life.show_sheet(sheet)


# With a problem, and money left, leaving after a bet takes willpower.
func _is_tempted() -> bool:
	return not _game.is_empty() and Casino.has_problem(_state()) \
			and Casino.can_bet(_state(), Casino.HIGHEST)


func _on_stake(size: int) -> void:
	_size = size
	_has_picked_stake = true
	_show()


func _choose_at_casino(index: int) -> void:
	var state := _state()
	if not state.leisure.hand.is_empty():
		_bet("hit" if index == 0 else "stand")
		return
	if not _over.is_empty():
		if index == 0 and Casino.can_bet(state, _size):
			_bet("blackjack")
		else:
			_leave()
		return
	if _is_tempted():
		if index == 0:
			_bet(_game)
		else:
			_leave()
		return
	if index >= _options.size():
		_close()
		return
	_bet(String(_options[index]["id"]).get_slice(":", 1))


# A failed try to leave costs one more bet, which can't go on for ever: each try is easier.
func _leave() -> void:
	if not _is_tempted() or Casino.walk_away(_state(), _tries):
		_close()
		return
	_tries += 1
	_over = {}
	_bet("red")
	_banner["text"] = TextFormat.line("I got as far as the coats.") + " " + String(_banner["text"])
	_show()


func _bet(verb: String) -> void:
	var before := GameManager.session.snapshot()
	var hand := _state().leisure.hand
	if not hand.is_empty():  # the bet was paid when the cards were dealt
		before["money"] = int(before["money"]) + int(hand["bet"])
	if verb not in ["hit", "stand"]:
		_game = verb
	_over = {}
	_banner = {}
	var result := GameManager.casino(verb, _size)
	changed.emit()
	if not result.is_empty():
		_banner = {"text": result["text"], "chips": _changes.call(before)}
		if not String(result["habit"]).is_empty():
			_banner["text"] = "%s\n%s" % [result["text"], result["habit"]]
			if _state().health.stage_of(Addiction.GAMBLING) == Health.HABIT:
				_banner["warning"] = true
		if result.has("me"):
			_over = result
	_show()
