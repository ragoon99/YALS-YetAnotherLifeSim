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
	if not f.stocks.wild.has("coin_year"):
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
	Ledger.note(state, "dividends", stocks.paid_total())
	for id in WildMarket.crazes(stocks, assets.companies, false):
		if stocks.shares(id) > 0:
			state.log_entry(TextFormat.line(String(assets.companies.get_def(id)["hit"]))
					% TextFormat.money(stocks.price(id)))
	for item in happened:
		if item["event"] == "bust" and _sold_in_time(state, assets, item):
			continue
		if item["event"] == "bust":
			gone.append(item)
			continue
		state.log_entry(TextFormat.line("%s split its shares in two. I own %d now, worth the same.")
				% [assets.companies.name_of(item["id"]), stocks.shares(item["id"])])
	for id in stocks.tell_stories(assets.companies, state.year, people,
			Countries.region(state, state.country)):
		state.log_entry(CompanyStories.ending(state, assets, id))
	if Perks.has(state, "high_places"):
		_hear_whisper(state, assets)
	return gone


# Market Instincts: I sold my shares of a company the day before it went under.
static func _sold_in_time(state: GameState, assets: Assets, item: Dictionary) -> bool:
	if not Perks.is_ready(state, "market_instincts") or assets.companies.is_coin(item["id"]):
		return false
	Perks.use(state, "market_instincts")
	var got := int(item["lost"])
	state.player.money += got
	Ledger.note(state, "shares", got)
	Perks.tell(state, {"kicker": "One day early", "perk": "market_instincts", "art": "chart",
			"text": TextFormat.line("%s went bankrupt this morning. I sold all my shares yesterday, because of a feeling in my knee.")
					% assets.companies.name_of(item["id"]),
			"chip": TextFormat.line("My shares +%s") % TextFormat.money(got)})
	return true


# Friends in High Places: which way one of my shares goes next year.
static func _hear_whisper(state: GameState, assets: Assets) -> void:
	var stocks := state.finances.stocks
	stocks.hear(assets.companies)
	if stocks.whisper.is_empty():
		return
	var name := assets.companies.name_of(stocks.whisper["company"])
	state.log_with({"art": "phone"}, (TextFormat.line("A friend in a high place called. %s goes up next year. Then we talked about the weather, loudly.")
			if stocks.whisper["good"] else
			TextFormat.line("A friend in a high place called. %s goes down next year. Then we talked about the weather, loudly.")) % name)


## Buys fund shares for the yearly amount, after the year's bills are paid.
static func invest_yearly(state: GameState, assets: Assets) -> void:
	var stocks := state.finances.stocks
	if stocks.auto <= 0 or state.player.money < AUTO_FLOOR or not can_trade(state):
		return
	var count := mini(stocks.auto / stocks.price(Companies.FUND),
			max_buy(state, assets, Companies.FUND))
	if count > 0:
		buy_now(state, Companies.FUND, count)


static func can_trade(state: GameState) -> bool:
	return state.player.alive and state.player.age >= Money.MIN_AGE \
			and state.finances.stocks.is_open() and not state.legal.in_prison()


## True if shares of it are for sale where I live.
static func is_for_sale(state: GameState, assets: Assets, id: String) -> bool:
	var stocks := state.finances.stocks
	return id == Companies.FUND or id in stocks.listed(assets.companies) \
			or (stocks.is_trading(id) and (assets.companies.is_coin(id)
			or assets.companies.is_newcomer(id)
			or (assets.companies.is_craze(id) and not WildMarket.is_over(stocks, id))))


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
	var wild := state.finances.stocks.wild_of(id)
	if wild.has("good") and int(wild["born"]) == state.year:
		limit = WildMarket.FIRST_COUNT
	if knows_too_much(state, id):
		return 0
	return maxi(0, limit - state.finances.stocks.shares(id)) if limit > 0 else 0x7FFFFFFF


## I was told a secret about it this year: buying more would be a crime.
static func knows_too_much(state: GameState, id: String) -> bool:
	var secret := state.finances.stocks.secret
	return secret.get("company", "") == id and int(secret["age"]) == state.player.age


## Why I can't buy any of it, though it's for sale.
static func cant_buy_note(state: GameState, assets: Assets, id: String) -> String:
	if knows_too_much(state, id):
		return TextFormat.line("I know too much to buy this one this year")
	if room_for(state, assets, id) == 0:
		return TextFormat.line("They won't sell me more")
	return TextFormat.line("Not enough in the bank")


## What selling gives: {"amount", "gain" (before fee and tax), "taken" (fee and tax), "get"}.
static func sell_quote(state: GameState, id: String, count: int) -> Dictionary:
	var stocks := state.finances.stocks
	var amount := count * stocks.price(id)
	var gain := amount - roundi(float(stocks.cost(id)) * count / maxi(1, stocks.shares(id)))
	var rate := maxf(FinanceSystem.tax_rate(state) - FinanceSystem.tax_cut(state), 0.0)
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
		buy_now(state, id, count)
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
	match unit:
		"coin":
			return TextFormat.line("1 coin") if count == 1 else TextFormat.line("%d coins") % count
		"tin":
			return TextFormat.line("1 tin") if count == 1 else TextFormat.line("%d tins") % count
		"bag":
			return TextFormat.line("1 bag") if count == 1 else TextFormat.line("%d bags") % count
	return TextFormat.line("1 share") if count == 1 else TextFormat.line("%d shares") % count


## One company as a row: {"id", "name", "kind", "price", "change", "percent" (this year's),
## "past" (prices, oldest first), "mood": "good" | "flat" | "bad", "shares", "unit",
## "not_sold": why I can't buy it when it isn't for sale, "new": it only just joined, "calm": small moves
## should look small}.
static func row(state: GameState, assets: Assets, id: String) -> Dictionary:
	var stocks := state.finances.stocks
	var percent := stocks.percent(id)
	return {
		"id": id,
		"name": assets.companies.name_of(id),
		"kind": TextFormat.line("Nobody wants any now") if WildMarket.is_over(stocks, id)
				else TextFormat.line(String(assets.companies.get_def(id).get("kind", ""))),
		"price": stocks.price(id),
		"change": stocks.change(id),
		"percent": percent,
		"past": stocks.past(id),
		"not_sold": TextFormat.line("Not sold where I live now. I can still sell mine."),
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
	var ids_of := func(defs: Array[Dictionary]) -> Array:
		return defs.map(func(def: Dictionary) -> String: return def["id"])
	var newcomers: Array = ids_of.call(data.newcomers)
	var world := (data.worldwide() + newcomers).filter(stocks.is_trading).map(make)
	var near := data.local(stocks.region).filter(stocks.is_trading).map(make)
	var fund := [row(state, assets, Companies.FUND)]
	var coins := WildMarket.coins(stocks, data).map(make)
	var crazes := WildMarket.crazes(stocks, data, false).map(make)
	var over := WildMarket.crazes(stocks, data, true).map(make)
	var moves: Array = (world + near + fund + crazes + coins).filter(
			func(r: Dictionary) -> bool: return not r["new"])
	moves.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return absi(int(a["percent"])) > absi(int(b["percent"])))
	var sections: Array[Dictionary] = [
		{"title": TextFormat.line("Worldwide"), "note": TextFormat.line("Price a share"), "rows": world}]
	if not near.is_empty():
		sections.append({"title": data.region_title(stocks.region), "note": "", "rows": near})
	sections.append({"title": TextFormat.line("Fund"), "note": "", "rows": fund})
	if not crazes.is_empty():
		sections.append({"title": TextFormat.line("This year's craze"),
				"note": TextFormat.line("Price a tin") if crazes[0]["unit"] == "tin"
				else TextFormat.line("Price a bag"), "rows": crazes})
	if not over.is_empty():
		sections.append({"title": TextFormat.line("Old crazes"), "note": "", "rows": over})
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
## Crazes and crypto have "facts" ([{"name", "text", "trend"}]) or a "leaflet" (see WildMarket)
## instead of "pays" and "bad"; a craze also "story", its news.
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
	if stocks.whisper.get("company", "") == id:
		out["whisper"] = TextFormat.line("A friend in a high place says it goes up next year.") \
				if stocks.whisper["good"] \
				else TextFormat.line("A friend in a high place says it goes down next year.")
	if data.is_craze(id):
		out["not_sold"] = TextFormat.line("The shops have stopped selling it. I can still sell mine.")
		out["sub"] = TextFormat.line("An old craze") if WildMarket.is_over(stocks, id) \
				else TextFormat.line("This year's craze")
		out["story"] = WildMarket.craze_news(stocks, data, id, state.year)
		var truths: Array[Dictionary] = []
		truths.assign(def["facts"])
		out["facts"] = truths
		return out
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


## My shares on their sheet: {} without any, else {"total", "gain" (money this year),
## "past" (worth of today's shares over the years), "ages", "rows" (rows with "worth" and
## "gain"), "paid" (dividends this year), "payers" ("Index fund $120, Beige Foods $40"), "new": the
## year's line hasn't been seen}.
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
	}


## How many things there are to buy on the market.
static func listed_count(state: GameState, assets: Assets) -> int:
	var stocks := state.finances.stocks
	return stocks.listed(assets.companies).size() + 1 \
			+ WildMarket.coins(stocks, assets.companies).size() \
			+ WildMarket.crazes(stocks, assets.companies, false).size() \
			+ assets.companies.newcomers.filter(func(def: Dictionary) -> bool:
				return stocks.is_trading(def["id"])).size()


## Buys without asking whether I may.
static func buy_now(state: GameState, id: String, count: int) -> void:
	var stocks := state.finances.stocks
	state.player.money -= buy_cost(state, id, count)
	stocks.buy(id, count, count * stocks.price(id), state.player.age)
