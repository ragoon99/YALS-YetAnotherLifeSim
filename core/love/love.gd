class_name Love
extends RefCounted
## Two people who love each other: dates, big steps, and what they promised. How close we are is all
## that counts. From data/love.json:
##   "loves": what makes somebody feel loved, one of five each; an answer that speaks to it brings us
##     closer and tells me, and from then on I can see which answers do
##   "moods": how somebody feels this year; the same for dates and nights
##   "dates": {"id", "label", "icon", "cost"?, "note", "suits": moods, "never"?: {mood: note}, "at"?:
##     "home" (just the two of us), "far" (for somebody who lives far away), "needs"?: see _has,
##     "own"?: a date of my own (see Abilities), "teen"?: only before 18, "from_year"?, "scene", "answers": three of {"label", "hint", "text",
##     "love" or "safe", "check"? with "fail"}}
## OFFERED dates are on offer at a time, always one that is free. MOST_DATES a year are scenes, after
## that it's a quiet evening. The rest of the file is for Nights, with after_dark.json. LoveSystem
## lets the years pass.

const AFTER_DARK := "afterdark"
const MOST_DATES := 2
const DATED := "dated"  # on people I went out with since we got together
const OFFERED := 3
## Dates I remember, so they don't come again soon.
const TOLD_DATES := 14
const HOME := "home"
const FAR := "far"
## Closeness from a date: the usual, more or less when it suits their mood or doesn't, for what they
## love, and for something bold that works. Playing it safe and failing bring little.
const CLOSER := 4
const SUITS := 2
const LOVED := 3
const DARED := 2
const SAFE := 2
const FLOPPED := 1
const DATE_HAPPINESS := 3
const LOVED_DATE_HAPPINESS := 4
const YOUNG_KID := 12
const LONG_TOGETHER := 5
const OLD_COUPLE := 60
## Years without a date until we say good night with a handshake.
const HANDSHAKE_YEARS := 3
## ...and until it can happen again.
const HANDSHAKE_GAP := 15
const HANDSHAKE := "love_handshake"
const ADULT := 18
const MOVE_IN := {"closeness": true, "dc": 45}
const HOME_SHARE := 0.7
## Chance a year that something I hid from my partner comes out, for this many years.
const FOUND_OUT := 0.15
const SECRET_YEARS := 6
## Icons in somebody's journal for what isn't a date.
const ICONS := {"quiet": "mugs", "night": "bed", "film": "film", "move_in": "key"}

var data: Dictionary = {}


## Adds a file to the data: love.json and after_dark.json.
func load_file(path: String) -> void:
	data.merge(DataLoader.load_dict(path))


func is_ready() -> bool:
	return not data.is_empty()


## Both of us 18 or older. Everything after dark asks this first.
static func both_adults(state: GameState, who: LifeCharacter) -> bool:
	return state.player.age >= ADULT and who.age >= ADULT


## Whether what happens after dark is part of this life at all: I'm grown up, free, and it isn't
## switched off.
static func after_dark(state: GameState) -> bool:
	return state.player.age >= ADULT and not state.legal.in_prison() \
			and AFTER_DARK not in state.hidden_topics


## Whom I promised to be the only one: my partner or spouse, or somebody casual when we agreed on
## that. Null for nobody.
static func promised(state: GameState) -> Relationship:
	for r in state.living(["spouse", "partner"]):
		return r
	for r in state.living(["casual"]):
		if r.rules == "only":
			return r
	return null


## Remembers since when we've been together, when that isn't known yet.
static func begin(state: GameState, r: Relationship) -> void:
	if r.is_lover() and r.together_age == Relationship.NEVER:
		r.together_age = state.player.age
		r.dull_years = 0


## Whether we share a home. The married do.
static func live_together(r: Relationship) -> bool:
	return not r.away and (r.kind == "spouse" or (r.kind == "partner" and r.moved_in))


## We're a couple from now on, or lovers in secret when I have somebody already.
static func pair(state: GameState, r: Relationship) -> void:
	var with := promised(state)
	r.kind = "partner" if with == null or with == r else "affair"
	r.closeness = maxi(r.closeness, 40)
	begin(state, r)


## No promises. In secret when I made one to somebody else.
static func keep_casual(state: GameState, r: Relationship) -> void:
	var with := promised(state)
	r.kind = "casual" if with == null or with == r else "affair"
	r.rules = ""
	begin(state, r)


## Something my partner shouldn't hear about, if I have one.
static func hide_it(state: GameState, with: String) -> void:
	var from := promised(state)
	if from != null:
		state.love.secrets.append({"from": from.person.id, "with": with, "age": state.player.age})


# Dates -------------------------------------------------------------------------------------------

func love_of(r: Relationship) -> Dictionary:
	var loves: Array = data["loves"]
	return loves[r.person.id * 7 % loves.size()]


## How they feel, another way after every evening together: one of "moods".
func mood_of(state: GameState, r: Relationship) -> Dictionary:
	var moods: Array = data["moods"]
	return moods[(r.person.id * 3 + state.player.age * 5 + r.dates + r.nights) % moods.size()]


## What I notice about them before we go.
func mood_line(state: GameState, r: Relationship) -> String:
	var lines: Array = mood_of(state, r)["lines"]
	if r.away:
		lines = data["far_lines"]
	elif not both_adults(state, r.person):
		lines = data["teen_lines"]
	return StoryText.format(state, lines[(state.player.age + r.dates) % lines.size()], r)


## [{"id", "label", "icon", "cost", "hint", "mood", "off": can't afford it}]: what we could do, the
## best idea first, one of my own last. The same ones until something happens.
func dates(state: GameState, r: Relationship) -> Array[Dictionary]:
	var mood := String(mood_of(state, r)["id"])
	var ideas := _ideas(state, r)
	var picked: Array[Dictionary] = []
	_pick(picked, ideas, func(d: Dictionary) -> bool:
		return mood in (d["suits"] as Array) and d.has("needs"))
	if picked.is_empty():
		_pick(picked, ideas, func(d: Dictionary) -> bool: return mood in (d["suits"] as Array))
	if picked.is_empty() or picked[0].has("cost"):
		_pick(picked, ideas, func(d: Dictionary) -> bool: return not d.has("cost"))
	while picked.size() < OFFERED and _pick(picked, ideas, func(_d: Dictionary) -> bool: return true):
		pass
	var out: Array[Dictionary] = []
	for look: String in ["good", "plain", "risky"]:
		for def in picked:
			if _look_of(def, mood) == look:
				out.append(_idea(state, r, def, mood))
	if Abilities.has(state, "creativity"):
		var mine := _ideas(state, r, true)
		if not mine.is_empty():
			out.append(_idea(state, r, mine[0], mood))
	return out


# Everything we could do now, what we did lately last. own: only what I came up with myself.
func _ideas(state: GameState, r: Relationship, own := false) -> Array[Dictionary]:
	var teen := not both_adults(state, r.person)
	var told: Array = state.love.told.get("dates", [])
	var all: Array = data["dates"]
	var ranked: Array[Array] = []
	for i in all.size():
		var def: Dictionary = all[i]
		if bool(def.get("own", false)) != own or bool(def.get("teen", false)) != teen \
				or not state.launched(def):
			continue
		if not teen and (String(def.get("at", "")) == FAR) != r.away:
			continue
		if String(def.get("at", "")) == HOME and r.kind == "affair":
			continue
		if (def.get("needs", []) as Array).all(_has.bind(state, r)):
			ranked.append([told.find(i), hash([i, r.person.id, state.player.age, r.dates]), def])
	ranked.sort_custom(func(a: Array, b: Array) -> bool:
		return a[0] < b[0] if a[0] != b[0] else a[1] < b[1])
	var out: Array[Dictionary] = []
	for entry in ranked:
		out.append(entry[2])
	return out


# Adds the first idea that fits and isn't there yet. False when there's none.
static func _pick(picked: Array[Dictionary], ideas: Array[Dictionary], fits: Callable) -> bool:
	for def in ideas:
		if fits.call(def) and not picked.any(func(p: Dictionary) -> bool: return p["label"] == def["label"]):
			picked.append(def)
			return true
	return false


# Whether our life has what a date is about.
static func _has(need: String, state: GameState, r: Relationship) -> bool:
	match need:
		"job":
			return not r.career.is_empty() and not r.retired
		"kids":
			return live_together(r) and state.living(["child"]).any(func(c: Relationship) -> bool:
				return c.person.age >= 2 and c.person.age <= YOUNG_KID)
		"pet":
			return not state.leisure.favorite().is_empty()
		"long":
			return r.together_age != Relationship.NEVER \
					and state.player.age - r.together_age >= LONG_TOGETHER
		"old":
			return mini(state.player.age, r.person.age) >= OLD_COUPLE
	return false


# How well a date fits their mood.
static func _look_of(def: Dictionary, mood: String) -> String:
	if mood in (def["suits"] as Array):
		return "good"
	return "risky" if (def.get("never", {}) as Dictionary).has(mood) else "plain"


func _idea(state: GameState, r: Relationship, def: Dictionary, mood: String) -> Dictionary:
	var cost := Countries.scale_money(state, int(def.get("cost", 0)))
	var look := _look_of(def, mood)
	var note := String((def["never"] as Dictionary)[mood]) if look == "risky" else String(def["note"])
	return {"id": def["id"], "label": StoryText.format(state, def["label"], r), "icon": def["icon"],
			"cost": cost, "mood": look, "off": cost > maxi(state.player.money, 0),
			"hint": "%s · %s" % [TextFormat.money(cost) if cost > 0 else TextFormat.line("Free"),
			StoryText.format(state, note, r)]}


func dates_left(r: Relationship) -> int:
	return maxi(MOST_DATES - r.dates, 0)


## The moment on a date: {"label", "icon", "text", "answers": [{"id", "label", "hint", "mood",
## "odds"?}]}.
func scene(state: GameState, r: Relationship, date_id: String) -> Dictionary:
	var def := date(date_id)
	var answers: Array[Dictionary] = []
	for answer: Dictionary in def["answers"]:
		var known: bool = r.love_known and answer.get("love", "") == love_of(r)["id"]
		var row := {"id": str(answers.size()), "label": StoryText.format(state, answer["label"], r),
				"hint": StoryText.format(state, "Just what {they} loves" if known else String(answer["hint"]), r),
				"mood": "risky" if answer.get("safe", false) else "good"}
		if answer.has("check"):
			var check: Dictionary = answer["check"]
			row["odds"] = 100 if is_sure_date(state, r) \
					else roundi(EventEngine.success_chance(state, answer, r) * 100.0)
			row["hint"] += " · " + TextFormat.line("%s check, %d%%") % [TextFormat.line(
					String(check.get("attr", "closeness")).capitalize()), row["odds"]]
		answers.append(row)
	return {"label": StoryText.format(state, def["label"], r), "icon": def["icon"],
			"text": StoryText.format(state, def["scene"], r), "answers": answers}


## The first date with somebody always goes well with Winning Smile.
static func is_sure_date(state: GameState, r: Relationship) -> bool:
	return Perks.has(state, "winning_smile") and DATED not in r.marks


## option: "<date>:<index of the answer>", or "" for a quiet evening once the dates of this year are
## done. {"text", "icon", "title", "good": it went well, "know": what I found out about them, or ""},
## {} when it can't be done.
func go_on(state: GameState, r: Relationship, option := "") -> Dictionary:
	if not r.is_romantic():
		return {}
	begin(state, r)
	if dates_left(r) == 0:
		return _quiet_evening(state, r) if option.is_empty() else {}
	var id := option.get_slice(":", 0)
	var at := option.get_slice(":", 1).to_int() if ":" in option else -1
	var offered := dates(state, r).filter(func(d: Dictionary) -> bool:
		return d["id"] == id and not d["off"])
	var def := date(id)
	if offered.is_empty() or at < 0 or at >= (def["answers"] as Array).size():
		return {}
	var answer: Dictionary = def["answers"][at]
	var love := love_of(r)
	var loved: bool = answer.get("love", "") == love["id"]
	var fit := {"good": SUITS, "risky": -SUITS}.get(offered[0]["mood"], 0) as int
	var good: bool = not answer.has("check") or is_sure_date(state, r) \
			or state.rng.chance(EventEngine.success_chance(state, answer, r))
	if Perks.has(state, "winning_smile") and DATED not in r.marks:
		r.marks.append(DATED)
	state.player.money -= int(offered[0]["cost"])
	_remember_date(state, id)
	r.dates += 1
	r.dull_years = 0
	var before := r.closeness
	var know := ""
	if not good:
		r.add_closeness(FLOPPED)
	elif answer.get("safe", false):
		r.add_closeness(SAFE)
		state.player.add_stat("happiness", 1)
		Kindness.apply(r, "date", {Kindness.HAPPINESS: 1})
	else:
		r.add_closeness(CLOSER + fit + (LOVED if loved else 0) + (DARED if answer.has("check") else 0))
		state.player.add_stat("happiness", 3 if fit > 0 or loved else 2)
		Kindness.apply(r, "date", {Kindness.HAPPINESS: LOVED_DATE_HAPPINESS if loved else DATE_HAPPINESS})
		if loved and not r.love_known:
			r.love_known = true
			know = StoryText.format(state, love["know"], r)
	var text := StoryText.format(state, answer["text"] if good else answer["fail"], r)
	state.log_with({"person": r.person.id}, text)
	state.remember_interaction(r, "love:" + id, def["label"], r.closeness - before, text)
	return {"text": text, "icon": def["icon"], "title": offered[0]["label"], "good": good, "know": know}


func _quiet_evening(state: GameState, r: Relationship) -> Dictionary:
	var lines: Array = data["quiet_far" if r.away else "quiet"]
	var text := StoryText.format(state, lines[pick_line(state, "quiet", lines)], r)
	var before := r.closeness
	r.add_closeness(maxi(SAFE + MOST_DATES - r.dates, 0))  # the first ones still count a little
	r.dates += 1
	state.log_with({"person": r.person.id}, text)
	state.remember_interaction(r, "love:quiet", "A quiet evening", r.closeness - before, text)
	return {"text": text, "icon": ICONS["quiet"], "title": TextFormat.line("A quiet evening"),
			"good": true, "know": ""}


func _remember_date(state: GameState, id: String) -> void:
	var told: Array[int] = []
	told.assign(state.love.told.get("dates", []) as Array)
	var all: Array = data["dates"]
	for i in all.size():
		if (all[i] as Dictionary)["id"] == id:
			told.erase(i)
			told.append(i)
	while told.size() > TOLD_DATES:
		told.pop_front()
	state.love.told["dates"] = told


func date(id: String) -> Dictionary:
	for def: Dictionary in data["dates"]:
		if def["id"] == id:
			return def
	return {}


## The icon for something in the journal of a person ("love:letter"), "" for others.
func icon_of(interaction_id: String) -> String:
	var id := interaction_id.trim_prefix("love:")
	if ICONS.has(id):
		return ICONS[id]
	return date(id).get("icon", "")


# Big steps ---------------------------------------------------------------------------------------

## Whether moving in together is the next thing to ask.
static func can_move_in(state: GameState, r: Relationship) -> bool:
	return r.kind == "partner" and both_adults(state, r.person) and not r.moved_in \
			and state.home != null and state.love.years_since("move:%d" % r.person.id, state.player.age) > 0


static func move_in_odds(state: GameState, r: Relationship) -> float:
	return EventEngine.success_chance(state, {"check": MOVE_IN}, r)


static func move_in(state: GameState, r: Relationship) -> Dictionary:
	if not can_move_in(state, r):
		return {}
	begin(state, r)
	state.love.last["move:%d" % r.person.id] = state.player.age
	var before := r.closeness
	var text := ""
	if state.rng.chance(move_in_odds(state, r)):
		r.moved_in = true
		r.away = false
		r.add_closeness(5)
		state.player.add_stat("happiness", 4)
		text = StoryText.format(state, "{target} moved in with two suitcases and nine lamps. " +
				"We have opinions about the lamps.", r)
	else:
		r.add_closeness(-2)
		text = StoryText.format(state, "{target} isn't ready to share a bathroom shelf. Maybe next year.", r)
	state.log_with({"person": r.person.id}, text)
	state.remember_interaction(r, "love:move_in", "Move in together", r.closeness - before, text)
	return {"text": text, "icon": "key", "title": TextFormat.line("Move in together"),
			"good": r.moved_in, "know": ""}


## What I pay for a home of the usual cost: less with somebody who lives with me.
static func home_factor(state: GameState) -> float:
	for r in state.living(["partner", "spouse"]):
		if live_together(r):
			return HOME_SHARE
	return 1.0


## Picks from one of the lists in the data, not one of those told lately.
func pick_line(state: GameState, list: String, lines: Array) -> int:
	var told: Array[int] = []
	told.assign(state.love.told.get(list, []) as Array)
	var fresh: Array[int] = []
	for i in lines.size():
		if i not in told:
			fresh.append(i)
	var at: int = state.rng.pick(fresh) if not fresh.is_empty() else 0
	told.append(at)
	while told.size() > lines.size() * 3 / 4:
		told.pop_front()
	state.love.told[list] = told
	return at


## Problems in the couple's part of love.json, for the content linter.
static func validate(d: Dictionary) -> Array[String]:
	var problems: Array[String] = []
	var loves := {}
	for love: Dictionary in d.get("loves", []):
		loves[love.get("id", "")] = 0
		if String(love.get("label", "")).is_empty() or String(love.get("know", "")).is_empty():
			problems.append("love '%s' needs a label and 'know'" % love.get("id", ""))
	var teens := loves.duplicate()
	var free := {}
	var ids := {}
	var moods := {}
	for mood: Dictionary in d.get("moods", []):
		moods[mood["id"]] = 0
	for list: String in ["far_lines", "teen_lines", "quiet", "quiet_far", "night_lines"]:
		if (d.get(list, []) as Array).is_empty():
			problems.append("needs '%s'" % list)
	for def: Dictionary in d.get("dates", []):
		var id := String(def.get("id", ""))
		if id.is_empty() or ids.has(id):
			problems.append("missing or duplicate date '%s'" % id)
		ids[id] = true
		problems.append_array(_date_problems(def, id, moods))
		var teen: bool = def.get("teen", false)
		if not def.has("cost") and not def.has("needs") and not def.has("from_year") and not def.has("own"):
			var group := "teen" if teen else FAR if def.get("at", "") == FAR else "adult"
			free[group] = int(free.get(group, 0)) + 1
		for mood: Variant in def.get("suits", []):
			if not teen and def.get("at", "") != FAR and not def.has("needs") and not def.has("own") \
					and moods.has(mood):
				moods[mood] += 1
		var pool := teens if teen else loves
		for answer: Dictionary in def.get("answers", []):
			if answer.has("love") and not pool.has(answer["love"]):
				problems.append("date %s: unknown love '%s'" % [id, answer["love"]])
			elif answer.has("love"):
				pool[answer["love"]] += 1
	for love: String in loves:
		if int(loves[love]) < 5 or int(teens[love]) < 2:
			problems.append("love %s needs more answers, for grown-ups or teens" % love)
	for mood: String in moods:
		if int(moods[mood]) < 5:
			problems.append("mood %s: only %d dates suit it" % [mood, moods[mood]])
	for group: String in ["adult", "teen", FAR]:
		if int(free.get(group, 0)) == 0:
			problems.append("needs a free date anybody can have (%s)" % group)
	return problems


static func _date_problems(def: Dictionary, id: String, moods: Dictionary) -> Array[String]:
	var problems: Array[String] = []
	for key: String in ["label", "icon", "note", "suits", "scene", "answers"]:
		if not def.has(key):
			problems.append("date %s: missing '%s'" % [id, key])
	if not ResourceLoader.exists(Icons.ART_DIR % def.get("icon", "")):
		problems.append("date %s: no icon '%s'" % [id, def.get("icon", "")])
	for mood: Variant in (def.get("suits", []) as Array) + (def.get("never", {}) as Dictionary).keys():
		if not moods.has(mood):
			problems.append("date %s: unknown mood '%s'" % [id, mood])
	if def.get("at", HOME) not in [HOME, FAR]:
		problems.append("date %s: unknown place '%s'" % [id, def["at"]])
	for need: Variant in def.get("needs", []):
		if need not in ["job", "kids", "pet", "long", "old"]:
			problems.append("date %s: unknown need '%s'" % [id, need])
	if def.has("own") and (def.has("cost") or (def.get("suits", []) as Array).size() < moods.size()):
		problems.append("date %s: one of my own is free and suits every mood" % id)
	var answers: Array = def.get("answers", [])
	if answers.size() != 3:
		problems.append("date %s: needs three answers" % id)
	for answer: Dictionary in answers:
		if not (answer.has("label") and answer.has("hint") and answer.has("text")):
			problems.append("date %s: an answer needs a label, a hint and a text" % id)
		if answer.has("love") == answer.has("safe"):
			problems.append("date %s: '%s' needs either a love or 'safe'" % [id, answer.get("label", "")])
		if answer.has("check") != answer.has("fail"):
			problems.append("date %s: 'check' and 'fail' go together" % id)
	return problems
