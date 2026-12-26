class_name Slots
extends RefCounted
## Time-slot mode (opt-in per life): each year has four seasons with a few time slots.
## Actions cost a slot; needs (energy, hunger, hygiene) drop every season and self care
## restores them. Kept needs give small bonuses, neglected ones cost happiness and health.
## The yearly tick (aging, systems, events) still runs once, after Winter.
## Saved on GameState; when "enabled" is false nothing here applies.

const SEASONS: Array[String] = ["Spring", "Summer", "Autumn", "Winter"]
const PER_SEASON := 4
const NEEDS: Array[String] = ["energy", "hunger", "hygiene"]
## Need lost per season.
const DROP := {"energy": 25.0, "hunger": 30.0, "hygiene": 20.0}
const RESTORE := 60.0
const START := 80.0
## At or above GOOD for every need, a season counts as well kept; below LOW, a need hurts.
const GOOD := 60.0
const LOW := 25.0
## Children are looked after: needs only drop from this age.
const NEEDS_AGE := 13
## Per season with a low need.
const HUNGER_HEALTH := -2
const HYGIENE_HAPPINESS := -2
const ENERGY_HAPPINESS := -2
## Per well-kept season.
const KEPT_HAPPINESS := 1
const KEPT_XP := 0.5
## Eating well costs this much (default economy, scaled by the country's prices).
const MEAL_COST := 300
const CARE := {
	"rest": {"need": "energy", "label": "Rest up"},
	"eat": {"need": "hunger", "label": "Eat well"},
	"wash": {"need": "hygiene", "label": "Freshen up"},
}

var enabled: bool = false
var season: int = 0
var left: int = PER_SEASON
var needs: Dictionary = {"energy": START, "hunger": START, "hygiene": START}
var kept_seasons: int = 0
var neglected_seasons: int = 0


func to_dict() -> Dictionary:
	return {
		"enabled": enabled,
		"season": season,
		"left": left,
		"needs": needs.duplicate(),
		"kept_seasons": kept_seasons,
		"neglected_seasons": neglected_seasons,
	}


static func from_dict(d: Dictionary) -> Slots:
	var s := Slots.new()
	s.enabled = bool(d.get("enabled", false))
	s.season = clampi(int(d.get("season", 0)), 0, SEASONS.size() - 1)
	s.left = int(d.get("left", PER_SEASON))
	var saved: Dictionary = d.get("needs", {})
	for need in NEEDS:
		s.needs[need] = float(saved.get(need, START))
	s.kept_seasons = int(d.get("kept_seasons", 0))
	s.neglected_seasons = int(d.get("neglected_seasons", 0))
	return s


static func season_name(state: GameState) -> String:
	return TextFormat.line(SEASONS[state.slots.season])


## True when slot mode is off or a slot is left.
static func can_act(state: GameState) -> bool:
	return not state.slots.enabled or state.slots.left > 0


## Uses one slot (no-op when slot mode is off).
static func spend(state: GameState) -> void:
	if state.slots.enabled:
		state.slots.left = maxi(state.slots.left - 1, 0)


## "Spring · 2 of 3 slots left", or "" when slot mode is off.
static func status(state: GameState) -> String:
	if not state.slots.enabled:
		return ""
	return TextFormat.line("%s · %d of %d slots left") % [
		season_name(state), state.slots.left, PER_SEASON]


## Shown under prompts when no slot is left.
static func out_of_time() -> String:
	return TextFormat.line("I'm out of time this season. Tap Next season to move on.")


## Ends the season: needs drop, low needs hurt, well-kept seasons help. Returns true when
## the year is over (the caller then runs the yearly tick). Returns the feed texts in out.
static func end_season(state: GameState, out: Array[String]) -> bool:
	var s := state.slots
	var p := state.player
	if p.age >= NEEDS_AGE:
		var low := PackedStringArray()
		for need in NEEDS:
			if float(s.needs[need]) < LOW:
				low.append(need)
		if low.is_empty() and NEEDS.all(func(n: String) -> bool: return s.needs[n] >= GOOD):
			s.kept_seasons += 1
			p.add_stat("happiness", KEPT_HAPPINESS)
			Attributes.add_xp(p, "willpower", KEPT_XP)
		if not low.is_empty():
			s.neglected_seasons += 1
			out.append(_neglect(state, low))
		for need in NEEDS:
			s.needs[need] = maxf(float(s.needs[need]) - float(DROP[need]), 0.0)
	s.season = (s.season + 1) % SEASONS.size()
	s.left = PER_SEASON
	# Exhausted: one slot goes to sleeping it off.
	if p.age >= NEEDS_AGE and float(s.needs["energy"]) < LOW:
		s.left -= 1
	return s.season == 0


## Self care options for the "care" activity.
static func care_options(state: GameState) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for id: String in CARE:
		var def: Dictionary = CARE[id]
		var name := TextFormat.line(String(def["label"]))
		var option := {"id": "care:" + id, "label": name, "name": name}
		if id == "eat" and not _eats_free(state):
			option["label"] = TextFormat.line("%s (%s)") % [name, TextFormat.money(meal_cost(state))]
			option["cost"] = meal_cost(state)
		out.append(option)
	return out


static func care_prompt(state: GameState) -> String:
	var parts := PackedStringArray()
	for need in NEEDS:
		var value := roundi(state.slots.needs[need])
		parts.append("%s %d" % [TextFormat.line(need.capitalize()), value])
	return " · ".join(parts)


static func meal_cost(state: GameState) -> int:
	return Countries.scale_money(state, MEAL_COST)


## Applies a "care:<id>" option. Returns the result text.
static func do_care(state: GameState, option_id: String) -> String:
	var id := option_id.trim_prefix("care:")
	if not CARE.has(id):
		push_error("Slots: unknown care option " + option_id)
		return ""
	var s := state.slots
	var need := String(CARE[id]["need"])
	match id:
		"eat":
			if not _eats_free(state):
				var cost := meal_cost(state)
				if state.player.money < cost:
					s.needs[need] = minf(float(s.needs[need]) + RESTORE / 2.0, 100.0)
					return TextFormat.line("I can't afford a proper meal. Instant noodles it is.")
				state.player.money -= cost
			s.needs[need] = minf(float(s.needs[need]) + RESTORE, 100.0)
			return TextFormat.line("I cooked an actual meal with vegetables in it. Growth.")
		"rest":
			s.needs[need] = minf(float(s.needs[need]) + RESTORE, 100.0)
			return TextFormat.line("I napped like it was my job. It is not my job.")
	s.needs[need] = minf(float(s.needs[need]) + RESTORE, 100.0)
	return TextFormat.line("I showered, shaved and found a shirt without stains.")


## Kids and prisoners are fed.
static func _eats_free(state: GameState) -> bool:
	return state.player.age < 18 or state.legal.in_prison()


static func _neglect(state: GameState, low: PackedStringArray) -> String:
	var p := state.player
	if "hunger" in low:
		p.add_stat("health", HUNGER_HEALTH)
	if "hygiene" in low:
		p.add_stat("happiness", HYGIENE_HAPPINESS)
	if "energy" in low:
		p.add_stat("happiness", ENERGY_HAPPINESS)
	if "hunger" in low:
		return TextFormat.line("I've been living on crackers and regret. My body noticed.")
	if "hygiene" in low:
		return TextFormat.line("People have started standing a little farther away from me.")
	return TextFormat.line("I'm so tired I tried to unlock my front door with my phone.")
