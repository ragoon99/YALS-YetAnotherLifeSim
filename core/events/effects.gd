class_name Effects
extends RefCounted
## Applies effect lists from event data to the game state.
## Each effect is a one-key-type dictionary, e.g.:
##   {"stat": "happiness", "add": 5}   {"attr": "logic", "add": 2}
##   {"xp": "strength", "amount": 3}   {"money": -200}   {"money": [20, 300]} (random range;
##   amounts are in the default economy and scaled by the country's cost of living)
##   {"flag": "broke_arm"}             {"unflag": "broke_arm"}
##   {"trait": "hothead"}              {"log": "You moved to {city}."}
##   {"die": "a vending machine accident"}
## Effects on the event's target person (ignored without a target):
##   {"closeness": 8}   {"set_kind": "spouse"}   {"divorce": true}   {"target_dies": "a bear"}
##   {"set_life": "away" | "ill", "value": false} (their own life, see NpcLife)
##   {"set_life": "job"} (they find a job, if they have none)
##   {"spark": 20} (see Love)   {"pair": true} (a couple from now on, or lovers in secret)
##   {"at_home": 5} (the spark with my partner, whoever the target is)
##   {"keep": {"what", "icon", "says"}} (a memory of them for my keepsakes)
##   {"casual": true} (no promises)   {"hide": true} (my partner shouldn't hear about them)
##   {"mark": "grudge"}   {"unmark": "grudge"} (what someone at work remembers, see Crew.MARKS)
## School and job effects (ignored when not in school / without a job):
##   {"grades": -5}   {"performance": 10}   {"fired": true}
## Student debt: {"debt": 2000} (never drops below 0)
## Assets (ignored without a home / car / investments):
##   {"home_condition": -20}   {"car_condition": -30} (best car)   {"lose_car": true} (best car)
##   {"investments": -0.3} (changes every fund, and how many shares I hold, by that share)
## Credit score: {"credit": -40} (kept within 300–850)
## Crime: {"heat": 10} (0–100)   {"arrest": true} (for the worst unsolved crime, if any)
## Prison only: {"behavior": -10}   {"prison_time": 1} (years added)   {"gang": true/false}
## Health (ailments.json ids): {"ailment": "flu"} (optional "chance": 0–1, resisted by the
##   ailment's attribute, e.g. Willpower for addictions)   {"cure": "flu"}
##   {"no_casino": 1} (years the casinos stay shut for me)
##   {"help": true} (the target person helps with my next try to beat an addiction)
## Pets (pets.json kinds): {"pet": "dog"} (a new pet, if there's room)
##   On the favorite pet (ignored without pets): {"pet_bond": 10}   {"pet_health": -30}
##   {"lose_pet": "ran away"} (the pet leaves; the text is only for the writer)
## Hobbies (hobbies.json ids): {"hobby": "guitar"} (takes it up for free)
##   {"hobby_xp": "guitar", "amount": 1.0} (years of practice; ignored without the hobby)
## Fame: {"fame": 5} (0–100)   {"followers": 1000} or {"followers": 0.5} (a share of current
##   followers when between -1 and 1)   {"scandal": true} (see Social.scandal)
## Family: {"family_name": 3} (its reputation; at most +10 in one life, see Volunteer)

const KINDS: PackedStringArray = [
	"stat", "attr", "xp", "money", "flag", "unflag", "trait", "log", "die",
	"closeness", "set_kind", "divorce", "target_dies", "set_life", "mark", "unmark",
	"grades", "performance", "fired", "debt",
	"home_condition", "car_condition", "investments", "credit", "lose_car",
	"heat", "arrest", "behavior", "prison_time", "gang", "ailment", "cure", "no_casino", "help",
	"pet", "pet_bond", "pet_health", "lose_pet", "hobby", "hobby_xp",
	"fame", "followers", "scandal", "family_name", "spark", "pair", "casual", "hide", "keep", "at_home",
]
const TARGET_KINDS: PackedStringArray = [
	"closeness", "set_kind", "divorce", "target_dies", "set_life", "mark", "unmark", "help",
	"spark", "pair", "casual", "hide", "keep",
]
const SCHOOL_KINDS: PackedStringArray = ["grades"]
const JOB_KINDS: PackedStringArray = ["performance", "fired"]
const HOME_KINDS: PackedStringArray = ["home_condition"]
const CAR_KINDS: PackedStringArray = ["car_condition", "lose_car"]
const INVESTMENT_KINDS: PackedStringArray = ["investments"]
const PRISON_KINDS: PackedStringArray = ["behavior", "prison_time", "gang"]
const PET_KINDS: PackedStringArray = ["pet_bond", "pet_health", "lose_pet"]
const RELATION_KINDS: PackedStringArray = [
	"mother", "father", "grandmother", "grandfather", "sibling", "child",
	"friend", "partner", "spouse", "affair", "ex", "classmate", "teacher", "rival", "grandchild",
	"boss", "coworker", "casual", "fling", "stranger",
]


## gain_scale multiplies closeness changes, and what I gain in stats, XP and grades (used for
## diminishing returns). What I lose stays the same.
static func apply_all(state: GameState, effects: Array, target: Relationship = null,
		gain_scale := 1.0) -> void:
	for effect: Dictionary in effects:
		apply(state, effect, target, gain_scale)


static func apply(state: GameState, effect: Dictionary, target: Relationship = null,
		gain_scale := 1.0) -> void:
	var p := state.player
	var kind := _kind(effect)
	if kind in TARGET_KINDS and target == null:
		push_error("Effects: %s needs a target" % effect)
		return
	if kind in SCHOOL_KINDS and not state.education.in_school():
		push_error("Effects: %s needs the player in school" % effect)
		return
	if kind in JOB_KINDS and state.job == null:
		push_error("Effects: %s needs the player to have a job" % effect)
		return
	if (kind in HOME_KINDS and state.home == null) \
			or (kind in CAR_KINDS and state.cars.is_empty()) \
			or (kind in INVESTMENT_KINDS and not state.finances.has_investments()):
		push_error("Effects: %s needs a home, car or investments the player doesn't have" % effect)
		return
	if kind in PRISON_KINDS and not state.legal.in_prison():
		push_error("Effects: %s needs the player in prison" % effect)
		return
	match kind:
		"stat":
			p.add_stat(effect["stat"], _gain(int(effect.get("add", 0)), gain_scale))
		"attr":
			p.add_attr(effect["attr"], int(effect.get("add", 0)))
		"xp":
			var xp := float(effect.get("amount", 0)) * Bonuses.xp_multiplier(state.bonuses)
			Attributes.add_xp(p, effect["xp"], xp * gain_scale)
		"money":
			p.money += Countries.scale_money(state, _amount(state, money_for_age(p.age, effect)))
		"flag":
			p.flags[effect["flag"]] = true
		"unflag":
			p.flags.erase(effect["unflag"])
		"trait":
			if effect["trait"] not in p.traits:
				p.traits.append(effect["trait"])
		"log":
			state.log_entry(StoryText.format(state, effect["log"], target))
		"die":
			p.alive = false
			p.flags["death_cause"] = effect["die"]
		"closeness":
			target.add_closeness(roundi(int(effect["closeness"]) * gain_scale))
		"set_kind":
			if effect["set_kind"] == "rival":
				School.make_rival(state, target)
			else:
				target.kind = effect["set_kind"]
		"divorce":
			Family.divorce(state, target)
		"spark":
			if target.is_lover():
				Love.ignite(state, target)
				target.add_spark(_gain(int(effect["spark"]), gain_scale))
		"pair":
			Love.pair(state, target)
		"casual":
			Love.keep_casual(state, target)
		"at_home":
			for r in state.living(["spouse", "partner"]):
				Love.ignite(state, r)
				r.add_spark(int(effect["at_home"]))
				break
		"keep":
			GiftBox.keep_memory(state, target.person, effect["keep"])
		"hide":
			Love.hide_it(state, target.person.first_name)
		"set_life":
			NpcLife.set_life(state, target, effect["set_life"], bool(effect.get("value", true)))
		"mark":
			Crew.mark(target, effect["mark"])
		"unmark":
			Crew.mark(target, effect["unmark"], false)
		"target_dies":
			target.person.alive = false
			target.person.flags["death_cause"] = effect["target_dies"]
		"grades":
			var e := state.education
			e.grades = clampi(e.grades + _gain(int(effect["grades"]), gain_scale), 0, 100)
		"performance":
			state.job.add_performance(int(effect["performance"]))
		"fired":
			state.job = null
		"debt":
			state.debt = maxi(0, state.debt + int(effect["debt"]))
		"home_condition":
			state.home.add_condition(int(effect["home_condition"]))
			if state.home.is_owned() and state.assets != null:
				state.home.value = AssetSystem.home_value(state, state.assets)
		"car_condition":
			Money.best_car(state, state.assets).add_condition(int(effect["car_condition"]))
		"lose_car":
			state.cars.erase(Money.best_car(state, state.assets))
		"investments":
			state.finances.scale_funds(float(effect["investments"]))
			state.finances.stocks.scale_shares(float(effect["investments"]))
		"credit":
			state.finances.add_credit(int(effect["credit"]))
		"heat":
			state.legal.add_heat(int(effect["heat"]))
		"arrest":
			if not state.legal.unsolved.is_empty() and state.crimes != null:
				var crimes := state.crimes
				state.log_entry(crimes.arrest(state, crimes.worst(state.legal.unsolved)))
		"behavior":
			state.legal.add_behavior(int(effect["behavior"]))
		"prison_time":
			var legal := state.legal
			if legal.prison_years > 0:
				var years := int(effect["prison_time"])
				legal.prison_years = maxi(1, legal.prison_years + years)
				legal.sentence = maxi(1, legal.sentence + years)
		"gang":
			state.legal.gang = bool(effect["gang"])
		"pet":
			if state.pet_data != null and state.leisure.mine().size() < Pets.MAX_PETS:
				state.pet_data.give(state, effect["pet"])["new"] = true
		"pet_bond", "pet_health":
			var pet := state.leisure.favorite()
			if not pet.is_empty():
				var key := "bond" if kind == "pet_bond" else "health"
				pet[key] = clampi(int(pet[key]) + int(effect[kind]), 0, 100)
		"lose_pet":
			var pet := state.leisure.favorite()
			if not pet.is_empty():
				state.leisure.remove_pet(int(pet["id"]))
		"hobby":
			if not state.leisure.hobbies.has(effect["hobby"]):
				state.leisure.hobbies[effect["hobby"]] = Hobbies.START_SKILL
				state.leisure.last_practice[effect["hobby"]] = p.age
		"hobby_xp":
			if state.hobby_data != null and state.leisure.hobbies.has(effect["hobby_xp"]):
				state.hobby_data.train(state, effect["hobby_xp"], float(effect.get("amount", 1.0)))
		"fame":
			state.fame.add_fame(float(effect["fame"]))
		"followers":
			var value := float(effect["followers"])
			var fame := state.fame
			if absf(value) < 1.0:
				fame.add_followers(roundi(fame.followers * value))
			else:
				fame.add_followers(roundi(value))
		"scandal":
			Social.scandal(state)
		"family_name":
			Volunteer.add_name(state, int(effect["family_name"]))
		"ailment":
			if state.ailments != null:
				state.ailments.contract(state, effect["ailment"], float(effect.get("chance", 1.0)))
		"cure":
			if state.ailments != null:
				state.ailments.cure(state, effect["cure"])
		"no_casino":
			Addiction.ban(state, int(effect["no_casino"]))
		"help":
			for a in state.health.known():
				if state.ailments != null and state.ailments.is_addiction(a["id"]):
					state.health.helpers[a["id"]] = target.person.id
		_:
			push_error("Effects: unknown effect %s" % effect)


## Returns "" if the effect is well formed, otherwise a description of the problem.
static func validate(effect: Dictionary) -> String:
	var kind := _kind(effect)
	if kind.is_empty():
		return "unknown effect kind in %s" % effect
	match kind:
		"stat":
			if effect["stat"] not in LifeConst.BASIC_STATS:
				return "unknown stat '%s'" % effect["stat"]
			if not effect.has("add"):
				return "stat effect needs 'add'"
		"attr", "xp":
			if effect[kind] not in LifeConst.ATTRIBUTES:
				return "unknown attribute '%s'" % effect[kind]
			if kind == "attr" and not effect.has("add"):
				return "attr effect needs 'add'"
			if kind == "xp" and float(effect.get("amount", -1)) < 0.0:
				return "xp effect needs a non-negative 'amount'"
		"money":
			var m: Variant = effect["money"]
			var is_range := typeof(m) == TYPE_ARRAY and (m as Array).size() == 2
			if typeof(m) not in [TYPE_INT, TYPE_FLOAT] and not is_range:
				return "money must be a number or [min, max]"
			var under: Dictionary = effect.get("under", {})
			for age: String in under:
				var young: Variant = under[age]
				if not age.is_valid_int() or typeof(young) != TYPE_ARRAY \
						or (young as Array).size() != 2:
					return "under needs {age: [min, max]}"
		"closeness", "spark", "at_home", "grades", "performance", "debt", "home_condition", "car_condition", "credit", \
				"investments", "heat", "behavior", "prison_time", "no_casino":
			if typeof(effect[kind]) not in [TYPE_INT, TYPE_FLOAT]:
				return "%s must be a number" % kind
		"gang":
			if typeof(effect["gang"]) != TYPE_BOOL:
				return "gang must be true or false"
		"pet_bond", "pet_health":
			if typeof(effect[kind]) not in [TYPE_INT, TYPE_FLOAT]:
				return "%s must be a number" % kind
		"pet", "lose_pet", "hobby":
			if typeof(effect[kind]) != TYPE_STRING or String(effect[kind]).is_empty():
				return "%s must be a non-empty string" % kind
		"hobby_xp":
			if typeof(effect["hobby_xp"]) != TYPE_STRING:
				return "hobby_xp must be a hobby id"
			if float(effect.get("amount", -1)) <= 0.0:
				return "hobby_xp needs a positive 'amount'"
		"ailment", "cure":
			if typeof(effect[kind]) != TYPE_STRING:
				return "%s must be an ailment id" % kind
			var chance := float(effect.get("chance", 1.0))
			if chance <= 0.0 or chance > 1.0:
				return "chance must be above 0 and at most 1"
		"fame", "followers", "family_name":
			if typeof(effect[kind]) not in [TYPE_INT, TYPE_FLOAT]:
				return "%s must be a number" % kind
		"fired", "lose_car", "arrest", "scandal", "help":
			if typeof(effect[kind]) != TYPE_BOOL or not effect[kind]:
				return "%s must be true" % kind
		"set_kind":
			if effect["set_kind"] not in RELATION_KINDS:
				return "unknown relation kind '%s'" % effect["set_kind"]
		"mark", "unmark":
			if effect[kind] not in Crew.MARKS:
				return "%s must be one of %s" % [kind, ", ".join(Crew.MARKS)]
		"set_life":
			if effect["set_life"] not in NpcLife.SETTABLE:
				return "set_life must be one of %s" % ", ".join(NpcLife.SETTABLE)
			if effect["set_life"] != "job" and typeof(effect.get("value")) != TYPE_BOOL:
				return "set_life '%s' needs a true/false 'value'" % effect["set_life"]
	return ""


static func needs_target(effect: Dictionary) -> bool:
	return _kind(effect) in TARGET_KINDS


static func needs_school(effect: Dictionary) -> bool:
	return _kind(effect) in SCHOOL_KINDS


static func needs_job(effect: Dictionary) -> bool:
	return _kind(effect) in JOB_KINDS


static func needs_home(effect: Dictionary) -> bool:
	return _kind(effect) in HOME_KINDS


static func needs_car(effect: Dictionary) -> bool:
	return _kind(effect) in CAR_KINDS


static func needs_prison(effect: Dictionary) -> bool:
	return _kind(effect) in PRISON_KINDS


static func needs_pet(effect: Dictionary) -> bool:
	return _kind(effect) in PET_KINDS


static func needs_investments(effect: Dictionary) -> bool:
	return _kind(effect) in INVESTMENT_KINDS


## An effect's money at that age: the amount for the lowest age in "under" I haven't reached yet,
## else the usual one.
static func money_for_age(age: int, effect: Dictionary) -> Variant:
	var under: Dictionary = effect.get("under", {})
	var limit := 0
	for key: String in under:
		if age < int(key) and (limit == 0 or int(key) < limit):
			limit = int(key)
	return under[str(limit)] if limit > 0 else effect["money"]


static func _amount(state: GameState, value: Variant) -> int:
	if typeof(value) == TYPE_ARRAY:
		return state.rng.randi_range(int(value[0]), int(value[1]))
	return int(value)


static func _kind(effect: Dictionary) -> String:
	for k: String in KINDS:
		if effect.has(k):
			return k
	return ""


static func _gain(amount: int, gain_scale: float) -> int:
	return roundi(amount * gain_scale) if amount > 0 else amount
