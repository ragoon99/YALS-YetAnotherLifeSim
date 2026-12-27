class_name Love
extends RefCounted
## The spark between two people, on top of closeness: dates light it, years without one dim it.
## From data/love.json:
##   "loves": what makes somebody feel loved, one of five each; a date that is the right one tells
##     me, and from then on such dates count double
##   "dates": {"id", "label", "icon", "cost", "spark", "closeness", "happiness", "love", "text",
##     "check"? with "fail"?, "teen"?: only before 18}; four are on offer, others every year
##   "looks_like": how we're doing, by spark
## Dates count MOST_DATES times a year; one a year keeps the spark steady. The rest of the file is
## for Nights, with after_dark.json. LoveSystem lets the years pass.

const AFTER_DARK := "afterdark"
const NO_SPARK := -1
const OLD_SAVE_SPARK := 60
const NEW_SPARK := 70  # and up to 20 more
const MOST_DATES := 2
const OFFERED := 4
const KNOWN_TIMES := 2.0
const FOUND_TIMES := 1.5
const MOST_AT_ONCE := 30
const LOW := 30
const FADE := 8
const CLOSE_FADE := 5
const CLOSE := 70
const DULL_YEARS := 3
const HANDSHAKE_YEARS := 3
const HANDSHAKE := "love_handshake"
const ADULT := 18
const MOVE_IN := {"closeness": true, "dc": 45}
const HOME_SHARE := 0.7
## Chance a year that something I hid from my partner comes out, for this many years.
const FOUND_OUT := 0.15
const SECRET_YEARS := 6
const TEXT_KEYS: Array[String] = ["label", "text", "fail", "note", "know"]

var data: Dictionary = {}


## Adds a file to the data: love.json and after_dark.json.
func load_file(path: String) -> void:
	data.merge(DataLoader.load_dict(path))


func is_ready() -> bool:
	return not data.is_empty()


## Both of us 18 or older. Everything after dark asks this first.
static func both_adults(state: GameState, who: LifeCharacter) -> bool:
	return state.player.age >= ADULT and who.age >= ADULT


## Whether what happens after dark is part of this life at all: I'm grown up, free, and it isn't
## switched off.
static func after_dark(state: GameState) -> bool:
	return state.player.age >= ADULT and not state.legal.in_prison() \
			and AFTER_DARK not in state.hidden_topics


## Whom I promised to be the only one: my partner or spouse, or somebody casual when we agreed on
## that. Null for nobody.
static func promised(state: GameState) -> Relationship:
	for r in state.living(["spouse", "partner"]):
		return r
	for r in state.living(["casual"]):
		if r.rules == "only":
			return r
	return null


## Lights the spark between us if it isn't lit yet. The same two people always start alike.
static func ignite(state: GameState, r: Relationship) -> void:
	if not r.is_lover():
		r.spark = NO_SPARK
		return
	if r.spark == NO_SPARK:
		r.spark = NEW_SPARK + r.person.id % 21
		r.together_age = state.player.age
		r.dull_years = 0


## We're a couple from now on, or lovers in secret when I have somebody already.
static func pair(state: GameState, r: Relationship) -> void:
	var with := promised(state)
	r.kind = "partner" if with == null or with == r else "affair"
	r.closeness = maxi(r.closeness, 40)
	ignite(state, r)


## No promises. In secret when I made one to somebody else.
static func keep_casual(state: GameState, r: Relationship) -> void:
	var with := promised(state)
	r.kind = "casual" if with == null or with == r else "affair"
	r.rules = ""
	ignite(state, r)


## Something my partner shouldn't hear about, if I have one.
static func hide_it(state: GameState, with: String) -> void:
	var from := promised(state)
	if from != null:
		state.love.secrets.append({"from": from.person.id, "with": with, "age": state.player.age})


# Our page ----------------------------------------------------------------------------------------

func love_of(r: Relationship) -> Dictionary:
	var loves: Array = data["loves"]
	return loves[r.person.id * 7 % loves.size()]


## How the two of us are doing, in one line.
func looks_like(state: GameState, r: Relationship) -> String:
	ignite(state, r)
	for band: Dictionary in data["looks_like"]:
		if r.spark >= int(band["from"]):
			var lines: Array = band["lines"]
			return StoryText.format(state, lines[(state.player.age + r.person.id) % lines.size()], r)
	return ""


## [{"id", "label", "icon", "cost", "odds" (-1 without a check), "short": can't afford it}]:
## this year's ideas, each something another kind of person loves.
func dates(state: GameState, r: Relationship) -> Array[Dictionary]:
	var teen := not both_adults(state, r.person)
	var loves: Array = data["loves"]
	var start := r.person.id + state.player.age
	var out: Array[Dictionary] = []
	for i in OFFERED:
		var love := String(loves[(start + i) % loves.size()]["id"])
		var pool: Array = (data["dates"] as Array).filter(func(d: Dictionary) -> bool:
			return d["love"] == love and bool(d.get("teen", false)) == teen)
		var def: Dictionary = pool[(start / loves.size() + i) % pool.size()]
		var cost := Countries.scale_money(state, int(def["cost"]))
		out.append({"id": def["id"], "label": StoryText.format(state, def["label"], r),
				"icon": def["icon"], "cost": cost, "short": cost > maxi(state.player.money, 0),
				"odds": roundi(EventEngine.success_chance(state, def, r) * 100.0) \
						if def.has("check") else -1})
	return out


func dates_left(r: Relationship) -> int:
	return maxi(MOST_DATES - r.dates, 0)


## {"text", "icon", "know": what I found out about them, or ""}, {} when it can't be done.
func go_on(state: GameState, r: Relationship, date_id: String) -> Dictionary:
	var offered := dates(state, r).filter(func(d: Dictionary) -> bool:
		return d["id"] == date_id and not d["short"])
	if offered.is_empty() or dates_left(r) == 0:
		return {}
	ignite(state, r)
	var def := date(date_id)
	state.player.money -= int(offered[0]["cost"])
	r.dates += 1
	r.dull_years = 0
	var before := r.closeness
	var know := ""
	var text := ""
	if def.has("check") and not state.rng.chance(EventEngine.success_chance(state, def, r)):
		r.add_closeness(1)
		text = StoryText.format(state, def["fail"], r)
	else:
		var spark := float(def["spark"])
		var love := love_of(r)
		if def["love"] == love["id"]:
			spark *= KNOWN_TIMES if r.love_known else FOUND_TIMES
			if not r.love_known:
				r.love_known = true
				know = StoryText.format(state, love["know"], r)
		r.add_spark(mini(roundi(spark), MOST_AT_ONCE))
		r.add_closeness(int(def["closeness"]))
		state.player.add_stat("happiness", int(def["happiness"]))
		Kindness.apply(r, "date", {Kindness.HAPPINESS: Kindness.GIFT_HAPPINESS})
		text = StoryText.format(state, def["text"], r)
	state.log_with({"person": r.person.id}, text)
	state.remember_interaction(r, "love:" + date_id, def["label"], r.closeness - before, text)
	return {"text": text, "icon": def["icon"], "know": know}


func date(id: String) -> Dictionary:
	for def: Dictionary in data["dates"]:
		if def["id"] == id:
			return def
	return {}


## The icon for something in the journal of a person ("love:letter"), "" for others.
func icon_of(interaction_id: String) -> String:
	var id := interaction_id.trim_prefix("love:")
	for list: String in ["dates", "nights"]:
		for def: Dictionary in data.get(list, []):
			if def["id"] == id:
				return def["icon"]
	return ""


## Whether moving in together is the next thing to ask.
static func can_move_in(state: GameState, r: Relationship) -> bool:
	return r.kind == "partner" and both_adults(state, r.person) and not r.moved_in \
			and state.home != null and state.love.years_since("move:%d" % r.person.id, state.player.age) > 0


static func move_in(state: GameState, r: Relationship) -> Dictionary:
	if not can_move_in(state, r):
		return {}
	ignite(state, r)
	state.love.last["move:%d" % r.person.id] = state.player.age
	var before := r.closeness
	var text := ""
	if state.rng.chance(EventEngine.success_chance(state, {"check": MOVE_IN}, r)):
		r.moved_in = true
		r.away = false
		r.add_spark(8)
		r.add_closeness(5)
		state.player.add_stat("happiness", 4)
		text = StoryText.format(state, "{target} moved in with two suitcases and nine lamps. " +
				"We have opinions about the lamps.", r)
	else:
		r.add_closeness(-2)
		text = StoryText.format(state, "{target} isn't ready to share a bathroom shelf. Maybe next year.", r)
	state.log_with({"person": r.person.id}, text)
	state.remember_interaction(r, "love:move_in", "Move in together", r.closeness - before, text)
	return {"text": text, "icon": "key", "know": ""}


## What I pay for a home of the usual cost: less with somebody who lives with me.
static func home_factor(state: GameState) -> float:
	for r in state.living(["partner", "spouse"]):
		if r.moved_in:
			return HOME_SHARE
	return 1.0


# While the year passes ----------------------------------------------------------------------------

## How much a spark dims in a year like the last one.
static func fade(r: Relationship) -> int:
	if r.dates + r.nights > 0 and r.kind != "casual":
		return 0
	var out := CLOSE_FADE if r.closeness >= CLOSE else FADE
	if r.dull_years >= DULL_YEARS or r.kind == "casual":
		out *= 2
	return out


static func is_low(r: Relationship) -> bool:
	return r.is_lover() and r.spark != NO_SPARK and r.spark < LOW


## Picks from one of the lists in the data, not one of those told lately.
func pick_line(state: GameState, list: String, lines: Array) -> int:
	var told: Array[int] = []
	told.assign(state.love.told.get(list, []) as Array)
	var fresh: Array[int] = []
	for i in lines.size():
		if i not in told:
			fresh.append(i)
	var at: int = state.rng.pick(fresh) if not fresh.is_empty() else 0
	told.append(at)
	while told.size() > lines.size() * 3 / 4:
		told.pop_front()
	state.love.told[list] = told
	return at


## Problems in the couple's part of love.json, for the content linter.
static func validate(d: Dictionary) -> Array[String]:
	var problems: Array[String] = []
	var loves := {}
	for love: Dictionary in d.get("loves", []):
		loves[love.get("id", "")] = 0
		if String(love.get("label", "")).is_empty() or String(love.get("know", "")).is_empty():
			problems.append("love '%s' needs a label and 'know'" % love.get("id", ""))
	var teens := loves.duplicate()
	var ids := {}
	for def: Dictionary in d.get("dates", []):
		var id := String(def.get("id", ""))
		if id.is_empty() or ids.has(id):
			problems.append("missing or duplicate date '%s'" % id)
		ids[id] = true
		for key: String in ["label", "icon", "cost", "spark", "closeness", "happiness", "love", "text"]:
			if not def.has(key):
				problems.append("date %s: missing '%s'" % [id, key])
		if not ResourceLoader.exists(Icons.ART_DIR % def.get("icon", "")):
			problems.append("date %s: no icon '%s'" % [id, def.get("icon", "")])
		if def.has("check") != def.has("fail"):
			problems.append("date %s: 'check' and 'fail' go together" % id)
		var pool := teens if def.get("teen", false) else loves
		if not pool.has(def.get("love", "")):
			problems.append("date %s: unknown love" % id)
		else:
			pool[def["love"]] += 1
	for love: String in loves:
		if int(loves[love]) == 0 or int(teens[love]) == 0:
			problems.append("love %s needs a date for grown-ups and one for teens" % love)
	var bands: Array = d.get("looks_like", [])
	if bands.is_empty() or int(bands[-1]["from"]) != 0:
		problems.append("looks_like needs to go down to 0")
	return problems
