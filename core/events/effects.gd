class_name Effects
extends RefCounted
## Applies effect lists from event data to the game state.
## Each effect is a one-key-type dictionary, e.g.:
##   {"stat": "happiness", "add": 5}   {"attr": "logic", "add": 2}
##   {"xp": "strength", "amount": 3}   {"money": -200}
##   {"flag": "broke_arm"}             {"unflag": "broke_arm"}
##   {"trait": "hothead"}              {"log": "You moved to {city}."}
##   {"die": "a vending machine accident"}

const KINDS: PackedStringArray = ["stat", "attr", "xp", "money", "flag", "unflag", "trait", "log", "die"]


static func apply_all(state: GameState, effects: Array) -> void:
	for effect: Dictionary in effects:
		apply(state, effect)


static func apply(state: GameState, effect: Dictionary) -> void:
	var p := state.player
	var kind := _kind(effect)
	match kind:
		"stat":
			p.add_stat(effect["stat"], int(effect.get("add", 0)))
		"attr":
			p.add_attr(effect["attr"], int(effect.get("add", 0)))
		"xp":
			Attributes.add_xp(p, effect["xp"], float(effect.get("amount", 0)))
		"money":
			p.money += int(effect["money"])
		"flag":
			p.flags[effect["flag"]] = true
		"unflag":
			p.flags.erase(effect["unflag"])
		"trait":
			if effect["trait"] not in p.traits:
				p.traits.append(effect["trait"])
		"log":
			state.log_entry(TextFormat.format(state, effect["log"]))
		"die":
			p.alive = false
			p.flags["death_cause"] = effect["die"]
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
			if typeof(effect["money"]) not in [TYPE_INT, TYPE_FLOAT]:
				return "money must be a number"
	return ""


static func _kind(effect: Dictionary) -> String:
	for k: String in KINDS:
		if effect.has(k):
			return k
	return ""
