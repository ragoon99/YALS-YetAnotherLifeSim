class_name FleaMarket
extends RefCounted
## Zoya's box at the flea market, once a year: five things, one at a time. What I put back is gone,
## and one of them comes home with me. About half are copies, which nothing here gives away.
## The box is in Collection: box, box_at and box_age.

const THINGS := 5
const PRICE_MIN := 0.05  # of what such a thing is usually worth
const PRICE_MAX := 0.13
const LEAST := 5
const LUCKY := 3.0  # how special the one is that Lucky Find puts here
const YOUNG_MOST := 1500  # what the dearest thing a child finds here is usually worth


## A new box for this year.
static func fill(state: GameState, assets: Assets) -> void:
	var c := state.finances.collection
	var data := assets.valuables
	c.box.clear()
	c.box_at = 0
	c.box_age = state.player.age
	if state.player.age < Collecting.MIN_AGE:
		return
	var from: Array[String] = []
	for def in data.flea:
		var id := String(def["piece"])
		if not c.is_taken(id) and is_for_me(state, assets, id):
			from.append(id)
	while c.box.size() < THINGS and not from.is_empty():
		var id := String(c.choose(from))
		from.erase(id)
		var thing := Collecting.find(c, id)
		thing["fake"] = c.chance(Copies.COPY_CHANCE)
		var usual := float(data.piece(id)["value"]) * c.levels(data.piece(id)["kind"])[-1]
		thing["paid"] = maxi(LEAST, Auction.rounded(usual * c.between(PRICE_MIN, PRICE_MAX)))
		c.box.append(thing)
	if not c.box.is_empty() and Perks.has(state, "lucky_find"):
		(c.choose(c.box) as Dictionary).merge({"fake": false, "luck": LUCKY,
				"condition": Collection.Condition.MINT}, true)


## A child may find more here than the dealer sells to one: it's cheap, and may well be a copy.
static func is_for_me(state: GameState, assets: Assets, id: String) -> bool:
	return Collecting.is_for_me(state, assets, id) or (assets.valuables.kind_of(id).has("young")
			and int(assets.valuables.piece(id)["value"]) <= YOUNG_MOST)


## The box came in empty, because everything Zoya could have is mine or somewhere else for sale.
static func has_nothing_new(state: GameState) -> bool:
	return state.finances.collection.box.is_empty() and state.finances.collection.box_at == 0


static func is_open(state: GameState) -> bool:
	var c := state.finances.collection
	return Collecting.can_collect(state) and c.box_at < c.box.size()


## Puts back what I'm holding, for good.
static func dig(state: GameState) -> void:
	if is_open(state):
		state.finances.collection.box_at += 1


## Pays for what I'm holding. Returns what to log, "" if I can't.
static func take(state: GameState, assets: Assets) -> String:
	var c := state.finances.collection
	if not is_open(state):
		return ""
	var thing := c.box[c.box_at]
	var price := int(thing["paid"])
	if state.player.money < price:
		return ""
	c.box.clear()
	c.box_at = THINGS  # not 0, which is a box that came in empty
	Collecting.take(state, assets, thing, price, "flea")
	return TextFormat.line("I found this at the flea market for %s: %s.") % [
			TextFormat.money(price), assets.valuables.name_of(thing["id"])]


## What I'm holding: {"id", "name", "sub", "line", "price", "short_by" (0 = I can pay), "at"
## (from 0), "of", "prices" (of the whole box), "says", "bank"}. {} when the box is gone.
static func view(state: GameState, assets: Assets) -> Dictionary:
	var c := state.finances.collection
	var data := assets.valuables
	if not is_open(state):
		return {}
	var thing := c.box[c.box_at]
	var id := String(thing["id"])
	return {
		"id": id,
		"name": data.name_of(id),
		"sub": Collecting.sub_text(data, id, thing),
		"line": Valuables.find_line(data.flea, id, "line"),
		"price": int(thing["paid"]),
		"short_by": maxi(0, int(thing["paid"]) - state.player.money),
		"prices": c.box.map(func(one: Dictionary) -> int: return int(one["paid"])),
		"at": c.box_at,
		"of": c.box.size(),
		"says": Collecting.dealer_line(state, data.zoya),
		"bank": state.player.money,
	}
