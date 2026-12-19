class_name Interactions
extends RefCounted
## Things the player can do with one person, loaded from data/interactions.json.
## An interaction is shaped like an event choice (text/effects, or check/chance with
## success/fail), plus filters: "kinds", "min_age" (player), "target_min_age", "requires_money".
## Repeating interactions with the same person in one year has diminishing returns:
## closeness changes are scaled by DIMINISHING_FACTOR ^ (interactions so far this year).

const DIMINISHING_FACTOR := 0.5

var interactions: Array[Dictionary] = []
var _by_id: Dictionary = {}


func load_file(path: String) -> void:
	var defs: Array = DataLoader.load_dict(path).get("interactions", [])
	for i: Dictionary in defs:
		interactions.append(i)
		_by_id[i["id"]] = i


## [{"id", "label", "hint"}] for this person right now (hint: see EventEngine.choice_hint).
func available(state: GameState, r: Relationship) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if not r.is_alive():
		return out
	for i in interactions:
		if is_allowed(state, r, i):
			out.append({
				"id": i["id"],
				"label": TextFormat.format(state, i["label"]),
				"hint": EventEngine.choice_hint(state, i, r),
			})
	return out


static func is_allowed(state: GameState, r: Relationship, i: Dictionary) -> bool:
	if i.has("kinds") and r.kind not in i["kinds"]:
		return false
	if state.player.age < int(i.get("min_age", 0)):
		return false
	if r.person.age < int(i.get("target_min_age", 0)):
		return false
	return not i.has("requires_money") \
			or state.player.money >= Countries.scale_money(state, int(i["requires_money"]))


static func closeness_scale(r: Relationship) -> float:
	return pow(DIMINISHING_FACTOR, r.interactions_this_year)


## Returns {"text", "success", "rolled"} like EventEngine.resolve.
func perform(state: GameState, people: People, r: Relationship,
		interaction_id: String) -> Dictionary:
	var i: Dictionary = _by_id.get(interaction_id, {})
	assert(not i.is_empty() and is_allowed(state, r, i),
			"interaction not allowed: " + interaction_id)
	var before := r.closeness
	var result: Dictionary
	if i.get("special", "") == "try_for_baby":
		var text := Family.try_for_baby(state, people, r)
		state.log_entry(text)
		result = {"text": text, "success": true, "rolled": false}
	elif i.get("special", "") == "gift" and state.gift_data != null and state.gift_data.is_ready():
		var text := state.gift_data.give(state, r, int(i.get("tier", 1)), closeness_scale(r))
		result = {"text": text, "success": true, "rolled": false}
	elif i.get("special", "") == "gift":
		# No gift catalog (tests without data): pay and gain the tier's base closeness.
		var tier := int(i.get("tier", 1))
		state.player.money -= Gifts.cost(state, tier)
		r.add_closeness(roundi(Gifts.GIVE_CLOSENESS[tier] * closeness_scale(r)))
		r.player_gift_age = state.player.age
		var text := TextFormat.format(state, "I gave {target} a gift.", r)
		state.log_entry(text)
		result = {"text": text, "success": true, "rolled": false}
	else:
		result = EventEngine.resolve_choice(state, i, r, closeness_scale(r))
	state.remember_interaction(r, interaction_id, i["label"], r.closeness - before)
	r.interactions_this_year += 1
	return result
