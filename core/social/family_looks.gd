class_name FamilyLooks
extends RefCounted
## Looks within a family (see Looks): parents close to me, children between their parents. Also the
## looks to choose from on the custom life form.

## What the player can choose from.
const CUTS := {
	"female": ["bob", "long", "waves", "curls", "braids"],
	"male": ["short", "crop", "curls", "afro", "long"],
}
const _FROM_DARK: Array[String] = ["black", "dark", "brown", "ginger", "blonde"]
const _DARKER_WINS := 0.65
## For somebody with this skin or hair: their mother's and father's.
const _PARENT_SKINS := [[0, 0], [1, 0], [2, 1], [3, 4], [4, 3]]
const _PARENT_HAIRS := {"brown": ["dark", "brown"], "black": ["black", "dark"],
		"ginger": ["brown", "ginger"], "blonde": ["brown", "blonde"], "dark": ["dark", "black"]}
## A mother never has her child's cut.
const _MOTHER_CUTS := {"bob": "waves", "long": "bob", "waves": "long", "curls": "waves",
		"braids": "afro", "afro": "braids", "bun": "long"}


## A look to start the custom life form with: only cuts that can be chosen.
static func suggest(country: String, gender: String, seed_value: int) -> Dictionary:
	var look := Looks.pick(country, gender, seed_value)
	look["cut"] = cut_for(look, gender)
	return look


## Their own cut if that gender can choose it, else one that suits their hair.
static func cut_for(look: Dictionary, gender: String) -> String:
	var cuts: Array = CUTS[Looks.known(gender)]
	if look["cut"] in cuts:
		return look["cut"]
	var worn: Array = (Looks.WORN[Looks.known(gender)] as Array)[int(look["curl"])]
	return worn.filter(func(cut: String) -> bool: return cut in cuts)[0]


## Changes the cut, and the kind of hair with it.
static func with_cut(look: Dictionary, cut: String) -> Dictionary:
	var changed := look.duplicate()
	changed["cut"] = cut
	changed["curl"] = int(Looks.CURLS.get(cut, look["curl"]))
	return changed


## Somebody's [mother, father]: always the same two, close to them but never a copy.
static func parents(look: Dictionary) -> Array[Dictionary]:
	var skins: Array = _PARENT_SKINS[int(look["skin"])]
	var hairs: Array = _PARENT_HAIRS[look["hair"]]
	var curl := int(look["curl"])
	var usual: String = ["bob", "waves", "braids"][curl]
	var short := "crop" if curl == 2 else "short"
	if short == look["cut"]:
		short = "short" if short == "crop" else "crop"
	return [
		{"skin": skins[0], "hair": hairs[0], "curl": curl,
				"cut": _MOTHER_CUTS.get(look["cut"], usual)},
		{"skin": skins[1], "hair": hairs[1], "curl": curl, "cut": short},
	]


## Gives a child a look between their parents', in whichever order, but neither's cut. father: {}
## when nobody knows them.
static func inherit(person: LifeCharacter, mother: Dictionary, father: Dictionary) -> void:
	var rng := LifeRng.new(Looks.seed_of(person))
	var other := father
	if other.is_empty():
		other = Looks.pick(person.country, "male", rng.randi_range(0, 99999))
	var curl := _between(rng, mother["curl"], other["curl"])
	var hairs: Array = [mother["hair"], other["hair"]]
	hairs.sort_custom(func(a: String, b: String) -> bool:
		return _FROM_DARK.find(a) < _FROM_DARK.find(b))
	var worn: Array = (Looks.WORN[Looks.known(person.gender)] as Array)[curl]
	var is_new := func(cut: String) -> bool: return cut not in [mother["cut"], other["cut"]]
	var fresh := worn.filter(is_new)
	if fresh.is_empty():
		fresh = ["crop", "long"].filter(is_new)
	person.look = {
		"skin": _between(rng, mother["skin"], other["skin"]),
		"hair": hairs[0] if rng.chance(_DARKER_WINS) else hairs[1],
		"curl": curl,
		"cut": rng.pick(fresh),
	}


## Problems in looks.json, for the content lint. ids: every country there is.
static func validate(data: Dictionary, ids: Array) -> Array[String]:
	var problems: Array[String] = []
	var mixes: Dictionary = data.get("mixes", {})
	var sizes := {"skin": Looks.SKINS, "hair": Looks.HAIRS.size(), "curl": 3}
	for id: String in mixes:
		for key: String in sizes:
			var shares: Array = (mixes[id] as Dictionary).get(key, [])
			if shares.size() != sizes[key] or shares.any(func(s: float) -> bool: return s < 0.0) \
					or shares.max() <= 0.0:
				problems.append("mix %s: '%s' needs %d shares" % [id, key, sizes[key]])
	var countries: Dictionary = data.get("countries", {})
	for id: String in ids:
		if (countries.get(id, {}) as Dictionary).is_empty():
			problems.append("no looks for country '%s'" % id)
	for id: String in countries:
		if id not in ids:
			problems.append("unknown country '%s'" % id)
		var shares: Dictionary = countries[id]
		for mix: String in shares:
			if not mixes.has(mix) or float(shares[mix]) <= 0.0:
				problems.append("%s: bad mix '%s'" % [id, mix])
	return problems


## For saves from before people had looks.
static func fill(state: GameState) -> void:
	var me := state.player
	me.look = Looks.of(me)
	var folks := parents(me.look)
	for r in state.relations:
		var person := r.person
		match r.kind:
			"mother":
				person.look = folks[0]
			"father":
				person.look = folks[1]
			"grandmother", "grandfather":
				person.look = grandparent(state, person)
			"sibling":
				inherit(person, folks[0], folks[1])
			_:
				person.look = Looks.met(person, person.country)
	for r in state.relations:
		if r.kind == "child":
			inherit(r.person, me.look, _partner(state))
	for r in state.relations:
		if r.kind == "grandchild":
			inherit(r.person, _parent_of(state, r.person), {})


## My parent's parent: the father's side shares his name.
static func grandparent(state: GameState, person: LifeCharacter) -> Dictionary:
	var fathers := state.relations.filter(func(r: Relationship) -> bool: return r.kind == "father")
	var on_his_side := person.last_name == state.player.last_name if fathers.is_empty() \
			else person.last_name == (fathers[0] as Relationship).person.last_name
	var parent := parents(Looks.of(state.player))[1 if on_his_side else 0]
	return parents(parent)[0 if person.gender == "female" else 1]


## Somebody in my family so many generations back, whom only an heirloom remembers.
static func ancestor(state: GameState, name: String, gender: String, back: int) -> Dictionary:
	var kinds: Array[String] = ["mother", "father"]
	if back == 2:
		kinds = ["grandmother", "grandfather"]
	for r in state.relations:
		if back <= 2 and r.kind in kinds and r.person.first_name == name:
			return Looks.of(r.person)
	var look := Looks.of(state.player)
	for i in back - 1:
		look = parents(look)[1]
	return parents(look)[0 if gender == "female" else 1]


static func _partner(state: GameState) -> Dictionary:
	for r in state.relations:
		if r.kind == "spouse":
			return r.person.look
	return {}


static func _parent_of(state: GameState, child: LifeCharacter) -> Dictionary:
	for r in state.relations:
		if r.kind == "child" and r.person.last_name == child.last_name:
			return r.person.look
	return state.player.look


static func _between(rng: LifeRng, a: int, b: int) -> int:
	return rng.randi_range(mini(a, b), maxi(a, b))
