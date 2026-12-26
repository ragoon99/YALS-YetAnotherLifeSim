class_name TimeCapsule
extends RefCounted
## Three things in a box, for ten, twenty-five or fifty years: Leisure.capsule is {} or {"year":
## buried, "age": mine then, "open": the year, "things"}. If I'm gone by then, my heir opens it (see
## pass_on and Dynasty.capsules). A piece off my shelf waits in Collection.buried.
## Option ids "capsule:bury:<years>:<thing>+<thing>+<thing>" and "capsule:dig".

const ID := "capsule"
const MIN_AGE := 8
const THINGS := 3
const YEARS: Array[int] = [10, 25, 50]
const USUAL_YEARS := 25
const MONEY := 50
const DIG_HAPPINESS := -2
const HAPPINESS := 8
const HEIR_HAPPINESS := 6
const PHOTO_CLOSENESS := 6
const CALL_CLOSENESS := 10
const KEEP_HAPPINESS := 2
## What a collector pays for the paper: more the older it is.
const PAPER_PER_YEAR := 12
const ME := 1  # my person id


static func row(state: GameState) -> Dictionary:
	return {"label": TextFormat.line("Time capsule")} if state.player.age >= MIN_AGE else {}


static func prompt(state: GameState) -> String:
	if not state.leisure.capsule.is_empty():
		return TextFormat.line("It's down there. I try not to think about it.")
	return TextFormat.line("A gift for me, from someone with better knees.")


## Without a capsule: one with the first things there are. What's in it is picked on the sheet.
static func options(state: GameState) -> Array[Dictionary]:
	if not state.leisure.capsule.is_empty():
		var name := TextFormat.line("Dig it up now")
		return [{"id": "capsule:dig", "name": name, "label": name,
				"fact": TextFormat.line("No patience, no surprise: Happiness −%d") % -DIG_HAPPINESS}]
	var ids: Array[String] = []
	for thing: Dictionary in things(state).slice(0, THINGS):
		ids.append(thing["id"])
	var bury := TextFormat.line("Bury it")
	return [{"id": bury_id(USUAL_YEARS, ids), "name": bury, "label": bury}]


static func bury_id(years: int, ids: Array[String]) -> String:
	return "capsule:bury:%d:%s" % [years, "+".join(ids)]


static func years_left(state: GameState) -> int:
	return maxi(int(state.leisure.capsule.get("open", state.year)) - state.year, 0)


## What I could put in: [{"id", "name", "icon"}].
static func things(state: GameState) -> Array[Dictionary]:
	var out: Array[Dictionary] = [
		{"id": "letter", "name": TextFormat.line("A letter to me"), "icon": "letter"}]
	var who := _closest(state)
	out.append({"id": "photo", "icon": "photo", "name": TextFormat.line("Photo of me")
			if who == null else TextFormat.line("Photo of %s") % who.person.first_name})
	if not Headlines.told(state).is_empty():
		out.append({"id": "paper", "name": TextFormat.line("Today's paper"), "icon": "news"})
	var money := Countries.scale_money(state, MONEY)
	if state.player.money >= money:
		out.append({"id": "money", "name": TextFormat.money(money), "icon": "coin"})
	if not _shelf_piece(state).is_empty():
		out.append({"id": "shelf", "name": TextFormat.line("From my shelf"), "icon": "medal"})
	out.append({"id": "drawing", "name": TextFormat.line("A bad drawing"), "icon": "crayon"})
	return out


static func do_option(state: GameState, option_id: String) -> String:
	if option_id == "capsule:dig":
		return _dig(state)
	var ids: Array[String] = []
	ids.assign(option_id.get_slice(":", 3).split("+", false))
	return _bury(state, int(option_id.get_slice(":", 2)), ids)


static func _bury(state: GameState, years: int, ids: Array[String]) -> String:
	var there := things(state).map(func(t: Dictionary) -> String: return t["id"])
	if not state.leisure.capsule.is_empty() or years not in YEARS or ids.size() != THINGS \
			or not ids.all(func(id: String) -> bool: return id in there and ids.count(id) == 1):
		return ""
	var inside: Array[Dictionary] = []
	for id in ids:
		inside.append(_put_in(state, id))
	state.leisure.capsule = {"year": state.year, "age": state.player.age,
			"open": state.year + years, "things": inside}
	return TextFormat.line("I buried a box in the garden, for %d. A neighbor watched and asked nothing.") \
			% (state.year + years)


static func _put_in(state: GameState, id: String) -> Dictionary:
	match id:
		"letter":
			return {"id": id, "n": state.rng.randi_range(0,
					state.pastime_data.texts("letters").size() - 1)}
		"drawing":
			return {"id": id, "n": state.rng.randi_range(0,
					state.pastime_data.texts("drawings").size() - 1)}
		"photo":
			var who := _closest(state)
			return {"id": id, "person": who.person.id if who != null else ME,
					"name": who.person.first_name if who != null else state.player.first_name}
		"paper":
			return {"id": id, "text": Headlines.first_sentence(Headlines.told(state)[0]["text"])}
		"money":
			var amount := Countries.scale_money(state, MONEY)
			state.player.money -= amount
			return {"id": id, "amount": amount}
	var piece := _shelf_piece(state)
	var c := state.finances.collection
	c.buried[piece] = (c.pieces[piece] as Dictionary).duplicate(true)
	Collecting.lose(state, piece)
	return {"id": id, "piece": piece}


static func _dig(state: GameState) -> String:
	var capsule := state.leisure.capsule
	if capsule.is_empty():
		return ""
	state.leisure.capsule = {}
	_take_out(state, capsule)
	state.player.add_stat("happiness", DIG_HAPPINESS)
	return TextFormat.line("I dug it up. Everything was exactly as I'd left it, which was the problem.")


# The money and the piece are mine again.
static func _take_out(state: GameState, capsule: Dictionary) -> void:
	var c := state.finances.collection
	for thing: Dictionary in capsule["things"]:
		if thing.has("amount"):
			state.player.money += int(thing["amount"])
		elif thing.has("piece") and c.buried.has(thing["piece"]):
			var piece: Dictionary = c.buried[thing["piece"]]
			c.buried.erase(thing["piece"])
			if not (piece["owners"] as Array).is_empty() and piece["how"] == "heir":
				piece["got"] = state.player.age
			c.pieces[thing["piece"]] = piece


# Who I'd want to see again, null for nobody.
static func _closest(state: GameState) -> Relationship:
	var best: Relationship = null
	for r in state.living():
		if r.kind in ["teacher", "rival", "ex", "affair", "boss"]:
			continue
		if best == null or r.closeness > best.closeness:
			best = r
	return best


# The piece I'd miss least, "" without any.
static func _shelf_piece(state: GameState) -> String:
	if state.assets == null or not Collecting.can_collect(state):
		return ""
	var best := ""
	var least := 0
	for id: String in state.finances.collection.pieces:
		if state.finances.collection.live.get("id", "") == id:
			continue
		var worth := Collecting.worth_of(state, state.assets, id)
		if best.is_empty() or worth < least:
			best = id
			least = worth
	return best


# Opening it -----------------------------------------------------------------------------------

## The things as rows: [{"icon", "name", "line"}], with what became of them once it's opened.
static func rows(state: GameState, capsule: Dictionary, opened: bool) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for thing: Dictionary in capsule["things"]:
		out.append(_opened(state, thing, capsule) if opened else _waiting(state, thing))
	return out


static func _waiting(state: GameState, thing: Dictionary) -> Dictionary:
	match String(thing["id"]):
		"letter":
			return _thing("letter", TextFormat.line("A letter to me"),
					TextFormat.line("Sealed. I already forgot what I wrote."))
		"photo":
			return _thing("photo", _photo_name(thing), TextFormat.line("Taken on a good day"))
		"paper":
			return _thing("news", TextFormat.line("The paper of that day"), "“%s”" % thing["text"])
		"money":
			return _thing("coin", TextFormat.money(int(thing["amount"])),
					TextFormat.line("I could use it. That's the test."))
		"shelf":
			return _thing("medal", state.assets.valuables.name_of(thing["piece"]),
					TextFormat.line("The shelf has a gap now"))
	return _thing("crayon", TextFormat.line("A bad drawing"),
			TextFormat.line("The world isn't ready for it yet"))


static func _opened(state: GameState, thing: Dictionary, capsule: Dictionary) -> Dictionary:
	var mine := not capsule.has("gender")
	var data := state.pastime_data
	match String(thing["id"]):
		"letter":
			if not mine:
				var letters := data.texts("heir_letters")
				return _thing("letter", TextFormat.line("A letter from %s") % who_left(capsule),
						TextFormat.line(String(letters[int(thing["n"]) % letters.size()])))
			var letter := data.list("letters")[int(thing["n"]) % data.list("letters").size()]
			return _thing("letter", TextFormat.line("A letter to me"), "“%s” %s" % [
					TextFormat.line(String(letter["ask"])), TextFormat.line(String(letter["yes"
					if Conditions.evaluate(letter["when"], state) else "no"]))])
		"photo":
			return _opened_photo(state, thing, mine)
		"paper":
			return _thing("news", TextFormat.line("The paper from back then"),
					TextFormat.line("“%s” It was all anybody talked about.") % thing["text"])
		"money":
			return _thing("coin", TextFormat.money(int(thing["amount"])),
					TextFormat.line("All there. I counted it twice, for old times' sake.") if mine
					else TextFormat.line("“For ice cream”, it says on it."))
		"shelf":
			return _thing("medal", state.assets.valuables.name_of(thing["piece"]),
					TextFormat.line("I knew I'd put it somewhere safe.") if mine
					else TextFormat.line("So that's where it went. We looked for years."))
	var drawings := data.texts("drawings")
	return _thing("crayon", TextFormat.line("A bad drawing"),
			TextFormat.line(String(drawings[int(thing["n"]) % drawings.size()])))


static func _opened_photo(state: GameState, thing: Dictionary, mine: bool) -> Dictionary:
	var id := int(thing["person"])
	if id == ME:
		return _thing("photo", TextFormat.line("Photo of me"),
				TextFormat.line("So much hair, and no idea what's coming.") if mine
				else TextFormat.line("I'm very small in it, and very sure of something."))
	var r := state.find_relation(id)
	if not mine:
		if r == null:
			return _thing("photo", _photo_name(thing),
					TextFormat.line("I never met this person. They look like they had fun."))
		return _thing("photo", TextFormat.line("Photo of %s") % (r.title()
				if r.is_family() else r.person.first_name),
				TextFormat.line("Laughing at whoever holds the camera"))
	if r == null or r.kind == "ex":
		return _thing("photo", _photo_name(thing),
				TextFormat.line("We don't talk any more. We look happy, though."))
	if not r.is_alive():
		return _thing("photo", _photo_name(thing), TextFormat.line("I look at it longer than I'd planned."))
	return _thing("photo", _photo_name(thing),
			TextFormat.line("%s says we look like children. We were.") % r.person.first_name)


static func _photo_name(thing: Dictionary) -> String:
	return TextFormat.line("Photo of me") if int(thing["person"]) == ME \
			else TextFormat.line("Photo of %s") % thing["name"]


static func _thing(icon: String, name: String, line: String) -> Dictionary:
	return {"icon": icon, "name": name, "line": line}


## Who buried a capsule that isn't mine: "Dad".
static func who_left(capsule: Dictionary) -> String:
	var back := int(capsule["back"])
	return Pastimes.mom_or_dad(capsule["gender"]) if back == 1 \
			else Heirlooms.title(capsule["name"], capsule["gender"], back)


## The capsule whose year has come, mine first, or {}.
static func due(state: GameState) -> Dictionary:
	var mine := state.leisure.capsule
	if not mine.is_empty() and int(mine["open"]) <= state.year:
		return mine
	for capsule in state.dynasty.capsules:
		if int(capsule["open"]) <= state.year and state.player.age >= MIN_AGE:
			return capsule
	return {}


static func on_year(state: GameState) -> void:
	if due(state).is_empty() or state.pending_events.any(
			func(p: Dictionary) -> bool: return p.get("pastime", "") == "capsule"):
		return
	Pastimes.queue(state, "capsule")


## The finished life's capsule, and any it still waited for, go to the heir. parent_id: the
## finished life's own person id now.
static func pass_on(old: GameState, state: GameState, heir_id: int, parent_id: int) -> void:
	var capsules: Array[Dictionary] = []
	for capsule in old.dynasty.capsules:
		var older := capsule.duplicate(true)
		older["back"] = int(older["back"]) + 1
		capsules.append(older)
	if not old.leisure.capsule.is_empty():
		var mine := old.leisure.capsule.duplicate(true)
		mine.merge({"name": old.player.first_name, "gender": old.player.gender, "back": 1})
		capsules.append(mine)
	for capsule in capsules:
		for thing: Dictionary in capsule["things"]:
			if not thing.has("person"):
				continue
			if int(thing["person"]) == ME:
				thing["person"] = parent_id
			elif int(thing["person"]) == heir_id:
				thing["person"] = ME
	state.dynasty.capsules = capsules
	for id: String in old.finances.collection.buried:
		state.finances.collection.buried[id] = Heirlooms.pass_on(old,
				old.finances.collection.buried[id], old.player.age)


## A capsule from a save, where every number is a float.
static func from_saved(saved: Dictionary) -> Dictionary:
	var out := saved.duplicate(true)
	for key: String in ["year", "age", "open", "back"]:
		if out.has(key):
			out[key] = int(out[key])
	for thing: Dictionary in out.get("things", []):
		for key: String in ["n", "person", "amount"]:
			if thing.has(key):
				thing[key] = int(thing[key])
	return out


static func paper_price(state: GameState, capsule: Dictionary) -> int:
	return Countries.scale_money(state,
			PAPER_PER_YEAR * maxi(state.year - int(capsule["year"]), 1))


static func view(state: GameState) -> Dictionary:
	var capsule := due(state)
	var mine := not capsule.has("gender")
	var out := {"id": "pastime_capsule", "scene": "garden", "ready": true,
			"open": TextFormat.line("Get the spade")}
	var body: Array[Dictionary] = [{"rows": rows(state, capsule, true)}]
	out["body"] = body
	if not mine:
		out["title"] = TextFormat.line("%s left something under the tree") % who_left(capsule)
		out["text"] = TextFormat.line("“Do not open before %d.” It is %d.") \
				% [capsule["open"], state.year]
		out["choices"] = [_heir_choice(state)]
		return out
	out["title"] = TextFormat.line("It's time to dig")
	out["text"] = TextFormat.line("I buried it at %d. I'm %d. The tree got bigger, and so did I.") \
			% [capsule["age"], state.player.age]
	var chips: Array[Dictionary] = [{"kind": "positive",
			"text": TextFormat.line("Happiness +%d") % HAPPINESS}]
	var friend := _in_photo(state, capsule)
	if friend != null:
		chips.append({"kind": "positive", "text": "%s +%d" % [friend.person.first_name,
				PHOTO_CLOSENESS]})
	body.append({"chips": chips})
	if _has(capsule, "paper"):
		out["choices"] = [
			{"label": TextFormat.line("Keep the paper"), "icon": "news",
				"fact": TextFormat.line("Happiness +%d · it goes in the good drawer") % KEEP_HAPPINESS},
			{"label": TextFormat.line("Sell it to a collector"), "icon": "coin",
				"fact": TextFormat.line("Somebody out there misses that year"),
				"price": "+" + TextFormat.money(paper_price(state, capsule))},
		]
	else:
		out["choices"] = [{"label": TextFormat.line("Carry it all inside"), "main": true}]
	return out


# Someone to call about it.
static func _heir_choice(state: GameState) -> Dictionary:
	var who := _to_call(state)
	if who == null:
		return {"label": TextFormat.line("Carry it all inside"), "main": true,
				"fact": TextFormat.line("Happiness +%d") % HEIR_HAPPINESS}
	var name := who.title() if who.kind != "sibling" else who.person.first_name
	return {"label": TextFormat.line("Call %s") % name, "main": true, "fact": "%s +%d · %s" % [name,
			CALL_CLOSENESS, TextFormat.line("Happiness +%d") % HEIR_HAPPINESS]}


static func _to_call(state: GameState) -> Relationship:
	for kind: String in ["mother", "father", "sibling"]:
		var kinds: Array[String] = [kind]
		var there := state.living(kinds)
		if not there.is_empty():
			return there[0]
	return null


static func _has(capsule: Dictionary, id: String) -> bool:
	return (capsule["things"] as Array).any(func(t: Dictionary) -> bool: return t["id"] == id)


# Whoever is on my photo, if we still talk.
static func _in_photo(state: GameState, capsule: Dictionary) -> Relationship:
	for thing: Dictionary in capsule["things"]:
		if thing.has("person") and int(thing["person"]) != ME:
			var r := state.find_relation(int(thing["person"]))
			return r if r != null and r.is_alive() and r.kind != "ex" else null
	return null


static func resolve(state: GameState, choice_index: int) -> Dictionary:
	var capsule := due(state)
	if capsule.has("gender"):
		state.dynasty.capsules.erase(capsule)
		_take_out(state, capsule)
		state.player.add_stat("happiness", HEIR_HAPPINESS)
		var who := _to_call(state)
		if who == null:
			return {"text": TextFormat.line(
					"I opened what %s had buried. Then I sat under the tree until it got dark.")
					% who_left(capsule)}
		who.add_closeness(CALL_CLOSENESS)
		Pastimes.note(state, "%s +%d" % [who.person.first_name, CALL_CLOSENESS])
		return {"text": TextFormat.line(
				"I opened what %s had buried, and read it out on the phone. We both blamed the line.")
				% who_left(capsule)}
	var friend := _in_photo(state, capsule)
	var price := paper_price(state, capsule)
	state.leisure.capsule = {}
	_take_out(state, capsule)
	state.player.add_stat("happiness", HAPPINESS)
	if friend != null:
		friend.add_closeness(PHOTO_CLOSENESS)
		Pastimes.note(state, "%s +%d" % [friend.person.first_name, PHOTO_CLOSENESS])
	if not _has(capsule, "paper"):
		return {"text": TextFormat.line(
				"I opened my time capsule. The person who buried it had a lot of faith in me.")}
	if choice_index == 0:
		state.player.add_stat("happiness", KEEP_HAPPINESS)
		return {"text": TextFormat.line(
				"I opened my time capsule and kept the paper. The crossword is still not done.")}
	state.player.money += price
	return {"text": TextFormat.line(
			"I opened my time capsule and sold the paper. The collector wore gloves. I'd worn jam.")}
