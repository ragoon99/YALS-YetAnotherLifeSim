class_name Perks
extends RefCounted
## What the skill tree lets me do in a life. Each perk is an on/off effect in the bonuses copied to a
## life at birth (see Bonuses.FLAG_KEYS), so a life in progress keeps the skills it began with and Pure
## Life has none. The ones in ONCE work once in a life: the age I used one is in the player's flags, so
## it's saved, and an heir can use each again.

## The extra answers on some cards ("opened_by", see EventEngine): perk -> the skill's name.
const ANSWERS := {"curious_kid": "Curious Kid", "nimble": "Nimble Feet"}
const ONCE := {
	"iron_constitution": {"name": "Iron Constitution", "about": "Death has to come back later",
			"icon": "gym"},
	"second_chances": {"name": "Second Chances", "about": "Try again when an answer goes wrong",
			"icon": "book"},
	"networker": {"name": "Networker", "about": "A “no” to a job becomes a “yes”",
			"icon": "work"},
	"peacemaker": {"name": "Peacemaker", "about": "Somebody who walked out comes back",
			"icon": "heart"},
	"market_instincts": {"name": "Market Instincts", "about": "Out before a company goes under",
			"icon": "chart"},
	"golf_buddy": {"name": "Banker's Golf Buddy", "about": "Half my debt instead of bankruptcy",
			"icon": "golf"},
	"family_lawyer": {"name": "Family Lawyer", "about": "A case is dropped before court",
			"icon": "scroll"},
	"clean_slate": {"name": "Clean Slate", "about": "My criminal record gets lost", "icon": "mask"},
}
const USED := "used_"
## Health I have left after Iron Constitution.
const SPARED_HEALTH := 25
## How close somebody who comes back is to me at least.
const FORGIVEN := 45
const DAYDREAM_YEARS := 5
const DAYDREAMED := "daydreamed"


static func has(state: GameState, perk: String) -> bool:
	return Bonuses.flag(state.bonuses, perk)


## Whether I have it and haven't used it in this life.
static func is_ready(state: GameState, perk: String) -> bool:
	return has(state, perk) and not state.player.has_flag(USED + perk)


static func use(state: GameState, perk: String) -> void:
	state.player.flags[USED + perk] = state.player.age


## Every death of mine but an execution. False when Iron Constitution sends death away.
static func die(state: GameState, cause: String) -> bool:
	var p := state.player
	if not is_ready(state, "iron_constitution"):
		p.alive = false
		p.flags["death_cause"] = cause
		return true
	use(state, "iron_constitution")
	p.set_stat("health", maxi(p.get_stat("health"), SPARED_HEALTH))
	tell(state, {"kicker": "Not today", "perk": "iron_constitution", "art": "clock",
			"text": TextFormat.line("Death was at the door today, with a clipboard. I didn't have an appointment. The next free one is in a while."),
			"chip": TextFormat.line("Still here, with Health %d") % p.get_stat("health"),
			"button": "I'll be going, then."})
	return false


## A card for something a perk did by itself, shown as soon as I'm back on the Life page (see
## LifeSession.notices). news: {"kicker", "perk", "art", "text", "chip": what it did, "button"?}.
static func tell(state: GameState, news: Dictionary) -> void:
	state.log_with({"art": news["art"]}, news["text"], BigMoments.LOG_KIND)
	state.perk_news.append({"text": news["text"], "art": news["art"], "card": {
		"kicker": TextFormat.line(news["kicker"]),
		"relation": TextFormat.line(ONCE[news["perk"]]["name"]),
		"tone": "good", "chips": [BigMoments.chip(news["chip"], true),
				{"kind": "neutral", "text": TextFormat.line("Used for this life")}],
		"button": TextFormat.line(news.get("button", "Nice.")), "first": true,
	}})


## The small line under an answer a once-in-a-life perk gives.
static func once_hint(perk: String) -> Dictionary:
	return {"text": "%s · %s" % [TextFormat.line(ONCE[perk]["name"]),
			TextFormat.line("once in a life")], "mood": "good", "own": true}


## Rows for "What I can do" on my own sheet: what works once, and whether it's used.
static func rows(state: GameState) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for perk: String in ONCE:
		if not has(state, perk):
			continue
		var def: Dictionary = ONCE[perk]
		var row := Abilities.row(perk, def["icon"], TextFormat.line(def["name"]),
				TextFormat.line(def["about"]))
		row["note"] = TextFormat.line("Once") if is_ready(state, perk) \
				else TextFormat.line("Used at %d") % int(state.player.flags[USED + perk])
		out.append(row)
	return out


# Good Knees and Ageless ----------------------------------------------------------------------------

## How old my body is: it stays at YOUNG until a perk runs out.
static func body_age(state: GameState) -> int:
	var age := state.player.age
	var until := 70 if has(state, "ageless") else 50 if has(state, "good_knees") else 0
	return Attributes.PRIME_AGE if age > Attributes.PRIME_AGE and age < until else age


# Daydreamer ---------------------------------------------------------------------------------------

## Whether I can let a card pass by now.
static func can_daydream(state: GameState) -> bool:
	return has(state, "daydreamer") and state.player.age \
			- int(state.player.flags.get(DAYDREAMED, -DAYDREAM_YEARS)) >= DAYDREAM_YEARS


static func daydream(state: GameState) -> String:
	state.player.flags[DAYDREAMED] = state.player.age
	var text := TextFormat.line("Somebody asked me something. I was looking at a cloud shaped like a duck.")
	state.log_with({"art": "duck"}, text)
	return text


# Stubborn Streak -----------------------------------------------------------------------------------

## Whether the boss just said no and I may ask once more this year.
static func can_insist(state: GameState) -> bool:
	return has(state, "stubborn_streak") \
			and int(state.player.flags.get("boss_said_no", -1)) == state.player.age


## The boss said no. True if I may ask again: after the first no of a year.
static func hear_no(state: GameState) -> bool:
	var flags := state.player.flags
	if not has(state, "stubborn_streak"):
		return false
	flags.erase("boss_said_no")
	if int(flags.get("insisted", -1)) == state.player.age:
		return false
	flags["boss_said_no"] = state.player.age
	flags["insisted"] = state.player.age
	return true


# Peacemaker ----------------------------------------------------------------------------------------

## Somebody is about to walk out on me. True when they think again.
static func comes_back(state: GameState, r: Relationship) -> bool:
	if not is_ready(state, "peacemaker"):
		return false
	use(state, "peacemaker")
	r.closeness = maxi(r.closeness, FORGIVEN)
	tell(state, {"kicker": "Back again", "perk": "peacemaker", "art": "heart",
			"text": TextFormat.line("%s walked out on me, for good. Twenty minutes later the doorbell rang. We never talk about the twenty minutes.") % r.person.first_name,
			"chip": TextFormat.line("%s and I are still together") % r.person.first_name})
	return true


# Clean Slate ---------------------------------------------------------------------------------------

## Once I'm out of prison, my record gets lost.
static func lose_record(state: GameState) -> void:
	var legal := state.legal
	if legal.in_prison() or not legal.has_record() or not is_ready(state, "clean_slate"):
		return
	use(state, "clean_slate")
	legal.record.clear()
	tell(state, {"kicker": "Lost in the post", "perk": "clean_slate", "art": "doc",
			"text": TextFormat.line("The police moved offices. My criminal record didn't make it, and neither did the filing cabinet it was in."),
			"chip": TextFormat.line("No criminal record")})
