class_name WillView
extends RefCounted
## What the sheets about my will show (see Will for the rules, WillSheets for the sheets).


const NOTIONAL := 1000  # split to see who my heirs are, whatever I have


## The whole will: {"money": {"note", "title", "sub", "value", "who": who gets it},
## "things": the same, {} when I have none, "gifts": [{"id", "icon", "name", "sub", "to"}]}.
static func overview(state: GameState, assets: Assets) -> Dictionary:
	return {
		"money": money_row(state, assets),
		"things": things_row(state, assets),
		"gifts": gifts(state, assets),
	}


## "About ₽148,800", what's left of my money after the things I leave.
static func money_text(state: GameState, assets: Assets) -> String:
	var estate := _estate(state, assets)
	return TextFormat.line("About %s") % TextFormat.money(estate) if estate > 0 \
			else TextFormat.line("Nothing but debts") if estate < 0 \
			else TextFormat.line("Nothing yet")


static func money_row(state: GameState, assets: Assets) -> Dictionary:
	var out := {"note": money_text(state, assets), "value": ""}
	var given := Will.entries(state)
	match Will.money_mode(state):
		Will.Mode.ONE:
			out.merge(_one(given[0]["relation"] as Relationship))
		Will.Mode.SHARES:
			var names: Array[String] = []
			for entry in given:
				names.append("%s %d%%" % [(entry["relation"] as Relationship).person.first_name,
						int(entry["percent"])])
			out.merge({"title": TextFormat.line("My own shares"), "sub": ", ".join(names), "who": []})
		_:
			out.merge(family(state, assets), true)
			out["title"] = TextFormat.line("My family, as usual")
	return out


## {"sub": who that is, "value": what each gets ("" if it differs), "who": [LifeCharacter]}.
static func family(state: GameState, assets: Assets) -> Dictionary:
	var estate := maxi(0, _estate(state, assets))
	var shares := Estate.default_shares(state, maxi(NOTIONAL, estate))  # who it is, even when broke
	var who: Array[LifeCharacter] = []
	var even := true
	for share in shares:
		var r := share["relation"] as Relationship
		if r != null:
			who.append(r.person)
		even = even and absi(int(share["amount"]) - int(shares[0]["amount"])) < shares.size()
	var sub := TextFormat.line("There's nobody. The state would get it")
	if not who.is_empty():
		var first := (shares[0]["relation"] as Relationship)
		var others := who.size() - 1
		if others == 0:
			sub = "%s, %s" % [first.person.first_name, first.title()]
		elif first.kind == "spouse":
			sub = TextFormat.line("Half to %s, the rest to my child") % first.person.first_name \
					if others == 1 else TextFormat.line("Half to %s, the rest to my %d children") \
					% [first.person.first_name, others]
		else:
			sub = {
				"child": TextFormat.line("My %d children, equally"),
				"sibling": TextFormat.line("My %d brothers and sisters, equally"),
			}.get(first.kind, TextFormat.line("My %d parents, equally")) % who.size()
	var value := ""
	if estate > 0 and even and not who.is_empty():
		value = TextFormat.money(int(shares[-1]["amount"]))
		if who.size() > 1:
			value = TextFormat.line("%s each") % value
	return {"sub": sub, "value": value, "who": who}


## {} when I have no things.
static func things_row(state: GameState, assets: Assets) -> Dictionary:
	var section := Collecting.section_view(state, assets)
	if section.is_empty() or int(section["count"]) == 0:
		return {}
	var out := {"note": things_text(section), "value": "", "who": []}
	var mode := state.finances.will_things
	var kids := state.living(["child"])
	if mode == Will.FAIR and not kids.is_empty():
		out.merge({"title": TextFormat.line("Shared out fairly"), "sub": fair_text(kids.size()),
				"who": kids.map(func(r: Relationship) -> LifeCharacter: return r.person)}, true)
	elif mode.is_valid_int() and Will.person(state, mode.to_int()) != null:
		out.merge(_one(Will.person(state, mode.to_int())), true)
	else:
		out.merge({"title": TextFormat.line("Sell everything"),
				"sub": TextFormat.line("The money joins the rest of my money")}, true)
	return out


static func things_text(section: Dictionary) -> String:
	var count := int(section["count"])
	return "%s, %s" % [TextFormat.line("1 piece") if count == 1
			else TextFormat.line("%d pieces") % count, section["worth"]]


static func fair_text(children: int) -> String:
	return TextFormat.line("To my only child") if children == 1 else TextFormat.line(
			"Between my %d children. Sets stay together") % children


## Special gifts, a set given away as a whole in one row.
static func gifts(state: GameState, assets: Assets) -> Array[Dictionary]:
	var given := state.finances.gifts
	var out: Array[Dictionary] = []
	var seen := {}
	for id: String in given:
		var r := Will.person(state, int(given[id]))
		if seen.has(id) or r == null or not state.finances.collection.has(id):
			continue
		var group := Will.goes_with(state, assets, id)
		if group.all(func(one: String) -> bool:
				return int(given.get(one, 0)) == int(given[id])):
			for one in group:
				seen[one] = true
		else:
			group = [id]
		out.append(thing(state, assets, id, group.size() > 1).merged({"to": r.person}))
	return out


## A piece, or the whole set it belongs to: {"id", "icon", "name", "sub"}.
static func thing(state: GameState, assets: Assets, id: String, whole: bool) -> Dictionary:
	var c := state.finances.collection
	if whole:
		return {"id": id, "icon": id, "name": TextFormat.line(String(
				assets.valuables.kind_of(id)["set"])), "sub": TextFormat.line("A full set")}
	var piece: Dictionary = c.pieces[id]
	var year := Heirlooms.family_since(state, piece)
	return {"id": id, "icon": id, "name": assets.valuables.name_of(id),
			"sub": TextFormat.line("In the family since %d") % year
			if Heirlooms.is_one(piece) and year != Heirlooms.NEVER
			else String(Collecting.row(state, assets, id)["value"])}


## Piece id -> the first name of who gets it as a special gift.
static func gift_names(state: GameState) -> Dictionary:
	var out := {}
	for id: String in state.finances.gifts:
		var r := Will.person(state, int(state.finances.gifts[id]))
		if r != null:
			out[id] = r.person.first_name
	return out


## Who can get something: {"children", "others": [{"id", "person", "sub"}]}, children oldest first.
static func people(state: GameState, assets: Assets) -> Dictionary:
	var gets := {}
	for gift in gifts(state, assets):
		var to := (gift["to"] as LifeCharacter).id
		if not gets.has(to):
			gets[to] = gift["name"]
	var children: Array[Dictionary] = []
	var others: Array[Dictionary] = []
	var family_first := Will.people(state)
	family_first.sort_custom(func(a: Relationship, b: Relationship) -> bool:
		if a.is_family() != b.is_family():
			return a.is_family()
		if a.person.age != b.person.age and a.kind == "child" and b.kind == "child":
			return a.person.age > b.person.age
		return (a.closeness > b.closeness if a.closeness != b.closeness
				else a.person.id < b.person.id))
	for r in family_first:
		var sub := "%s, %d" % [r.title(), r.person.age]
		if gets.has(r.person.id):
			sub += " · " + TextFormat.line("gets: %s") % gets[r.person.id]
		var entry := {"id": r.person.id, "person": r.person, "sub": sub}
		if r.kind == "child":
			children.append(entry)
		else:
			others.append(entry)
	return {"children": children, "others": others}


## My own shares: {"estate" (money), "rows": [{"id", "person", "percent"}]}: my usual heirs and
## whoever already has a share.
static func shares(state: GameState, assets: Assets) -> Dictionary:
	var rows: Array[Dictionary] = []
	var seen := {}
	var given := state.finances.will
	for share in Estate.default_shares(state, NOTIONAL):
		var r := share["relation"] as Relationship
		if r != null:
			seen[r.person.id] = true
			rows.append({"id": r.person.id, "person": r.person,
					"percent": int(given.get(str(r.person.id), 0))})
	for entry in Will.entries(state):
		var person := (entry["relation"] as Relationship).person
		if not seen.has(person.id):
			rows.append({"id": person.id, "person": person, "percent": int(entry["percent"])})
	return {"estate": maxi(0, _estate(state, assets)), "rows": rows}


## For the obituary: who gets which of my things, the most things first: [{"id", "person",
## "icon", "text": "The five dragons and 6 more"}].
static func left_lines(state: GameState, assets: Assets) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for heir in Estate.heirs(state, assets):
		var ids: Array = heir["things"]
		if ids.is_empty():
			continue
		var first := String(ids[0])
		var group := Will.goes_with(state, assets, first)
		for id: String in ids:  # a whole set says more than its dearest piece
			var other := Will.goes_with(state, assets, id)
			if other.size() > group.size():
				first = id
				group = other
		if not group.all(func(one: String) -> bool: return one in ids):
			group = [first]
		var more := ids.size() - group.size()
		var name := String(thing(state, assets, first, group.size() > 1)["name"])
		out.append({"id": heir["id"], "person": state.find_relation(int(heir["id"])).person,
				"icon": first, "count": ids.size(),
				"text": TextFormat.line("%s and %d more") % [name, more] if more > 0 else name})
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return a["count"] > b["count"] if a["count"] != b["count"] else a["id"] < b["id"])
	return out


static func _one(r: Relationship) -> Dictionary:
	return {"title": TextFormat.line("Everything to %s") % r.person.first_name,
			"sub": "%s, %d" % [r.title(), r.person.age], "who": [r.person]}


static func _estate(state: GameState, assets: Assets) -> int:
	return Estate.net_worth(state, assets, Will.things(state, assets))
