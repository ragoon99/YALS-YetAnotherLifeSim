class_name Assets
extends RefCounted
## Homes, cars, investments, luxury items, vacations, neighbourhoods and car mods (assets.json).

const CATEGORIES: Array[String] = [
	"homes", "cars", "investments", "items", "vacations", "hoods", "mods",
]
## Funds that must exist: some lives still hold them. "closed": true = can be sold, not bought.
const INVESTMENT_IDS: Array[String] = ["stocks", "crypto"]
const MAX_TIER := 4

var homes: Array[Dictionary] = []
var cars: Array[Dictionary] = []
var investments: Array[Dictionary] = []
var companies: Companies = Companies.new()  # the stock market (companies.json)
var valuables: Valuables = Valuables.new()  # things to collect (valuables.json)
var items: Array[Dictionary] = []
var vacations: Array[Dictionary] = []
var hoods: Array[Dictionary] = []
var mods: Array[Dictionary] = []

var _by_id: Dictionary = {}  # category -> {id -> def}


func _init() -> void:
	for category in CATEGORIES:
		_by_id[category] = {}


## A missing or malformed file leaves the lists empty (DataLoader reports the error).
func load_file(path: String) -> void:
	var data := DataLoader.load_dict(path)
	for category in CATEGORIES:
		var defs: Array = data.get(category, []) if typeof(data.get(category)) == TYPE_ARRAY else []
		for def: Dictionary in defs:
			add(category, def)


func add(category: String, def: Dictionary) -> void:
	assert(category in CATEGORIES, "unknown asset category " + category)
	_list(category).append(def)
	var index: Dictionary = _by_id[category]
	index[def["id"]] = def


func get_def(category: String, id: String) -> Dictionary:
	var index: Dictionary = _by_id.get(category, {})
	return index.get(id, {})


func home(id: String) -> Dictionary:
	return get_def("homes", id)


func car(id: String) -> Dictionary:
	return get_def("cars", id)


func investment(id: String) -> Dictionary:
	return get_def("investments", id)


func item(id: String) -> Dictionary:
	return get_def("items", id)


func vacation(id: String) -> Dictionary:
	return get_def("vacations", id)


func hood(id: String) -> Dictionary:
	return get_def("hoods", id)


func mod(id: String) -> Dictionary:
	return get_def("mods", id)


## Translated display name, or the id if the def is missing.
func name_of(category: String, id: String) -> String:
	return TextFormat.line(String(get_def(category, id).get("name", id)))


## Problems in assets.json data, as "<category>:<id>: <problem>" lines. Used by the linter.
static func validate(data: Dictionary) -> Array[String]:
	var errors: Array[String] = []
	for category in CATEGORIES:
		if typeof(data.get(category)) != TYPE_ARRAY or (data[category] as Array).is_empty():
			errors.append("%s: missing or empty list" % category)
			continue
		var ids := {}
		var defs: Array = data[category]
		for item_value: Variant in defs:
			if typeof(item_value) != TYPE_DICTIONARY:
				errors.append("%s: entry is not an object" % category)
				continue
			var def: Dictionary = item_value
			var id := String(def.get("id", "")) if typeof(def.get("id")) == TYPE_STRING else ""
			var where := "%s:%s" % [category, id if not id.is_empty() else "?"]
			if id.is_empty():
				errors.append(where + ": missing id")
			elif ids.has(id):
				errors.append(where + ": duplicate id")
			ids[id] = true
			for problem in _def_problems(category, def):
				errors.append("%s: %s" % [where, problem])
		if category == "investments":
			if not INVESTMENT_IDS.all(func(id: String) -> bool: return ids.has(id)):
				errors.append("investments: ids must include %s" % [INVESTMENT_IDS])
	return errors


static func _def_problems(category: String, def: Dictionary) -> Array[String]:
	var out: Array[String] = []
	if typeof(def.get("name")) != TYPE_STRING or String(def["name"]).is_empty():
		out.append("missing name")
	var required: Array[String] = []
	match category:
		"homes":
			required = ["price", "rent", "upkeep", "happiness"]
		"cars", "items", "vacations", "mods":
			required = ["price", "happiness"]
		"hoods":
			required = ["price", "growth", "happiness", "wear", "breakin", "insurance"]
		"investments":
			required = ["mean", "stdev"]
	if category == "items":
		required.append("resale")
	for key in required:
		if typeof(def.get(key)) not in [TYPE_INT, TYPE_FLOAT]:
			out.append("%s must be a number" % key)
	if not out.is_empty():
		return out
	if category in ["homes", "cars"]:
		if typeof(def.get("tier")) not in [TYPE_INT, TYPE_FLOAT] or int(def["tier"]) < 1 \
				or int(def["tier"]) > MAX_TIER:
			out.append("tier must be 1–%d" % MAX_TIER)
	if def.has("from_year") and typeof(def["from_year"]) not in [TYPE_INT, TYPE_FLOAT]:
		out.append("from_year must be a number")
	if def.has("price") and float(def["price"]) <= 0.0:
		out.append("price must be positive")
	match category:
		"homes":
			if float(def["rent"]) < 0.0 or float(def["upkeep"]) < 0.0:
				out.append("rent and upkeep can't be negative")
		"cars":
			if typeof(def.get("new")) != TYPE_BOOL:
				out.append("new must be true or false")
		"items":
			if float(def["resale"]) < 0.0 or float(def["resale"]) > 1.0:
				out.append("resale must be 0–1")
		"investments":
			if float(def["stdev"]) < 0.0:
				out.append("stdev can't be negative")
		"hoods":
			if typeof(def.get("blurb")) != TYPE_STRING or String(def["blurb"]).is_empty():
				out.append("missing blurb")
			if float(def["breakin"]) < 0.0 or float(def["breakin"]) > 1.0:
				out.append("breakin must be 0–1")
			if float(def["insurance"]) <= 0.0:
				out.append("insurance must be positive")
	return out


func _list(category: String) -> Array[Dictionary]:
	match category:
		"homes":
			return homes
		"cars":
			return cars
		"investments":
			return investments
		"items":
			return items
		"hoods":
			return hoods
		"mods":
			return mods
	return vacations
