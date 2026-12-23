class_name CompanyEvents
extends RefCounted
## Cards on the Life page about companies: the owners' vote in a boss's story (CompanyStories),
## hold or sell when my shares double or lose half, what if I had kept them, the milestones about
## shares, tips from people (StockTips) and my car's maker (CarRecall). At most one a year.
## Picking one doesn't draw from the life's own luck.
##
## A card's look: {"company", "mood" (its face), "kicker" (title), "relation" (small, beside it),
## "trend"?: [text, 1 or -1] before that, "line"?: prices for a tiny line, "chart"?: see
## HoldingChart, "boss"? (see CompanyStories.view) or "person"? (with "closeness"): their face
## instead, "chips"?: before what changed, "button"?, "stamp"?: a milestone, "logged"?: how the log says it,
## "milestone"?: its id}.

const VOTE := "vote"
const VOTE_YEARS := 3  # between two votes; the other owners decide the ones I miss
const DOUBLED := "doubled"
const HALVED := "halved"
const MORE_COUNT := 10  # shares offered while they're cheap
const WHAT_IF_YEARS := 2  # a sale is forgotten after this
const WHAT_IF_MOVE := 0.3  # smaller price moves aren't worth a thought
const HALF_GONE := -0.45
const WHAT_IF_HAPPINESS := 2
## Cards that make no sense a year later.
const THIS_YEAR_ONLY: Array[String] = [WildCards.CRAZE, WildCards.FIRST, InsiderTips.ID,
		StockTips.ID]


## This year's card about a company, if there's one: {} for none, a pending event (it has
## "company"), or something to tell: {"text", "happiness", "card"}.
static func pick(state: GameState, assets: Assets) -> Dictionary:
	var stocks := state.finances.stocks
	StockTips.settle(state)
	InsiderTips.settle(state)
	if stocks.card_age == state.player.age or not Stocks.can_trade(state):
		return {}
	var found := InsiderTips.result(state, assets)
	if found.is_empty():
		found = _taken_off(state, assets)
	if found.is_empty():
		found = WildCards.result(state, assets)
	if found.is_empty():
		found = _vote(stocks, state.player.age)
	if found.is_empty():
		found = StockTips.result(state, assets)
	if found.is_empty():
		found = CarRecall.pick(state, assets)
	if found.is_empty():
		found = _hold_or_sell(stocks)
	if found.is_empty():
		found = WildCards.start(state, assets)
	if found.is_empty():
		found = InsiderTips.offer(state, assets)
	if found.is_empty():
		found = _what_if(state, assets)
	if found.is_empty():
		found = StockTips.offer(state, assets)
	if not found.is_empty():
		stocks.card_age = state.player.age
	return found


## A pending event as current_event() gives it: {"id", "text", "choices": [{"id", "label",
## "hint": {"text", "mood"}}], "card"}.
static func view(state: GameState, assets: Assets, pending: Dictionary) -> Dictionary:
	var stocks := state.finances.stocks
	var id := String(pending["company"])
	match pending["id"]:
		VOTE:
			return CompanyStories.vote_view(state, assets, id)
		CarRecall.ID:
			return CarRecall.view(state, assets, id)
		StockTips.ID:
			return StockTips.view(state, assets, id)
		InsiderTips.ID:
			return InsiderTips.view(state, assets, id)
		WildCards.CRAZE, WildCards.FIRST:
			return WildCards.view(state, assets, pending)
	var count := stocks.shares(id)
	var up: bool = pending["id"] == DOUBLED
	var since := stocks.held_since(id)
	var percent := roundi(100.0 * (stocks.worth(id) - stocks.cost(id)) / maxi(1, stocks.cost(id)))
	return {
		"id": pending["id"],
		"text": _doubled_text(state, assets, id, count) if up else _halved_text(assets, stocks, id),
		"choices": _choices(state, assets, id, up),
		"card": {
			"company": id,
			"mood": "good" if up else "bad",
			"kicker": assets.companies.name_of(id),
			"trend": ["%s %d%%" % ["▲" if up else "▼", absi(percent)], 1 if up else -1],
			"relation": TextFormat.line("since I bought") if since < 0
					else TextFormat.line("since I was %d") % since,
			"line": stocks.held_line(id, state.player.age),
		},
	}


## False once the question makes no sense any more (I sold them on the market, say).
static func is_valid(state: GameState, assets: Assets, pending: Dictionary) -> bool:
	var id := String(pending["company"])
	match pending["id"]:
		VOTE:
			return state.finances.stocks.can_vote(id)
		CarRecall.ID:
			return CarRecall.is_valid(state, assets, id)
		StockTips.ID:
			return StockTips.is_valid(state, assets, id)
		InsiderTips.ID:
			return InsiderTips.is_valid(state, id)
		WildCards.CRAZE, WildCards.FIRST:
			return WildCards.is_valid(state, assets, id)
	var level := state.finances.stocks.level(id)
	return level > 0 if pending["id"] == DOUBLED else level < 0


## Does what I chose. Returns EventEngine.resolve's result, plus "card_chips" and "again" (it
## asks once more).
static func resolve(state: GameState, assets: Assets, pending: Dictionary,
		choice_index: int) -> Dictionary:
	var stocks := state.finances.stocks
	var id := String(pending["company"])
	match pending["id"]:
		VOTE:
			return CompanyStories.vote(state, id, choice_index)
		CarRecall.ID:
			return CarRecall.resolve(state, assets, id, choice_index)
		StockTips.ID:
			return StockTips.resolve(state, assets, id, choice_index)
		InsiderTips.ID:
			return InsiderTips.resolve(state, assets, id, choice_index)
		WildCards.CRAZE, WildCards.FIRST:
			return WildCards.resolve(state, assets, pending, choice_index)
	var up: bool = pending["id"] == DOUBLED
	var choice := _choices(state, assets, id, up)[choice_index]
	var count := int(choice["count"])
	var text := ""
	var chips: Array[Dictionary] = []
	match choice["id"]:
		"keep":
			text = TextFormat.line("I held on. From the outside, greed and patience look the same.") \
					if up else TextFormat.line(
					"I held on. I've stopped looking at the price, and at mirrors.")
		"more":
			var price := Stocks.buy_cost(state, id, count)
			text = _joined(Stocks.trade(state, assets, "buy", id, count),
					TextFormat.line("It's not a loss, it's a discount."))
			chips.append(_money_chip(TextFormat.line("Bank"), -price))
		_:
			var paid := stocks.cost(id)
			var get := int(Stocks.sell_quote(state, id, count)["get"])
			var all := count == stocks.shares(id)
			text = Stocks.trade(state, assets, "sell", id, count)
			paid -= stocks.cost(id)
			text = _joined(text, TextFormat.line("Half of me is relieved.") if not all
					else TextFormat.line("Now I just have to never look at the price again.") if up
					else TextFormat.line("It hurt once instead of every day."))
			chips.append(_money_chip(TextFormat.line("Bank"), get))
			if get > paid:
				chips.append({"kind": "positive", "text": TextFormat.line("Profit %s")
						% TextFormat.money(get - paid)})
			elif get < paid:
				chips.append({"kind": "negative", "text": TextFormat.line("Loss %s")
						% TextFormat.money(paid - get)})
	state.log_entry(text)
	return {"text": text, "success": true, "rolled": false, "card_chips": chips}


## The company a milestone about shares is about, or "".
static func milestone_company(state: GameState, milestone: String) -> String:
	var stocks := state.finances.stocks
	for id in stocks.owned():
		if id != Companies.FUND and stocks.is_trading(id) and (stocks.held_through_a_fall(id)
				if milestone == "diamond_hands" else stocks.bought_at_the_top(id)):
			return id
	return ""


## The card for a milestone just earned, {} if it isn't one about shares. prize: its first chip.
static func milestone_card(state: GameState, earned: Dictionary, prize: String) -> Dictionary:
	if earned["id"] not in ["diamond_hands", "bought_the_top"]:
		return {}
	var id := milestone_company(state, earned["id"])
	if id.is_empty():
		return {}
	var stocks := state.finances.stocks
	var proud: bool = earned["id"] == "diamond_hands"
	var line := stocks.held_line(id, state.player.age)
	return {
		"text": TextFormat.line("It lost half, I kept it, and now I'm ahead. I was calm, apart "
				+ "from the screaming.") if proud else TextFormat.line(
				"I bought at the highest price ever. Then everybody else stopped."),
		"happiness": 0,
		"card": {
			"company": id,
			"mood": "good" if proud else "bad",
			"kicker": earned["name"],
			"relation": "",
			"stamp": true,
			"milestone": earned["id"],
			"logged": String(state.life_log[-1]["text"]),
			"chart": {"values": line, "from": TextFormat.money(line[0]),
					"to": TextFormat.money(line[-1])},
			"chips": [{"kind": "neutral", "text": prize},
					{"kind": "positive" if proud else "negative", "text": "%s %s" % [
						mine(stocks.shares(id), state.assets.companies.unit_of(id)),
						TextFormat.money(stocks.worth(id))]}],
		},
	}


# A risky coin of mine took off: its founder doesn't leave before I've had this question.
static func _taken_off(state: GameState, assets: Assets) -> Dictionary:
	var stocks := state.finances.stocks
	var id := WildMarket.risky_coin(stocks, assets.companies)
	if id.is_empty() or not WildMarket.must_ask(stocks, id):
		return {}
	stocks.note_asked(id)
	stocks.wild_of(id)["told"] = 1
	return {"id": DOUBLED, "target": 0, "company": id}


# The owners' vote at the company I own the most of.
static func _vote(stocks: StockMarket, age: int) -> Dictionary:
	if age - stocks.vote_age < VOTE_YEARS:
		return {}
	for id in stocks.owned():
		if stocks.can_vote(id):
			stocks.vote_age = age
			return {"id": VOTE, "target": 0, "company": id}
	return {}


# The shares that moved the most since I was last asked.
static func _hold_or_sell(stocks: StockMarket) -> Dictionary:
	var best := ""
	for id in stocks.owned():
		if id != Companies.FUND and stocks.is_trading(id) and stocks.wants_asking(id) \
				and (best.is_empty() or absi(stocks.level(id)) > absi(stocks.level(best))):
			best = id
	if best.is_empty():
		return {}
	stocks.note_asked(best)
	return {"id": DOUBLED if stocks.level(best) > 0 else HALVED, "target": 0, "company": best}


# The sale that worked out the best or the worst, a year or two later.
static func _what_if(state: GameState, assets: Assets) -> Dictionary:
	var stocks := state.finances.stocks
	var best := ""
	var best_move := 0.0
	for id in stocks.sold():
		var sale := stocks.last_sale(id)
		var years := state.player.age - int(sale["age"])
		if years < 1 or id == Companies.FUND:
			continue
		var worth := _worth_now(stocks, id)
		var move := float(worth) / maxi(1, int(sale["amount"])) - 1.0
		# Tax can turn a price that fell into a sale that wasn't worth it: nothing to say then.
		if absf(move) >= WHAT_IF_MOVE and (worth > int(sale["get"])) == (move > 0.0) \
				and absf(move) > absf(best_move) and years <= WHAT_IF_YEARS:
			best = id
			best_move = move
		elif years >= WHAT_IF_YEARS:
			stocks.forget_sale(id)
	if best.is_empty():
		return {}
	var found := _what_if_card(state, assets, best, best_move)
	stocks.forget_sale(best)
	return found


static func _what_if_card(state: GameState, assets: Assets, id: String,
		move: float) -> Dictionary:
	var stocks := state.finances.stocks
	var sale := stocks.last_sale(id)
	var worth := _worth_now(stocks, id)
	var missed := worth - int(sale["get"])
	var text := ""
	if missed > 0:
		text = (TextFormat.line("Kept, it would be worth %s now. I'm fine. This is my fine face.")
				if int(sale["shares"]) == 1 else TextFormat.line(
				"Kept, they'd be worth %s now. I'm fine. This is my fine face.")) \
				% TextFormat.money(worth)
	elif worth == 0:
		text = TextFormat.line("It went under without me. I've told four people and a bus driver.")
	elif move <= HALF_GONE:
		text = TextFormat.line("It lost half without me. I've told four people and a bus driver.")
	else:
		text = TextFormat.line("It fell without me. I've told four people and a bus driver.")
	var title := TextFormat.line("I sold %s at %d") % [assets.companies.name_of(id), int(sale["age"])]
	# The worth of what I sold: up to two years before, the year I sold, and now.
	var closes := stocks.past(id)
	var at := closes.size() - 1 - (state.player.age - int(sale["age"]))
	var values: Array[int] = []
	for i in range(maxi(0, at - 2), at + 1):
		values.append(closes[i] * int(sale["shares"]))
	values.append(worth)
	return {
		"text": text,
		"happiness": -WHAT_IF_HAPPINESS if missed > 0 else WHAT_IF_HAPPINESS,
		"card": {
			"company": id,
			"mood": "bust" if worth == 0 else "good" if missed > 0 else "bad",
			"kicker": TextFormat.line("What if"),
			"relation": title,
			"logged": "%s. %s" % [title, text],
			"chart": {"values": values, "sold": TextFormat.line("Sold, %s")
					% TextFormat.money(sale["get"]), "to": TextFormat.money(worth)},
			"chips": [{"kind": "negative" if missed > 0 else "positive",
					"text": (TextFormat.line("Missed %s") if missed > 0
					else TextFormat.line("Dodged %s")) % TextFormat.money(absi(missed))}],
			"button": TextFormat.line("Let it go") if missed > 0 else TextFormat.line("Enjoy it"),
		},
	}


static func _worth_now(stocks: StockMarket, id: String) -> int:
	return int(stocks.last_sale(id)["shares"]) * stocks.price(id) if stocks.is_trading(id) else 0


static func _choices(state: GameState, assets: Assets, id: String, up: bool) -> Array[Dictionary]:
	var count := state.finances.stocks.shares(id)
	var one := count == 1
	var def := assets.companies.get_def(id)
	var out: Array[Dictionary] = []
	if up:
		out.append(_choice("keep", 0, TextFormat.line("Keep it") if one
				else TextFormat.line("Keep them all"),
				TextFormat.line(String(def.get("keep", "Could double again. Could also not"))),
				"risky" if def.has("keep") else "plain"))
		if not one:
			out.append(_choice("half", count / 2, TextFormat.line("Sell half"),
					_after_tax(state, id, count / 2), "good"))
		out.append(_choice("all", count, TextFormat.line("Sell it") if one
				else TextFormat.line("Sell them all"), _after_tax(state, id, count), "good"))
		return out
	out.append(_choice("keep", 0, TextFormat.line("Keep it") if one
			else TextFormat.line("Keep them"),
			TextFormat.line("Could come back. Could go to zero"), "plain"))
	var more := mini(MORE_COUNT, Stocks.max_buy(state, assets, id))
	if more > 0:
		out.append(_choice("more", more, TextFormat.line("Buy %d more while it's cheap") % more,
				TextFormat.line("%s from the bank")
				% TextFormat.money(Stocks.buy_cost(state, id, more)), "risky"))
	var hint := TextFormat.line("I get %s. It cost me %s") if one \
			else TextFormat.line("I get %s. They cost me %s")
	out.append(_choice("all", count, TextFormat.line("Sell it") if one
			else TextFormat.line("Sell them all"), hint % [
			TextFormat.money(Stocks.sell_quote(state, id, count)["get"]),
			TextFormat.money(state.finances.stocks.cost(id))], "bad"))
	return out


static func _choice(id: String, count: int, label: String, hint: String, mood: String) -> Dictionary:
	return {"id": id, "count": count, "label": label, "hint": {"text": hint, "mood": mood}}


static func _after_tax(state: GameState, id: String, count: int) -> String:
	return TextFormat.line("I get %s after tax") % TextFormat.money(
			Stocks.sell_quote(state, id, count)["get"])


static func _doubled_text(state: GameState, assets: Assets, id: String, count: int) -> String:
	var stocks := state.finances.stocks
	var unit := assets.companies.unit_of(id)
	var what := ""
	if WildMarket.has_jumped(stocks, id):
		var worth := TextFormat.money(stocks.worth(id))
		what = (TextFormat.line("%s is worth %s.") if count == 1
				else TextFormat.line("%s are worth %s.")) % [mine(count, unit), worth]
		return _joined(what,
				TextFormat.line(String(assets.companies.get_def(id)["jump"])))
	if stocks.level(id) > 1:
		var times := stocks.worth(id) / stocks.cost(id)
		what = (TextFormat.line("%s is worth %d times what I paid.") if count == 1
				else TextFormat.line("%s are worth %d times what I paid.")) % [mine(count, unit), times]
	else:
		what = (TextFormat.line("%s has doubled.") if count == 1
				else TextFormat.line("%s have doubled.")) % mine(count, unit)
	var jokes: Array[String] = [
		TextFormat.line("I've started walking differently."),
		TextFormat.line("I'm telling people it was a plan."),
		TextFormat.line("I looked at a boat online. Just looked."),
	]
	return _joined(what, jokes[(state.player.age + id.length()) % jokes.size()])


static func _halved_text(assets: Assets, stocks: StockMarket, id: String) -> String:
	return _joined(TextFormat.line("I lost half.") if stocks.level(id) > -2
			else TextFormat.line("I've lost most of it."),
			TextFormat.line(String(assets.companies.get_def(id).get("half", ""))))


# "My 12 shares", "My only share"
static func mine(count: int, unit := "share") -> String:
	if count == 1:
		match unit:
			"coin":
				return TextFormat.line("My only coin")
			"tin":
				return TextFormat.line("My only tin")
			"bag":
				return TextFormat.line("My only bag")
		return TextFormat.line("My only share")
	return TextFormat.line("My %s") % Stocks.shares_text(count, unit)


static func _money_chip(label: String, amount: int) -> Dictionary:
	return {"kind": "positive" if amount > 0 else "negative", "text": "%s %s%s" % [
			label, "+" if amount > 0 else "−", TextFormat.money(absi(amount))]}


static func _joined(first: String, second: String) -> String:
	return "%s %s" % [first, second]
