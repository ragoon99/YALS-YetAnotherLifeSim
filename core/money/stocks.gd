class_name Stocks
extends RefCounted
## Buying and selling shares, and what the market and company sheets show. The prices and what
## I own are in StockMarket (state.finances.stocks), the companies in Companies.

const FEE := 0.01
const MIN_FEE := 1
const START_COUNT := 10  # shares suggested on a buying sheet
const AUTO_AMOUNTS: Array[int] = [0, 500, 1000, 5000]
const AUTO_FLOOR := 2000  # no yearly buying with less than this in the bank
const BUST_HAPPINESS := -3
## Change (percent) beyond which a company looks pleased or worried.
const COIN_BUST_HAPPINESS := -6
## Funds from before they had a price each -> what they are on the market now.
const OLD_FUNDS := {Companies.FUND: Companies.FUND, "crypto": "moon"}
const MOOD_CHANGE := 2
const FALLS_HARD := 1.1
const FALLS_A_LITTLE := 0.7


## Opens the market if it isn't yet, and lists the companies of where I live. Money in an old
## fund becomes shares or coins of it; what's left over goes to the bank.
static func sync(state: GameState, assets: Assets) -> void:
	var data := assets.companies
	if not data.is_ready():
		return
	var f := state.finances
	var region := data.region_of(state.country, Countries.region(state, state.country))
	if not f.stocks.is_open():
		f.stocks.open(data, state.year, region, hash(str(state.rng.to_dict())))
	f.stocks.move_to(data, region)
	f.stocks.meet_bosses(data, state.year)
	if f.stocks.wild.is_empty():
		WildMarket.update(f.stocks, data, state.year)
	for old: String in OLD_FUNDS:
		var id: String = OLD_FUNDS[old]
		if not f.investments.has(old) or not f.stocks.is_trading(id):
			continue
		var value := int(f.investments[old])
		var count := value / f.stocks.price(id)
		var kept := count * f.stocks.price(id)
		var put_in := int(f.put_in.get(old, value))
		if count > 0:
			f.stocks.add_shares(id, count, roundi(float(put_in) * kept / value))
		state.player.money += value - kept
		f.forget(old)


## The market's year: dividends to the bank, new prices and stories. Tells the log about splits
## and how stories ended. people: for the names of new bosses.
## Returns the companies of mine that went bankrupt (see StockMarket.move_year).
static func year(state: GameState, assets: Assets, people: People = null) -> Array[Dictionary]:
	var stocks := state.finances.stocks
	var gone: Array[Dictionary] = []
	if not stocks.is_open():
		return gone
	var happened := stocks.move_year(assets.companies, World.investment_shift(state),
			Bonuses.number(state.bonuses, "investment_return"), state.year)
	state.player.money += stocks.paid_total()
	for item in happened:
		if item["event"] == "bust":
			gone.append(item)
			continue
		state.log_entry(TextFormat.line("%s split its shares in two. I own %d now, worth the same.")
				% [assets.companies.name_of(item["id"]), stocks.shares(item["id"])])
	for id in stocks.tell_stories(assets.companies, state.year, people,
			Countries.region(state, state.country)):
		state.log_entry(CompanyStories.ending(state, assets, id))
	return gone


## Buys fund shares for the yearly amount, after the year's bills are paid.
static func invest_yearly(state: GameState, assets: Assets) -> void:
	var stocks := state.finances.stocks
	if stocks.auto <= 0 or state.player.money < AUTO_FLOOR or not can_trade(state):
		return
	var count := mini(stocks.auto / stocks.price(Companies.FUND),
			max_buy(state, assets, Companies.FUND))
	if count > 0:
		_buy(state, Companies.FUND, count)


static func can_trade(state: GameState) -> bool:
	return state.player.alive and state.player.age >= Money.MIN_AGE \
			and state.finances.stocks.is_open() and not state.legal.in_prison()


## True if shares of it are for sale where I live.
static func is_for_sale(state: GameState, assets: Assets, id: String) -> bool:
	var stocks := state.finances.stocks
	return id == Companies.FUND or id in stocks.listed(assets.companies) \
			or (assets.companies.is_coin(id) and stocks.is_trading(id))


static func fee(amount: int) -> int:
	return maxi(MIN_FEE, roundi(amount * FEE)) if amount > 0 else 0


## What buying costs, fee included.
static func buy_cost(state: GameState, id: String, count: int) -> int:
	var amount := count * state.finances.stocks.price(id)
	return amount + fee(amount)


static func max_buy(state: GameState, assets: Assets, id: String) -> int:
	var money := state.player.money
	if money <= 0 or not is_for_sale(state, assets, id):
		return 0
	# The fee is rounded, so start just above and step down.
	var count := floori(money / (1.0 + FEE) / state.finances.stocks.price(id)) + 1
	while count > 0 and buy_cost(state, id, count) > money:
		count -= 1
	return mini(count, room_for(state, assets, id))


## How many more of it I'm allowed to have.
static func room_for(state: GameState, assets: Assets, id: String) -> int:
	var limit := int(assets.companies.get_def(id).get("limit", 0))
	return maxi(0, limit - state.finances.stocks.shares(id)) if limit > 0 else 0x7FFFFFFF


## What selling gives: {"amount", "gain" (before fee and tax), "taken" (fee and tax), "get"}.
static func sell_quote(state: GameState, id: String, count: int) -> Dictionary:
	var stocks := state.finances.stocks
	var amount := count * stocks.price(id)
	var gain := amount - roundi(float(stocks.cost(id)) * count / maxi(1, stocks.shares(id)))
	var rate := maxf(Countries.tax_rate(state) - FinanceSystem.tax_cut(state), 0.0)
	var taken := mini(amount, fee(amount) + roundi(maxi(gain, 0) * rate))
	return {"amount": amount, "gain": gain, "taken": taken, "get": amount - taken}


## Buys ("buy") or sells ("sell") shares. Returns what happened, "" if it can't be done.
static func trade(state: GameState, assets: Assets, side: String, id: String, count: int) -> String:
	var stocks := state.finances.stocks
	if count <= 0 or not can_trade(state):
		return ""
	var name := assets.companies.name_of(id)
	var how_many := shares_text(count, assets.companies.unit_of(id))
	if side == "buy":
		if count > max_buy(state, assets, id):
			return ""
		var cost := buy_cost(state, id, count)
		_buy(state, id, count)
		return TextFormat.line("I bought %s of %s for %s.") % [
				how_many, name, TextFormat.money(cost)]
	if side != "sell" or count > stocks.shares(id):
		return ""
	var quote := sell_quote(state, id, count)
	stocks.sell(id, count, quote["get"], state.player.age)
	state.player.money += int(quote["get"])
	return TextFormat.line("I sold %s of %s and got %s.") % [
			how_many, name, TextFormat.money(quote["get"])]


static func set_auto(state: GameState, amount: int) -> void:
	if amount in AUTO_AMOUNTS:
		state.finances.stocks.auto = amount


## "1 share", "12 shares", "12 coins". unit: from Companies.unit_of().
static func shares_text(count: int, unit := "share") -> String:
	if unit == "coin":
		return TextFormat.line("1 coin") if count == 1 else TextFormat.line("%d coins") % count
	return TextFormat.line("1 share") if count == 1 else TextFormat.line("%d shares") % count


## One company as a row: {"id", "name", "kind", "price", "change", "percent" (this year's),
## "past" (prices, oldest first), "mood": "good" | "flat" | "bad", "shares", "unit",
## "new": it only just joined, "calm": small moves should look small}.
static func row(state: GameState, assets: Assets, id: String) -> Dictionary:
	var stocks := state.finances.stocks
	var percent := stocks.percent(id)
	return {
		"id": id,
		"name": assets.companies.name_of(id),
		"kind": TextFormat.line(String(assets.companies.get_def(id).get("kind", ""))),
		"price": stocks.price(id),
		"change": stocks.change(id),
		"percent": percent,
		"past": stocks.past(id),
		"mood": "good" if percent > MOOD_CHANGE else "bad" if percent < -MOOD_CHANGE else "flat",
		"shares": stocks.shares(id),
		"unit": assets.companies.unit_of(id),
		"new": stocks.past(id).size() == 1,
		"calm": assets.companies.is_coin(id),
	}


## This year's stories: rows with "text" on top.
static func news(state: GameState, assets: Assets) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for item in state.finances.stocks.news:
		if not state.finances.stocks.is_trading(item["id"]):
			continue
		var told := row(state, assets, item["id"])
		told["text"] = TextFormat.line(item["text"])
		out.append(told)
	return out


## The market sheet: {"bank", "moves" (rows, the biggest change first), "news" (see news()),
## "sections": [{"title", "note", "rows"}]}.
static func market_view(state: GameState, assets: Assets) -> Dictionary:
	var data := assets.companies
	var stocks := state.finances.stocks
	var make := func(id: String) -> Dictionary: return row(state, assets, id)
	var world := data.worldwide().filter(stocks.is_trading).map(make)
	var near := data.local(stocks.region).filter(stocks.is_trading).map(make)
	var fund := [row(state, assets, Companies.FUND)]
	var coins := WildMarket.coins(stocks, data).map(make)
	var moves: Array = (world + near + fund + coins).filter(
			func(r: Dictionary) -> bool: return not r["new"])
	moves.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return absi(int(a["percent"])) > absi(int(b["percent"])))
	var sections: Array[Dictionary] = [
		{"title": TextFormat.line("Worldwide"), "note": TextFormat.line("Price a share"), "rows": world}]
	if not near.is_empty():
		sections.append({"title": data.region_title(stocks.region), "note": "", "rows": near})
	sections.append({"title": TextFormat.line("Fund"), "note": "", "rows": fund})
	if not coins.is_empty():
		sections.append({"title": TextFormat.line("Crypto"),
				"note": TextFormat.line("Price a coin"), "rows": coins})
	return {
		"bank": state.player.money,
		"moves": moves,
		"news": news(state, assets),
		"sections": sections,
	}


## One company's sheet: its row, plus {"sub", "ages" (of "past"), "pays",
## "pays_trend", "bad" (what a bad economy does; "" for the fund), "bad_trend", "owned",
## "can_buy", "can_sell", "auto" (-1 when it can't be set), "trading": false once bankrupt}.
## Crypto has "facts" ([{"name", "text", "trend"}]) or a "leaflet" (see WildMarket) instead of
## "pays" and "bad".
static func company_view(state: GameState, assets: Assets, id: String) -> Dictionary:
	var stocks := state.finances.stocks
	var data := assets.companies
	var def := data.get_def(id)
	if def.is_empty() or not stocks.is_trading(id):
		return {}
	var out := row(state, assets, id)
	var is_fund := id == Companies.FUND
	var local := String(def.get("region", ""))
	out["sub"] = TextFormat.line("A bit of every company · steady, slow") if is_fund \
			else "%s · %s" % [out["kind"], TextFormat.line("worldwide") if local.is_empty()
			else data.region_title(local).to_lower().left(1) + data.region_title(local).substr(1)]
	var ages: Array[int] = []
	var past: Array[int] = out["past"]
	for i in past.size():
		ages.append(state.player.age - past.size() + 1 + i)
	out["ages"] = ages
	var count := stocks.shares(id)
	out["owned"] = TextFormat.line("Nothing yet") if count == 0 \
			else TextFormat.line("%s, bought at %s") % [shares_text(count, out["unit"]),
			TextFormat.money(roundi(float(stocks.cost(id)) / count))]
	out["can_buy"] = is_for_sale(state, assets, id)
	out["can_sell"] = count > 0
	out["auto"] = stocks.auto if is_fund else -1
	if data.is_coin(id):
		var years := WildMarket.age_of(stocks, def, state.year)
		out["sub"] = TextFormat.line("Crypto · 1 year old") if years == 1 \
				else TextFormat.line("Crypto · %d years old") % years
		out["leaflet"] = WildMarket.leaflet(stocks, data, id, state.year)
		var facts: Array[Dictionary] = []
		facts.assign(def.get("facts", []))
		out["facts"] = facts
		return out
	var share := float(def["dividend"])
	var mine := stocks.dividend(data, id)
	out["pays"] = TextFormat.line("Nothing, it all goes into growing") if share <= 0.0 \
			else TextFormat.line("About %s") % TextFormat.money(mine) if mine > 0 \
			else TextFormat.line("%d%% of the price") % roundi(share * 100.0)
	out["pays_trend"] = 1 if share > 0.0 else 0
	var sway := float(def["sway"])
	out["bad"] = "" if is_fund else TextFormat.line("Falls hard") if sway > FALLS_HARD \
			else TextFormat.line("Falls a little") if sway > FALLS_A_LITTLE \
			else TextFormat.line("Barely notices")
	out["bad_trend"] = -1 if sway > FALLS_HARD else 0 if sway > FALLS_A_LITTLE else 1
	return out


## My shares on the Assets tab: {} without any, else {"total", "gain" (money this year),
## "past" (worth of today's shares over the years), "ages", "rows" (rows with "worth" and
## "gain"), "paid" (dividends this year), "payers" ("Index fund $120, Beige Foods $40"), "new": the
## year's line hasn't been seen, "news": stories, "listed": how many are on the market}.
static func shares_view(state: GameState, assets: Assets) -> Dictionary:
	var stocks := state.finances.stocks
	var ids := stocks.owned()
	if ids.is_empty():
		return {}
	var rows: Array[Dictionary] = []
	var gain := 0
	for id in ids:
		var r := row(state, assets, id)
		r["worth"] = stocks.worth(id)
		r["gain"] = stocks.shares(id) * stocks.change(id)
		gain += int(r["gain"])
		rows.append(r)
	var payers: Array[String] = []
	for id: String in stocks.paid:
		payers.append("%s %s" % [assets.companies.name_of(id),
				TextFormat.money(int(stocks.paid[id]))])
	var past := stocks.total_past()
	var ages: Array[int] = []
	for i in past.size():
		ages.append(state.player.age - past.size() + 1 + i)
	return {
		"total": stocks.total(),
		"gain": gain,
		"past": past,
		"ages": ages,
		"rows": rows,
		"paid": stocks.paid_total(),
		"payers": ", ".join(payers),
		"new": stocks.seen_age != state.player.age,
		"news": news(state, assets).size(),
		"listed": stocks.listed(assets.companies).size() + 1
				+ WildMarket.coins(stocks, assets.companies).size(),
	}


static func _buy(state: GameState, id: String, count: int) -> void:
	var stocks := state.finances.stocks
	state.player.money -= buy_cost(state, id, count)
	stocks.buy(id, count, count * stocks.price(id), state.player.age)
