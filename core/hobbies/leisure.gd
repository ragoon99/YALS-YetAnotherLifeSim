class_name Leisure
extends RefCounted
## The player's pets, hobbies and free time. Saved inside GameState. Rules live in Pets, Hobbies,
## Projects, Outings, PlayTime, Casino and LeisureSystem.

## Pets: {"id": int, "kind": String, "name": String, "age": int, "lifespan": int,
## "bond": int (0–100), "health": int (0–100), "tricks": ids it knows, "ribbons": pet shows won,
## "new": I haven't picked its name yet, "warned": the vet says it's the last year, "good_year": and
## I made it a good one, "parents": it lives with my parents}.
var pets: Array[Dictionary] = []
var next_pet_id: int = 1
## Hobby id -> skill (0–100, fractional while learning).
var hobbies: Dictionary = {}
## Hobby id -> age when last practiced.
var last_practice: Dictionary = {}
## The hobbies that go on by themselves; the others are on a break. And hobby id -> my age when I
## took it up.
var on_the_go: Array[String] = []
var since: Dictionary = {}
## What I'm working on (see Projects): hobby id -> {"id": the project, "left": years, "who": person id,
## 0 for nobody, "name": what I call them, "luck": from my answer halfway, "half": I gave it, "over": the
## card at the end, "" before}.
var works: Dictionary = {}
## Hobby id -> age at the last contest, and "<hobby>:<what>" -> how often I did it: a way of
## Projects.WAYS, "contest", "win", "done" or a project's id.
var last_contest: Dictionary = {}
var did: Dictionary = {}
## "<hobby>:<number>" -> my age when I had that first, Projects.LONG_AGO from before they were noted.
var firsts: Dictionary = {}
## Hobby id -> who turns up in it: {"person": LifeCharacter, "gap": years older than me, "ends": the age
## they reach}.
var regulars: Dictionary = {}
## What I made, and what I got from my parents, oldest first: {"id", "hobby", "icon", "name", "note",
## "age", "price" (default economy), "state": "", "given" or "sold", "of": whose it was before me}.
var made: Array[Dictionary] = []
## Competitions and performances won in this life.
var wins: int = 0
## Pets ever owned, pets that died, and the oldest age a pet reached.
var pets_had: int = 0
var pets_lost: int = 0
var oldest_pet: int = 0
## Happiness from what I did with my pets this year (see Pets.cheer).
var pet_joy: int = 0
## This year's goodbyes, while their cards wait: {"id", "kind", "name", "age", "ill", "from", "to"}.
var goodbyes: Array[Dictionary] = []
## The collars and name tags I kept, the family's too: {"kind", "name", "from", "to"} (years).
var collars: Array[Dictionary] = []
## This year's birthday gifts, {} for none: {"age", "thanked", "joy": what they did for my happiness,
## "list": [{"id", "from": person id, "name", "tier", "item", "cash", "attr", "like", "done"}]}, and
## what I kept: {"item", "from", "name", "age": mine then, "of": whose it was before me, "years"?:
## how long they had it} (see GiftBox).
var gifts: Dictionary = {}
var keepsakes: Array[Dictionary] = []
## Who comes along: activity id ("goout", "explore") -> person id, 0 for nobody (see Outings).
var company: Dictionary = {}
## Steps built of my tree fort, and of my children's: person id (text) -> steps (see PlayTime).
var fort: int = 0
var kid_forts: Dictionary = {}
## The hand of blackjack I'm in: {"bet", "me": cards, "dealer": cards}, {} for none (see Casino).
var hand: Dictionary = {}
## What I did this year ("play:3", "compete", "go:cinema", "bet"…), reset yearly.
var used_this_year: Array[String] = []
## Years I helped at each place, and what helping did for the family's name in this life (see
## Volunteer).
var helped: Dictionary = {}
var good_name: int = 0
## This year's party while its moment waits, {} for none: {"came": person ids, "of": how many were
## invited, "text", "chips", "change": what it did to my happiness and money}, and the last moment,
## so the next one is another (see Party).
var party: Dictionary = {}
var last_moment: String = ""
## My diary, oldest first: [{"age", "mood", "line"}] (see QuietTime).
var diary: Array[Dictionary] = []
## What I buried, {} for nothing (see TimeCapsule).
var capsule: Dictionary = {}
## Fortunes that will come true: [{"id", "due": year, "asked": year}] (see Fortune).
var fortunes: Array[Dictionary] = []
## More about the last thing done, for its sheet: "chips", "came", "of" and "card". Runtime only.
var extra: Dictionary = {}


func get_pet(id: int) -> Dictionary:
	for pet in pets:
		if int(pet["id"]) == id:
			return pet
	return {}


## The pets that live with me, not those who stayed with my parents.
func mine() -> Array[Dictionary]:
	return pets.filter(func(p: Dictionary) -> bool: return not p["parents"])


## The pet with the highest bond (events about "my pet" are about this one); {} without pets.
func favorite() -> Dictionary:
	var best: Dictionary = {}
	for pet in mine():
		if best.is_empty() or int(pet["bond"]) > int(best["bond"]):
			best = pet
	return best


func add_pet(kind: String, pet_name: String, age: int, lifespan: int, bond: int) -> Dictionary:
	var pet := {
		"id": next_pet_id, "kind": kind, "name": pet_name, "age": age, "lifespan": lifespan,
		"bond": bond, "health": 100, "tricks": [], "ribbons": 0, "new": false, "warned": false,
		"good_year": false, "parents": false,
	}
	next_pet_id += 1
	pets.append(pet)
	pets_had += 1
	return pet


func remove_pet(id: int) -> void:
	pets.assign(pets.filter(func(p: Dictionary) -> bool: return int(p["id"]) != id))


func skill(hobby_id: String) -> int:
	return floori(float(hobbies.get(hobby_id, 0.0)))


func add_skill(hobby_id: String, amount: float) -> void:
	hobbies[hobby_id] = clampf(float(hobbies.get(hobby_id, 0.0)) + amount, 0.0, 100.0)


## A hobby I have from now on. goes_on: there's room for it (see Hobbies.has_room, which knows my job).
func take_up(hobby_id: String, start_skill: float, age: int,
		goes_on := on_the_go.size() < Hobbies.AT_A_TIME) -> void:
	hobbies[hobby_id] = start_skill
	last_practice[hobby_id] = age
	since[hobby_id] = age
	if goes_on:
		on_the_go.append(hobby_id)


func times(hobby_id: String, what: String) -> int:
	return int(did.get("%s:%s" % [hobby_id, what], 0))


func count(hobby_id: String, what: String) -> void:
	did["%s:%s" % [hobby_id, what]] = times(hobby_id, what) + 1


func max_skill() -> int:
	var best := 0
	for id: String in hobbies:
		best = maxi(best, skill(id))
	return best


func to_dict() -> Dictionary:
	return {
		"pets": pets.duplicate(true),
		"next_pet_id": next_pet_id,
		"hobbies": hobbies.duplicate(),
		"last_practice": last_practice.duplicate(),
		"on_the_go": on_the_go.duplicate(),
		"since": since.duplicate(),
		"works": works.duplicate(true),
		"last_contest": last_contest.duplicate(),
		"did": did.duplicate(),
		"firsts": firsts.duplicate(),
		"regulars": _regulars_saved(),
		"made": made.duplicate(true),
		"wins": wins,
		"pets_had": pets_had,
		"pets_lost": pets_lost,
		"oldest_pet": oldest_pet,
		"pet_joy": pet_joy,
		"goodbyes": goodbyes.duplicate(true),
		"collars": collars.duplicate(true),
		"gifts": gifts.duplicate(true),
		"keepsakes": keepsakes.duplicate(true),
		"picked_company": company.duplicate(),
		"fort": fort,
		"kid_forts": kid_forts.duplicate(),
		"hand": hand.duplicate(true),
		"used_this_year": used_this_year.duplicate(),
		"helped": helped.duplicate(),
		"good_name": good_name,
		"party": party.duplicate(true),
		"last_moment": last_moment,
		"diary": diary.duplicate(true),
		"capsule": capsule.duplicate(true),
		"fortunes": fortunes.duplicate(true),
	}


static func from_dict(d: Dictionary) -> Leisure:
	var l := Leisure.new()
	var saved_pets: Array = d.get("pets", [])
	for p: Dictionary in saved_pets:
		l.pets.append({
			"id": int(p.get("id", 0)),
			"kind": String(p.get("kind", "")),
			"name": String(p.get("name", "")),
			"age": int(p.get("age", 0)),
			"lifespan": int(p.get("lifespan", 10)),
			"bond": int(p.get("bond", 50)),
			"health": int(p.get("health", 100)),
			"tricks": (p.get("tricks", []) as Array).duplicate(),
			"ribbons": int(p.get("ribbons", 0)),
			"new": bool(p.get("new", false)),
			"warned": bool(p.get("warned", false)),
			"good_year": bool(p.get("good_year", false)),
			"parents": bool(p.get("parents", false)),
		})
	l.next_pet_id = int(d.get("next_pet_id", 1))
	var saved_hobbies: Dictionary = d.get("hobbies", {})
	for id: String in saved_hobbies:
		l.hobbies[id] = float(saved_hobbies[id])
	l.last_practice = DataLoader.int_values(d.get("last_practice", {}))
	l._load_projects(d)
	l.wins = int(d.get("wins", 0))
	l.pets_had = int(d.get("pets_had", 0))
	l.pets_lost = int(d.get("pets_lost", 0))
	l.oldest_pet = int(d.get("oldest_pet", 0))
	l.pet_joy = int(d.get("pet_joy", 0))
	l.goodbyes = _pets_gone(d.get("goodbyes", []))
	l.collars = _pets_gone(d.get("collars", []))
	var box: Dictionary = d.get("gifts", {})
	if not box.is_empty():
		l.gifts = _with_ints(box, ["age", "joy"])
		var list: Array[Dictionary] = []
		for gift: Dictionary in box["list"]:
			list.append(_with_ints(gift, ["id", "from", "tier", "cash"]))
			list[-1]["attr"] = LifeCharacter.saved_name(String(gift.get("attr", "logic")))
		l.gifts["list"] = list
	for kept: Dictionary in d.get("keepsakes", []):
		l.keepsakes.append(_with_ints(kept, ["from", "age", "years"]))
	# Older saves kept whoever came along as "company", also when I hadn't picked them.
	l.company = DataLoader.int_values(d.get("picked_company", {}))
	l.fort = int(d.get("fort", 0))
	l.kid_forts = DataLoader.int_values(d.get("kid_forts", {}))
	var saved_hand: Dictionary = d.get("hand", {})
	if not saved_hand.is_empty():
		l.hand = {"bet": int(saved_hand["bet"]), "me": _ints(saved_hand["me"]),
				"dealer": _ints(saved_hand["dealer"])}
	var saved_used: Array = d.get("used_this_year", [])
	for u: Variant in saved_used:
		l.used_this_year.append(String(u))
	l.helped = DataLoader.int_values(d.get("helped", {}))
	l.good_name = int(d.get("good_name", 0))
	var saved_party: Dictionary = d.get("party", {})
	if not saved_party.is_empty():
		l.party = {"came": _ints(saved_party["came"]), "of": int(saved_party["of"]),
				"text": String(saved_party["text"]), "chips": saved_party["chips"],
				"change": DataLoader.int_values(saved_party["change"])}
	l.last_moment = String(d.get("last_moment", ""))
	l.diary = QuietTime.pages_from(d.get("diary", []))
	l.capsule = TimeCapsule.from_saved(d.get("capsule", {}))
	var saved_fortunes: Array = d.get("fortunes", [])
	for f: Dictionary in saved_fortunes:
		l.fortunes.append({"id": String(f["id"]), "due": int(f["due"]), "asked": int(f["asked"])})
	return l


func _load_projects(d: Dictionary) -> void:
	since = DataLoader.int_values(d.get("since", {}))
	last_contest = DataLoader.int_values(d.get("last_contest", {}))
	did = DataLoader.int_values(d.get("did", {}))
	firsts = DataLoader.int_values(d.get("firsts", {}))
	on_the_go.assign(d.get("on_the_go", []))
	if not d.has("on_the_go"):
		_go_on_as_before()
	var saved_works: Dictionary = d.get("works", {})
	for id: String in saved_works:
		works[id] = _with_ints(saved_works[id], ["left", "who"])
	var saved_regulars: Dictionary = d.get("regulars", {})
	for id: String in saved_regulars:
		var one := _with_ints(saved_regulars[id], ["gap", "ends"])
		one["person"] = LifeCharacter.from_dict(one["person"])
		regulars[id] = one
	for thing: Dictionary in d.get("made", []):
		made.append(_with_ints(thing, ["id", "age", "price"]))


# In older saves I practiced by hand: the last ones I did go on, and what I can do already was a first
# once.
func _go_on_as_before() -> void:
	var ids: Array = hobbies.keys()
	ids.sort_custom(func(a: String, b: String) -> bool:
		var first := int(last_practice.get(a, 0))
		var second := int(last_practice.get(b, 0))
		return first > second if first != second else skill(a) > skill(b))
	on_the_go.assign(ids.slice(0, Hobbies.AT_A_TIME))
	for id: String in ids:
		if skill(id) >= Hobbies.FIRST_SKILL:
			firsts[id + ":0"] = Projects.LONG_AGO


func _regulars_saved() -> Dictionary:
	var out := {}
	for id: String in regulars:
		var one: Dictionary = (regulars[id] as Dictionary).duplicate()
		one["person"] = (one["person"] as LifeCharacter).to_dict()
		out[id] = one
	return out


static func _pets_gone(saved: Array) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for p: Dictionary in saved:
		out.append({"id": int(p.get("id", 0)), "kind": String(p["kind"]), "name": String(p["name"]),
				"age": int(p.get("age", 0)), "ill": bool(p.get("ill", false)),
				"from": int(p["from"]), "to": int(p["to"])})
	return out


static func _ints(list: Array) -> Array:
	return list.map(func(v: Variant) -> int: return int(v))


# JSON turns whole numbers into floats.
static func _with_ints(saved: Dictionary, keys: Array[String]) -> Dictionary:
	var out := saved.duplicate()
	for key in keys:
		if out.has(key):
			out[key] = int(out[key])
	return out
