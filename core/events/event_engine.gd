class_name EventEngine
extends RefCounted
## Loads events from data, picks eligible ones each year, and resolves the player's choice.
##
## Event: {"id", "text", "when"?, "weight"?, "once"?, "cooldown"?, "target"?,
## "effects"? | "choices"?}
## "cooldown" is the number of years before a repeatable event can fire again.
## "target" is a list of relation kinds (e.g. ["mother", "father"]); the event then needs a
## living person of one of those kinds, picked at random, for {target} text and target effects.
## "target_age": [min, max] further limits which people can be the target, and
## "target_life": ["married", "parent"…] to people whose life has all those tags
## (see Relationship.life_tags and NpcLife.TAGS); "target_marks": ["grudge"] to people at work
## who remember all of those (see Crew.MARKS).
## "art": the icon of an object on the event card, in front of the target if there is one.
## Choice: {"label", "text"?, "effects"?}, or a roll with
##   "check": {"attr": "fitness", "dc": 55} or {"closeness": true, "dc": 60} (target's closeness),
##   or "chance": 0.3, and "success" / "fail" outcomes, each {"text"?, "effects"?}.
## An addiction's "treat": {"id": "drugs:rehab", "bonus"} is a try to quit (see Clinic.treat_now).
## "scene": the picture of a sheet of its own ("title", and "open": the button that leads there); its
## choices then also have an "icon" and a "fact", and may have a "title", "line", "note" and "ok"
## for the result.
## Events without choices apply their effects at once and log their text.
## "topic": "gambling", "drugs" or "afterdark" events never come up when that is switched off in the
## settings. Those after dark come MOST_AFTER_DARK times a year at most, only to grown-ups, and only
## about grown-ups.
## "meet": {"from": "Book club"} makes the target somebody new, about my age, whom I could love; they
## stay only if something comes of it (see Nights.stranger).
## "headline" and "aside": what the card says instead of the target's name and who they are to me.
## A choice may have its own "hint" with a "mood", and "cheats": true, which says so when I have
## somebody. "starts": the kind of fling that begins (see Flings). "arrival" events: see Arrivals.
## "opened_by": "fitness" (at most one choice, the last) is an answer only a strong attribute opens, or a
## skill ("nimble", see Perks.ANSWERS). It always works, and open_event() leaves it out while I can't
## give it (see Abilities).
## "fight": true events don't happen to somebody nobody picks a fight with (Prison Royalty), and
## "perk": "prison_royalty" ones only to somebody with that skill.
## "prison": true events fire only in prison; the rest only outside it.
## "manual": true events never roll; a system queues them (e.g. GiftSystem). "office": "race" or
## "offer" events have their own screens, and Advancement resolves their choices.

const DEFAULT_WEIGHT := 10.0
const DEFAULT_COOLDOWN := 4
const MOST_AFTER_DARK := 2
## A check at or above/below these odds is called strong or a long shot (15 points from the dc).
const STRONG_CHANCE := 0.799
const WEAK_CHANCE := 0.201
## Between those two, odds this far from even are not called 50/50.
const EVEN_MARGIN := 0.1
## File of events -> the part of the books its money belongs to.
const MONEY_PARTS := {
	"after_dark": "dates", "after_dark_cards": "dates", "love": "dates", "crime": "court",
	"prison": "court", "health": "health", "gifts": "gifts", "leisure": "hobbies",
	"pastimes": "outings", "school": "study", "school_life": "study",
}

var events: Array[Dictionary] = []
var _by_id: Dictionary = {}
var _money_parts := {}  # event id -> part of the books, where it isn't "event"


func load_dir(dir: String) -> void:
	for path in DataLoader.json_files(dir):
		var file_events: Array = DataLoader.load_dict(path).get("events", [])
		var file := path.get_file().get_basename()
		for ev: Dictionary in file_events:
			add_event(ev)
			if MONEY_PARTS.has(file):
				_money_parts[ev["id"]] = MONEY_PARTS[file]


func add_event(ev: Dictionary) -> void:
	assert(not _by_id.has(ev["id"]), "duplicate event id " + ev["id"])
	events.append(ev)
	_by_id[ev["id"]] = ev


## The part of the books an event's money belongs to (see Ledger).
func money_part(id: String) -> String:
	return _money_parts.get(id, "event")


func get_event(id: String) -> Dictionary:
	return _by_id.get(id, {})


## An event as it's asked: without the answer I can't give yet. It's the last one, so the others
## keep their places.
func open_event(state: GameState, id: String) -> Dictionary:
	var ev := get_event(id)
	var choices: Array = ev.get("choices", [])
	if choices.is_empty() or can_give(state, choices[-1]):
		return ev
	var open := ev.duplicate()
	open["choices"] = choices.slice(0, -1)
	return open


static func can_give(state: GameState, choice: Dictionary) -> bool:
	if not choice.has("opened_by"):
		return true
	var by := String(choice["opened_by"])
	return Perks.has(state, by) if Perks.ANSWERS.has(by) else Abilities.can_answer(state, by)


func eligible(state: GameState) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var ctx := ConditionContext.new(state)
	var inputs := Conditions.inputs_for(state)
	var in_prison := state.legal.in_prison()
	var has_target := {}  # [target, target_age, target_life, target_marks] -> anyone fits; many events share one
	for ev in events:
		if ev.get("manual", false):
			continue
		if is_prison_event(ev) != in_prison or not state.shows(ev) \
				or (ev.get("fight", false) and Perks.has(state, "prison_royalty")) \
				or (ev.has("perk") and not Perks.has(state, ev["perk"])):
			continue
		if ev.get("once", false) and state.seen_events.has(ev["id"]):
			continue
		if state.event_last_age.has(ev["id"]) and \
				state.player.age - int(state.event_last_age[ev["id"]]) \
						< int(ev.get("cooldown", DEFAULT_COOLDOWN)):
			continue
		if String(ev.get("topic", "")) == Love.AFTER_DARK and not _is_after_dark(state, ev):
			continue
		if ev.has("target"):
			var wanted := [ev["target"], ev.get("target_age"), ev.get("target_life"),
					ev.get("target_marks"), ev.get("topic")]
			if not has_target.has(wanted):
				has_target[wanted] = not targets(state, ev).is_empty()
			if not has_target[wanted]:
				continue
		if Conditions.evaluate(ev.get("when", ""), state, ctx, inputs):
			out.append(ev)
	return out


## Picks up to `count` distinct eligible events, weighted, and marks them seen.
## once_only limits the pick to once-in-a-lifetime events.
## Returns [{"event": Dictionary, "target": Relationship or null}].
func roll(state: GameState, count: int, once_only: bool = false) -> Array[Dictionary]:
	return roll_from(eligible(state), state, count, once_only)


## Like roll(), from a list eligible() gave, so two picks in a row check every event once.
func roll_from(eligible_events: Array[Dictionary], state: GameState, count: int,
		once_only: bool = false) -> Array[Dictionary]:
	var pool := eligible_events.duplicate()
	if once_only:
		pool = pool.filter(func(ev: Dictionary) -> bool: return ev.get("once", false))
	var picked: Array[Dictionary] = []
	while picked.size() < count and not pool.is_empty():
		var weights := pool.map(
				func(ev: Dictionary) -> float: return float(ev.get("weight", DEFAULT_WEIGHT)))
		var i := state.rng.weighted_index(weights)
		if i < 0:
			break
		var ev: Dictionary = pool[i]
		var target: Relationship = null
		if ev.has("target"):
			target = state.rng.pick(targets(state, ev))
		picked.append({"event": ev, "target": target})
		pool.remove_at(i)
		if String(ev.get("topic", "")) == Love.AFTER_DARK:
			state.love.cards += 1
			if state.love.cards >= MOST_AFTER_DARK:
				pool = pool.filter(func(other: Dictionary) -> bool:
					return String(other.get("topic", "")) != Love.AFTER_DARK)
	for p in picked:
		var id: String = p["event"]["id"]
		state.seen_events[id] = int(state.seen_events.get(id, 0)) + 1
		state.event_last_age[id] = state.player.age
	return picked


static func _is_after_dark(state: GameState, ev: Dictionary) -> bool:
	return state.love.cards < MOST_AFTER_DARK and Love.after_dark(state) \
			and (not ev.has("meet") or not Nights.meets(state).is_empty())


## People who can be this event's target.
static func targets(state: GameState, ev: Dictionary) -> Array[Relationship]:
	var kinds: Array[String] = []
	kinds.assign(ev.get("target", []))
	var out := state.living(kinds)
	if String(ev.get("topic", "")) == Love.AFTER_DARK:
		out = out.filter(func(r: Relationship) -> bool: return Love.both_adults(state, r.person))
	if ev.has("target_age"):
		var lo := int(ev["target_age"][0])
		var hi := int(ev["target_age"][1])
		out = out.filter(
				func(r: Relationship) -> bool: return r.person.age >= lo and r.person.age <= hi)
	if ev.has("target_life"):
		var wanted: Array = ev["target_life"]
		out = out.filter(func(r: Relationship) -> bool:
			var tags := r.life_tags()
			return wanted.all(func(t: Variant) -> bool: return String(t) in tags))
	if ev.has("target_marks"):
		var marks: Array = ev["target_marks"]
		out = out.filter(func(r: Relationship) -> bool:
			return marks.all(func(m: Variant) -> bool: return String(m) in r.marks))
	return out


static func is_prison_event(ev: Dictionary) -> bool:
	return bool(ev.get("prison", false))


static func has_choices(ev: Dictionary) -> bool:
	var choices: Array = ev.get("choices", [])
	return not choices.is_empty()


## For events without choices: applies effects and logs the text.
func apply_auto(state: GameState, ev: Dictionary, target: Relationship = null) -> String:
	var text := StoryText.format(state, ev.get("text", ""), target)
	if not text.is_empty():
		state.log_entry(text)
	Effects.apply_all(state, ev.get("effects", []), target)
	return text


## Applies the chosen option. Returns {"text": String, "success": bool, "rolled": bool}.
func resolve(state: GameState, ev: Dictionary, choice_index: int,
		target: Relationship = null) -> Dictionary:
	return resolve_choice(state, ev["choices"][choice_index], target)


## Resolves one choice-shaped dictionary (also used by person interactions).
static func resolve_choice(state: GameState, choice: Dictionary, target: Relationship = null,
		gain_scale := 1.0) -> Dictionary:
	if choice.has("treat"):
		return _treat(state, choice["treat"])
	var success := not is_roll(choice) or state.rng.chance(success_chance(state, choice, target))
	return apply_choice(state, choice, success, target, gain_scale)


static func is_roll(choice: Dictionary) -> bool:
	return choice.has("check") or choice.has("chance")


## What a choice does once it's clear whether it works. Returns resolve()'s result.
static func apply_choice(state: GameState, choice: Dictionary, success: bool,
		target: Relationship = null, gain_scale := 1.0) -> Dictionary:
	var rolled := is_roll(choice)
	var outcome: Dictionary = choice.get("success" if success else "fail", {}) if rolled else choice
	var text := StoryText.format(state, outcome.get("text", ""), target)
	if not text.is_empty():
		state.log_entry(text)
	var promised := Love.promised(state)
	Effects.apply_all(state, outcome.get("effects", []), target, gain_scale)
	if choice.get("cheats", false) and success and promised != null and target != null \
			and promised != target and target.kind != "affair":
		Love.hide_it(state, target.person.first_name)
	return {"text": text, "success": success, "rolled": rolled}


static func _treat(state: GameState, treat: Dictionary) -> Dictionary:
	var id := String(treat["id"])
	var text := Clinic.treat_now(state, id, float(treat.get("bonus", 0.0)))
	state.log_entry(text)
	return {"text": text, "success": not state.health.has(id.get_slice(":", 0)), "rolled": true}


## What a choice rolls or costs, for the line under it: {"text", "mood"}, or {} when there is
## nothing to say. mood: "good", "risky" or "bad" odds, "plain" otherwise. A roll also has
## "short", for half a row: "Charisma · likely".
static func choice_hint(state: GameState, choice: Dictionary,
		target: Relationship = null) -> Dictionary:
	var parts := PackedStringArray()
	var short := PackedStringArray()
	var mood := "plain"
	if choice.has("opened_by"):
		mood = "good"
		var by := String(choice["opened_by"])
		parts.append(TextFormat.line(Perks.ANSWERS[by]) if Perks.ANSWERS.has(by)
				else "%s %d" % [Attributes.display_name(by), state.player.get_attr(by)])
		parts.append(TextFormat.line("always works"))
	elif choice.has("check"):
		var check: Dictionary = choice["check"]
		var what := String(check.get("attr", "closeness")).capitalize()
		parts.append(TextFormat.line("%s check") % TextFormat.line(what))
		var chance := success_chance(state, choice, target)
		if chance >= STRONG_CHANCE:
			mood = "good"
			parts.append(TextFormat.line("you're strong here"))
		elif chance <= WEAK_CHANCE:
			mood = "bad"
			parts.append(TextFormat.line("a long shot"))
		else:
			mood = "risky"
			parts.append(TextFormat.line("could go either way"))
		if Abilities.has(state, "perception"):
			parts[-1] = real_odds(chance)
		short = [TextFormat.line(what), _odds(state, chance)]
	elif choice.has("chance"):
		mood = "risky"
		parts.append(TextFormat.line("Chance"))
		if Abilities.has(state, "perception"):
			parts.append(real_odds(float(choice["chance"])))
		short = [TextFormat.line("Chance"), _odds(state, float(choice["chance"]))]
	var cost := _cost(choice, state.player.age)
	if cost > 0 and not (String(choice.get("label", "")) + String(choice.get("hint", ""))).contains("$"):
		parts.append(TextFormat.line("Costs %s")
				% TextFormat.money(Countries.scale_money(state, cost)))
		if not short.is_empty():
			short.append(parts[-1])
	var own := choice.has("hint")
	if own:
		parts.append(StoryText.format(state, choice["hint"], target))
		if mood == "plain":
			mood = String(choice.get("mood", "plain"))
	if choice.get("cheats", false) and Love.promised(state) not in [null, target]:
		parts = [TextFormat.line("This is cheating")] if parts.is_empty() or own \
				else [parts[0], TextFormat.line("This is cheating")]
		mood = "bad"
		own = true
	if parts.is_empty():
		return {}
	own = own or choice.has("opened_by")
	var hint := {"text": " · ".join(parts), "mood": mood}
	if own:
		hint["own"] = true
	if not short.is_empty():
		hint["short"] = " · ".join(short)
	return hint


## Every short line a roll on this can have as its odds change: "Closeness · likely"...
static func odds_lines(what: String) -> Array[String]:
	var lines: Array[String] = []
	for chance: float in [0.0, (WEAK_CHANCE + 0.5 - EVEN_MARGIN) / 2.0, 0.5,
			(STRONG_CHANCE + 0.5 + EVEN_MARGIN) / 2.0, 1.0]:
		lines.append("%s · %s" % [TextFormat.line(what), _odds_word(chance)])
	return lines


## "62%", for somebody who reads the room.
static func real_odds(chance: float) -> String:
	return "%d%%" % roundi(chance * 100.0)


static func _odds(state: GameState, chance: float) -> String:
	return real_odds(chance) if Abilities.has(state, "perception") else _odds_word(chance)


static func _odds_word(chance: float) -> String:
	if chance >= STRONG_CHANCE:
		return TextFormat.line("likely")
	if chance <= WEAK_CHANCE:
		return TextFormat.line("long shot")
	if chance > 0.5 + EVEN_MARGIN:
		return TextFormat.line("probably")
	return TextFormat.line("unlikely") if chance < 0.5 - EVEN_MARGIN else TextFormat.line("50/50")


static func success_chance(state: GameState, choice: Dictionary,
		target: Relationship = null) -> float:
	if choice.has("check"):
		var check: Dictionary = choice["check"]
		var value := 0
		if check.has("attr"):
			value = state.player.get_attr(check["attr"])
		elif check.get("closeness", false) and target != null:
			value = target.closeness
		return Attributes.check_chance(value, int(check["dc"]))
	return float(choice.get("chance", 1.0))


# Money that is lost however the choice turns out (a range counts as unknown).
static func _cost(choice: Dictionary, age: int) -> int:
	if not (choice.has("check") or choice.has("chance")):
		return _money_lost(choice, age)
	var won: Dictionary = choice.get("success", {})
	var lost: Dictionary = choice.get("fail", {})
	return mini(_money_lost(won, age), _money_lost(lost, age))


static func _money_lost(outcome: Dictionary, age: int) -> int:
	var lost := 0
	var effects: Array = outcome.get("effects", [])
	for effect: Dictionary in effects:
		if not effect.has("money"):
			continue
		var money: Variant = Effects.money_for_age(age, effect)
		if typeof(money) in [TYPE_INT, TYPE_FLOAT]:
			lost -= int(money)
	return maxi(lost, 0)
