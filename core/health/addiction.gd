class_name Addiction
extends RefCounted
## What I can do about an addiction: its sheet ("My gambling problem") and, after a cure, one
## kind of support a year ("Staying clean"). The steps themselves are in Ailments.contract and
## HealthSystem. Activity ids "mind:<ailment>" and "clean:<ailment>"; a try to quit is the
## doctor's treatment ("health:treat:…"), so there is one a year wherever I ask.

const PROBLEM_PREFIX := "mind:"
const CLEAN_PREFIX := "clean:"
const GAMBLING := "gambling"
const DRUGS := "drugs"
const OFFER_AGE := 18
const OFFER_EVENT := "drugs_offer"
## Selling drugs brings them closer than anything else.
const DEALING_OFFER := 0.2
const BAN_YEARS := 3
const CALL_CLOSENESS := 3
const CALL_HAPPINESS := 2
const HELP_HAPPINESS := 4
const HELP_XP := 2.0
const SUPPORT: Array[String] = ["group", "call", "help"]


## [{"id", "label", "note"?}] rows for what's on my mind.
static func activities(state: GameState) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if state.ailments == null:
		return out
	for a in state.health.known():
		if state.ailments.is_addiction(a["id"]):
			out.append({"id": PROBLEM_PREFIX + String(a["id"]), "label": title(state, a["id"])})
	for id: String in state.health.sober:
		if int(state.health.sober[id]) < Health.SOBER_SAFE_YEARS:
			out.append({"id": CLEAN_PREFIX + id, "label": TextFormat.line("Staying clean"),
					"note": clean_text(state, id)})
	return out


static func is_activity(activity_id: String) -> bool:
	return activity_id.begins_with(PROBLEM_PREFIX) or activity_id.begins_with(CLEAN_PREFIX)


## The ailment a sheet is about.
static func ailment_of(activity_id: String) -> String:
	return activity_id.get_slice(":", 1)


static func title(state: GameState, id: String) -> String:
	return TextFormat.line(String(state.ailments.get_def(id).get("title", "")))


static func prompt(state: GameState, activity_id: String) -> String:
	if activity_id.begins_with(CLEAN_PREFIX):
		return TextFormat.line("Some days it's easy. On the others I count.")
	return TextFormat.line(String(state.ailments.get_def(ailment_of(activity_id)).get("line", "")))


## "3 years without a bet"
static func clean_text(state: GameState, id: String) -> String:
	var years := int(state.health.sober.get(id, 0))
	if years == 0:
		return TextFormat.line("The first year")
	var without := TextFormat.line(String(state.ailments.get_def(id).get("clean", "")))
	return (TextFormat.line("1 year %s") % without) if years == 1 \
			else TextFormat.line("%d years %s") % [years, without]


## What the addiction takes every year: [{"stat": "money", "health", "happiness", "looks",
## "family" or "work", "amount": int (<= 0)}].
static func yearly(state: GameState, id: String) -> Array[Dictionary]:
	var def := state.ailments.get_def(id)
	var out_of_control := state.health.stage_of(id) == Health.OUT_OF_CONTROL
	var scale := Ailments.OUT_OF_CONTROL_FACTOR if out_of_control else 1.0
	var out: Array[Dictionary] = []
	for key: String in ["health", "happiness", "looks", "money", "family"]:
		var amount := roundi(int(def.get(key, 0)) * scale)
		if key == "money":
			amount = roundi(Countries.scale_money(state, int(def.get(key, 0))) * scale
					* money_share(state, id))
		if amount < 0:
			out.append({"stat": key, "amount": amount})
	if out_of_control and state.job != null:
		out.append({"stat": "work", "amount": HealthSystem.WORK_SLIP})
	return out


## With the casino doors shut, a gambling problem finds only half as much to lose.
static func money_share(state: GameState, id: String) -> float:
	return 0.5 if id == GAMBLING and is_banned(state) else 1.0


static func is_banned(state: GameState) -> bool:
	return state.player.age < state.health.casino_ban


## People the yearly harm and the worrying falls on.
static func family(state: GameState) -> Array[Relationship]:
	var kinds: Array[String] = ["mother", "father", "sibling", "child", "partner", "spouse"]
	return state.living(kinds)


## Who I'd call: the living person I'm closest to, or null.
static func confidant(state: GameState) -> Relationship:
	var best: Relationship = null
	for r in state.living():
		if r.person.age >= 12 and r.kind not in ["rival", "ex", "teacher", "boss"] \
				and (best == null or r.closeness > best.closeness):
			best = r
	return best


## Who helps with the next try, or null.
static func helper(state: GameState, id: String) -> Relationship:
	var r := state.find_relation(int(state.health.helpers.get(id, 0)))
	return r if r != null and r.is_alive() else null


static func options(state: GameState, activity_id: String) -> Array[Dictionary]:
	var id := ailment_of(activity_id)
	if activity_id.begins_with(CLEAN_PREFIX):
		return _support_options(state, id)
	var out := Clinic.treatment_options(state, id)
	if id == GAMBLING and not is_banned(state) and not state.legal.in_prison():
		out.append({"id": "clean:%s:ban" % id, "label": TextFormat.line("Ban myself from casinos"),
				"name": TextFormat.line("Ban myself from casinos"),
				"fact": TextFormat.line("The doors stay shut for %d years") % BAN_YEARS, "cost": 0})
	return out


## This year's support for this addiction ("" = none yet).
static func support(state: GameState, id: String) -> String:
	for kind in SUPPORT:
		if "clean:%s:%s" % [id, kind] in state.health.used_this_year:
			return kind
	return ""


static func _support_options(state: GameState, id: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if not support(state, id).is_empty():
		return out
	var risk := HealthSystem.relapse_chance(state)
	out.append({"id": "clean:%s:group" % id, "name": TextFormat.line("Keep going to the group"),
			"fact": TextFormat.line("Risk of a relapse this year: %d%% to %d%%")
			% [roundi(risk * 100), roundi(risk * HealthSystem.GROUP_FACTOR * 100)]})
	var friend := confidant(state)
	if friend != null and not state.legal.in_prison():
		out.append({"id": "clean:%s:call" % id,
				"name": TextFormat.line("Call %s on a bad day") % friend.person.first_name,
				"fact": TextFormat.line("%s +%d · Happiness +%d")
				% [friend.person.first_name, CALL_CLOSENESS, CALL_HAPPINESS]})
	out.append({"id": "clean:%s:help" % id, "name": TextFormat.line("Help someone new"),
			"fact": TextFormat.line("Willpower · Happiness +%d") % HELP_HAPPINESS})
	for option in out:
		option["label"] = option["name"]
		option["cost"] = 0
	return out


static func do_option(state: GameState, option_id: String) -> String:
	var id := option_id.get_slice(":", 1)
	var kind := option_id.get_slice(":", 2)
	var p := state.player
	if kind == "ban":
		ban(state, BAN_YEARS)
		return TextFormat.line(
				"I signed the form. Every casino in town now has my photo. It's not my best one.")
	if not support(state, id).is_empty():
		push_error("Addiction: one kind of support a year")
		return ""
	state.health.used_this_year.append(option_id)
	match kind:
		"group":
			return TextFormat.line("I kept my chair in the circle. The coffee is still terrible.")
		"call":
			var friend := confidant(state)
			friend.add_closeness(CALL_CLOSENESS)
			p.add_stat("happiness", CALL_HAPPINESS)
			return TextFormat.line("It was a bad day, so I called %s. We talked about soup until it passed.") \
					% friend.person.first_name
		"help":
			p.add_stat("happiness", HELP_HAPPINESS)
			Attributes.add_xp(p, "willpower", HELP_XP * Bonuses.xp_multiplier(state.bonuses))
			return TextFormat.line("Someone new sat down next to me. I told them it gets better, and heard myself mean it.")
	push_error("Addiction: unknown option " + option_id)
	return ""


## Somebody may hold out a small bag: an event of its own, only for adults. who: my company.
static func maybe_offer(state: GameState, chance: float, who: Relationship = null) -> void:
	if state.ailments == null or state.player.age < OFFER_AGE or state.legal.in_prison() \
			or not state.ailments.has_id(DRUGS) or not state.shows(state.ailments.get_def(DRUGS)) \
			or state.health.has(DRUGS) or not state.rng.chance(chance):
		return
	var friend := who != null and who.person.age >= OFFER_AGE \
			and who.kind in ["friend", "partner", "spouse", "sibling", "coworker", "classmate"]
	state.pending_events.append({"id": OFFER_EVENT, "target": who.person.id} if friend
			else {"id": OFFER_EVENT + "_alone", "target": 0})


## Shuts the casinos for me. A gambling problem gets no worse meanwhile.
static func ban(state: GameState, years: int) -> void:
	var health := state.health
	health.casino_ban = maxi(health.casino_ban, state.player.age + years)
	if health.has(GAMBLING):
		health.get_ailment(GAMBLING)["calm"] = health.casino_ban
