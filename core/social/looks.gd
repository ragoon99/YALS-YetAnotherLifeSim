class_name Looks
extends RefCounted
## How somebody looks for life: {"skin": index into SKINS' shades, "hair": one of HAIRS, "curl":
## 0 straight, 1 wavy, 2 coily, "cut"}. Strangers fit the country they are met in
## (data/looks.json), children take after their parents (FamilyLooks). Uses its own dice, so a
## life's story doesn't depend on it. Kept light: the menu shows people before the game has loaded.

const PATH := "res://data/looks.json"
const SKINS := 5  # fair to deep
## In the order of the shares in looks.json.
const HAIRS: Array[String] = ["brown", "black", "ginger", "blonde", "dark"]
## What others wear, per curl.
const WORN := {
	"female": [["bob", "long", "bun", "long"], ["waves", "bob", "long", "bun"],
			["curls", "braids", "afro", "braids"]],
	"male": [["short", "short", "crop"], ["short", "short", "curls"],
			["crop", "crop", "curls", "afro"]],
}
## Cuts that come with a kind of hair; a crop works with any.
const CURLS := {"bob": 0, "long": 0, "short": 0, "bun": 0, "waves": 1, "curls": 2, "braids": 2,
		"afro": 2}

static var _data := {}


## The look they were given, or for people without one a look that stays the same.
static func of(person: LifeCharacter) -> Dictionary:
	return person.look if not person.look.is_empty() else met(person, person.country)


## A look for a stranger met in that country ("" = anywhere).
static func met(person: LifeCharacter, country: String) -> Dictionary:
	return pick(country, person.gender, seed_of(person))


static func seed_of(person: LifeCharacter) -> int:
	return hash([person.id, person.first_name, person.last_name])


static func pick(country: String, gender: String, seed_value: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var mix := _mix(country, rng)
	var curl := _roll(rng, mix["curl"])
	var worn: Array = (WORN[known(gender)] as Array)[curl]
	return {
		"skin": _roll(rng, mix["skin"]),
		"hair": HAIRS[_roll(rng, mix["hair"])],
		"curl": curl,
		"cut": worn[rng.randi() % worn.size()],
	}


## A look read from a save or the custom life form, {} if something isn't right with it.
static func from_dict(d: Dictionary) -> Dictionary:
	var look := {"skin": int(d.get("skin", -1)), "hair": String(d.get("hair", "")),
			"curl": int(d.get("curl", -1)), "cut": String(d.get("cut", ""))}
	var is_cut: bool = look["cut"] == "crop" or CURLS.has(look["cut"])
	if not is_cut or look["hair"] not in HAIRS or look["skin"] not in range(SKINS) \
			or look["curl"] not in range(3):
		return {}
	return look


## Which of the two sets of cuts somebody chooses from.
static func known(gender: String) -> String:
	return gender if WORN.has(gender) else "male"


static func _mix(country: String, rng: RandomNumberGenerator) -> Dictionary:
	if _data.is_empty():
		_data = JsonFile.read_json(PATH)
	var countries: Dictionary = _data["countries"]
	if not countries.has(country):
		var ids := countries.keys()
		country = ids[rng.randi() % ids.size()]
	var shares: Dictionary = countries[country]
	var picked: String = shares.keys()[_roll(rng, shares.values())]
	return (_data["mixes"] as Dictionary)[picked]


static func _roll(rng: RandomNumberGenerator, shares: Array) -> int:
	return rng.rand_weighted(PackedFloat32Array(shares))
