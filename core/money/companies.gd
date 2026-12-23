class_name Companies
extends RefCounted
## The made-up companies on the stock market and the index fund (companies.json): six known
## all over the world, and one from each part of it.
##
## Company: {"id", "name", "kind", "region"? (a local company), "price" (when it starts),
## "growth" and "stdev" (yearly, 0.05 = 5%), "sway" (how hard the economy and the whole market
## move it: 1 = like the fund), "dividend" (share of the price paid out a year),
## "half" (what it says when it lost half) and "bust" (when it's gone),
## "good" / "bad": [{"text", "min_year"?}], "boss": {"name", "pronoun": "her", "his" or "their",
## and their story (see STORY_KEYS)}, "jobs": careers there, "recalls"? (of a car maker): [{"text",
## "keep" (driving it), "risk"}]}.
## Story: {"title", "says" (the boss, about it), "parts": [three], "ask" (the fourth, which the
## owners vote on), "for", "against" (the answers), "good", "bad" (the endings)}. The ones of
## later bosses (next_stories) name them as {boss} and {company}.

const FUND := "index_fund"
const FALLBACK_REGION := "western_europe"
## One for each company on the market at once (seven, and mine from places I lived in), or more.
const NEXT_STORIES := 8
const STORY_KEYS: Array[String] = ["title", "says", "ask", "for", "against", "good", "bad"]

var fund: Dictionary = {}
var list: Array[Dictionary] = []
var regions: Array[Dictionary] = []
var next_stories: Array[Dictionary] = []
## What people say about a company they'd buy: {"says", "because" (of what I bought it), "right",
## "wrong" (how it turned out)}.
var tips: Array[Dictionary] = []


func load_file(path: String) -> void:
	set_data(DataLoader.load_dict(path))


func set_data(data: Dictionary) -> void:
	fund = data.get("fund", {})
	list.assign(data.get("companies", []))
	regions.assign(data.get("regions", []))
	next_stories.assign(data.get("next_stories", []))
	tips.assign(data.get("tips", []))


func is_ready() -> bool:
	return not list.is_empty() and not fund.is_empty()


## A company or the fund, or {}.
func get_def(id: String) -> Dictionary:
	if id == FUND:
		return fund
	for def in list:
		if def["id"] == id:
			return def
	return {}


func name_of(id: String) -> String:
	return TextFormat.line(String(get_def(id).get("name", id)))


## Ids of the companies sold all over the world, in the file's order.
func worldwide() -> Array[String]:
	return _ids_from("")


## Ids of a region's own companies.
func local(region: String) -> Array[String]:
	return _ids_from(region)


## The region a country is in: by its id, else by its pool of names.
func region_of(country: String, pool: String) -> String:
	for region in regions:
		if country in (region["countries"] as Array):
			return region["id"]
	for region in regions:
		if pool in (region["pools"] as Array):
			return region["id"]
	return FALLBACK_REGION


## "From Eastern Europe"
func region_title(id: String) -> String:
	for region in regions:
		if region["id"] == id:
			return TextFormat.line(String(region["from"]))
	return ""


## Problems in companies.json data, for the content linter.
static func validate(data: Dictionary) -> Array[String]:
	var errors: Array[String] = []
	var data_regions: Array = data.get("regions", [])
	var region_ids: Array[String] = []
	for region: Dictionary in data_regions:
		region_ids.append(String(region.get("id", "")))
		for key: String in ["id", "from", "pools", "countries"]:
			if not region.has(key):
				errors.append("region %s: missing %s" % [region.get("id", "?"), key])
	if FALLBACK_REGION not in region_ids:
		errors.append("regions: %s is needed" % FALLBACK_REGION)
	var defs: Array = data.get("companies", [])
	var with_company := {}
	var seen := {}
	var everything := defs.duplicate()
	everything.append(data.get("fund", {}))
	for def: Dictionary in everything:
		var id := String(def.get("id", "?"))
		if seen.has(id):
			errors.append("%s: duplicate id" % id)
		seen[id] = true
		for key: String in ["name", "kind"]:
			if String(def.get(key, "")).is_empty():
				errors.append("%s: missing %s" % [id, key])
		for key: String in ["price", "growth", "stdev", "sway", "dividend"]:
			if typeof(def.get(key)) not in [TYPE_INT, TYPE_FLOAT]:
				errors.append("%s: %s must be a number" % [id, key])
		if id == FUND:
			continue
		with_company[String(def.get("region", ""))] = true
		if (def.get("jobs", []) as Array).is_empty():
			errors.append("%s: needs jobs" % id)
		var recalls: Array = def.get("recalls", [])
		for recall: Dictionary in recalls:
			for key: String in ["text", "keep", "risk"]:
				if String(recall.get(key, "")).is_empty():
					errors.append("%s: a recall needs %s" % [id, key])
		var boss: Dictionary = def.get("boss", {})
		errors.append_array(_validate_story(id, boss))
		if String(boss.get("name", "")).is_empty() \
				or boss.get("pronoun", "") not in ["her", "his", "their"]:
			errors.append("%s: its boss needs a name and a pronoun" % id)
		for key: String in ["half", "bust"]:
			if String(def.get(key, "")).is_empty():
				errors.append("%s: missing %s" % [id, key])
		for mood: String in ["good", "bad"]:
			var stories: Array = def.get(mood, [])
			# Two, one of them for any year, so the same story never comes twice in a row.
			if stories.size() < 2 or not stories.any(
					func(s: Dictionary) -> bool: return not s.has("min_year")):
				errors.append("%s: needs two %s stories, one without min_year" % [id, mood])
	var later: Array = data.get("next_stories", [])
	if later.size() < NEXT_STORIES:
		errors.append("next_stories: needs %d" % NEXT_STORIES)
	for story: Dictionary in later:
		errors.append_array(_validate_story("next_stories", story))
	var said: Array = data.get("tips", [])
	if said.is_empty():
		errors.append("tips: needs some")
	for tip: Dictionary in said:
		for key: String in ["says", "because", "right", "wrong"]:
			if String(tip.get(key, "")).is_empty():
				errors.append("tips: one needs %s" % key)
	if not seen.has(FUND):
		errors.append("fund: its id must be %s" % FUND)
	for region in region_ids:
		if not with_company.has(region):
			errors.append("region %s: has no company" % region)
	return errors


static func _validate_story(where: String, story: Dictionary) -> Array[String]:
	var errors: Array[String] = []
	for key in STORY_KEYS:
		if String(story.get(key, "")).is_empty():
			errors.append("%s: its story %s needs %s" % [where, story.get("title", "?"), key])
	if (story.get("parts", []) as Array).size() != StockMarket.PARTS - 1:
		errors.append("%s: its story %s needs %d parts" % [where, story.get("title", "?"),
				StockMarket.PARTS - 1])
	return errors


func _ids_from(region: String) -> Array[String]:
	var ids: Array[String] = []
	for def in list:
		if String(def.get("region", "")) == region:
			ids.append(String(def["id"]))
	return ids
