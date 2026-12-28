class_name SecondChance
extends RefCounted
## The Second Chances skill: once in a life, when an answer on a card goes wrong, I'm asked before it
## costs me anything. The event waits again, with "retry": the index of my answer.

const TRY_AGAIN := 0
const KEY := "retry"


## Whether an answer that just failed is asked about.
static func offers(state: GameState, choice: Dictionary) -> bool:
	return EventEngine.is_roll(choice) and Perks.is_ready(state, "second_chances")


## The card: what went wrong, "Try again" and "Leave it there" with what it would cost.
static func view(state: GameState, ev: Dictionary, pending: Dictionary,
		target: Relationship) -> Dictionary:
	var choice: Dictionary = ev["choices"][int(pending[KEY])]
	var fail: Dictionary = choice.get("fail", {})
	var out := {"id": ev["id"], "card": {"art": ev.get("art", ""), "relation": TextFormat.line("Second Chances")},
			KEY: true}
	out["text"] = "%s %s" % [StoryText.format(state, fail.get("text", ""), target),
			TextFormat.line("It hasn't cost me anything yet.")]
	var leave := cost_text(state, fail.get("effects", []), target)
	out["choices"] = [
		{"label": TextFormat.line("Try again"), "hint": Perks.once_hint("second_chances")},
		{"label": TextFormat.line("Leave it there"),
				"hint": {} if leave.is_empty() else {"text": leave, "mood": "bad"}},
	]
	return out


## Trying again rolls once more, and that counts; leaving it there is the answer gone wrong.
static func resolve(state: GameState, choice: Dictionary, option: int,
		target: Relationship) -> Dictionary:
	if option != TRY_AGAIN:
		return EventEngine.apply_choice(state, choice, false, target)
	Perks.use(state, "second_chances")
	return EventEngine.resolve_choice(state, choice, target)


## "Health −4 · Happiness −5", "" when it costs nothing I'd see.
static func cost_text(state: GameState, effects: Array, target: Relationship) -> String:
	var parts := PackedStringArray()
	for effect: Dictionary in effects:
		if effect.has("die"):
			return TextFormat.line("I won't survive that")
		if effect.has("stat") and int(effect.get("add", 0)) < 0:
			parts.append("%s −%d" % [TextFormat.line(String(effect["stat"]).capitalize()),
					-int(effect["add"])])
		elif effect.has("closeness") and target != null and int(effect["closeness"]) < 0:
			parts.append("%s −%d" % [target.person.first_name, -int(effect["closeness"])])
		elif effect.has("money"):
			var amount: Variant = Effects.money_for_age(state.player.age, effect)
			if amount is not Array and int(amount) < 0:
				parts.append("−%s" % TextFormat.money(-int(amount)))
	return " · ".join(parts)
