class_name Outings
extends RefCounted
## Going out (data/outings.json): places, a walk through the city and the library, and who comes
## along. Everything has a yearly limit, kept in Leisure.used_this_year. Option ids "go:<place>",
## "walk:<hood>" and "read:<book>".

const GO := "goout"
const WALK := "explore"
const LIBRARY := "library"
const ACTIVITIES: Array[String] = [GO, WALK, LIBRARY]
## Leisure.company before I've picked somebody.
const NOT_PICKED := -1
const ALONE := 0
const GO_AGE := 5
const WALK_AGE := 8
const LIBRARY_AGE := 5
## Children don't go out alone, and don't pay.
const ALONE_AGE := 13
const BOOKS := 2
const READ_XP := 2.5
const NEAREST := 3
## Nobody who likes me less comes along.
const LIKES_ME := 15
const WALK_CLOSENESS := 4
const DOWNTOWN_HAPPINESS := 3
const MEET_CHANCE := 0.45
const FIND_CHANCE := 0.3
const ROUGH_FIND_CHANCE := 0.35
const ROBBED_CHANCE := 0.3
const ROUGH_OFFER_CHANCE := 0.2
const WALLET := 150
## The dearest piece (its usual worth) an old shop or a car boot in the Rough end has for me.
const FIND_WORTH := 400
const ROUGH_FIND_WORTH := 2000

var places: Array[Dictionary] = []
var walks: Array[Dictionary] = []
var books: Array[Dictionary] = []


## A missing or malformed file leaves the lists empty (DataLoader reports the error).
func load_file(path: String) -> void:
	set_data(DataLoader.load_dict(path))


func set_data(data: Dictionary) -> void:
	places.assign(data.get("places", []))
	walks.assign(data.get("walks", []))
	books.assign(data.get("books", []))


func activities(state: GameState) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var age := state.player.age
	if not places.is_empty() and age >= GO_AGE and _has_company(state, GO):
		out.append({"id": GO, "label": TextFormat.line("Go out")})
	if not walks.is_empty() and age >= WALK_AGE and _has_company(state, WALK):
		out.append({"id": WALK, "label": TextFormat.line("Explore the city")})
	return out


func library(state: GameState) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if not books.is_empty() and state.player.age >= LIBRARY_AGE:
		out.append({"id": LIBRARY, "label": TextFormat.line("Library")})
	return out


func options(state: GameState, activity_id: String) -> Array[Dictionary]:
	match activity_id:
		GO:
			return _place_options(state)
		WALK:
			return _walk_options(state)
		LIBRARY:
			return _book_options(state)
	return []


func prompt(state: GameState, activity_id: String) -> String:
	match activity_id:
		GO:
			return TextFormat.line("The sofa will still be there tomorrow.")
		WALK:
			return TextFormat.line("I live here. I should look at it.") if walks_left(state) > 0 \
					else TextFormat.line("I've seen it for this year. It will move things around for the next.")
		LIBRARY:
			return TextFormat.line("It's free and nobody may talk to me.")
	return ""


func do_option(state: GameState, people: People, option_id: String) -> String:
	var id := option_id.get_slice(":", 1)
	match option_id.get_slice(":", 0):
		"go":
			return _go(state, _def(places, id))
		"walk":
			return _walk(state, people, id)
		"read":
			return _read(state, _def(books, id))
	push_error("Outings: unknown option " + option_id)
	return ""


# Company -------------------------------------------------------------------------------------

## Who comes along to GO or WALK: a relationship, or null when I go alone. Until I pick
## somebody that's my partner or else whoever I'm closest to for GO, and nobody for WALK.
static func company(state: GameState, activity_id: String) -> Relationship:
	var picked := int(state.leisure.company.get(activity_id, NOT_PICKED))
	var alone_ok := state.player.age >= ALONE_AGE
	if picked == ALONE and alone_ok:
		return null
	var r := state.find_relation(picked)
	if r != null and r.is_alive() and reason_not(r, activity_id).is_empty():
		return r
	if activity_id == WALK and alone_ok:
		return null
	var near := nearest(state, activity_id)
	return near[0] if not near.is_empty() else null


## person_id: ALONE for nobody.
static func pick_company(state: GameState, activity_id: String, person_id: int) -> void:
	state.leisure.company[activity_id] = person_id


## Everybody I know who might come: my love life, then closest first; those who can't are last.
static func known(state: GameState, activity_id: String) -> Array[Relationship]:
	var out := state.living()
	out.assign(out.filter(func(r: Relationship) -> bool: return r.kind != "teacher"))
	out.sort_custom(func(a: Relationship, b: Relationship) -> bool:
		var a_can := reason_not(a, activity_id).is_empty()
		if a_can != reason_not(b, activity_id).is_empty():
			return a_can
		return love_first(a, b))
	return out


## For sorting: my love life, then whoever I'm closest to.
static func love_first(a: Relationship, b: Relationship) -> bool:
	if a.love_rank() != b.love_rank():
		return a.love_rank() < b.love_rank()
	return a.closeness > b.closeness if a.closeness != b.closeness \
			else a.person.id < b.person.id


## The faces on the sheet: my love life, who I picked last time, then whoever I'm closest to. My
## last pick is always one of them.
static func nearest(state: GameState, activity_id: String) -> Array[Relationship]:
	var out := known(state, activity_id)
	out.assign(out.filter(func(r: Relationship) -> bool:
		return reason_not(r, activity_id).is_empty()))
	var last := state.find_relation(int(state.leisure.company.get(activity_id, NOT_PICKED)))
	if last in out and last.love_rank() == 2:
		out.erase(last)
		var love := out.filter(func(r: Relationship) -> bool: return r.love_rank() < 2).size()
		out.insert(mini(love, NEAREST - 1), last)
	elif out.find(last) >= NEAREST:
		out.erase(last)
		out.insert(NEAREST - 1, last)
	return out.slice(0, NEAREST)


## Why somebody can't come, "" if they can.
static func reason_not(r: Relationship, activity_id: String) -> String:
	if r.away:
		return TextFormat.line("Lives far away")
	if r.ill:
		return TextFormat.line("Too ill")
	if r.person.age < 3:
		return TextFormat.line("Too small")
	if activity_id == GO and r.person.age < 6:
		return TextFormat.line("Asleep by eight")
	if r.closeness < LIKES_ME:
		return TextFormat.line("Would rather not")
	return ""


static func _has_company(state: GameState, activity_id: String) -> bool:
	return state.player.age >= ALONE_AGE or not nearest(state, activity_id).is_empty()


# Going out ------------------------------------------------------------------------------------

func _place_options(state: GameState) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var done := TextFormat.line("Done this year")
	for def in places:
		if state.player.age < int(def["min_age"]):
			continue
		var name := TextFormat.line(String(def["name"]))
		var option := {"id": "go:" + String(def["id"]), "name": name, "label": name,
				"room_for": [done]}
		if option["id"] in state.leisure.used_this_year:
			option.merge({"off": true, "hint": done})
		else:
			option["cost"] = price(state, def)
		out.append(option)
	return out


## For me and whoever comes along. My parents pay while I'm small.
func price(state: GameState, def: Dictionary) -> int:
	if state.player.age < ALONE_AGE:
		return 0
	var tickets := 1 if company(state, GO) == null else 2
	return Countries.scale_money(state, int(def["cost"]) * tickets)


func _go(state: GameState, def: Dictionary) -> String:
	var p := state.player
	var cost := price(state, def)
	if not p.can_pay(cost):
		return TextFormat.line("I counted my money outside and went home. The poster was nice.")
	p.money -= cost
	state.leisure.used_this_year.append("go:" + String(def["id"]))
	if def["id"] == "cinema":
		state.count("cinema")
	var who := company(state, GO)
	var xp: Dictionary = def.get("xp", {})
	for key: String in xp:
		Attributes.add_xp(p, key, float(xp[key]) * Bonuses.xp_multiplier(state.bonuses))
	p.add_stat("happiness", int(def["happiness" if who != null else "alone"]))
	if def.has("offer"):
		Addiction.maybe_offer(state, float(def["offer"]), who)
	var texts: Array = def["with_texts" if who != null else "alone_texts"]
	if who != null:
		who.add_closeness(int(def["closeness"]))
	return StoryText.format(state, String(state.rng.pick(texts)), who)


# A walk ---------------------------------------------------------------------------------------

func walks_left(state: GameState) -> int:
	return 0 if state.leisure.used_this_year.any(
			func(u: String) -> bool: return u.begins_with("walk:")) else 1


func _walk_options(state: GameState) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var done := TextFormat.line("Done this year")
	for def in walks:
		if state.player.age < int(def["min_age"]):
			continue
		var name := TextFormat.line(String(def["name"]))
		var option := {"id": "walk:" + String(def["id"]), "name": name, "label": name,
				"fact": TextFormat.line(String(def["fact"])), "off": walks_left(state) == 0}
		if option["id"] in state.leisure.used_this_year:
			option["fact"] = done
		out.append(option)
	return out


func _walk(state: GameState, people: People, hood: String) -> String:
	if walks_left(state) == 0:
		return ""
	state.leisure.used_this_year.append("walk:" + hood)
	var who := company(state, WALK)
	if who != null:
		who.add_closeness(WALK_CLOSENESS)
	var p := state.player
	match hood:
		"downtown":
			p.add_stat("happiness", DOWNTOWN_HAPPINESS)
			return _told(state, who, "Everything downtown blinks, including the man who sold me a hat. I like the hat.",
					"{target} and I counted eleven people shouting into phones. {target} joined in for a while.")
		"old_town":
			var found := _find(state, FIND_CHANCE, FIND_WORTH)
			if not found.is_empty():
				return TextFormat.line("In a shop with a bell and no prices I was given this, because it 'looked at me': %s.") % found
			p.add_stat("happiness", 2)
			return _told(state, who, "I found a street I had never seen. It turned out to be mine, from the back.",
					"{target} went into a shop for a minute. It's evening now, and we own a very small spoon.")
		"suburbs":
			if state.rng.chance(MEET_CHANCE):
				var friend := Activities.make_friend(state, people)
				return TextFormat.line("I waved at someone's hedge. The hedge waved back: it was %s, who is %d and now my friend.") \
						% [friend.person.first_name, friend.person.age]
			p.add_stat("happiness", 1)
			return _told(state, who, "The suburbs were so quiet that I heard a lawn. I walked back on tiptoe.",
					"{target} and I picked a house for the day we get rich, and a curtain colour. We argued about the curtain.")
	return _rough_end(state, who)


func _rough_end(state: GameState, who: Relationship) -> String:
	var p := state.player
	if state.rng.chance(ROBBED_CHANCE):
		var lost := clampi(Countries.scale_money(state, WALLET), 0, maxi(p.money, 0))
		p.money -= lost
		p.add_stat("happiness", -5)
		return TextFormat.line("Someone took my wallet and left me the photo that was in it. I don't look good in that photo.")
	Addiction.maybe_offer(state, ROUGH_OFFER_CHANCE, who)
	var found := _find(state, ROUGH_FIND_CHANCE, ROUGH_FIND_WORTH)
	if not found.is_empty():
		return TextFormat.line("A man opened the boot of a car and asked no questions, so I didn't either. I took this home: %s.") % found
	p.add_stat("happiness", 1)
	return _told(state, who, "Nothing happened to me in the Rough end. I walked very fast to make sure of it.",
			"{target} and I walked through the Rough end like we had business there. Our business was leaving.")


## Puts a real little piece on my shelf. Returns its name, "" when there was nothing.
func _find(state: GameState, chance: float, most: int) -> String:
	if state.assets == null or not state.assets.valuables.is_ready() \
			or not Collecting.can_collect(state) or not state.rng.chance(chance):
		return ""
	var c := state.finances.collection
	var ids: Array[String] = []
	for piece in state.assets.valuables.pieces:
		if int(piece["value"]) <= most and not c.is_taken(piece["id"]):
			ids.append(String(piece["id"]))
	if ids.is_empty():
		return ""
	var id := String(state.rng.pick(ids))
	Collecting.take(state, state.assets, Collecting.find(c, id), 0, "flea")
	return state.assets.valuables.name_of(id)


static func _told(state: GameState, who: Relationship, alone: String, with: String) -> String:
	return StoryText.format(state, alone if who == null else with, who)


# The library ----------------------------------------------------------------------------------

func books_left(state: GameState) -> int:
	return BOOKS - state.leisure.used_this_year.filter(
			func(u: String) -> bool: return u.begins_with("read:")).size()


func _book_options(state: GameState) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var done := TextFormat.line("Read this year")
	for def in books:
		var name := TextFormat.line(String(def["name"]))
		var hint := TextFormat.line("Happiness +%d") % int(def["happiness"]) \
				if def.has("happiness") else TextFormat.line("Trains %s") \
				% TextFormat.line(String(def["xp"]).capitalize())
		var option := {"id": "read:" + String(def["id"]), "name": name, "hint": hint,
				"room_for": [hint, done], "off": books_left(state) <= 0,
				"label": "%s: %s" % [name, hint]}
		if option["id"] in state.leisure.used_this_year:
			option.merge({"off": true, "hint": done}, true)
		out.append(option)
	return out


func _read(state: GameState, def: Dictionary) -> String:
	state.leisure.used_this_year.append("read:" + String(def["id"]))
	if def.has("xp"):
		Attributes.add_xp(state.player, String(def["xp"]),
				READ_XP * Bonuses.xp_multiplier(state.bonuses))
	state.player.add_stat("happiness", int(def.get("happiness", 0)))
	return TextFormat.line(String(def["text"]))


static func _def(list: Array[Dictionary], id: String) -> Dictionary:
	for def in list:
		if def["id"] == id:
			return def
	return {}


## Problems in outings.json, for the content linter.
static func validate(data: Dictionary) -> Array[String]:
	var problems: Array[String] = []
	for key: String in ["places", "walks", "books"]:
		var ids := {}
		var list: Array = data.get(key, [])
		if list.is_empty():
			problems.append("no " + key)
		for def: Dictionary in list:
			var id := String(def.get("id", ""))
			if id.is_empty() or ids.has(id) or String(def.get("name", "")).is_empty():
				problems.append("%s: missing or duplicate id, or no name: '%s'" % [key, id])
			ids[id] = true
			var trained: Dictionary = def["xp"] if typeof(def.get("xp")) == TYPE_DICTIONARY else {}
			if typeof(def.get("xp")) == TYPE_STRING:
				trained[def["xp"]] = 1
			for attr: String in trained:
				if attr not in LifeConst.ATTRIBUTES:
					problems.append("%s: unknown attribute '%s'" % [id, attr])
			if key == "places":
				for need: String in ["with_texts", "alone_texts"]:
					if (def.get(need, []) as Array).is_empty():
						problems.append("%s: missing %s" % [id, need])
				for need: String in ["cost", "min_age", "happiness", "alone", "closeness"]:
					if not def.has(need):
						problems.append("%s: missing %s" % [id, need])
			elif key == "books" and (String(def.get("text", "")).is_empty()
					or not (def.has("xp") or def.has("happiness"))):
				problems.append("%s: needs a text and xp or happiness" % id)
			elif key == "walks" and String(def.get("fact", "")).is_empty():
				problems.append("%s: missing fact" % id)
	return problems
