class_name BigMoments
extends RefCounted
## What nobody should miss: getting fired, a death, a break-up, a promotion... While a year passes
## the systems tell() what happened; offer() then turns the biggest of it into cards that come
## before the year's events. In the log these lines stand out ("big", see LifeLog).
##
## moments.json, "kinds": id -> {"tone": "sad"|"good", "weight" (the biggest come first), "art"?,
## "more": [a second sentence], or by who it was ({"parent": [...]}, see GROUPS), "answers":
## [Answer], or "answers_of": another kind's}. Without answers there is one button.
## Answer: an event's choice (see EventEngine) and "hint" (without a check) or "closer" (what
## comes after "Dad +8"), "needs"? (see _fits), "from_age"?, "to_age"?, "with"? (it's about somebody
## I'm close to, see company()), "opens"? ("jobs" or "doctor": the page it leads to). The first
## ANSWERS that fit are offered. They're small: never a second punishment.

const PATH := "res://data/moments.json"
const LOG_KIND := "big"
const DIED := "died"
const TONES: Array[String] = ["sad", "good"]
const MOST := 3
const ANSWERS := 2
## Somebody outside my closest family counts from here on.
const CLOSE := 40
const COMPANY_CLOSENESS := 20
const COMPANY_AGE := 5
const ALWAYS: Array[String] = ["mother", "father", "child", "partner", "spouse", "affair"]
const PARENTS: Array[String] = ["mother", "father"]
const GROUPS := {
	"mother": "parent", "father": "parent", "grandmother": "grandparent",
	"grandfather": "grandparent", "partner": "love", "spouse": "love", "affair": "love",
	"child": "child", "grandchild": "child", "sibling": "sibling", "friend": "friend",
}
const NEEDS: Array[String] = ["outside", "inside", "company", "free", "jobs", "doctor", "was:partner",
		"was:affair"]
const OPENS: Array[String] = ["jobs", "doctor"]

var _kinds: Dictionary = {}


func load_file() -> void:
	set_data(DataLoader.load_dict(PATH))


func set_data(data: Dictionary) -> void:
	_kinds = data.get("kinds", {})


func get_kind(kind: String) -> Dictionary:
	return _kinds.get(kind, {})


func answers_of(kind: String) -> Array:
	var def := get_kind(kind)
	return get_kind(def["answers_of"]).get("answers", []) if def.has("answers_of") \
			else def.get("answers", [])


# While the year passes ----------------------------------------------------------------------------

## Whether somebody's death is more than a line in the log.
static func matters(r: Relationship) -> bool:
	return r.kind in ALWAYS or r.closeness >= CLOSE


## Logs something big. text: its first sentence. about: "person" (id), "was" (their kind, when that
## changes), "name" (the card's bold words) and "sub" (beside it), "chips" (what it cost me).
static func tell(state: GameState, kind: String, text: String, about: Dictionary = {}) -> void:
	Social.note(state, kind, int(about.get("person", 0)))
	var data := state.moment_data
	var def := data.get_kind(kind) if data != null else {}
	var r := state.find_relation(int(about.get("person", 0)))
	var picture := {}
	if r != null:
		picture["person"] = r.person.id
	if def.is_empty():
		state.log_with(picture, text)
		return
	if def.has("art"):
		picture["art"] = def["art"]
	var fact := {"kind": kind, "line": text, "text": text, "person": 0, "was": "", "name": "",
			"sub": "", "chips": []}
	fact.merge(about, true)
	var more := _more(state, def, fact, r)
	if not more.is_empty():
		fact["text"] = "%s %s" % [text, more]
	state.moments.append(fact)
	state.log_with(picture, fact["text"], LOG_KIND)


# Picked without the life's dice, so a story changes nothing else.
static func _more(state: GameState, def: Dictionary, fact: Dictionary, r: Relationship) -> String:
	var lines: Array = []
	if def.get("more") is Dictionary:
		lines = def["more"][GROUPS.get(fact["was"], "other")]
	else:
		lines = def.get("more", [])
	if lines.is_empty():
		return ""
	return StoryText.format(state, lines[(state.year + int(fact["person"])) % lines.size()], r)


## Changes my happiness and returns the chip that says by how much really, in a list.
static func feel(state: GameState, change: int) -> Array[Dictionary]:
	var before := state.player.get_stat("happiness")
	state.player.add_stat("happiness", change)
	return happiness_chips(state.player.get_stat("happiness") - before)


static func happiness_chips(change: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if change != 0:
		out.append(chip(TextFormat.line("Happiness") + (" +%d" if change > 0 else " −%d")
				% absi(change), change > 0))
	return out


static func chip(text: String, good: bool) -> Dictionary:
	return {"kind": "positive" if good else "negative", "text": text}


# When it has passed -------------------------------------------------------------------------------

## This year's cards, biggest first: {"ask": pending events, "tell": notices for LifeSession}.
## from: leaves out the first ones of state.moments, which had their cards at the birthday.
static func offer(state: GameState, from := 0) -> Dictionary:
	var ask: Array[Dictionary] = []
	var told: Array[Dictionary] = []
	var data := state.moment_data
	if data == null:
		return {"ask": ask, "tell": told}
	var all := _joined(state.moments.slice(from))
	all.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return data._weight(a) > data._weight(b))
	for fact: Dictionary in all.slice(0, MOST):
		var with := company(state, fact)
		var fitting := data._fitting(state, fact, with)
		if fitting.is_empty():
			told.append(data._notice(state, fact))
		else:
			ask.append({"id": "moment_" + String(fact["kind"]), "target": int(fact["person"]),
					"moment": fact, "answers": fitting,
					"with": with.person.id if with != null else 0})
	return {"ask": ask, "tell": told}


# Everybody who died this year shares one card, and is on it with their first sentence.
static func _joined(moments: Array[Dictionary]) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var dead: Array[Dictionary] = []
	for fact in moments:
		if fact["kind"] == DIED:
			dead.append(fact)
		else:
			out.append(fact)
	if dead.size() < 2:
		return out + dead
	dead.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return ALWAYS.has(a["was"]) and not ALWAYS.has(b["was"]))
	var one: Dictionary = dead[0].duplicate(true)
	var lines := PackedStringArray()
	var names := PackedStringArray()
	var loss := 0
	one["people"] = []
	one["told"] = []
	for fact in dead:
		lines.append(fact["line"])
		names.append(fact["name"])
		loss += int(fact["loss"])
		(one["people"] as Array).append(fact["person"])
		(one["told"] as Array).append(fact["text"])
	one["text"] = " ".join(lines)
	one["name"] = ", ".join(names)
	one["sub"] = ""
	one["chips"] = happiness_chips(-loss)
	out.append(one)
	return out


func _weight(fact: Dictionary) -> int:
	var weight := int(get_kind(fact["kind"])["weight"])
	return weight if fact["kind"] != DIED or fact["was"] in ALWAYS else weight - 40


func _fitting(state: GameState, fact: Dictionary, with: Relationship) -> Array[int]:
	var out: Array[int] = []
	var list := answers_of(fact["kind"])
	for i in list.size():
		var answer: Dictionary = list[i]
		if out.size() < ANSWERS and _fits(state, fact, answer, with):
			out.append(i)
	return out


static func _fits(state: GameState, fact: Dictionary, answer: Dictionary, with: Relationship) -> bool:
	if state.player.age < int(answer.get("from_age", 0)) \
			or state.player.age > int(answer.get("to_age", 999)):
		return false
	for need: String in answer.get("needs", []):
		var ok := false
		match need:
			"outside":
				ok = not state.legal.in_prison()
			"inside":
				ok = state.legal.in_prison()
			"company":
				ok = with != null
			"free":
				ok = state.living(["partner", "spouse"]).is_empty()
			"jobs", "doctor":
				ok = can_open(state, need)
			_:
				ok = need == "was:" + String(fact["was"])
		if not ok:
			return false
	return true


## Whether an answer's page is there right now.
static func can_open(state: GameState, page: String) -> bool:
	if page == "doctor":
		return Activities.available(state).any(func(a: Dictionary) -> bool: return a["id"] == "doctor")
	return state.job == null and state.careers != null and Work.actions(state, state.careers).any(
			func(a: Dictionary) -> bool: return a["id"] == "find_job")


## Who I could be with now: my other parent when one died, the family of a child, my partner, or
## whoever is closest. Null for nobody.
static func company(state: GameState, fact: Dictionary) -> Relationship:
	var gone: Array = fact.get("people", [fact["person"]])
	var young := state.player.age < Attributes.ADULT_AGE
	var best: Relationship = null
	var most := 0
	for r in state.living():
		if not (r.is_family() or r.is_romantic() or r.kind == "friend") or r.person.id in gone \
				or r.closeness < COMPANY_CLOSENESS or r.person.age < COMPANY_AGE:
			continue
		var value := r.closeness
		if r.kind in PARENTS and (young or fact["was"] in PARENTS):
			value += 60
		elif r.kind in ["partner", "spouse"]:
			value += 30
		elif r.is_family():
			value += 10
		if value > most:
			best = r
			most = value
	return best


# As events ----------------------------------------------------------------------------------------

## As LifeSession.current_event() gives it: "card" is what EventCard needs.
func view(state: GameState, pending: Dictionary) -> Dictionary:
	var fact: Dictionary = pending["moment"]
	var choices: Array[Dictionary] = []
	for i: int in pending["answers"]:
		var answer: Dictionary = answers_of(fact["kind"])[i]
		var target := _target(state, pending, answer)
		choices.append({"label": StoryText.format(state, answer["label"], target),
				"hint": _hint(state, answer, target)})
	return {"id": pending["id"], "text": fact["text"], "card": card(state, fact), "choices": choices}


## How it looks: {"kicker", "relation", "tone", "cost": chips}, maybe "art", "framed": [who died],
## "torn": who left, and "told": the lines in the log it stands for.
func card(state: GameState, fact: Dictionary) -> Dictionary:
	var def := get_kind(fact["kind"])
	var out := {"kicker": fact["name"], "relation": fact["sub"], "tone": def["tone"],
			"cost": fact["chips"], "told": fact.get("told", [fact["text"]])}
	if def.has("art"):
		out["art"] = def["art"]
	var people: Array[LifeCharacter] = []
	for id: Variant in fact.get("people", [fact["person"]]):
		var r := state.find_relation(int(id))
		if r != null:
			people.append(r.person)
	if people.is_empty():
		return out
	if fact["kind"] == DIED:
		out["framed"] = people
	else:
		out["torn"] = people[0]
	return out


func _notice(state: GameState, fact: Dictionary) -> Dictionary:
	var look := card(state, fact)
	look["first"] = true
	look["chips"] = look["cost"]
	look.erase("cost")
	if look["tone"] == "good":
		look["button"] = TextFormat.line("Nice.")
	return {"text": fact["text"], "art": look.get("art", ""), "card": look}


static func _target(state: GameState, pending: Dictionary, answer: Dictionary) -> Relationship:
	return state.find_relation(int(pending["with" if answer.get("with", false) else "target"]))


static func _hint(state: GameState, answer: Dictionary, target: Relationship) -> Dictionary:
	if answer.has("check"):
		return EventEngine.choice_hint(state, answer, target)
	if not answer.has("closer"):
		return {"text": TextFormat.line(String(answer["hint"])), "mood": "plain"}
	var closer := 0
	for effect: Dictionary in answer["effects"]:
		closer += int(effect.get("closeness", 0))
	return {"text": "%s +%d · %s" % [target.call_name(), closer,
			TextFormat.line(String(answer["closer"]))], "mood": "plain"}


## Returns EventEngine.resolve's result, with "opens" for an answer that leads somewhere and "bond"
## ({"who", "change"}) when it brought somebody closer whom the card isn't about.
func resolve(state: GameState, pending: Dictionary, choice_index: int) -> Dictionary:
	var fact: Dictionary = pending["moment"]
	var answers: Array = pending["answers"]
	var answer: Dictionary = answers_of(fact["kind"])[int(answers[choice_index])]
	var target := _target(state, pending, answer)
	var before := target.closeness if target != null else 0
	var result := EventEngine.resolve_choice(state, answer, target)
	if answer.has("opens") and can_open(state, answer["opens"]):
		result["opens"] = answer["opens"]
	if answer.get("with", false):
		result["bond"] = {"who": target.person.first_name, "change": target.closeness - before}
	return result


## Problems in moments.json, for the content linter.
static func validate(data: Dictionary) -> Array[String]:
	var problems: Array[String] = []
	var kinds: Dictionary = data.get("kinds", {})
	if kinds.is_empty():
		problems.append("no kinds")
	for kind: String in kinds:
		var def: Dictionary = kinds[kind]
		if def.get("tone", "") not in TONES or not def.has("weight"):
			problems.append(kind + ": needs a tone (sad or good) and a weight")
		if def.get("more") is Dictionary:
			var by_group: Dictionary = def["more"]
			for group: String in GROUPS.values() + ["other"]:
				if (by_group.get(group, []) as Array).is_empty():
					problems.append("%s: no line for '%s'" % [kind, group])
		if def.has("answers_of") and not kinds.has(def["answers_of"]):
			problems.append("%s: unknown kind '%s'" % [kind, def["answers_of"]])
		var always := 0
		for answer: Dictionary in def.get("answers", []):
			var name := "%s: '%s'" % [kind, answer.get("label", "")]
			var needs: Array = answer.get("needs", [])
			always += int(needs.is_empty() or needs in [["outside"], ["inside"]])
			for need: String in needs:
				if need not in NEEDS:
					problems.append("%s: unknown need '%s'" % [name, need])
			if answer.has("check"):
				if not answer.has_all(["success", "fail"]):
					problems.append(name + ": a check needs success and fail")
			elif not answer.has("text") or answer.has("hint") == answer.has("closer"):
				problems.append(name + ": needs a text, and either a hint or closer")
			if answer.get("with", false) and "company" not in needs:
				problems.append(name + ": 'with' needs company")
			if answer.has("opens") and answer["opens"] not in OPENS:
				problems.append("%s: can't open '%s'" % [name, answer["opens"]])
			var effects: Array = answer.get("effects", []) \
					+ (answer.get("success", {}) as Dictionary).get("effects", []) \
					+ (answer.get("fail", {}) as Dictionary).get("effects", [])
			for problem: Dictionary in effects.filter(func(e: Dictionary) -> bool:
					return int(e.get("add", 0)) < 0 or int(e.get("closeness", 0)) < 0):
				problems.append("%s: an answer never hurts (%s)" % [name, problem])
		if def.has("answers") and always == 0:
			problems.append(kind + ": no answer that always fits")
	return problems
