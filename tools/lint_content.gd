extends SceneTree
## Validates game data. Exits with code 1 if any problem is found.
## Run: godot --headless --path . -s tools/lint_content.gd
## Data may be malformed here, so values are type-checked before each cast.

const EVENTS_DIR := "res://data/events"
const INTERACTIONS_PATH := "res://data/interactions.json"
const CAREERS_PATH := "res://data/careers.json"
const MAJORS_PATH := "res://data/majors.json"
const ASSETS_PATH := "res://data/assets.json"
const COMPANIES_PATH := "res://data/companies.json"
const CONFIG_PATH := "res://data/config.json"
const MILESTONES_PATH := "res://data/milestones.json"
const SKILL_TREE_PATH := "res://data/skill_tree.json"
const COUNTRIES_PATH := "res://data/countries.json"
const NAMES_PATH := "res://data/names.json"
const CRIMES_PATH := "res://data/crimes.json"
const AILMENTS_PATH := "res://data/ailments.json"
const PETS_PATH := "res://data/pets.json"
const HOBBIES_PATH := "res://data/hobbies.json"
const OUTINGS_PATH := "res://data/outings.json"
const PLATFORMS_PATH := "res://data/platforms.json"
const GIFTS_PATH := "res://data/gifts.json"
const RIBBONS_PATH := "res://data/ribbons.json"
const QUIZ_PATH := "res://data/quiz.json"
const DATING_PATH := "res://data/dating.json"
const LOVE_PATHS: Array[String] = ["res://data/love.json", "res://data/after_dark.json"]
const HEIST_PATH := "res://data/heist.json"
const HEADLINES_PATH := "res://data/headlines.json"
## Condition functions that show an event only fires in school / with a job.
const SCHOOL_CONDITIONS: Array[String] = ["in_school(", "school_stage(", "grades("]
const JOB_CONDITIONS: Array[String] = ["desk_job()", "has_job(", "career(", "job_level(", "performance("]
## Condition functions that show an event only fires with a home / car / investments.
const HOME_CONDITIONS: Array[String] = ["owns_home(", "rents(", "home_tier(", "has_mortgage("]
const CAR_CONDITIONS: Array[String] = ["has_car(", "car_tier("]
const INVESTMENT_CONDITIONS: Array[String] = ["has_investments("]
## Prison events ("prison": true) count as requiring prison.
const PRISON_CONDITIONS: Array[String] = ["in_prison(", "death_row("]
## Condition functions that show an event only fires with a pet ({pet} text, pet effects).
const PET_CONDITIONS: Array[String] = ["has_pet(", "pet_count(", "has_pet_kind(", "pet_bond("]
## Lives can start in 1950, so text about modern tech needs a "year >= N" gate in "when" (being on
## a social platform or having followers also counts: platforms have launch years).
const ERA_GATES: Array[String] = ["year >=", "on_social_media(", "on_platform(", "followers("]

var _errors: Array[String] = []
## Ailment ids from ailments.json, for effects and conditions that name one.
var _ailment_ids := {}
## Ailment id -> its treatment ids.
var _treatment_ids := {}
## Pet kind and hobby ids, for effects and conditions that name one.
var _pet_ids := {}
var _hobby_ids := {}
var _pet_ref := RegEx.create_from_string("has_pet_kind\\('([a-z_]+)'\\)")
var _platform_ids := {}
var _platform_ref := RegEx.create_from_string("on_platform\\('([a-z_]+)'\\)")
var _hobby_ref := RegEx.create_from_string("(?:hobby_level|has_hobby)\\('([a-z_]+)'\\)")
var _era_words := RegEx.create_from_string("(?i)\\b(smartphones?|texted|texting|social media|"
		+ "e-?mails?|internet|online|viral|podcasts?|memes?|laptops?|crypto|bitcoin|wi-?fi|"
		+ "selfies?|influencers?|apps?|hashtags?|emojis?|websites?|video calls?|followers|"
		+ "robots?|streaming|startups?)\\b")
var _ailment_ref := RegEx.create_from_string("(?:has_ailment|had_ailment|cured)\\('([a-z_]+)'\\)")


func _init() -> void:
	_lint_ailments()
	_lint_pets()
	_lint_hobbies()
	_lint_outings()
	_lint_pastimes()
	_lint_moments()
	_lint_platforms()
	_lint_gifts()
	_lint_ribbons()
	_lint_quiz()
	_lint_dating()
	_lint_love()
	_lint_heist()
	_lint_events()
	_lint_interactions()
	_lint_careers(_lint_majors())
	_lint_assets()
	_lint_outfits()
	_lint_prestige()
	_lint_traits()
	_lint_names()
	_lint_countries()
	_lint_crimes()
	_lint_headlines()
	if _errors.is_empty():
		print("lint_content: OK")
	else:
		for e in _errors:
			printerr("lint_content: " + e)
		printerr("lint_content: %d problem(s)" % _errors.size())
	quit(0 if _errors.is_empty() else 1)


# Modern-tech words in an event's text need a year gate (see ERA_GATES).
func _lint_era(where: String, ev: Dictionary) -> void:
	var when := String(ev.get("when", ""))
	for gate in ERA_GATES:
		if when.contains(gate):
			return
	var shown := ev.duplicate()
	shown.erase("when")
	for text in _strings(shown):
		var found := _era_words.search(text)
		if found != null:
			_err(where, "'%s' needs a year gate in when (lives start from %d)" % [
				found.get_string(1), LifeGenerator.MIN_BIRTH_YEAR])
			return


# Every string value under v (keys skipped).
func _strings(v: Variant) -> Array[String]:
	var out: Array[String] = []
	match typeof(v):
		TYPE_STRING:
			out.append(String(v))
		TYPE_DICTIONARY:
			var d: Dictionary = v
			for key: Variant in d:
				out.append_array(_strings(d[key]))
		TYPE_ARRAY:
			var list: Array = v
			for item: Variant in list:
				out.append_array(_strings(item))
	return out


func _lint_events() -> void:
	var ids := {}
	var count := 0
	for path in DataLoader.json_files(EVENTS_DIR):
		var data := DataLoader.load_dict(path)
		if typeof(data.get("events")) != TYPE_ARRAY:
			_err(path, "expected {\"events\": [...]}")
			continue
		var file_events: Array = data["events"]
		for item: Variant in file_events:
			count += 1
			if typeof(item) != TYPE_DICTIONARY:
				_err(path, "event is not an object")
				continue
			var ev: Dictionary = item
			var id := String(ev.get("id", ""))
			var where := "%s:%s" % [path.get_file(), id if not id.is_empty() else "?"]
			if id.is_empty():
				_err(where, "missing id")
			elif ids.has(id):
				_err(where, "duplicate id (also in %s)" % ids[id])
			else:
				ids[id] = path.get_file()
			_lint_event(where, ev)
	var reactions: Array = NpcLifeSystem.REACTIONS.values()
	reactions.append(NpcLifeSystem.GRANDCHILD_REACTION)
	for id: Variant in reactions:
		if not ids.has(id):
			_err("NpcLifeSystem", "reaction event '%s' not found" % id)
	print("lint_content: checked %d events" % count)


func _lint_event(where: String, ev: Dictionary) -> void:
	if String(ev.get("text", "")).is_empty():
		_err(where, "missing text")
	_lint_era(where, ev)
	var has_target := ev.has("target") or ev.has("meet")
	if ev.has("target"):
		var target := _array_or_empty(ev["target"])
		if target.is_empty():
			_err(where, "target must be a non-empty list of relation kinds")
		for kind: Variant in target:
			if kind not in Effects.RELATION_KINDS:
				_err(where, "unknown target kind '%s'" % kind)
	if ev.has("art"):
		if not ResourceLoader.exists(Icons.ART_DIR % ev["art"]):
			_err(where, "no icon for art '%s'" % ev["art"])
	elif not ev.has("scene") and not (has_target and ev.get("manual", false)):  # then it's their face
		_err(where, "needs a picture: 'art' or 'scene'")
	if ev.has("app") and (not _platform_ids.has(ev["app"]) or String(ev.get("reach", "")).is_empty()):
		_err(where, "'app' must be a platform, and needs a 'reach'")
	if ev.has("topic") and ev["topic"] not in GameState.TOPICS:
		_err(where, "unknown topic '%s'" % ev["topic"])
	if ev.has("scene"):
		if not OptionScene.has_scene(String(ev["scene"])):
			_err(where, "no scene '%s' in option_scenes.json" % ev["scene"])
		for key: String in ["title", "open"]:
			if String(ev.get(key, "")).is_empty():
				_err(where, "an event with a scene needs '%s'" % key)
		for choice: Variant in _array_or_empty(ev.get("choices")):
			var card: Dictionary = choice if typeof(choice) == TYPE_DICTIONARY else {}
			if String(card.get("fact", "")).is_empty() \
					or not ResourceLoader.exists(Icons.ART_DIR % card.get("icon", "")):
				_err(where, "every choice under a scene needs a 'fact' and an 'icon' that exists")
	if ev.has("target_age"):
		if not has_target:
			_err(where, "target_age without target")
		elif _array_or_empty(ev["target_age"]).size() != 2:
			_err(where, "target_age must be [min, max]")
	if ev.has("target_life"):
		if not has_target:
			_err(where, "target_life without target")
		for tag: Variant in _array_or_empty(ev["target_life"]):
			if tag not in NpcLife.TAGS:
				_err(where, "unknown target_life tag '%s'" % tag)
	var cond_error := Conditions.validate(String(ev.get("when", "")))
	_check_ailment_refs(where, String(ev.get("when", "")))
	var pet_text := "{pet" in JSON.stringify(ev)
	if pet_text and not _mentions_any(String(ev.get("when", "")), PET_CONDITIONS):
		_err(where, "{pet} text needs a 'when' that requires a pet (e.g. has_pet())")
	if not cond_error.is_empty():
		_err(where, "bad 'when': " + cond_error)
	if ev.has("weight") and float(ev["weight"]) < 0.0:
		_err(where, "negative weight")
	if ev.has("cooldown") and int(ev["cooldown"]) < 0:
		_err(where, "negative cooldown")
	var when := String(ev.get("when", ""))
	if ev.has("manual") and typeof(ev["manual"]) != TYPE_BOOL:
		_err(where, "manual must be true or false")
	if "{target_gift}" in JSON.stringify(ev) and not ev.get("manual", false):
		_err(where, "{target_gift} is only set for manual gift events")
	var life := _array_or_empty(ev.get("target_life"))
	var manual := bool(ev.get("manual", false))
	if "{target_partner}" in JSON.stringify(ev) and not manual \
			and "married" not in life and "dating" not in life:
		_err(where, "{target_partner} needs \"target_life\" with married or dating")
	if "{target_job}" in JSON.stringify(ev) and not manual and "employed" not in life:
		_err(where, "{target_job} needs \"target_life\" with employed")
	if ev.has("prison") and typeof(ev["prison"]) != TYPE_BOOL:
		_err(where, "prison must be true or false")
	elif EventEngine.is_prison_event(ev):
		# Only for the effect guard checks below.
		when = "in_prison() and (%s)" % when if not when.is_empty() else "in_prison()"
	var choices := _array_or_empty(ev.get("choices", []))
	if choices.is_empty():
		_lint_effects(where, ev.get("effects", []), has_target, when)
		return
	if ev.has("effects"):
		_err(where, "has both 'effects' and 'choices'; put effects inside the choices")
	if ev.has("perk") and ev["perk"] not in Bonuses.FLAG_KEYS:
		_err(where, "unknown perk '%s'" % ev["perk"])
	if ev.has("meet") and String((ev["meet"] as Dictionary).get("from", "")).is_empty():
		_err(where, "'meet' needs a 'from'")
	for i in choices.size():
		var choice_where := "%s choice %d" % [where, i]
		if typeof(choices[i]) != TYPE_DICTIONARY:
			_err(choice_where, "choice is not an object")
			continue
		_lint_choice(choice_where, choices[i], has_target, when)
		if (choices[i] as Dictionary).has("opened_by"):
			_lint_extra_answer(choice_where, ev, i)


# An answer only a strong attribute or a skill opens (see EventEngine, Abilities and Perks): the last of a plain card.
func _lint_extra_answer(where: String, ev: Dictionary, index: int) -> void:
	var choices: Array = ev["choices"]
	var choice: Dictionary = choices[index]
	if choice["opened_by"] not in LifeConst.ATTRIBUTES and not Perks.ANSWERS.has(choice["opened_by"]):
		_err(where, "opened by an unknown attribute or skill '%s'" % choice["opened_by"])
	if index != choices.size() - 1 or index == 0:
		_err(where, "an answer with 'opened_by' must be the last one, after one that's always open")
	if choice.has("check") or choice.has("chance"):
		_err(where, "an answer with 'opened_by' always works; drop its roll")
	for key: String in ["scene", "office", "arrival"]:
		if ev.has(key):
			_err(where, "an event with '%s' can't have an answer with 'opened_by'" % key)


func _lint_interactions() -> void:
	var data := DataLoader.load_dict(INTERACTIONS_PATH)
	if typeof(data.get("interactions")) != TYPE_ARRAY:
		_err(INTERACTIONS_PATH, "expected {\"interactions\": [...]}")
		return
	var defs: Array = data["interactions"]
	var ids := {}
	for item: Variant in defs:
		if typeof(item) != TYPE_DICTIONARY:
			_err(INTERACTIONS_PATH, "interaction is not an object")
			continue
		var i: Dictionary = item
		var id := String(i.get("id", "?"))
		var where := "interactions.json:%s" % id
		if ids.has(id):
			_err(where, "duplicate id")
		ids[id] = true
		for kind: Variant in _array_or_empty(i.get("kinds", [])):
			if kind not in Effects.RELATION_KINDS:
				_err(where, "unknown kind '%s'" % kind)
		for part: Dictionary in [i, i.get("success", {}), i.get("fail", {})]:
			_lint_them(where, part)
		_lint_inside(where, i)
		if i.has("special"):
			if i["special"] not in ["try_for_baby", "gift", "raise", "promotion", "improve"]:
				_err(where, "unknown special '%s'" % i["special"])
			if i["special"] == "gift" and int(i.get("tier", -1)) not in [0, 1, 2]:
				_err(where, "gift needs a tier of 0, 1 or 2")
			if String(i.get("label", "")).is_empty():
				_err(where, "missing label")
			continue
		# School people exist only while in school and coworkers while I have a job, so their
		# interactions may change grades or performance.
		var kinds := _array_or_empty(i.get("kinds", []))
		var school_only := not kinds.is_empty() \
				and kinds.all(func(k: Variant) -> bool: return k in School.SCHOOL_KINDS)
		var work_only := not kinds.is_empty() \
				and kinds.all(func(k: Variant) -> bool: return k in Crew.KINDS)
		var when := "in_school()" if school_only else "has_job()" if work_only else ""
		_lint_choice(where, i, true, when)
	print("lint_content: checked %d interactions" % ids.size())


# What is different about an interaction from prison (see Interactions.here).
func _lint_inside(where: String, i: Dictionary) -> void:
	if not i.has("inside") or typeof(i["inside"]) == TYPE_BOOL and i["inside"]:
		return
	if typeof(i["inside"]) != TYPE_DICTIONARY:
		_err(where, "inside must be true or an object")
		return
	var inside: Dictionary = i["inside"]
	for key: String in inside:
		if key not in ["label", "text", "success", "fail"] or not i.has(key):
			_err(where, "inside can't change '%s'" % key)
	var merged := i.duplicate()
	merged.erase("inside")
	merged.merge(inside, true)
	for part: Dictionary in [merged, merged.get("success", {}), merged.get("fail", {})]:
		_lint_them(where + " (inside)", part)
	_lint_choice(where + " (inside)", merged, true, "")


# What an interaction does to their own stats (see Kindness).
func _lint_them(where: String, part: Dictionary) -> void:
	if typeof(part.get("them", {})) != TYPE_DICTIONARY:
		_err(where, "them must be an object")
		return
	var them: Dictionary = part.get("them", {})
	for stat: String in them:
		if stat not in Kindness.STATS:
			_err(where, "them can't change '%s'" % stat)
		elif typeof(them[stat]) not in [TYPE_INT, TYPE_FLOAT] or int(them[stat]) == 0:
			_err(where, "them needs a number other than 0 for '%s'" % stat)


## `when` is the event's condition, used to check school/job effects are guarded.
## Interactions have none, so they can't use those effects.
func _lint_choice(where: String, choice: Dictionary, has_target: bool, when: String = "") -> void:
	if String(choice.get("label", "")).is_empty():
		_err(where, "missing label")
	var rolled := choice.has("check") or choice.has("chance")
	if choice.has("treat"):
		var treat: Dictionary = choice["treat"]
		var parts := String(treat.get("id", "")).split(":")
		var known: Array = _treatment_ids.get(parts[0], [])
		if parts.size() != 2 or parts[1] not in known:
			_err(where, "treat names an unknown treatment '%s'" % treat.get("id"))
	if choice.has("check"):
		if typeof(choice["check"]) != TYPE_DICTIONARY:
			_err(where, "check must be an object")
		else:
			var check: Dictionary = choice["check"]
			if check.has("closeness"):
				if not has_target:
					_err(where, "closeness check needs an event target")
			elif check.get("attr") not in LifeConst.ATTRIBUTES:
				_err(where, "check uses unknown attribute '%s'" % check.get("attr"))
			if typeof(check.get("dc")) not in [TYPE_INT, TYPE_FLOAT]:
				_err(where, "check needs a numeric dc")
	var chance := float(choice.get("chance", 0.5))
	if choice.has("chance") and not (chance > 0.0 and chance < 1.0):
		_err(where, "chance must be between 0 and 1 (exclusive)")
	if rolled:
		for branch: String in ["success", "fail"]:
			if typeof(choice.get(branch)) != TYPE_DICTIONARY:
				_err(where, "rolled choice missing '%s'" % branch)
			else:
				var outcome: Dictionary = choice[branch]
				_lint_effects("%s %s" % [where, branch], outcome.get("effects", []), has_target,
						when)
		if choice.has("effects"):
			_err(where, "rolled choice has top-level effects; move them into success/fail")
	else:
		_lint_effects(where, choice.get("effects", []), has_target, when)


func _lint_effects(where: String, effects: Variant, has_target: bool, when: String = "") -> void:
	if typeof(effects) != TYPE_ARRAY:
		_err(where, "effects must be a list")
		return
	var list: Array = effects
	for item: Variant in list:
		if typeof(item) != TYPE_DICTIONARY:
			_err(where, "effect is not an object")
			continue
		var effect: Dictionary = item
		var problem := Effects.validate(effect)
		if not problem.is_empty():
			_err(where, problem)
		elif effect.has("ailment") or effect.has("cure"):
			var id := String(effect.get("ailment", effect.get("cure")))
			if not _ailment_ids.has(id):
				_err(where, "unknown ailment '%s'" % id)
		elif effect.has("pet") and not _pet_ids.has(String(effect["pet"])):
			_err(where, "unknown pet kind '%s'" % effect["pet"])
		elif (effect.has("hobby") or effect.has("hobby_xp")) \
				and not _hobby_ids.has(String(effect.get("hobby", effect.get("hobby_xp")))):
			_err(where, "unknown hobby '%s'" % effect.get("hobby", effect.get("hobby_xp")))
		elif Effects.needs_pet(effect) and not _mentions_any(when, PET_CONDITIONS):
			_err(where, "%s needs a 'when' that requires a pet (e.g. has_pet())" % effect)
		elif Effects.needs_target(effect) and not has_target:
			_err(where, "%s needs an event target" % effect)
		elif Effects.needs_school(effect) and not _mentions_any(when, SCHOOL_CONDITIONS):
			_err(where, "%s needs a 'when' that requires school (e.g. in_school())" % effect)
		elif Effects.needs_job(effect) and not _mentions_any(when, JOB_CONDITIONS):
			_err(where, "%s needs a 'when' that requires a job (e.g. has_job())" % effect)
		elif Effects.needs_home(effect) and not _mentions_any(when, HOME_CONDITIONS):
			_err(where, "%s needs a 'when' that requires a home (e.g. owns_home())" % effect)
		elif Effects.needs_car(effect) and not _mentions_any(when, CAR_CONDITIONS):
			_err(where, "%s needs a 'when' that requires a car (e.g. has_car())" % effect)
		elif Effects.needs_investments(effect) and not _mentions_any(when, INVESTMENT_CONDITIONS):
			_err(where,
					"%s needs a 'when' that requires investments (e.g. has_investments())" % effect)
		elif Effects.needs_prison(effect) and not _mentions_any(when, PRISON_CONDITIONS):
			_err(where, "%s only works in a prison event (\"prison\": true)" % effect)


func _lint_headlines() -> void:
	var data := DataLoader.load_dict(HEADLINES_PATH)
	var where := "headlines.json"
	for key: String in ["headlines", "shocks"]:
		for item: Variant in _array_or_empty(data.get(key)):
			var h: Dictionary = item
			var found := _era_words.search(String(h.get("text", "")))
			if found != null and not h.has("min_year"):
				_err("%s:%s" % [where, h.get("id", "?")], "'%s' needs a min_year" % found.get_string(1))
	var countries := {}
	for c: Variant in _array_or_empty(DataLoader.load_dict(COUNTRIES_PATH).get("countries")):
		countries[String((c as Dictionary).get("id", ""))] = true
	var phase_lines: Dictionary = data.get("phase_lines", {})
	for phase in World.PHASES:
		if _array_or_empty(phase_lines.get(phase)).is_empty():
			_err(where, "phase_lines.%s is missing or empty" % phase)
	var ids := {}
	var shocks := _array_or_empty(data.get("shocks"))
	for item: Variant in shocks:
		var s: Dictionary = item
		var at := "%s:%s" % [where, s.get("id", "?")]
		_check_id(at, s, ids)
		if String(s.get("text", "")).is_empty():
			_err(at, "missing text")
		if s.has("economy") and String(s["economy"]) not in World.PHASES:
			_err(at, "unknown economy '%s'" % s["economy"])
		for key: String in ["investments", "housing"]:
			if s.has(key) and typeof(s[key]) not in [TYPE_INT, TYPE_FLOAT]:
				_err(at, "%s must be a number" % key)
		var stats: Dictionary = s.get("stats", {})
		for stat: String in stats:
			if stat not in LifeConst.BASIC_STATS:
				_err(at, "unknown stat '%s'" % stat)
	var headlines := _array_or_empty(data.get("headlines"))
	if headlines.is_empty():
		_err(where, "missing or empty 'headlines'")
	for item: Variant in headlines:
		var h: Dictionary = item
		var at := "%s:%s" % [where, h.get("id", "?")]
		_check_id(at, h, ids)
		if String(h.get("text", "")).is_empty():
			_err(at, "missing text")
		for phase: Variant in _array_or_empty(h.get("economy")):
			if String(phase) not in World.PHASES:
				_err(at, "unknown economy '%s'" % phase)
		for c: Variant in _array_or_empty(h.get("countries")):
			if not countries.has(String(c)):
				_err(at, "unknown country '%s'" % c)
	print("lint_content: checked %d headlines, %d shocks" % [headlines.size(), shocks.size()])


## Returns the set of valid major ids.
func _lint_majors() -> Dictionary:
	var data := DataLoader.load_dict(MAJORS_PATH)
	var major_ids := {}
	var majors := _array_or_empty(data.get("majors"))
	if majors.is_empty():
		_err("majors.json", "missing or empty 'majors'")
	for item: Variant in majors:
		if typeof(item) != TYPE_DICTIONARY:
			_err("majors.json", "major is not an object")
			continue
		var m: Dictionary = item
		var where := "majors.json:%s" % m.get("id", "?")
		_check_id(where, m, major_ids)
		_check_study_fields(where, m)
		if not Courses.GROUPS.has(m.get("group")):
			_err(where, "group must be one of %s" % [Courses.GROUPS.keys()])
	var program_ids := {}
	for item: Variant in _array_or_empty(data.get("grad_programs")):
		if typeof(item) != TYPE_DICTIONARY:
			_err("majors.json", "grad program is not an object")
			continue
		var g: Dictionary = item
		var where := "majors.json:%s" % g.get("id", "?")
		_check_id(where, g, program_ids)
		_check_study_fields(where, g)
		if g.get("degree") not in Education.GRAD_DEGREES:
			_err(where, "degree must be one of %s" % [Education.GRAD_DEGREES])
		if not _is_number(g.get("years")) or int(g["years"]) < 1:
			_err(where, "years must be a positive number")
		var min_grades: Variant = g.get("min_grades")
		if not _is_number(min_grades) or float(min_grades) < 0 or float(min_grades) > 100:
			_err(where, "min_grades must be 0–100")
	print("lint_content: checked %d majors, %d grad programs"
			% [major_ids.size(), program_ids.size()])
	return major_ids


func _lint_careers(major_ids: Dictionary) -> void:
	var careers := _array_or_empty(DataLoader.load_dict(CAREERS_PATH).get("careers"))
	if careers.is_empty():
		_err("careers.json", "missing or empty 'careers'")
	var ids := {}
	for item: Variant in careers:
		if typeof(item) != TYPE_DICTIONARY:
			_err("careers.json", "career is not an object")
			continue
		var c: Dictionary = item
		var where := "careers.json:%s" % c.get("id", "?")
		_check_id(where, c, ids)
		if String(c.get("name", "")).is_empty():
			_err(where, "missing name")
		if not _is_number(c.get("min_age")):
			_err(where, "min_age must be a number")
		if c.has("part_time") and typeof(c["part_time"]) != TYPE_BOOL:
			_err(where, "part_time must be true or false")
		_lint_requires(where, c.get("requires", {}), major_ids)
		if typeof(c.get("weights")) != TYPE_DICTIONARY or (c["weights"] as Dictionary).is_empty():
			_err(where, "weights must be a non-empty object")
		else:
			_check_fit_keys(where, "weights", c["weights"], true)
		if c.has("minimums"):
			if typeof(c["minimums"]) != TYPE_DICTIONARY:
				_err(where, "minimums must be an object")
			else:
				_check_fit_keys(where, "minimums", c["minimums"], false)
		_lint_levels(where, c.get("levels"), c.get("part_time", false) == true)
	print("lint_content: checked %d careers" % ids.size())


func _lint_requires(where: String, requires: Variant, major_ids: Dictionary) -> void:
	if typeof(requires) != TYPE_DICTIONARY:
		_err(where, "requires must be an object")
		return
	var req: Dictionary = requires
	if req.has("education") and req["education"] not in Education.LEVELS:
		_err(where, "unknown education '%s'" % req["education"])
	if req.has("majors"):
		if typeof(req["majors"]) != TYPE_ARRAY:
			_err(where, "requires.majors must be a list")
			return
		var majors: Array = req["majors"]
		for m: Variant in majors:
			if not major_ids.has(m):
				_err(where, "unknown major '%s'" % m)


func _lint_levels(where: String, value: Variant, part_time: bool) -> void:
	var levels := _array_or_empty(value)
	var allowed := [1, 2] if part_time else [3, 4, 5, 6]
	if levels.size() not in allowed:
		_err(where, "needs %d–%d levels" % [allowed[0], allowed[-1]])
	if levels.is_empty():
		return
	var last_salary := -1.0
	for item: Variant in levels:
		if typeof(item) != TYPE_DICTIONARY:
			_err(where, "level is not an object")
			continue
		var level: Dictionary = item
		if String(level.get("title", "")).is_empty():
			_err(where, "level missing title")
		if not _is_number(level.get("salary")):
			_err(where, "level salary must be a number")
			continue
		if float(level["salary"]) <= last_salary:
			_err(where, "level salaries must increase")
		last_salary = float(level["salary"])


# Keys must be attributes or basic stats; weights must be positive.
func _check_fit_keys(where: String, field: String, values: Dictionary, positive: bool) -> void:
	for key: Variant in values:
		if key not in LifeConst.ATTRIBUTES and key not in LifeConst.BASIC_STATS:
			_err(where, "%s uses unknown key '%s'" % [field, key])
		if not _is_number(values[key]) or (positive and float(values[key]) <= 0.0):
			_err(where, "%s.%s must be a %snumber" % [field, key, "positive " if positive else ""])


func _check_study_fields(where: String, def: Dictionary) -> void:
	if String(def.get("name", "")).is_empty():
		_err(where, "missing name")
	if not _is_number(def.get("tuition")) or float(def["tuition"]) < 0:
		_err(where, "tuition must be a non-negative number")
	for attr: Variant in _array_or_empty(def.get("attrs")):
		if attr not in LifeConst.ATTRIBUTES:
			_err(where, "unknown attribute '%s'" % attr)


func _check_id(where: String, def: Dictionary, seen: Dictionary) -> void:
	var id := String(def.get("id", ""))
	if id.is_empty():
		_err(where, "missing id")
	elif seen.has(id):
		_err(where, "duplicate id")
	seen[id] = true


# What I can wear: known parts, unique ids, a text for each case, and valuables that exist.
func _lint_outfits() -> void:
	var data := DataLoader.load_dict(Outfit.PATH)
	var valuables := {}
	for def: Variant in _array_or_empty(DataLoader.load_dict(Valuables.PATH).get("pieces")):
		if def is Dictionary:
			valuables[(def as Dictionary).get("id", "")] = true
	var seen := {}
	for list: String in ["cuts", "dyes", "pieces"]:
		for entry: Variant in _array_or_empty(data.get(list)):
			var def: Dictionary = entry if entry is Dictionary else {}
			var id := str(def.get("id", ""))
			var where := "outfits.json: %s %s" % [list, id]
			if id.is_empty() or seen.has(id) or str(def.get("name", "")).is_empty():
				_err(where, "needs a name and an id of its own")
			seen[id] = true
			if list != "dyes" and str(def.get("note", "")).is_empty():
				_err(where, "needs a note")
			if def.has("needs") and (not valuables.has(def["needs"]) or not def.has("missing")):
				_err(where, "needs a valuable that exists and a text for when it's missing")
			if list != "pieces":
				continue
			var parts: Array[String] = ["view", "drawing"]
			if def.get("slot") == "top":
				parts = ["wear", "coat"]
			if def.get("slot") not in Outfit.SLOTS or not def.has_all(parts):
				_err(where, "needs a slot and %s" % ", ".join(parts))


func _lint_assets() -> void:
	var data := DataLoader.load_dict(ASSETS_PATH)
	for problem in Assets.validate(data):
		_err("assets.json", problem)
	var market := DataLoader.load_dict(COMPANIES_PATH)
	for problem in Companies.validate(market):
		_err("companies.json", problem)
	for problem in Valuables.validate(DataLoader.load_dict(Valuables.PATH)):
		_err("valuables.json", problem)
	_lint_ties(data, market)
	var counts := PackedStringArray()
	for category in Assets.CATEGORIES:
		counts.append("%d %s" % [_array_or_empty(data.get(category)).size(), category])
	print("lint_content: checked assets (%s)" % ", ".join(counts))


# Jobs at the companies and the makers of cars are real ones.
func _lint_ties(assets: Dictionary, market: Dictionary) -> void:
	var career_ids := {}
	for c: Dictionary in _array_or_empty(DataLoader.load_dict(CAREERS_PATH).get("careers")):
		career_ids[c.get("id")] = true
	var car_makers := {}
	for def: Dictionary in _array_or_empty(market.get("companies")):
		if def.has("recalls"):
			car_makers[def["id"]] = true
		for job: Variant in _array_or_empty(def.get("jobs")):
			if not career_ids.has(job):
				_err("companies.json", "%s: unknown job '%s'" % [def["id"], job])
	for car: Dictionary in _array_or_empty(assets.get("cars")):
		if car.has("maker") and not car_makers.has(car["maker"]):
			_err("assets.json", "%s: '%s' makes no cars" % [car["id"], car["maker"]])


func _lint_prestige() -> void:
	var config := DataLoader.load_dict(CONFIG_PATH)
	for key: String in ["currency_name", "currency_one", "currency_short"]:
		if typeof(config.get(key)) != TYPE_STRING or String(config[key]).is_empty():
			_err("config.json", "missing %s" % key)
	var milestone_data := DataLoader.load_dict(MILESTONES_PATH)
	for problem in Milestones.validate(milestone_data):
		_err("milestones.json", problem)
	# career('x') comparisons must name real careers.
	var career_ids := {}
	for c: Variant in _array_or_empty(DataLoader.load_dict(CAREERS_PATH).get("careers")):
		if typeof(c) == TYPE_DICTIONARY:
			career_ids[(c as Dictionary).get("id")] = true
	var career_ref := RegEx.create_from_string("career\\(\\) == '([a-z_]+)'")
	for m: Variant in _array_or_empty(milestone_data.get("milestones")):
		_check_ailment_refs("milestones.json", JSON.stringify(m))
		for found in career_ref.search_all(JSON.stringify(m)):
			if not career_ids.has(found.get_string(1)):
				_err("milestones.json", "unknown career '%s'" % found.get_string(1))
	var tree_data := DataLoader.load_dict(SKILL_TREE_PATH)
	for problem in SkillTree.validate(tree_data):
		_err("skill_tree.json", problem)
	var tree := SkillTree.new()
	tree.set_data(tree_data)
	print("lint_content: checked %d milestones, %d skill nodes (%d points in total)" % [
		_array_or_empty(milestone_data.get("milestones")).size(),
		tree.node_ids().size(),
		tree.total_cost(),
	])


func _lint_traits() -> void:
	var defs := _array_or_empty(DataLoader.load_dict("res://data/traits.json").get("traits"))
	if defs.is_empty():
		_err("traits.json", "missing or empty 'traits'")
	for item: Variant in defs:
		if typeof(item) != TYPE_DICTIONARY:
			_err("traits.json", "trait is not an object")
			continue
		var t: Dictionary = item
		var bias: Dictionary = t.get("potential", {})
		for attr: String in bias:
			if attr not in LifeConst.ATTRIBUTES:
				_err("traits.json:%s" % t.get("id", "?"), "unknown attribute '%s'" % attr)
		if not ResourceLoader.exists(Icons.ART_DIR % t.get("icon", "")):
			_err("traits.json:%s" % t.get("id", "?"), "no picture for its icon")


func _lint_names() -> void:
	var data := DataLoader.load_dict("res://data/names.json")
	var first: Dictionary = data.get("first", {}) \
			if typeof(data.get("first")) == TYPE_DICTIONARY else {}
	if first.is_empty() or _array_or_empty(data.get("last")).is_empty():
		_err("names.json", "needs non-empty 'first' and 'last'")
		return
	for gender: String in first:
		if _array_or_empty(first[gender]).is_empty():
			_err("names.json", "no first names for '%s'" % gender)


## Country data, the name regions it uses, and country()/law() references in events.
func _lint_countries() -> void:
	var data := DataLoader.load_dict(COUNTRIES_PATH)
	for problem in Countries.validate(data):
		_err("countries.json", problem)
	var regions: Variant = DataLoader.load_dict(NAMES_PATH).get("regions", {})
	var region_map: Dictionary = regions if typeof(regions) == TYPE_DICTIONARY else {}
	var country_ids := {}
	for c: Variant in _array_or_empty(data.get("countries")):
		if typeof(c) != TYPE_DICTIONARY:
			continue
		var def: Dictionary = c
		country_ids[def.get("id")] = true
		var region := String(def.get("names", ""))
		if not region.is_empty() and not region_map.has(region):
			_err("countries.json", "%s: unknown name region '%s'" % [def.get("id"), region])
	for region: String in region_map:
		var pool: Variant = region_map[region]
		var pool_map: Dictionary = pool if typeof(pool) == TYPE_DICTIONARY else {}
		var first: Variant = pool_map.get("first", {})
		var first_map: Dictionary = first if typeof(first) == TYPE_DICTIONARY else {}
		for gender: String in ["female", "male"]:
			if _array_or_empty(first_map.get(gender)).is_empty():
				_err("names.json", "region %s: no %s first names" % [region, gender])
		if _array_or_empty(pool_map.get("last")).is_empty():
			_err("names.json", "region %s: no last names" % region)
	for problem in FamilyLooks.validate(DataLoader.load_dict(Looks.PATH), country_ids.keys()):
		_err("looks.json", problem)
	var country_ref := RegEx.create_from_string("country\\(\\) == '([a-z_]+)'")
	var law_ref := RegEx.create_from_string("law\\('([a-z_]+)'\\)")
	for file in DirAccess.get_files_at(EVENTS_DIR):
		if not file.ends_with(".json"):
			continue
		var text := FileAccess.get_file_as_string(EVENTS_DIR.path_join(file))
		for found in country_ref.search_all(text):
			if not country_ids.has(found.get_string(1)):
				_err(file, "unknown country '%s'" % found.get_string(1))
		for found in law_ref.search_all(text):
			if not Countries.DEFAULT_LAWS.has(found.get_string(1)):
				_err(file, "unknown law '%s'" % found.get_string(1))
	print("lint_content: checked %d countries, %d name regions" % [
		country_ids.size(),
		region_map.size(),
	])


func _mentions_any(text: String, needles: Array[String]) -> bool:
	return needles.any(func(n: String) -> bool: return n in text)


func _is_number(value: Variant) -> bool:
	return typeof(value) in [TYPE_INT, TYPE_FLOAT]


func _array_or_empty(value: Variant) -> Array:
	return value if typeof(value) == TYPE_ARRAY else []


func _err(where: String, msg: String) -> void:
	_errors.append("%s: %s" % [where, msg])


func _lint_crimes() -> void:
	var data := DataLoader.load_dict(CRIMES_PATH)
	for problem in Crimes.validate(data):
		_err("crimes.json", problem)
	var list: Array = data.get("crimes", [])
	print("lint_content: checked %d crimes" % list.size())


func _lint_ailments() -> void:
	var data := DataLoader.load_dict(AILMENTS_PATH)
	for problem in Ailments.validate(data):
		_err("ailments.json", problem)
	var list: Array = data.get("ailments", [])
	for def: Variant in list:
		if typeof(def) == TYPE_DICTIONARY:
			_ailment_ids[(def as Dictionary).get("id")] = true
			_treatment_ids[(def as Dictionary).get("id")] = _array_or_empty(
					(def as Dictionary).get("treatments")).map(
					func(t: Variant) -> String: return String((t as Dictionary).get("id")))
	print("lint_content: checked %d ailments" % list.size())


## has_ailment('x'), had_ailment('x') and cured('x') must name real ailments; the same for
## has_pet_kind('x') and hobby_level('x') / has_hobby('x').
func _check_ailment_refs(where: String, text: String) -> void:
	for found in _ailment_ref.search_all(text):
		if not _ailment_ids.has(found.get_string(1)):
			_err(where, "unknown ailment '%s'" % found.get_string(1))
	for found in _pet_ref.search_all(text):
		if not _pet_ids.has(found.get_string(1)):
			_err(where, "unknown pet kind '%s'" % found.get_string(1))
	for found in _hobby_ref.search_all(text):
		if not _hobby_ids.has(found.get_string(1)):
			_err(where, "unknown hobby '%s'" % found.get_string(1))
	for found in _platform_ref.search_all(text):
		if not _platform_ids.has(found.get_string(1)):
			_err(where, "unknown platform '%s'" % found.get_string(1))


func _lint_heist() -> void:
	var data := DataLoader.load_dict(HEIST_PATH)
	for problem in Heist.validate(data):
		_err("heist.json", problem)
	print("lint_content: checked %d heist steps" % _array_or_empty(data.get("steps")).size())


func _lint_dating() -> void:
	var data := DataLoader.load_dict(DATING_PATH)
	for problem in Dating.validate(data):
		_err("dating.json", problem)
	print("lint_content: checked %d date personalities"
			% _array_or_empty(data.get("personalities")).size())


func _lint_love() -> void:
	var love := Love.new()
	for path in LOVE_PATHS:
		love.load_file(path)
	for problem in Love.validate(love.data) + Nights.validate(love.data):
		_err("love.json, after_dark.json", problem)
	print("lint_content: checked %d dates and %d profiles" % [
			_array_or_empty(love.data.get("dates")).size(),
			_array_or_empty(love.data.get("profiles")).size()])


func _lint_quiz() -> void:
	var data := DataLoader.load_dict(QUIZ_PATH)
	for problem in Quiz.validate(data):
		_err("quiz.json", problem)
	print("lint_content: checked %d quiz questions" % _array_or_empty(data.get("questions")).size())


func _lint_ribbons() -> void:
	var data := DataLoader.load_dict(RIBBONS_PATH)
	for problem in Ribbons.validate(data):
		_err("ribbons.json", problem)
	_check_ailment_refs("ribbons.json", JSON.stringify(data))
	print("lint_content: checked %d ribbons" % _array_or_empty(data.get("ribbons")).size())


func _lint_gifts() -> void:
	for problem in Gifts.validate(DataLoader.load_dict(GIFTS_PATH)):
		_err("gifts.json", problem)
	for problem in GiftBox.validate(DataLoader.load_dict(GIFTS_PATH)):
		_err("gifts.json", problem)


func _lint_platforms() -> void:
	var data := DataLoader.load_dict(PLATFORMS_PATH)
	for problem in Social.validate(data):
		_err("platforms.json", problem)
	var list: Array = data.get("platforms", [])
	for def: Variant in list:
		if typeof(def) == TYPE_DICTIONARY:
			_platform_ids[(def as Dictionary).get("id")] = true
	for key: String in ["ideas", "extras", "trends"]:
		for def: Dictionary in _array_or_empty(data.get(key)):
			if not ResourceLoader.exists(Icons.ART_DIR % String(def.get("icon", ""))):
				_err("platforms.json", "%s %s: no picture '%s'" % [key, def.get("id"), def.get("icon")])
	print("lint_content: checked %d platforms and %d ideas"
			% [list.size(), _array_or_empty(data.get("ideas")).size()])


func _lint_pets() -> void:
	var data := DataLoader.load_dict(PETS_PATH)
	for problem in Pets.validate(data):
		_err("pets.json", problem)
	var list: Array = data.get("kinds", [])
	for def: Variant in list:
		if typeof(def) == TYPE_DICTIONARY:
			_pet_ids[(def as Dictionary).get("id")] = true
	print("lint_content: checked %d pet kinds" % list.size())


func _lint_hobbies() -> void:
	var data := DataLoader.load_dict(HOBBIES_PATH)
	var career_ids := {}
	for c: Variant in _array_or_empty(DataLoader.load_dict(CAREERS_PATH).get("careers")):
		if typeof(c) == TYPE_DICTIONARY:
			career_ids[(c as Dictionary).get("id")] = true
	for problem in Hobbies.validate(data, career_ids):
		_err("hobbies.json", problem)
	var list: Array = data.get("hobbies", [])
	for def: Variant in list:
		if typeof(def) == TYPE_DICTIONARY:
			_hobby_ids[(def as Dictionary).get("id")] = true
	print("lint_content: checked %d hobbies" % list.size())


func _lint_pastimes() -> void:
	var data := DataLoader.load_dict(Pastimes.PATH)
	var events := {}
	for def: Dictionary in _array_or_empty(DataLoader.load_dict(EVENTS_DIR + "/pastimes.json").get("events")):
		events[def.get("id")] = true
	var careers := {}
	for def: Dictionary in _array_or_empty(DataLoader.load_dict(CAREERS_PATH).get("careers")):
		careers[def.get("id")] = true
	for problem in Pastimes.validate(data, events, careers):
		_err("pastimes.json", problem)
	var prefixes := {"parties": "party:", "helping": "help:", "odd_jobs": "", "moods": "", "fortunes": ""}
	for list: String in prefixes:
		for def: Dictionary in _array_or_empty(data.get(list)):
			var prefix := String(prefixes[list])
			var picture := String(def.get("icon", "")) if prefix.is_empty() \
					else OptionSheets.picture_of(prefix + String(def.get("id")))
			if picture == Icons.ART_FALLBACK or not ResourceLoader.exists(Icons.ART_DIR % picture):
				_err("pastimes.json", "no picture for '%s'" % def.get("id"))
	var valuables := Valuables.new()
	valuables.load_file()
	for id: String in _array_or_empty(data.get("keepsakes")):
		if valuables.piece(id).is_empty():
			_err("pastimes.json", "unknown keepsake '%s'" % id)
	for text in _strings(data):
		var found := _era_words.search(text)
		if found != null:
			_err("pastimes.json", "'%s' is too modern (lives start from %d)"
					% [found.get_string(1), LifeGenerator.MIN_BIRTH_YEAR])
	print("lint_content: checked %d pastimes" % events.size())


func _lint_moments() -> void:
	var data := DataLoader.load_dict(BigMoments.PATH)
	for problem in BigMoments.validate(data):
		_err("moments.json", problem)
	var kinds: Dictionary = data.get("kinds", {})
	for kind: String in kinds:
		var def: Dictionary = kinds[kind]
		if def.has("art") and not ResourceLoader.exists(Icons.ART_DIR % String(def["art"])):
			_err("moments.json", "%s: no picture '%s'" % [kind, def["art"]])
		for answer: Dictionary in _array_or_empty(def.get("answers")):
			for outcome: Dictionary in [answer, answer.get("success", {}), answer.get("fail", {})]:
				_lint_effects("moments.json", outcome.get("effects", []), true)
	for text in _strings(data):
		var found := _era_words.search(text)
		if found != null:
			_err("moments.json", "'%s' is too modern (lives start from %d)"
					% [found.get_string(1), LifeGenerator.MIN_BIRTH_YEAR])
	print("lint_content: checked %d big moments" % kinds.size())


func _lint_outings() -> void:
	var data := DataLoader.load_dict(OUTINGS_PATH)
	for problem in Outings.validate(data):
		_err("outings.json", problem)
	var prefixes := {"places": "go:", "walks": "walk:", "books": "read:"}
	for list: String in prefixes:
		for def: Variant in _array_or_empty(data.get(list)):
			if typeof(def) != TYPE_DICTIONARY:
				continue
			var id := String((def as Dictionary).get("id"))
			if OptionSheets.picture_of(String(prefixes[list]) + id) == Icons.ART_FALLBACK:
				_err("outings.json", "no picture for '%s'" % id)
	print("lint_content: checked %d places to go" % _array_or_empty(data.get("places")).size())
