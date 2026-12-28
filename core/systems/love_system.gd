class_name LoveSystem
extends LifeSystem
## Years without a date add up, and what I did in the dark may come to light (see Love).

var people: People


func _init(people_factory: People) -> void:
	people = people_factory


func on_year(state: GameState) -> void:
	if state.love_data == null or not state.love_data.is_ready():
		return
	for r in state.living():
		if not r.is_lover():
			r.together_age = Relationship.NEVER
			r.moved_in = false
			continue
		Love.begin(state, r)
		if r.kind == "fling":
			continue
		if r.dates > 0:
			r.dull_years = 0
		elif not state.legal.in_prison():
			r.dull_years += 1
		r.dates = 0
		r.nights = 0
	state.love.new_year()
	_maybe_found_out(state)
	_maybe_handshake(state)
	Flings.on_year(state, people)
	Nights.on_year(state)


func money_part() -> String:
	return "dates"


func _maybe_found_out(state: GameState) -> void:
	var love := state.love
	love.secrets.assign(love.secrets.filter(func(s: Dictionary) -> bool:
		var from := state.find_relation(s["from"])
		return from != null and from.is_alive() and from.is_lover() \
				and state.player.age - int(s["age"]) <= Love.SECRET_YEARS))
	for secret in love.secrets:
		if state.rng.chance(Love.FOUND_OUT):
			var from := state.find_relation(secret["from"])
			love.secrets.assign(love.secrets.filter(func(s: Dictionary) -> bool:
				return s["from"] != secret["from"]))
			RelationshipSystem.found_out(state, from, secret["with"])
			return


# "We've become excellent roommates.", after years without a date.
func _maybe_handshake(state: GameState) -> void:
	var age := state.player.age
	if state.love.years_since("handshake", age) < Love.HANDSHAKE_GAP:
		return
	for r in state.living(["spouse", "partner"]):
		if r.dull_years >= Love.HANDSHAKE_YEARS and Love.both_adults(state, r.person) \
				and not state.legal.in_prison():
			r.dull_years = 0
			state.love.last["handshake"] = age
			state.pending_events.append({"id": Love.HANDSHAKE, "target": r.person.id})
			return
