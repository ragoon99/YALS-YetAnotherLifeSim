class_name Abilities
extends RefCounted
## What a strong attribute opens (see Attributes): from ANSWERS_FROM an extra answer on some cards (a
## choice with "opened_by", see EventEngine), and from GAINED one ability of its own. An ability comes on
## a birthday with a card, one a year, and is lost once its attribute falls below LOST_BELOW (never
## with the Muscle Memory skill). Which
## ones I have is in the player's flags, so they're saved and an heir starts without.
##   fitness: my own repairs cost nothing (Money)      logic: speak for myself in court (Court)
##   creativity: a date of my own (Love)               perception: the real odds (EventEngine)
##   charisma: talk the price down (Money)             willpower: a frugal year (FinanceSystem)

const ANSWERS_FROM := 60
const GAINED := 75
const LOST_BELOW := 65
const MIN_AGE := 18
## My sheet says what I could learn from this age on.
const SHOWN_FROM := 13
const FLAG := "ability_"
const TOLD := "told_ability_"
const FRUGAL := "frugal_year"
const FRUGAL_SHARE := 0.5
const FRUGAL_HAPPINESS := -4
## Talking a price down: a check against this, and how many percent it brings.
const HAGGLE_DC := 60
const HAGGLE_PERCENT: Array[int] = [5, 10]

const ALL := {
	"fitness": {
		"name": "Do my own repairs", "next": "Next: do my own repairs",
		"about": "My homes get fixed for free", "icon": "wrench", "art": "gym",
		"kicker": "In great shape", "new": "New: Do my own repairs, for free",
		"text": "I opened a stuck jar today, then the neighbor's, then the whole street's. People step aside for me now, even in line for coffee.",
		"lost": "I called somebody about the sink. He was done before I'd found my glasses. No more repairs of my own.",
	},
	"logic": {
		"name": "Speak for myself", "next": "Next: speak for myself",
		"about": "In court, as good as a top lawyer", "icon": "scroll", "art": "scroll",
		"kicker": "Sharp as a nail", "new": "New: Speak for myself in court, for free",
		"text": "I read all the small print in my phone contract, for fun. Then I called them about it. They asked me, very politely, to stop.",
		"lost": "I lost an argument with a parking machine. Next time I'm in court, somebody else should talk.",
	},
	"creativity": {
		"name": "A date of my own", "next": "Next: a date of my own",
		"about": "Free, and it always suits them", "icon": "heart", "art": "palette",
		"kicker": "Full of ideas", "new": "New: A date of my own, for free",
		"text": "I drew something on a napkin, and the café framed it. Now people call me when they don't know what to do on a Saturday.",
		"lost": "I planned a special evening, and it was dinner and a film. I'm out of ideas of my own.",
	},
	"perception": {
		"name": "Read the room", "next": "Next: read the room",
		"about": "I see the real odds on cards", "icon": "glimpse", "art": "glimpse",
		"kicker": "Nothing gets past me", "new": "New: Read the room, with real odds",
		"text": "I knew who had taken the last cookie before they'd swallowed it. People have started telling me the truth, to save time.",
		"lost": "I congratulated a woman on her baby. It was a bag. I can't read a room anymore.",
	},
	"charisma": {
		"name": "Talk the price down", "next": "Next: talk the price down",
		"about": "When I buy a home or a car", "icon": "own_home", "art": "chat",
		"kicker": "Everybody's friend", "new": "New: Talk down the price of homes and cars",
		"text": "I went out for bread and came back with a discount, two phone numbers and a godchild.",
		"lost": "I tried to talk a price down, and it went up. I've lost the touch.",
	},
	"willpower": {
		"name": "A frugal year", "next": "Next: a frugal year",
		"about": "Live on half, from my Assets page", "icon": "assets_pig", "art": "medal",
		"kicker": "Made of stone", "new": "New: A frugal year, on half the money",
		"text": "An open bag of chips lay next to me all evening. In the morning it was still open, and still full.",
		"lost": "I had one cookie, and then it was Thursday. No more frugal years for me.",
	},
}


## Whether I can give the extra answers of an attribute.
static func can_answer(state: GameState, attr: String) -> bool:
	return state.player.get_attr(attr) >= ANSWERS_FROM


static func has(state: GameState, attr: String) -> bool:
	return state.player.has_flag(FLAG + attr)


static func mine(state: GameState) -> Array[String]:
	return LifeConst.ATTRIBUTES.filter(func(attr: String) -> bool: return has(state, attr))


## On a birthday: loses what has slipped and gains the strongest new one. Returns what its card shows
## (see LifeSession.notices), or {} without news.
static func on_year(state: GameState) -> Dictionary:
	var p := state.player
	for attr in mine(state):
		if p.get_attr(attr) < LOST_BELOW and not Perks.has(state, "muscle_memory"):
			p.flags.erase(FLAG + attr)
			state.log_with({"art": ALL[attr]["art"]}, TextFormat.line(ALL[attr]["lost"]))
	if p.age < MIN_AGE:
		return {}
	var gained := ""
	for attr in LifeConst.ATTRIBUTES:
		if p.get_attr(attr) >= GAINED and not has(state, attr) \
				and (gained.is_empty() or p.get_attr(attr) > p.get_attr(gained)):
			gained = attr
	if gained.is_empty():
		return {}
	p.flags[FLAG + gained] = true
	var def: Dictionary = ALL[gained]
	if p.has_flag(TOLD + gained):  # I'm back in shape: the card came the first time
		state.log_with({"art": def["art"]}, TextFormat.line("I can do it again: %s.")
				% TextFormat.line(def["name"]).to_lower())
		return {}
	p.flags[TOLD + gained] = true
	var text := TextFormat.line(def["text"])
	state.log_with({"art": def["art"]}, text, BigMoments.LOG_KIND)
	return {"text": text, "art": def["art"], "card": {
		"kicker": TextFormat.line(def["kicker"]),
		"relation": "%s %d" % [Attributes.display_name(gained), p.get_attr(gained)],
		"tone": "good", "chips": [BigMoments.chip(TextFormat.line(def["new"]), true)],
		"button": TextFormat.line("Nice."), "first": true,
	}}


## Rows for "What I can do" on my own sheet (see AssetRows.row): the extra answers, my abilities, the
## skills that work once and the closest ability I don't have. Empty for a child.
static func rows(state: GameState) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var p := state.player
	if p.age < SHOWN_FROM:
		return out
	var strong := PackedStringArray()
	var closest := ""
	for attr in LifeConst.ATTRIBUTES:
		if can_answer(state, attr):
			strong.append(Attributes.display_name(attr).to_lower())
		if not has(state, attr) and (closest.is_empty() or p.get_attr(attr) > p.get_attr(closest)):
			closest = attr
	if not strong.is_empty():
		out.append(row("answers", "chat", TextFormat.line("Answers only I can give"),
				TextFormat.line("On some cards: %s") % ", ".join(strong)))
	for attr in mine(state):
		var def: Dictionary = ALL[attr]
		var one := row(attr, def["icon"], TextFormat.line(def["name"]), TextFormat.line(def["about"]))
		one["note"] = "%s %d" % [Attributes.display_name(attr), p.get_attr(attr)]
		out.append(one)
	out.append_array(Perks.rows(state))
	if not closest.is_empty():
		var def: Dictionary = ALL[closest]
		var left := GAINED - p.get_attr(closest)
		var one := row("next", def["icon"], TextFormat.line(def["next"]), TextFormat.line("At %s %d")
				% [Attributes.display_name(closest).to_lower(), GAINED])
		one["note"] = TextFormat.line("%d to go") % left if left > 0 \
				else TextFormat.line("On my birthday") if p.age >= MIN_AGE - 1 \
				else TextFormat.line("When I'm %d") % MIN_AGE
		out.append(one)
	return out


static func row(id: String, icon: String, name: String, sub: String) -> Dictionary:
	return {"id": id, "icon": icon, "name": name, "sub": sub, "value": "", "change": "", "trend": 0,
			"warn": ""}


# Talk the price down -------------------------------------------------------------------------------

## One try as I buy a home or a car: {"price", "text": how it went, "" when I can't}.
static func haggle(state: GameState, price: int) -> Dictionary:
	if not has(state, "charisma"):
		return {"price": price, "text": ""}
	if not state.rng.chance(Attributes.check_chance(state.player.get_attr("charisma"), HAGGLE_DC)):
		return {"price": price, "text": TextFormat.line(
				"I tried to talk the price down. They tried to talk me into a second one.")}
	var off := roundi(price * state.rng.randi_range(HAGGLE_PERCENT[0], HAGGLE_PERCENT[1]) / 100.0)
	return {"price": price - off, "text": TextFormat.line(
			"I talked the price down by %s, and they thanked me for it.") % TextFormat.money(off)}


# A frugal year -------------------------------------------------------------------------------------

static func is_frugal(state: GameState) -> bool:
	return state.player.has_flag(FRUGAL)


## The year is over: what it did to my mood, unless I had no bills after all (in prison, say). The
## money is in FinanceSystem.costs().
static func end_frugal(state: GameState, had_bills: bool) -> void:
	if not is_frugal(state):
		return
	state.player.flags.erase(FRUGAL)
	if not had_bills:
		return
	state.player.add_stat("happiness", FRUGAL_HAPPINESS)
	state.log_with({"art": "assets_pig"},
			TextFormat.line("I lived on half this year. I know forty things to do with one onion."))
