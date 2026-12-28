class_name Projects
extends RefCounted
## What I do with the hobbies I have on the go (Hobbies): the thing I'm working on, its contest, the
## person who turns up in it, my firsts, and what I made. All texts are in hobbies.json.
##
## In a hobby: "projects": [{"id", "name", "icon", "about", "years", "mid": {"text", "choices":
## [{"label", "text", "luck"}]}, "made" (what I have then), "note", "price", "done" (text), "ends":
## [{"way": one of WAYS, "label", "text", "together"?: only while they're alive}], "fail" (text), "left" (what I have then), "left_note",
## "left_label", "again"? (label), "skill"?, "cost"?, "min_age"?, "for"?: it's for somebody, with
## "ask" (for whom?), "label" (its name then) and "given" (the note once they have it)}],
## "contest": {"about", "icon", "first", "again", "gone" (texts), "safe", "bold", "silly" (labels), "silly_text", "thing" (what I
## win), "shows"?: things I made can be shown there}, "who": {"name", "gender", "about", "years" (older
## than me), "least"? (their age), or "age" (at our first contest), "icon"? (for no face)},
## "firsts": [{"name", "by" (see _has_done), "hint", "says", "proper"?}].
##
## Its cards are pending events (see Pastimes): "hobby_half:<hobby>", "hobby_made:…", "hobby_flop:…"
## and "hobby_contest:…".

const WAYS: Array[String] = ["give", "show", "sell", "keep"]
const HALF := "hobby_half"
const MADE := "hobby_made"
const FLOP := "hobby_flop"
const CONTEST := "hobby_contest"
const CARDS: Array[String] = [HALF, MADE, FLOP, CONTEST]
## Of what a year of the hobby teaches, for each year of a thing I finished, and of one that failed.
const LEARNED := 0.8
const FLOP_LEARNED := 0.4
const LUCK := 0.6
const MIN_LUCK := 0.1
const MAX_LUCK := 0.95
## Skill for a contest, the years until the next one of that hobby, and what being bold does.
const CONTEST_SKILL := 25
const CONTEST_YEARS := 3
const BOLD_CHANCE := -0.2
const BOLD_PRIZE := 2.5
const MIN_WIN := 0.05
const MAX_WIN := 0.9
const JOY := {"give": 5, "show": 6, "sell": 3, "keep": 3}
const GIVE_CLOSENESS := 15
const FUN := 4
const SILLY_JOY := 6
const FLOP_JOY := -4
const FIRST_JOY := 3
const WON_JOY := 8
const LOST_JOY := -3
## Things an heir gets, and the youngest age somebody can be taught at.
const PASSED_DOWN := 12
const LEARNS_FROM := 5
## The oldest somebody is when I meet them, and the years we have at least.
const OLDEST_MET := 70
const YEARS_TOGETHER := 8
## A first from before they were noted.
const LONG_AGO := -1
const TAKERS: Array[String] = ["spouse", "partner", "mother", "father", "child", "sibling",
		"grandmother", "grandfather", "grandchild", "friend"]


# Every year ------------------------------------------------------------------------------------

## What I'm working on goes on. One year before it's done something comes up.
static func on_year(state: GameState, id: String) -> void:
	meet_teacher(state, id)  # older saves never met them
	_miss(state, id)
	_check_firsts(state, id)
	var work: Dictionary = state.leisure.works.get(id, {})
	if work.is_empty():
		return
	if String(work["over"]).is_empty():
		work["left"] = int(work["left"]) - 1
		if int(work["left"]) > 0:
			_ask_halfway(state, id)
			return
		var works := _is_for_gone(state, id) or state.rng.chance(odds(state, id))
		work["over"] = MADE if works else FLOP
		state.hobby_data.learn(state, id, int(_working_on(state, id)["years"])
				* (LEARNED if works else FLOP_LEARNED))
		if not works:
			state.player.add_stat("happiness", FLOP_JOY)
	_queue(state, "%s:%s" % [work["over"], id])


static func odds(state: GameState, id: String) -> float:
	var def := _working_on(state, id)
	return clampf(LUCK + (state.leisure.skill(id) - int(def.get("skill", 0))) / 200.0
			+ float(state.leisure.works[id]["luck"]), MIN_LUCK, MAX_LUCK)


static func _ask_halfway(state: GameState, id: String) -> void:
	var work: Dictionary = state.leisure.works[id]
	if int(work["left"]) == 1 and not work["half"] and not _is_about_gone(state, id):
		_queue(state, "%s:%s" % [HALF, id])


# Whether halfway needs somebody who has died since: then it just goes on.
static func _is_about_gone(state: GameState, id: String) -> bool:
	var who := regular(state, id)
	if who.is_empty() or not who["gone"]:
		return false
	var person: LifeCharacter = who["person"]
	var texts := str(_working_on(state, id)["mid"])
	return person.first_name in texts or (not person.last_name.is_empty() and person.last_name in texts)


# Whether it's for somebody who has died since. I finish it for them.
static func _is_for_gone(state: GameState, id: String) -> bool:
	if not _working_on(state, id).has("for"):
		return false
	var r := state.find_relation(int(state.leisure.works[id]["who"]))
	return r == null or not r.is_alive()


static func _queue(state: GameState, what: String) -> void:
	if not state.pending_events.any(func(p: Dictionary) -> bool: return p.get("pastime", "") == what):
		Pastimes.queue(state, what)


# What to work on --------------------------------------------------------------------------------

static func find(state: GameState, id: String, project_id: String) -> Dictionary:
	for def: Dictionary in state.hobby_data.get_def(id).get("projects", []):
		if def["id"] == project_id:
			return def
	return {}


static func _working_on(state: GameState, id: String) -> Dictionary:
	var work: Dictionary = state.leisure.works.get(id, {})
	return {} if work.is_empty() else find(state, id, work["id"])


static func icon(state: GameState, id: String) -> String:
	return _working_on(state, id).get("icon", "")


## What it's called: "A song for Daria", "" for nothing.
static func title(state: GameState, id: String) -> String:
	var def := _working_on(state, id)
	if def.is_empty():
		return ""
	var work: Dictionary = state.leisure.works[id]
	return _named(def["label"] if def.has("label") and not String(work["name"]).is_empty()
			else def["name"], work["name"])


## "Done next year".
static func when_done(state: GameState, id: String) -> String:
	var work: Dictionary = state.leisure.works[id]
	var left := int(work["left"])
	if not String(work["over"]).is_empty() or left < 1:
		return TextFormat.line("Done this year")
	return TextFormat.line("Done next year") if left == 1 \
			else TextFormat.line("Done in %d years") % left


## What I could work on: [{"id": option id, "name", "icon", "sub", "note", "off", "who": I choose
## somebody first, "contest"}]. Things I finished are gone, but there's always another person.
static func choices(state: GameState, id: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var leisure := state.leisure
	var skill := leisure.skill(id)
	for def: Dictionary in state.hobby_data.get_def(id).get("projects", []):
		var current: bool = (leisure.works.get(id, {}) as Dictionary).get("id", "") == def["id"]
		if state.player.age < int(def.get("min_age", 0)) or (leisure.times(id, def["id"]) > 0
				and not def.has("for") and not current):
			continue
		var sub := TextFormat.line(String(def["about"]))
		var years := int(def["years"])
		var note := TextFormat.line("1 year") if years == 1 else TextFormat.line("%d years") % years
		var cost := state.hobby_data.price(state, int(def.get("cost", 0)))
		if skill < int(def.get("skill", 0)):
			sub = TextFormat.line("When I'm better at it")
		elif cost > 0:
			sub = "%s · %s" % [TextFormat.money(cost), sub]
		if current:
			sub = when_done(state, id)
			note = TextFormat.line("On it")
		out.append({"id": "hobby:work:%s:%s" % [id, def["id"]],
				"name": title(state, id) if current else TextFormat.line(String(def["name"])),
				"icon": def["icon"], "sub": sub, "note": note, "who": def.has("for"),
				"contest": false, "off": current or skill < int(def.get("skill", 0))
				or (def.has("for") and takers(state, id, def["id"]).is_empty())})
	if not state.legal.in_prison():
		out.append(contest_view(state, id))
	return out


## Everybody it could be for, love first: [{"id", "name", "sub", "person"}].
static func takers(state: GameState, id: String, project_id := "") -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var says := state.hobby_data.takers
	for kind in TAKERS:
		var people := state.living([kind])
		people.sort_custom(func(a: Relationship, b: Relationship) -> bool:
			return a.closeness > b.closeness)
		for r in people:
			if id == "chess" and project_id == "teach" and r.person.age < LEARNS_FROM:
				continue
			var key := "grandparent" if kind.begins_with("grand") and kind != "grandchild" \
					else "child" if kind == "grandchild" else kind
			out.append({"id": r.person.id, "name": r.person.full_name(), "person": r.person,
					"sub": "%s · %s" % [r.title(), TextFormat.line(String(says[key]))]})
	return out


static func start(state: GameState, id: String, project_id: String, person_id := 0) -> String:
	var def := find(state, id, project_id)
	var cost := state.hobby_data.price(state, int(def.get("cost", 0)))
	var r := state.find_relation(person_id)
	if def.is_empty() or state.leisure.skill(id) < int(def.get("skill", 0)) \
			or (def.has("for") and r == null):
		return ""
	if _is_over(state, id):
		return _decide_first(state, id)
	if not state.player.can_pay(cost):
		return TextFormat.line("I can't pay for that yet. I've drawn it instead, very small.")
	state.player.money -= cost
	_begin(state, id, project_id, person_id, "" if r == null else r.call_name())
	return TextFormat.line("%s. I've started, which is half of it, they say.") % title(state, id)


static func _begin(state: GameState, id: String, project_id: String, person_id: int,
		person_name: String) -> void:
	state.leisure.works[id] = {"id": project_id, "left": int(find(state, id, project_id)["years"]),
			"who": person_id, "name": person_name, "luck": 0.0, "half": false, "over": ""}
	_ask_halfway(state, id)


static func stop(state: GameState, id: String) -> String:
	if _is_over(state, id):
		return _decide_first(state, id)
	if not state.leisure.works.erase(id):
		return ""
	return TextFormat.line("Nothing planned any more. It's a hobby. It's allowed.")


# Its last card waits for my answer.
static func _is_over(state: GameState, id: String) -> bool:
	return not String((state.leisure.works.get(id, {}) as Dictionary).get("over", "")).is_empty()


static func _decide_first(state: GameState, id: String) -> String:
	return TextFormat.line("First I have to decide about this one: %s.") % title(state, id)


# The contest -----------------------------------------------------------------------------------

static func contest_chance(skill: int) -> float:
	return clampf((skill - 10) / 100.0, MIN_WIN, MAX_WIN)


## A row of choices().
static func contest_view(state: GameState, id: String) -> Dictionary:
	var def := state.hobby_data.get_def(id)
	var contest: Dictionary = def["contest"]
	var skill := state.leisure.skill(id)
	var next := int(state.leisure.last_contest.get(id, -CONTEST_YEARS)) + CONTEST_YEARS
	var sub := TextFormat.line("%d%% · %s") % [roundi(contest_chance(skill) * 100),
			TextFormat.line(String(contest["about"]))]
	var off := true
	if skill < CONTEST_SKILL:
		sub = TextFormat.line("When I'm better at it")
	elif state.player.age < next:
		sub = TextFormat.line("The next one is when I'm %d") % next
	elif "compete" in state.leisure.used_this_year:
		sub = TextFormat.line("One contest a year is plenty")
	else:
		off = state.legal.in_prison()
	return {"id": "hobby:contest:" + id, "name": TextFormat.line(String(def["compete"])),
			"icon": contest["icon"], "sub": sub, "note": "" if off else TextFormat.line("This year"),
			"who": false, "contest": true, "off": off,
			"odds": roundi(contest_chance(skill) * 100)}


## Its card comes at once.
static func enter_contest(state: GameState, id: String) -> void:
	if contest_view(state, id)["off"]:
		return
	state.leisure.used_this_year.append("compete")
	state.leisure.last_contest[id] = state.player.age
	state.leisure.count(id, "contest")
	meet(state, id)
	_queue(state, "%s:%s" % [CONTEST, id])


# Who's in it -------------------------------------------------------------------------------------

## With the hobby, but a rival only at the first contest.
static func meet_teacher(state: GameState, id: String) -> void:
	if not (state.hobby_data.get_def(id).get("who", {}) as Dictionary).has("age"):
		meet(state, id)


## Whoever turns up in this hobby is there from now on. They aren't among my people.
static func meet(state: GameState, id: String) -> void:
	var def: Dictionary = state.hobby_data.get_def(id).get("who", {})
	if def.is_empty() or state.leisure.regulars.has(id):
		return
	var c := LifeCharacter.new()
	c.id = state.take_person_id()
	var name := String(def["name"])
	c.first_name = name.get_slice(" ", 0)
	c.last_name = name.trim_prefix(c.first_name).strip_edges()
	c.gender = def["gender"]
	c.country = state.country
	c.age = int(def["age"]) if def.has("age") \
			else clampi(state.player.age + int(def["years"]), int(def.get("least", 0)), OLDEST_MET)
	c.look = Looks.met(c, c.country)
	state.leisure.regulars[id] = {"person": c, "gap": c.age - state.player.age,
			"ends": maxi(state.rng.randi_range(76, 97), c.age + YEARS_TOGETHER)}


## {"name", "sub", "person", "icon", "age", "gone"}, {} while I haven't met them.
static func regular(state: GameState, id: String) -> Dictionary:
	var known: Dictionary = state.leisure.regulars.get(id, {})
	if known.is_empty():
		return {}
	var def: Dictionary = state.hobby_data.get_def(id)["who"]
	var person: LifeCharacter = known["person"]
	var age := state.player.age + int(known["gap"])
	var gone := age > int(known["ends"])
	person.age = mini(age, int(known["ends"]))
	return {"name": person.full_name().strip_edges(), "person": person, "icon": def.get("icon", ""),
			"age": person.age, "gone": gone,
			"sub": TextFormat.line("Died when I was %d. I still hear it all.")
			% (int(known["ends"]) + 1 - int(known["gap"])) if gone
			else TextFormat.line(String(def["about"]))}


## Once, the year after they died.
static func _miss(state: GameState, id: String) -> void:
	var known: Dictionary = state.leisure.regulars.get(id, {})
	if known.is_empty() or state.player.age + int(known["gap"]) != int(known["ends"]) + 1:
		return
	state.player.add_stat("happiness", LOST_JOY)
	state.log_with({"art": state.hobby_data.get_def(id)["contest"]["icon"]}, TextFormat.line(
			"%s died this year. I thought about stopping, for about a minute.") % regular(state, id)["name"])


# My firsts -------------------------------------------------------------------------------------

## The next one, then the ones I had, the newest first: [{"name", "sub", "done"}].
static func firsts(state: GameState, id: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var defs: Array = state.hobby_data.get_def(id).get("firsts", [])
	var had: Array[int] = []
	for i in defs.size():
		var first: Dictionary = defs[i]
		if state.leisure.firsts.has("%s:%d" % [id, i]):
			had.append(i)
		elif out.is_empty():
			out.append({"name": TextFormat.line("Next: %s") % within(first), "done": false,
					"sub": TextFormat.line(String(first["hint"]))})
	had.sort_custom(func(a: int, b: int) -> bool:
		var first_age := int(state.leisure.firsts["%s:%d" % [id, a]])
		var second_age := int(state.leisure.firsts["%s:%d" % [id, b]])
		return first_age > second_age if first_age != second_age else a > b)
	for i in had:
		var first: Dictionary = defs[i]
		var age := int(state.leisure.firsts["%s:%d" % [id, i]])
		out.append({"name": TextFormat.line(String(first["name"])), "done": true,
				"sub": (TextFormat.line("A long time ago.") if age == LONG_AGO
				else TextFormat.line("At %d.") % age) + " " + TextFormat.line(String(first["says"]))})
	return out


## The name of a first in the middle of a line.
static func within(first: Dictionary) -> String:
	var name := TextFormat.line(String(first["name"]))
	return name if first.has("proper") else TextFormat.lower_first(name)


static func _check_firsts(state: GameState, id: String) -> void:
	var defs: Array = state.hobby_data.get_def(id).get("firsts", [])
	for i in defs.size():
		var first: Dictionary = defs[i]
		var key := "%s:%d" % [id, i]
		if state.leisure.firsts.has(key) or not _has_done(state, id, first["by"]):
			continue
		state.leisure.firsts[key] = state.player.age
		state.player.add_stat("happiness", FIRST_JOY)
		state.log_with({"art": "flag"}, TextFormat.line("My first in %s: %s. %s") % [
				state.hobby_data.name_of(id), within(first), TextFormat.line(String(first["says"]))])


# by: "skill:12", or what I did and how often, "sell:2": a way of WAYS, "contest", "win", "done" or the
# id of a project. "a|b" for either.
static func _has_done(state: GameState, id: String, by: String) -> bool:
	for one in by.split("|"):
		var what := one.get_slice(":", 0)
		var times := int(one.get_slice(":", 1)) if ":" in one else 1
		if (state.leisure.skill(id) if what == "skill" else state.leisure.times(id, what)) >= times:
			return true
	return false


# What I've made --------------------------------------------------------------------------------

## The newest first: [{"id", "name", "icon", "sub", "mine": I still have it, "hobby"}].
static func shelf(state: GameState) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for thing in state.leisure.made:
		var by := state.hobby_data.name_of(thing["hobby"]).capitalize()
		var of := String(thing["of"])
		var when := TextFormat.line("%s, at %d") % [by, thing["age"]] if of.is_empty() \
				else TextFormat.line("%s made it, at %d") % [of, thing["age"]]
		out.push_front({"id": int(thing["id"]), "name": thing["name"], "icon": thing["icon"],
				"sub": "%s · %s" % [when, thing["note"]], "mine": String(thing["state"]).is_empty(),
				"hobby": thing["hobby"], "when": when, "note": thing["note"]})
	return out


## "A portrait of Mom, a medal and 3 more".
static func shelf_text(state: GameState) -> String:
	var names: Array[String] = []
	for thing in shelf(state):
		var name := String(thing["name"])
		names.append(TextFormat.lower_first(name) if not names.is_empty()
				and name.get_slice(" ", 0) in ["A", "The"] else name)
	match names.size():
		0: return ""
		1: return names[0]
		2: return TextFormat.line("%s and %s") % [names[0], names[1]]
	return TextFormat.line("%s, %s and %d more") % [names[0], names[1], names.size() - 2]


static func thing_of(state: GameState, thing_id: int) -> Dictionary:
	for thing in state.leisure.made:
		if int(thing["id"]) == thing_id:
			return thing
	return {}


static func price_of(state: GameState, thing: Dictionary) -> int:
	return Countries.scale_money(state, int(thing["price"]))


## What I can do with one that's still mine: [{"id": option id, "way", "name", "icon", "sub", "note",
## "off"}].
static func thing_options(state: GameState, thing_id: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var thing := thing_of(state, thing_id)
	if thing.is_empty() or not String(thing["state"]).is_empty() or state.legal.in_prison():
		return out
	out.append({"id": "hobby:give:%d" % thing_id, "way": "give", "icon": "gift", "note": "",
			"name": TextFormat.line("Give it to somebody"), "off": takers(state, "").is_empty(),
			"sub": TextFormat.line("It would have a good home, or at least a home")})
	var hobby := String(thing["hobby"])
	var contest: Dictionary = state.hobby_data.get_def(hobby).get("contest", {})
	if contest.has("shows") and state.leisure.hobbies.has(hobby) and String(thing["of"]).is_empty():
		var view := contest_view(state, hobby)
		out.append({"id": view["id"], "way": "show", "icon": "picture", "name": view["name"],
				"sub": view["sub"], "note": view["note"], "off": view["off"]})
	if int(thing["price"]) > 0:
		out.append({"id": "hobby:sell:%d" % thing_id, "way": "sell", "icon": "coin", "off": false,
				"name": TextFormat.line("Sell it"), "note": TextFormat.money(price_of(state, thing)),
				"sub": TextFormat.line("To somebody who says they understand it")})
	return out


static func give(state: GameState, thing_id: int, person_id: int) -> String:
	var thing := thing_of(state, thing_id)
	var r := state.find_relation(person_id)
	if thing.is_empty() or r == null or not String(thing["state"]).is_empty():
		return ""
	_hand_over(state, thing, r, TextFormat.line("%s has it now, and tells everyone") % r.call_name())
	return TextFormat.line("I gave %s something: %s. There was a hug, and then a search for the right spot.") \
			% [r.call_name(), thing["name"]]


static func sell(state: GameState, thing_id: int) -> String:
	var thing := thing_of(state, thing_id)
	if thing.is_empty() or not String(thing["state"]).is_empty() or int(thing["price"]) <= 0:
		return ""
	_sell(state, thing)
	return TextFormat.line("I sold it: %s, for %s. I asked twice where it's going to live.") % [
			thing["name"], TextFormat.money(price_of(state, thing))]


static func _hand_over(state: GameState, thing: Dictionary, r: Relationship, note: String) -> void:
	thing["state"] = "given"
	thing["note"] = note
	r.add_closeness(GIVE_CLOSENESS)
	state.player.add_stat("happiness", JOY["give"])
	_did(state, thing, "give")


static func _sell(state: GameState, thing: Dictionary) -> void:
	thing["state"] = "sold"
	thing["note"] = TextFormat.line("Sold for %s when I was %d") % [
			TextFormat.money(price_of(state, thing)), state.player.age]
	state.player.money += price_of(state, thing)
	state.player.add_stat("happiness", JOY["sell"])
	_did(state, thing, "sell")


# What my parents made is no first of mine.
static func _did(state: GameState, thing: Dictionary, way: String) -> void:
	if String(thing["of"]).is_empty():
		state.leisure.count(thing["hobby"], way)
		_check_firsts(state, thing["hobby"])


static func _keep(state: GameState, id: String, name: String, icon: String, note: String,
		price: int) -> Dictionary:
	var newest := 0
	for thing in state.leisure.made:
		newest = maxi(newest, int(thing["id"]))
	var thing := {"id": newest + 1, "hobby": id, "icon": icon, "name": name, "note": note,
			"age": state.player.age, "price": price, "state": "", "of": ""}
	state.leisure.made.append(thing)
	return thing


## What I still have goes to my heir. of: what they called me.
static func pass_down(old: GameState, heir: GameState, of: String) -> void:
	for thing: Dictionary in old.leisure.made.filter(func(t: Dictionary) -> bool:
			return String(t["state"]).is_empty()).slice(-PASSED_DOWN):
		var one := thing.duplicate()
		if String(one["of"]).is_empty():
			one["of"] = of
		heir.leisure.made.append(one)


## Problems in a hobby of hobbies.json, for the content linter.
static func validate(def: Dictionary) -> Array[String]:
	var problems: Array[String] = []
	var id := String(def.get("id", ""))
	var ids := {}
	for project: Dictionary in def.get("projects", []):
		var name := "%s:%s" % [id, project.get("id", "")]
		ids[project.get("id", "")] = true
		for key: String in ["id", "name", "icon", "about", "made", "note", "done", "fail", "left",
				"left_note", "left_label"]:
			if String(project.get(key, "")).is_empty():
				problems.append("%s: missing %s" % [name, key])
		if int(project.get("years", 0)) not in [1, 2, 3]:
			problems.append("%s: takes 1 to 3 years" % name)
		var mid: Dictionary = project.get("mid", {})
		var answers: Array = mid.get("choices", [])
		if String(mid.get("text", "")).is_empty() or answers.size() != 3 or not answers.all(
				func(c: Dictionary) -> bool: return c.has_all(["label", "text", "luck"])):
			problems.append("%s: needs a text and three answers halfway" % name)
		var ways: Array = (project.get("ends", []) as Array).map(
				func(end: Dictionary) -> String: return end.get("way", ""))
		if "keep" not in ways or not ways.all(func(way: String) -> bool: return way in WAYS):
			problems.append("%s: ends must be of %s, with keep" % [name, WAYS])
		if ("sell" in ways) != (int(project.get("price", 0)) > 0):
			problems.append("%s: a price and a way to sell belong together" % name)
		if project.has("for") != ("give" in ways) \
				or (project.has("for") and not project.has_all(["ask", "label", "given"])):
			problems.append("%s: for somebody means give, ask, label and given" % name)
	if ids.size() != 3:
		problems.append("%s: needs three projects of its own" % id)
	var contest: Dictionary = def.get("contest", {})
	for key: String in ["about", "icon", "first", "again", "gone", "safe", "bold", "silly",
			"silly_text", "thing"]:
		if String(contest.get(key, "")).is_empty():
			problems.append("%s: contest has no %s" % [id, key])
	var who: Dictionary = def.get("who", {})
	if not who.has_all(["name", "gender", "about"]) or who.has("age") == who.has("years"):
		problems.append("%s: who needs name, gender, about, and age or years" % id)
	var firsts_of: Array = def.get("firsts", [])
	if firsts_of.size() != 3:
		problems.append("%s: needs three firsts" % id)
	for first: Dictionary in firsts_of:
		if not first.has_all(["name", "by", "hint", "says"]):
			problems.append("%s: a first needs name, by, hint and says" % id)
			continue
		for one in String(first["by"]).split("|"):
			var what := one.get_slice(":", 0)
			if what not in WAYS + (["skill", "contest", "win", "done"] as Array[String]) \
					and not ids.has(what):
				problems.append("%s: unknown first '%s'" % [id, one])
	return problems


# As events ---------------------------------------------------------------------------------------

static func is_valid(state: GameState, what: String) -> bool:
	var id := what.get_slice(":", 1)
	if state.hobby_data == null or not state.leisure.hobbies.has(id):
		return false
	if what.begins_with(CONTEST):
		return not state.legal.in_prison()
	if _working_on(state, id).is_empty() or not state.hobby_data.goes_on(state, id):
		return false
	var work: Dictionary = state.leisure.works[id]
	if what.begins_with(HALF):
		return int(work["left"]) == 1 and not work["half"] and not _is_over(state, id)
	return work["over"] == what.get_slice(":", 0)


## As LifeSession.current_event() gives it, with "ready" texts.
static func view(state: GameState, what: String) -> Dictionary:
	var id := what.get_slice(":", 1)
	var kind := _kind_of(state, what)
	var out := {"id": "pastime_" + kind, "ready": true}
	var choices: Array[Dictionary] = []
	if kind == CONTEST:
		var contest: Dictionary = state.hobby_data.get_def(id)["contest"]
		out["text"] = _contest_text(state, id)
		out["art"] = contest["icon"]
		for way: String in ["safe", "bold"]:
			var chance := roundi(_chance_of(state, id, way) * 100)
			choices.append(_choice(TextFormat.line(String(contest[way])),
					TextFormat.line("%d%% · more prize money") % chance if way == "bold"
					else TextFormat.line("%d%% to win") % chance, "risky" if chance < 40 else "good"))
		if not regular(state, id).get("gone", false):
			choices.append(_choice(TextFormat.line(String(contest["silly"])),
					TextFormat.line("Nothing to win. Good for me."), "plain"))
	else:
		var def := _working_on(state, id)
		var work: Dictionary = state.leisure.works[id]
		var name := String(work["name"])
		out["art"] = def["icon"]
		match kind:
			HALF:
				out["text"] = _named(def["mid"]["text"], name)
				for choice: Dictionary in def["mid"]["choices"]:
					var luck := float(choice["luck"])
					choices.append(_choice(_named(choice["label"], name),
							TextFormat.line("Good for the result") if luck >= 0.15
							else TextFormat.line("Helps a little") if luck > 0.0
							else TextFormat.line("More fun, and more risk"),
							"good" if luck > 0.0 else "risky"))
			MADE:
				out["text"] = _named("{who} isn't here to see how this ends. I finished it anyway, for both of us."
						if _is_for_gone(state, id) else def["done"], name)
				for end in _ends(state, id):
					var way := String(end["way"])
					var label := _named(end["label"], name)
					if way == "sell":
						label += " · " + TextFormat.money(Countries.scale_money(state, int(def["price"])))
					choices.append(_choice(label, _way_hint(way, name),
							"plain" if way == "keep" else "good"))
			FLOP:
				out["text"] = _named(def["fail"], name)
				choices.append(_choice(TextFormat.line(String(def["left_label"])),
						TextFormat.line("With what I've made"), "plain"))
				var years := int(def["years"])
				choices.append(_choice(TextFormat.line(String(def.get("again", "Start it again"))),
						TextFormat.line("1 year") if years == 1 else TextFormat.line("%d years") % years,
						"plain"))
	out["choices"] = choices
	out["card"] = {"art": out["art"]}
	return out


static func resolve(state: GameState, what: String, choice_index: int) -> Dictionary:
	var id := what.get_slice(":", 1)
	match _kind_of(state, what):
		CONTEST:
			return {"text": _compete(state, id, ["safe", "bold", "silly"][choice_index])}
		HALF:
			var work: Dictionary = state.leisure.works[id]
			var choice: Dictionary = _working_on(state, id)["mid"]["choices"][choice_index]
			work["half"] = true
			work["luck"] = float(choice["luck"])
			state.player.add_stat("happiness", FUN if float(choice["luck"]) <= 0.0 else 1)
			return {"text": _named(choice["text"], work["name"])}
		MADE:
			return {"text": _finish(state, id, _ends(state, id)[choice_index])}
	return {"text": _give_up(state, id, choice_index == 0)}


# What I do for somebody who died doesn't fail, also when they died in the same year.
static func _kind_of(state: GameState, what: String) -> String:
	var kind := what.get_slice(":", 0)
	return MADE if kind == FLOP and _is_for_gone(state, what.get_slice(":", 1)) else kind


static func _ends(state: GameState, id: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var r := state.find_relation(int(state.leisure.works[id]["who"]))
	for end: Dictionary in _working_on(state, id)["ends"]:
		if ((end["way"] != "give" and not end.has("together")) or (r != null and r.is_alive())) \
				and (end["way"] in ["give", "keep"] or not state.legal.in_prison()):
			out.append(end)
	return out


static func _finish(state: GameState, id: String, end: Dictionary) -> String:
	var def := _working_on(state, id)
	var work: Dictionary = state.leisure.works[id]
	var name := String(work["name"])
	var thing := _keep(state, id, _named(def["made"], name), def["icon"], _named(def["note"], name),
			int(def["price"]))
	state.leisure.works.erase(id)
	state.leisure.count(id, "done")
	state.leisure.count(id, def["id"])
	match String(end["way"]):
		"give":
			_hand_over(state, thing, state.find_relation(int(work["who"])), _named(def["given"], name))
		"sell":
			_sell(state, thing)
		"show":
			state.fame.add_fame(Social.HOBBY_WIN_FAME / 2.0)
			state.player.add_stat("happiness", JOY["show"])
			state.leisure.count(id, "show")
		_:
			state.player.add_stat("happiness", JOY["keep"])
	_check_firsts(state, id)
	return _named(end["text"], name)


static func _give_up(state: GameState, id: String, keeps: bool) -> String:
	var def := _working_on(state, id)
	var work: Dictionary = state.leisure.works[id]
	if not keeps:
		_begin(state, id, def["id"], int(work["who"]), work["name"])
		return TextFormat.line("From the beginning, then. I know the way by now.")
	var name := _named(def["left"], work["name"])
	_keep(state, id, name, def["icon"], _named(def["left_note"], work["name"]), 0)
	state.leisure.works.erase(id)
	return TextFormat.line("I kept what was left: %s. One day it'll be a good story.") % name


static func _chance_of(state: GameState, id: String, way: String) -> float:
	return clampf(contest_chance(state.leisure.skill(id)) + (BOLD_CHANCE if way == "bold" else 0.0),
			MIN_WIN, MAX_WIN)


static func _contest_text(state: GameState, id: String) -> String:
	var contest: Dictionary = state.hobby_data.get_def(id)["contest"]
	var who := regular(state, id)
	if not who.is_empty() and who["gone"]:
		return TextFormat.line(String(contest["gone"]))
	return TextFormat.line(String(contest["first"])) \
			if who.is_empty() or state.leisure.times(id, "contest") <= 1 else TextFormat.line(String(contest["again"])).replace("{age}", str(who["age"]))


static func _compete(state: GameState, id: String, way: String) -> String:
	var def := state.hobby_data.get_def(id)
	var contest: Dictionary = def["contest"]
	if way == "silly":
		state.player.add_stat("happiness", SILLY_JOY)
		_check_firsts(state, id)
		return TextFormat.line(String(contest["silly_text"]))
	if not state.rng.chance(_chance_of(state, id, way)):
		state.player.add_stat("happiness", LOST_JOY)
		_check_firsts(state, id)
		return TextFormat.line(String(def["lose"]))
	var prize: Array = def["prize"]
	var amount := roundi(state.rng.randi_range(int(prize[0]), int(prize[1]))
			* Countries.factor(state, "salary") * (BOLD_PRIZE if way == "bold" else 1.0))
	state.player.money += amount
	state.leisure.wins += 1
	state.leisure.count(id, "win")
	state.fame.add_fame(Social.HOBBY_WIN_FAME)
	state.player.add_stat("happiness", WON_JOY)
	if state.leisure.times(id, "win") == 1:
		_keep(state, id, TextFormat.line(String(contest["thing"])), contest["icon"],
				TextFormat.line("From the first one I won"), 0)
	_check_firsts(state, id)
	return TextFormat.line(String(def["win"])) % TextFormat.money(amount)


static func _way_hint(way: String, name: String) -> String:
	match way:
		"give": return TextFormat.line("Brings me closer to %s") % name
		"show": return TextFormat.line("People will talk about it")
		"sell": return TextFormat.line("Then it's gone")
	return TextFormat.line("With what I've made")


static func _choice(label: String, hint: String, mood: String) -> Dictionary:
	return {"label": label, "hint": {"text": hint, "mood": mood}}


static func _named(text: String, name: String) -> String:
	return TextFormat.line(text).replace("{who}", name)
