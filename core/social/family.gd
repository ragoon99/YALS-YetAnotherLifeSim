class_name Family
extends RefCounted
## Marriage, divorce, babies and adoption.

const ADOPTION_COST := 8000
const MIN_PARENT_AGE := 18
const FERTILE_MAX_AGE := 44


## Ends a marriage: the spouse becomes an ex and takes half of the player's (positive) money.
static func divorce(state: GameState, spouse: Relationship) -> void:
	spouse.kind = "ex"
	state.player.flags["divorced"] = true
	spouse.add_closeness(-30)
	if state.player.money > 0:
		var half := state.player.money / 2
		state.player.money -= half
		Ledger.note(state, "divorce", -half)
		Ledger.move(state, "divorce", -half, spouse.person.first_name)
	state.player.add_stat("happiness", -10)


## Chance of a pregnancy this try. 0 when neither partner can carry a child.
static func baby_chance(state: GameState, partner: Relationship) -> float:
	var p := state.player
	var ages: Array[int] = []
	for c: LifeCharacter in [p, partner.person]:
		if c.gender == "female":
			ages.append(c.age)
	if ages.is_empty() or p.age < MIN_PARENT_AGE:
		return 0.0
	var age: int = ages.min()
	if age > FERTILE_MAX_AGE:
		return 0.0
	# 50% up to 30, falling linearly to 5% at FERTILE_MAX_AGE.
	return lerpf(0.5, 0.05, clampf((age - 30) / float(FERTILE_MAX_AGE - 30), 0.0, 1.0))


## Returns the result text; adds the child on success.
static func try_for_baby(state: GameState, people: People, partner: Relationship) -> String:
	var chance := baby_chance(state, partner)
	if chance <= 0.0:
		return TextFormat.line("Biology said no. Adoption is an option under Activities.")
	if not state.rng.chance(chance):
		partner.add_closeness(3)
		return TextFormat.line("We tried for a baby. No luck this time, but nobody's complaining.")
	return have_baby(state, people, partner)


## The two of us have a child. Returns the news.
static func have_baby(state: GameState, people: People, partner: Relationship) -> String:
	var child := add_child(state, people, partner.person)
	partner.add_closeness(8)
	state.player.add_stat("happiness", 12)
	var word := TextFormat.line("daughter" if child.gender == "female" else "son")
	return TextFormat.line("%s and I welcomed a %s named %s!") \
			% [partner.person.first_name, word, child.first_name]


## The first names in use among my children ("child"), or among us siblings ("sibling").
static func names_of(state: GameState, kind: String) -> Array[String]:
	var out: Array[String] = []
	if kind == "sibling":
		out.append(state.player.first_name)
	for r in state.relations:
		if r.kind == kind:
			out.append(r.person.first_name)
	return out


## A child of mine and somebody else's, with looks and talents of both.
static func add_child(state: GameState, people: People, other: LifeCharacter) -> LifeCharacter:
	var genes := Attributes.inherit(state.rng, state.player.potentials, other.potentials)
	var child := people.make(state, people.random_gender(state.rng), 0, state.player.last_name, genes,
			names_of(state, "child"))
	FamilyLooks.inherit(child, Looks.of(state.player), Looks.of(other))
	state.add_relation(Relationship.create(child, "child", state.rng.randi_range(75, 90),
			state.player.age))
	return child


static func can_adopt(state: GameState) -> bool:
	return state.player.age >= 21 and state.player.money >= ADOPTION_COST


static func adopt(state: GameState, people: People) -> String:
	state.player.money -= ADOPTION_COST
	var child := people.make(state, people.random_gender(state.rng), state.rng.randi_range(0, 6), "",
			{}, names_of(state, "child"))
	child.last_name = state.player.last_name
	state.add_relation(Relationship.create(child, "child", state.rng.randi_range(60, 80),
			state.player.age))
	state.player.add_stat("happiness", 10)
	return TextFormat.line("I adopted %s, age %d. " +
			"The paperwork was longer than the pregnancy would have been.") % [
			child.first_name, child.age]
