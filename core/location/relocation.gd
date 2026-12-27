class_name Relocation
extends RefCounted
## Moving to another city or country, offered on the Money tab (Money delegates its
## "move_city" and "emigrate" actions here).
## A city move keeps the job; any move leaves the home behind (owned homes are sold, leases
## end). Emigrating needs a visa: enough cash, sometimes a degree or a job, then a roll that
## can be tried once a year per country. Citizens returning home and the "visa_free" bonus
## skip the requirements and the roll. Abroad, the job ends and friendships cool off.
## A criminal record halves the visa chance; a violent one gets the application refused.

## City moves cost this much, scaled by the country's cost of living.
const MOVE_CITY_COST := 3000
const EMIGRATE_COST := 10000
const FRIEND_CLOSENESS_LOSS := -20
## Relations left behind when emigrating; family comes along or stays in touch.
const LEFT_BEHIND: Array[String] = ["friend", "partner", "affair", "ex", "casual", "fling"]
const RECORD_VISA := 0.5


static func move_city_cost(state: GameState) -> int:
	return roundi(MOVE_CITY_COST * Countries.factor(state, "cost"))


## Actions for the Money tab: [{"id", "label"}].
static func actions(state: GameState) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if state.countries == null or state.country.is_empty():
		return out
	if state.countries.cities(state.country).size() > 1:
		out.append({"id": "move_city", "label": TextFormat.line("Move to another city")})
	out.append({"id": "emigrate", "label": TextFormat.line("Move abroad")})
	return out


static func options(state: GameState, action_id: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if state.countries == null:
		return out
	var money := state.player.money
	match action_id:
		"move_city":
			var cost := move_city_cost(state)
			if money < cost:
				return out
			for c in state.countries.cities(state.country):
				if c["id"] == state.city:
					continue
				var label := TextFormat.line("%s · moving costs %s") % [
					state.countries.city_name(state.country, c["id"]),
					TextFormat.money(cost),
				]
				out.append({"id": "city:" + String(c["id"]), "label": label,
						"name": state.countries.city_name(state.country, c["id"]), "cost": cost})
		"emigrate":
			for id in state.countries.ids():
				if id == state.country or not visa_problem(state, id).is_empty():
					continue
				var chance := visa_chance(state, id)
				var odds := TextFormat.line("no visa needed") if chance >= 1.0 \
						else TextFormat.line("visa odds %d%%") % roundi(chance * 100.0)
				var label := TextFormat.line("%s · %s · %s") % [
					state.countries.short_name(id),
					odds,
					TextFormat.money(EMIGRATE_COST),
				]
				var option := {"id": "visa:" + id, "label": label,
						"name": state.countries.short_name(id), "cost": EMIGRATE_COST}
				if chance < 1.0:
					option["odds"] = roundi(chance * 100.0)
				else:
					option["fact"] = TextFormat.upper_first(odds)
				out.append(option)
	return out


static func prompt(state: GameState, action_id: String) -> String:
	var empty := options(state, action_id).is_empty()
	match action_id:
		"move_city":
			if empty:
				return TextFormat.line("Moving costs %s. I can't afford the truck.") \
						% TextFormat.money(move_city_cost(state))
			return TextFormat.line(
					"New city, same job. My home stays behind: I'd sell it or end the lease.")
		"emigrate":
			if empty:
				return TextFormat.line(
						"No country will have me right now. Visas want cash (%s for the move, " +
						"plus savings), and some want a degree or a job."
				) % TextFormat.money(EMIGRATE_COST)
			return TextFormat.line(
					"Moving abroad ends my job and leaves my home and friends behind.")
	return ""


## "" if the player may apply to move to this country now, otherwise why not.
static func visa_problem(state: GameState, country_id: String) -> String:
	var def := state.countries.get_country(country_id)
	if def.is_empty():
		return TextFormat.line("Unknown country.")
	if "visa:" + country_id in state.applications:
		return TextFormat.line("Already applied this year.")
	var visa: Dictionary = def.get("visa", {})
	var needed := EMIGRATE_COST
	if not _visa_free(state, country_id):
		if state.legal.violent_record(state.crimes):
			return TextFormat.line("Refused: a record for violent crime.")
		needed += int(visa.get("min_money", 0))
		match String(visa.get("needs", "")):
			"degree":
				if not _has_degree(state):
					return TextFormat.line("Needs a university degree.")
			"job":
				if state.job == null:
					return TextFormat.line("Needs a job offer.")
	if state.player.money < needed:
		return TextFormat.line("Needs %s in cash.") % TextFormat.money(needed)
	return ""


static func visa_chance(state: GameState, country_id: String) -> float:
	if _visa_free(state, country_id):
		return 1.0
	var visa: Dictionary = state.countries.get_country(country_id).get("visa", {})
	var chance := float(visa.get("chance", 0.0))
	return chance * RECORD_VISA if state.legal.has_record() else chance


## Option ids: "city:<id>" or "visa:<country id>". Returns the result text.
static func do_option(state: GameState, assets: Assets, option_id: String) -> String:
	var parts := option_id.split(":")
	match parts[0]:
		"city":
			return _move_city(state, assets, parts[1])
		"visa":
			return _emigrate(state, assets, parts[1])
	return ""


static func _move_city(state: GameState, assets: Assets, city_id: String) -> String:
	state.player.money -= move_city_cost(state)
	var home_text := _leave_home(state, assets)
	state.city = city_id
	var text := TextFormat.line("I packed my life into boxes and moved to %s.") \
			% state.countries.city_name(state.country, city_id)
	return text + home_text


static func _emigrate(state: GameState, assets: Assets, country_id: String) -> String:
	state.applications.append("visa:" + country_id)
	var name := state.countries.short_name(country_id)
	if not state.rng.chance(visa_chance(state, country_id)):
		state.player.add_stat("happiness", -3)
		return TextFormat.line(
				"%s rejected my visa. The form said 'no reason given' in four languages.") % name
	state.player.money -= EMIGRATE_COST
	var home_text := _leave_home(state, assets)
	if state.job != null:
		state.job = null
		home_text += " " + TextFormat.line("I quit my job on the way to the airport.")
	for r in state.living(LEFT_BEHIND):
		r.add_closeness(FRIEND_CLOSENESS_LOSS)
	state.country = country_id
	if country_id not in state.countries_lived:
		state.countries_lived.append(country_id)
	state.city = state.countries.pick_city(state.rng, country_id)
	TextFormat.currency_symbol = Countries.symbol(state)
	var text := TextFormat.line("I moved to %s, %s. New country, new rules, new everything.") % [
		state.countries.city_name(country_id, state.city),
		name,
	]
	if country_id == state.player.country:
		text = TextFormat.line("I moved back home to %s, %s. It smells exactly the same.") % [
			state.countries.city_name(country_id, state.city),
			name,
		]
	return text + home_text


# Sells an owned home and any rental properties (paying off the mortgages) or ends a lease.
# Returns " " + what happened, or "" without a home.
static func _leave_home(state: GameState, assets: Assets) -> String:
	var sold := ""
	for property: Home in state.properties:
		state.player.money += property.value - property.mortgage
		Ledger.note(state, "homes", property.value - property.mortgage)
	if not state.properties.is_empty():
		sold = " " + TextFormat.line("I sold my rental properties too.")
		state.properties.clear()
	var home := state.home
	if home == null:
		return sold
	state.home = null
	var name := assets.name_of("homes", home.def_id) if assets != null else ""
	if home.rented:
		return " " + TextFormat.line("I ended the lease on my %s.") % name + sold
	var proceeds := home.value - home.mortgage
	state.player.money += proceeds
	Ledger.note(state, "homes", proceeds)
	return " " + TextFormat.line("I sold my %s and kept %s after the mortgage.") % [
		name,
		TextFormat.money(proceeds),
	] + sold


static func _visa_free(state: GameState, country_id: String) -> bool:
	return country_id == state.player.country or Bonuses.flag(state.bonuses, "visa_free")


static func _has_degree(state: GameState) -> bool:
	var e := state.education
	return e.has_degree("bachelor") \
			or Education.GRAD_DEGREES.any(func(d: String) -> bool: return e.has_degree(d))
