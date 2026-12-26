class_name QuietTime
extends RefCounted
## Small, free and calm, each once a year: meditate, a page in my diary, a weekend without my phone.
## The diary asks one thing and adds the biggest thing of the year by itself. My child may find it
## one day (see pass_on). Option ids "quiet:<what>", and "quiet:diary:<mood>" for a page.

const ID := "quiet"
const DIARY := "quiet:diary"
const MIN_AGE := 8
const XP := 1.5
const CALM := 3
const SAD_CALM := 7
const SAD := 40
const PAGE_HAPPINESS := 3
const PHONE_HAPPINESS := 4
const LOST_FOLLOWERS := 0.03
const FIND_AGE := 10
const FIND_CHANCE := 0.3
const READ_HAPPINESS := 4
const READ_CLOSENESS := 6
const PARENTS: Array[String] = ["mother", "father"]
const CLOSE: Array[String] = ["mother", "father", "grandmother", "grandfather", "sibling", "child",
	"grandchild", "spouse", "partner", "friend"]


static func row(state: GameState) -> Dictionary:
	return {"label": TextFormat.line("Quiet time")} if state.player.age >= MIN_AGE else {}


static func options(state: GameState) -> Array[Dictionary]:
	var out: Array[Dictionary] = [
		_option(state, "quiet:meditate", TextFormat.line("Meditate"),
				TextFormat.line("Willpower · Happiness +%d, more when I'm sad") % CALM),
		_option(state, DIARY, TextFormat.line("Write in my diary"),
				TextFormat.line("One page a year. Someone may read it one day.")),
	]
	out[1]["open"] = DIARY
	if not state.fame.platforms.is_empty():
		out.append(_option(state, "quiet:phone", TextFormat.line("A weekend without my phone"),
				TextFormat.line("Happiness +%d · I lose a few followers") % PHONE_HAPPINESS))
	return out


static func _option(state: GameState, id: String, name: String, fact: String) -> Dictionary:
	var done := id in state.leisure.used_this_year
	return {"id": id, "name": name, "label": name, "off": done,
			"fact": TextFormat.line("Done this year") if done else fact}


## What the diary can hear: the options behind DIARY.
static func moods(state: GameState) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if DIARY in state.leisure.used_this_year:
		return out
	for def in state.pastime_data.list("moods"):
		var name := TextFormat.line(String(def["name"]))
		out.append({"id": "%s:%s" % [DIARY, def["id"]], "name": name, "label": name,
				"picture": def["icon"], "wide": true})
	return out


static func do_option(state: GameState, option_id: String) -> String:
	var what := option_id.get_slice(":", 1)
	var used := "quiet:" + what
	if used in state.leisure.used_this_year:
		return ""
	match what:
		"meditate":
			state.leisure.used_this_year.append(used)
			Pastimes.train(state, "willpower", XP)
			state.player.add_stat("happiness",
					SAD_CALM if state.player.get_stat("happiness") < SAD else CALM)
			return _quiet_text(state, "meditate")
		"phone":
			if state.fame.platforms.is_empty():
				return ""
			state.leisure.used_this_year.append(used)
			state.player.add_stat("happiness", PHONE_HAPPINESS)
			var lost := ceili(state.fame.followers * LOST_FOLLOWERS)
			if lost > 0:
				state.fame.add_followers(-lost)
				Pastimes.note(state, TextFormat.line("Followers −%s") % TextFormat.count(lost),
						"negative")
			return _quiet_text(state, "phone")
		"diary":
			return _write(state, option_id.get_slice(":", 2))
	push_error("QuietTime: unknown option " + option_id)
	return ""


static func _quiet_text(state: GameState, key: String) -> String:
	return TextFormat.line(String(state.rng.pick(state.pastime_data.dict("quiet")[key] as Array)))


# The diary ------------------------------------------------------------------------------------

static func _write(state: GameState, mood: String) -> String:
	if state.pastime_data.find("moods", mood).is_empty():
		return ""
	state.leisure.used_this_year.append(DIARY)
	state.leisure.diary.append({"age": state.player.age, "mood": mood,
			"line": biggest(state)})
	state.player.add_stat("happiness", PAGE_HAPPINESS)
	return TextFormat.line("I wrote in my diary. It didn't interrupt me once.")


## What a page says: my answer, then the biggest thing of that year.
static func page_text(data: Pastimes, page: Dictionary) -> String:
	var line := String(page["line"])
	if line.is_empty():
		line = TextFormat.line("Nothing happened. I checked twice.")
	return "%s %s" % [TextFormat.line(String(data.find("moods", page["mood"]).get("name", ""))), line]


## The line of my life log about the biggest thing this year, "" for a quiet one: a child, a death,
## love, a milestone, a job, or else an event that needed an answer.
static func biggest(state: GameState) -> String:
	var age := state.player.age
	var names: Array[String] = []
	for r in state.relations:
		if r.kind in ["child", "grandchild"] and r.met_age == age:
			names.append(r.person.first_name)
	for r in state.relations:
		if r.died_at == age and r.kind in CLOSE:
			names.append(r.person.first_name)
	for r in state.relations:
		if r.is_romantic() and r.met_age == age:
			names.append(r.person.first_name)
	var lines: Array[String] = []
	var award := ""
	for entry in state.life_log:
		if int(entry["age"]) != age:
			continue
		match String(entry.get("kind", "")):
			"":
				lines.append(String(entry["text"]))
			"milestone":
				award = String(entry["text"])
	for name in names:
		for line in lines:
			if line.contains(name):
				return Headlines.first_sentence(line)
	if not award.is_empty():
		return TextFormat.line("I won something: %s.") % award.trim_prefix(
				TextFormat.line("Milestone: %s (+%d %s)").get_slice("%s", 0)).get_slice(" (", 0)
	if state.job != null and state.job.level == 1 and state.job.years_in_level == 0:
		return TextFormat.line("I started as %s.") % state.careers.title(state.job)
	for i in range(state.past_events.size() - 1, -1, -1):
		var event := state.past_events[i]
		if int(event["age"]) == age and not String(event["outcome"]).is_empty():
			return Headlines.first_sentence(event["outcome"])
	return ""


# Found by my child ----------------------------------------------------------------------------

## The finished life's diary goes to the heir; the one before that is lost.
static func pass_on(old: GameState, state: GameState) -> void:
	state.dynasty.parent_diary = {}
	if not old.leisure.diary.is_empty():
		state.dynasty.parent_diary = {"name": old.player.first_name, "gender": old.player.gender,
				"pages": old.leisure.diary.duplicate(true)}


static func pages_from(saved: Array) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for page: Dictionary in saved:
		out.append({"age": int(page["age"]), "mood": String(page["mood"]),
				"line": String(page["line"])})
	return out


static func on_year(state: GameState) -> void:
	if state.dynasty.parent_diary.is_empty() or state.player.age < FIND_AGE \
			or state.pending_events.any(
				func(p: Dictionary) -> bool: return p.get("pastime", "") == "diary") \
			or not state.rng.chance(FIND_CHANCE):
		return
	Pastimes.queue(state, "diary")


static func view(state: GameState) -> Dictionary:
	var diary := state.dynasty.parent_diary
	var who := Pastimes.mom_or_dad(diary["gender"])
	var pages: Array = diary["pages"]
	var other := _other_parent(state)
	var read := TextFormat.line("Happiness +%d") % READ_HAPPINESS
	if other != null:
		read += " · %s +%d" % [other.title(), READ_CLOSENESS]
	return {
		"id": "pastime_diary", "scene": "nook", "ready": true,
		"open": TextFormat.line("Open it"),
		"title": TextFormat.line("%s's diary was in the attic") % who,
		"text": TextFormat.line("One page. It must have been quite a year.") if pages.size() == 1
				else TextFormat.line("%d pages. One of them is crossed out. Twice.") % pages.size(),
		"body": [_paper(state, who, _best(pages))],
		"choices": [
			{"label": TextFormat.line("Read all of it"), "icon": "book", "fact": read},
			{"label": TextFormat.line("Put it back"), "icon": "lock",
				"fact": TextFormat.line("Some pages are only for %s") % who},
		],
	}


static func resolve(state: GameState, choice_index: int) -> Dictionary:
	var diary := state.dynasty.parent_diary
	var who := Pastimes.mom_or_dad(diary["gender"])
	state.dynasty.parent_diary = {}
	if choice_index != 0:
		return {"text": TextFormat.line("I put %s's diary back where it was. I did look at the handwriting.")
				% who}
	state.player.add_stat("happiness", READ_HAPPINESS)
	var other := _other_parent(state)
	if other != null:
		other.add_closeness(READ_CLOSENESS)
		Pastimes.note(state, "%s +%d" % [other.title(), READ_CLOSENESS])
	var body: Array[Dictionary] = []
	for page: Dictionary in diary["pages"]:
		body.append(_paper(state, who, page) if body.is_empty() else {"page": _head(page),
				"text": page_text(state.pastime_data, page)})
	return {"text": TextFormat.line("I read %s's diary in one night. I'm in it. I come across well.")
			% who, "body": body}


# The first page with something in it.
static func _best(pages: Array) -> Dictionary:
	for page: Dictionary in pages:
		if not String(page["line"]).is_empty():
			return page
	return pages[0]


static func _paper(state: GameState, who: String, page: Dictionary) -> Dictionary:
	return {"paper": TextFormat.line("%s, at %d") % [who, page["age"]],
			"text": page_text(state.pastime_data, page)}


static func _head(page: Dictionary) -> String:
	return TextFormat.line("At %d") % page["age"]


static func _other_parent(state: GameState) -> Relationship:
	var parents := state.living(PARENTS)
	return parents[0] if not parents.is_empty() else null
