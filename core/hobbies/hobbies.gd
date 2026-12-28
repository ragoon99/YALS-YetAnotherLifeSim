class_name Hobbies
extends RefCounted
## Hobby definitions (hobbies.json) and the Hobbies activity: take one up, practice (a few
## hobbies a year), and compete or perform once skilled. Option ids start with "hobby:".
## Skill rusts in LeisureSystem; high skill helps related careers (fit_bonus).
##
## Hobby: {"id", "name" (lower case), "start" (label), "practice" (label), "attrs" (trained),
## "min_age", "from_year"? (first calendar year it can start), "cost" (equipment, default
## economy; free for kids), "careers"? (ids of careers it helps), "pro" (the career it can become,
## see pro_skill), "go_pro" (label),
## "compete" (label), "win" (text, %s = prize), "lose" (text), "prize": [min, max],
## "practice_text"}.

const MAX_PRACTICE := 2
const PRACTICE_GAIN := 4.0
const START_SKILL := 2.0
## Kinds of hobby ("field") and the perk that makes my first one easy.
const FIELDS := {"sport": "born_athlete", "art": "doodler"}
const HOBBY_XP := 1.5
const COMPETE_SKILL := 50
const MIN_COMPETE := 0.05
const MAX_COMPETE := 0.9
## Years without practice before skill starts to rust, and how fast.
const RUST_AFTER := 2
const RUST := 1.0
## Career fit bonus at these skill levels.
const FIT_SKILL := 70
const FIT_BONUS := 5
const EXPERT_SKILL := 90
const EXPERT_FIT_BONUS := 10
## From this skill a hobby opens its career, and from the next one I start a step higher.
const PRO_SKILL := 70
const PRO_HEAD_START := 90
const TO_GO: Array[String] = ["", "One to go", "Two to go", "Three to go", "Four to go",
		"Five to go", "Six to go", "Seven to go", "Eight to go", "Nine to go", "Ten to go"]

var defs: Array[Dictionary] = []

var _by_id: Dictionary = {}


## A missing or malformed file leaves the list empty (DataLoader reports the error).
func load_file(path: String) -> void:
	set_data(DataLoader.load_dict(path))


func set_data(data: Dictionary) -> void:
	defs.clear()
	_by_id.clear()
	var list: Array = data.get("hobbies", [])
	for def: Dictionary in list:
		defs.append(def)
		_by_id[def["id"]] = def


func get_def(id: String) -> Dictionary:
	return _by_id.get(id, {})


func name_of(id: String) -> String:
	return TextFormat.line(String(get_def(id).get("name", id)))


## Extra career fit from a related hobby (the best one counts).
func fit_bonus(state: GameState, career_id: String) -> int:
	var best := 0
	for id: String in state.leisure.hobbies:
		var careers: Array = get_def(id).get("careers", [])
		if career_id not in careers and career_id != String(get_def(id).get("pro", "")):
			continue
		var skill := state.leisure.skill(id)
		if skill >= EXPERT_SKILL:
			best = maxi(best, EXPERT_FIT_BONUS)
		elif skill >= FIT_SKILL:
			best = maxi(best, FIT_BONUS)
	return best


## My best hobby that can become this career, "" when none is good enough.
func pro_hobby(state: GameState, career_id: String) -> String:
	var best := ""
	for id: String in state.leisure.hobbies:
		if String(get_def(id).get("pro", "")) == career_id and state.leisure.skill(id) >= PRO_SKILL \
				and (best.is_empty() or state.leisure.skill(id) > state.leisure.skill(best)):
			best = id
	return best


## Its skill, 0 when none is good enough.
func pro_skill(state: GameState, career_id: String) -> int:
	return state.leisure.skill(pro_hobby(state, career_id))


## The chance to be taken for what I can do: 44% at skill 70, 74% at 100.
static func pro_chance(skill: int) -> float:
	return (skill - 26) / 100.0


func practices_left(state: GameState) -> int:
	var used := state.leisure.used_this_year.filter(
			func(u: String) -> bool: return u.begins_with("practice:"))
	return MAX_PRACTICE - used.size()


static func compete_chance(skill: int) -> float:
	return clampf((skill - 50) / 100.0, MIN_COMPETE, MAX_COMPETE)


## [{"id", "label"}] options for the Hobbies activity.
func options(state: GameState) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var leisure := state.leisure
	var can_practice := practices_left(state) > 0
	for def in defs:
		var id := String(def["id"])
		if not leisure.hobbies.has(id):
			continue
		var skill := leisure.skill(id)
		if can_practice and "practice:" + id not in leisure.used_this_year:
			out.append({"id": "hobby:practice:" + id, "label": "%s (%s)" % [
				TextFormat.line(String(def["practice"])), TextFormat.line("skill %d") % skill]})
		if skill >= COMPETE_SKILL and "compete" not in leisure.used_this_year:
			out.append({"id": "hobby:compete:" + id, "label": "%s (%d%%)" % [
				TextFormat.line(String(def["compete"])), roundi(compete_chance(skill) * 100)]})
	if can_practice:
		for def in defs:
			var id := String(def["id"])
			if leisure.hobbies.has(id) or state.player.age < int(def.get("min_age", 0)) \
					or not state.launched(def):
				continue
			var cost := _price(state, int(def.get("cost", 0)))
			var price := TextFormat.line("free") if cost <= 0 else TextFormat.money(cost)
			out.append({"id": "hobby:start:" + id,
				"label": "%s (%s)" % [TextFormat.line(String(def["start"])), price]})
	return out


## What the hobbies sheet shows: {"left": practices left this year, "owned": [{"id", "name",
## "skill", "level" ("Beginner", "Skilled", "Expert"), "trains" (attributes), "idle" (years since
## practice), "rusty", "practice": {"id", "name", "enabled", "done", "gain" (skill points)},
## "compete": {"id", "name", "enabled", "done", "odds" (percent)}, "pro": see _pro_view}], best
## first, "new": [{"id", "name", "about" (trained attributes and
## helped careers), "cost", "enabled"}]}. Ids are option ids.
func sheet(state: GameState) -> Dictionary:
	var leisure := state.leisure
	var left := maxi(0, practices_left(state))
	var competed := "compete" in leisure.used_this_year
	var owned: Array[Dictionary] = []
	var fresh: Array[Dictionary] = []
	for def in defs:
		var id := String(def["id"])
		var hobby_name := name_of(id).capitalize()
		if not leisure.hobbies.has(id):
			if state.player.age < int(def.get("min_age", 0)) or not state.launched(def):
				continue
			fresh.append({"id": "hobby:start:" + id, "name": TextFormat.line(String(def["start"])),
				"about": _about(state, def), "cost": _price(state, int(def.get("cost", 0))),
				"enabled": left > 0})
			continue
		var skill := leisure.skill(id)
		var practiced := "practice:" + id in leisure.used_this_year
		var idle := state.player.age - int(leisure.last_practice.get(id, state.player.age))
		var practice_name := String(def["practice"])
		if practice_name.get_slice(" ", 0) == "Practice":
			practice_name = "Practice"  # it stands under the hobby's name
		owned.append({
			"id": id,
			"name": hobby_name,
			"skill": skill,
			"level": _level(skill),
			"trains": _trained(def),
			"idle": idle,
			"rusty": idle >= RUST_AFTER and not practiced,
			"practice": {"id": "hobby:practice:" + id, "name": TextFormat.line(practice_name),
				"enabled": not practiced and left > 0, "done": practiced,
				"gain": floori(float(leisure.hobbies[id]) + _gain(state, id)) - skill},
			"compete": {"id": "hobby:compete:" + id, "name": TextFormat.line(String(def["compete"])),
				"enabled": skill >= COMPETE_SKILL and not competed, "done": competed,
				"odds": roundi(compete_chance(skill) * 100)},
			"pro": _pro_view(state, def, skill),
		})
	owned.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return int(a["skill"]) > int(b["skill"]) if a["skill"] != b["skill"] else a["name"] < b["name"])
	return {"left": left, "owned": owned, "new": fresh}


func prompt(state: GameState) -> String:
	var leisure := state.leisure
	if leisure.hobbies.is_empty():
		return TextFormat.line("I don't have any hobbies. Scrolling doesn't count, apparently.")
	var parts: Array[String] = []
	for id: String in leisure.hobbies:
		parts.append("%s %d" % [name_of(id), leisure.skill(id)])
	return TextFormat.line("Hobbies: %s. I can practice %d more this year.") \
			% [", ".join(parts), maxi(0, practices_left(state))]


func do_option(state: GameState, option_id: String) -> String:
	var parts := option_id.trim_prefix("hobby:").split(":")
	var id := parts[1] if parts.size() > 1 else ""
	if get_def(id).is_empty():
		push_error("Hobbies: unknown option " + option_id)
		return ""
	match parts[0]:
		"start":
			return _start(state, id)
		"practice":
			return _practice(state, id)
		"compete":
			return _compete(state, id)
	push_error("Hobbies: unknown option " + option_id)
	return ""


## Adds skill and attribute XP for a year of practice. Returns nothing; used by events too.
func train(state: GameState, id: String, scale: float = 1.0) -> void:
	var p := state.player
	var attrs: Array = get_def(id).get("attrs", [])
	state.leisure.add_skill(id, _gain(state, id) * scale)
	state.leisure.last_practice[id] = p.age
	var xp_mult := Bonuses.xp_multiplier(state.bonuses)
	for attr: String in attrs:
		Attributes.add_xp(p, attr, HOBBY_XP * scale * xp_mult)


## Problems in hobbies.json data, for the content linter (career_ids: valid career ids).
static func validate(data: Dictionary, career_ids: Dictionary) -> Array[String]:
	var problems: Array[String] = []
	var ids := {}
	var list: Array = data.get("hobbies", [])
	if list.is_empty():
		problems.append("no hobbies")
	for def: Dictionary in list:
		var id := String(def.get("id", ""))
		if id.is_empty() or ids.has(id):
			problems.append("missing or duplicate hobby id '%s'" % id)
		ids[id] = true
		for key: String in ["name", "start", "practice", "practice_text", "compete", "win", "lose",
				"go_pro"]:
			if String(def.get(key, "")).is_empty():
				problems.append("%s: missing %s" % [id, key])
		if "%s" not in String(def.get("win", "")):
			problems.append("%s: win text needs %%s for the prize" % id)
		if def.has("from_year") and typeof(def["from_year"]) not in [TYPE_INT, TYPE_FLOAT]:
			problems.append("%s: from_year must be a number" % id)
		var attrs: Array = def.get("attrs", [])
		if attrs.is_empty():
			problems.append("%s: no attrs" % id)
		for attr: Variant in attrs:
			if String(attr) not in LifeConst.ATTRIBUTES:
				problems.append("%s: unknown attribute '%s'" % [id, attr])
		var careers: Array = def.get("careers", [])
		for c: Variant in careers:
			if not career_ids.is_empty() and not career_ids.has(String(c)):
				problems.append("%s: unknown career '%s'" % [id, c])
		if not career_ids.is_empty() and not career_ids.has(String(def.get("pro", ""))):
			problems.append("%s: unknown pro career '%s'" % [id, def.get("pro", "")])
		var prize: Variant = def.get("prize")
		if typeof(prize) != TYPE_ARRAY or (prize as Array).size() != 2 \
				or int(prize[0]) < 0 or int(prize[0]) > int(prize[1]):
			problems.append("%s: prize must be [min, max]" % id)
		if int(def.get("cost", -1)) < 0:
			problems.append("%s: cost must be >= 0" % id)
	return problems


# The job a hobby can become: {"career", "name", "label" (what I'd do), "closed" (why I can't try
# now, "" when I can), "locked" (my skill is missing), "odds" (percent), "title" and "salary"
# (where I'd start)}.
func _pro_view(state: GameState, def: Dictionary, skill: int) -> Dictionary:
	var id := String(def["pro"])
	if state.careers == null or state.careers.get_career(id).is_empty():
		return {}
	var career := state.careers.get_career(id)
	var closed := ""
	if state.job != null and state.job.career_id == id:
		closed = TextFormat.line("That's my job now")
	elif skill < PRO_SKILL:
		var missing := PRO_SKILL - skill
		closed = "%s. %s" % [TextFormat.line("From skill %d") % PRO_SKILL,
				TextFormat.line(TO_GO[missing]) if missing < TO_GO.size()
				else TextFormat.line("%d to go") % missing]
	elif state.player.age < int(career["min_age"]):
		closed = TextFormat.line("From age %d") % int(career["min_age"])
	elif state.education.in_school():
		closed = TextFormat.line("After school")
	elif state.retired:
		closed = TextFormat.line("I'm retired")
	elif "job:" + id in state.applications:
		closed = TextFormat.line("I tried this year")
	var level := state.careers.start_level(state, career)
	return {
		"career": id,
		"name": state.careers.career_name(id),
		"label": TextFormat.line(String(def["go_pro"])),
		"closed": closed,
		"locked": skill < PRO_SKILL,
		"odds": roundi(Careers.apply_chance(state, career) * 100),
		"title": state.careers.level_title(id, level),
		"salary": Careers.local_salary(state, career, level, Careers.player_fit(state, career)),
	}


# Fast at first, slow near the top: 50 takes ~15 years of practice, 90 a lifetime.
func _gain(state: GameState, id: String) -> float:
	var attrs: Array = get_def(id).get("attrs", [])
	var total := 0
	for attr: String in attrs:
		total += state.player.get_attr(attr)
	var avg := total / maxi(attrs.size(), 1)
	var skill := float(state.leisure.hobbies.get(id, 0.0))
	return PRACTICE_GAIN * (0.6 + avg / 100.0) * (1.0 - skill / 100.0)


# A key: the UI translates it and picks the badge colour from it.
static func _level(skill: int) -> String:
	if skill >= EXPERT_SKILL:
		return "Expert"
	if skill >= COMPETE_SKILL:
		return "Skilled"
	return "Beginner"


static func _trained(def: Dictionary) -> Array[String]:
	var attrs: Array[String] = []
	for attr: Variant in def.get("attrs", []):
		attrs.append(TextFormat.line(String(attr)))
	return attrs


# "Creativity, perception · helps: Musician"
func _about(state: GameState, def: Dictionary) -> String:
	var text := ", ".join(_trained(def))
	text = text.left(1).to_upper() + text.substr(1)
	var careers: Array = def.get("careers", [])
	if state.careers == null or careers.is_empty():
		return text
	var names: Array[String] = []
	for c: Variant in careers:
		names.append(state.careers.career_name(String(c)))
	return TextFormat.line("%s · helps: %s") % [text, ", ".join(names)]


func _price(state: GameState, base: int) -> int:
	return 0 if state.player.age < 18 else Countries.scale_money(state, base)


## How good I am when I begin: already skilled at my first sport with Athletic Lineage, and at my first
## art or music with Doodler ("field" in the data).
func start_skill(state: GameState, id: String) -> float:
	var perk: String = FIELDS.get(get_def(id).get("field", ""), "")
	if perk.is_empty() or not Perks.is_ready(state, perk):
		return START_SKILL
	Perks.use(state, perk)
	return COMPETE_SKILL


func _start(state: GameState, id: String) -> String:
	var def := get_def(id)
	var cost := _price(state, int(def.get("cost", 0)))
	if not state.player.can_pay(cost):
		return TextFormat.line("I can't afford the gear. I'll admire it through the shop window.")
	state.player.money -= cost
	state.leisure.hobbies[id] = start_skill(state, id)
	state.leisure.used_this_year.append("practice:" + id)
	train(state, id)
	state.player.add_stat("happiness", 3)
	return TextFormat.line("I took up %s. Everyone I know has been told.") % name_of(id)


func _practice(state: GameState, id: String) -> String:
	state.leisure.used_this_year.append("practice:" + id)
	train(state, id)
	state.player.add_stat("happiness", 2)
	return TextFormat.line(String(get_def(id).get("practice_text", "")))


func _compete(state: GameState, id: String) -> String:
	var def := get_def(id)
	var leisure := state.leisure
	leisure.used_this_year.append("compete")
	if not state.rng.chance(compete_chance(leisure.skill(id))):
		state.player.add_stat("happiness", -3)
		return TextFormat.line(String(def.get("lose", "")))
	var prize: Array = def.get("prize", [0, 0])
	var amount := roundi(state.rng.randi_range(int(prize[0]), int(prize[1]))
			* Countries.factor(state, "salary"))
	state.player.money += amount
	leisure.wins += 1
	state.fame.add_fame(Social.HOBBY_WIN_FAME)
	state.player.add_stat("happiness", 8)
	return TextFormat.line(String(def.get("win", ""))) % TextFormat.money(amount)
