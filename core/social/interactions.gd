class_name Interactions
extends RefCounted
## Things the player can do with one person, loaded from data/interactions.json.
## An interaction is shaped like an event choice (text/effects, or check/chance with
## success/fail), plus filters: "kinds", "min_age" (player), "target_min_age", "requires_money",
## "singles_only" (neither of us is taken), "same_age" (two grown-ups, or two teenagers at most
## TEEN_YEARS apart) and "once_a_year" (with anyone). "memory" (also on
## success/fail) is what they remember instead of the label. "them" (also on success/fail) is what
## it does to their own stats, {"happiness": 2} (see Kindness; gifts have their own numbers).
## "inside" says it can be done from prison: true, or what is different there (its own label, text,
## success, fail...). Whatever has none waits until I'm out, and so do the people at school.
## People at work (Crew.KINDS) only take interactions made for them, one a year each.
## Repeating interactions with the same person in one year has diminishing returns:
## closeness changes, and what I gain in stats, XP and grades, are scaled by
## DIMINISHING_FACTOR ^ (interactions so far this year).
## Asking for money works once a year with each person, and always costs its full closeness.
## With somebody I love, a date is what spending time together is (see Love), except in prison. We
## can only try for a baby once we live together.

const DIMINISHING_FACTOR := 0.5
const ASK_MONEY := "ask_money"
const SPEND_TIME := "spend_time"
const INSIDE := "inside"
const TEEN_YEARS := 2

var interactions: Array[Dictionary] = []
var _by_id: Dictionary = {}


func load_file(path: String) -> void:
	var defs: Array = DataLoader.load_dict(path).get("interactions", [])
	for i: Dictionary in defs:
		interactions.append(i)
		_by_id[i["id"]] = i


## [{"id", "label", "hint"}] for this person right now (hint: see EventEngine.choice_hint).
## with_used: also what was used up this year, marked "used", for showing it greyed out.
## A hint's "room_for" is what else it can say: the button is laid out for all of it, so it
## keeps its place.
func available(state: GameState, r: Relationship, with_used := false) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if not r.is_alive():
		return out
	for def in interactions:
		var i := here(state, def)
		if is_allowed(state, r, i):
			var hint := _hint(state, i, r)
			if i["id"] == ASK_MONEY:
				hint["room_for"] = EventEngine.odds_lines("Closeness")
			out.append({
				"id": i["id"],
				"label": StoryText.format(state, i["label"]),
				"hint": hint,
			})
		elif with_used and i["id"] == ASK_MONEY and asked_money(state, r):
			out.append({
				"id": i["id"],
				"label": StoryText.format(state, i["label"]),
				"hint": {
					"text": TextFormat.line("Asked this year"),
					"mood": "plain",
					"room_for": EventEngine.odds_lines("Closeness"),
				},
				"used": true,
			})
	return out


## An interaction as it is where I am now: from prison, a chat is a phone call.
static func here(state: GameState, i: Dictionary) -> Dictionary:
	if not state.legal.in_prison() or typeof(i.get(INSIDE)) != TYPE_DICTIONARY:
		return i
	var out := i.duplicate()
	out.merge(i[INSIDE] as Dictionary, true)
	return out


static func is_allowed(state: GameState, r: Relationship, i: Dictionary) -> bool:
	if state.legal.in_prison() and (not i.has(INSIDE) or r.kind in School.SCHOOL_KINDS):
		return false
	if i.has("kinds") and r.kind not in i["kinds"]:
		return false
	if r.kind in Crew.KINDS:
		# An offer from elsewhere opens the raise talk whatever else we did this year.
		var now := String(i.get("special", "")) == "raise" and state.job != null \
				and state.job.leverage
		var insists := String(i.get("special", "")) in ["raise", "promotion"] and Perks.can_insist(state)
		if not i.has("kinds") or (r.interactions_this_year > 0 and not now and not insists):
			return false
	match String(i.get("special", "")):
		"raise":
			if not Advancement.can_ask_raise(state):
				return false
		"promotion":
			if not Advancement.can_ask_promotion(state):
				return false
	if i.get("singles_only", false) and not (r.partner_name.is_empty()
			and state.living(Relationship.ROMANTIC).is_empty()):
		return false
	if i.get("same_age", false) and not _is_my_age(state.player.age, r.person.age):
		return false
	if i.get("once_a_year", false) and _done_this_year(state, i["id"]):
		return false
	if i["id"] == ASK_MONEY and asked_money(state, r):
		return false
	if i["id"] == SPEND_TIME and r.is_romantic() and state.love_data != null \
			and not state.legal.in_prison():
		return false
	if String(i.get("special", "")) == "try_for_baby" and not (Love.live_together(r)
			and Family.baby_chance(state, r) > 0.0):
		return false
	if state.player.age < int(i.get("min_age", 0)):
		return false
	if r.person.age < int(i.get("target_min_age", 0)):
		return false
	return not i.has("requires_money") \
			or state.player.money >= Countries.scale_money(state, int(i["requires_money"]))


static func _is_my_age(mine: int, theirs: int) -> bool:
	if mine < Attributes.ADULT_AGE and theirs < Attributes.ADULT_AGE:
		return absi(mine - theirs) <= TEEN_YEARS
	return mine >= Attributes.ADULT_AGE and theirs >= Attributes.ADULT_AGE


## Whether this person was already asked for money this year.
static func asked_money(state: GameState, r: Relationship) -> bool:
	return r.money_asked_age == state.player.age


static func closeness_scale(r: Relationship) -> float:
	return pow(DIMINISHING_FACTOR, r.interactions_this_year)


## Returns {"text", "success", "rolled"} like EventEngine.resolve, and "used_up" when it was
## something good that doesn't make them any happier this year.
func perform(state: GameState, people: People, r: Relationship,
		interaction_id: String) -> Dictionary:
	var i := here(state, _by_id.get(interaction_id, {}))
	assert(not i.is_empty() and is_allowed(state, r, i),
			"interaction not allowed: " + interaction_id)
	var before := r.closeness
	var is_gift := String(i.get("special", "")) == "gift"
	var used_up := is_gift and Kindness.is_used_up(r, Kindness.GIFT,
			{Kindness.HAPPINESS: Kindness.GIFT_HAPPINESS})
	var result: Dictionary
	if i.get("special", "") == "try_for_baby":
		var text := Family.try_for_baby(state, people, r)
		state.log_entry(text)
		result = {"text": text, "success": true, "rolled": false}
	elif is_gift and state.gift_data != null and state.gift_data.is_ready():
		var text := state.gift_data.give(state, r, int(i.get("tier", 1)), closeness_scale(r))
		result = {"text": text, "success": true, "rolled": false}
	elif is_gift:
		# No gift catalog (tests without data): pay and gain the tier's base closeness.
		var tier := int(i.get("tier", 1))
		state.player.money -= Gifts.cost(state, tier)
		r.add_closeness(roundi(Gifts.GIVE_CLOSENESS[tier] * closeness_scale(r)))
		Kindness.apply(r, Kindness.GIFT, {Kindness.HAPPINESS: Kindness.GIFT_HAPPINESS})
		r.player_gift_age = state.player.age
		var text := StoryText.format(state, "I gave {target} a gift.", r)
		state.log_entry(text)
		result = {"text": text, "success": true, "rolled": false}
	elif i.get("special", "") in ["raise", "promotion", "improve"]:
		result = _ask_boss(state, r, i)
		state.log_entry(result["text"])
	elif interaction_id == ASK_MONEY:
		result = EventEngine.resolve_choice(state, i, r)
		r.money_asked_age = state.player.age
	else:
		result = EventEngine.resolve_choice(state, i, r, closeness_scale(r))
	var outcome := i
	if result["rolled"]:
		outcome = i.get("success" if result["success"] else "fail", i)
	var them: Dictionary = outcome.get("them", i.get("them", {}))
	if not them.is_empty():
		used_up = not Kindness.apply(r, interaction_id, them)
	result["used_up"] = used_up
	var memory := String(result.get("memory", outcome.get("memory", i.get("memory", i["label"]))))
	state.remember_interaction(r, interaction_id, memory, r.closeness - before,
			String(result["text"]))
	r.interactions_this_year += 1
	return result


## An interaction's definition by id, or {}.
func get_def(id: String) -> Dictionary:
	for i in interactions:
		if i["id"] == id:
			return i
	return {}

static func _ask_boss(state: GameState, r: Relationship, i: Dictionary) -> Dictionary:
	match String(i["special"]):
		"raise":
			return Advancement.ask_raise(state, r, float(i["share"]))
		"promotion":
			return Advancement.ask_promotion(state, r)
	return Advancement.ask_improve(state, r)


# An interaction can say what it does in its own words ("note" and its "mood").
static func _hint(state: GameState, i: Dictionary, r: Relationship) -> Dictionary:
	var own := Advancement.hint(state, String(i.get("special", "")))
	if not own.is_empty():
		return own
	if i.has("note"):
		return {"text": StoryText.format(state, i["note"], r), "mood": i.get("mood", "plain")}
	return EventEngine.choice_hint(state, i, r)


static func _done_this_year(state: GameState, id: String) -> bool:
	return state.relations.any(func(r: Relationship) -> bool:
		return r.history.any(func(h: Dictionary) -> bool:
			return h["id"] == id and int(h["age"]) == state.player.age))
