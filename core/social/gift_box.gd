class_name GiftBox
extends RefCounted
## This year's birthday gifts, to open, thank for, use, keep or pass on, and the shelf of the ones
## I kept. Every gift is good for one thing, once. Whatever I don't open by my next birthday goes in
## a drawer: nothing is lost by waiting. Real presents (see Presents) aren't in here.
##
## What a gift is good for is in "things" in gifts.json: {item: {"use", "icon", "says" (my thought),
## "done" (what came of using it), "many"?: it's a them, "aside"?: after who it's from}}. {name} in
## "says" and "done" is who gave it.

## "go": out with whoever gave it, "play": the same at home, "read" and "use": a little XP, "wear":
## all year, "eat", "show": on a wall, "rude": laugh or give it back.
const USES: Array[String] = ["go", "play", "read", "use", "wear", "eat", "show", "rude"]
## Those I do together with whoever gave it.
const TOGETHER: Array[String] = ["go", "play"]
const THANKS := 2
const HAPPINESS := {"go": 3, "play": 2, "wear": 1, "eat": 1, "show": 1, "rude": 2}
const CLOSENESS := {"go": 6, "play": 4, "wear": 2, "show": 2}
const XP := 0.5
## All gifts of one birthday together make me at most this much happier.
const MOST_HAPPINESS := 6
const GIVE_BACK_CLOSENESS := -4
const NOTICE_CHANCE := 0.2
const NOTICE_CLOSENESS := -6
## A shelf this long, and how much a dead giver's gift softens the blow.
const ROOM := 12
const COMFORT := 3
const LOG_KIND := "birthday"
const LOG_ICONS := 4
const CASH_ICON := "coin"
const OTHER_ICON := "gift"


## Problems in "things": every item needs one, and nothing else does.
static func validate(data: Dictionary) -> Array[String]:
	var problems: Array[String] = []
	var things: Dictionary = data.get("things", {})
	var items := {}
	for def: Dictionary in data.get("likes", []):
		for key in Gifts.TIER_KEYS:
			for entry: Variant in def.get(key, []):
				items[entry if entry is String else (entry as Dictionary).get("text", "")] = true
	for key: String in ["handmade", "snubs"]:
		for entry: String in data.get(key, []):
			items[entry] = true
	for item: String in items:
		if not things.has(item):
			problems.append("things: nothing about '%s'" % item)
	for item: String in things:
		var thing: Dictionary = things[item]
		if not items.has(item):
			problems.append("things: nobody gives '%s'" % item)
		if String(thing.get("use", "")) not in USES:
			problems.append("things: '%s' has no use" % item)
		if (item in data.get("snubs", [])) != (thing.get("use", "") == "rude"):
			problems.append("things: '%s': snubs are rude, others aren't" % item)
		for key: String in ["icon", "says", "done"]:
			if String(thing.get(key, "")).is_empty():
				problems.append("things: '%s' needs %s" % [item, key])
	return problems


## Puts what I got in a new box. received: see Gifts.birthday. Returns its line for the log.
static func fill(state: GameState, received: Array[Dictionary]) -> void:
	var gifts: Array[Dictionary] = []
	for g in received:
		var r: Relationship = g["relation"]
		gifts.append({"id": gifts.size() + 1, "from": r.person.id, "name": r.call_name(),
				"tier": int(g["tier"]), "item": String(g["item"]), "cash": int(g["cash"]),
				"attr": String(g.get("attr", "logic")), "like": String(g.get("like", "")), "done": ""})
	state.leisure.gifts = {"age": state.player.age, "thanked": false, "joy": 0, "list": gifts}
	if gifts.is_empty():
		return
	var icons: Array[String] = []
	for gift: Dictionary in gifts.slice(0, LOG_ICONS):
		icons.append(icon_of(state, gift))
	state.log_with({"title": title(state.player.age), "note": note(gifts), "icons": icons},
			"%s: %s" % [title(state.player.age), note(gifts)], LOG_KIND)


static func title(age: int) -> String:
	return TextFormat.line("My %s birthday") % TextFormat.ordinal(age)


## "4 gifts, one of them rude".
static func note(gifts: Array[Dictionary]) -> String:
	var rude := gifts.filter(is_rude).size()
	if gifts.size() == 1:
		return TextFormat.line("1 gift, and it was rude") if rude == 1 else TextFormat.line("1 gift")
	var text := TextFormat.line("%d gifts") % gifts.size()
	if rude == 0:
		return text
	if rude == gifts.size():
		return TextFormat.line("%s, all of them rude") % text
	return TextFormat.line("%s, one of them rude") % text if rude == 1 \
			else TextFormat.line("%s, %d of them rude") % [text, rude]


## Whether the box from this birthday can still be opened.
static func is_open(state: GameState) -> bool:
	var box := state.leisure.gifts
	return not box.is_empty() and int(box["age"]) == state.player.age \
			and not (box["list"] as Array).is_empty()


static func is_rude(gift: Dictionary) -> bool:
	return int(gift["tier"]) < 0


static func find(state: GameState, gift_id: int) -> Dictionary:
	if is_open(state):
		for gift: Dictionary in state.leisure.gifts["list"]:
			if int(gift["id"]) == gift_id:
				return gift
	return {}


## {"title", "sub", "thanked", "gifts": see view()}.
static func box(state: GameState) -> Dictionary:
	var gifts: Array[Dictionary] = []
	gifts.assign(state.leisure.gifts["list"] as Array)
	var rude := gifts.filter(is_rude).size()
	var sub := TextFormat.line("Every one of them on purpose.")
	if gifts.size() == 1:
		sub = TextFormat.line("One gift. Message received.") if rude == 1 \
				else TextFormat.line("One gift. One is plenty.")
	elif rude > 0:
		sub = TextFormat.line("%d gifts. %d of them out of love.") % [gifts.size(),
				gifts.size() - rude]
	return {"title": title(int(state.leisure.gifts["age"])), "sub": sub,
			"thanked": state.leisure.gifts["thanked"],
			"gifts": gifts.map(func(g: Dictionary) -> Dictionary: return view(state, g))}


## {"id", "name", "icon", "from" (who it's from), "giver", "person" (null when we lost touch), "says",
## "rude", "cash", "done" (what I did with it, "" while I can still decide)}.
static func view(state: GameState, gift: Dictionary) -> Dictionary:
	var thing := thing_of(state, gift)
	var r := state.find_relation(int(gift["from"]))
	var from := TextFormat.line("From %s") % gift["name"]
	if int(gift["tier"]) == Gifts.Tier.GENEROUS:
		from = TextFormat.line("%s went all out") % gift["name"]
	elif thing.has("aside"):
		from = "%s. %s" % [from, TextFormat.line(String(thing["aside"]))]
	return {
		"id": gift["id"],
		"name": TextFormat.line("%s in cash") % TextFormat.money(gift["cash"]) if int(gift["cash"]) > 0
				else name_of(gift),
		"icon": icon_of(state, gift),
		"from": from,
		"giver": gift["name"],
		"person": r.person if r != null else null,
		"says": _with_name(thing.get("says", ""), gift),
		"rude": is_rude(gift),
		"cash": int(gift["cash"]) > 0,
		"done": gift["done"],
	}


## "Concert tickets".
static func name_of(gift: Dictionary) -> String:
	return TextFormat.upper_first(TextFormat.line(String(gift["item"])))


static func icon_of(state: GameState, gift: Dictionary) -> String:
	if int(gift.get("cash", 0)) > 0:
		return CASH_ICON
	return String(gift.get("picture", thing_of(state, gift).get("icon", OTHER_ICON)))


static func thing_of(state: GameState, gift: Dictionary) -> Dictionary:
	return state.gift_data.things.get(gift.get("item", ""), {}) if state.gift_data != null else {}


## What I can do with a gift: [{"id": "use", "back", "keep" or "pass", "icon", "label", "hint",
## "mood"}].
static func options(state: GameState, gift: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if gift.is_empty() or int(gift["cash"]) > 0 or not String(gift["done"]).is_empty():
		return out
	var thing := thing_of(state, gift)
	var use := String(thing.get("use", ""))
	var many := bool(thing.get("many", false))
	var giver := _giver(state, gift)
	var name := String(gift["name"])
	if use == "rude":
		out.append({"id": "use", "icon": "happy", "label": TextFormat.line("Laugh about it"),
				"hint": _gain_text(state, use, null, name), "mood": "good"})
		if giver != null:
			out.append({"id": "back", "icon": "hands", "label": TextFormat.line("Give it back"),
					"hint": "%s −%d" % [name, -GIVE_BACK_CLOSENESS], "mood": "bad"})
	elif use in TOGETHER and giver != null and _can_go(state):
		out.append({"id": "use", "icon": "people",
				"label": (TextFormat.line("Go with %s") if use == "go" else TextFormat.line("Play with %s")) % name,
				"hint": _gain_text(state, use, giver, name), "mood": "good"})
	elif use not in TOGETHER:
		var labels := {
			"read": TextFormat.line("Read them") if many else TextFormat.line("Read it"),
			"use": TextFormat.line("Use them") if many else TextFormat.line("Use it"),
			"wear": TextFormat.line("Wear them all year") if many
					else TextFormat.line("Wear it all year"),
			"eat": TextFormat.line("Eat them all") if many else TextFormat.line("Eat it all"),
			"show": TextFormat.line("Put it where I can see it"),
		}
		var hint := _gain_text(state, use, giver, name)
		if use in ["read", "use"]:
			hint = TextFormat.line("%s, a little") % TextFormat.line(String(gift["attr"]).capitalize())
		out.append({"id": "use", "icon": "happy" if use == "eat" else "spark" if use in ["read", "use"]
				else "looks" if use == "wear" else "home", "label": labels.get(use, ""), "hint": hint, "mood": "good"})
	if use != "eat":
		var kept := state.leisure.keepsakes.size()
		out.append({"id": "keep", "icon": "photo", "label": TextFormat.line("Keep the stubs") if use == "go" and many
				else TextFormat.line("Keep them") if many else TextFormat.line("Keep it"),
				"hint": TextFormat.line("With my keepsakes, %d of %d") % [kept + 1, ROOM] if kept < ROOM
				else TextFormat.line("My shelf is full, something has to go"), "mood": "plain"})
	if can_pass_on(state, gift):
		out.append({"id": "pass", "icon": "gift2", "label": TextFormat.line("Pass them on") if many
				else TextFormat.line("Pass it on"),
				"hint": TextFormat.line("A free gift for somebody · %s may find out") % name
				if giver != null else TextFormat.line("A free gift for somebody"), "mood": "risky"})
	return out


## Something bought, that nobody made for me and isn't an insult.
static func can_pass_on(state: GameState, gift: Dictionary) -> bool:
	return not is_rude(gift) and String(gift["item"]) not in state.gift_data.handmade


## One tap for everybody who gave me something. Returns how many I thanked.
static func thank(state: GameState) -> int:
	if not is_open(state) or state.leisure.gifts["thanked"]:
		return 0
	state.leisure.gifts["thanked"] = true
	var thanked := {}
	for gift: Dictionary in state.leisure.gifts["list"]:
		var r := _giver(state, gift)
		if r != null and not thanked.has(r):
			thanked[r] = true
			r.add_closeness(THANKS)
	return thanked.size()


## Does the one thing with a gift. option: from options(), but "pass" (see pass_on) and "keep" on a
## full shelf (see keep). Returns what came of it, "" when it can't be done.
static func act(state: GameState, gift_id: int, option: String) -> String:
	var gift := find(state, gift_id)
	if not options(state, gift).any(func(o: Dictionary) -> bool: return o["id"] == option):
		return ""
	match option:
		"use":
			return _use(state, gift)
		"back":
			var giver := _giver(state, gift)
			giver.add_closeness(GIVE_BACK_CLOSENESS)
			return _done(state, gift, TextFormat.line(
					"I gave it back to %s, with the same smile. We're even.") % gift["name"])
		"keep":
			return keep(state, gift_id)
	return ""


## Puts a gift with my keepsakes. swap: the index of the one that makes room on a full shelf.
static func keep(state: GameState, gift_id: int, swap := -1) -> String:
	var gift := find(state, gift_id)
	var shelf := state.leisure.keepsakes
	if gift.is_empty() or not String(gift["done"]).is_empty() \
			or (shelf.size() >= ROOM and (swap < 0 or swap >= shelf.size())):
		return ""
	if shelf.size() >= ROOM:
		shelf.remove_at(swap)
	shelf.append({"item": gift["item"], "from": gift["from"], "name": gift["name"],
			"age": state.player.age, "of": ""})
	return _done(state, gift, TextFormat.line("On the shelf with my keepsakes, where the dust can admire it."))


## A memory for the shelf from somebody who may not be staying, if there's room. memory: {"what":
## "a photo of us", "icon", "says"}.
static func keep_memory(state: GameState, from: LifeCharacter, memory: Dictionary) -> bool:
	var shelf := state.leisure.keepsakes
	if shelf.size() >= ROOM:
		return false
	shelf.append({"item": memory["what"], "from": from.id, "name": from.first_name,
			"age": state.player.age, "of": "", "picture": memory["icon"], "says": memory["says"]})
	return true


## A gift I got becomes one I give. scale: see Interactions.closeness_scale.
static func pass_on(state: GameState, gift_id: int, to: Relationship, scale: float) -> String:
	var gift := find(state, gift_id)
	if gift.is_empty() or not String(gift["done"]).is_empty() or not can_pass_on(state, gift) \
			or to.person.id == int(gift["from"]):
		return ""
	var text := state.gift_data.give_item(state, to, String(gift["item"]), String(gift["like"]),
			int(gift["tier"]), scale)
	var giver := _giver(state, gift)
	if giver != null and state.rng.chance(NOTICE_CHANCE):
		giver.add_closeness(NOTICE_CLOSENESS)
		text += " " + TextFormat.line("%s recognised it. Of course.") % gift["name"]
	gift["done"] = text
	return text


## What somebody gave me is dealt with elsewhere. text: how.
static func settle(state: GameState, person_id: int, text: String) -> void:
	if not is_open(state):
		return
	for gift: Dictionary in state.leisure.gifts["list"]:
		if int(gift["from"]) == person_id and String(gift["done"]).is_empty():
			gift["done"] = text


## Somebody died: what I kept from them makes it a little easier.
static func comfort(state: GameState, person_id: int) -> int:
	return COMFORT if state.leisure.keepsakes.any(
			func(k: Dictionary) -> bool: return int(k["from"]) == person_id) else 0


## My shelf, the oldest first: [{"icon", "name", "who", "when", "person", "note"}].
static func shelf(state: GameState) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for kept in state.leisure.keepsakes:
		var r := state.find_relation(int(kept["from"]))
		var age := int(kept["age"])
		var of := String(kept["of"])
		var text := name_of(kept) + ". "
		if not of.is_empty():
			text += TextFormat.line("%s gave it to %s, who kept it for %d years.") % [kept["name"], of,
					maxi(int(kept.get("years", 1)), 1)]
		elif kept.has("says"):
			text += _with_name(kept["says"], kept)
		else:
			text += TextFormat.line("%s gave it to me when I turned %d.") % [kept["name"], age]
			if r != null and r.died_at >= 0:
				text += " " + TextFormat.line("%s died when I was %d. It stays.") % [kept["name"], r.died_at]
			elif r != null and r.kind == "ex":
				text += " " + TextFormat.line("We don't talk. The gift and I do.")
			else:
				text += " " + _with_name(thing_of(state, kept).get("says", ""), kept)
		out.append({"icon": icon_of(state, kept), "name": name_of(kept), "who": kept["name"],
				"when": TextFormat.line("%s's") % of if not of.is_empty()
				else TextFormat.line("at %d") % age,
				"person": r.person if r != null else null, "note": text})
	return out


## What I kept goes to my heir, with the names. of: what they called me.
static func pass_down(old: GameState, heir: GameState, of: String) -> void:
	for kept in old.leisure.keepsakes:
		var one := kept.duplicate()
		if String(one["of"]).is_empty():
			one["of"] = of
			one["years"] = old.player.age - int(one["age"])
		heir.leisure.keepsakes.append(one)


static func _use(state: GameState, gift: Dictionary) -> String:
	var thing := thing_of(state, gift)
	var use := String(thing["use"])
	_cheer(state, int(HAPPINESS.get(use, 0)))
	var giver := _giver(state, gift)
	if giver != null:
		giver.add_closeness(int(CLOSENESS.get(use, 0)))
	if use in ["read", "use"]:
		Attributes.add_xp(state.player, String(gift["attr"]), XP)
	return _done(state, gift, _with_name(thing["done"], gift))


static func _done(state: GameState, gift: Dictionary, text: String) -> String:
	gift["done"] = text
	state.log_with({"person": int(gift["from"])}, text)
	return text


static func _joy_left(state: GameState) -> int:
	return MOST_HAPPINESS - int(state.leisure.gifts["joy"])


static func _cheer(state: GameState, amount: int) -> void:
	var gain := mini(amount, _joy_left(state))
	state.leisure.gifts["joy"] = int(state.leisure.gifts["joy"]) + gain
	state.player.add_stat("happiness", gain)


# "Happiness +3 · Zuri +6".
static func _gain_text(state: GameState, use: String, giver: Relationship, name: String) -> String:
	var bits: Array[String] = []
	var joy := mini(int(HAPPINESS.get(use, 0)), _joy_left(state))
	if joy > 0:
		bits.append(TextFormat.line("Happiness +%d") % joy)
	if giver != null and CLOSENESS.has(use):
		bits.append("%s +%d" % [name, int(CLOSENESS[use])])
	return " · ".join(bits) if not bits.is_empty() else TextFormat.line("Just for fun")


static func _giver(state: GameState, gift: Dictionary) -> Relationship:
	var r := state.find_relation(int(gift["from"]))
	return r if r != null and r.is_alive() else null


static func _can_go(state: GameState) -> bool:
	return state.legal.prison_years == 0 and not state.legal.death_row


static func _with_name(text: String, gift: Dictionary) -> String:
	return TextFormat.line(text).format({"name": gift["name"]})
