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
	var changes := {}
	var shocks := news.eligible_shocks(state)
	if world.can_shock(state.year) and not shocks.is_empty() and state.rng.chance(SHOCK_CHANCE):
		var shock: Dictionary = state.rng.pick(shocks)
		changes = apply_shock(state, shock)
		text = String(shock["text"])
	elif turned:
		text = news.phase_line(state.rng, world.economy)
	else:
		var h := news.pick(state)
		if not h.is_empty():
			world.seen.append(String(h["id"]))
			text = String(h["text"])
	if not text.is_empty():
		state.log_entry(TextFormat.format(state, text), "news", changes)


## Applies a shock's effects (see Headlines) and starts its gap. Returns what it did to me:
## {"investments"?: money, "housing"?: percent, stat: points}.
static func apply_shock(state: GameState, shock: Dictionary) -> Dictionary:
	var changes := {}
	state.world.last_shock_year = state.year
	if shock.has("economy"):
		state.world.set_phase(String(shock["economy"]))
	if shock.has("investments"):
		var size := float(shock["investments"])
		var f := state.finances
		var before := f.investment_total()
		var shares := roundi(f.stocks.total() * size)
		f.scale_funds(size)
		f.stocks.shock = size  # share prices feel it when they next move, later this year
		if before > 0:
			changes["investments"] = f.investment_total() - before + shares
	if shock.has("housing"):
		var f := state.finances
		var index := f.housing_index() * (1.0 + float(shock["housing"]))
		f.market["housing"] = maxi(1, roundi(index))
		changes["housing"] = roundi(float(shock["housing"]) * 100.0)
	var stats: Dictionary = shock.get("stats", {})
	for stat: String in stats:
		var was := state.player.get_stat(stat)
		state.player.add_stat(stat, int(stats[stat]))
		changes[stat] = state.player.get_stat(stat) - was
	return changes
