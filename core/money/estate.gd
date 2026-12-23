class_name Estate
extends RefCounted
## Net worth, the will, and who inherits at death.

const WILL_PERCENTS: Array[int] = [0, 25, 50, 100]
const SPOUSE_SHARE := 50  # percent, when there are also children


## Money + home and rental property equity + car equity + investments + item resale + the
## collection − student debt − the personal loan. Items and the collection count only when the
## asset catalog is given.
static func net_worth(state: GameState, asset_data: Assets = null) -> int:
	var total := state.player.money - state.debt - state.finances.loan \
			+ state.finances.investment_total()
	for home in FinanceSystem.owned_homes(state):
		total += home.value - home.mortgage
	for car in state.cars:
		total += car.value - car.loan
	if asset_data != null:
		for id in state.finances.items:
			total += item_resale(asset_data, id)
		total += Collecting.total(state, asset_data)
	return total


static func item_resale(asset_data: Assets, item_id: String) -> int:
	var def := asset_data.item(item_id)
	return roundi(float(def.get("price", 0)) * float(def.get("resale", 0.0)))


## Living relations named in the will: [{"relation": Relationship, "percent": int}].
static func will_entries(state: GameState) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for key: String in state.finances.will:
		var r := state.find_relation(key.to_int())
		if r != null and r.is_alive() and int(state.finances.will[key]) > 0:
			out.append({"relation": r, "percent": int(state.finances.will[key])})
	return out


## Sets a person's share of the will (0 removes them). Returns false if the total would pass 100%.
static func set_will(state: GameState, person_id: int, percent: int) -> bool:
	var will := state.finances.will
	var key := str(person_id)
	var others := state.finances.will_total() - int(will.get(key, 0))
	if percent < 0 or others + percent > 100:
		return false
	if percent == 0:
		will.erase(key)
	else:
		will[key] = percent
	return true


## Who gets a positive estate: [{"id": int (person id, 0 = the state), "name": String,
## "kind": String, "amount": int}].
## The will goes first; the rest follows the default split (spouse 50% and children
## the rest; else parents; else siblings; else "the state").
static func heirs(state: GameState, asset_data: Assets = null) -> Array[Dictionary]:
	var estate := net_worth(state, asset_data)
	var out: Array[Dictionary] = []
	if estate <= 0:
		return out
	var shares: Array[Dictionary] = []
	var given := 0
	for entry in will_entries(state):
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
		out.append({
			"id": key,
			"name": r.person.full_name() if r != null else TextFormat.line("The state"),
			"kind": r.kind if r != null else "state",
			"amount": int(share["amount"]),
		})
	return out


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
