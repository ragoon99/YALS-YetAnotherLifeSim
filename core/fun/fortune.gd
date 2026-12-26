class_name Fortune
extends RefCounted
## One question a year for the fortune teller: a card, and what it would mean. She's right one time
## in three: then an event of its own comes within three years (data/events/pastimes.json,
## "fortune_<card>" or "fortune_<card>_other"). Option ids "fortune:<question>:<card>".

const ID := "fortune"
const MIN_AGE := 16
const PRICE := 80
const RIGHT := 1.0 / 3.0
const WITHIN := 3
const LATE := 2  # years she may still be right when it can't happen on the day
const CARDS := 3
## Question -> [name, icon, what she says about it].
const QUESTIONS := {
	"love": ["Love", "heart", "“You will meet a person. Or two.”"],
	"money": ["Money", "coin", "“I see numbers. Some are yours.”"],
	"years": ["The years ahead", "star", "“They come one at a time.”"],
}


static func row(state: GameState) -> Dictionary:
	return {"label": TextFormat.line("Fortune teller")} if state.player.age >= MIN_AGE else {}


static func price(state: GameState) -> int:
	return Countries.scale_money(state, PRICE)


static func is_done(state: GameState) -> bool:
	return ID in state.leisure.used_this_year


static func options(state: GameState) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for id: String in QUESTIONS:
		var name := TextFormat.line(QUESTIONS[id][0])
		out.append({"id": "fortune:" + id, "name": name, "label": name, "picture": QUESTIONS[id][1],
				"fact": TextFormat.line(QUESTIONS[id][2]), "open": "fortune:" + id,
				"off": is_done(state) or price(state) > state.player.money})
	return out


## The three cards on her table, all face down.
static func cards(state: GameState, question: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if is_done(state) or price(state) > state.player.money or not QUESTIONS.has(question):
		return out
	for i in CARDS:
		var name := TextFormat.line("Card %d, face down") % (i + 1)
		out.append({"id": "fortune:%s:%d" % [question, i], "name": name, "label": name})
	return out


## The events that could make a card come true.
static func event_ids(card: String) -> Array[String]:
	return ["fortune_" + card, "fortune_%s_other" % card]


## The card an event comes from, {} for any other event.
static func card_of(state: GameState, event_id: String) -> Dictionary:
	for def in state.pastime_data.list("fortunes"):
		if event_id in event_ids(def["id"]):
			return def
	return {}


static func ask(state: GameState, question: String) -> String:
	if is_done(state) or price(state) > state.player.money:
		return ""
	var pool := state.pastime_data.list("fortunes").filter(func(def: Dictionary) -> bool:
		return (def["about"] == question and Conditions.evaluate(def.get("when", ""), state)
				and not state.leisure.fortunes.any(
					func(f: Dictionary) -> bool: return f["id"] == def["id"])))
	if pool.is_empty():
		return ""
	state.leisure.used_this_year.append(ID)
	state.player.money -= price(state)
	var card: Dictionary = state.rng.pick(pool)
	if state.rng.chance(RIGHT):
		state.leisure.fortunes.append({"id": card["id"],
				"due": state.year + state.rng.randi_range(1, WITHIN), "asked": state.year})
	state.leisure.extra["card"] = card["id"]
	return TextFormat.line("The fortune teller turned over a card: %s. %s") \
			% [TextFormat.line(String(card["name"])), TextFormat.line(String(card["says"]))]


## Lets this year's true fortunes happen. One that can't (yet) waits up to LATE years.
static func on_year(state: GameState, people: People, events: EventEngine) -> void:
	for fortune: Dictionary in state.leisure.fortunes.duplicate():
		if int(fortune["due"]) > state.year:
			continue
		if _happens(state, people, events, fortune["id"]) \
				or state.year >= int(fortune["due"]) + LATE:
			state.leisure.fortunes.erase(fortune)


static func _happens(state: GameState, people: People, events: EventEngine, card: String) -> bool:
	if state.pastime_data.find("fortunes", card).get("brings", "") == "friend":
		var friend := Activities.make_friend(state, people)
		state.pending_events.append({"id": event_ids(card)[0], "target": friend.person.id})
		return true
	var ids := event_ids(card)
	if state.rng.chance(0.5):
		ids.reverse()
	for id in ids:
		var event := events.get_event(id)
		if event.is_empty() or not Conditions.evaluate(event.get("when", ""), state):
			continue
		var target := 0
		if event.has("target"):
			var back := "away" in (event.get("target_life", []) as Array)
			var there := EventEngine.targets(state, event).filter(
					func(r: Relationship) -> bool: return back or not r.away)
			if there.is_empty():
				continue
			target = (state.rng.pick(there) as Relationship).person.id
		state.pending_events.append({"id": id, "target": target})
		return true
	return false
