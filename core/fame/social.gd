class_name Social
extends RefCounted
## Social media (platforms.json): join apps, post one idea a year on each, go viral or cause a
## scandal, do one more thing a year (go live, answer fans...), take brand deals. Option ids start
## with "social:". SocialDesk runs the sheets, FameSystem the yearly changes.
##
## Platform: {"id", "name", "min_age", "from_year" (launch year; none = always there), "growth"
## (follower gain multiplier), "risk" (scandal multiplier), "blurb", "tagline", "prompt"}.
## Idea: {"id", "on" (its app) or "year" (from my own year, see facts()), "style", "icon", "trend"?,
## "min_age"?, "name", "good" and "bad" (what came of it)}.
## Style: {"id", "attr" or "stat" (checked), "dc", "gain", "viral", "scandal" (base chances),
## "min_age"?, "viral_texts", "scandal_texts"}.
## "trends": a topic a year, with better odds. "extras": EXTRAS. "comments": who writes what under a
## post, by how it went; "mine" by who they are to me.

const MIN_AGE := 13
## Followers gained by a good post: (BASE_GAIN + followers * GROWTH_RATE * saturation)
## * multipliers, where saturation = 1 / (1 + followers / SATURATION): big accounts grow by
## roughly a fixed amount per post rather than a share.
const BASE_GAIN := 60.0
const GROWTH_RATE := 0.2
const SATURATION := 100000.0
const POST_FAME := 1.0
const FAIL_LOSS := 0.02
const VIRAL_FAME := 8.0
const VIRAL_MULT := 10
## Scandals: share of followers lost, job performance lost, years without sponsors.
const SCANDAL_LOSS := 0.25
const SCANDAL_PERFORMANCE := -15
const SCANDAL_SPONSOR_YEARS := 2
const SPONSOR_MIN := 10000
## Yearly sponsorship income per follower (default economy).
const SPONSOR_RATE := 0.03
## Careers that bring fame with each level; fame helps get hired in them.
const FAME_CAREERS: Array[String] = ["actor", "musician", "pro_athlete", "politician", "journalist",
		"concert_pianist", "painter", "novelist", "chess_pro", "photographer"]
const HOBBY_WIN_FAME := 2.0
## Better odds, in percent: this year's topic, and what really happened to me.
const TREND_ODDS := 12
const YEAR_ODDS := 6
const MAX_ODDS := 95
## How many ideas an app offers from my year, and besides those.
const FROM_YEAR := 3
const ANY_YEAR := 4
## Ends the id of a post that picks its own idea, for the repeat pill.
const ANY := "any"
## Somebody I post about sees it.
const POST_CLOSENESS := 3
const EXTRAS: Array[String] = ["live", "friend", "reply", "old"]
const TOGETHER_CLOSENESS := 6
const LIVE_DC := 45
const LIVE_GAIN := 0.6
const REPLY_GAIN := 0.15
## After tidying up my old posts a scandal is half as likely, for some years.
const TIDY_YEARS := 3
const TIDY_RISK := 0.5
## What a "year" idea can be about, the news of the year first.
const FACTS: Array[String] = ["baby", "graduated", "promoted", "job", "home", "car", "fired", "left",
		"pet", "love", "birthday", "friend"]
const NEWS := {"graduated": "graduated", "promoted": "promoted", "fired": "fired",
		"laid_off": "fired", "left": "left", "dumped": "left",
		"divorced": "left", "gave_up": "left"}
const FRIENDLY := 40
const COMMENTS := 3
const COMMENT_AGE := 8

var platforms: Array[Dictionary] = []
var styles: Array[Dictionary] = []
var ideas: Array[Dictionary] = []
var trends: Array[Dictionary] = []
var extras: Array[Dictionary] = []
var comments: Dictionary = {}

var _by_id: Dictionary = {}


## A missing or malformed file leaves the lists empty (DataLoader reports the error).
func load_file(path: String) -> void:
	set_data(DataLoader.load_dict(path))


func set_data(data: Dictionary) -> void:
	platforms.clear()
	_by_id.clear()
	var list: Array = data.get("platforms", [])
	for def: Dictionary in list:
		platforms.append(def)
		_by_id[def["id"]] = def
	styles.assign(data.get("styles", []) as Array)
	ideas.assign(data.get("ideas", []) as Array)
	trends.assign(data.get("trends", []) as Array)
	extras.assign(data.get("extras", []) as Array)
	comments = data.get("comments", {})


func get_platform(id: String) -> Dictionary:
	return _by_id.get(id, {})


## True once some platform has launched by the current year, or the player is already on one.
func has_any(state: GameState) -> bool:
	if not state.fame.platforms.is_empty():
		return true
	for platform in platforms:
		if state.launched(platform):
			return true
	return false


func get_style(id: String) -> Dictionary:
	for s in styles:
		if s["id"] == id:
			return s
	return {}


## Hiring chance multiplier for a career: fame helps in show business and politics.
static func hire_factor(state: GameState, career_id: String) -> float:
	if career_id not in FAME_CAREERS:
		return 1.0
	return 1.0 + state.fame.level() / 200.0


static func post_chance(state: GameState, style: Dictionary) -> float:
	var p := state.player
	var value := p.get_stat(String(style["stat"])) if style.has("stat") \
			else p.get_attr(String(style.get("attr", "charisma")))
	return Attributes.check_chance(value, int(style.get("dc", 50)))


## "@wanjiru.o", without the @.
static func handle(state: GameState) -> String:
	var out := ""
	for part: String in state.player.first_name.to_lower():
		if part not in " '’-.":
			out += part
	return out + "." + state.player.last_name.left(1).to_lower()


## What everybody posts about this year: {"id", "icon", "text"}, never the same two years in a row.
func trend(state: GameState) -> Dictionary:
	return {} if trends.is_empty() else trends[posmod(state.year * 5 + 3, trends.size())]


## Something big that happened, for this year's ideas (see BigMoments.tell).
static func note(state: GameState, kind: String, person_id: int) -> void:
	if NEWS.has(kind):
		state.fame.happened[NEWS[kind]] = person_id


## What really happened to me this year, or is going on: FACTS -> person id (0 for nobody).
static func facts(state: GameState) -> Dictionary:
	var out := {}
	var age := state.player.age
	for kind: String in state.fame.happened:
		var ex := state.find_relation(int(state.fame.happened[kind]))
		if kind == "left" and ex != null and ex.kind in ["partner", "spouse"]:
			continue  # we're back together
		out[kind] = 0  # it's about me, not about them
	for r in state.living(["child"]):
		if r.person.age == 0:
			out["baby"] = r.person.id
	if state.job != null and state.job.started_age == age:
		out["job"] = 0
		out.erase("fired")
	if state.home != null and state.home.is_owned() and state.home.years_owned == 0:
		out["home"] = 0
	if state.cars.any(func(c: Car) -> bool: return c.years_owned == 0):
		out["car"] = 0
	if not state.leisure.favorite().is_empty():
		out["pet"] = 0
	for pair: Array in [["love", ["partner", "spouse"]], ["birthday", ["mother", "father"]],
			["friend", ["friend"]]]:
		var kinds: Array[String] = []
		kinds.assign(pair[1] as Array)
		var r := _closest(state.living(kinds))
		if r != null and r.closeness >= FRIENDLY:
			out[pair[0]] = r.person.id
	return out


static func _closest(people: Array[Relationship]) -> Relationship:
	var best: Relationship = null
	for r in people:
		if best == null or r.closeness > best.closeness:
			best = r
	return best


## What I could post on an app now: {"mine": [...], "any": [...]} of {"id", "name", "icon", "odds",
## "trending", "person"}. The same all year.
func ideas_for(state: GameState, platform_id: String) -> Dictionary:
	var mine: Array[Dictionary] = []
	var others: Array[Dictionary] = []
	var known := facts(state)
	var topic := String(trend(state).get("id", ""))
	for kind in FACTS:
		for idea in ideas:
			if known.has(kind) and idea.get("year", "") == kind and mine.size() < FROM_YEAR \
					and _is_old_enough(state, idea):
				mine.append(_offer(state, platform_id, idea, topic, int(known[kind])))
	for idea in ideas:
		if idea.get("on", "") == platform_id and _is_old_enough(state, idea):
			others.append(_offer(state, platform_id, idea, topic, 0))
	return {"mine": mine, "any": _some(others, hash("%s%d" % [platform_id, state.year]))}


# This year's topic, and others that change every year. Without the life's dice.
static func _some(offers: Array[Dictionary], dice_seed: int) -> Array[Dictionary]:
	var dice := RandomNumberGenerator.new()
	dice.seed = dice_seed
	var out: Array[Dictionary] = []
	var pool := offers.duplicate()
	for offer in offers:
		if offer["trending"]:
			out.append(offer)
			pool.erase(offer)
	while out.size() < ANY_YEAR and not pool.is_empty():
		out.append(pool.pop_at(dice.randi() % pool.size()))
	return out


func _offer(state: GameState, platform_id: String, idea: Dictionary, topic: String,
		person: int) -> Dictionary:
	var trending: bool = not topic.is_empty() and idea.get("trend", "") == topic
	var target := state.find_relation(person)
	return {
		"id": "social:post:%s:%s" % [platform_id, idea["id"]],
		"name": StoryText.format(state, idea["name"], target),
		"icon": Pets.art(state.leisure.favorite()) if idea.get("year", "") == "pet" else idea["icon"],
		"odds": odds(state, idea, trending),
		"trending": trending,
		"person": person,
	}


func odds(state: GameState, idea: Dictionary, trending: bool) -> int:
	var out := roundi(post_chance(state, get_style(idea["style"])) * 100)
	out += TREND_ODDS if trending else 0
	out += YEAR_ODDS if idea.has("year") else 0
	return mini(out, MAX_ODDS)


func _is_old_enough(state: GameState, idea: Dictionary) -> bool:
	return state.player.age >= maxi(int(idea.get("min_age", MIN_AGE)),
			int(get_style(idea["style"]).get("min_age", MIN_AGE)))


func get_idea(id: String) -> Dictionary:
	for idea in ideas:
		if idea["id"] == id:
			return idea
	return {}


func has_posted(state: GameState, platform_id: String) -> bool:
	return "post:" + platform_id in state.fame.used_this_year


## The extra I did this year, "" for none yet.
static func extra_done(state: GameState) -> String:
	for used in state.fame.used_this_year:
		if used.begins_with("do:"):
			return used.trim_prefix("do:")
	return ""


## The one more thing a year: [{"id", "name", "icon", "odds"? or "fact", "off"?}], [] without an app.
func extra_options(state: GameState) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if state.fame.platforms.is_empty():
		return out
	var done := extra_done(state)
	for extra in extras:
		var id := String(extra["id"])
		var option := {"id": "social:do:" + id, "name": TextFormat.line(String(extra["name"])),
				"icon": extra["icon"]}
		var off := not done.is_empty()
		match id:
			"live":
				option["odds"] = roundi(_live_chance(state) * 100)
			"friend":
				var pal := friend(state)
				option["fact"] = TextFormat.line("Nobody to ask") if pal == null \
						else "%s +%d" % [pal.person.first_name, TOGETHER_CLOSENESS]
				off = off or pal == null
			"reply":
				option["fact"] = TextFormat.line("A few followers")
			"old":
				option["fact"] = TextFormat.line("Before others do")
		if done == id:
			option.erase("odds")
			option["fact"] = TextFormat.line("Done this year")
		option["off"] = off
		option["label"] = option["name"]
		out.append(option)
	return out


## Who makes a post with me, or null.
static func friend(state: GameState) -> Relationship:
	return _closest(state.living(["friend"]))


static func _live_chance(state: GameState) -> float:
	return Attributes.check_chance(state.player.get_attr("charisma"), LIVE_DC)


## Apps I could join now.
func joinable(state: GameState) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for platform in platforms:
		if platform["id"] not in state.fame.platforms and state.launched(platform) \
				and state.player.age >= int(platform.get("min_age", MIN_AGE)):
			out.append(platform)
	return out


## Everything I can do right now, as [{"id", "label", "name", ...}].
func options(state: GameState) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for id in state.fame.platforms:
		var platform := get_platform(id)
		if platform.is_empty() or has_posted(state, id):
			continue
		var lists := ideas_for(state, id)
		for idea: Dictionary in (lists["mine"] as Array) + (lists["any"] as Array):
			idea["label"] = "%s: %s (%d%%)" % [TextFormat.line(String(platform["name"])), idea["name"],
					idea["odds"]]
			out.append(idea)
		var again := TextFormat.line("Post on %s") % TextFormat.line(String(platform["name"]))
		out.append({"id": "social:post:%s:%s" % [id, ANY], "label": again, "name": again})
	for option in extra_options(state):
		if not option["off"]:
			out.append(option)
	for platform in joinable(state):
		out.append({"id": "social:join:" + String(platform["id"]),
				"label": TextFormat.line("Join %s") % TextFormat.line(String(platform["name"])),
				"name": TextFormat.line(String(platform["name"]))})
	return out + account_options(state)


## Brand deals, and leaving.
static func account_options(state: GameState) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if state.fame.followers >= SPONSOR_MIN:
		out.append({"id": "social:sponsors", "label": TextFormat.line(
				"Stop taking brand deals" if state.fame.sponsored else "Take brand deals")})
	if not state.fame.platforms.is_empty():
		out.append({"id": "social:delete", "label": TextFormat.line("Delete all my accounts")})
	return out


func prompt(state: GameState) -> String:
	var fame := state.fame
	if fame.platforms.is_empty() and fame.followers == 0:
		return TextFormat.line("I'm not on social media. My friends describe me as 'mysterious'.")
	return TextFormat.line("Followers: %s. Fame: %s (%d/100).") % [
		TextFormat.count(fame.followers), TextFormat.line(fame.tier()), fame.level()]


func do_option(state: GameState, option_id: String) -> String:
	var parts := option_id.trim_prefix("social:").split(":")
	var fame := state.fame
	match parts[0]:
		"join":
			var platform := get_platform(parts[1])
			fame.platforms.append(parts[1])
			_cheer_once(state, "joined", 1)
			return TextFormat.line("I joined %s. %s") % [
				TextFormat.line(String(platform["name"])),
				TextFormat.line(String(platform.get("blurb", "")))]
		"post":
			return _post(state, parts[1], parts[2])
		"do":
			return _do_extra(state, parts[1])
		"sponsors":
			fame.sponsored = not fame.sponsored
			if fame.sponsored:
				return TextFormat.line("I'm open to brand deals. My integrity is negotiable.")
			return TextFormat.line(
					"No more brand deals. My integrity is back, and my rent is late.")
		"delete":
			fame.platforms.clear()
			_cheer_once(state, "left", 5)
			return TextFormat.line("I deleted every account. I've started noticing birds.")
	push_error("Social: unknown option " + option_id)
	return ""


# Joining and leaving feel good once a year.
static func _cheer_once(state: GameState, what: String, happiness: int) -> void:
	if what not in state.fame.used_this_year:
		state.fame.used_this_year.append(what)
		state.player.add_stat("happiness", happiness)


## A scandal: followers leave, sponsors run, work suffers. Returns nothing; texts come from
## the caller (posts and events).
static func scandal(state: GameState) -> void:
	var fame := state.fame
	fame.scandals += 1
	fame.last_scandal = state.player.age
	fame.add_followers(-roundi(fame.followers * SCANDAL_LOSS))
	# Everyone knows the name now, for the wrong reasons.
	fame.add_fame(3.0)
	state.player.add_stat("happiness", -10)
	if state.job != null:
		state.job.add_performance(SCANDAL_PERFORMANCE)


## Problems in platforms.json data, for the content linter.
static func validate(data: Dictionary) -> Array[String]:
	var problems: Array[String] = []
	var ids := {}
	var list: Array = data.get("platforms", [])
	if list.is_empty():
		problems.append("no platforms")
	for def: Dictionary in list:
		var id := String(def.get("id", ""))
		if id.is_empty() or ids.has(id):
			problems.append("missing or duplicate platform id '%s'" % id)
		ids[id] = true
		for key: String in ["name", "blurb", "tagline", "prompt"]:
			if String(def.get(key, "")).is_empty():
				problems.append("%s: missing %s" % [id, key])
		for key: String in ["growth", "risk"]:
			if float(def.get(key, -1.0)) < 0.0:
				problems.append("%s: %s must be >= 0" % [id, key])
		if def.has("from_year") and typeof(def["from_year"]) not in [TYPE_INT, TYPE_FLOAT]:
			problems.append("%s: from_year must be a number" % id)
	problems.append_array(_validate_styles(data))
	problems.append_array(_validate_ideas(data, ids.keys()))
	return problems


static func _validate_styles(data: Dictionary) -> Array[String]:
	var problems: Array[String] = []
	var style_list: Array = data.get("styles", [])
	if style_list.is_empty():
		problems.append("no post styles")
	for s: Dictionary in style_list:
		var id := String(s.get("id", "?"))
		if typeof(s.get("min_age", 0)) not in [TYPE_INT, TYPE_FLOAT]:
			problems.append("style %s: min_age must be a number" % id)
		for key: String in ["viral_texts", "scandal_texts"]:
			if (s.get(key, []) as Array).is_empty():
				problems.append("style %s: missing %s" % [id, key])
		if s.has("stat") == s.has("attr"):
			problems.append("style %s: needs exactly one of attr or stat" % id)
		elif s.has("stat") and String(s["stat"]) not in LifeConst.BASIC_STATS:
			problems.append("style %s: unknown stat '%s'" % [id, s["stat"]])
		elif s.has("attr") and String(s["attr"]) not in LifeConst.ATTRIBUTES:
			problems.append("style %s: unknown attribute '%s'" % [id, s["attr"]])
		if s.get("stat", "") == "looks" and int(s.get("min_age", 0)) < Attributes.ADULT_AGE:
			problems.append("style %s: photos to look good in are for adults" % id)
		for key: String in ["viral", "scandal"]:
			var value := float(s.get(key, -1.0))
			if value < 0.0 or value > 1.0:
				problems.append("style %s: %s must be 0–1" % [id, key])
	return problems


static func _validate_ideas(data: Dictionary, platform_ids: Array) -> Array[String]:
	var problems: Array[String] = []
	var style_ids := (data.get("styles", []) as Array).map(
			func(s: Dictionary) -> String: return s.get("id", ""))
	var topics := {}
	for topic: Dictionary in data.get("trends", []):
		topics[topic["id"]] = []
	var seen := {}
	var per_app := {}
	for idea: Dictionary in data.get("ideas", []):
		var id := String(idea.get("id", ""))
		if id.is_empty() or id == ANY or seen.has(id):
			problems.append("missing or duplicate idea id '%s'" % id)
		seen[id] = true
		if idea.has("on") == idea.has("year"):
			problems.append("idea %s: needs exactly one of on or year" % id)
		elif idea.has("on") and idea["on"] not in platform_ids:
			problems.append("idea %s: unknown app '%s'" % [id, idea["on"]])
		elif idea.has("year") and idea["year"] not in FACTS:
			problems.append("idea %s: unknown fact '%s'" % [id, idea["year"]])
		if idea.get("style", "") not in style_ids:
			problems.append("idea %s: unknown style '%s'" % [id, idea.get("style", "")])
		if idea.has("on"):
			per_app[idea["on"]] = int(per_app.get(idea["on"], 0)) + 1
			if "{target" in JSON.stringify(idea):
				problems.append("idea %s: is about nobody" % id)
		if idea.has("trend"):
			if topics.has(idea["trend"]):
				(topics[idea["trend"]] as Array).append(idea.get("on"))
			else:
				problems.append("idea %s: unknown topic '%s'" % [id, idea["trend"]])
		if String(idea.get("name", "")).is_empty() or String(idea.get("icon", "")).is_empty() \
				or (idea.get("good", []) as Array).is_empty() or (idea.get("bad", []) as Array).is_empty():
			problems.append("idea %s: needs name, icon, good and bad" % id)
	for app: String in platform_ids:
		if int(per_app.get(app, 0)) <= ANY_YEAR:
			problems.append("%s: too few ideas" % app)
		for topic: String in topics:
			if app not in (topics[topic] as Array):
				problems.append("%s: no idea about '%s'" % [app, topic])
	var extra_ids := (data.get("extras", []) as Array).map(
			func(e: Dictionary) -> String: return e.get("id", ""))
	if extra_ids != Array(EXTRAS):
		problems.append("extras must be %s" % [EXTRAS])
	var said: Dictionary = data.get("comments", {})
	for pool: String in ["good", "bad", "viral", "scandal", "work"]:
		if (said.get(pool, []) as Array).size() < 2:
			problems.append("comments: too few '%s'" % pool)
	return problems


func _post(state: GameState, platform_id: String, idea_id: String) -> String:
	var lists := ideas_for(state, platform_id)
	var offered: Array = (lists["mine"] as Array) + (lists["any"] as Array)
	var pick: Dictionary = {}
	for offer: Dictionary in offered:
		if idea_id == ANY and (pick.is_empty() or offer["odds"] > pick["odds"]) \
				or String(offer["id"]).get_slice(":", 3) == idea_id:
			pick = offer
	if pick.is_empty() or has_posted(state, platform_id):
		return ""
	var platform := get_platform(platform_id)
	var idea := get_idea(String(pick["id"]).get_slice(":", 3))
	var style := get_style(idea["style"])
	var target := state.find_relation(pick["person"])
	var fame := state.fame
	var rng := state.rng
	var p := state.player
	fame.used_this_year.append("post:" + platform_id)
	var growth := float(platform.get("growth", 1.0))
	var gain := _gain(state) * float(style.get("gain", 1.0)) * growth
	var good := rng.chance(int(pick["odds"]) / 100.0)
	var viral := false
	var texts: Array = idea["good" if good else "bad"]
	var text := StoryText.format(state, rng.pick(texts), target)
	if good:
		fame.add_followers(roundi(gain))
		fame.add_fame(POST_FAME * float(style.get("gain", 1.0)))
		p.add_stat("happiness", 2)
		viral = rng.chance(float(style.get("viral", 0.0)) * growth)
		if viral:
			fame.add_followers(roundi(gain) * VIRAL_MULT)
			fame.add_fame(VIRAL_FAME)
			fame.virals += 1
			p.add_stat("happiness", 5)
			text += "\n" + TextFormat.line(rng.pick(style["viral_texts"]))
	else:
		fame.add_followers(-roundi(fame.followers * FAIL_LOSS))
		p.add_stat("happiness", -2)
	if target != null and target.person.age >= COMMENT_AGE:  # a baby can't read
		target.add_closeness(POST_CLOSENESS if good else -POST_CLOSENESS)
	var risk := float(style.get("scandal", 0.0)) * float(platform.get("risk", 1.0))
	var in_trouble := rng.chance(risk * (TIDY_RISK if fame.has_tidied(p.age) else 1.0))
	if in_trouble:
		scandal(state)
		text += "\n" + TextFormat.line(rng.pick(style["scandal_texts"]))
	fame.last_post = _under_post(state, platform_id, idea, {"text": text, "good": good,
			"viral": viral, "scandal": in_trouble, "gain": roundi(gain), "person": pick["person"],
			"icon": pick["icon"]})
	return text


# Followers a good post brings, before the style and the app.
static func _gain(state: GameState) -> float:
	var fame := state.fame
	var saturation := 1.0 / (1.0 + fame.followers / SATURATION)
	return (BASE_GAIN + fame.followers * GROWTH_RATE * saturation) * (0.5 + state.rng.randf()) \
			* (1.0 + fame.level() / 100.0)


# The post as it looks afterwards: what happened, plus {"platform", "idea", "icon", "likes",
# "count", "comments": [{"by", "text", "person": id, 0 for a stranger}]}. Without the life's dice.
func _under_post(state: GameState, platform_id: String, idea: Dictionary, how: Dictionary) -> Dictionary:
	var dice := RandomNumberGenerator.new()
	dice.seed = hash("%s%s%d" % [platform_id, idea["id"], state.year])
	var likes := roundi(state.fame.followers * dice.randf_range(0.1, 0.25)) + int(how["gain"])
	if not how["good"]:
		likes = roundi(likes * 0.1)
	if how["viral"]:
		likes += int(how["gain"]) * VIRAL_MULT
	var said: Array[Dictionary] = []
	var know := _who_writes(state, int(how["person"]), dice)
	if know != null:
		var kind := "partner" if know.kind == "spouse" else know.kind
		var lines: Array = (comments["mine"] as Dictionary)[kind]
		said.append({"by": TextFormat.upper_first(know.call_name()), "person": know.person.id,
				"text": TextFormat.line(String(lines[dice.randi() % lines.size()]))})
	var pools: Array[String] = []
	if how["scandal"]:
		pools.append("scandal")
	if how["viral"]:
		pools.append("viral")
	if platform_id == "linkedout" and how["good"]:
		pools.append("work")
	while said.size() + pools.size() < COMMENTS:
		pools.append("good" if how["good"] else "bad")
	var names := {}
	for pool in pools:
		var list: Array = comments[pool]
		var start := dice.randi() % list.size()
		for i in list.size():
			var line: Dictionary = list[(start + i) % list.size()]
			if not names.has(line["by"]):
				names[line["by"]] = true
				said.append({"by": line["by"], "person": 0, "text": TextFormat.line(String(line["text"]))})
				break
	said = said.slice(0, COMMENTS)
	var out := {"platform": platform_id, "idea": idea["id"],
			"likes": maxi(likes, said.size()), "comments": said,
			"count": maxi(said.size(), roundi(likes / 60.0) + dice.randi_range(0, 9))}
	out.merge(how)
	return out


# Somebody close who comments, the one it's about if they can. Null for nobody.
func _who_writes(state: GameState, about: int, dice: RandomNumberGenerator) -> Relationship:
	var kinds: Dictionary = comments.get("mine", {})
	var near: Array[Relationship] = []
	for r in state.living():
		if (kinds.has(r.kind) or r.kind == "spouse") and r.person.age >= COMMENT_AGE \
				and r.closeness >= FRIENDLY:
			if r.person.id == about:
				return r
			near.append(r)
	return null if near.is_empty() else near[dice.randi() % near.size()]


func _do_extra(state: GameState, id: String) -> String:
	if not extra_done(state).is_empty() or state.fame.platforms.is_empty():
		return ""
	var fame := state.fame
	var p := state.player
	var target := friend(state) if id == "friend" else null
	if id == "friend" and target == null:
		return ""
	fame.used_this_year.append("do:" + id)
	var good := true
	match id:
		"live":
			good = state.rng.chance(_live_chance(state))
			if good:
				fame.add_followers(roundi(_gain(state) * LIVE_GAIN))
				fame.add_fame(POST_FAME)
			p.add_stat("happiness", 2 if good else -1)
		"friend":
			target.add_closeness(TOGETHER_CLOSENESS)
			p.add_stat("happiness", 1)
		"reply":
			fame.add_followers(roundi(_gain(state) * REPLY_GAIN))
			p.add_stat("happiness", 1)
		"old":
			fame.tidied_at = p.age
	for extra in extras:
		if extra["id"] == id:
			return StoryText.format(state, state.rng.pick(extra["good" if good else "bad"] as Array),
					target)
	return ""
