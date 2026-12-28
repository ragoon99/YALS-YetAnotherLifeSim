class_name Pastimes
extends RefCounted
## The quieter half of the Activities page (data/pastimes.json): Party, Volunteer, OddJobs,
## QuietTime, TimeCapsule and Fortune. Holds their data and passes every call to the right one.
## What only shows up later comes as a pending event: one from data/events/pastimes.json, or one made
## from my life, whose pending entry has a "pastime": "job:<career>", "diary", "capsule",
## one of PetMoments or one of Projects.CARDS.

const PATH := "res://data/pastimes.json"
## Option ids start with these.
const PREFIXES: Array[String] = ["party", "help", "odd", "quiet", "capsule", "fortune"]
const ACTIVITIES: Array[String] = ["party", "volunteer", "oddjobs", "quiet", "capsule", "fortune"]

var _data: Dictionary = {}


## A missing or malformed file leaves everything empty (DataLoader reports the error).
func load_file(path: String = PATH) -> void:
	set_data(DataLoader.load_dict(path))


func set_data(data: Dictionary) -> void:
	_data = data


func list(key: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	out.assign(_data.get(key, []))
	return out


func texts(key: String) -> Array:
	return _data.get(key, [])


func dict(key: String) -> Dictionary:
	return _data.get(key, {})


func find(key: String, id: String) -> Dictionary:
	for def in list(key):
		if def["id"] == id:
			return def
	return {}


## The rows of these activities that are there for me now: [{"id", "label"}].
func rows(state: GameState, ids: Array[String]) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if _data.is_empty():
		return out
	for id in ids:
		var row := {}
		match id:
			Party.ID:
				row = Party.row(state)
			Volunteer.ID:
				row = Volunteer.row(state)
			OddJobs.ID:
				row = OddJobs.row(state)
			QuietTime.ID:
				row = QuietTime.row(state)
			TimeCapsule.ID:
				row = TimeCapsule.row(state)
			Fortune.ID:
				row = Fortune.row(state)
		if not row.is_empty():
			row["id"] = id
			out.append(row)
	return out


## Options with "open" lead to more: options() of that id.
func options(state: GameState, activity_id: String) -> Array[Dictionary]:
	if activity_id == QuietTime.DIARY:
		return QuietTime.moods(state)
	if activity_id.begins_with(Fortune.ID + ":"):
		return Fortune.cards(state, activity_id.get_slice(":", 1))
	match activity_id:
		Party.ID:
			return Party.options(state)
		Volunteer.ID:
			return Volunteer.options(state)
		OddJobs.ID:
			return OddJobs.options(state)
		QuietTime.ID:
			return QuietTime.options(state)
		TimeCapsule.ID:
			return TimeCapsule.options(state)
		Fortune.ID:
			return Fortune.options(state)
	return []


func prompt(state: GameState, activity_id: String) -> String:
	match activity_id:
		Party.ID:
			return Party.prompt(state)
		Volunteer.ID:
			return TextFormat.line("Nobody pays me. That's the whole idea.")
		OddJobs.ID:
			return OddJobs.prompt(state)
		QuietTime.ID:
			return TextFormat.line("Shh. I'm doing nothing, on purpose.")
		TimeCapsule.ID:
			return TimeCapsule.prompt(state)
		Fortune.ID:
			return TextFormat.line("She knew I was coming. I had booked.")
	return ""


func do_option(state: GameState, people: People, option_id: String) -> String:
	state.leisure.extra = {}
	match option_id.get_slice(":", 0):
		"party":
			return Party.throw_one(state, people, option_id.get_slice(":", 1))
		"help":
			return Volunteer.help(state, people, option_id.get_slice(":", 1))
		"odd":
			return OddJobs.do_job(state, option_id.get_slice(":", 1))
		"quiet":
			return QuietTime.do_option(state, option_id)
		"capsule":
			return TimeCapsule.do_option(state, option_id)
		"fortune":
			return Fortune.ask(state, option_id.get_slice(":", 1))
	push_error("Pastimes: unknown option " + option_id)
	return ""


## Once a year, after everything about the last one is reset: what I buried, what my parent wrote and
## what the fortune teller saw.
func on_year(state: GameState, people: People, events: EventEngine) -> void:
	if _data.is_empty() or not state.player.alive or state.legal.in_prison():
		return
	TimeCapsule.on_year(state)
	QuietTime.on_year(state)
	Fortune.on_year(state, people, events)


# Events made from my life ---------------------------------------------------------------------

static func queue(state: GameState, what: String) -> void:
	state.pending_events.append({"id": "pastime_" + what.get_slice(":", 0), "target": 0,
			"pastime": what})


static func is_valid(state: GameState, what: String) -> bool:
	if what.get_slice(":", 0) in Projects.CARDS:
		return Projects.is_valid(state, what)
	if state.pastime_data == null or state.legal.in_prison():
		return false
	match what.get_slice(":", 0):
		PetMoments.GOODBYE, PetMoments.GROWN_UP:
			return PetMoments.is_valid(state, what)
		"job":
			return OddJobs.can_take(state, what.get_slice(":", 1))
		"diary":
			return not state.dynasty.parent_diary.is_empty()
		"capsule":
			return not TimeCapsule.due(state).is_empty()
	return false


## As LifeSession.current_event() gives it: an event with a scene whose texts are "ready" (translated
## and filled in). "body" has the parts between the title and the choices (see PastimeSheets.parts),
## and a choice with "main" is one big button. Changes nothing.
static func view(state: GameState, what: String) -> Dictionary:
	if what.get_slice(":", 0) in Projects.CARDS:
		return Projects.view(state, what)
	match what.get_slice(":", 0):
		PetMoments.GOODBYE, PetMoments.GROWN_UP:
			return PetMoments.view(state, what)
		"job":
			return OddJobs.view(state, what.get_slice(":", 1))
		"diary":
			return QuietTime.view(state)
	return TimeCapsule.view(state)


## Returns EventEngine.resolve's result, maybe with "body" for the sheet.
static func resolve(state: GameState, what: String, choice_index: int) -> Dictionary:
	var result := {}
	if what.get_slice(":", 0) in Projects.CARDS:
		result = Projects.resolve(state, what, choice_index)
	else:
		result = _resolve(state, what, choice_index)
	state.log_entry(result["text"])
	result.merge({"success": true, "rolled": false})
	return result


static func _resolve(state: GameState, what: String, choice_index: int) -> Dictionary:
	match what.get_slice(":", 0):
		PetMoments.GOODBYE, PetMoments.GROWN_UP:
			return PetMoments.resolve(state, what, choice_index)
		"job":
			return OddJobs.resolve(state, what.get_slice(":", 1), choice_index)
		"diary":
			return QuietTime.resolve(state, choice_index)
	return TimeCapsule.resolve(state, choice_index)


# Shared ---------------------------------------------------------------------------------------

## A line for the sheet under what happened: "Logic up".
static func note(state: GameState, text: String, kind := "positive") -> void:
	var chips: Array = state.leisure.extra.get_or_add("chips", [])
	chips.append({"kind": kind, "text": text})


static func train(state: GameState, attr: String, xp: float) -> void:
	var before := state.player.get_attr(attr)
	Attributes.add_xp(state.player, attr, xp * Bonuses.xp_multiplier(state.bonuses))
	if state.player.get_attr(attr) == before:  # a whole point has a chip of its own
		note(state, TextFormat.line("%s up") % TextFormat.line(attr.capitalize()))


static func trains(attr: String) -> String:
	return TextFormat.line(attr.capitalize())


static func mom_or_dad(gender: String) -> String:
	return TextFormat.line("Mom") if gender == "female" else TextFormat.line("Dad")


## Problems in pastimes.json, for the content linter. event_ids: every event there is.
static func validate(data: Dictionary, event_ids: Dictionary, career_ids: Dictionary) -> Array[String]:
	var problems: Array[String] = []
	var needs := {
		"parties": ["name", "from", "to", "invited", "closeness", "happiness", "texts", "empty"],
		"helping": ["name", "xp", "fact", "later", "texts"],
		"odd_jobs": ["name", "icon", "pay", "xp", "fact", "texts"],
		"moods": ["name", "icon"],
		"fortunes": ["name", "icon", "about", "says", "means"],
	}
	for key: String in needs:
		var ids := {}
		var defs: Array = data.get(key, [])
		if defs.is_empty():
			problems.append("no " + key)
		for def: Dictionary in defs:
			var id := String(def.get("id", ""))
			if id.is_empty() or ids.has(id):
				problems.append("%s: missing or duplicate id '%s'" % [key, id])
			ids[id] = true
			for need: String in needs[key]:
				if not def.has(need) or str(def[need]) in ["", "[]"]:
					problems.append("%s:%s: missing %s" % [key, id, need])
			for attr: String in ["xp", "attr"]:
				if def.has(attr) and String(def[attr]) not in LifeConst.ATTRIBUTES:
					problems.append("%s:%s: unknown attribute '%s'" % [key, id, def[attr]])
			if def.has("attr") and (def.get("fails", []) as Array).is_empty():
				problems.append("%s:%s: odds need fails" % [key, id])
			if def.has("career") and (not career_ids.has(def["career"]) or not def.has("offer")):
				problems.append("%s:%s: unknown career, or no offer" % [key, id])
			var error := Conditions.validate(String(def.get("when", "")))
			if not error.is_empty():
				problems.append("%s:%s: %s" % [key, id, error])
			if key == "fortunes":
				if String(def.get("about", "")) not in Fortune.QUESTIONS:
					problems.append("%s: unknown question '%s'" % [id, def.get("about", "")])
				if Fortune.event_ids(id).filter(func(e: String) -> bool:
					return event_ids.has(e)).is_empty():
					problems.append("%s: no event" % id)
	for key: String in ["no_shows", "keepsakes", "letters", "heir_letters", "drawings"]:
		if (data.get(key, []) as Array).is_empty():
			problems.append("no " + key)
	for letter: Dictionary in data.get("letters", []):
		var error := Conditions.validate(String(letter.get("when", "")))
		if not error.is_empty() or not letter.has_all(["ask", "yes", "no", "when"]):
			problems.append("letter '%s': %s" % [letter.get("ask", ""), error])
	for id: String in Party.moment_ids():
		if not event_ids.has(id):
			problems.append("no event for the party moment '%s'" % id)
	for id: String in [Volunteer.THANKS, Volunteer.DOG]:
		if not event_ids.has(id):
			problems.append("no event '%s'" % id)
	return problems
