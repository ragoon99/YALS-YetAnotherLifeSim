class_name FunDesk
extends RefCounted
## Runs the activity sheets that stay open after a choice (see FunSheets and CasinoSheets): keeps
## what's on them, passes choices to GameManager and shows what came of it. main.gd gives it the
## life screen, and choose() the index of the button that was tapped.

const PICKERS: Array[String] = [Outings.GO, Outings.WALK]
## What the repeat pill can do again; the rest is once a year, or picked on a second sheet.
const REPEATED: Array[String] = ["help", "odd"]
const NIGHT := "love:out"

## The life changed: the pages need a refresh.
signal changed
## An option was picked, for the repeat pill.
signal picked(activity_id: String, option_id: String)
## The sheet is done with.
signal closed
## "A night out", which is LoveDesk's.
signal night_requested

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
# A second sheet of a pastime ("quiet:diary", "fortune:love"), "" on the first one, and whether it
# shows what came of it.
var _step := ""
var _done := false
# An event came out of the last choice: only "Done" is left, and the event is next.
var _came := false
# What's going into the time capsule, and for how long.
var _things: Array[String] = []
var _years := TimeCapsule.USUAL_YEARS
# The faces under "Who's coming?".
var _near: Array[Relationship] = []


static func handles(activity_id: String) -> bool:
	return activity_id in Outings.ACTIVITIES or activity_id == Casino.ID \
			or PlayTime.is_activity(activity_id) or Addiction.is_activity(activity_id) \
			or activity_id in Pastimes.ACTIVITIES


func _init(life: LifeScreen, changes: Callable) -> void:
	_life = life
	_changes = changes


func open(activity_id: String) -> void:
	_activity = activity_id
	_banner = {}
	_over = {}
	_game = ""
	_tries = 0
	_step = ""
	_done = false
	_came = false
	_things = []
	_near.clear()
	if _activity in PICKERS:
		_near = Outings.nearest(_state(), _activity)
	_show()


## The button at index was tapped.
func choose(index: int) -> void:
	if not _people.is_empty():
		var who := _people[index] if index < _people.size() else null
		_people = []
		if who != null:
			GameManager.pick_company(_activity, who.person.id)
			if who not in _near:
				_near = Outings.nearest(_state(), _activity)
		_show()
		return
	if _activity == Casino.ID:
		_choose_at_casino(index)
		return
	if index >= _options.size():
		if _step.is_empty() or _done:
			_close()
		else:
			_go_to("")
		return
	if _options[index].has("open") and _activity in Pastimes.ACTIVITIES:
		_go_to(_options[index]["open"])
		return
	var option_id := String(_options[index]["id"])
	if option_id == NIGHT:
		night_requested.emit()
		return
	if option_id == "capsule:bury":
		option_id = TimeCapsule.bury_id(_years, _things)
		_things = []
	if _activity not in Pastimes.ACTIVITIES or option_id.get_slice(":", 0) in REPEATED:
		picked.emit(_activity, option_id)
	_do(option_id)


## Back or a tap outside: false when that closes the sheet, true when it went back a step.
func go_back() -> bool:
	if _activity == Casino.ID and _is_tempted() and _state().leisure.hand.is_empty():
		_leave()  # the same as "Walk away"
		return true
	if not _step.is_empty() and not _done:
		_go_to("")
		return true
	if _people.is_empty():
		_close()
		return false
	_people = []
	_show()
	return true


func _go_to(step: String) -> void:
	_step = step
	_banner = {}
	_show()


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
	var waiting := state.pending_events.size()
	var text := GameManager.do_activity(option_id)
	_came = state.pending_events.size() > waiting
	var chips: Array[Dictionary] = _changes.call(before)
	if who != null and who.closeness != closeness:
		var change := who.closeness - closeness
		chips.append({"kind": "positive" if change > 0 else "negative",
				"text": "%s %s%d" % [who.person.first_name, "+" if change > 0 else "−",
				absi(change)]})
	if _activity in Pastimes.ACTIVITIES:
		chips.append_array(state.leisure.extra.get("chips", []) as Array)
	_banner = {"text": text, "chips": chips}
	_done = not _step.is_empty()
	changed.emit()
	if GameManager.session.is_over() or GameManager.session.in_court() or not _still_there() \
			or (_activity == Party.ID and Party.is_waiting(state)):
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
	if not _step.is_empty():
		_show_step()
		return
	var state := _state()
	var info := LifeLook.room(state)
	var prompt := GameManager.session.activity_prompt(_activity)
	var title := _name()
	_options = GameManager.session.activity_options(_activity)
	var parts: Array[Control] = []
	var chip: Control = null
	if _activity in PICKERS:
		parts.append(FunSheets.company(state, _activity, _near, _on_company, _show_everybody))
	match _activity:
		Outings.GO:
			if state.player.age >= Outings.ALONE_AGE:
				chip = OptionSheets.pill("coin", TextFormat.money(state.player.money), &"ChipGold",
						&"ChipGoldText")
			if state.love_data != null and Love.after_dark(state):
				_options.append({"id": NIGHT, "label": TextFormat.line("A night out"), "picture": "moon",
						"fact": TextFormat.line("Somebody to meet, or a story to tell"), "wide": true})
		Outings.WALK:
			chip = FunSheets.left_chip(state.outing_data.walks_left(state),
					TextFormat.line("1 walk left"), TextFormat.line("No walks left"))
		Outings.LIBRARY:
			var books := state.outing_data.books_left(state)
			chip = FunSheets.left_chip(books, TextFormat.line("%d of %d books left")
					% [books, Outings.BOOKS], TextFormat.line("No books left"))
	var notes: Array[Control] = []
	if _activity in Pastimes.ACTIVITIES:
		chip = _pastime_chip(state)
	if _came:
		_options.clear()
		var told := FunSheets.build(state, _activity, title, prompt, _options, _banner, [], chip, info)
		(told["footer"] as Button).free()
		told["footer"] = PastimeSheets.main_button(TextFormat.line("Done"))[0]
		_life.show_sheet(told)
		return
	if _activity in Pastimes.ACTIVITIES:
		parts.append_array(_pastime_parts(state))
		notes = _pastime_notes(state)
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
	if _activity == Party.ID and state.leisure.extra.has("came") and not _banner.is_empty():
		(sheet["body"] as Array[Control]).push_front(PastimeSheets.faces(state,
				state.leisure.extra["came"], state.leisure.extra["of"]))
	(sheet["buttons"] as Array[Control]).append_array(notes)
	if _activity == TimeCapsule.ID and state.leisure.capsule.is_empty() and not notes.is_empty():
		_options = [{"id": "capsule:bury"}]  # what the big button does
	if not Addiction.is_activity(_activity):
		FunSheets.add_favorite(sheet, _activity, changed.emit)
	elif not _options.is_empty() and state.health.stage_of(Addiction.ailment_of(_activity)) \
			== Health.OUT_OF_CONTROL:
		(sheet["buttons"] as Array[Control]).append(UiKit.label(TextFormat.line(
				"If it doesn't work, it still gets one step better."), &"Small", true))
	_life.show_sheet(sheet)


# What the activity is called on its page.
func _name() -> String:
	for row in GameManager.session.activities():
		if row["id"] == _activity:
			return row["label"]
	return ""


func _on_company(person_id: int) -> void:
	GameManager.pick_company(_activity, person_id)
	_show()


func _show_everybody() -> void:
	_people = Outings.known(_state(), _activity)
	_life.show_sheet(FunSheets.everybody(_state(), _activity, [_name(), go_back]))


# Parties, quiet time and the rest --------------------------------------------------------------

func _pastime_chip(state: GameState) -> Control:
	var done := TextFormat.line("Done this year")
	match _activity:
		Party.ID:
			if state.player.age <= Party.CHILD_AGE:
				if Party.is_done(state):
					return FunSheets.left_chip(0, "", TextFormat.line("Asked this year"))
				return OptionSheets.pill("gift", TextFormat.line("%s decides")
						% Party.host(state).title(), &"ChipPositive", &"ChipPositiveText")
			return FunSheets.left_chip(0, "", done) if Party.is_done(state) else _bank(state)
		Volunteer.ID:
			var saturdays := Volunteer.saturdays_left(state)
			return FunSheets.left_chip(saturdays, TextFormat.line("%d of %d Saturdays left")
					% [saturdays, Volunteer.SATURDAYS], TextFormat.line("No Saturdays left"))
		OddJobs.ID:
			var weekends := OddJobs.weekends_left(state)
			return FunSheets.left_chip(weekends, TextFormat.line("%d of %d weekends left")
					% [weekends, OddJobs.weekends(state)], TextFormat.line("No weekends left"))
		QuietTime.ID:
			return FunSheets.left_chip(1, TextFormat.line("Each once a year"), "")
		TimeCapsule.ID:
			if state.leisure.capsule.is_empty():
				return null
			var years := TimeCapsule.years_left(state)
			return FunSheets.left_chip(1, TextFormat.line("1 year to go") if years == 1
					else TextFormat.line("%d years to go") % years, "")
	return FunSheets.left_chip(0, "", done) if Fortune.is_done(state) else _bank(state)


func _bank(state: GameState) -> Control:
	return OptionSheets.pill("coin", TextFormat.money(state.player.money), &"ChipGold",
			&"ChipGoldText")


# What stands over the cards. The capsule has no cards of its own until it's buried.
func _pastime_parts(state: GameState) -> Array[Control]:
	match _activity:
		OddJobs.ID:
			return [UiKit.section(TextFormat.line("Asked for this year"))]
		TimeCapsule.ID:
			if not state.leisure.capsule.is_empty():
				return [PastimeSheets.rows(TimeCapsule.rows(state, state.leisure.capsule, false))]
			_options = []
			var can := TimeCapsule.things(state).map(
					func(t: Dictionary) -> String: return t["id"])
			_things.assign(_things.filter(func(id: String) -> bool: return id in can))
			return PastimeSheets.packing(state, _things, _years, _on_thing,
					func(years: int) -> void: _years = years)
		Fortune.ID:
			return [OptionSheets.heading(TextFormat.line("What do I want to know?"),
					TextFormat.line("%s each") % TextFormat.money(Fortune.price(state)))]
	return []


# What stands under them.
func _pastime_notes(state: GameState) -> Array[Control]:
	var text := ""
	match _activity:
		Party.ID:
			if Party.is_done(state):
				return []
			text = TextFormat.line("I can ask once a year.") \
					if state.player.age <= Party.CHILD_AGE \
					else TextFormat.line("The closer we are, the likelier they come.")
		Volunteer.ID:
			text = TextFormat.line(
					"Every Saturday makes the %s name a little better, also for my children.") \
					% state.dynasty.family_name
		OddJobs.ID:
			text = TextFormat.line(
					"Other jobs next year. Now and then somebody offers me the real thing.") \
					if state.player.age >= OddJobs.ADULT_AGE else TextFormat.line("Other jobs next year.")
		Fortune.ID:
			text = TextFormat.line("She's right about one time in three.")
		TimeCapsule.ID:
			if not state.leisure.capsule.is_empty() or GameManager.session.activity_options(
					TimeCapsule.ID).is_empty():
				return []
			var bury := PastimeSheets.main_button(TextFormat.line("Bury it"))[0] as Button
			bury.disabled = _things.size() < TimeCapsule.THINGS
			return [bury]
	var out: Array[Control] = []
	if not text.is_empty():
		out.append(UiKit.label(text, &"Small", true))
	return out


func _on_thing(id: String) -> void:
	if id in _things:
		_things.erase(id)
	elif _things.size() < TimeCapsule.THINGS:
		_things.append(id)
	_show()


# The diary's question and page, or the fortune teller's cards and the one I turned over.
func _show_step() -> void:
	var state := _state()
	var scene := OptionSheets.scene_of(_activity)
	var body: Array[Control] = []
	var more: Array[Control] = []
	var buttons: Array[Control] = []
	var title := ""
	var line := ""
	_options.clear()
	if not _done:
		_options = GameManager.session.activity_options(_step)
	if _step == QuietTime.DIARY:
		title = TextFormat.line("My diary")
		if _done:
			line = PastimeSheets.pages_line(state.leisure.diary.size())
			body.append(PastimeSheets.diary(state))
			more = PastimeSheets.earlier_pages(state)
			var chips: Array[Dictionary] = []
			chips.assign(_banner["chips"])
			if not chips.is_empty():
				body.append(FunSheets.pills(chips))
		else:
			line = TextFormat.line("Dear diary. It's me again. Obviously.")
			body.append(UiKit.section(TextFormat.line("This year was…")))
			for option in _options:
				buttons.append(OptionSheets.card(state, option, false))
	elif _done:
		var card := state.pastime_data.find("fortunes", state.leisure.extra["card"])
		title = TextFormat.line(String(card["name"]))
		line = TextFormat.line(String(card["says"]))
		body.append(PastimeSheets.fortune(card))
	else:
		title = TextFormat.line("Pick a card")
		line = TextFormat.line("“Not that one,” she says, before I move.")
		body.append(PastimeSheets.table(_options, choose))
	var sheet := {"scene": scene, "info": LifeLook.room(state), "body": body,
			"buttons": buttons, "grid": true, "fade": true, "more": more,
			"header": OptionSheets.header(title, line, scene, "", null)}
	if _done:
		var close := OptionSheets.not_now()
		close.text = TextFormat.line("Done")
		sheet["footer"] = close
	else:
		sheet["back"] = [_name(), go_back]
	_life.show_sheet(sheet)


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
