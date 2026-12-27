class_name LoveDesk
extends Desk
## Runs the sheets about my love life (see LoveSheets): our page, a night in, a night out and what
## comes of it, the dating app, speed dating and flings.

## Steps that open: with somebody (id: their person id) our page or something casual's; a night out;
## the app; a fling.
const US := "us"
const CASUAL := "casual"
const OUT := "out"
const APP := "app"
const FLING := "fling"
## Steps on the way: a night in, careful or not, the closed door, who I meet, the stranger, whose
## place, the morning, a table at speed dating, whom I ticked, the rules, the last day, an ending.
const NIGHT := "night"
const CAREFUL := "careful"
const DOOR := "door"
const ASK := "ask"
const STRANGER := "stranger"
const WHERE := "where"
const MORNING := "morning"
const TABLE := "table"
const BALLOT := "ballot"
const RULES := "rules"
const LAST := "last"
const TOLD := "told"
const MEETS := {"female": "Women", "male": "Men", "both": "Everyone"}

## A match in the app: the first date is a mini-game.
signal play_requested(option_id: String)
## Something about somebody that their own page does (propose, try for a baby).
signal interaction_requested(person_id: int, interaction_id: String)

var _rows: Array[Dictionary] = []
var _thing := ""  # the evening I picked
var _is_careful := true
# What stands behind the door or an ending: a step, or "" to close.
var _next := ""
# How the last answer at a table landed.
var _heard := ""


func choose(index: int) -> void:
	var id := String(_rows[index]["id"]) if index < _rows.size() else ""
	match _step():
		US:
			_choose_us(id)
		CASUAL:
			_choose_casual(id)
		RULES:
			if id.is_empty() or _tell(GameManager.love.bind("casual", id, _id()), _person()):
				go_back_to(CASUAL)
		NIGHT:
			_choose_night(id)
		CAREFUL:
			if id.is_empty():
				go_back()
			else:
				_spend_night(_thing + ":" + id)
		DOOR, TOLD:
			_after()
		ASK:
			if id.is_empty():
				go_back()
				return
			GameManager.set_meets(id)
			_steps.pop_back()
			_banner = {}
			_show()
		OUT:
			_choose_out(id)
		STRANGER:
			_choose_stranger(id)
		WHERE:
			if id.is_empty():
				_state().love.tonight = {}
				_close()
			else:
				_one_night(id)
		MORNING:
			if _tell(GameManager.love.bind("morning", id)):
				_end()
		TABLE:
			_heard = String(GameManager.love("answer", str(index)).get("text", ""))
			if Nights.table(_state()).is_empty():
				_steps[-1] = [BALLOT, 0]
			_show()
		BALLOT:
			if _tell(GameManager.love.bind("tick", str(index if index < _rows.size() else -1))):
				_end()
		APP:
			_choose_app(id)
		FLING:
			if not _banner.is_empty() and _banner.get("door", false):
				_banner = {}
			if _tell(GameManager.love.bind("memory", id), Flings.person(_state())):
				if Flings.left(_state()) == 0:
					_next = LAST
				_show_fling_result()
		LAST:
			_choose_last(id)


func go_back() -> bool:
	if _step() in [DOOR, TOLD]:  # like the button on it
		_after()
		return true
	match _step():
		MORNING:
			return true  # it wants an answer: leaving is one of them
		WHERE, TABLE, BALLOT:
			_state().love.tonight = {}
			_close()
			return false
		STRANGER:
			_state().love.tonight = {}
		ASK:
			if Nights.meets(_state()).is_empty():  # nothing to go back to without an answer
				_steps.pop_back()
	return super()


func go_back_to(step: String) -> void:
	while _steps.size() > 1 and _step() != step:
		_steps.pop_back()
	_show()


func _title_of(step: String, id: int) -> String:
	var r := _state().find_relation(id)
	match step:
		US:
			return TextFormat.line("%s and me") % r.person.first_name
		CASUAL:
			return r.person.first_name
		NIGHT:
			return TextFormat.line("A night in")
		OUT:
			return TextFormat.line("A night out")
	return TextFormat.line("Back")


func _person() -> Relationship:
	return _state().find_relation(_id())


# What I pick ---------------------------------------------------------------------------------------

func _choose_us(id: String) -> void:
	if not _banner.is_empty():  # "Nice."
		_banner = {}
		_show()
		return
	match id:
		"":
			if not go_back():
				return
		"propose", "try_for_baby":
			interaction_requested.emit(_id(), id)
		"night_in":
			_go_to(NIGHT, _id())
		"move_in":
			if _tell(GameManager.love.bind("move_in", "", _id()), _person()):
				_show()
		_:
			if _tell(GameManager.love.bind("date", id, _id()), _person()):
				_show()


func _choose_casual(id: String) -> void:
	if not _banner.is_empty():
		_banner = {}
		_show()
		return
	if id.is_empty():
		go_back()
		return
	if id == "rules":
		_go_to(RULES, _id())
		return
	if not _tell(GameManager.love.bind("casual", id, _id()), _person()):
		return
	var over := _person().kind != "casual"
	if _banner.get("door", false):
		_next = CASUAL
		_steps.append([DOOR, _id()])
	elif over:
		_next = US if _person().kind == "partner" else ""
		_steps.append([TOLD, _id()])
	_show()


func _choose_night(id: String) -> void:
	if id.is_empty():
		go_back()
		return
	_thing = id
	if Nights.leads_on(_state(), _person(), id):
		_go_to(CAREFUL, _id())
	else:
		_spend_night(id)


func _spend_night(option: String) -> void:
	var id := _id()
	if not _tell(GameManager.love.bind("night", option, id), _person()):
		return
	go_back_quietly_to(US)
	if _banner.get("door", false):
		_next = US
		_steps.append([DOOR, id])
	_show()


func _choose_out(id: String) -> void:
	if id == "meets":
		_go_to(ASK)
		return
	if id.is_empty():
		go_back()
		return
	var result := {}
	if not _tell(func() -> Dictionary:
			result.merge(GameManager.love("out", id))
			return result):
		return
	match String(result.get("next", "")):
		"stranger":
			_go_to(STRANGER)
		"speed":
			_heard = ""
			_go_to(TABLE)
		"fling":
			_steps = [[FLING, 0]]
			_banner = {}
			_show()
		_:
			_show()


func _choose_stranger(id: String) -> void:
	if id.is_empty():
		_state().love.tonight = {}
		_close()
		return
	var result := {}
	if not _tell(func() -> Dictionary:
			result.merge(GameManager.love("stranger", id))
			return result):
		return
	if result.get("next", "") == "home":
		_is_careful = true
		_go_to(WHERE)
	else:
		_end()


func _one_night(where: String) -> void:
	var result := {}
	var option := where + (":careful" if _is_careful else ":not")
	if not _tell(func() -> Dictionary:
			result.merge(GameManager.love("one_night", option))
			return result):
		return
	_next = MORNING if result.get("next", "") == "morning" else ""
	_steps = [[DOOR, 0]]
	_show()


func _choose_app(id: String) -> void:
	if id.is_empty():  # they're still there when I look again
		go_back()
		return
	var result := {}
	if not _tell(func() -> Dictionary:
			result.merge(GameManager.love("swipe", id))
			return result):
		return
	if String(result.get("next", "")).is_empty():
		_show()
		return
	_next = MaybeApp.DATE
	_steps.append([TOLD, 0])
	_show()


func _show_fling_result() -> void:
	if _banner.get("door", false):
		if _next != LAST:
			_next = FLING
		_steps.append([DOOR, 0])
	elif _next == LAST:
		_steps.append([TOLD, 0])
	_show()


func _choose_last(id: String) -> void:
	var result := {}
	var r := Flings.person(_state())
	if id.is_empty() or not _tell(func() -> Dictionary:
			result.merge(GameManager.love("goodbye", id))
			return result, r):
		return
	if result.get("again", false):
		_steps = [[FLING, 0]]
		_show()
	else:
		_end()


# What came of it stands alone on a last sheet.
func _end() -> void:
	_next = ""
	_steps = [[TOLD, 0]]
	_show()


# The button under a closed door or an ending.
func _after() -> void:
	var next := _next
	_next = ""
	_banner = {}
	match next:
		"":
			_close()
		MaybeApp.DATE:
			_life.hide_modal()
			play_requested.emit(MaybeApp.DATE)
		MORNING, LAST:
			_steps = [[next, 0]]
			_show()
		_:
			go_back_to(next)
			if _step() != next:
				_steps = [[next, _id()]]
				_show()


func go_back_quietly_to(step: String) -> void:
	while _steps.size() > 1 and _step() != step:
		_steps.pop_back()


# Does something of LifeSession.love and keeps its words, icon and what I found out for the banner,
# with the spark it lit. False when life went on elsewhere.
func _tell(what: Callable, r: Relationship = null) -> bool:
	var spark := r.spark if r != null else 0
	var got := {}
	var went_on := _do(func() -> String:
		got.merge(what.call() as Dictionary)
		return String(got.get("text", "")), r)
	if not _banner.is_empty():
		_banner.merge(got)
		if r != null and r.spark != spark and r.spark >= 0:
			var change := r.spark - maxi(spark, 0)
			(_banner["chips"] as Array).push_front({"text": "%s %s%d" % [TextFormat.line("Spark"),
					"+" if change > 0 else "−", absi(change)],
					"kind": "positive" if change > 0 else "negative"})
	return went_on


# The sheets ----------------------------------------------------------------------------------------

func _show() -> void:
	var state := _state()
	var sheet := {}
	_rows = []
	if _step() in [OUT, APP] and Nights.meets(state).is_empty():
		_steps.append([ASK, 0])
	match _step():
		US:
			sheet = _us(state)
		CASUAL:
			sheet = _casual(state)
		RULES:
			_rows = [{"id": "only", "label": TextFormat.line("Only us"), "icon": "heart",
				"hint": TextFormat.line("Breaking it is cheating")},
				{"id": "open", "label": TextFormat.line("Not only us"), "icon": "people",
				"hint": TextFormat.line("Neither of us asks")}]
			sheet = LoveSheets.page({"back": _back(), "face": _person().person,
					"title": TextFormat.line("Agree on the rules"),
					"line": TextFormat.line("Two adults, one table, a lot of looking at spoons."),
					"sections": [{"rows": _rows}], "link": TextFormat.line("Not now")})
		NIGHT:
			var night := Nights.night_in(state, _person())
			_rows.assign(night["rows"] as Array)
			sheet = LoveSheets.page({"back": _back(), "face": _person().person,
					"title": TextFormat.line("A night in"),
					"sub": TextFormat.line("%s's mood: %s") % [_person().person.first_name, night["mood"]],
					"line": night["line"], "sections": [{"rows": _rows}],
					"link": TextFormat.line("Just sleep")})
		CAREFUL:
			var def := Nights.thing(state, _thing)
			_rows = Nights.door_rows(state, _person(), _thing)
			sheet = LoveSheets.page({"back": _back(), "icon": def["icon"],
					"title": TextFormat.line("A night in"),
					"sub": StoryText.format(state, def["text"], _person()),
					"sections": [{"rows": _rows}], "link": TextFormat.line("Not tonight")})
		DOOR:
			sheet = LoveSheets.door(_banner, TextFormat.line("Good morning"))
		TOLD:
			sheet = LoveSheets.page({"title": TextFormat.line("It's a match!") if _next == MaybeApp.DATE
					else TextFormat.line("That's that"), "banner": _banner,
					"main": TextFormat.line("Go on a first date") if _next == MaybeApp.DATE
					else TextFormat.line("OK")})
		ASK:
			for who: String in MEETS:
				_rows.append({"id": who, "label": TextFormat.line(String(MEETS[who])), "icon": "heart",
						"hint": ""})
			sheet = LoveSheets.page({"back": _back(), "title": TextFormat.line("Who would I like to meet?"),
					"line": TextFormat.line("I can change my mind any time."),
					"sections": [{"rows": _rows}], "link": TextFormat.line("Not now")})
		OUT:
			sheet = _out(state)
		STRANGER:
			var person := state.love.tonight["person"] as LifeCharacter
			_rows = Nights.stranger_rows(state)
			sheet = LoveSheets.page({"back": _back(), "face": person, "size": LoveSheets.FACE_LARGE,
					"title": "%s, %d" % [person.first_name, person.age], "sub": state.love.tonight["seen"],
					"line": "“%s”" % state.love.tonight["line"], "sections": [{"rows": _rows}],
					"link": TextFormat.line("Finish my drink and go")})
		WHERE:
			var person := state.love.tonight["person"] as LifeCharacter
			_rows = Nights.where_rows(state)
			sheet = LoveSheets.page({"face": person, "size": LoveSheets.FACE_LARGE,
					"title": "%s, %d" % [person.first_name, person.age],
					"sub": TextFormat.line("Said yes. So did I."),
					"line": "“%s”" % state.love.tonight["line"], "sections": [{"rows": _rows}],
					"link": TextFormat.line("Change my mind")})
			(sheet["buttons"] as Array[Control]).append(_careful_row())
		MORNING:
			var morning: Dictionary = state.love.tonight["morning"]
			var clues: Array[Array] = []
			clues.assign(morning["clues"] as Array)
			_rows = Nights.morning_rows(state)
			sheet = LoveSheets.page({"title": TextFormat.line("Good morning, probably"),
					"line": morning["line"], "parts": [LoveSheets.clues(clues)],
					"sections": [{"rows": _rows}]})
		TABLE:
			sheet = _table(state)
		BALLOT:
			sheet = _ballot(state)
		APP:
			var who := MaybeApp.current(state, GameManager.session.people)
			if not who.is_empty():
				_rows = [{"id": "no"}, {"id": "yes"}]
			sheet = LoveSheets.profile(who, MaybeApp.left(state),
					TextFormat.line(String(state.love_data.data["maybe"]["tagline"])), _banner, _back())
		FLING:
			sheet = _fling(state)
		LAST:
			var day := Flings.last_day(state)
			_rows.assign(day["rows"] as Array)
			sheet = LoveSheets.page({"icon": day["icon"], "title": day["title"], "sub": day["sub"],
					"line": day["line"], "sections": [{"rows": _rows}]})
	_life.show_sheet(sheet)


func _us(state: GameState) -> Dictionary:
	var r := _person()
	Love.ignite(state, r)
	var love := state.love_data.love_of(r)
	var left := state.love_data.dates_left(r)
	var view := {
		"back": _back(), "face": r.person, "bars": r, "banner": _banner,
		"chip": FunSheets.left_chip(left, TextFormat.line("%d of %d dates left") % [left, Love.MOST_DATES],
				TextFormat.line("No dates left this year")),
		"title": TextFormat.line("%s and me") % r.person.first_name,
		"sub": StoryText.format(state, "{They} loves: %s", r) % (TextFormat.line(String(love["label"]))
				if r.love_known else TextFormat.line("I'm not sure yet")),
	}
	if not _banner.is_empty():
		view["main"] = TextFormat.line("Nice.")
		return LoveSheets.page(view)
	view["line"] = state.love_data.looks_like(state, r)
	view["link"] = TextFormat.line("Close")
	var dates: Array[Dictionary] = []
	for date in state.love_data.dates(state, r):
		var row := date.duplicate()
		row["hint"] = TextFormat.line("Free") if int(date["cost"]) == 0 else TextFormat.money(date["cost"])
		row["off"] = date["short"] or left == 0
		if int(date["odds"]) < 0:
			row.erase("odds")
		elif int(date["cost"]) == 0:
			row["hint"] = ""
		dates.append(row)
	var steps := _big_steps(state, r)
	var dark: Array[Dictionary] = []
	if Nights.can_stay_in(state, r):
		var willing := Nights.in_the_mood(r)
		dark.append({"id": "night_in", "label": TextFormat.line("A night in"), "icon": "moon",
				"hint": TextFormat.line("Just us, phones in a drawer") if willing and state.year >= 2002
				else TextFormat.line("Just us, and the door closed") if willing
				else TextFormat.line("Lives far away. Moving in would help.") if r.away
				else TextFormat.line("We're barely talking. A date first."), "off": not willing})
	_rows = dates + steps + dark
	view["sections"] = [{"title": TextFormat.line("This year"), "rows": dates, "grid": true},
			{"title": TextFormat.line("Big steps"), "rows": steps},
			{"title": TextFormat.line("After dark"), "rows": dark}]
	return LoveSheets.page(view)


func _big_steps(state: GameState, r: Relationship) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if Love.can_move_in(state, r):
		out.append({"id": "move_in", "label": TextFormat.line("Move in together"), "icon": "key",
				"odds": roundi(EventEngine.success_chance(state, {"check": Love.MOVE_IN}, r) * 100.0),
				"hint": TextFormat.line("cheaper, and louder")})
	for action in GameManager.session.person_actions(r.person.id):
		if action["id"] == "propose":
			out.append({"id": "propose", "label": action["label"], "icon": "gem",
					"odds": roundi(EventEngine.success_chance(state,
					GameManager.session.interactions.get_def("propose"), r) * 100.0)})
		elif action["id"] == "try_for_baby":
			var chance := roundi(Family.baby_chance(state, r) * 100.0)
			if chance > 0:
				out.append({"id": "try_for_baby", "label": action["label"], "icon": "bottle",
						"hint": TextFormat.line("%d%% chance of a baby") % chance})
	return out


func _casual(state: GameState) -> Dictionary:
	var r := _person()
	var page := Nights.casual(state, r)
	var years := state.player.age - r.together_age
	var view := {"back": _back(), "face": r.person, "bars": r, "banner": _banner,
			"title": r.person.full_name(),
			"sub": "%s · %d · %s" % [r.title(), r.person.age, TextFormat.line("since this year") if years < 1
			else TextFormat.line("since last year") if years == 1
			else TextFormat.line("for %d years") % years]}
	if not _banner.is_empty():
		view["main"] = TextFormat.line("Nice.")
		return LoveSheets.page(view)
	view["line"] = page["line"]
	view["link"] = TextFormat.line("Close")
	_rows.assign(page["rows"] as Array)
	view["sections"] = [{"title": TextFormat.line("What are we?"), "rows": _rows, "grid": true}]
	return LoveSheets.page(view)


func _out(state: GameState) -> Dictionary:
	var left := Nights.nights_left(state)
	_rows = Nights.places(state)
	var who := Nights.meets(state)
	_rows.append({"id": "meets", "label": TextFormat.line("Who I meet"), "icon": "heart",
			"hint": TextFormat.line(String(MEETS[who])) if not who.is_empty() else ""})
	var lines: Array = state.love_data.data["out_lines"]
	return LoveSheets.page({"back": _back(), "banner": _banner,
			"chip": FunSheets.left_chip(left, TextFormat.line("%d of %d nights left")
			% [left, Nights.MOST_OUT], TextFormat.line("No nights left this year")),
			"title": TextFormat.line("Where tonight?"),
			"line": TextFormat.line(String(lines[state.player.age % lines.size()])) if _banner.is_empty()
			else "",
			"sections": [{"rows": _rows}], "link": TextFormat.line("Stay in")})


func _careful_row() -> Control:
	var row := LoveSheets.careful_row(_is_careful, func(on: bool) -> void: _is_careful = on)
	row.set_meta(ChoiceGrid.WHOLE_ROW, true)
	return row


func _table(state: GameState) -> Dictionary:
	var now := Nights.table(state)
	var person := now["person"] as LifeCharacter
	var lines: Array = now["lines"]
	for i in lines.size():
		_rows.append({"id": str(i), "label": lines[i]["text"], "icon": "chat", "hint": ""})
	var view := {"note": TextFormat.line("Table %d of %d") % [int(state.love.tonight["at"]) + 1,
			Nights.SPEED_ROUNDS], "face": person, "title": "%s, %d" % [person.first_name, person.age],
			"sub": now["tell"], "line": "“%s”" % now["prompt"], "sections": [{"rows": _rows}]}
	if not _heard.is_empty():
		view["parts"] = [UiKit.label(TextFormat.line("The last one: %s Then the bell rang.") % _heard,
				&"Small", true)]
	return LoveSheets.page(view)


func _ballot(state: GameState) -> Dictionary:
	for i in Nights.ballot(state).size():
		var person := Nights.ballot(state)[i]["person"] as LifeCharacter
		_rows.append({"id": str(i), "label": "%s, %d" % [person.first_name, person.age], "icon": "heart",
				"hint": TextFormat.line("Table %d") % (i + 1)})
	return LoveSheets.page({"icon": "pen", "title": TextFormat.line("One tick each"),
			"line": TextFormat.line("Whom would I like to see again? They're all ticking, too."),
			"sections": [{"rows": _rows}], "link": TextFormat.line("Nobody")})


func _fling(state: GameState) -> Dictionary:
	var r := Flings.person(state)
	if Flings.left(state) == 0:
		_steps = [[LAST, 0]]
		var day := Flings.last_day(state)
		_rows.assign(day["rows"] as Array)
		return LoveSheets.page({"icon": day["icon"], "title": day["title"], "sub": day["sub"],
				"line": day["line"], "sections": [{"rows": _rows}]})
	var fling := Flings.view(state)
	_rows.assign(fling["rows"] as Array)
	return LoveSheets.page({"back": _back(), "face": r.person, "banner": _banner,
			"title": TextFormat.line("%s and me") % r.person.first_name,
			"sub": TextFormat.line("A fling · until %s") % fling["until"],
			"line": fling["line"] if _banner.is_empty() else "",
			"parts": [LoveSheets.memories(int(fling["picked"]), Flings.MEMORIES)],
			"sections": [{"rows": _rows, "grid": true}], "link": TextFormat.line("Spend the day alone")})
