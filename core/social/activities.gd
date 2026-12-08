class_name Activities
extends RefCounted
## Things the player can go do: meet people, date, adopt.
## Each activity has options; do_option() returns the result text.

const DATE_CHECK_DC := 35


## [{"id", "label"}] activities available right now.
static func available(state: GameState) -> Array[Dictionary]:
	var age := state.player.age
	var out: Array[Dictionary] = []
	if age >= 5:
		out.append({"id": "meet", "label": TextFormat.line("Meet new people")})
	if age >= 16:
		var committed := not state.living(["partner", "spouse"]).is_empty()
		out.append({"id": "date", "label": TextFormat.line("Go on a secret date" if committed else "Go on a date")})
	if age >= 21:
		out.append({"id": "adopt", "label": TextFormat.line("Adopt a child (%s)") % TextFormat.money(Family.ADOPTION_COST)})
	return out


## [{"id", "label"}] options for one activity.
static func options(state: GameState, activity_id: String) -> Array[Dictionary]:
	match activity_id:
		"meet":
			return [{"id": "meet", "label": TextFormat.line("Strike up a conversation")}]
		"date":
			return [
				{"id": "date_male", "label": TextFormat.line("Date a man")},
				{"id": "date_female", "label": TextFormat.line("Date a woman")},
			]
		"adopt":
			if Family.can_adopt(state):
				return [{"id": "adopt", "label": TextFormat.line("Start the adoption")}]
	return []


## Short description shown above the options.
static func prompt(state: GameState, activity_id: String) -> String:
	match activity_id:
		"meet":
			return TextFormat.line("Somewhere out there is a person who will laugh at my jokes.")
		"date":
			if not state.living(["partner", "spouse"]).is_empty():
				return TextFormat.line("I'm already in a relationship. This would be an affair.")
			return TextFormat.line("Time to put myself out there.")
		"adopt":
			if not Family.can_adopt(state):
				return TextFormat.line("Adoption costs %s. I can't afford it yet.") % TextFormat.money(Family.ADOPTION_COST)
			return TextFormat.line("There are kids out there who need a home.")
	return ""


static func do_option(state: GameState, people: People, option_id: String) -> String:
	match option_id:
		"meet":
			return _meet(state, people)
		"date_male":
			return _date(state, people, "male")
		"date_female":
			return _date(state, people, "female")
		"adopt":
			return Family.adopt(state, people)
	push_error("Activities: unknown option " + option_id)
	return ""


static func _meet(state: GameState, people: People) -> String:
	var p := state.player
	if not state.rng.chance(Attributes.check_chance(p.get_attr("charisma"), 25)):
		p.add_stat("happiness", -2)
		return TextFormat.line("I tried to make a friend. They pretended to get a phone call.")
	var spread := 2 if p.age < 18 else 8
	var age := maxi(5, p.age + state.rng.randi_range(-spread, spread))
	var friend := people.make(state, people.random_gender(state.rng), age)
	var closeness := state.rng.randi_range(30, 45) + Bonuses.whole(state.bonuses, "first_impression")
	state.add_relation(Relationship.create(friend, "friend", closeness, p.age))
	Attributes.add_xp(p, "charisma", Bonuses.xp_multiplier(state.bonuses))
	return TextFormat.line("I met %s, who is %d. We're friends now, apparently.") % [friend.first_name, friend.age]


## Success uses the average of Charisma and Looks. Dating while committed creates an affair.
static func _date(state: GameState, people: People, gender: String) -> String:
	var p := state.player
	var appeal := (p.get_attr("charisma") + p.get_stat("looks")) / 2
	if not state.rng.chance(Attributes.check_chance(appeal, DATE_CHECK_DC)):
		p.add_stat("happiness", -4)
		return TextFormat.line("My date left during the appetizers. Rude, but efficient.")
	var age := maxi(16, p.age + state.rng.randi_range(-4, 4))
	var date := people.make(state, gender, age)
	var committed := not state.living(["partner", "spouse"]).is_empty()
	var kind := "affair" if committed else "partner"
	var closeness := state.rng.randi_range(40, 55) + Bonuses.whole(state.bonuses, "first_impression")
	state.add_relation(Relationship.create(date, kind, closeness, p.age))
	p.add_stat("happiness", 6)
	if committed:
		return TextFormat.line("I started seeing %s behind my partner's back. What could go wrong?") % date.first_name
	return TextFormat.line("I went out with %s and it clicked. We're officially together!") % date.first_name
