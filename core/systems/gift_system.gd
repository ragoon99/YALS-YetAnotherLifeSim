class_name GiftSystem
extends LifeSystem
## Yearly: inheritances from relatives who died, then birthday gifts (see Gifts).
## A standout gift (generous or a snub) sometimes queues a reaction event
## (events with "manual": true in data/events/gifts.json).

const GENEROUS_REACTION_CHANCE := 0.4
const SNUB_REACTION_CHANCE := 0.6
const GENEROUS_EVENT := "gift_reaction_generous"
const SNUB_EVENT := "gift_reaction_snub"
## The answers to GENEROUS_EVENT that get rid of the gift: sold, and regifted.
const GONE_CHOICES: Array[int] = [2, 3]


func on_year(state: GameState) -> void:
	var gifts := state.gift_data
	if gifts == null:
		return
	gifts.settle_estates(state)
	var received := gifts.birthday(state)
	_maybe_react(state, received)


func money_part() -> String:
	return "gifts"


## A reaction event was answered.
static func on_answer(state: GameState, event_id: String, choice: int, from: Relationship,
		text: String) -> void:
	if event_id == GENEROUS_EVENT and choice in GONE_CHOICES and from != null:
		GiftBox.settle(state, from.person.id, text)


func _maybe_react(state: GameState, received: Array[Dictionary]) -> void:
	for g in received:
		var r: Relationship = g["relation"]
		if r.last_gift.is_empty():
			continue
		var tier := int(g["tier"])
		if tier == Gifts.Tier.GENEROUS and state.rng.chance(GENEROUS_REACTION_CHANCE):
			_queue(state, GENEROUS_EVENT, r)
			return
		if tier < 0 and state.rng.chance(SNUB_REACTION_CHANCE):
			_queue(state, SNUB_EVENT, r)
			GiftBox.settle(state, r.person.id, TextFormat.line("This one we have to talk about."))
			return


func _queue(state: GameState, event_id: String, r: Relationship) -> void:
	state.pending_events.append({"id": event_id, "target": r.person.id})
