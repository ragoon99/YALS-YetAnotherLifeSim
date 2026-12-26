class_name Party
extends RefCounted
## One party a year. I pick the kind; the people closest to me are invited, and each one's closeness
## is the chance they come. As a child I have to ask a parent, who may say no. A house party or a
## hall has one moment to decide, an event of its own. Option ids "party:<kind>".

const ID := "party"
const MIN_AGE := 5
const CHILD_AGE := 12  # up to here it's my birthday, and somebody else pays
const ADULT_AGE := 18
## Nobody who likes me less is invited.
const WELCOME := 25
const NEVER: Array[String] = ["teacher", "rival", "ex", "affair"]
const PLAYMATES: Array[String] = ["friend", "classmate", "sibling"]
const PLAYMATE_YEARS := 4
const LEAST_CHANCE := 0.15
const BEST_CHANCE := 0.95
const NO_HAPPINESS := -2
const NO_CLOSENESS := 2
const EMPTY_HAPPINESS := -4
const XP := 2.0
## How much a parent's yes depends on how close we are, and on work in the family.
const YES_CLOSENESS := 70
const YES_PER_POINT := 0.004
const YES_PER_JOB := 0.04
const YES_NO_JOBS := -0.08
const MEET_CHANCE := 0.2
const MATCH_CHANCE := 0.12
const OFFER_CHANCE := 0.06
const UNINVITED_CHANCE := 0.3
const PARENTS_CHANCE := 0.5
const PARENTS := "party_parents"
const UNINVITED := "party_uninvited"
const MOMENTS: Array[String] = ["party_neighbor", "party_cake", "party_lights", "party_speech"]
## These are about one of the guests.
const GUEST_MOMENTS: Array[String] = ["party_guitar", "party_secret", "party_balcony"]


static func row(state: GameState) -> Dictionary:
	if state.player.age < MIN_AGE:
		return {}
	if state.player.age <= CHILD_AGE:
		return {"label": TextFormat.line("Birthday party")} if host(state) != null else {}
	return {"label": TextFormat.line("Throw a party")}


static func prompt(state: GameState) -> String:
	if state.player.age <= CHILD_AGE:
		return TextFormat.line("I'm %d. This is a very big deal.") % state.player.age \
				if not is_done(state) else TextFormat.line("I'm %d. This was a very big deal.") \
				% state.player.age
	return TextFormat.line("One party a year. My kitchen agrees.") if is_done(state) \
			else TextFormat.line("I'll invite people. Then I'll wait by the door.")


static func is_done(state: GameState) -> bool:
	return ID in state.leisure.used_this_year


## Who I ask for a birthday party: a parent, or a grandparent when there is none.
static func host(state: GameState) -> Relationship:
	for kind: String in ["mother", "father", "grandmother", "grandfather"]:
		var kinds: Array[String] = [kind]
		for r in state.living(kinds):
			if not r.away:
				return r
	return null


static func options(state: GameState) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var age := state.player.age
	if is_done(state):
		return out
	for def in state.pastime_data.list("parties"):
		if age < int(def["from"]) or age > int(def["to"]):
			continue
		var name := TextFormat.line(String(def["name"]))
		var option := {"id": "party:" + String(def["id"]), "name": name, "label": name}
		var invited := guests(state, def)
		if def.has("yes"):
			option["chance"] = roundi(yes_chance(state, def) * 100)
			option["fact"] = TextFormat.line("%d friends invited") % invited.size() \
					if invited.size() > 1 else TextFormat.line("1 friend invited") \
					if invited.size() == 1 else TextFormat.line("Just us")
			option["fact"] += " · " + TextFormat.line("Happiness +%d") % int(def["happiness"])
		else:
			option["cost"] = Countries.scale_money(state, int(def["cost"]))
			option["off"] = invited.is_empty()
			option["fact"] = TextFormat.line("Nobody to invite") if invited.is_empty() \
					else TextFormat.line("%d invited · about %d will come · each +%d") \
					% [invited.size(), expected(invited), int(def["closeness"])]
		out.append(option)
	return out


## Who's invited to this kind of party, closest first.
static func guests(state: GameState, def: Dictionary) -> Array[Relationship]:
	var out := state.living()
	var small := def.has("yes")
	out.assign(out.filter(func(r: Relationship) -> bool:
		if r.away or r.ill or r.closeness < WELCOME or r.kind in NEVER or r.person.age < 3:
			return false
		return not small or (r.kind in PLAYMATES
				and absi(r.person.age - state.player.age) <= PLAYMATE_YEARS)))
	out.sort_custom(func(a: Relationship, b: Relationship) -> bool:
		return a.closeness > b.closeness if a.closeness != b.closeness \
				else a.person.id < b.person.id)
	return out.slice(0, int(def["invited"]))


static func coming_chance(r: Relationship) -> float:
	return clampf(r.closeness / 100.0, LEAST_CHANCE, BEST_CHANCE)


static func expected(invited: Array[Relationship]) -> int:
	var sum := 0.0
	for r in invited:
		sum += coming_chance(r)
	return maxi(roundi(sum), 1)


static func yes_chance(state: GameState, def: Dictionary) -> float:
	var asked := host(state)
	var chance := float(def["yes"]) + (asked.closeness - YES_CLOSENESS) * YES_PER_POINT
	var parents: Array[String] = ["mother", "father"]
	var working := state.living(parents).filter(
			func(r: Relationship) -> bool: return not r.career.is_empty()).size()
	chance += working * YES_PER_JOB if working > 0 else YES_NO_JOBS
	return clampf(chance, 0.1, BEST_CHANCE)


static func throw_one(state: GameState, people: People, kind: String) -> String:
	var def := state.pastime_data.find("parties", kind)
	var p := state.player
	if def.is_empty() or is_done(state):
		return ""
	var cost := Countries.scale_money(state, int(def.get("cost", 0)))
	if not p.can_pay(cost):
		return TextFormat.line("I counted my money, and then the guests. It's one or the other.")
	state.leisure.used_this_year.append(ID)
	var before := {"happiness": p.get_stat("happiness"), "money": p.money}
	if def.has("yes") and not state.rng.chance(yes_chance(state, def)):
		var asked := host(state)
		asked.add_closeness(NO_CLOSENESS)
		p.add_stat("happiness", NO_HAPPINESS)
		Pastimes.note(state, "%s +%d" % [asked.title(), NO_CLOSENESS])
		var no: Array = state.pastime_data.dict("asked")["no"]
		return _by_title(state, String(state.rng.pick(no)), asked)
	p.money -= cost
	var invited := guests(state, def)
	var came: Array[Relationship] = []
	var missed: Array[Relationship] = []
	for r in invited:
		if state.rng.chance(coming_chance(r)):
			r.add_closeness(int(def["closeness"]))
			came.append(r)
		else:
			missed.append(r)
	state.tally["guests"] = maxi(came.size(), int(state.tally.get("guests", 0)))
	if came.is_empty():  # or there was nobody to ask
		p.add_stat("happiness", EMPTY_HAPPINESS)
		return TextFormat.line(String(def["empty"]))
	if def.has("xp"):
		Pastimes.train(state, String(def["xp"]), XP)
	p.add_stat("happiness", int(def["happiness"]))
	var text := TextFormat.line(String(state.rng.pick(def["texts"] as Array)))
	if not missed.is_empty():
		text += " " + StoryText.format(state, String(state.rng.pick(
				state.pastime_data.texts("no_shows"))), missed[0])
	if not came.is_empty():
		Pastimes.note(state, (TextFormat.line("%d guests +%d") if came.size() > 1
				else TextFormat.line("%d guest +%d")) % [came.size(), int(def["closeness"])])
	if not def.has("yes"):
		text += _new_faces(state, people, came)
	state.leisure.extra.merge({"came": came.map(func(r: Relationship) -> int:
		return r.person.id), "of": invited.size()})
	if def.get("moment", false):
		var waiting := state.pending_events.size()
		if p.age >= ADULT_AGE:
			Addiction.maybe_offer(state, OFFER_CHANCE, state.rng.pick(came) as Relationship)
		if state.pending_events.size() == waiting:
			_queue_moment(state, came, text, before)
	return text


# At most one new person: somebody a guest brought, or somebody a guest meets.
static func _new_faces(state: GameState, people: People, came: Array[Relationship]) -> String:
	if came.is_empty():
		return ""
	if state.rng.chance(MEET_CHANCE):
		var friend := Activities.make_friend(state, people)
		Pastimes.note(state, TextFormat.line("%s is a new friend") % friend.person.first_name)
		return " " + TextFormat.line("Somebody brought %s along. I'm keeping %s.") \
				% [friend.person.first_name, friend.person.first_name]
	var single := came.filter(func(r: Relationship) -> bool:
		return (r.person.age >= ADULT_AGE and r.life_seeded and r.partner_name.is_empty()
				and r.kind in NpcLife.SOCIAL_KINDS))
	if single.is_empty() or not state.rng.chance(MATCH_CHANCE):
		return ""
	var lucky := state.rng.pick(single) as Relationship
	lucky.partner_name = people.random_first_name(state.rng,
			"male" if lucky.person.gender == "female" else "female",
			Countries.region(state, state.country))
	Pastimes.note(state, TextFormat.line("%s met someone") % lucky.person.first_name)
	return " " + TextFormat.line("%s spent the whole evening in the hallway with someone called %s.") \
			% [lucky.person.first_name, lucky.partner_name]


## Every event a party can lead to.
static func moment_ids() -> Array[String]:
	return MOMENTS + GUEST_MOMENTS + ([PARENTS, UNINVITED] as Array[String])


# The moment goes before whatever else is waiting: the party isn't over yet.
static func _queue_moment(state: GameState, came: Array[Relationship], text: String,
		before: Dictionary) -> void:
	var p := state.player
	var id := ""
	var target := 0
	var parents: Array[String] = ["mother", "father"]
	var home := state.living(parents)
	var unwelcome := state.living().filter(func(r: Relationship) -> bool:
		return (not r.away and not r.ill and r.person.age >= 12 and r.kind != "teacher"
				and (r.kind in ["rival", "ex"] or r.closeness < WELCOME)))
	if state.player.age < ADULT_AGE and not home.is_empty() and state.rng.chance(PARENTS_CHANCE):
		id = PARENTS
		target = home[0].person.id
	elif not unwelcome.is_empty() and state.rng.chance(UNINVITED_CHANCE):
		id = UNINVITED
		target = (state.rng.pick(unwelcome) as Relationship).person.id
	else:
		var grown := came.filter(func(r: Relationship) -> bool: return r.person.age >= 12)
		var pool := MOMENTS + (GUEST_MOMENTS if not grown.is_empty() else [] as Array[String])
		pool = pool.filter(func(m: String) -> bool: return m != state.leisure.last_moment)
		id = state.rng.pick(pool)
		if id in GUEST_MOMENTS:
			target = (state.rng.pick(grown) as Relationship).person.id
	state.leisure.last_moment = id
	state.leisure.party = {"came": state.leisure.extra["came"], "of": state.leisure.extra["of"],
			"text": text, "chips": state.leisure.extra["chips"], "change": {
				"happiness": p.get_stat("happiness") - int(before["happiness"]),
				"money": p.money - int(before["money"])}}
	state.pending_events.push_front({"id": id, "target": target})


## The moment of a party that isn't over yet comes first.
static func is_waiting(state: GameState) -> bool:
	return not state.leisure.party.is_empty() and not state.pending_events.is_empty() \
			and String(state.pending_events[0].get("id", "")) in moment_ids()


# {who} is "Mom", where {target} is her first name.
static func _by_title(state: GameState, text: String, r: Relationship) -> String:
	return StoryText.format(state, text, r).format({"who": r.title()})
