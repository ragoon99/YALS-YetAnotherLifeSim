class_name Social
extends RefCounted
## Social media (platforms.json): join platforms, post in a style once a year per platform,
## go viral or cause a scandal, take brand deals. Option ids start with "social:".
## Yearly fame changes are in FameSystem.
##
## Platform: {"id", "name", "min_age", "from_year" (launch year; none = always there), "growth"
## (follower gain multiplier), "risk" (scandal multiplier), "blurb"}.
## Style: {"id", "label", "min_age" (optional), "attr" or "stat" (checked), "dc", "gain",
## "viral", "scandal" (base chances), "success", "fail", "viral_text", "scandal_text"}.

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

var platforms: Array[Dictionary] = []
var styles: Array[Dictionary] = []

var _by_id: Dictionary = {}


## A missing or malformed file leaves the lists empty (DataLoader reports the error).
func load_file(path: String) -> void:
	set_data(DataLoader.load_dict(path))


func set_data(data: Dictionary) -> void:
	platforms.clear()
	styles.clear()
	_by_id.clear()
	var list: Array = data.get("platforms", [])
	for def: Dictionary in list:
		platforms.append(def)
		_by_id[def["id"]] = def
	var style_list: Array = data.get("styles", [])
	for s: Dictionary in style_list:
		styles.append(s)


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


## [{"id", "label"}] options for the Social media activity.
func options(state: GameState) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var fame := state.fame
	for id in fame.platforms:
		var platform := get_platform(id)
		if platform.is_empty() or "post:" + id in fame.used_this_year:
			continue
		for style in styles:
			if state.player.age < int(style.get("min_age", MIN_AGE)):
				continue
			out.append({
				"id": "social:post:%s:%s" % [id, style["id"]],
				"label": "%s: %s (%d%%)" % [TextFormat.line(String(platform["name"])),
					TextFormat.line(String(style["label"])),
					roundi(post_chance(state, style) * 100)],
				"name": TextFormat.line(String(style["label"])),
				"odds": roundi(post_chance(state, style) * 100),
				"group": TextFormat.line(String(platform["name"])),
			})
	for platform in platforms:
		var id := String(platform["id"])
		if id not in fame.platforms and state.launched(platform) \
				and state.player.age >= int(platform.get("min_age", MIN_AGE)):
			out.append({"id": "social:join:" + id,
				"label": TextFormat.line("Join %s") % TextFormat.line(String(platform["name"])),
				"name": TextFormat.line(String(platform["name"])),
				"group": TextFormat.line("Join")})
	if fame.followers >= SPONSOR_MIN:
		out.append({"id": "social:sponsors", "label": TextFormat.line(
				"Stop taking brand deals" if fame.sponsored else "Take brand deals"),
				"group": TextFormat.line("My accounts")})
	if not fame.platforms.is_empty():
		out.append({"id": "social:delete", "label": TextFormat.line("Delete all my accounts"),
				"group": TextFormat.line("My accounts")})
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
			state.player.add_stat("happiness", 1)
			return TextFormat.line("I joined %s. %s") % [
				TextFormat.line(String(platform["name"])),
				TextFormat.line(String(platform.get("blurb", "")))]
		"post":
			return _post(state, parts[1], parts[2])
		"sponsors":
			fame.sponsored = not fame.sponsored
			if fame.sponsored:
				return TextFormat.line("I'm open to brand deals. My integrity is negotiable.")
			return TextFormat.line(
					"No more brand deals. My integrity is back, and my rent is late.")
		"delete":
			fame.platforms.clear()
			state.player.add_stat("happiness", 5)
			return TextFormat.line("I deleted every account. I've started noticing birds.")
	push_error("Social: unknown option " + option_id)
	return ""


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
		for key: String in ["name", "blurb"]:
			if String(def.get(key, "")).is_empty():
				problems.append("%s: missing %s" % [id, key])
		for key: String in ["growth", "risk"]:
			if float(def.get(key, -1.0)) < 0.0:
				problems.append("%s: %s must be >= 0" % [id, key])
		if def.has("from_year") and typeof(def["from_year"]) not in [TYPE_INT, TYPE_FLOAT]:
			problems.append("%s: from_year must be a number" % id)
	var style_list: Array = data.get("styles", [])
	if style_list.is_empty():
		problems.append("no post styles")
	for s: Dictionary in style_list:
		var id := String(s.get("id", "?"))
		if typeof(s.get("min_age", 0)) not in [TYPE_INT, TYPE_FLOAT]:
			problems.append("style %s: min_age must be a number" % id)
		for key: String in ["label", "success", "fail", "viral_text", "scandal_text"]:
			if String(s.get(key, "")).is_empty():
				problems.append("style %s: missing %s" % [id, key])
		if s.has("stat") == s.has("attr"):
			problems.append("style %s: needs exactly one of attr or stat" % id)
		elif s.has("stat") and String(s["stat"]) not in LifeConst.BASIC_STATS:
			problems.append("style %s: unknown stat '%s'" % [id, s["stat"]])
		elif s.has("attr") and String(s["attr"]) not in LifeConst.ATTRIBUTES:
			problems.append("style %s: unknown attribute '%s'" % [id, s["attr"]])
		for key: String in ["viral", "scandal"]:
			var value := float(s.get(key, -1.0))
			if value < 0.0 or value > 1.0:
				problems.append("style %s: %s must be 0–1" % [id, key])
	return problems


func _post(state: GameState, platform_id: String, style_id: String) -> String:
	var platform := get_platform(platform_id)
	var style := get_style(style_id)
	var fame := state.fame
	var rng := state.rng
	var p := state.player
	fame.used_this_year.append("post:" + platform_id)
	var growth := float(platform.get("growth", 1.0))
	var text := ""
	var saturation := 1.0 / (1.0 + fame.followers / SATURATION)
	var gain := (BASE_GAIN + fame.followers * GROWTH_RATE * saturation) \
			* float(style.get("gain", 1.0)) * growth * (0.5 + rng.randf()) \
			* (1.0 + fame.level() / 100.0)
	if rng.chance(post_chance(state, style)):
		fame.add_followers(roundi(gain))
		fame.add_fame(POST_FAME * float(style.get("gain", 1.0)))
		p.add_stat("happiness", 2)
		text = TextFormat.line(String(style["success"]))
		if rng.chance(float(style.get("viral", 0.0)) * growth):
			fame.add_followers(roundi(gain) * VIRAL_MULT)
			fame.add_fame(VIRAL_FAME)
			fame.virals += 1
			p.add_stat("happiness", 5)
			text += "\n" + TextFormat.line(String(style["viral_text"]))
	else:
		fame.add_followers(-roundi(fame.followers * FAIL_LOSS))
		p.add_stat("happiness", -2)
		text = TextFormat.line(String(style["fail"]))
	if rng.chance(float(style.get("scandal", 0.0)) * float(platform.get("risk", 1.0))):
		scandal(state)
		text += "\n" + TextFormat.line(String(style["scandal_text"]))
	return text
