class_name Pets
extends RefCounted
## Pet kinds (pets.json) and what I do with my pets: get one, spend time together, teach it a trick,
## win a pet show, see the vet or find it a new home. Option ids start with "pets:". Yearly aging is
## in LeisureSystem; asking my parents, moving out and goodbyes are in PetMoments.
##
## Kind: {"id", "name" (lower case), "lifespan": [min, max] years, "adopt"? (shelter fee; absent
## = not at shelters), "buy" (breeder price), "upkeep" (yearly), "happiness" (yearly while the
## bond is good), "xp"? ({attribute: amount} for time together), "sick" (yearly chance), "do" (what
## we do together), "slow" (the same when it's old), "play" (texts), "icon", "habits", "old" (its
## habit then), "tricks": [{"id", "name", "note", "easy" (odds at bond 50), "text"}], "keep"
## (what's left of it: "collar" or "tag"), "trip" and "treat" (names, see PetMoments), "ask"?
## (odds that my parents say yes)}. {name} in a text is the pet's. Prices are in the default economy.
## Top level "names": pet names picked at random, and texts that fit every kind.

const MAX_PETS := 3
const MIN_AGE := 18
const START_BOND := 50
const PLAY_BOND := 15
const BOND_DECAY := 5
const GOOD_BOND := 50
const VET_COST := 250
const SICK_HEALTH := -40
const HEAL_PER_YEAR := 10
const ILL_HEALTH := 50
const OLD_SHARE := 0.8  # of its life
## Happiness from everything I do with my pets in a year, all of them together.
const JOY := 6
const PLAY_JOY := 2
const TRICK_BOND := 5
const TRICK_JOY := 2
const FAIL_BOND := 2
const SHOW_TRICKS := 3
const SHOW_COST := 60
const SHOW_PRIZE := 500
const SHOW_BOND := 10
const SHOW_JOY := 6
const MAX_NAME := 16
## Texts that fit every kind.
const TEXTS: Array[String] = ["lonely", "ill", "trick_fails", "show_wins", "show_fails", "ask_yes",
	"ask_no", "ask_horse_no", "goodbyes", "goodbyes_ill", "trips", "treats", "stays"]

var kinds: Array[Dictionary] = []
var names: Array[String] = []
## The whole file, for the texts every kind shares.
var texts: Dictionary = {}

var _by_id: Dictionary = {}


## A missing or malformed file leaves the lists empty (DataLoader reports the error).
func load_file(path: String) -> void:
	set_data(DataLoader.load_dict(path))


func set_data(data: Dictionary) -> void:
	texts = data
	kinds.clear()
	names.clear()
	_by_id.clear()
	var list: Array = data.get("kinds", [])
	for def: Dictionary in list:
		kinds.append(def)
		_by_id[def["id"]] = def
	var name_list: Array = data.get("names", [])
	for n: Variant in name_list:
		names.append(String(n))


func get_kind(id: String) -> Dictionary:
	return _by_id.get(id, {})


func kind_name(id: String) -> String:
	return TextFormat.line(String(get_kind(id).get("name", id)))


func shelter_kinds() -> Array[Dictionary]:
	return kinds.filter(func(k: Dictionary) -> bool: return k.has("adopt"))


## Adds a pet of this kind at age 0–2 (or the given age) with a random name. Returns it.
func give(state: GameState, kind_id: String, age: int = -1) -> Dictionary:
	var def := get_kind(kind_id)
	var rng := state.rng
	var span: Array = def.get("lifespan", [10, 12])
	var lifespan := rng.randi_range(int(span[0]), int(span[1]))
	if age < 0:
		age = rng.randi_range(0, 2)
	age = mini(age, maxi(lifespan / 2 - 1, 0))  # a hamster has no years to give away
	return state.leisure.add_pet(kind_id, _pick_name(state), age, lifespan, START_BOND)


func can_get_pet(state: GameState) -> bool:
	return state.player.age >= MIN_AGE and not state.legal.in_prison() \
			and state.leisure.mine().size() < MAX_PETS


static func is_old(pet: Dictionary) -> bool:
	var span := int(pet["lifespan"])
	return int(pet["age"]) >= mini(roundi(span * OLD_SHARE), span - 1)


static func is_ill(pet: Dictionary) -> bool:
	return int(pet["health"]) < ILL_HEALTH


## Three names to pick from for a new pet, its own first.
func some_names(state: GameState, pet: Dictionary) -> Array[String]:
	var out: Array[String] = [pet["name"]]
	var start := maxi(names.find(String(pet["name"])), 0)
	var taken := state.leisure.pets.map(func(p: Dictionary) -> String: return p["name"])
	for i in range(1, names.size()):
		var name := names[(start + i * 7) % names.size()]
		if out.size() < 3 and name not in taken and name not in out:
			out.append(name)
	return out


## Without what texts use for their placeholders.
static func clean_name(text: String) -> String:
	for sign: String in ["{", "}", "%", "$", "[", "]"]:
		text = text.replace(sign, "")
	return " ".join(text.strip_edges().split(" ", false)).left(MAX_NAME).strip_edges()


## name: "" keeps the one it came with.
func name_pet(state: GameState, id: int, name: String) -> void:
	var pet := state.leisure.get_pet(id)
	if pet.is_empty():
		return
	name = clean_name(name)
	if not name.is_empty():
		pet["name"] = name
	pet["new"] = false
	state.log_with({"art": art(pet)}, TextFormat.line("My new %s is called %s.")
			% [kind_name(pet["kind"]), pet["name"]])


## Its icon: grey around the nose when it's old.
static func art(pet: Dictionary) -> String:
	return ("old/" if is_old(pet) else "") + String(pet["kind"])


# What I see --------------------------------------------------------------------------------------

## A pet for its row and its page: the pet itself with "kind_name", "art", "mood" (a few words),
## "habit" (a line about it), "old", "ill", "known" (names of its tricks), "left" and "times" (things
## to do this year), and "cards": what I can do, as OptionSheets.card wants it. One with "open" leads
## to another sheet.
func view(state: GameState, id: int) -> Dictionary:
	var pet := state.leisure.get_pet(id)
	if pet.is_empty():
		return {}
	var out := pet.duplicate(true)
	var def := get_kind(pet["kind"])
	var used := state.leisure.used_this_year
	var known: Array[String] = []
	for trick in tricks_of(def):
		if trick["id"] in (pet["tricks"] as Array):
			known.append(TextFormat.line(String(trick["name"])))
	var times := 1
	if not pet["parents"] and ("trick:%d" % id in used or not _can_learn(pet).is_empty()):
		times = 2
	var left := times - int("play:%d" % id in used) - int(times == 2 and "trick:%d" % id in used)
	if state.legal.in_prison():
		left = 0
	out.merge({"kind_name": kind_name(pet["kind"]), "art": art(pet), "mood": mood(state, pet),
			"habit": _habit(state, pet, def), "old": is_old(pet), "ill": is_ill(pet), "known": known,
			"times": times, "left": left, "cards": _cards(state, pet, def)})
	return out


## "Happy", "Wants attention"… behind its age in a list.
func mood(state: GameState, pet: Dictionary) -> String:
	if pet["parents"]:
		return TextFormat.line("Lives with %s") % PetMoments.parents_text(state)
	if is_ill(pet):
		return TextFormat.line("Not well")
	if int(pet["bond"]) < GOOD_BOND:
		return TextFormat.line("Wants attention")
	return TextFormat.line("Old and happy") if is_old(pet) else TextFormat.line("Happy")


func _habit(state: GameState, pet: Dictionary, def: Dictionary) -> String:
	if state.legal.in_prison():
		return TextFormat.line("My family is looking after %s until I'm out.") % pet["name"]
	var lines: Array = def.get("habits", [])
	if is_ill(pet):
		lines = texts.get("ill", [])
	elif int(pet["bond"]) < GOOD_BOND:
		lines = texts.get("lonely", [])
	elif is_old(pet):
		lines = [def.get("old", "")]
	return "" if lines.is_empty() \
			else TextFormat.line(String(lines[(int(pet["id"]) + int(pet["age"])) % lines.size()]))


func _cards(state: GameState, pet: Dictionary, def: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var id := int(pet["id"])
	var name := String(pet["name"])
	var used := state.leisure.used_this_year
	var inside := state.legal.in_prison()
	var done := TextFormat.line("Done this year")
	var old := is_old(pet)
	var played := "play:%d" % id in used
	var what := TextFormat.line(String(def.get("slow" if old else "do", "Play")))
	if pet["parents"]:
		what = TextFormat.line("Visit %s") % name
	out.append({"id": "pets:play:%d" % id, "name": what, "label": "%s: %s" % [name, what],
			"picture": def.get("icon", "heart"), "off": played or inside,
			"hint": done if played else TextFormat.line("Closeness +%d") % PLAY_BOND})
	if pet["parents"]:
		return out
	var tricks := tricks_of(def)
	var next := _can_learn(pet)
	if not tricks.is_empty():
		var taught := "trick:%d" % id in used
		var hint := done
		if not taught:
			hint = TextFormat.line("%s is next") % TextFormat.line(String(next[0]["name"])) \
					if not next.is_empty() else TextFormat.line("Enjoying retirement") if old \
					else TextFormat.line("Knows them all")
		out.append({"id": "pets:trick:%d" % id, "open": "tricks", "name": TextFormat.line("Teach a trick"),
				"label": TextFormat.line("Teach %s a trick") % name, "picture": "star", "hint": hint,
				"off": taught or next.is_empty() or inside})
	if pet["warned"] and not pet["good_year"]:
		out.append({"id": "pets:good:%d" % id, "open": "good", "name": TextFormat.line("One more good year"),
				"label": TextFormat.line("One more good year"), "picture": "happy",
				"hint": TextFormat.line("Just us two"), "off": inside})
	else:
		var seen := "vet:%d" % id in used
		var healthy := int(pet["health"]) >= 100 and not old
		out.append({"id": "pets:vet:%d" % id, "name": TextFormat.line("See the vet"),
				"label": TextFormat.line("Take %s to the vet") % name, "picture": "checkup",
				"hint": done if seen else TextFormat.line("Healthy") if healthy
				else TextFormat.upper_first(_price_text(state, _vet_cost(state))),
				"off": seen or healthy or inside, "short": not _can_pay(state, _vet_cost(state))})
	if tricks.size() >= SHOW_TRICKS:
		var knows := (pet["tricks"] as Array).size()
		var hint := TextFormat.line("One try a year")
		if old:
			hint = TextFormat.line("Enjoying retirement")
		elif knows < SHOW_TRICKS:
			hint = TextFormat.line("Needs %d tricks") % SHOW_TRICKS
		elif "pet_show" in used:
			hint = done
		out.append({"id": "pets:show:%d" % id, "open": "show", "name": TextFormat.line("Pet show"),
				"label": TextFormat.line("Take %s to the pet show") % name, "picture": "ticket",
				"hint": hint, "off": not can_show(state, pet)})
	return out


## What my pets cost me a year: {"total", "pets": [{"id", "name", "line", "art", "cost"}]}.
func costs(state: GameState) -> Dictionary:
	var out: Array[Dictionary] = []
	var total := 0
	for pet in state.leisure.mine():
		var cost := Countries.scale_money(state, int(get_kind(pet["kind"]).get("upkeep", 0)))
		total += cost
		out.append({"id": pet["id"], "name": pet["name"], "art": art(pet), "cost": cost,
				"line": "%s · %d" % [TextFormat.upper_first(kind_name(pet["kind"])), int(pet["age"])]})
	return {"total": total, "pets": out}


# Tricks and shows --------------------------------------------------------------------------------

func tricks_of(def: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	out.assign(def.get("tricks", []))
	return out


# The tricks it could still learn, the easiest first; none when it's old.
func _can_learn(pet: Dictionary) -> Array[Dictionary]:
	if is_old(pet):
		return []
	return tricks_of(get_kind(pet["kind"])).filter(func(t: Dictionary) -> bool:
		return t["id"] not in (pet["tricks"] as Array))


## The tricks to pick from this year, with their "odds" (0–100).
func lessons(state: GameState, id: int) -> Array[Dictionary]:
	var pet := state.leisure.get_pet(id)
	var out: Array[Dictionary] = []
	if pet.is_empty() or pet["parents"] or state.legal.in_prison() \
			or "trick:%d" % id in state.leisure.used_this_year:
		return out
	for trick in _can_learn(pet):
		out.append({"id": "pets:trick:%d:%s" % [id, trick["id"]], "odds": trick_odds(pet, trick),
				"name": TextFormat.line(String(trick["name"])),
				"note": TextFormat.line(String(trick["note"]))})
	return out


## Closeness helps, and so does being young.
static func trick_odds(pet: Dictionary, trick: Dictionary) -> int:
	var years := 20.0 * int(pet["age"]) / maxi(int(pet["lifespan"]), 1)
	return clampi(roundi(float(trick["easy"]) + 0.4 * (int(pet["bond"]) - 50) - years), 5, 95)


func _teach(state: GameState, id: int, trick_id: String) -> String:
	var trick := {}
	for lesson in lessons(state, id):
		if String(lesson["id"]).ends_with(":" + trick_id):
			trick = lesson
	if trick.is_empty():
		return ""
	var pet := state.leisure.get_pet(id)
	state.leisure.used_this_year.append("trick:%d" % id)
	if not state.rng.chance(int(trick["odds"]) / 100.0):
		_grow_closer(state, pet, FAIL_BOND)
		return _say(state, texts.get("trick_fails", []), pet)
	(pet["tricks"] as Array).append(trick_id)
	Pastimes.note(state, TextFormat.line("New trick: %s") % trick["name"])
	_grow_closer(state, pet, TRICK_BOND)
	cheer(state, TRICK_JOY)
	for def in tricks_of(get_kind(pet["kind"])):
		if def["id"] == trick_id:
			return _say(state, [def["text"]], pet)
	return ""


## One show a year, whoever goes.
static func can_show(state: GameState, pet: Dictionary) -> bool:
	return (pet["tricks"] as Array).size() >= SHOW_TRICKS and not is_old(pet) \
			and not pet["parents"] and not state.legal.in_prison() \
			and "pet_show" not in state.leisure.used_this_year


static func show_odds(pet: Dictionary) -> int:
	return clampi(roundi((pet["tricks"] as Array).size() * 8 + int(pet["bond"]) * 0.24), 5, 95)


## {"odds", "tricks", "cost", "prize"} in local money. My parents pay for a child.
static func show_facts(state: GameState, pet: Dictionary) -> Dictionary:
	return {"odds": show_odds(pet), "tricks": (pet["tricks"] as Array).size(),
			"cost": Countries.scale_money(state, _show_cost(state)),
			"prize": Countries.scale_money(state, SHOW_PRIZE)}


static func _show_cost(state: GameState) -> int:
	return 0 if state.player.age < Attributes.ADULT_AGE else SHOW_COST


func _show(state: GameState, id: int) -> String:
	var pet := state.leisure.get_pet(id)
	if pet.is_empty() or not can_show(state, pet):
		return ""
	if not _pay(state, _show_cost(state)):
		return TextFormat.line("They wanted money at the door. We watched through the fence.")
	state.leisure.used_this_year.append("pet_show")
	if not state.rng.chance(show_odds(pet) / 100.0):
		_grow_closer(state, pet, TRICK_BOND)
		cheer(state, 1)
		return _say(state, texts.get("show_fails", []), pet)
	state.player.money += Countries.scale_money(state, SHOW_PRIZE)
	pet["ribbons"] = int(pet["ribbons"]) + 1
	Pastimes.note(state, TextFormat.line("A ribbon"))
	_grow_closer(state, pet, SHOW_BOND)
	cheer(state, SHOW_JOY)
	return _say(state, texts.get("show_wins", []), pet)


## Happiness from my pets, up to JOY a year.
static func cheer(state: GameState, amount: int) -> void:
	amount = mini(amount, JOY - state.leisure.pet_joy)
	if amount > 0:
		state.leisure.pet_joy += amount
		state.player.add_stat("happiness", amount)


static func _grow_closer(state: GameState, pet: Dictionary, amount: int) -> void:
	var before := int(pet["bond"])
	pet["bond"] = mini(100, before + amount)
	if int(pet["bond"]) > before:
		Pastimes.note(state, TextFormat.line("Closeness +%d") % (int(pet["bond"]) - before))


static func _say(state: GameState, lines: Array, pet: Dictionary) -> String:
	return TextFormat.line(String(state.rng.pick(lines))).format({"name": pet["name"]}) \
			if not lines.is_empty() else ""


# What I can do -----------------------------------------------------------------------------------

## Everything I can do right now: [{"id", "label"}]. The sheets show most of it their own way.
func options(state: GameState) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for pet in state.leisure.pets:
		var id := int(pet["id"])
		for card in _cards(state, pet, get_kind(pet["kind"])):
			if not card["off"] and String(card.get("open", "")) in ["", "show"]:
				if card["id"] == "pets:vet:%d" % id:
					card["cost"] = Countries.scale_money(state, _vet_cost(state))
				out.append(card)
		for lesson in lessons(state, id):
			lesson["label"] = "%s: %s" % [pet["name"], lesson["name"]]
			out.append(lesson)
		if not state.legal.in_prison():
			for option in PetMoments.good_year_options(state, pet):
				out.append(option)
			if can_rehome(state, pet):
				out.append({"id": "pets:rehome:%d" % id,
						"label": TextFormat.line("Find %s a new home") % pet["name"]})
	out.append_array(new_options(state))
	out.append_array(PetMoments.ask_options(state))
	return out


## Where I can get a pet myself: the shelter and the breeder.
func new_options(state: GameState) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if not can_get_pet(state):
		return out
	if not shelter_kinds().is_empty():
		out.append({"id": "pets:adopt", "label": "%s (%s)" % [
			TextFormat.line("Adopt from the shelter"), _price_text(state, _shelter_fee())],
			"name": TextFormat.line("Adopt from the shelter"),
			"fact": TextFormat.line("Whoever is waiting there"),
			"cost": Countries.scale_money(state, _shelter_fee())})
	for def in kinds:
		out.append({"id": "pets:buy:" + String(def["id"]), "label": "%s (%s)" % [
			TextFormat.line("Buy a %s") % kind_name(def["id"]),
			_price_text(state, int(def.get("buy", 0)))],
			"name": TextFormat.upper_first(kind_name(def["id"])),
			"group": TextFormat.line("From a breeder"),
			"cost": Countries.scale_money(state, int(def.get("buy", 0)))})
	return out


## My parents decide about a child's pet, and one that lives with them stays there.
static func can_rehome(state: GameState, pet: Dictionary) -> bool:
	return not pet["parents"] and state.player.age >= MIN_AGE and not state.legal.in_prison()


func prompt(state: GameState) -> String:
	var pets := state.leisure.mine()
	if pets.is_empty():
		return TextFormat.line("No pets. The house is clean and very quiet.")
	return TextFormat.line("%s is looking at me like it's dinner time.") % pets[0]["name"]


func do_option(state: GameState, option_id: String) -> String:
	var parts := option_id.trim_prefix("pets:").split(":")
	state.leisure.extra = {}
	match parts[0]:
		"adopt":
			return _adopt(state)
		"buy":
			return _buy(state, parts[1])
		"play":
			return _play(state, int(parts[1]))
		"vet":
			return _vet(state, int(parts[1]))
		"trick":
			return _teach(state, int(parts[1]), parts[2])
		"show":
			return _show(state, int(parts[1]))
		"rehome":
			return _rehome(state, int(parts[1]))
		"ask":
			return PetMoments.ask(state, parts[1])
		"good":
			return PetMoments.good_year(state, int(parts[1]), parts[2])
	push_error("Pets: unknown option " + option_id)
	return ""


## Problems in pets.json data, for the content linter.
static func validate(data: Dictionary) -> Array[String]:
	var problems: Array[String] = []
	var ids := {}
	var list: Array = data.get("kinds", [])
	if list.is_empty():
		problems.append("no pet kinds")
	for def: Dictionary in list:
		var id := String(def.get("id", ""))
		if id.is_empty() or ids.has(id):
			problems.append("missing or duplicate pet kind '%s'" % id)
		ids[id] = true
		for key: String in ["name", "do", "slow", "icon", "old", "trip", "treat"]:
			if String(def.get(key, "")).is_empty():
				problems.append("%s: missing %s" % [id, key])
		for key: String in ["play", "habits"]:
			if typeof(def.get(key)) != TYPE_ARRAY or (def[key] as Array).is_empty():
				problems.append("%s: missing %s" % [id, key])
		if String(def.get("keep", "")) not in PetMoments.KEEPSAKES:
			problems.append("%s: keep must be one of %s" % [id, PetMoments.KEEPSAKES])
		var trick_ids := {}
		for trick: Dictionary in def.get("tricks", []):
			if not trick.has_all(["id", "name", "note", "easy", "text"]) \
					or trick_ids.has(trick.get("id")):
				problems.append("%s: bad or duplicate trick '%s'" % [id, trick.get("id", "")])
			trick_ids[trick.get("id")] = true
		var span: Variant = def.get("lifespan")
		if typeof(span) != TYPE_ARRAY or (span as Array).size() != 2 \
				or int(span[0]) < 1 or int(span[0]) > int(span[1]):
			problems.append("%s: lifespan must be [min, max] with 1 <= min <= max" % id)
		for key: String in ["buy", "upkeep"]:
			if int(def.get(key, -1)) < 0:
				problems.append("%s: %s must be >= 0" % [id, key])
		var sick := float(def.get("sick", -1.0))
		if sick < 0.0 or sick > 1.0:
			problems.append("%s: sick must be 0–1" % id)
		var xp: Dictionary = def.get("xp", {})
		for attr: String in xp:
			if attr not in LifeConst.ATTRIBUTES:
				problems.append("%s: unknown attribute '%s'" % [id, attr])
	for key: String in TEXTS:
		if (data.get(key, []) as Array).is_empty():
			problems.append("no " + key)
	var name_list: Array = data.get("names", [])
	if name_list.size() < 10:
		problems.append("need at least 10 pet names")
	return problems


func _pick_name(state: GameState) -> String:
	if names.is_empty():
		return TextFormat.line("Pet")
	var taken := state.leisure.pets.map(func(p: Dictionary) -> String: return p["name"])
	var free := names.filter(func(n: String) -> bool: return n not in taken)
	return String(state.rng.pick(free if not free.is_empty() else names))


func _shelter_fee() -> int:
	var fees := shelter_kinds().map(func(k: Dictionary) -> int: return int(k["adopt"]))
	return int(fees.max()) if not fees.is_empty() else 0


func _price_text(state: GameState, base: int) -> String:
	var amount := Countries.scale_money(state, base)
	return TextFormat.line("free") if amount <= 0 else TextFormat.money(amount)


static func _can_pay(state: GameState, base: int) -> bool:
	return state.player.can_pay(Countries.scale_money(state, base))


static func _pay(state: GameState, base: int) -> bool:
	if not _can_pay(state, base):
		return false
	state.player.money -= Countries.scale_money(state, base)
	return true


func _adopt(state: GameState) -> String:
	if not can_get_pet(state):
		return ""
	if not _pay(state, _shelter_fee()):
		return TextFormat.line("Even the shelter has fees, and I can't cover them.")
	var def: Dictionary = state.rng.pick(shelter_kinds())
	var pet := give(state, def["id"], state.rng.randi_range(1, 5))
	pet["new"] = true
	state.player.add_stat("happiness", 8)
	return TextFormat.line("I went to the shelter for a pet and came home with a %s. "
			+ "I think I was the one who got picked.") % kind_name(pet["kind"])


func _buy(state: GameState, kind_id: String) -> String:
	if not can_get_pet(state):
		return ""
	var def := get_kind(kind_id)
	if def.is_empty() or not _pay(state, int(def.get("buy", 0))):
		return TextFormat.line("The breeder looked at my bank balance and hid the puppies.")
	give(state, kind_id, 0)["new"] = true
	state.player.add_stat("happiness", 8)
	return TextFormat.line("I have a new %s! I already have 200 photos.") % kind_name(kind_id)


func _play(state: GameState, id: int) -> String:
	var leisure := state.leisure
	var pet := leisure.get_pet(id)
	if pet.is_empty() or "play:%d" % id in leisure.used_this_year or state.legal.in_prison():
		return ""
	leisure.used_this_year.append("play:%d" % id)
	_grow_closer(state, pet, PLAY_BOND)
	cheer(state, PLAY_JOY)
	var def := get_kind(pet["kind"])
	var xp: Dictionary = def.get("xp", {})
	for attr: String in xp:
		Attributes.add_xp(state.player, attr,
				float(xp[attr]) * Bonuses.xp_multiplier(state.bonuses))
	return _say(state, def.get("play", []), pet)


## My parents pay for my pets while I'm a child, as they do for my doctor.
static func _vet_cost(state: GameState) -> int:
	return 0 if state.player.age < Attributes.ADULT_AGE else VET_COST


func _vet(state: GameState, id: int) -> String:
	var leisure := state.leisure
	var pet := leisure.get_pet(id)
	if pet.is_empty() or "vet:%d" % id in leisure.used_this_year:
		return ""
	if not _pay(state, _vet_cost(state)):
		return TextFormat.line("I can't afford the vet. %s gave me a look of pure betrayal.") \
				% pet["name"]
	leisure.used_this_year.append("vet:%d" % id)
	pet["health"] = 100
	if int(pet["age"]) >= int(pet["lifespan"]) - 1:
		pet["warned"] = true
		return TextFormat.line(
				"The vet patched %s up, then said to cherish the time we have left.") \
				% pet["name"]
	if is_old(pet):
		return TextFormat.line("%s is old, but in good shape, says the vet. Then the vet looked at me.") \
				% pet["name"]
	return TextFormat.line("The vet fixed %s up and gave us both a treat.") % pet["name"]


func _rehome(state: GameState, id: int) -> String:
	var pet := state.leisure.get_pet(id)
	if pet.is_empty() or not can_rehome(state, pet):
		return ""
	state.leisure.remove_pet(id)
	state.player.add_stat("happiness", -(3 + int(pet["bond"]) / 10))
	return TextFormat.line("I found %s a new home with a nice family. I miss the little weirdo.") \
			% pet["name"]
