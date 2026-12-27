class_name Nights
extends RefCounted
## After dark: a night in with somebody I love, a night out and who I meet there, the morning after
## one night, something casual, and speed dating. Everybody is 18 or older (Love.both_adults), the
## door closes, and a no costs nothing. Texts are in love.json and after_dark.json.
## One night a year counts; more are just nice. Rows for a sheet are {"id", "label", "icon", "hint",
## "mood": "good", "risky", "bad" or "plain", "off"?: can't be done}.

const MOST_OUT := 2
const MOST_GLAD := 3
const NIGHTS_THAT_COUNT := 1
const THINGS := 6
## Below these somebody would rather sleep.
const LEAST_CLOSENESS := 25
const LEAST_SPARK := 10
const DOOR_CLOSENESS := 3
const NUMBER_DC := 35
const HOME_DC := 50
const DRAWN := 25  # how much a place has of the attribute it draws
const ITCH := "itch"
const ITCH_CHANCE := 0.15
const COMES_BACK := 0.5
const SMALL_TOWN := 2  # weight of a city, see countries.json
const TOWN_TALKS := 0.2
const GRIN := 45  # happiness from which I grin instead of wondering
const NAME_CHECK := {"attr": "logic", "dc": 25}
const SNEAK_CHECK := {"attr": "agility", "dc": 40}
const BREAKFAST_DC := 30
const NUMBER_BACK := 0.33
const TRIP_FLING := 0.7
const OFFICIAL_DC := 40
const ANSWER := "love_casual_answer"
const ANSWER_YEARS := 2
const ANSWER_CHANCE := 0.4
const MORNINGS: Array[String] = ["love_morning", "love_morning_2", "love_morning_3", "love_morning_4"]
const TWO_LINES := "love_two_lines"
const TWO_LINES_THEIRS := "love_two_lines_theirs"
## Who may turn up again, and after how many years.
const COMEBACKS: Array[String] = ["back_dentist", "back_landlord", "back_plumber", "back_brother",
	"back_famous", "back_one", "back_interview", "back_book", "back_neighbor", "back_train", "back_judge",
	"back_song"]
const SPEED_ROUNDS := 3


# A night in ----------------------------------------------------------------------------------------

## Whether a night in can be on our page at all.
static func can_stay_in(state: GameState, r: Relationship) -> bool:
	return Love.after_dark(state) and Love.both_adults(state, r.person) \
			and r.kind in Relationship.ROMANTIC


static func in_the_mood(r: Relationship) -> bool:
	return not r.away and r.closeness >= LEAST_CLOSENESS and r.spark >= LEAST_SPARK


static func mood_of(state: GameState, r: Relationship) -> Dictionary:
	var moods: Array = state.love_data.data["moods"]
	return moods[(r.person.id * 3 + state.player.age * 5 + r.nights) % moods.size()]


## {"mood", "line", "rows"}: what suits this evening first, what doesn't last.
static func night_in(state: GameState, r: Relationship) -> Dictionary:
	var mood := mood_of(state, r)
	var things: Array = (state.love_data.data["nights"] as Array).filter(state.launched)
	var suits: Array[Dictionary] = []
	var others: Array[Dictionary] = []
	var never: Array[Dictionary] = []
	var start := r.person.id + state.player.age * 3
	for i in things.size():
		var def: Dictionary = things[(start + i) % things.size()]
		if mood["id"] in (def["suits"] as Array):
			suits.append(def)
		elif mood["id"] in (def.get("never", []) as Array):
			never.append(def)
		else:
			others.append(def)
	var rows: Array[Dictionary] = []
	for def: Dictionary in suits.slice(0, 3) + others.slice(0, THINGS - 3 - mini(never.size(), 1)) \
			+ never.slice(0, 1):
		rows.append(_thing_row(state, r, def, mood))
	var lines: Array = mood["lines"]
	return {"mood": TextFormat.line(String(mood["label"])),
			"line": StoryText.format(state, lines[state.player.age % lines.size()], r), "rows": rows}


static func _thing_row(state: GameState, r: Relationship, def: Dictionary,
		mood: Dictionary) -> Dictionary:
	var parts := PackedStringArray()
	var look := "plain"
	var cost := Countries.scale_money(state, int(def.get("cost", 0)))
	var off := cost > maxi(state.player.money, 0)
	if mood["id"] in (def.get("never", []) as Array):
		parts.append(TextFormat.line("Not tonight. Read the room."))
		look = "risky"
	elif r.nights >= NIGHTS_THAT_COUNT:
		parts.append(TextFormat.line("Just nice this time"))
	else:
		var good: bool = mood["id"] in (def["suits"] as Array)
		if good:
			parts.append(StoryText.format(state, "Suits {their} mood", r))
			look = "good"
		var gain := _gain(def, good)
		parts.append(TextFormat.line("Spark +%d") % gain.x if gain.x >= gain.y
				else TextFormat.line("Closeness +%d") % gain.y)
	if cost > 0:
		parts.append(TextFormat.money(cost))
	if def.has("note") and look == "plain":
		parts.append(StoryText.format(state, def["note"], r))
	return {"id": def["id"], "label": StoryText.format(state, def["label"], r), "icon": def["icon"],
			"hint": " · ".join(parts), "mood": look, "off": off}


# Spark and closeness.
static func _gain(def: Dictionary, suits: bool) -> Vector2i:
	var part := 1 if suits else 2
	return Vector2i(ceili(int(def.get("spark", 0)) / float(part)),
			ceili(int(def.get("closeness", 0)) / float(part)))


static func thing(state: GameState, id: String) -> Dictionary:
	for def: Dictionary in state.love_data.data["nights"]:
		if def["id"] == id:
			return def
	return {}


## Whether an evening leads to the door, where I decide whether we're careful.
static func leads_on(state: GameState, r: Relationship, id: String) -> bool:
	var def := thing(state, id)
	return bool(def.get("door", false)) \
			and mood_of(state, r)["id"] not in (def.get("never", []) as Array)


## The question at the door: careful, not, or a film.
static func door_rows(state: GameState, r: Relationship, id: String) -> Array[Dictionary]:
	var first := r.nights < NIGHTS_THAT_COUNT
	var suits: bool = mood_of(state, r)["id"] in (thing(state, id)["suits"] as Array)
	var spark := TextFormat.line("Spark +%d") % _gain(thing(state, id), suits).x if first \
			else TextFormat.line("Just nice this time")
	var chance := _by_nature(state, r)
	var out: Array[Dictionary] = [{"id": "careful", "label": TextFormat.line("Be careful"),
			"icon": "shield", "hint": "%s · %s" % [spark, TextFormat.line("no surprises")],
			"mood": "plain"}]
	if chance > 0.0:
		out.append({"id": "nature", "label": TextFormat.line("Let nature decide"), "icon": "dice",
				"hint": "%s · %s" % [spark, TextFormat.line("%d%% chance of a baby") % roundi(chance * 100.0)],
				"mood": "risky"})
	else:
		out[0]["label"] = TextFormat.line("Close the door")
		out[0]["icon"] = "door"
		out[0]["hint"] = spark
	out.append({"id": "film", "label": TextFormat.line("Watch a film, asleep by nine"), "icon": "film",
			"hint": TextFormat.line("Closeness +%d") % int(state.love_data.data["film"]["closeness"])
			if not _saw_film(state, r) else TextFormat.line("Just nice this time"),
			"mood": "plain"})
	return out


# A film brings us closer once a year.
static func _saw_film(state: GameState, r: Relationship) -> bool:
	return state.love.years_since("film:%d" % r.person.id, state.player.age) == 0


# Trying for a baby can also mean a clinic. A night can't.
static func _by_nature(state: GameState, r: Relationship) -> float:
	return Family.baby_chance(state, r) if r.person.gender != state.player.gender else 0.0


## An evening that ends at the table, on the sofa, or behind the door. how: "" for one that doesn't
## lead there, else "careful", "nature" or "film". {"text", "icon", "door": the door closed}.
static func spend(state: GameState, people: People, r: Relationship, id: String,
		how := "") -> Dictionary:
	var def := thing(state, id)
	if def.is_empty() or not can_stay_in(state, r) or not in_the_mood(r):
		return {}
	var cost := Countries.scale_money(state, int(def.get("cost", 0)))
	if not state.player.can_pay(cost):
		return {}
	state.player.money -= cost
	var before := r.closeness
	var mood := String(mood_of(state, r)["id"])
	var story := ""
	var door := false
	var lead := StoryText.format(state, def["text"], r)
	if mood in (def.get("never", []) as Array):
		r.add_closeness(-1)
		story = StoryText.format(state,
				"{target} looked at me, then at the sofa. Not tonight. We went to bed with our socks on.", r)
	elif how == "film":
		if not _saw_film(state, r):
			r.add_closeness(int(state.love_data.data["film"]["closeness"]))
			state.love.last["film:%d" % r.person.id] = state.player.age
		story = StoryText.format(state, state.love_data.data["film"]["text"], r)
	elif how.is_empty() or not def.get("door", false):
		_count_night(state, r, _gain(def, mood in (def["suits"] as Array)), 1)
		story = lead
	else:
		door = true
		_count_night(state, r, _gain(def, mood in (def["suits"] as Array)) + Vector2i(0, DOOR_CLOSENESS),
				MOST_GLAD)
		story = _behind_the_door(state)
		if how == "nature":
			var chance := _by_nature(state, r)
			if chance > 0.0 and state.rng.chance(chance):
				story += " " + Family.have_baby(state, people, r)
	state.log_with({"person": r.person.id}, story if not door else "%s %s" % [lead, story])
	state.remember_interaction(r, "love:" + id, def["label"], r.closeness - before, story)
	return {"text": story, "icon": def["icon"], "door": door}


static func _count_night(state: GameState, r: Relationship, gain: Vector2i, happy: int) -> void:
	if r.nights < NIGHTS_THAT_COUNT:
		r.add_spark(gain.x)
		r.add_closeness(gain.y)
	r.nights += 1
	r.dull_years = 0
	be_glad(state, happy)


## Happiness from nights, at most MOST_GLAD a year. Returns how much.
static func be_glad(state: GameState, amount: int) -> int:
	var glad := clampi(amount, 0, MOST_GLAD - state.love.glad)
	state.love.glad += glad
	state.player.add_stat("happiness", glad)
	return glad


static func _behind_the_door(state: GameState) -> String:
	var doors: Array = state.love_data.data["doors"]
	return StoryText.format(state, doors[state.love_data.pick_line(state, "doors", doors)])


# Who I meet ----------------------------------------------------------------------------------------

## "female", "male", "both", or "" when the game can't know yet: what I answered, or whom I loved.
static func meets(state: GameState) -> String:
	if not state.love.meets.is_empty():
		return state.love.meets
	for r in state.relations:
		if r.kind in ["spouse", "partner", "ex"]:
			return r.person.gender
	return ""


static func gender_to_meet(state: GameState) -> String:
	var who := meets(state)
	return state.rng.pick(People.GENDERS) if who not in People.GENDERS else who


## Somebody new, about my age and grown up, who isn't anybody to me yet.
static func somebody(state: GameState, people: People, attr := "") -> LifeCharacter:
	var person := Activities.make_date(state, people, gender_to_meet(state))
	if not attr.is_empty():
		person.add_attr(attr, DRAWN)
	return person


## Somebody on a card: with me only until it's answered, unless something comes of it.
static func stranger(state: GameState, person: LifeCharacter, from_where: String) -> Relationship:
	var r := Relationship.create(person, "stranger", 30, state.player.age)
	r.from_where = from_where
	return state.add_relation(r)


## Strangers no card is about any more go their way.
static func tidy(state: GameState) -> void:
	if state.love.expecting != 0 and not state.pending_events.any(func(p: Dictionary) -> bool:
			return p.get("id", "") in [TWO_LINES, TWO_LINES_THEIRS, Arrivals.DOCTOR]):
		state.love.expecting = 0  # the card is gone, as in prison
	for r in state.living(["stranger"]):
		if not state.pending_events.any(func(p: Dictionary) -> bool:
				return int(p.get("target", 0)) == r.person.id) and state.love.expecting != r.person.id:
			state.relations.erase(r)


# A night out ---------------------------------------------------------------------------------------

static func nights_left(state: GameState) -> int:
	return maxi(MOST_OUT - state.love.outings, 0)


## Where I could go tonight: rows.
static func places(state: GameState) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for def: Dictionary in state.love_data.data["places"]:
		if state.player.age < int(def.get("from", Love.ADULT)) or state.player.age > int(def.get("until", 200)):
			continue
		var cost := Countries.scale_money(state, int(def["cost"]))
		var wait := int(def.get("years", 0)) - state.love.years_since(def["id"], state.player.age)
		var note := TextFormat.line(String(def["note"]))
		if wait > 0:
			note = TextFormat.line("Next year") if wait == 1 else TextFormat.line("In %d years") % wait
		out.append({"id": def["id"], "label": TextFormat.line(String(def["label"])), "icon": def["icon"],
				"hint": "%s · %s" % [TextFormat.money(cost), note], "mood": "plain",
				"off": wait > 0 or cost > maxi(state.player.money, 0) or nights_left(state) == 0})
	return out


static func place(state: GameState, id: String) -> Dictionary:
	for def: Dictionary in state.love_data.data["places"]:
		if def["id"] == id:
			return def
	return {}


## Goes there. {"next": "stranger", "speed", "fling" or "" with a "text"}, {} when it can't be done.
static func go_out(state: GameState, people: People, id: String) -> Dictionary:
	var rows := places(state).filter(func(row: Dictionary) -> bool:
		return row["id"] == id and not row["off"])
	if rows.is_empty() or not Love.after_dark(state) or meets(state).is_empty():
		return {}
	var def := place(state, id)
	state.player.money -= Countries.scale_money(state, int(def["cost"]))
	state.love.outings += 1
	if def.has("years"):
		state.love.last[id] = state.player.age
	match id:
		"trip":
			if state.love.fling.is_empty() and state.rng.chance(TRIP_FLING):
				Flings.start(state, somebody(state, people), "holiday")
				return {"next": "fling"}
			be_glad(state, 2)
			var text := StoryText.format(state, state.love_data.data["trip"]["none"])
			state.log_entry(text)
			return {"next": "", "text": text, "icon": "plane"}
		"speed":
			_start_speed(state, people)
			return {"next": "speed"}
	_meet(state, somebody(state, people, String(def["attr"])), def)
	return {"next": "stranger"}


static func _meet(state: GameState, person: LifeCharacter, def: Dictionary) -> void:
	var who := _as_relation(person)
	var seen: Array = def["seen"]
	var openers: Array = state.love_data.data["openers"]
	state.love.tonight = {"person": person, "place": def["id"],
			"seen": StoryText.format(state, state.rng.pick(seen), who),
			"line": TextFormat.line(String(openers[state.love_data.pick_line(state, "openers", openers)]))}


# For the texts: they aren't anybody to me yet.
static func _as_relation(person: LifeCharacter) -> Relationship:
	return Relationship.create(person, "stranger", 30, 0)


static func _odds(state: GameState, dc: int) -> float:
	return Attributes.check_chance(Dating.appeal(state), dc)


## What I can do about the stranger: rows.
static func stranger_rows(state: GameState) -> Array[Dictionary]:
	var who := _as_relation(state.love.tonight["person"] as LifeCharacter)
	var cheating := Love.promised(state) != null
	var number := roundi(_odds(state, NUMBER_DC) * 100.0)
	var home := roundi(_odds(state, HOME_DC) * 100.0)
	return [
		{"id": "talk", "label": TextFormat.line("Talk until they close"), "icon": "chat",
			"hint": TextFormat.line("A new friend, probably"), "mood": "plain"},
		_risk("number", StoryText.format(state, "Ask for {their} number", who), "phone", number, "",
				cheating),
		_risk("home", StoryText.format(state, "Ask {them} home", who), "moon", home,
				TextFormat.line("just tonight"), cheating),
	] as Array[Dictionary]


# "38% · Risky · just tonight", or "38% · This is cheating".
static func _risk(id: String, label: String, icon: String, odds: int, note: String,
		cheating: bool) -> Dictionary:
	var out := {"id": id, "label": label, "icon": icon, "odds": odds, "hint": note, "mood": "plain"}
	if cheating:
		out["hint"] = TextFormat.line("This is cheating")
		out["mood"] = "bad"
	return out


## "talk", "number" or "home". {"text", "icon", "next": "home" when they said yes to that}.
static func approach(state: GameState, what: String) -> Dictionary:
	if state.love.tonight.is_empty():
		return {}
	var person := state.love.tonight["person"] as LifeCharacter
	var data := state.love_data.data
	var who := _as_relation(person)
	who.from_where = String(place(state, state.love.tonight["place"]).get("met", ""))
	who.met_age = state.player.age
	match what:
		"talk":
			state.love.tonight = {}
			who.kind = "friend"
			who.closeness = state.rng.randi_range(30, 45)
			state.add_relation(who)
			return _tell(state, who, data["talks"], "chat")
		"number":
			if state.rng.chance(_odds(state, NUMBER_DC)):
				state.love.tonight = {}
				who.closeness = state.rng.randi_range(40, 55)
				state.add_relation(who)
				Love.pair(state, who)
				return _tell(state, who, data["numbers"], "phone")
		"home":
			if state.rng.chance(_odds(state, HOME_DC)):
				var lines: Array = data["yes"]
				state.love.tonight["line"] = StoryText.format(state, state.rng.pick(lines), who)
				state.love.tonight["yes"] = true
				return {"text": "", "icon": "moon", "next": "home"}
	state.love.tonight = {}
	return _tell(state, who, data["no"], "coffee")


static func _tell(state: GameState, who: Relationship, lines: Array, icon: String) -> Dictionary:
	var text := StoryText.format(state, state.rng.pick(lines), who)
	state.log_entry(text)
	return {"text": text, "icon": icon, "next": ""}


# One night -----------------------------------------------------------------------------------------

## Whose place it will be: rows.
static func where_rows(state: GameState) -> Array[Dictionary]:
	var who := _as_relation(state.love.tonight["person"] as LifeCharacter)
	var out: Array[Dictionary] = []
	for def: Dictionary in state.love_data.data["where"]:
		if def["id"] == "mine" and (state.home == null or Love.promised(state) != null):
			continue  # somebody else lives there: my parents, or the one who mustn't know
		var cost := Countries.scale_money(state, int(def["cost"]))
		var parts := PackedStringArray()
		if cost > 0:
			parts.append(TextFormat.money(cost))
		parts.append(StoryText.format(state, def["note"], who))
		var glad := mini(MOST_GLAD, MOST_GLAD - state.love.glad)
		if cost == 0 and glad > 0:
			parts.append(TextFormat.line("Happiness +%d") % glad)
		out.append({"id": def["id"], "label": StoryText.format(state, def["label"], who),
				"icon": def["icon"], "hint": " · ".join(parts), "mood": "plain",
				"off": cost > maxi(state.player.money, 0)})
	return out


## The night itself: the door closes. What may come of it is settled here. {"text", "icon", "door",
## "next": "morning" when I wake up somewhere else}.
static func one_night(state: GameState, where: String, careful: bool) -> Dictionary:
	var tonight := state.love.tonight
	if tonight.is_empty() or not tonight.get("yes", false):
		return {}
	var person := tonight["person"] as LifeCharacter
	if not Love.both_adults(state, person):
		return {}
	var rows := where_rows(state).filter(func(row: Dictionary) -> bool:
		return row["id"] == where and not row["off"])
	if rows.is_empty():
		return {}
	if where == "hotel":
		state.player.money -= Countries.scale_money(state, int(state.love_data.data["where"][2]["cost"]))
	var first := state.love.glad == 0
	be_glad(state, MOST_GLAD)
	Love.hide_it(state, person.first_name)
	var text := _behind_the_door(state)
	if not first:
		text += " " + TextFormat.line(String(state.love_data.data["lift"]))
	var who := _as_relation(person)
	if not careful:
		_not_careful(state, person, tonight)
	state.log_entry(text)
	tonight["where"] = where
	if where == "mine":
		var from := String(place(state, tonight["place"]).get("met", "From last night"))
		state.pending_events.push_front({"id": state.rng.pick(MORNINGS),
				"target": _stay_known(state, person, from).person.id})
		state.love.tonight = {}
		return {"text": text, "icon": "moon", "door": true, "next": ""}
	var mornings: Array = (state.love_data.data["mornings"] as Array)
	var at: int = state.love_data.pick_line(state, "mornings", mornings)
	if mornings[at]["at"] != where:  # the next one that fits
		for i in mornings.size():
			var other: Dictionary = mornings[(at + i) % mornings.size()]
			if other["at"] == where:
				at = (at + i) % mornings.size()
				break
	var clues: Array[Array] = []
	for clue: Array in mornings[at]["clues"]:
		clues.append([clue[0], StoryText.format(state, clue[1], who)])
	tonight["morning"] = {"line": StoryText.format(state, mornings[at]["line"], who), "clues": clues}
	return {"text": text, "icon": "moon", "door": true, "next": "morning"}


# The person, as a relation: one there already because of a baby, or a new stranger.
static func _stay_known(state: GameState, person: LifeCharacter, from: String) -> Relationship:
	var r := state.find_relation(person.id)
	return r if r != null else stranger(state, person, from)


static func _not_careful(state: GameState, person: LifeCharacter, tonight: Dictionary) -> void:
	if state.ailments != null and state.rng.chance(ITCH_CHANCE):
		state.ailments.contract(state, ITCH)
	var who := _as_relation(person)
	if state.love.expecting == 0 and state.rng.chance(_by_nature(state, who)):
		var from := String(place(state, tonight["place"]).get("met", "From last night"))
		state.love.expecting = _stay_known(state, person, from).person.id
		state.pending_events.append({"id": TWO_LINES if state.player.gender == "female"
				else TWO_LINES_THEIRS, "target": person.id})


## What I can do in the morning, somewhere else: rows.
static func morning_rows(state: GameState) -> Array[Dictionary]:
	var who := _as_relation(state.love.tonight["person"] as LifeCharacter)
	var name_odds := EventEngine.choice_hint(state, {"check": NAME_CHECK})
	var sneak := EventEngine.choice_hint(state, {"check": SNEAK_CHECK})
	var breakfast := roundi(_odds(state, BREAKFAST_DC) * 100.0)
	return [
		{"id": "breakfast", "label": TextFormat.line("Stay for breakfast"), "icon": "coffee",
			"hint": TextFormat.line("%d%% it becomes a first date") % breakfast,
			"mood": "good" if breakfast >= 50 else "risky"},
		{"id": "number", "label": TextFormat.line("Leave my number"), "icon": "phone",
			"hint": TextFormat.line("1 in 3 writes back"), "mood": "plain"},
		{"id": "name", "label": TextFormat.line("“Remind me of your name?”"), "icon": "search",
			"hint": name_odds["text"], "mood": name_odds["mood"]},
		{"id": "sneak", "label": TextFormat.line("Sneak out"), "icon": "shoe",
			"hint": sneak["text"], "mood": sneak["mood"]},
		{"id": "thank", "label": StoryText.format(state, "Thank {them} and go", who), "icon": "mugs",
			"hint": TextFormat.line("A nice night. That's allowed."), "mood": "plain"},
	] as Array[Dictionary]


## {"text", "icon", "next"}.
static func leave(state: GameState, how: String) -> Dictionary:
	var tonight := state.love.tonight
	if not tonight.has("morning"):
		return {}
	var data := state.love_data.data
	var person := tonight["person"] as LifeCharacter
	var key := "thanks"
	var icon := "mugs"
	var together := false
	match how:
		"breakfast":
			together = state.rng.chance(_odds(state, BREAKFAST_DC))
			key = "breakfast_yes" if together else "breakfast_no"
			icon = "coffee"
		"number":
			together = state.rng.chance(NUMBER_BACK)
			key = "number_yes" if together else "number_no"
			icon = "phone"
		"name":
			together = state.rng.chance(EventEngine.success_chance(state, {"check": NAME_CHECK}))
			key = "name_yes" if together else "name_no"
			icon = "search"
		"sneak":
			key = "sneak_yes" if state.rng.chance(EventEngine.success_chance(state, {"check": SNEAK_CHECK})) \
					else "sneak_no"
			icon = "shoe"
	var from := String(place(state, tonight["place"]).get("met", "From last night"))
	var who := state.find_relation(person.id)
	if who == null:
		who = _as_relation(person)
	who.from_where = from
	state.love.tonight = {}
	if together:
		who.met_age = state.player.age
		who.closeness = state.rng.randi_range(40, 55)
		if state.find_relation(person.id) == null:
			state.add_relation(who)
		Love.pair(state, who)
	else:
		may_return(state, person, from)
	var text := StoryText.format(state, data[key], who)
	if not together:
		text += " " + afterwards(state)
	state.log_entry(text)
	return {"text": text, "icon": icon, "next": ""}


## How I feel about it on the way home, and whether the town knows.
static func afterwards(state: GameState) -> String:
	var data := state.love_data.data
	if _small_town(state) and state.rng.chance(TOWN_TALKS):
		return TextFormat.line(String(data["talk_of_town"]))
	return TextFormat.line(String(data["grin" if state.player.get_stat("happiness") >= GRIN else "regret"]))


static func _small_town(state: GameState) -> bool:
	if state.countries == null or state.city.is_empty():
		return false
	return int(state.countries.city(state.country, state.city).get("weight", 9)) <= SMALL_TOWN


## Half of them I never see again. The others turn up, once.
static func may_return(state: GameState, person: LifeCharacter, from: String) -> void:
	if state.love.expecting == person.id or not state.rng.chance(COMES_BACK):
		return
	var event: String = state.rng.pick(COMEBACKS)
	state.love.remember({"person": person.to_dict(), "met": from, "event": event,
			"then": state.player.age, "due": state.player.age + state.rng.randi_range(1, 6)})


## A card about somebody who is back this year, if anybody is due.
static func on_year(state: GameState) -> void:
	tidy(state)
	if not Love.after_dark(state):
		return
	for entry in state.love.past:
		if int(entry["due"]) > state.player.age or state.love.cards >= EventEngine.MOST_AFTER_DARK:
			continue
		state.love.past.erase(entry)
		var person := LifeCharacter.from_dict(entry["person"])
		person.age += state.player.age - int(entry["then"])
		state.love.cards += 1
		state.pending_events.append({"id": entry["event"],
				"target": stranger(state, person, entry["met"]).person.id})
		return
	for r in state.living(["casual"]):
		if state.player.age - r.together_age >= ANSWER_YEARS and state.rng.chance(ANSWER_CHANCE):
			state.love.cards += 1
			state.pending_events.append({"id": ANSWER, "target": r.person.id})
			return


# It's casual -----------------------------------------------------------------------------------------

## {"line", "rows"} for somebody casual's page.
static func casual(state: GameState, r: Relationship) -> Dictionary:
	Love.ignite(state, r)
	var data: Dictionary = state.love_data.data["casual"]
	var lines: Array = data["lines"]
	var first := r.nights < NIGHTS_THAT_COUNT
	var rows: Array[Dictionary] = []
	if Love.after_dark(state) and Love.both_adults(state, r.person):
		rows.append({"id": "see", "label": StoryText.format(state, "See {them} tonight", r),
				"icon": "moon", "hint": TextFormat.line("Lives far away") if r.away
				else TextFormat.line("Spark +10") if first
				else TextFormat.line("Just nice this time"), "mood": "plain", "off": r.away})
	rows.append({"id": "stay", "label": TextFormat.line("Stay for breakfast"), "icon": "coffee",
			"hint": TextFormat.line("Closeness +8") if r.dates == 0 else TextFormat.line("Did that this year"),
			"mood": "plain", "off": r.dates > 0})
	rows.append({"id": "rules", "label": TextFormat.line("Agree on the rules"), "icon": "chat",
			"hint": TextFormat.line("Only us, or not?") if r.rules.is_empty()
			else TextFormat.line("Only us") if r.rules == "only" else TextFormat.line("Not only us"),
			"mood": "plain"})
	rows.append({"id": "official", "label": TextFormat.line("Make it official"), "icon": "heart",
			"odds": roundi(official_odds(state, r) * 100.0), "hint": "", "mood": "plain",
			"off": asked_this_year(state, r)})
	rows.append({"id": "friends", "label": TextFormat.line("Just be friends"), "icon": "people",
			"hint": StoryText.format(state, "{They} keeps the pan", r), "mood": "plain"})
	rows.append({"id": "end", "label": TextFormat.line("End it kindly"), "icon": "broken",
			"hint": TextFormat.line("Hardly any tears"), "mood": "bad"})
	return {"line": StoryText.format(state, lines[(state.player.age + r.person.id) % lines.size()], r),
			"rows": rows}


static func asked_this_year(state: GameState, r: Relationship) -> bool:
	return state.love.years_since("official:%d" % r.person.id, state.player.age) == 0


static func official_odds(state: GameState, r: Relationship) -> float:
	return clampf((Attributes.check_chance(r.closeness, OFFICIAL_DC)
			+ Attributes.check_chance(Dating.appeal(state), OFFICIAL_DC)) / 2.0, 0.05, 0.95)


## "see", "stay", "only", "open", "official", "friends" or "end". {"text", "icon", "door"}.
static func with_casual(state: GameState, r: Relationship, what: String) -> Dictionary:
	if r == null or r.kind != "casual":
		return {}
	Love.ignite(state, r)
	var data: Dictionary = state.love_data.data["casual"]
	var before := r.closeness
	var key := what
	var icon := "heart"
	var door := false
	match what:
		"see":
			if r.away or not Love.after_dark(state) or not Love.both_adults(state, r.person):
				return {}
			_count_night(state, r, Vector2i(10, 1), MOST_GLAD)
			_break_promise(state, r)
			icon = "moon"
			door = true
		"stay":
			if r.dates > 0:
				return {}
			r.dates += 1
			r.add_closeness(8)
			icon = "coffee"
		"only", "open":
			r.add_closeness(3 if what == "only" and r.rules.is_empty() else 0)
			r.rules = what
			icon = "chat"
		"official":
			if asked_this_year(state, r):
				return {}
			state.love.last["official:%d" % r.person.id] = state.player.age
			if state.rng.chance(official_odds(state, r)):
				key = "official_yes"
				Love.pair(state, r)
				r.add_closeness(8)
				state.player.add_stat("happiness", 5)
			else:
				key = "official_no"
				r.add_spark(-10)
				state.player.add_stat("happiness", -2)
		"friends":
			r.kind = "friend"
			icon = "people"
		"end":
			r.kind = "ex"
			r.add_closeness(-10)
			icon = "broken"
		_:
			return {}
	var text := StoryText.format(state, data[key], r)
	if door:
		text = _behind_the_door(state) + " " + text if state.rng.chance(0.5) else _behind_the_door(state)
	state.log_with({"person": r.person.id}, text)
	state.remember_interaction(r, "love:" + what, "What are we?", r.closeness - before, text)
	return {"text": text, "icon": icon, "door": door}


# Seeing one person after I promised another that there'd be nobody else.
static func _break_promise(state: GameState, r: Relationship) -> void:
	var with := Love.promised(state)
	if with != null and with != r:
		Love.hide_it(state, r.person.first_name)


# Speed dating --------------------------------------------------------------------------------------

# Three strangers with a question of the dating chat each.
static func _start_speed(state: GameState, people: People) -> void:
	var tables: Array[Dictionary] = []
	var used: Array[int] = []
	for i in SPEED_ROUNDS:
		var person := somebody(state, people)
		var date := state.dating_data.build(state, person)
		var rounds: Array = date["rounds"]
		var at := 0
		while at < rounds.size() - 1 and hash(rounds[at]["prompt"]) in used:
			at += 1
		used.append(hash(rounds[at]["prompt"]))
		tables.append({"person": person, "personality": date["personality"], "tell": date["tell"],
				"prompt": rounds[at]["prompt"], "lines": rounds[at]["lines"], "feeling": ""})
	state.love.tonight = {"place": "speed", "tables": tables, "at": 0}


## The table I'm at, {} after the last.
static func table(state: GameState) -> Dictionary:
	var tables: Array = state.love.tonight.get("tables", [])
	var at := int(state.love.tonight.get("at", 0))
	return tables[at] if at < tables.size() else {}


## My answer at this table; the bell rings. Returns how it landed.
static func answer(state: GameState, line: int) -> String:
	var now := table(state)
	if now.is_empty():
		return ""
	var lines: Array = now["lines"]
	now["feeling"] = Dating.feeling(now["personality"], String(lines[line]["style"]))
	state.love.tonight["at"] = int(state.love.tonight["at"]) + 1
	return state.dating_data.reaction(now["feeling"], line)


## Everybody I met tonight, and whether they'd like to see me again: [{"person", "keen"}].
static func ballot(state: GameState) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for t: Dictionary in state.love.tonight.get("tables", []):
		out.append({"person": t["person"], "keen": t["feeling"] in ["loves", "likes"]})
	return out


## I ticked one of them (index), or nobody (-1). {"text", "icon"}.
static func tick(state: GameState, index: int) -> Dictionary:
	var met := ballot(state)
	state.love.tonight = {}
	if index < 0 or index >= met.size():
		var none := TextFormat.line("I ticked nobody and took the pen. It's a good pen.")
		state.log_entry(none)
		return {"text": none, "icon": "pen"}
	var who := _as_relation(met[index]["person"] as LifeCharacter)
	who.met_age = state.player.age
	who.from_where = "From speed dating"
	if met[index]["keen"]:
		who.closeness = state.rng.randi_range(42, 58)
		state.add_relation(who)
		Love.pair(state, who)
		state.player.add_stat("happiness", 4)
		var yes := StoryText.format(state,
				"I ticked {target}, and {target} ticked me. Three minutes were enough. We're going out.", who)
		state.log_with({"person": who.person.id}, yes)
		return {"text": yes, "icon": "heart"}
	var no := StoryText.format(state, "I ticked {target}. {target} ticked the snacks.", who)
	state.log_entry(no)
	return {"text": no, "icon": "clock"}


## Problems in after_dark.json and the night part of love.json, for the content linter.
static func validate(d: Dictionary) -> Array[String]:
	var problems: Array[String] = []
	for wanted: Array in [["doors", 40], ["openers", 24], ["mornings", 20], ["profiles", 60],
			["nights", 14], ["flings", 6]]:
		if (d.get(wanted[0], []) as Array).size() < int(wanted[1]):
			problems.append("needs %d %s" % [wanted[1], wanted[0]])
	var moods: Array = (d.get("moods", []) as Array).map(func(m: Dictionary) -> String: return m["id"])
	for def: Dictionary in d.get("nights", []):
		for mood: Variant in (def.get("suits", []) as Array) + (def.get("never", []) as Array):
			if String(mood) not in moods:
				problems.append("night %s: unknown mood '%s'" % [def.get("id", ""), mood])
		if (def.get("suits", []) as Array).is_empty() or not (def.has("spark") or def.has("closeness")):
			problems.append("night %s: needs 'suits' and a 'spark' or 'closeness'" % def.get("id", ""))
	for mood: String in moods:
		var suits := (d["nights"] as Array).filter(func(n: Dictionary) -> bool:
			return mood in (n["suits"] as Array))
		if suits.size() < 3:
			problems.append("mood %s: only %d nights suit it" % [mood, suits.size()])
	for def: Dictionary in d.get("places", []):
		if def.has("attr") and (def["attr"] not in LifeConst.ATTRIBUTES or not def.has("met")
				or (def.get("seen", []) as Array).is_empty()):
			problems.append("place %s: needs a known 'attr', 'met' and 'seen'" % def["id"])
	for morning: Dictionary in d.get("mornings", []):
		if (morning.get("clues", []) as Array).size() != 3 or morning.get("at", "") not in ["theirs", "hotel"]:
			problems.append("morning '%s': needs three clues and a place" % morning.get("line", ""))
	for p: Dictionary in d.get("profiles", []):
		if (p.get("tags", []) as Array).size() != 3 or p.has("odd") != p.has("truth"):
			problems.append("profile '%s': three tags, and 'odd' with 'truth'" % p.get("line", ""))
	var memories := {}
	for m: Dictionary in d.get("memories", []):
		memories[m["id"]] = true
		if not m.get("door", false) and String(m.get("text", "")).is_empty():
			problems.append("memory %s: missing text" % m["id"])
		if m.has("check") != m.has("fail"):
			problems.append("memory %s: 'check' and 'fail' go together" % m["id"])
	for def: Dictionary in d.get("flings", []):
		var cards: Array = def.get("cards", [])
		if cards.size() != 6 or not cards.all(func(id: Variant) -> bool: return memories.has(id)):
			problems.append("fling %s: needs six known memories" % def["id"])
	for icon: String in _icons(d):
		if not ResourceLoader.exists(Icons.ART_DIR % icon):
			problems.append("no icon '%s'" % icon)
	return problems


static func _icons(d: Dictionary) -> Array[String]:
	var out: Array[String] = []
	for key: String in ["nights", "places", "where", "memories", "goodbyes", "flings"]:
		for def: Dictionary in d.get(key, []):
			out.append(String(def.get("icon", "")))
	for morning: Dictionary in d.get("mornings", []):
		for clue: Array in morning["clues"]:
			out.append(String(clue[0]))
	return out
