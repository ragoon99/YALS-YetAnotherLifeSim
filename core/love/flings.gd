class_name Flings
extends RefCounted
## Something short with an end from the start: about once in FLING_YEARS somebody turns up on a card.
## If I say yes we have three memories to pick, then a goodbye; a few come back, years later.
## The kinds, memories and goodbyes are in after_dark.json. The spark never fades, it ends.

const FLING_YEARS := 3
const CHANCE := 0.4
const SPARK := 95
const MEMORIES := 3
const FELL := 60  # closeness from which a goodbye hurts
const FELL_COST := 8
const PROPER := 6
const DISTANCE_DC := 60
const STAY_JOB := -6
const RETURNS := 0.25
const RETURN_AFTER := Vector2i(5, 15)
const BACK := "fling_back"
const BACK_SPARK := 60


static func kind_of(state: GameState) -> Dictionary:
	for def: Dictionary in state.love_data.data["flings"]:
		if def["id"] == state.love.fling.get("kind", ""):
			return def
	return {}


static func person(state: GameState) -> Relationship:
	return state.find_relation(int(state.love.fling["id"])) if not state.love.fling.is_empty() else null


## Offers one on a card when it's time: an old flame needs an ex, the office a job (never the boss
## or anybody I lead: it's somebody from another company).
static func on_year(state: GameState, people: People) -> void:
	_close_open_one(state)
	if not Love.after_dark(state) or Nights.meets(state).is_empty() \
			or state.love.cards >= EventEngine.MOST_AFTER_DARK \
			or state.love.years_since("fling", state.player.age) < FLING_YEARS \
			or not state.rng.chance(CHANCE):
		return
	var kinds: Array[Dictionary] = []
	for def: Dictionary in state.love_data.data["flings"]:
		if (def["id"] == "flame" and _old_flame(state) == null) \
				or (def["id"] == "office" and state.job == null):
			continue
		kinds.append(def)
	var def: Dictionary = state.rng.pick(kinds)
	state.love.last["fling"] = state.player.age
	state.love.cards += 1
	var who := _old_flame(state) if def["id"] == "flame" \
			else Nights.stranger(state, Nights.somebody(state, people), "Somebody I just met")
	state.pending_events.append({"id": def["event"], "target": who.person.id})


# An ex who is single and doesn't hate me.
static func _old_flame(state: GameState) -> Relationship:
	for r in state.living(["ex"]):
		if r.partner_name.is_empty() and r.closeness >= 20 and Love.both_adults(state, r.person):
			return r
	return null


## It begins. who: the person, already with me on a card or not yet.
static func start(state: GameState, who: LifeCharacter, kind: String) -> void:
	var r := state.find_relation(who.id)
	if r == null:
		r = Nights.stranger(state, who, "Somebody I just met")
	Love.hide_it(state, who.first_name)
	r.kind = "fling"
	r.closeness = clampi(r.closeness, 25, 40)
	r.spark = SPARK
	r.together_age = state.player.age
	state.love.last["fling"] = state.player.age
	state.love.fling = {"id": who.id, "kind": kind, "left": MEMORIES, "picked": [], "cards": []}
	state.love.fling["cards"] = (kind_of(state)["cards"] as Array).duplicate()


## {"until", "line", "picked": how many, "rows"} for our page.
static func view(state: GameState) -> Dictionary:
	var r := person(state)
	var def := kind_of(state)
	var picked: Array = state.love.fling["picked"]
	var rows: Array[Dictionary] = []
	for id: String in state.love.fling["cards"]:
		var memory := memory_of(state, id)
		var done := id in picked
		var row := {"id": id, "label": StoryText.format(state, memory["label"], r),
				"icon": memory["icon"], "hint": TextFormat.line("Done") if done
				else TextFormat.line(String(memory.get("note", ""))),
				"mood": "good" if done else String(memory.get("mood", "plain")), "off": done}
		if memory.has("check") and not done:
			row["odds"] = roundi(EventEngine.success_chance(state, memory, r) * 100.0)
		rows.append(row)
	return {"until": TextFormat.line(String(def["until"])),
			"line": StoryText.format(state, def["line"], r), "picked": MEMORIES - left(state), "rows": rows}


static func left(state: GameState) -> int:
	return int(state.love.fling.get("left", 0))


static func memory_of(state: GameState, id: String) -> Dictionary:
	for def: Dictionary in state.love_data.data["memories"]:
		if def["id"] == id:
			return def
	return {}


## One of the three, or "" for a day alone. {"text", "icon", "door"}.
static func pick(state: GameState, id: String) -> Dictionary:
	var r := person(state)
	if r == null or left(state) <= 0 or (not id.is_empty() and (id not in state.love.fling["cards"]
			or id in state.love.fling["picked"])):
		return {}
	state.love.fling["left"] = left(state) - 1
	if id.is_empty():
		state.player.add_stat("happiness", 1)
		var alone := TextFormat.line("A day on my own. I read four pages and thought about the fifth person I know.")
		state.log_entry(alone)
		return {"text": alone, "icon": "book", "door": false}
	(state.love.fling["picked"] as Array).append(id)
	var memory := memory_of(state, id)
	var before := r.closeness
	var text := ""
	if memory.get("door", false):
		text = Nights._behind_the_door(state)
	elif memory.has("check") and not state.rng.chance(EventEngine.success_chance(state, memory, r)):
		text = StoryText.format(state, memory["fail"], r)
		r.add_closeness(2)
		state.log_with({"person": r.person.id}, text)
		return {"text": text, "icon": memory["icon"], "door": false}
	else:
		text = StoryText.format(state, memory["text"], r)
	r.add_closeness(int(memory["closeness"]))
	state.player.add_stat("happiness", int(memory["happiness"]))
	if memory.has("keep"):
		GiftBox.keep_memory(state, r.person, memory["keep"])
	state.log_with({"person": r.person.id}, text)
	state.remember_interaction(r, "love:" + id, memory["label"], r.closeness - before, text)
	return {"text": text, "icon": memory["icon"], "door": bool(memory.get("door", false))}


## {"icon", "title", "sub", "line", "rows"} of the last day.
static func last_day(state: GameState) -> Dictionary:
	var r := person(state)
	var def := kind_of(state)
	var rows: Array[Dictionary] = []
	var fell := r.closeness >= FELL
	for bye: Dictionary in state.love_data.data["goodbyes"]:
		var row := {"id": bye["id"], "label": TextFormat.line(String(bye["label"])), "icon": bye["icon"],
				"hint": StoryText.format(state, bye.get("note", ""), r), "mood": "plain"}
		match bye["id"]:
			"proper":
				row["hint"] = TextFormat.line("Happiness −%d · I fell for this one") % FELL_COST if fell \
						else TextFormat.line("Happiness +%d · a good memory") % PROPER
				row["mood"] = "risky" if fell else "good"
			"distance":
				row["odds"] = roundi(distance_odds(r) * 100.0)
				row["hint"] = TextFormat.line("This is cheating") if Love.promised(state) != null \
						else TextFormat.line("we'd be a couple")
				if Love.promised(state) != null:
					row["mood"] = "bad"
			"stay":
				if state.love.fling.has("stayed"):
					continue
				row["label"] = TextFormat.line(String(def["stay"]))
				row["mood"] = "risky"
				if state.job != null:
					row["hint"] = TextFormat.line("One more week · my boss notices")
			"leave":
				row["mood"] = "bad"
		rows.append(row)
	return {"icon": def["icon"], "title": TextFormat.line(String(def["title"])),
			"sub": TextFormat.line(String(def["sub"])), "line": StoryText.format(state, def["last"], r),
			"rows": rows}


static func distance_odds(r: Relationship) -> float:
	return Attributes.check_chance(r.closeness, DISTANCE_DC)


## How it ends. {"text", "icon", "again": one more memory first}.
static func goodbye(state: GameState, how: String) -> Dictionary:
	var r := person(state)
	if r == null:
		return {}
	var bye := {}
	for def: Dictionary in state.love_data.data["goodbyes"]:
		if def["id"] == how:
			bye = def
	if bye.is_empty() or (how == "stay" and state.love.fling.has("stayed")):
		return {}
	var text := ""
	if how == "stay":
		state.love.fling["stayed"] = true
		state.love.fling["left"] = 1
		r.add_closeness(4)
		if state.job != null:
			state.job.add_performance(STAY_JOB)
		text = TextFormat.line(String(state.love_data.data["stayed"]))
		state.log_with({"person": r.person.id}, text)
		return {"text": text, "icon": bye["icon"], "again": true}
	var fell := r.closeness >= FELL
	var returns := RETURNS
	text = StoryText.format(state, bye["text"], r)
	match how:
		"proper":
			state.player.add_stat("happiness", -FELL_COST if fell else PROPER)
		"address":
			state.player.add_stat("happiness", -FELL_COST / 2 if fell else 2)
			returns *= 2.0
		"leave":
			state.player.add_stat("happiness", -2 - (FELL_COST if fell else 0))
			returns = 0.0
		"distance":
			if state.rng.chance(distance_odds(r)):
				state.love.fling = {}
				r.kind = "stranger"
				Love.pair(state, r)
				r.away = true
				state.player.add_stat("happiness", 4)
				state.log_with({"person": r.person.id}, text)
				return {"text": text, "icon": bye["icon"], "again": false}
			text = StoryText.format(state, bye["fail"], r)
			state.player.add_stat("happiness", -FELL_COST if fell else -3)
	if fell and how != "distance":
		text += " " + StoryText.format(state, state.love_data.data["fell"], r)
	state.log_entry(text)
	_part(state, r, returns)
	return {"text": text, "icon": bye["icon"], "again": false}


# An ex stays an ex; somebody new goes home, and may come back.
static func _part(state: GameState, r: Relationship, returns: float) -> void:
	var was_flame: bool = state.love.fling["kind"] == "flame"
	state.love.fling = {}
	r.spark = Love.NO_SPARK
	if was_flame:
		r.kind = "ex"
		return
	r.kind = "stranger"
	state.relations.erase(r)
	if state.rng.chance(returns):
		var after := state.rng.randi_range(RETURN_AFTER.x, RETURN_AFTER.y)
		state.love.remember({"person": r.person.to_dict(), "met": "", "event": BACK,
				"then": state.player.age, "due": state.player.age + after})


# The year ended before we said goodbye.
static func _close_open_one(state: GameState) -> void:
	var r := person(state)
	if r != null and r.is_alive() and r.kind == "fling":
		state.log_entry(StoryText.format(state, state.love_data.data["slipped"], r))
		_part(state, r, 0.0)
	state.love.fling = {}


## Switched off, or into prison: over without a word.
static func forget(state: GameState) -> void:
	var r := person(state)
	if r != null:
		_part(state, r, 0.0)
