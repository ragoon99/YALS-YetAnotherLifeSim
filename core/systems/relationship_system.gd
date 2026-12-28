class_name RelationshipSystem
extends LifeSystem
## Yearly changes to everyone the player knows: aging and death, fading closeness,
## new siblings, breakups and discovered affairs.

## Closeness lost per year without interaction.
const DECAY := {
	"mother": 1, "father": 1, "grandmother": 1, "grandfather": 1, "sibling": 2, "child": 1,
	"friend": 3, "partner": 3, "spouse": 2, "affair": 4, "ex": 0,
	"classmate": 2, "teacher": 1, "rival": 0, "grandchild": 1,
	"casual": 4, "fling": 0, "stranger": 0,
	"boss": 0, "coworker": 0,  # we see each other every day
}
const SIBLING_BIRTH_CHANCE := 0.12
const MAX_SIBLINGS := 4
const BREAKUP_CLOSENESS := 15
## The same for somebody unhappy (see Kindness).
const UNHAPPY_BREAKUP_CLOSENESS := 35
const BREAKUP := 0.4
const AFFAIR_DISCOVERY_CHANCE := 0.2

var people: People


func _init(people_factory: People) -> void:
	people = people_factory


func on_year(state: GameState) -> void:
	for r in state.living():
		r.interactions_this_year = 0
		Kindness.on_year(r)
		_age_person(state, r)
		if r.is_alive() and not (r.is_family() and Perks.has(state, "keeps_in_touch")):
			var decay := int(DECAY.get(r.kind, 2)) * (1.0 - Bonuses.number(state.bonuses, "decay"))
			r.add_closeness(-Kindness.decay(r, roundi(decay)))
	_drop_faded_friends(state)
	_maybe_partner_leaves(state)
	_maybe_affair_discovered(state)
	_maybe_new_sibling(state)


func _age_person(state: GameState, r: Relationship) -> void:
	var c := r.person
	c.age += 1
	AgingSystem.age_body(c, state.rng)
	if not AgingSystem.rolls_death(c, state.rng):
		return
	c.alive = false
	var cause := AgingSystem.death_cause(c)
	c.flags["death_cause"] = cause
	var text := TextFormat.line("My %s %s died of %s at %d.") % [
			r.title().to_lower(), c.first_name, cause, c.age,
	]
	var chips: Array[Dictionary] = []
	var before := state.player.get_stat("happiness")
	if r.is_family() or r.is_romantic():
		chips = BigMoments.feel(state, -maxi(roundi(r.closeness / 6.0)
				- GiftBox.comfort(state, c.id), 0))
	if not BigMoments.matters(r):
		state.log_with({"person": c.id}, text)
		return
	BigMoments.tell(state, BigMoments.DIED, text, {"person": c.id, "was": r.kind,
			"name": c.first_name, "chips": chips,
			"loss": before - state.player.get_stat("happiness"),
			"sub": "%s, %d – %d" % [r.title(), state.year - c.age, state.year]})


func _drop_faded_friends(state: GameState) -> void:
	for r in state.living(["friend"]):
		if r.closeness <= 0:
			state.relations.erase(r)
			state.log_with({"person": r.person.id}, TextFormat.line("%s and I drifted apart.") % r.person.first_name)


func _maybe_partner_leaves(state: GameState) -> void:
	for r in state.living(["partner", "affair"]):
		var least := UNHAPPY_BREAKUP_CLOSENESS if Kindness.is_unhappy(r) else BREAKUP_CLOSENESS
		if r.closeness < least and state.rng.chance(BREAKUP) and not Perks.comes_back(state, r):
			var facts := about(state, r)
			r.kind = "ex"
			facts["chips"] = BigMoments.feel(state, -8)
			BigMoments.tell(state, "left", TextFormat.line("%s broke up with me.") % r.person.first_name,
					facts)


func _maybe_affair_discovered(state: GameState) -> void:
	var affairs := state.living(["affair"])
	var committed := state.living(["spouse", "partner"])
	if affairs.is_empty() or committed.is_empty() or not state.rng.chance(AFFAIR_DISCOVERY_CHANCE):
		return
	found_out(state, committed[0], affairs[0].person.first_name)


## My partner hears about somebody else.
static func found_out(state: GameState, r: Relationship, lover: String) -> void:
	r.add_closeness(-40)
	var facts := about(state, r)
	facts["chips"] = BigMoments.feel(state, -10)
	state.log_with({"person": r.person.id}, TextFormat.line("%s found out about my affair with %s.") % [
			r.person.first_name, lover,
	])
	if r.closeness < 20 and not Perks.comes_back(state, r):
		if r.kind == "spouse":
			Family.divorce(state, r)
			BigMoments.tell(state, "dumped", TextFormat.line(
					"%s filed for divorce and took half of everything.") % r.person.first_name, facts)
		else:
			r.kind = "ex"
			BigMoments.tell(state, "dumped", TextFormat.line("%s dumped me.") % r.person.first_name,
					facts)


## Somebody I'm with, on a card: "Zuri", and "Girlfriend, 4 years" beside it.
static func about(state: GameState, r: Relationship) -> Dictionary:
	var years := state.player.age - r.met_age
	return {"person": r.person.id, "was": r.kind, "name": r.person.first_name,
			"sub": r.title() if years < 1 else TextFormat.line("%s, 1 year") % r.title() if years == 1
			else TextFormat.line("%s, %d years") % [r.title(), years]}


func _maybe_new_sibling(state: GameState) -> void:
	var mothers := state.living(["mother"])
	var fathers := state.living(["father"])
	if mothers.is_empty() or fathers.is_empty() or state.player.age >= 16 \
			or state.player.has_flag(LifeGenerator.SIBLINGS_CHOSEN):
		return
	var mother := mothers[0].person
	var siblings := state.relations.filter(
			func(r: Relationship) -> bool: return r.kind == "sibling")
	if mother.age > 42 or siblings.size() >= MAX_SIBLINGS \
			or not state.rng.chance(SIBLING_BIRTH_CHANCE):
		return
	var genes := Attributes.inherit(state.rng, mother.potentials, fathers[0].person.potentials)
	var baby := people.make(state, people.random_gender(state.rng), 0, state.player.last_name,
			genes, Family.names_of(state, "sibling"))
	FamilyLooks.inherit(baby, Looks.of(mother), Looks.of(fathers[0].person))
	state.add_relation(Relationship.create(baby, "sibling", state.rng.randi_range(55, 75),
			state.player.age))
	var word := TextFormat.line("girl" if baby.gender == "female" else "boy")
	state.log_with({"person": baby.id}, TextFormat.line("My mom had a baby %s named %s.") % [word, baby.first_name])
