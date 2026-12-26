class_name Heirlooms
extends RefCounted
## Pieces that stay in the family: each generation makes one worth more, and it remembers who had
## it. A piece's "owners", oldest first: {"name", "gender", "from" and "to" (years, from 0 = not
## known), "how": where they got it}.

const PERCENT := 10  # per generation
const RATE := PERCENT / 100.0
const MOST := 0.5
const NEVER := 0  # a year nobody remembers


static func is_one(piece: Dictionary) -> bool:
	return not (piece["owners"] as Array).is_empty()


static func factor(piece: Dictionary) -> float:
	return 1.0 + minf(MOST, (piece["owners"] as Array).size() * RATE)


## The piece as a child of the finished life `old` gets it.
static func pass_on(old: GameState, piece: Dictionary, heir_age: int) -> Dictionary:
	var out := piece.duplicate(true)
	var owners: Array = out["owners"]
	owners.append({"name": old.player.first_name, "gender": old.player.gender,
			"from": since(old, piece), "to": old.year, "how": out["how"]})
	out.merge({"paid": 0, "got": heir_age, "how": "heir"}, true)
	out.erase("giver")  # somebody from the old life
	return out


## Puts what was left to an heir on their shelves, when their life begins. The market starts anew,
## so a piece's own luck makes up for it: it's worth as much as before, and a little more for the
## family (see factor).
static func move_in(old: GameState, state: GameState, ids: Array[String]) -> void:
	if ids.is_empty() or old.assets == null:
		return
	var data := old.assets.valuables
	var before := old.finances.collection
	var c := state.finances.collection
	Collecting.open(state, old.assets, func() -> void:
		for id in ids:
			var piece := pass_on(old, before.pieces[id], state.player.age)
			var kind_id := String(data.piece(id)["kind"])
			piece["luck"] = float(piece["luck"]) * before.levels(kind_id)[-1] / c.levels(kind_id)[-1]
			c.pieces[id] = piece)
	for kind in data.kinds:
		if Collecting.is_full(c, data, kind["id"]):
			c.full_sets[kind["id"]] = state.player.age
	c.left = {"ids": ids.duplicate(), "gender": old.player.gender, "seen": false}


## The year I got a piece.
static func since(state: GameState, piece: Dictionary) -> int:
	return NEVER if int(piece["got"]) < 0 else state.year - state.player.age + int(piece["got"])


## The year the first of the family got it, NEVER if that isn't known.
static func family_since(state: GameState, piece: Dictionary) -> int:
	return int(piece["owners"][0]["from"]) if is_one(piece) else since(state, piece)


## Who had a piece, me last: {"who", "person": how they looked, "years", "line", "back": generations
## ago}.
static func story(state: GameState, data: Valuables, id: String) -> Array[Dictionary]:
	var piece: Dictionary = state.finances.collection.pieces[id]
	var out: Array[Dictionary] = []
	var owners: Array = piece["owners"]
	for i in owners.size():
		var owner: Dictionary = owners[i]
		var from := int(owner["from"])
		out.append({
			"who": title(owner["name"], owner["gender"], owners.size() - i),
			"person": _looks(state, owner["name"], owner["gender"], owners.size() - i),
			"years": TextFormat.line("until %d") % int(owner["to"]) if from == NEVER
					else "%d–%d" % [from, int(owner["to"])],
			"line": data.owner_line(owner["how"], hash(id + String(owner["name"]))),
			"back": owners.size() - i,
		})
	out.append({
		"who": TextFormat.line("Me"),
		"person": state.player,
		"years": TextFormat.line("since %d") % since(state, piece),
		"line": data.owner_line("me", hash(id)),
		"back": 0,
	})
	return out


## What was left to me, for the card at the start of this life: {"icons" (up to a shelf full),
## "count", "title", "note", "facts": [[name, worth]]}. {} once I've seen it.
static func left_view(state: GameState, assets: Assets) -> Dictionary:
	var c := state.finances.collection
	if c.left.is_empty() or c.left["seen"]:
		return {}
	var ids: Array[String] = []
	for id: String in c.left["ids"]:
		if c.has(id):
			ids.append(id)
	if ids.is_empty():
		return {}
	var data := assets.valuables
	var worth := {}
	for id in ids:
		worth[id] = Collecting.worth_of(state, assets, id)
	ids.sort_custom(func(a: String, b: String) -> bool:
		return worth[a] > worth[b] if worth[a] != worth[b] else a < b)
	var first: Array[String] = [ids[0]]
	var name := data.name_of(ids[0])
	for kind in data.kinds:
		if Collecting.is_full(c, data, kind["id"]) and data.set_of(kind["id"]).all(
				func(id: String) -> bool: return id in ids):
			first = data.set_of(kind["id"])
			name = TextFormat.line("%s, a full set") % TextFormat.line(String(kind["set"]))
			break
	var rest := ids.filter(func(id: String) -> bool: return not id in first)
	var sum := func(list: Array) -> String: return TextFormat.money(list.reduce(
			func(total: int, id: String) -> int: return total + int(worth[id]), 0))
	var facts: Array[Array] = [[name, sum.call(first)]]
	if not rest.is_empty():
		facts.append([TextFormat.line("1 more piece") if rest.size() == 1
				else TextFormat.line("%d more pieces") % rest.size(), sum.call(rest)])
	var female: bool = c.left["gender"] == "female"
	var title := (TextFormat.line("Mum left me something") if female
			else TextFormat.line("Dad left me something")) if ids.size() == 1 \
			else (TextFormat.line("Mum left me %d things") if female
			else TextFormat.line("Dad left me %d things")) % ids.size()
	return {"icons": (first + rest).slice(0, Valuables.SET_SIZE), "count": ids.size(),
			"title": title, "facts": facts,
			"note": Collecting.dealer_line(state, data.notes)}


# Nobody kept a picture, but the family knows roughly how old they looked.
static func _looks(state: GameState, name: String, gender: String, back: int) -> LifeCharacter:
	var person := LifeCharacter.new()
	person.first_name = name
	person.gender = gender
	person.age = 50 if back == 1 else 75
	person.look = FamilyLooks.ancestor(state, name, gender, back)
	return person


## "Mum", "Gran Vera", "Great-gran Vera": what I call somebody so many generations back.
static func title(name: String, gender: String, back: int) -> String:
	var female := gender == "female"
	if back == 1:
		return TextFormat.line("Mum") if female else TextFormat.line("Dad")
	if back == 2:
		return (TextFormat.line("Gran %s") if female else TextFormat.line("Grandad %s")) % name
	return (TextFormat.line("Great-gran %s") if female
			else TextFormat.line("Great-grandad %s")) % name
