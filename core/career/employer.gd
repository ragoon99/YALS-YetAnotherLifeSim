class_name Employer
extends RefCounted
## My job when it's at one of the companies on the market (Job.employer): a good year there makes
## raises easier, a bad one harder, and when it goes under the job goes too. Which company hires
## me is the market's luck (StockMarket.chance), not the life's own.

const HIRED_CHANCE := 0.5
const OFFER_CHANCE := 0.4
const RAISE_BONUS := 0.1
const HAPPINESS := -8


## A company here with work for this career, or "" for one that isn't on the market.
static func pick(state: GameState, career_id: String, chance: float, except := "") -> String:
	var stocks := state.finances.stocks
	if state.assets == null or not stocks.is_open():
		return ""
	var data := state.assets.companies
	var ids := stocks.listed(data).filter(func(id: String) -> bool:
		var jobs: Array = data.get_def(id).get("jobs", [])
		return id != except and career_id in jobs)
	return String(stocks.choose(ids)) if not ids.is_empty() and stocks.chance(chance) else ""


## Its year for the Work tab: {"id", "name", "mood", "percent", "owned", "text", "tone"},
## or {}.
static func view(state: GameState) -> Dictionary:
	if state.job == null or state.assets == null or state.job.employer.is_empty() \
			or not state.finances.stocks.is_trading(state.job.employer):
		return {}
	var out := Stocks.row(state, state.assets, state.job.employer)
	var shares := int(out["shares"])
	out["owned"] = TextFormat.line("I own no shares") if shares == 0 \
			else TextFormat.line("I own %s") % Stocks.shares_text(shares)
	match out["mood"]:
		"good":
			out["text"] = TextFormat.line("A good year. Raises come easier.")
			out["tone"] = "good"
		"bad":
			out["text"] = TextFormat.line("A bad year. Raises come harder.")
			out["tone"] = "bad"
		_:
			out["text"] = TextFormat.line("A year like any other.")
			out["tone"] = "plain"
	return out


## What its year adds to the odds of a raise.
static func raise_bonus(state: GameState) -> float:
	var tone := String(view(state).get("tone", ""))
	return RAISE_BONUS if tone == "good" else -RAISE_BONUS if tone == "bad" else 0.0


static func raise_reason(state: GameState) -> String:
	return (TextFormat.line("%s had a good year") if raise_bonus(state) > 0.0
			else TextFormat.line("%s had a bad year")) % view(state)["name"]


## True once the company I work for has gone under.
static func is_gone(state: GameState) -> bool:
	return state.job != null and not state.job.employer.is_empty() \
			and state.finances.stocks.is_open() \
			and not state.finances.stocks.is_trading(state.job.employer)


## The job ends with the company. Returns what they paid me to go.
static func close(state: GameState) -> int:
	var severance := roundi(state.job.salary * CareerSystem.SEVERANCE_SHARE)
	state.player.money += severance
	Ledger.note(state, "severance", severance)
	state.job = null
	return severance
