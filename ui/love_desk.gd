class_name LoveDesk
extends Desk
## Runs the sheets about my love life (see LoveSheets): dates, making love, a night out and what
## comes of it, the dating app, speed dating and flings.

## Steps that open: with somebody (id: their person id) a date, a quiet evening, making love, moving
## in together, or something casual's page; a night out; the app; a fling. The first four are actions
## on somebody's own page, and lead back there.
const DATE := "date"
const QUIET := "quiet"
const NIGHT := "night"
const MOVE_IN := "move_in"
const WITH_LOVE: Array[String] = [DATE, QUIET, NIGHT, MOVE_IN]
const CASUAL := "casual"
const OUT := "out"
const APP := "app"
const FLING := "fling"
## Steps on the way: the moment on a date and what came of it, the closed door, who I meet, the
## stranger, whose place, the morning, a table at speed dating, whom I ticked, the rules, the last
## day, an ending.
const SCENE := "scene"
const DONE := "done"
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
## As in interactions.json.
const CHAT_CLOSENESS := 4
## Not a step: somebody's own page, which isn't mine.
const PERSON := "person"
const MEETS := {"female": "Women", "male": "Men", "both": "Everyone"}

## A match in the app: the first date is a mini-game.
signal play_requested(option_id: String)
## Somebody's own page is next.
signal person_requested(person_id: int)

var _rows: Array[Dictionary] = []
var _thing := ""  # the date I picked
var _is_careful := true
# What stands behind the door or an ending: a step, or "" to close.
var _next := ""
# How the last answer at a table landed.
var _heard := ""


func open(step: String, id := 0) -> void:
	if step not in [QUIET, MOVE_IN]:
		super(step, id)
		return
	_steps = [[DONE, id]]  # nothing to choose
	_banner = {}
	if _tell(GameManager.love.bind(DATE if step == QUIET else step, "", id), _person()):
		_show()


func choose(index: int) -> void:
	var id := String(_rows[index]["id"]) if index < _rows.size() else ""
	match _step():
		DATE:
			_choose_date(id)
		SCENE:
			_answer(id)
		DONE:
			person_requested.emit(_id())
		CASUAL:
			_choose_casual(id)
		RULES:
			if id.is_empty() or _tell(GameManager.love.bind("casual", id, _id()), _person()):
				go_back_to(CASUAL)
		NIGHT:
			_choose_night(id)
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
	if _step() == DONE:
		person_requested.emit(_id())
		return true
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
		CASUAL:
			return r.person.first_name
		DATE:
			return TextFormat.line("Other ideas")
		OUT:
			return TextFormat.line("A night out")
	return TextFormat.line("Back")


func _person() -> Relationship:
	return _state().find_relation(_id())


# What I pick ---------------------------------------------------------------------------------------

func _choose_date(id: String) -> void:
	if id.is_empty():
		go_back()
		return
	_thing = id
	_go_to(SCENE, _id())


func _answer(id: String) -> void:
	if _tell(GameManager.love.bind("date", _thing + ":" + id, _id()), _person()):
		_steps = [[DONE, _id()]]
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
		_next = PERSON if _person().kind == "partner" else ""
		_steps.append([TOLD, _id()])
	_show()


func _choose_night(id: String) -> void:
	if id.is_empty():
		go_back()
		return
	if not _tell(GameManager.love.bind("night", id, _id()), _person()):
		return
	var door: bool = _banner.get("door", false)
	_next = PERSON if door else ""
	_steps = [[DOOR if door else DONE, _id()]]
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
		PERSON:
			person_requested.emit(_id())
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


# Does something of LifeSession.love and keeps its words, icon and what I found out for the banner,
# with what it changed for the other one. False when life went on elsewhere.
func _tell(what: Callable, r: Relationship = null) -> bool:
	var happy := r.person.get_stat(Kindness.HAPPINESS) if r != null else 0
	var got := {}
	var went_on := _do(func() -> String:
		got.merge(what.call() as Dictionary)
		return String(got.get("text", "")), r)
	if not _banner.is_empty():
		_banner.merge(got)
		if r != null:
			_name_chips(r, r.person.get_stat(Kindness.HAPPINESS) - happy)
	return went_on


# We're looking at one person: "Closeness +5" first, and at the end how happy it made them.
func _name_chips(r: Relationship, happier: int) -> void:
	var chips := _banner["chips"] as Array[Dictionary]
	for i in chips.size():
		if chips[i]["kind"] == "relation":
			var chip := chips.pop_at(i) as Dictionary
			chip["text"] = String(chip["text"]).replace(r.person.first_name, TextFormat.line("Closeness"))
			chips.push_front(chip)
			break
	if happier != 0:
		chips.append({"text": "%s: %s %s%d" % [r.person.first_name, TextFormat.line("Happiness"),
				"+" if happier > 0 else "−", absi(happier)], "kind": "relation"})


# The sheets ----------------------------------------------------------------------------------------

func _show() -> void:
	var state := _state()
	var sheet := {}
	_rows = []
	if _step() in [OUT, APP] and Nights.meets(state).is_empty():
		_steps.append([ASK, 0])
	match _step():
		DATE:
			var left := state.love_data.dates_left(_person())
			_rows = state.love_data.dates(state, _person())
			sheet = LoveSheets.page({"back": _back(), "face": _person().person,
					"chip": FunSheets.left_chip(left, TextFormat.line("%d of %d dates left")
					% [left, Love.MOST_DATES], TextFormat.line("No dates left this year")),
					"title": TextFormat.line("A date with %s") % _person().person.first_name,
					"sub": _mood(state), "line": state.love_data.mood_line(state, _person()),
					"sections": [{"rows": _rows}], "link": TextFormat.line("Not now")})
		SCENE:
			var moment := state.love_data.scene(state, _person(), _thing)
			_rows.assign(moment["answers"] as Array)
			sheet = LoveSheets.scene(_person().person, moment)
		DONE:
			sheet = LoveSheets.outcome(_person().person, _banner)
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
			var night := Nights.evening(state, _person())
			_rows.assign(night["rows"] as Array)
			sheet = LoveSheets.page({"back": _back(), "face": _person().person,
					"title": TextFormat.line("Make love"), "sub": _mood(state),
					"line": night["line"], "sections": [{"rows": _rows}],
					"link": TextFormat.line("Not now")})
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


func _mood(state: GameState) -> String:
	return mood_name(state, _person())


## "Tired, but smiling".
static func mood_name(state: GameState, r: Relationship) -> String:
	var words := TextFormat.line(String(state.love_data.mood_of(state, r)["label"]))
	return words.left(1).to_upper() + words.substr(1)


## Which action on somebody's page a "love:..." in their journal came from, or "".
static func step_of(entry: String) -> String:
	match entry.trim_prefix("love:"):
		"quiet":
			return QUIET
		"night", "film":
			return NIGHT
		"move_in":
			return ""
	return DATE


## What a chat brings by now this year.
static func chat_hint(r: Relationship) -> String:
	var closer := roundi(CHAT_CLOSENESS * Interactions.closeness_scale(r))
	return TextFormat.line("Closeness +%d") % closer if closer > 0 \
			else TextFormat.line("Just nice this time")


## What we can do together, for somebody's own page: their options, {"id", "label", "hint", "used"}.
static func actions(state: GameState, r: Relationship) -> Array[Dictionary]:
	var left := state.love_data.dates_left(r)
	var out: Array[Dictionary] = [{"id": DATE, "label": TextFormat.line("Go on a date"),
			"hint": {"text": TextFormat.line("%d left this year") % left, "mood": "plain"}} if left > 0
			else {"id": QUIET, "label": TextFormat.line("A quiet evening"),
			"hint": {"text": TextFormat.line("No dates left this year"), "mood": "plain"}}]
	if Nights.can_make_love(state, r):
		var willing := Nights.in_the_mood(r)
		out.append({"id": NIGHT, "label": TextFormat.line("Make love"), "used": not willing,
				"hint": {"text": TextFormat.line("Just the two of us") if willing
				else TextFormat.line("Lives far away") if r.away
				else TextFormat.line("We're barely talking"), "mood": "plain"}})
	if Love.can_move_in(state, r):
		out.append({"id": MOVE_IN, "label": TextFormat.line("Move in together"),
				"hint": OptionSheets.odds_hint(roundi(Love.move_in_odds(state, r) * 100.0))})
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
