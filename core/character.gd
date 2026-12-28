class_name LifeCharacter
extends RefCounted
## A person: the player or an NPC. Plain data plus clamped stat/attribute setters.

## What Fitness was made of up to 0.20.0.
const BEFORE_FITNESS: Array[String] = ["strength", "agility", "endurance"]

var id: int = 0
var first_name: String = ""
var last_name: String = ""
var gender: String = ""
var age: int = 0
var alive: bool = true
var country: String = ""
var money: int = 0
var stats: Dictionary = {}
var attributes: Dictionary = {}
var potentials: Dictionary = {}  # genetic ceiling per attribute; drives growth rate
## XP carried between whole points, in thousandths (ints save to JSON exactly; floats don't).
var attr_progress: Dictionary = {}
var traits: Array[String] = []
var flags: Dictionary = {}
var look: Dictionary = {}  # see Looks
var outfit: Dictionary = {}  # the player's, see Outfit


func _init() -> void:
	for s in LifeConst.BASIC_STATS:
		stats[s] = 50
	for a in LifeConst.ATTRIBUTES:
		attributes[a] = 10
		potentials[a] = 50
		attr_progress[a] = 0


## Free things are always within reach, even in debt.
func can_pay(amount: int) -> bool:
	return amount <= 0 or amount <= money


func full_name() -> String:
	return ("%s %s" % [first_name, last_name]).strip_edges()


func get_stat(key: String) -> int:
	assert(stats.has(key), "unknown stat: " + key)
	return stats[key]


func set_stat(key: String, value: int) -> void:
	assert(stats.has(key), "unknown stat: " + key)
	stats[key] = clampi(value, LifeConst.STAT_MIN, LifeConst.STAT_MAX)


func add_stat(key: String, delta: int) -> void:
	set_stat(key, get_stat(key) + delta)


func get_attr(key: String) -> int:
	assert(attributes.has(key), "unknown attribute: " + key)
	return attributes[key]


func set_attr(key: String, value: int) -> void:
	assert(attributes.has(key), "unknown attribute: " + key)
	attributes[key] = clampi(value, LifeConst.STAT_MIN, LifeConst.STAT_MAX)


func add_attr(key: String, delta: int) -> void:
	set_attr(key, get_attr(key) + delta)


func has_flag(key: String) -> bool:
	return flags.has(key)


func to_dict() -> Dictionary:
	return {
		"id": id, "first_name": first_name, "last_name": last_name, "gender": gender,
		"age": age, "alive": alive, "country": country, "money": money,
		"stats": stats.duplicate(), "attributes": attributes.duplicate(),
		"potentials": potentials.duplicate(), "attr_progress": attr_progress.duplicate(),
		"traits": traits.duplicate(), "flags": flags.duplicate(true),
		"look": look.duplicate(), "outfit": outfit.duplicate(),
	}


# JSON turns ints into floats, so numeric fields are cast back to int here.
static func from_dict(d: Dictionary) -> LifeCharacter:
	var c := LifeCharacter.new()
	c.id = int(d.get("id", 0))
	c.first_name = d.get("first_name", "")
	c.last_name = d.get("last_name", "")
	c.gender = d.get("gender", "")
	c.age = int(d.get("age", 0))
	c.alive = d.get("alive", true)
	c.country = d.get("country", "")
	c.money = int(d.get("money", 0))
	c.stats.merge(DataLoader.int_values(d.get("stats", {})), true)
	c.attributes.merge(from_saved(d.get("attributes", {})), true)
	c.potentials.merge(from_saved(d.get("potentials", {}), true), true)
	c.attr_progress.merge(from_saved(d.get("attr_progress", {})), true)
	var saved_traits: Array = d.get("traits", [])
	for t: Variant in saved_traits:
		c.traits.append(String(t))
	var saved_flags: Dictionary = d.get("flags", {})
	c.flags = saved_flags.duplicate(true)
	c.look = Looks.from_dict(d.get("look", {}))  # empty in saves from before people had looks
	c.outfit = Outfit.from_dict(d.get("outfit", {}))
	return c


## An attribute's name in a save, which may be from before Fitness.
static func saved_name(attr: String) -> String:
	return "fitness" if attr in BEFORE_FITNESS else attr


## Saved values per attribute as whole numbers. The three that became Fitness turn into the best of
## them, or into their average for potentials, where the best of three would be too kind.
static func from_saved(saved: Dictionary, average := false) -> Dictionary:
	var out := DataLoader.int_values(saved)
	var old: Array[int] = []
	for attr in BEFORE_FITNESS:
		if out.has(attr):
			old.append(int(out[attr]))
			out.erase(attr)
	if not old.is_empty() and not out.has("fitness"):
		var total := 0
		for value in old:
			total += value
		out["fitness"] = roundi(total / float(old.size())) if average else int(old.max())
	return out
