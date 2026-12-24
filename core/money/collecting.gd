class_name Collecting
extends RefCounted
## Collecting valuables: what a piece is worth, the dealer, the expert, restoring, sets, cover
## and burglars, and what the screens show. What I own is in Collection
## (state.finances.collection), the pieces in Valuables.

const MIN_AGE := 8
const ADULT_AGE := 18
const YOUNG_MAX_VALUE := 500  # the dearest usual worth a child is sold
const CONDITION_WORTH: Array[float] = [0.8, 1.0, 1.2]  # worn, good, mint
const CONDITION_NAMES: Array[String] = ["Worn", "Good", "Mint"]
const LUCK_MIN := 0.75
const LUCK_MAX := 1.35
## A guess is off by this much at most, and the range shown around it always holds the truth.
const GUESS_MIN := 0.85
const GUESS_MAX := 1.18
const RANGE := 0.22
const DEALER_ASKS := 1.15
const DEALER_PAYS := 0.75
const SET_BONUS := 0.5
const SET_HAPPINESS := 6
const SHOW_SET_FROM := 3  # pieces of a set before its gaps show
const EXPERT_SHARE := 0.01
const EXPERT_MIN := 25
const RESTORE_SHARE := 0.15
const RESTORE_MIN := 10
const WEAR_CHANCE := 0.03
const PLAY_WEAR_CHANCE := 0.25
const PLAY_HAPPINESS := 3
const COVER_SHARE := 0.01
const COVER_MIN := 20
const HOME_LIMIT := 10000  # the most the home insurance pays for a piece
const THEFT_HAPPINESS := -3
const STOCK := 5
const STOCK_IN_REACH := 4  # how many of them I could pay for
const REACH_MIN := 600
const FILL_CHANCE := 0.35  # the dealer finds a piece a nearly full set misses
const TOP_ROWS := 3  # pieces listed on the Assets tab


## Opens the market if it isn't yet. The valuables I bought in the shop before v18 become pieces;
## a second one of the same is paid out.
static func sync(state: GameState, assets: Assets) -> void:
	var data := assets.valuables
	if not data.is_ready():
		return
	var f := state.finances
	var c := f.collection
	if not c.is_open():
		c.open(data, hash("valuables" + str(state.rng.to_dict())))
		_fill_stock(state, assets)
	if c.lots_age < 0:
		Auction.fill(state, assets)
	for def in data.pieces:
		if not def.has("was"):
			continue
		var was: Dictionary = def["was"]
		var worth := float(was["price"]) * float(was["resale"])
		while String(was["item"]) in f.items:
			f.items.erase(String(was["item"]))
			if c.has(def["id"]):
				state.player.money += roundi(worth)
				continue
			c.pieces[def["id"]] = {
				"luck": worth / (float(def["value"]) * c.levels(def["kind"])[-1]),
				"guess": 1.0, "known": true, "condition": Collection.Condition.GOOD,
				"fake": false, "paid": int(was["price"]), "got": -1,
			}
			var at := c.stock_index(def["id"])
			if at >= 0:
				c.stock.remove_at(at)
			var lot := c.lot_index(def["id"])
			if lot >= 0:
				c.lots.remove_at(lot)


## A year for the collection: new prices, a little wear, and the dealer's new things.
static func year(state: GameState, assets: Assets) -> void:
	var c := state.finances.collection
	if not c.is_open():
		return
	c.move_levels(assets.valuables)
	for id: String in c.pieces:
		if c.chance(WEAR_CHANCE):
			_wear(state, assets, id)
	_fill_stock(state, assets)
	Auction.fill(state, assets)


static func can_collect(state: GameState) -> bool:
	return state.player.alive and state.player.age >= MIN_AGE \
			and state.finances.collection.is_open() and not state.legal.in_prison()


# --- what things are worth

## What a piece is really worth today, on its own.
static func true_worth(c: Collection, data: Valuables, id: String, piece: Dictionary,
		year_index := -1) -> float:
	var def := data.piece(id)
	return float(def["value"]) * float(piece["luck"]) * CONDITION_WORTH[int(piece["condition"])] \
			* c.levels(def["kind"])[year_index]


## What people think it's worth: the truth once an expert has looked.
static func worth(c: Collection, data: Valuables, id: String, piece: Dictionary,
		year_index := -1) -> int:
	var amount := true_worth(c, data, id, piece, year_index)
	return maxi(1, roundi(amount if piece["known"] else amount * float(piece["guess"])))


static func worth_of(state: GameState, assets: Assets, id: String) -> int:
	var c := state.finances.collection
	return worth(c, assets.valuables, id, c.pieces[id])


## The least and the most it could be worth, the same once it's known.
static func worth_range(amount: int, known: bool) -> Array[int]:
	if known:
		return [amount, amount]
	return [_rounded(amount * (1.0 - RANGE), false), _rounded(amount * (1.0 + RANGE), true)]


## "$900–$1,400", or the price once it's known.
static func range_text(amount: int, known: bool) -> String:
	var ends := worth_range(amount, known)
	return TextFormat.money(ends[0]) if known else _span_text(ends[0], ends[1])


## Everything I have, full sets counted as such.
static func total(state: GameState, assets: Assets) -> int:
	var c := state.finances.collection
	var sum := 0
	for id: String in c.pieces:
		sum += roundi(worth_of(state, assets, id) * _set_factor(c, assets.valuables, id))
	return sum


static func owned_of(c: Collection, data: Valuables, kind_id: String) -> Array[String]:
	return data.set_of(kind_id).filter(func(id: String) -> bool: return c.has(id))


static func is_full(c: Collection, data: Valuables, kind_id: String) -> bool:
	return owned_of(c, data, kind_id).size() == Valuables.SET_SIZE


# --- the dealer

static func offer_price(state: GameState, assets: Assets, offer: Dictionary) -> int:
	return ceili(worth(state.finances.collection, assets.valuables, offer["id"], offer)
			* DEALER_ASKS)


## Sold to me: a child only gets the cheap kinds.
static func is_for_me(state: GameState, assets: Assets, id: String) -> bool:
	return state.player.age >= ADULT_AGE or (assets.valuables.kind_of(id).has("young")
			and int(assets.valuables.piece(id)["value"]) <= YOUNG_MAX_VALUE)


static func sell_price(state: GameState, assets: Assets, id: String) -> int:
	return maxi(1, floori(worth_of(state, assets, id) * DEALER_PAYS))


static func expert_fee(state: GameState, assets: Assets, id: String) -> int:
	return maxi(EXPERT_MIN, roundi(worth_of(state, assets, id) * EXPERT_SHARE))


static func restore_cost(state: GameState, assets: Assets, id: String) -> int:
	return maxi(RESTORE_MIN, roundi(worth_of(state, assets, id) * RESTORE_SHARE))


# --- cover and burglars

## Burglars only come to a home of my own, and the cover comes on top of its insurance.
static func can_cover(state: GameState) -> bool:
	return state.home != null and state.home.is_owned() and state.home.insured


static func cover_quote(state: GameState, assets: Assets) -> int:
	return maxi(COVER_MIN, roundi(total(state, assets) * COVER_SHARE))


## What the cover costs this year.
static func cover_cost(state: GameState, assets: Assets) -> int:
	var c := state.finances.collection
	if assets == null or not c.covered or c.pieces.is_empty() or not can_cover(state):
		return 0
	return cover_quote(state, assets)


## What the insurance pays for a piece worth this much.
static func payout(state: GameState, amount: int) -> int:
	if not can_cover(state):
		return 0
	return amount if state.finances.collection.covered else mini(amount, HOME_LIMIT)


## A burglar takes one of my pieces. False if there is nothing to take.
static func steal(state: GameState, assets: Assets) -> bool:
	var c := state.finances.collection
	if c.pieces.is_empty() or not assets.valuables.is_ready():
		return false
	var id: String = c.choose(c.pieces.keys())
	var amount := worth_of(state, assets, id)
	var paid := payout(state, amount)
	c.pieces.erase(id)
	state.player.money += paid
	c.stolen = {"id": id, "worth": amount, "paid": paid, "age": state.player.age, "seen": false}
	var name := assets.valuables.name_of(id)
	state.log_entry(TextFormat.line("Someone broke into my home and took this: %s.") % name
			if paid == 0 else TextFormat.line(
			"Someone broke into my home and took this: %s. Insurance paid %s.")
			% [name, TextFormat.money(paid)])
	return true


# --- doing things

## Does "buy", "sell", "expert", "restore", "play" (id: a piece) or "cover" ("on" or "off").
## Returns what to log, "" if it can't be done.
static func act(state: GameState, assets: Assets, verb: String, id: String) -> String:
	if not can_collect(state):
		return ""
	var c := state.finances.collection
	if verb == "buy":
		return _buy(state, assets, id)
	if verb == "cover":
		return _set_cover(state, id == "on")
	if not c.has(id):
		return ""
	var p := state.player
	var name := assets.valuables.name_of(id)
	match verb:
		"sell":
			var price := sell_price(state, assets, id)
			c.pieces.erase(id)
			p.money += price
			return TextFormat.line("I sold this to Odile for %s: %s.") % [
					TextFormat.money(price), name]
		"expert":
			var fee := expert_fee(state, assets, id)
			if c.pieces[id]["known"] or p.money < fee:
				return ""
			p.money -= fee
			c.pieces[id]["known"] = true
			return TextFormat.line("An expert looked at this: %s. It's worth %s.") % [
					name, TextFormat.money(worth_of(state, assets, id))]
		"restore":
			var cost := restore_cost(state, assets, id)
			if int(c.pieces[id]["condition"]) >= Collection.Condition.MINT or p.money < cost:
				return ""
			p.money -= cost
			c.pieces[id]["condition"] += 1
			return TextFormat.line("I had this restored for %s: %s.") % [
					TextFormat.money(cost), name]
		"play":
			if not can_play(state, assets, id):
				return ""
			c.played_age = p.age
			p.add_stat("happiness", PLAY_HAPPINESS)
			var text := TextFormat.line(String(assets.valuables.kind_of(id)["play"])) % name
			if int(c.pieces[id]["condition"]) > Collection.Condition.WORN \
					and c.chance(PLAY_WEAR_CHANCE):
				c.pieces[id]["condition"] -= 1
				text += " " + TextFormat.line("It has a new scratch now.")
			return text
	return ""


## Once a year, with one thing.
static func can_play(state: GameState, assets: Assets, id: String) -> bool:
	return assets.valuables.kind_of(id).has("play") \
			and state.finances.collection.played_age != state.player.age


static func _buy(state: GameState, assets: Assets, id: String) -> String:
	var c := state.finances.collection
	var at := c.stock_index(id)
	if at < 0 or c.has(id) or not is_for_me(state, assets, id):
		return ""
	var offer := c.stock[at]
	var price := offer_price(state, assets, offer)
	if state.player.money < price:
		return ""
	c.stock.remove_at(at)
	take(state, assets, offer, price)
	return TextFormat.line("I bought this from Odile for %s: %s.") % [
			TextFormat.money(price), assets.valuables.name_of(id)]


## Pays for something new and puts it on my shelf. offer: from the dealer's stock or a lot.
static func take(state: GameState, assets: Assets, offer: Dictionary, price: int) -> void:
	var c := state.finances.collection
	var id := String(offer["id"])
	var piece := {"paid": price, "got": state.player.age}
	for key: String in ["luck", "guess", "known", "condition", "fake"]:
		piece[key] = offer[key]
	state.player.money -= price
	c.pieces[id] = piece
	state.player.add_stat("happiness", _joy(price))
	var kind_id := String(assets.valuables.piece(id)["kind"])
	if is_full(c, assets.valuables, kind_id) and not c.full_sets.has(kind_id):
		c.full_sets[kind_id] = state.player.age
		state.player.add_stat("happiness", SET_HAPPINESS)


static func _set_cover(state: GameState, on: bool) -> String:
	var c := state.finances.collection
	if c.covered == on or (on and not can_cover(state)):
		return ""
	c.covered = on
	return TextFormat.line("I insured my whole collection.") if on \
			else TextFormat.line("I stopped insuring my collection.")


static func _joy(price: int) -> int:
	return 1 if price < 500 else 2 if price < 5000 else 3 if price < 25000 else 4


static func _wear(state: GameState, assets: Assets, id: String) -> void:
	var piece: Dictionary = state.finances.collection.pieces[id]
	if int(piece["condition"]) == Collection.Condition.WORN:
		return
	piece["condition"] -= 1
	state.log_entry(TextFormat.line("Time has been at my collection. This is less shiny now: %s.")
			% assets.valuables.name_of(id))


static func _fill_stock(state: GameState, assets: Assets) -> void:
	var c := state.finances.collection
	var data := assets.valuables
	c.stock.clear()
	var wanted: Array[String] = []
	var reach: Array[String] = []
	var dear: Array[String] = []
	var most := maxi(REACH_MIN, state.player.money) / DEALER_ASKS
	for def in data.pieces:
		var id := String(def["id"])
		if c.has(id) or not is_for_me(state, assets, id):
			continue
		var usual := float(def["value"]) * c.levels(def["kind"])[-1]
		if usual <= most:
			reach.append(id)
			if owned_of(c, data, def["kind"]).size() >= SHOW_SET_FROM:
				wanted.append(id)
		else:
			dear.append(id)
	if not wanted.is_empty() and c.chance(FILL_CHANCE):
		_offer(c, c.choose(wanted), reach)
	while c.stock.size() < STOCK_IN_REACH and not reach.is_empty():
		_offer(c, c.choose(reach), reach)
	while c.stock.size() < STOCK and not (reach.is_empty() and dear.is_empty()):
		var from := reach if dear.is_empty() else dear
		_offer(c, c.choose(from), from)


static func _offer(c: Collection, id: String, from: Array[String]) -> void:
	from.erase(id)
	c.stock.append(find(c, id))


## A piece as it turns up for sale: how good and how dear is up to chance.
static func find(c: Collection, id: String) -> Dictionary:
	return {
		"id": id,
		"luck": c.between(LUCK_MIN, LUCK_MAX),
		"guess": c.between(GUESS_MIN, GUESS_MAX),
		"known": false,
		"condition": c.choose([Collection.Condition.WORN, Collection.Condition.GOOD,
				Collection.Condition.GOOD, Collection.Condition.MINT]),
		"fake": false,
		"paid": 0,
	}


static func _set_factor(c: Collection, data: Valuables, id: String) -> float:
	return 1.0 + SET_BONUS if is_full(c, data, data.piece(id)["kind"]) else 1.0


# "$900–$1,400", but "IQD 900–1,400": a long currency is said once.
static func _span_text(low: int, high: int) -> String:
	return "%s–%s" % [TextFormat.money(low), TextFormat.money(high)
			if TextFormat.currency_symbol.length() == 1 else TextFormat.count(high)]


# To two figures, down or up: 1,018 is 1,000 or 1,100.
static func _rounded(amount: float, up: bool) -> int:
	var step := pow(10.0, maxf(0.0, floorf(log(maxf(amount, 1.0)) / log(10.0)) - 1.0))
	return maxi(1, roundi((ceilf(amount / step) if up else floorf(amount / step)) * step))


# --- what the screens show

## One of my pieces: {"id", "kind", "name", "sub", "amount", "value" (text), "short" (text),
## "change" (this year's, 0 for a new one), "known"}.
static func row(state: GameState, assets: Assets, id: String) -> Dictionary:
	var c := state.finances.collection
	var data := assets.valuables
	var piece: Dictionary = c.pieces[id]
	var amount := worth(c, data, id, piece)
	var known := bool(piece["known"])
	return {
		"id": id,
		"name": data.name_of(id),
		"sub": sub_text(data, id, piece),
		"amount": amount,
		"value": range_text(amount, known),
		"short": TextFormat.money(amount) if known else "~" + TextFormat.money(_near(amount)),
		"change": 0 if int(piece["got"]) == state.player.age
				else amount - worth(c, data, id, piece, -2),
		"known": known,
	}


## "Trading card · good".
static func sub_text(data: Valuables, id: String, piece: Dictionary) -> String:
	return "%s · %s" % [TextFormat.line(String(data.kind_of(id)["one"])),
			TextFormat.line(CONDITION_NAMES[int(piece["condition"])]).to_lower()]


## My collection on the Assets tab and at the top of the shelves: {"count", "worth" (text),
## "change" (percent), "rows": the dearest, "more" (how many aren't in rows), "near": sets nearly
## full, "stock": how many things the dealer has for me, "auction": its small line, "" under 18}. {} when there's nothing to show.
static func section_view(state: GameState, assets: Assets) -> Dictionary:
	var c := state.finances.collection
	if not c.is_open() or state.player.age < MIN_AGE:
		return {}
	var low := 0
	var high := 0
	var now := 0
	var before := 0
	var rows: Array[Dictionary] = []
	for id: String in c.pieces:
		var item := row(state, assets, id)
		var factor := _set_factor(c, assets.valuables, id)
		var ends := worth_range(item["amount"], item["known"])
		low += roundi(ends[0] * factor)
		high += roundi(ends[1] * factor)
		now += int(item["amount"])
		before += int(item["amount"]) - int(item["change"])
		rows.append(item)
	rows.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return a["amount"] > b["amount"] if a["amount"] != b["amount"] else a["id"] < b["id"])
	var near := 0
	for kind in assets.valuables.kinds:
		near += int(owned_of(c, assets.valuables, kind["id"]).size() == Valuables.SET_SIZE - 1)
	return {
		"count": rows.size(),
		"worth": TextFormat.money(low) if low == high
				else _span_text(_rounded(low, false), _rounded(high, true)),
		"change": roundi(100.0 * (now - before) / before) if before > 0 else 0,
		"rows": rows.slice(0, TOP_ROWS),
		"more": maxi(0, rows.size() - TOP_ROWS),
		"near": near,
		"stock": offers(state, assets).size(),
		"auction": Auction.note(state, assets) if Auction.can_bid(state) else "",
		"can_deal": can_collect(state),
	}


## The shelves: one for each kind I have something of, the fullest first: {"title", "note",
## "items": rows, or {"missing": true, "name"} for a gap}.
static func shelves(state: GameState, assets: Assets) -> Array[Dictionary]:
	var c := state.finances.collection
	var data := assets.valuables
	var out: Array[Dictionary] = []
	for kind in data.kinds:
		var mine := owned_of(c, data, kind["id"])
		if mine.is_empty():
			continue
		var is_set := mine.size() >= SHOW_SET_FROM
		var items: Array[Dictionary] = []
		for id in data.set_of(kind["id"]) if is_set else mine:
			items.append(row(state, assets, id) if c.has(id)
					else {"missing": true, "name": data.name_of(id)})
		out.append({
			"count": mine.size(),
			"title": TextFormat.line(String(kind["set" if is_set else "name"])),
			"note": "" if not is_set
					else TextFormat.line("Full set · worth half more")
					if mine.size() == Valuables.SET_SIZE
					else TextFormat.line("%d of %d · a full set is worth half more")
					% [mine.size(), Valuables.SET_SIZE],
			"items": items,
		})
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return a["count"] > b["count"] if a["count"] != b["count"] else a["title"] < b["title"])
	return out


## One piece of mine, for its sheet. {} when it's gone.
static func piece_view(state: GameState, assets: Assets, id: String) -> Dictionary:
	var c := state.finances.collection
	if not c.has(id):
		return {}
	var data := assets.valuables
	var piece: Dictionary = c.pieces[id]
	var out := row(state, assets, id)
	var kind := data.kind_of(id)
	var have := owned_of(c, data, kind["id"]).size()
	var past: Array[int] = []
	var ages: Array[int] = []
	var years := mini(c.levels(kind["id"]).size(), state.player.age + 1)
	for i in years:
		past.append(worth(c, data, id, piece, i - years))
		ages.append(state.player.age - years + 1 + i)
	var insured := ""
	if state.home != null and state.home.is_owned():
		var pays := payout(state, out["amount"])
		insured = TextFormat.line("Not insured") if pays == 0 \
				else TextFormat.line("Insurance pays") if pays >= int(out["amount"]) \
				else TextFormat.line("Insurance pays %s at most") % TextFormat.money(HOME_LIMIT)
	out.merge({
		"set": "%s · %s" % [TextFormat.line(String(kind["one"])), TextFormat.line(
				"%d of %d in the set") % [have, Valuables.SET_SIZE]],
		"set_name": TextFormat.line(String(kind["set"])),
		"have": have,
		"past": past,
		"ages": ages,
		"story": TextFormat.line(String(data.piece(id)["story"])),
		"condition": int(piece["condition"]),
		"paid": int(piece["paid"]),
		"got": int(piece["got"]),
		"insured": insured,
		"can_act": can_collect(state),
		"expert": 0 if out["known"] else expert_fee(state, assets, id),
		"restore": 0 if int(piece["condition"]) == Collection.Condition.MINT
				else restore_cost(state, assets, id),
		"can_play": can_play(state, assets, id),
		"sell": sell_price(state, assets, id),
		"at_auction": Auction.can_bid(state),  # old enough for it
		"bank": state.player.money,
	})
	return out


## What an expert found out about a piece: {"id", "worth", "low", "high" (what I guessed), "says"}.
static func expert_view(state: GameState, assets: Assets, id: String) -> Dictionary:
	var c := state.finances.collection
	var piece: Dictionary = c.pieces[id]
	var guess := roundi(true_worth(c, assets.valuables, id, piece) * float(piece["guess"]))
	var ends := worth_range(maxi(1, guess), false)
	return {
		"id": id,
		"worth": worth_of(state, assets, id),
		"low": ends[0],
		"high": ends[1],
		"says": TextFormat.line(assets.valuables.experts[int(piece["condition"])]),
	}


## A set that has just become full: {"title", "ids", "apart", "together" (what it's worth)}.
static func set_view(state: GameState, assets: Assets, kind_id: String) -> Dictionary:
	var ids := assets.valuables.set_of(kind_id)
	var apart := 0
	for id in ids:
		apart += worth_of(state, assets, id)
	return {
		"title": TextFormat.line(String(assets.valuables.kind(kind_id)["set"])),
		"ids": ids,
		"apart": apart,
		"together": roundi(apart * (1.0 + SET_BONUS)),
	}


## What the dealer has for me: {"id", "name", "sub", "price", "short_by" (0 = I can pay),
## "fills" (it makes a set full)}.
static func offers(state: GameState, assets: Assets) -> Array[Dictionary]:
	var c := state.finances.collection
	var data := assets.valuables
	var out: Array[Dictionary] = []
	for offer in c.stock:
		var id := String(offer["id"])
		if c.has(id) or not is_for_me(state, assets, id):
			continue
		var price := offer_price(state, assets, offer)
		out.append({
			"id": id,
			"name": data.name_of(id),
			"sub": sub_text(data, id, offer),
			"price": price,
			"short_by": maxi(0, price - state.player.money),
			"fills": owned_of(c, data, data.piece(id)["kind"]).size() == Valuables.SET_SIZE - 1,
		})
	return out


## Something the dealer says, the same all year.
static func dealer_line(state: GameState, lines: Array[String], extra := 0) -> String:
	return TextFormat.line(lines[(state.year + extra) % lines.size()]) if not lines.is_empty() \
			else ""


# To two figures, the nearest.
static func _near(amount: int) -> int:
	return amount if amount < 100 else snappedi(amount,
			int(pow(10.0, floorf(log(float(amount)) / log(10.0)) - 1.0)) / (1 if amount < 1000 else 2))
