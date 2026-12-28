class_name Bonuses
extends RefCounted
## Skill tree effects as a plain Dictionary (stored in GameState.bonuses), with caps and
## typed getters. An empty Dictionary means no bonuses anywhere.

## Effect keys whose value is {name: number}, and the names each one allows.
const NESTED_KEYS := {
	"potential": LifeConst.ATTRIBUTES,
	"start_stat": LifeConst.BASIC_STATS,
	"xp_bonus": ["study", "work", "all"],
}
## Highest total per key (per name for nested keys).
const CAPS := {
	"potential": 15,
	"start_stat": 15,
	"xp_bonus": 0.2,
	"physical_decline": 0.5,
	"longevity": 0.4,
	"extra_repeats": 2,
	"grades": 10,
	"first_impression": 15,
	"decay": 0.5,
	"trait_slots": 1,
	"trust_fund": 100000,
	"investment_return": 0.01,
	"tax_cut": 0.05,
	"loan_rate_cut": 0.01,
	"crime_success": 0.1,
	"lawyer_discount": 0.5,
	"sentence_cut": 0.25,
	"escape_bonus": 0.15,
}
## Keys stored as whole numbers (the rest are fractions).
const INT_KEYS: Array[String] = [
	"potential", "start_stat", "extra_repeats", "grades", "first_impression", "trait_slots",
	"trust_fund",
]
## On/off effects, one for each perk (see Perks). Skills used to add numbers, which lives begun before
## 0.22.0 still have.
const FLAG_KEYS: Array[String] = [
	"hardy", "nimble", "cold_turkey", "born_athlete", "good_knees", "ageless", "muscle_memory",
	"iron_constitution",
	"curious_kid", "doodler", "daydreamer", "bookworm", "second_chances", "scholar",
	"photographic_memory", "prodigy",
	"winning_smile", "stubborn_streak", "good_listener", "firm_handshake", "keeps_in_touch",
	"networker", "peacemaker", "choose_trait",
	"creative_accountant", "lucky_find", "market_instincts", "golf_buddy", "high_places",
	"born_landlord", "old_money",
	"choose_country", "lost_luggage", "choose_siblings", "choose_city", "tuition_paid", "visa_free",
	"old_soul", "three_storks",
	"light_fingers", "innocent_face", "copy_cousin", "family_lawyer", "short_memory", "houdini",
	"prison_royalty", "clean_slate",
]


## Sums a list of effect dictionaries and applies CAPS.
static func combine(effect_list: Array[Dictionary]) -> Dictionary:
	var out := {}
	for effects in effect_list:
		for key: String in effects:
			if key in FLAG_KEYS:
				out[key] = out.get(key, false) or bool(effects[key])
			elif NESTED_KEYS.has(key):
				var sums: Dictionary = out.get(key, {})
				var values: Dictionary = effects[key]
				for name: String in values:
					sums[name] = float(sums.get(name, 0.0)) + float(values[name])
				out[key] = sums
			else:
				out[key] = float(out.get(key, 0.0)) + float(effects[key])
	return _capped(out)


## Problems with one node's effects (unknown keys or names, wrong value types).
static func validate(effects: Variant) -> Array[String]:
	var problems: Array[String] = []
	if typeof(effects) != TYPE_DICTIONARY:
		problems.append("effects must be an object")
		return problems
	var d: Dictionary = effects
	for key: String in d:
		if key in FLAG_KEYS:
			if typeof(d[key]) != TYPE_BOOL:
				problems.append("%s must be true or false" % key)
		elif NESTED_KEYS.has(key):
			if typeof(d[key]) != TYPE_DICTIONARY:
				problems.append("%s must be an object" % key)
				continue
			var values: Dictionary = d[key]
			var allowed: Array = NESTED_KEYS[key]
			for name: String in values:
				if name not in allowed:
					problems.append("%s: unknown name '%s'" % [key, name])
				elif typeof(values[name]) not in [TYPE_INT, TYPE_FLOAT] or float(values[name]) <= 0:
					problems.append("%s.%s must be a positive number" % [key, name])
		elif CAPS.has(key):
			if typeof(d[key]) not in [TYPE_INT, TYPE_FLOAT] or float(d[key]) <= 0:
				problems.append("%s must be a positive number" % key)
		else:
			problems.append("unknown effect '%s'" % key)
	return problems


static func number(bonuses: Dictionary, key: String) -> float:
	return float(bonuses.get(key, 0.0))


static func whole(bonuses: Dictionary, key: String) -> int:
	return int(bonuses.get(key, 0))


static func nested(bonuses: Dictionary, key: String, name: String) -> float:
	var values: Dictionary = bonuses.get(key, {})
	return float(values.get(name, 0.0))


static func flag(bonuses: Dictionary, key: String) -> bool:
	return bool(bonuses.get(key, false))


## Multiplier for attribute XP from a source ("study" or "work"); "all" applies to every source.
static func xp_multiplier(bonuses: Dictionary, source: String = "") -> float:
	var extra := nested(bonuses, "xp_bonus", "all")
	if not source.is_empty():
		extra += nested(bonuses, "xp_bonus", source)
	return 1.0 + extra


static func _capped(sums: Dictionary) -> Dictionary:
	var out := {}
	for key: String in sums:
		if key in FLAG_KEYS:
			if sums[key]:
				out[key] = true
		elif NESTED_KEYS.has(key):
			var values: Dictionary = sums[key]
			var capped := {}
			for name: String in values:
				capped[name] = _cap_value(key, float(values[name]))
			out[key] = capped
		else:
			out[key] = _cap_value(key, float(sums[key]))
	return out


static func _cap_value(key: String, value: float) -> Variant:
	var limited := minf(value, float(CAPS[key]))
	return roundi(limited) if key in INT_KEYS else limited
