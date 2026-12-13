class_name WorldSystem
extends LifeSystem
## Yearly world news, run first so the rest of the year feels the economy (see World).
## One news line a year: a shock if one hits, else the economy turning, else a headline.
## Headlines need state.headline_data; the economic cycle runs without it.

const SHOCK_CHANCE := 0.03


func on_year(state: GameState) -> void:
	var world := state.world
	var turned := world.advance(state.rng)
	var news := state.headline_data
	if news == null or not news.is_ready():
		return
	var text := ""
	var shocks := news.eligible_shocks(state)
	if world.can_shock(state.year) and not shocks.is_empty() and state.rng.chance(SHOCK_CHANCE):
		var shock: Dictionary = state.rng.pick(shocks)
		apply_shock(state, shock)
		text = String(shock["text"])
	elif turned:
		text = news.phase_line(state.rng, world.economy)
	else:
		var h := news.pick(state)
		if not h.is_empty():
			world.seen.append(String(h["id"]))
			text = String(h["text"])
	if not text.is_empty():
		state.log_entry(TextFormat.format(state, text), "news")


## Applies a shock's effects (see Headlines) and starts its gap.
static func apply_shock(state: GameState, shock: Dictionary) -> void:
	state.world.last_shock_year = state.year
	if shock.has("economy"):
		state.world.set_phase(String(shock["economy"]))
	if shock.has("investments") and not state.finances.investments.is_empty():
		Effects.apply(state, {"investments": float(shock["investments"])})
	if shock.has("housing"):
		var f := state.finances
		var index := f.housing_index() * (1.0 + float(shock["housing"]))
		f.market["housing"] = maxi(1, roundi(index))
	var stats: Dictionary = shock.get("stats", {})
	for stat: String in stats:
		state.player.add_stat(stat, int(stats[stat]))
