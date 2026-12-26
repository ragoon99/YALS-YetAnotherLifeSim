class_name Auction
extends RefCounted
## The yearly auction: four lots to bid on against the rivals in Valuables, and one piece of mine
## to sell. enter, bid, stop and sell settle everything up to my next turn or the hammer at once
## and return the steps, so the screen only has to play them back.
##
## Step: {"price", "leader" ("me", a rival or ""), "out": ids, "insulted", "call" (1 going once,
## 2 going twice, 3 the hammer), "said", "slow"? (a big jump sinks in)}.
## The lot I'm bidding on is Collection.live: {"id", "who", "start", "guess", "limits": rival ->
## the most they'd pay, "price", "leader", "out", "shaken" (who has had a big jump already), "last": my last
## bid, "floor", "mine": it's my piece}. When it's my turn someone else leads, or nobody does.

const RIVALS: Array[String] = ["theo", "otto", "quill", "plum", "odile", "phone"]
const ME := "me"
const HAMMER := 3  # the last call
const LOTS := 4
const LOTS_IN_REACH := 3  # how many of them I could pay for
const SEATS := 3  # rivals for a lot at most
const CALLER_COMES := 0.6
const START := 0.5  # of the guess
const HOUSE_SHARE := 0.1  # what the house keeps of a sale of mine
const JUMP := 1.25  # a bid this far over the price is a bluff
const TWO_IN_A_ROW := 0.45  # another rival bids before it's my turn
## Against the guess, or what it's really worth (Quill and Plum).
const THEO_MIN := 0.55
const THEO_MAX := 0.8
const QUILL := 0.95
const CALLER_KEEN := 0.5
const CALLER_LOW_MIN := 0.55
const CALLER_LOW_MAX := 0.75
const CALLER_HIGH_MIN := 1.1
const CALLER_HIGH_MAX := 1.4
const OTTO_MIN := 0.8
const OTTO_MAX := 1.25
const PLUM_MIN := 0.8
const PLUM_MAX := 1.05
## What a big jump does. It scares nobody at half my guess, and fully from NERVE_MAX on, so a
## cheap one early on is wasted: each of them only falls for it once.
const NERVE_MIN := 0.5
const NERVE_MAX := 0.9
const THEO_SCARED := 0.85
const PLUM_BORED := 0.5
const CALLER_SCARED := 0.5
const CALLER_KEENER := 1.15
const OTTO_INSULTED := 1.12
## The least I'd take: how likely a piece is sold at the prices suggested, and at the ones I
## choose myself.
const FAIR_CHANCE := 0.8
const PROUD_CHANCE := 0.4
const SURE_CHANCE := 0.75  # "should sell"
const UNSURE_CHANCE := 0.35  # below this it will probably come home


## This year's lots, and nothing left of last year's.
static func fill(state: GameState, assets: Assets) -> void:
	var c := state.finances.collection
	c.live = {}
	c.lots.clear()
	if state.player.age < Collecting.ADULT_AGE:
		return
	c.lots_age = state.player.age
	var data := assets.valuables
	var wanted: Array[String] = []
	var reach: Array[String] = []
	var dear: Array[String] = []
	for def in data.pieces:
		var id := String(def["id"])
		if c.is_taken(id):
			continue
		if float(def["value"]) * c.levels(def["kind"])[-1] \
				<= maxi(Collecting.REACH_MIN, state.player.money):
			reach.append(id)
			if Collecting.owned_of(c, data, def["kind"]).size() >= Collecting.SHOW_SET_FROM:
				wanted.append(id)
		else:
			dear.append(id)
	if not wanted.is_empty() and c.chance(Collecting.FILL_CHANCE):
		_add_lot(c, data, c.choose(wanted), reach)
	while c.lots.size() < LOTS_IN_REACH and not reach.is_empty():
		_add_lot(c, data, c.choose(reach), reach)
	while c.lots.size() < LOTS and not (reach.is_empty() and dear.is_empty()):
		var from := reach if dear.is_empty() else dear
		_add_lot(c, data, c.choose(from), from)
	if c.lots.size() == LOTS and c.chance(Copies.ODD_CHANCE):
		Copies.make_odd(c, data, c.choose(c.lots.slice(0, LOTS_IN_REACH)))


static func can_bid(state: GameState) -> bool:
	return state.player.age >= Collecting.ADULT_AGE and Collecting.can_collect(state)


static func can_sell(state: GameState) -> bool:
	var c := state.finances.collection
	return can_bid(state) and c.live.is_empty() and not sold_this_year(state) \
			and c.returned.is_empty()


static func sold_this_year(state: GameState) -> bool:
	var sale := state.finances.collection.sale
	return not sale.is_empty() and int(sale["age"]) == state.player.age


# --- prices

## How far apart bids are from this price on: about a tenth.
static func step_at(price: int) -> int:
	if price < 100:
		return 2 if price < 20 else 5
	var size := roundi(pow(10.0, str(price).length() - 1))
	return size / 10 if price < size * 2 else size / 4 if price < size * 5 else size / 2


## The next round price up or down.
static func above(price: int) -> int:
	var step := step_at(price)
	return price / step * step + step


static func below(price: int) -> int:
	var step := step_at(maxi(price - 1, 1))
	return maxi(step, ceili(float(price) / step) * step - step)


static func rounded(price: float) -> int:
	var step := step_at(maxi(1, floori(price)))
	return maxi(step, roundi(price / step) * step)


## The least I can bid now.
static func next_bid(live: Dictionary) -> int:
	return above(live["price"]) if int(live["price"]) > 0 else int(live["start"])


## Far enough over the price to make somebody think. The ordinary next bid never is.
static func is_jump(live: Dictionary, amount: int) -> bool:
	var price := int(live["price"]) if int(live["price"]) > 0 else int(live["start"])
	return amount > next_bid(live) and amount >= price * JUMP


## What I get of a sale.
static func my_share(price: int) -> int:
	return price - roundi(price * HOUSE_SHARE)


# --- bidding

## Sits down for one of the lots. Returns the opening step, or none if it can't be done.
static func enter(state: GameState, assets: Assets, id: String) -> Array[Dictionary]:
	var c := state.finances.collection
	var at := c.lot_index(id)
	if not can_bid(state) or not c.live.is_empty() or at < 0:
		return []
	var lot := c.lots[at]
	if not (lot["result"] as Dictionary).is_empty() or int(lot["start"]) > state.player.money \
			or lot["asked"] == "copy":
		return []
	c.live = _open(c, assets.valuables, id, lot, lot["who"])
	return [_step(c.live, 0, _starts_at(c.live))]


## My bid, and all that follows. None if it's too low or more than I have.
static func bid(state: GameState, assets: Assets, amount: int) -> Array[Dictionary]:
	var live := state.finances.collection.live
	if live.is_empty() or amount < next_bid(live) or amount > state.player.money:
		return []
	var jump := is_jump(live, amount)
	live["price"] = amount
	live["leader"] = ME
	live["last"] = amount
	var seen := _flinch(state, assets.valuables, live) if jump else ""
	var steps: Array[Dictionary] = [_step(live, 0,
			TextFormat.line("%s, thank you.") % TextFormat.money(amount))]
	if jump:
		steps[0]["said"] = "“%s!” %s" % [TextFormat.money(amount), seen]
		steps[0]["slow"] = true
	_go_on(state, assets, live, steps)
	return steps


## I'm out: the others finish without me.
static func stop(state: GameState, assets: Assets) -> Array[Dictionary]:
	var live := state.finances.collection.live
	if live.is_empty():
		return []
	(live["out"] as Array).append(ME)
	var steps: Array[Dictionary] = [_step(live, 0, TextFormat.line("No more from over there."))]
	_go_on(state, assets, live, steps)
	return steps


## Puts one of my pieces in the sale; below floor it comes home. Once a year.
static func sell(state: GameState, assets: Assets, id: String, floor: int) -> Array[Dictionary]:
	var c := state.finances.collection
	if not can_sell(state) or not c.has(id):
		return []
	var live := _open(c, assets.valuables, id, Copies.as_real(c.pieces[id]),
			_crowd(c, assets.valuables, id, true))
	if c.pieces[id]["fake"] and (live["limits"] as Dictionary).has("odile"):
		live["limits"]["odile"] = 0.0  # one look is enough for her
	live["mine"] = true
	live["floor"] = maxi(0, floor)
	live["out"] = [ME]
	var steps: Array[Dictionary] = [_step(live, 0, _starts_at(live))]
	_go_on(state, assets, live, steps)
	return steps


static func _add_lot(c: Collection, data: Valuables, id: String, from: Array[String]) -> void:
	from.erase(id)
	var lot := Collecting.find(c, id)
	lot["start"] = rounded(Collecting.worth(c, data, id, lot) * START)
	lot["who"] = _crowd(c, data, id, false)
	lot["result"] = {}
	lot["odd"] = false
	lot["asked"] = ""
	c.lots.append(lot)


# Who wants a piece. Quill or Odile always does: neither falls for a bluff, and both go as far as
# Odile pays in her shop, so nothing can be won here and sold to her at a profit the same day.
static func _crowd(c: Collection, data: Valuables, id: String, full: bool) -> Array:
	var kind_id := String(data.piece(id)["kind"])
	var who: Array = []
	for rival in data.rivals:
		if kind_id in rival["kinds"]:
			who.append(rival["id"])
	if not who.has("quill"):
		who.append("odile")
	if who.size() < 2 or (who.size() < SEATS and (full or c.chance(CALLER_COMES))):
		who.append("phone")
	if who.size() < SEATS and full:
		who.append("odile")
	return RIVALS.filter(func(rival_id: String) -> bool: return rival_id in who)


static func _open(c: Collection, data: Valuables, id: String, piece: Dictionary,
		who: Array) -> Dictionary:
	var doubt := Copies.DOUBT if piece.get("odd", false) else 1.0
	var guess := float(Collecting.worth(c, data, id, piece)) * doubt
	var truth := Collecting.true_worth(c, data, id, piece) * doubt
	var limits := {}
	for rival: String in who:
		limits[rival] = _limit(c, rival, guess, truth)
	return {
		"id": id, "who": who.duplicate(), "start": piece.get("start", rounded(guess * START)),
		"guess": guess,
		"limits": limits,
		"price": 0, "leader": "", "out": [], "shaken": [], "last": 0, "floor": 0, "mine": false,
	}


static func _limit(c: Collection, rival: String, guess: float, truth: float) -> float:
	match rival:
		"theo":
			return guess * c.between(THEO_MIN, THEO_MAX)
		"otto":
			return guess * c.between(OTTO_MIN, OTTO_MAX)
		"quill":
			return truth * QUILL
		"plum":
			return truth * c.between(PLUM_MIN, PLUM_MAX)
		"phone":
			return guess * (c.between(CALLER_HIGH_MIN, CALLER_HIGH_MAX) if c.chance(CALLER_KEEN)
					else c.between(CALLER_LOW_MIN, CALLER_LOW_MAX))
	return guess * Collecting.DEALER_PAYS


# How each of them takes a big jump, once per lot. Returns what one sees of it.
static func _flinch(state: GameState, data: Valuables, live: Dictionary) -> String:
	var c := state.finances.collection
	var out: Array = live["out"]
	var shaken: Array = live["shaken"]
	var limits: Dictionary = live["limits"]
	var nerve := clampf(inverse_lerp(NERVE_MIN, NERVE_MAX, float(live["price"]) / live["guess"]),
			0.0, 1.0)
	var seen: Array[String] = []
	for id: String in live["who"]:
		if id in out or id in shaken:
			continue
		var leaves := false
		var more := 1.0
		match id:
			"theo":
				leaves = c.chance(THEO_SCARED * nerve)
			"plum":
				leaves = c.chance(PLUM_BORED * nerve)
			"phone":
				leaves = c.chance(CALLER_SCARED * nerve)
				more = CALLER_KEENER
			"otto":
				more = OTTO_INSULTED
		shaken.append(id)
		var line := ""
		if leaves:
			out.append(id)
			line = "scared"
		elif more > 1.0:
			limits[id] = float(limits[id]) * more
			line = "keener"
		if not line.is_empty():
			seen.append(TextFormat.line(String(data.rival(id)[line])))
	return " ".join(seen) if not seen.is_empty() else data.auction_line("unmoved")


# The others answer until it's my turn again or the hammer falls.
static func _go_on(state: GameState, assets: Assets, live: Dictionary,
		steps: Array[Dictionary]) -> void:
	var c := state.finances.collection
	var out: Array = live["out"]
	var limits: Dictionary = live["limits"]
	var call := 0
	var in_a_row := 0
	while true:
		var next := next_bid(live)
		var keen: Array = []
		for id: String in live["who"]:
			if id in out or id == live["leader"] or (id == "plum" and call < 2):
				continue
			if float(limits[id]) >= next or (id == "odile" and int(live["price"]) < int(limits[id])):
				keen.append(id)
			else:
				out.append(id)
		if not keen.is_empty():
			var id := String(c.choose(keen))
			if id == "otto" and float(limits[id]) >= above(next):
				next = above(next)
			elif id == "odile":  # she never lets go of a thing for less than she'd pay in her shop
				next = mini(next, int(limits[id]))
			live["price"] = next
			live["leader"] = id
			call = 0
			steps.append(_step(live, 0, TextFormat.line(String(assets.valuables.rival(id)["bids"]))
					% TextFormat.money(next)))
			in_a_row += 1
			if ME in out or (in_a_row < 3 and c.chance(TWO_IN_A_ROW)):
				continue
			return
		if not ME in out and live["leader"] != ME:
			steps[-1]["out"] = out.duplicate()  # somebody may have given up
			return
		if call == 2:
			if int(live["price"]) < int(live["floor"]) and _reach_floor(live, steps):
				call = 0
				continue
			break
		call += 1
		steps.append(_step(live, call, TextFormat.line("Going once…") if call == 1
				else TextFormat.line("Going twice…")))
	_hammer(state, assets, live, steps)


# Mr Klonk asks for the least I'd take before he lets a piece of mine go home. True if somebody
# pays it.
static func _reach_floor(live: Dictionary, steps: Array[Dictionary]) -> bool:
	var floor := int(live["floor"])
	var limits: Dictionary = live["limits"]
	var ready := (live["who"] as Array).filter(func(id: String) -> bool:
		return float(limits[id]) >= floor)
	if ready.is_empty():
		return false
	if not live["leader"] in ready:
		live["leader"] = ready[0]
		(live["out"] as Array).erase(ready[0])
	live["price"] = floor
	steps.append(_step(live, 0, TextFormat.line("%s, or it goes home. Ah. Thank you.")
			% TextFormat.money(floor)))
	return true


static func _hammer(state: GameState, assets: Assets, live: Dictionary,
		steps: Array[Dictionary]) -> void:
	var c := state.finances.collection
	var id := String(live["id"])
	var price := int(live["price"])
	var said := TextFormat.line("Klonk! Sold.")
	if live["mine"]:
		var home := price < int(live["floor"]) or price == 0
		c.sale = {"id": id, "price": price, "who": live["leader"], "home": home,
				"floor": live["floor"], "paid": c.pieces[id]["paid"], "age": state.player.age}
		if home:
			said = TextFormat.line("Klonk. Not enough, I'm afraid.")
		else:
			Copies.sold(state, id, c.pieces[id], my_share(price))
			Collecting.lose(state, id)
			state.player.money += my_share(price)
	else:
		var lot := c.lots[c.lot_index(id)]
		lot["result"] = {"who": live["leader"], "price": price, "last": live["last"]}
		if live["leader"] == ME:
			Collecting.take(state, assets, lot, price, "auction")
			state.count("auction")
		elif price == 0:
			said = TextFormat.line("Klonk. Back in the van.")
	c.live = {}
	steps.append(_step(live, HAMMER, said))


static func _step(live: Dictionary, call: int, said: String) -> Dictionary:
	return {"price": live["price"], "leader": live["leader"], "out": (live["out"] as Array).duplicate(),
			"insulted": "otto" in live["shaken"], "call": call, "said": "“%s”" % said}


static func _starts_at(live: Dictionary) -> String:
	return TextFormat.line("Who starts at %s?") % TextFormat.money(live["start"])


# --- what the log says

## What to write down once the hammer has fallen for this piece ("" if I had no part in it).
static func log_text(state: GameState, assets: Assets, id: String, mine: bool) -> String:
	var c := state.finances.collection
	var name := assets.valuables.name_of(id)
	if mine:
		return TextFormat.line("Nobody paid enough at the auction. This came home again: %s.") % name \
				if c.sale["home"] else TextFormat.line("I sold this at the auction and got %s: %s.") % [
				TextFormat.money(my_share(c.sale["price"])), name]
	var result: Dictionary = c.lots[c.lot_index(id)]["result"]
	return TextFormat.line("I won this at the auction for %s: %s.") % [
			TextFormat.money(result["price"]), name] if result["who"] == ME else ""


# --- what the screens show

## Lots I could still bid on.
static func open_lots(c: Collection) -> int:
	return c.lots.filter(func(lot: Dictionary) -> bool:
		return (lot["result"] as Dictionary).is_empty() and lot["asked"] != "copy").size()


## The auction on the Assets tab: its small line.
static func note(state: GameState, assets: Assets) -> String:
	var open := open_lots(state.finances.collection)
	var fills := 0
	for lot: Dictionary in lots_view(state, assets)["lots"]:
		fills += int(lot["fills"])
	if open == 0:
		return TextFormat.line("All sold. Mr Klonk is back next year")
	var text := TextFormat.line("1 lot this year") if open == 1 \
			else TextFormat.line("%d lots this year") % open
	return text if fills == 0 else "%s · %s" % [text, TextFormat.line("1 fills my set") if fills == 1
			else TextFormat.line("%d fill my sets") % fills]


## This year's sale: {"lots": [{"id", "name", "sub", "guess", "start", "short_by" (0 = I can
## start), "fills", "result", "odd": what's wrong with it ("" for nothing), "closed": it's a copy, "ask":
## I haven't decided what to do about that}], "open", "says", "bank", "can_sell", "waits":
## the buyer of my last piece isn't done with me, "sale": this year's, {} before}.
static func lots_view(state: GameState, assets: Assets) -> Dictionary:
	var c := state.finances.collection
	var data := assets.valuables
	var lots: Array[Dictionary] = []
	var open := open_lots(c)
	var says := ""
	for i in c.lots.size():
		var lot := c.lots[i]
		var id := String(lot["id"])
		var result: Dictionary = lot["result"]
		var closed: bool = lot["asked"] == "copy"
		if not Copies.odd_lot(c, id).is_empty():
			says = data.auction_line("odd", i)
		lots.append({
			"id": id,
			"name": data.name_of(id),
			"sub": Collecting.sub_text(data, id, lot),
			"guess": Collecting.range_text(Collecting.worth(c, data, id, lot), lot["known"]),
			"known": lot["known"],
			"start": lot["start"],
			"short_by": maxi(0, int(lot["start"]) - state.player.money),
			"fills": result.is_empty() and not closed and Collecting.fills_set(c, data, id),
			"result": result,
			"odd": data.copy_line(id, "hint") if lot["odd"] else "",
			"closed": closed,
			"ask": not Copies.odd_lot(c, id).is_empty(),
		})
	return {
		"lots": lots,
		"open": open,
		"says": says if not says.is_empty()
				else data.auction_line("hello" if open > 0 else "over", state.year),
		"bank": state.player.money,
		"can_sell": can_sell(state) and not c.pieces.is_empty(),
		"waits": not c.returned.is_empty(),
		"sale": c.sale if sold_this_year(state) else {},
	}


## What doesn't change while a piece is up: {"id", "name", "sub", "mine", "no" (0 = mine), "of",
## "who", "low", "high" (my guess), "guess" (text), "start", "floor"}.
static func room_view(state: GameState, assets: Assets, live: Dictionary) -> Dictionary:
	var c := state.finances.collection
	var data := assets.valuables
	var id := String(live["id"])
	var at := c.lot_index(id)
	var piece: Dictionary = Copies.as_real(c.pieces[id]) if live["mine"] else c.lots[at]
	var amount := Collecting.worth(c, data, id, piece)
	var ends := Collecting.worth_range(amount, piece["known"])
	return {
		"id": id,
		"name": data.name_of(id),
		"sub": Collecting.sub_text(data, id, piece),
		"mine": live["mine"],
		"no": 0 if live["mine"] else at + 1,
		"of": c.lots.size(),
		"who": live["who"],
		"low": ends[0],
		"high": ends[1],
		"guess": Collecting.range_text(amount, piece["known"]),
		"start": live["start"],
		"floor": live["floor"],
	}


## The room for a piece of mine that is about to go up (see room_view).
static func sale_room(state: GameState, assets: Assets, id: String, floor: int) -> Dictionary:
	var c := state.finances.collection
	return room_view(state, assets, {"id": id, "mine": true, "floor": floor,
			"who": _crowd(c, assets.valuables, id, true),
			"start": rounded(Collecting.worth(c, assets.valuables, id,
					Copies.as_real(c.pieces[id])) * START)})


## Where the bidding stands, when I come back to a lot.
static func resume(assets: Assets, live: Dictionary) -> Dictionary:
	if String(live["leader"]).is_empty():
		return _step(live, 0, _starts_at(live))
	return _step(live, 0, TextFormat.line(String(assets.valuables.rival(live["leader"])["bids"]))
			% TextFormat.money(live["price"]) + " " + TextFormat.line("Do I hear more?"))


## How it ended: {"title", "art" (icon), "text", "facts": [[name, value, trend?]], "go" (the
## button), "then": where it leads ("auction", "shelves" or "full_set")}. room: its room_view.
static func result_view(state: GameState, assets: Assets, room: Dictionary) -> Dictionary:
	if room["mine"]:
		return _sale_result(state, assets)
	var c := state.finances.collection
	var data := assets.valuables
	var id := String(room["id"])
	var result: Dictionary = c.lots[c.lot_index(id)]["result"]
	var price := int(result["price"])
	var out := {"art": "valuables/" + id, "go": TextFormat.line("Back to the lots"),
			"then": "auction", "facts": []}
	if price == 0:
		out.merge({"title": TextFormat.line("Nobody wanted it"), "text": data.auction_line("none")})
		return out
	var facts: Array = [[TextFormat.line("The hammer fell at"), TextFormat.money(price)]]
	var bank := TextFormat.money(state.player.money)
	if result["who"] == ME:
		var full := int(c.full_sets.get(data.piece(id)["kind"], -1)) == state.player.age \
				and Collecting.is_full(c, data, data.piece(id)["kind"])
		facts.append([TextFormat.line("My guess"), room["guess"]])
		facts.append([TextFormat.line("Left in the bank"), bank])
		out.merge({"title": TextFormat.line("Klonk! It's mine"), "facts": facts,
				"text": TextFormat.line(
				"It joins the other four. The whole set is together now, and worth half more for it.")
				if full else "%s. %s" % [room["name"], data.auction_line("won", price)]}, true)
		if full:
			out.merge({"go": TextFormat.line("See the full set"), "then": "full_set"}, true)
		return out
	var rival := data.rival(result["who"])
	facts.append([TextFormat.line("I stopped at"), TextFormat.line("No bid")
			if int(result["last"]) == 0 else TextFormat.money(result["last"])])
	facts.append([TextFormat.line("Still in the bank"), bank])
	out.merge({"title": TextFormat.line("%s got it") % TextFormat.line(String(rival["full"])),
			"art": "auction/" + String(rival["id"]), "facts": facts,
			"text": TextFormat.line("That's more than I think it's worth. I'll sleep fine. Probably.")
			if price > int(room["high"]) else TextFormat.line(String(rival["got"]))}, true)
	return out


static func _sale_result(state: GameState, assets: Assets) -> Dictionary:
	var c := state.finances.collection
	var sale := c.sale
	var price := int(sale["price"])
	if sale["home"]:
		return {"title": TextFormat.line("It's coming home"), "art": "valuables/" + String(sale["id"]),
				"text": TextFormat.line("Not one bid. We don't talk about it.") if price == 0
				else TextFormat.line("The last bid was %s. I said not below %s, and I meant it, mostly.")
				% [TextFormat.money(price), TextFormat.money(sale["floor"])],
				"facts": [[TextFormat.line("The house keeps"), TextFormat.line("Nothing")],
				[TextFormat.line("Try again"), TextFormat.line("At next year's sale")]],
				"go": TextFormat.line("Back on the shelf"), "then": "shelves"}
	var rival := assets.valuables.rival(sale["who"])
	var share := my_share(price)
	var facts: Array[Array] = [[TextFormat.line("The hammer fell at"), TextFormat.money(price)],
			[TextFormat.line("The house keeps"), TextFormat.money(price - share)],
			[TextFormat.line("I get"), TextFormat.money(share)]]
	if int(sale["paid"]) > 0:  # else it was a present or a find
		facts.append([TextFormat.line("I paid"), TextFormat.money(sale["paid"])])
		facts.append([TextFormat.line("That makes"),
				TextFormat.money(absi(share - int(sale["paid"]))), signi(share - int(sale["paid"]))])
	return {"title": TextFormat.line(String(rival["sold"])), "art": "auction/" + String(rival["id"]),
			"text": TextFormat.line(String(rival["took"])),
			"facts": facts,
			"go": TextFormat.line("OK"), "then": "auction"}


## What to suggest as the least I'd take: {"id", "name", "guess" (text), "known", "paid", "got",
## "fair", "proud", "mine" (where my own price starts)}.
static func least_view(state: GameState, assets: Assets, id: String) -> Dictionary:
	var c := state.finances.collection
	var piece: Dictionary = Copies.as_real(c.pieces[id])
	var amount := Collecting.worth(c, assets.valuables, id, piece)
	var fair := _price_with(c, assets.valuables, id, FAIR_CHANCE)
	var proud := maxi(above(fair), _price_with(c, assets.valuables, id, PROUD_CHANCE))
	return {
		"id": id,
		"name": assets.valuables.name_of(id),
		"guess": Collecting.range_text(amount, piece["known"]),
		"known": piece["known"],
		"paid": piece["paid"],
		"got": piece["got"],
		"fair": fair,
		"proud": proud,
		"mine": rounded((fair + proud) / 2.0),
	}


## How likely one of my pieces is sold if I want at least this much, as far as anyone can tell
## from the regulars' habits.
static func sale_chance(c: Collection, data: Valuables, id: String, floor: int) -> float:
	var piece: Dictionary = Copies.as_real(c.pieces[id])
	var share := float(floor) / Collecting.worth(c, data, id, piece)
	var who := _crowd(c, data, id, true)
	if Copies.is_known(c.pieces[id]):
		who.erase("odile")
	var sum := 0.0
	const PARTS := 12
	for i in PARTS:
		var guess := 1.0 if piece["known"] \
				else lerpf(Collecting.GUESS_MIN, Collecting.GUESS_MAX, (i + 0.5) / PARTS)
		var nobody := 1.0
		for rival: String in who:
			nobody *= _below(rival, share, 1.0 / guess)
		sum += 1.0 - nobody
	return sum / PARTS


# How likely a rival's limit is below this share of the guess. truth: against the guess, too.
static func _below(rival: String, share: float, truth: float) -> float:
	match rival:
		"theo":
			return _part(THEO_MIN, THEO_MAX, share)
		"otto":
			return _part(OTTO_MIN, OTTO_MAX, share)
		"quill":
			return float(truth * QUILL < share)
		"plum":
			return _part(PLUM_MIN * truth, PLUM_MAX * truth, share)
		"phone":
			return lerpf(_part(CALLER_LOW_MIN, CALLER_LOW_MAX, share),
					_part(CALLER_HIGH_MIN, CALLER_HIGH_MAX, share), CALLER_KEEN)
	return float(Collecting.DEALER_PAYS < share)


static func _part(from: float, to: float, at: float) -> float:
	return clampf(inverse_lerp(from, to, at), 0.0, 1.0)


# The highest round price that still sells with this chance.
static func _price_with(c: Collection, data: Valuables, id: String, chance: float) -> int:
	var price := rounded(Collecting.worth(c, data, id, Copies.as_real(c.pieces[id]))
			* CALLER_HIGH_MAX)
	while price > 2 and sale_chance(c, data, id, price) < chance:
		price = below(price)
	return price
