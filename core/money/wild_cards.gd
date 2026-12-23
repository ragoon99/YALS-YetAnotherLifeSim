class_name WildCards
extends RefCounted
## Cards about crazes and new companies: a craze starts and I can join in or not, a company has
## its first day on the market, and later how each went. They only start on a card, so nothing is
## missed. See WildMarket for what their prices do.

const CRAZE := "craze"
const FIRST := "first_day"
const CRAZE_GAP := 7  # years between two, at least
const CRAZE_CHANCE := 0.25
const FIRST_GAP := 8
const FIRST_CHANCE := 0.15
const MIN_AGE := 18
const POCKET_MONEY := 100
const CRAZE_COUNT := 20
const LOGIC := 45
## What the small print told me.
const ASKED: Array[String] = ["", "good", "bad", "unclear"]
const PAINTED_HAPPINESS := 2
const BURST_HAPPINESS := -3
const HIT_HAPPINESS := 3
const FLOP_HAPPINESS := -2


## How this year ended for my craze or my new company, as CompanyEvents.pick gives it, or {}.
static func result(state: GameState, assets: Assets) -> Dictionary:
	var stocks := state.finances.stocks
	for id in stocks.owned():
		var wild := stocks.wild_of(id)
		var def := assets.companies.get_def(id)
		if int(wild.get("burst", 0)) == state.year and state.year > 0:
			stocks.note_asked(id)
			var text := TextFormat.line(String(def["burst"])) % Stocks.shares_text(
					stocks.shares(id), assets.companies.unit_of(id))
			return _went(state, assets, id, stocks.shares(id), text, BURST_HAPPINESS)
		if int(wild.get("bought", 0)) > 0 and int(wild["born"]) == state.year - 1:
			var good := int(wild["good"]) == 1
			return _went(state, assets, id, mini(int(wild["bought"]), stocks.shares(id)),
					TextFormat.line(String(def["hit" if good else "flop"])),
					HIT_HAPPINESS if good else FLOP_HAPPINESS)
	return {}


## Something new starts, as a pending event, or {}.
static func start(state: GameState, assets: Assets) -> Dictionary:
	var stocks := state.finances.stocks
	var data := assets.companies
	if state.player.age < MIN_AGE or state.player.money < POCKET_MONEY:
		return {}
	if state.year - int(stocks.wild.get("first_year", -100)) >= FIRST_GAP:
		var ids := data.newcomers.map(func(d: Dictionary) -> String: return d["id"]).filter(
				func(id: String) -> bool: return not stocks.is_trading(id))
		if not ids.is_empty() and stocks.chance(FIRST_CHANCE):
			var id := String(stocks.choose(ids))
			stocks.wild["first_year"] = state.year
			stocks.launch(data, id, {"born": state.year, "good": int(stocks.chance(0.5)),
					"bought": 0, "asked": 0, "told": 1})
			return {"id": FIRST, "target": 0, "company": id}
	if state.year - int(stocks.wild.get("craze_year", -100)) >= CRAZE_GAP:
		var ids := data.crazes.map(func(d: Dictionary) -> String: return d["id"]).filter(
				func(id: String) -> bool:
					return not stocks.is_trading(id) and id != stocks.wild.get("last_craze", ""))
		if not ids.is_empty() and stocks.chance(CRAZE_CHANCE):
			var id := String(stocks.choose(ids))
			stocks.wild["craze_year"] = state.year
			stocks.wild["last_craze"] = id
			stocks.launch(data, id, {"born": state.year, "burst": 0, "told": 1})
			stocks.move_by(id, WildMarket.CRAZE_START)
			return {"id": CRAZE, "target": 0, "company": id}
	return {}


## False once it's over, or I can't buy any.
static func is_valid(state: GameState, assets: Assets, id: String) -> bool:
	return int(state.finances.stocks.wild_of(id).get("born", -1)) == state.year \
			and Stocks.max_buy(state, assets, id) > 0


static func view(state: GameState, assets: Assets, pending: Dictionary) -> Dictionary:
	var id := String(pending["company"])
	var stocks := state.finances.stocks
	var def := assets.companies.get_def(id)
	var is_craze: bool = pending["id"] == CRAZE
	var asked := ASKED[int(stocks.wild_of(id).get("asked", 0))]
	return {
		"id": pending["id"],
		"text": TextFormat.line(String(def["start"])) if asked == "" else _small_print(def, asked),
		"choices": _choices(state, assets, id, is_craze, asked),
		"card": {
			"company": id,
			"mood": "good",
			"kicker": assets.companies.name_of(id),
			"relation": TextFormat.line("This year's craze") if is_craze
					else TextFormat.line("First day on the market"),
		},
	}


## Returns EventEngine.resolve's result; "again": the same card comes back with what's left.
static func resolve(state: GameState, assets: Assets, pending: Dictionary,
		choice_index: int) -> Dictionary:
	var id := String(pending["company"])
	var stocks := state.finances.stocks
	var def := assets.companies.get_def(id)
	var choice: Dictionary = view(state, assets, pending)["choices"][choice_index]
	var count := int(choice.get("count", 0))
	var cost := Stocks.buy_cost(state, id, count)
	var chips: Array[Dictionary] = []
	var text := ""
	match choice["id"]:
		"buy":
			Stocks.trade(state, assets, "buy", id, count)
			if pending["id"] == FIRST:
				stocks.wild_of(id)["bought"] = count
			text = TextFormat.line(String(def["bought"])) % Stocks.shares_text(count,
					assets.companies.unit_of(id))
			chips.append(_bank(cost))
		"use":
			state.player.money -= cost
			var before := int(state.player.stats["happiness"])
			state.player.add_stat("happiness", PAINTED_HAPPINESS)
			text = TextFormat.line(String(def["used"]))
			chips.append(_bank(cost))
			var gained := int(state.player.stats["happiness"]) - before
			if gained > 0:
				chips.append({"kind": "positive",
						"text": "%s +%d" % [TextFormat.line("Happiness"), gained]})
		"ask":
			var clear := state.rng.chance(EventEngine.success_chance(state, _check()))
			var asked := 3 if not clear else 1 if int(stocks.wild_of(id)["good"]) == 1 else 2
			stocks.wild_of(id)["asked"] = asked
			return {"text": _small_print(def, ASKED[asked]), "success": clear, "rolled": true,
					"again": true}
		_:
			text = TextFormat.line(String(def["passed"]))
	state.log_entry(text)
	return {"text": text, "success": true, "rolled": false, "card_chips": chips}


static func _choices(state: GameState, assets: Assets, id: String, is_craze: bool,
		asked: String) -> Array[Dictionary]:
	var def := assets.companies.get_def(id)
	var unit := assets.companies.unit_of(id)
	var price := TextFormat.money(state.finances.stocks.price(id))
	var count := mini(CRAZE_COUNT if is_craze else WildMarket.FIRST_COUNT,
			Stocks.max_buy(state, assets, id))
	var out: Array[Dictionary] = [_choice("buy", TextFormat.line("Buy %s")
			% Stocks.shares_text(count, unit) if is_craze
			else TextFormat.line("Buy %d at the first price") % count,
			TextFormat.line("%s each, %s from the bank") % [price,
			TextFormat.money(Stocks.buy_cost(state, id, count))])]
	out[0]["count"] = count
	if is_craze:
		out.append(_choice("use", TextFormat.line(String(def["use"])),
				TextFormat.line("%s. I'd be the only one") % TextFormat.money(
				Stocks.buy_cost(state, id, 1)), "good"))
		out[1]["count"] = 1
		out.append(_choice("pass", TextFormat.line("Sit this one out"),
				TextFormat.line("Crazes always burst. Nobody knows when")))
		return out
	if asked == "":
		out.append({"id": "ask", "label": TextFormat.line("Read the small print"),
				"hint": EventEngine.choice_hint(state, _check())})
	out.append(_choice("pass", TextFormat.line("Wait and see"),
			TextFormat.line("It stays on the market, at next year's price")))
	return out


static func _choice(id: String, label: String, hint: String, mood := "plain") -> Dictionary:
	return {"id": id, "label": label, "hint": {"text": hint, "mood": mood}}


static func _check() -> Dictionary:
	return {"check": {"attr": "logic", "dc": LOGIC}}


static func _small_print(def: Dictionary, asked: String) -> String:
	return TextFormat.line(String(def["print_" + asked])) if asked != "unclear" else TextFormat.line(
			"I read the small print twice. It was about even smaller print.")


static func _bank(cost: int) -> Dictionary:
	return {"kind": "neutral", "text": "%s −%s" % [TextFormat.line("Bank"), TextFormat.money(cost)]}


static func _went(state: GameState, assets: Assets, id: String, count: int, text: String,
		happiness: int) -> Dictionary:
	var stocks := state.finances.stocks
	var closes := stocks.past(id)
	var change := count * (closes[-1] - closes[-2])
	var percent := stocks.percent(id)
	var good := happiness > 0
	var chips: Array[Dictionary] = []
	if change != 0:
		chips.append({"kind": "positive" if change > 0 else "negative", "text": "%s %s%s" % [
				CompanyEvents.mine(count, assets.companies.unit_of(id)),
				"+" if change > 0 else "−", TextFormat.money(absi(change))]})
	return {
		"text": text,
		"happiness": happiness,
		"card": {
			"company": id,
			"mood": "good" if good else "bad",
			"kicker": assets.companies.name_of(id),
			"trend": ["%s %d%%" % ["▲" if percent > 0 else "▼", absi(percent)], signi(percent)],
			"relation": "",
			"line": closes,
			"chips": chips,
		},
	}
