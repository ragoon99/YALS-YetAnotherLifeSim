class_name LifeSummary
extends RefCounted
## Obituary data and the final life score.


static func build(state: GameState) -> Dictionary:
	var p := state.player
	return {
		"name": p.full_name(),
		"age": p.age,
		"born": state.year - p.age,
		"died": state.year,
		"cause": p.flags.get("death_cause", "unknown causes"),
		"money": p.money,
		"net_worth": Estate.net_worth(state, state.assets),
		"heirs": Estate.heirs(state, state.assets),
		"things": WillView.left_lines(state, state.assets) if state.assets != null else [],
		"top_attributes": top_attributes(p, 3),
		"score": score(p),
		"happiness": Attributes.value_of(p, "happiness"),
		"city": state.countries.city_name(state.country, state.city)
				if state.countries != null and not state.country.is_empty() else "",
		"fame": state.fame.peak_fame,
		"followers": state.fame.peak_followers,
		"ribbons": state.ribbons.duplicate(),
		"milestones": state.milestones_this_life.duplicate(true),
		"pp_earned": state.milestones_this_life.reduce(
				func(total: int, m: Dictionary) -> int: return total + int(m["reward"]), 0),
	}


## Keys of the n highest attributes, highest first.
static func top_attributes(p: LifeCharacter, n: int) -> Array[String]:
	var keys: Array[String] = LifeConst.ATTRIBUTES.duplicate()
	keys.sort_custom(func(a: String, b: String) -> bool: return p.get_attr(a) > p.get_attr(b))
	return keys.slice(0, n)


## Rough 0–100+ rating: long, happy, skilled lives score higher. Tuned later with the simulator.
static func score(p: LifeCharacter) -> int:
	var best := 0
	for key in top_attributes(p, 3):
		best += p.get_attr(key)
	var wealth := log(maxf(p.money, 0.0) + 1.0) / log(10.0)  # 0 at $0, 6 at $1M
	return roundi(p.age * 0.4 + p.get_stat("happiness") * 0.25 + best / 3.0 * 0.25 + wealth * 2.0)
