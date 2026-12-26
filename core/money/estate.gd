class_name Estate
extends RefCounted
## Net worth, and who inherits at death (see Will for what I decided).

const SPOUSE_SHARE := 50  # percent, when there are also children


## Money + home and rental property equity + car equity + investments + item resale + the
## collection − student debt − the personal loan. Items and the collection count only when the
## asset catalog is given. without: ids of pieces to leave out.
static func net_worth(state: GameState, asset_data: Assets = null, without := {}) -> int:
	var total := state.player.money - state.debt - state.finances.loan \
			+ state.finances.investment_total()
	for home in FinanceSystem.owned_homes(state):
		total += home.value - home.mortgage
	for car in state.cars:
		total += car.value - car.loan
	if asset_data != null:
		for id in state.finances.items:
			total += item_resale(asset_data, id)
		total += Collecting.total(state, asset_data, without)
	return total


static func item_resale(asset_data: Assets, item_id: String) -> int:
	var def := asset_data.item(item_id)
	return roundi(float(def.get("price", 0)) * float(def.get("resale", 0.0)))


## Who gets what I leave: [{"id": int (person id, 0 = the state), "name": String, "kind": String,
## "amount": int (money), "things": ids of my pieces, the dearest first}]. My things go first and
## aren't part of the money. Of that the will takes its share; the rest follows the default split
## (spouse 50% and children the rest; else parents; else siblings; else "the state").
static func heirs(state: GameState, asset_data: Assets = null) -> Array[Dictionary]:
	var things := Will.things(state, asset_data)
	var estate := net_worth(state, asset_data, things)
	var out: Array[Dictionary] = []
	if estate > 0:
		out = _money_heirs(state, estate)
	var ids := things.keys()
	ids.sort_custom(func(a: String, b: String) -> bool:
		var first := Collecting.worth_of(state, asset_data, a)
		var second := Collecting.worth_of(state, asset_data, b)
		return first > second if first != second else a < b)
	for id: String in ids:
		var at := out.find_custom(func(heir: Dictionary) -> bool: return heir["id"] == things[id])
		if at < 0:
			at = out.size()
			out.append(_heir(state.find_relation(int(things[id])), 0))
		(out[at]["things"] as Array).append(id)
	return out


static func _money_heirs(state: GameState, estate: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var shares: Array[Dictionary] = []
	var given := 0
	for entry in Will.entries(state):
		var amount := estate * int(entry["percent"]) / 100
		shares.append({"relation": entry["relation"], "amount": amount})
		given += amount
	if estate > given:
		shares.append_array(default_shares(state, estate - given))
	var by_key := {}  # person id (0 = the state) -> index in out
	for share in shares:
		var r: Relationship = share["relation"]
		var key := r.person.id if r != null else 0
		if by_key.has(key):
			out[by_key[key]]["amount"] += int(share["amount"])
			continue
		by_key[key] = out.size()
		out.append(_heir(r, int(share["amount"])))
	return out


# r: null for the state.
static func _heir(r: Relationship, amount: int) -> Dictionary:
	return {
		"id": r.person.id if r != null else 0,
		"name": r.person.full_name() if r != null else TextFormat.line("The state"),
		"kind": r.kind if r != null else "state",
		"title": r.title() if r != null else "",
		"person": r.person if r != null else null,
		"amount": amount,
		"things": [],
	}


## The default split of an amount: [{"relation": Relationship or null (the state), "amount": int}].
static func default_shares(state: GameState, amount: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var spouses := state.living(["spouse"])
	var kids := state.living(["child"])
	if not spouses.is_empty() or not kids.is_empty():
		var spouse_amount := 0
		if not spouses.is_empty():
			spouse_amount = amount if kids.is_empty() else amount * SPOUSE_SHARE / 100
			out.append({"relation": spouses[0], "amount": spouse_amount})
		_split_equally(out, kids, amount - spouse_amount)
		return out
	var parents := state.living(["mother", "father"])
	if not parents.is_empty():
		_split_equally(out, parents, amount)
		return out
	var siblings := state.living(["sibling"])
	if not siblings.is_empty():
		_split_equally(out, siblings, amount)
		return out
	out.append({"relation": null, "amount": amount})
	return out


# Equal shares; the first person gets the rounding remainder.
static func _split_equally(out: Array[Dictionary], group: Array[Relationship], amount: int) -> void:
	if group.is_empty() or amount <= 0:
		return
	var each := amount / group.size()
	for i in group.size():
		# The first heir also gets the rounding remainder.
		var remainder := amount - each * group.size() if i == 0 else 0
		out.append({"relation": group[i], "amount": each + remainder})
