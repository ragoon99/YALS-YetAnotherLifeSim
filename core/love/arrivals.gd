class_name Arrivals
extends RefCounted
## A baby on the way after a night with somebody I'm not with. Events with an "arrival" are resolved
## here, by the choice's "how": every way is a fine one, and none of them costs or earns happiness for
## the choice itself. The other parent is the event's target.

const DOCTOR := "love_doctor"
const FAMILY_HELPS := 50
const STAYS := 0.35
const HELPS := 0.75  # stays or helps
## When it isn't me who is expecting: they go on with it, or not.
const THEY_GO_ON := 0.7


## {"text", "success", "rolled"}, like EventEngine.resolve.
static func resolve(state: GameState, people: People, ev: Dictionary, choice_index: int,
		target: Relationship) -> Dictionary:
	var choice: Dictionary = ev["choices"][choice_index]
	state.love.expecting = 0
	var text := StoryText.format(state, choice.get("text", ""), target)
	match String(choice["how"]):
		"doctor":
			state.love.expecting = target.person.id
			state.pending_events.push_front({"id": DOCTOR, "target": target.person.id})
		"tell":
			text = _told(state, people, target)
		"alone":
			text += " " + _born(state, people, target.person)
			text += _family_helps(state)
		"adoption", "not_now":
			pass
		"stand_by":  # they are expecting, and I'm there
			text = _their_choice(state, people, target, true)
		"step_back":
			text = _their_choice(state, people, target, false)
	state.log_entry(text)
	return {"text": text, "success": true, "rolled": false}


static func _told(state: GameState, people: People, target: Relationship) -> String:
	if target.kind in Relationship.ROMANTIC:  # something came of that night already
		return "%s %s" % [StoryText.format(state, "{target} sat down, stood up and sat down again. " +
				"'Well', {they} said, 'I'd better learn to cook.'", target), _born(state, people, target.person)]
	var roll := state.rng.randf()
	if roll < STAYS:
		var text := StoryText.format(state, "{target} sat down, stood up and sat down again. " +
				"'Well', {they} said, 'I'd better learn to cook.' {They} stayed.", target)
		Love.pair(state, target)
		return "%s %s" % [text, _born(state, people, target.person)]
	if roll < HELPS:
		_part_of_it(target)
		return "%s %s" % [StoryText.format(state, "We aren't a couple, but {target} is in. " +
				"{They} has already bought tiny shoes.", target), _born(state, people, target.person)]
	return "%s %s%s" % [StoryText.format(state, "{target} said {they} needed some air. " +
			"That was a while ago. I bought the tiny shoes myself.", target),
			_born(state, people, target.person), _family_helps(state)]


static func _their_choice(state: GameState, people: People, target: Relationship,
		there: bool) -> String:
	if not state.rng.chance(THEY_GO_ON):
		return StoryText.format(state, "{target} thought about it for a week and decided not to go on. " +
				"It was {their} decision. I brought soup.", target) if there \
				else StoryText.format(state, "{target} wrote that it's settled, and that {they}'s all right.", target)
	if not there:
		if target.is_lover():
			target.kind = "ex"
		return StoryText.format(state, "{target} is raising a child with my chin. I send money, and a card at " +
				"New Year.", target)
	var together := target.kind in Relationship.ROMANTIC
	_part_of_it(target)
	return "%s %s" % [StoryText.format(state, "We have a list of names on the fridge." if together
			else "We aren't a couple. We're something, though: we have a list of names on the fridge.",
			target), _born(state, people, target.person)]


static func _part_of_it(target: Relationship) -> void:
	target.coparent = true
	if not target.is_lover():
		target.kind = "friend"
	target.closeness = maxi(target.closeness, 45)


static func _born(state: GameState, people: People, other: LifeCharacter) -> String:
	var child := Family.add_child(state, people, other)
	state.player.add_stat("happiness", 8)
	return TextFormat.line("%s was born on a Tuesday, loud and perfect.") % child.first_name


static func _family_helps(state: GameState) -> String:
	for r in state.living(["mother", "father", "sibling"]):
		if r.closeness >= FAMILY_HELPS and r.person.age >= Love.ADULT:
			r.add_closeness(4)
			state.player.add_stat("happiness", 3)
			return " " + TextFormat.line("%s slept on my sofa for a month and never once said 'I told you so'.") \
					% r.call_name()
	return ""
