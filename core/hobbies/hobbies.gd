class_name Hobbies
extends RefCounted
## Hobby definitions (hobbies.json) and the Hobbies activity: take one up, practice (a few
## hobbies a year), and compete or perform once skilled. Option ids start with "hobby:".
## Skill rusts in LeisureSystem; high skill helps related careers (fit_bonus).
##
## Hobby: {"id", "name" (lower case), "start" (label), "practice" (label), "attrs" (trained),
## "min_age", "from_year"? (first calendar year it can start), "cost" (equipment, default
## economy; free for kids), "careers"? (career ids),
## "compete" (label), "win" (text, %s = prize), "lose" (text), "prize": [min, max],
## "practice_text"}.

const MAX_PRACTICE := 2
const PRACTICE_GAIN := 4.0
const START_SKILL := 2.0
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
		if career_id not in careers:
			continue
		var skill := state.leisure.skill(id)
		if skill >= EXPERT_SKILL:
			best = maxi(best, EXPERT_FIT_BONUS)
		elif skill >= FIT_SKILL:
			best = maxi(best, FIT_BONUS)
	return best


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
## "skill", "level" ("Beginner", "Skilled", "Expert"), "about" (trained attributes and helped
## careers), "idle" (years since practice), "rusty", "practice"/"compete": {"id", "label",
## "enabled"}}], "new": [{"id", "hobby", "name", "price", "enabled"}]}. Ids are option ids.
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
			var cost := _price(state, int(def.get("cost", 0)))
			fresh.append({"id": "hobby:start:" + id, "hobby": id, "name": hobby_name,
				"price": TextFormat.line("Free") if cost <= 0 else TextFormat.money(cost),
				"enabled": left > 0})
			continue
		var skill := leisure.skill(id)
		var practiced := "practice:" + id in leisure.used_this_year
		var idle := state.player.age - int(leisure.last_practice.get(id, state.player.age))
		var compete_label := TextFormat.line("Compete at %d") % COMPETE_SKILL
		if skill >= COMPETE_SKILL:
			compete_label = TextFormat.line("Competed this year") if competed else "%s · %d%%" \
					% [TextFormat.line(String(def["compete"])), roundi(compete_chance(skill) * 100)]
		var practice_label := TextFormat.line("Practice")
		if practiced:
			practice_label = TextFormat.line("Practiced this year")
		elif left <= 0:
			practice_label = TextFormat.line("No time left")
		owned.append({
			"id": id,
			"name": hobby_name,
			"skill": skill,
			"level": _level(skill),
			"about": _about(state, def),
			"idle": idle,
			"rusty": idle >= RUST_AFTER and not practiced,
			"practice": {"id": "hobby:practice:" + id, "label": practice_label,
				"enabled": not practiced and left > 0},
			"compete": {"id": "hobby:compete:" + id, "label": compete_label,
				"enabled": skill >= COMPETE_SKILL and not competed},
		})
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
	var def := get_def(id)
	var p := state.player
	var attrs: Array = def.get("attrs", [])
	var total := 0
	for attr: String in attrs:
		total += p.get_attr(attr)
	var avg := total / maxi(attrs.size(), 1)
	var skill := float(state.leisure.hobbies.get(id, 0.0))
	# Fast at first, slow near the top: 50 takes ~15 years of practice, 90 a lifetime.
	var gain := PRACTICE_GAIN * (0.6 + avg / 100.0) * (1.0 - skill / 100.0) * scale
	state.leisure.add_skill(id, gain)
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
		for key: String in ["name", "start", "practice", "practice_text", "compete", "win", "lose"]:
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
		var prize: Variant = def.get("prize")
		if typeof(prize) != TYPE_ARRAY or (prize as Array).size() != 2 \
				or int(prize[0]) < 0 or int(prize[0]) > int(prize[1]):
			problems.append("%s: prize must be [min, max]" % id)
		if int(def.get("cost", -1)) < 0:
			problems.append("%s: cost must be >= 0" % id)
	return problems


# A key: the UI translates it and picks the badge colour from it.
static func _level(skill: int) -> String:
	if skill >= EXPERT_SKILL:
		return "Expert"
	if skill >= COMPETE_SKILL:
		return "Skilled"
	return "Beginner"


# "Creativity, perception · helps musicians"
func _about(state: GameState, def: Dictionary) -> String:
	var attrs: Array[String] = []
	for attr: Variant in def.get("attrs", []):
		attrs.append(TextFormat.line(String(attr)))
	var text := ", ".join(attrs)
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


func _start(state: GameState, id: String) -> String:
	var def := get_def(id)
	var cost := _price(state, int(def.get("cost", 0)))
	if cost > state.player.money:
		return TextFormat.line("I can't afford the gear. I'll admire it through the shop window.")
	state.player.money -= cost
	state.leisure.hobbies[id] = START_SKILL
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
