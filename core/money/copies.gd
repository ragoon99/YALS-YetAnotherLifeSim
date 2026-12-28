class_name Copies
extends RefCounted
## Things that aren't what they look like. Every ordinary lot at the auction is real; at most one a
## year is odd: it starts cheap, says why, and is a copy about half the time. A piece keeps "fake"
## to itself until an expert or Odile has seen it ("known"). Selling a copy at the auction comes
## back to me a year later: I repay a buyer I didn't mean to cheat, and lying may lead to court.

const WORTH := 0.05  # of what a real one is worth
const ODD_CHANCE := 0.6  # that one of the year's lots is odd
const COPY_CHANCE := 0.5
const START := 0.22  # an odd lot's, of my guess
## The regulars don't trust an odd lot either, real or not: they pay at most this much of what they
## usually would. Low enough to be worth a risk, too high for an expert to make it free money.
const DOUBT := 0.6
const CHECK_SHARE := 0.15  # what an expert takes to come and look at a lot
const CAUGHT := 0.5  # that the buyer has a copy checked, if I knew
const CRIME := Crimes.COPY


static func is_known(piece: Dictionary) -> bool:
	return piece["known"] and piece["fake"]


## The piece as somebody sees it who takes it for a real one.
static func as_real(piece: Dictionary) -> Dictionary:
	return piece.merged({"fake": false}, true)


## Turns one of this year's lots into an odd one.
static func make_odd(c: Collection, data: Valuables, lot: Dictionary) -> void:
	lot["odd"] = true
	lot["fake"] = c.chance(COPY_CHANCE)
	lot["start"] = Auction.rounded(Collecting.worth(c, data, lot["id"], lot) * START)
	var who: Array = lot["who"]
	if "odile" in who:  # she knows a copy when she sees one, and it would show
		who.erase("odile")
		if not "phone" in who:
			who.append("phone")


static func check_fee(c: Collection, data: Valuables, lot: Dictionary) -> int:
	return maxi(Collecting.EXPERT_MIN,
			roundi(Collecting.worth(c, data, lot["id"], lot) * CHECK_SHARE))


## An expert looks at an odd lot before I bid. A copy is off the table then.
static func check(state: GameState, assets: Assets, id: String) -> String:
	var c := state.finances.collection
	var lot := odd_lot(c, id)
	if lot.is_empty() or not Auction.can_bid(state) or not c.live.is_empty():
		return ""
	var fee := check_fee(c, assets.valuables, lot)
	if state.player.money < fee:
		return ""
	state.player.money -= fee
	lot["known"] = true
	lot["asked"] = "copy" if lot["fake"] else "real"
	return (TextFormat.line("I had an expert look at a lot for %s. It's a copy: %s.") if lot["fake"]
			else TextFormat.line("I had an expert look at a lot for %s. It's real: %s.")) \
			% [TextFormat.money(fee), assets.valuables.name_of(id)]


## The odd lot nobody has looked at or bid on yet, {} if it isn't this one.
static func odd_lot(c: Collection, id: String) -> Dictionary:
	var at := c.lot_index(id)
	if at < 0 or not c.lots[at]["odd"] or c.lots[at]["asked"] != "" \
			or not (c.lots[at]["result"] as Dictionary).is_empty():
		return {}
	return c.lots[at]


## Odile looks at a piece I want to sell her. "" when there's nothing wrong with it, or I know.
static func show(state: GameState, assets: Assets, id: String) -> String:
	var piece: Dictionary = state.finances.collection.pieces[id]
	if not piece["fake"] or piece["known"]:
		return ""
	piece["known"] = true
	return TextFormat.line("Odile looked at this for one second: %s. It's a copy.") \
			% assets.valuables.name_of(id)


## Remembers a copy somebody has just bought as a real one.
static func sold(state: GameState, id: String, piece: Dictionary, share: int) -> void:
	if piece["fake"]:
		state.finances.collection.returned = {"id": id, "piece": piece, "back": share,
				"lied": piece["known"], "age": state.player.age}


## A year later: the buyer is back, or never finds out. Something to tell (see
## CompanyEvents.pick), or {}. Waits while I'm in prison or have a case already.
static func result(state: GameState, assets: Assets) -> Dictionary:
	var c := state.finances.collection
	var sale := c.returned
	if sale.is_empty() or state.player.age <= int(sale["age"]) or Court.has_case(state) \
			or state.legal.in_prison() or state.crimes == null:
		return {}
	c.returned = {}
	var id := String(sale["id"])
	var piece: Dictionary = sale["piece"]
	var paid := {"kind": "negative",
			"text": TextFormat.line("Paid back %s") % TextFormat.money(sale["back"])}
	if not sale["lied"]:
		state.player.money -= int(sale["back"])
		piece["known"] = true
		c.pieces[id] = piece
		return {"text": assets.valuables.copy_line(id, "back"), "happiness": 0, "card": {
			"icon": "valuables/" + id,
			"kicker": TextFormat.line("The buyer came back"),
			"relation": "",
			"chips": [paid, {"kind": "neutral", "text": TextFormat.line("It's home again, as a copy")}],
		}}
	if Perks.has(state, "copy_cousin") or not c.chance(CAUGHT):
		return {}
	state.player.money -= int(sale["back"])
	state.crimes.open_case(state, CRIME)
	return {
		"text": assets.valuables.copy_line(id, "caught"),
		"happiness": Crimes.ARREST_HAPPINESS,
		"card": {
			"icon": "valuables/glass",
			"kicker": TextFormat.line("The buyer had it checked"),
			"relation": "",
			"chips": [{"kind": "negative",
					"text": TextFormat.line("Charged with %s") % state.crimes.charge_of(CRIME)}, paid],
			"button": TextFormat.line("Go to court"),
			"court": true,
		},
	}


# --- what the screens show

## What I know before I decide: {"id", "name", "sub", "fills", "doubt", "real", "copy" (texts:
## what it's worth then), "fee", "start", "bank"}.
static func odd_view(state: GameState, assets: Assets, id: String) -> Dictionary:
	var c := state.finances.collection
	var data := assets.valuables
	var at := c.lot_index(id)
	var lot := c.lots[at]
	var guess := Collecting.worth(c, data, id, lot)
	return {
		"id": id,
		"name": data.name_of(id),
		"sub": "%s · %s" % [TextFormat.line("Lot %d of %d") % [at + 1, c.lots.size()],
				Collecting.sub_text(data, id, lot)],
		"fills": Collecting.fills_set(c, data, id),
		"doubt": data.copy_line(id, "doubt"),
		"real": Collecting.range_text(guess, false),
		"copy": TextFormat.line("About %s") % TextFormat.money(maxi(1, Auction.rounded(guess * WORTH))),
		"fee": check_fee(c, data, lot),
		"start": lot["start"],
		"bank": state.player.money,
	}


## What the expert found: {"id", "worth", "copy", "says", "start", "bank"}.
static func checked_view(state: GameState, assets: Assets, id: String) -> Dictionary:
	var c := state.finances.collection
	var lot := c.lots[c.lot_index(id)]
	return {
		"id": id,
		"worth": Collecting.worth(c, assets.valuables, id, lot),
		"copy": lot["fake"],
		"says": assets.valuables.copy_line(id, "fake" if lot["fake"] else "real"),
		"start": lot["start"],
		"bank": state.player.money,
	}
