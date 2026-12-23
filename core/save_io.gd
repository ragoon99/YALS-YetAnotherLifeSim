class_name SaveIO
extends RefCounted
## Reads/writes GameState as versioned JSON. Older saves are upgraded by _migrate_step().

## Lives saved before countries existed were lived here (the default economy). Old ids:
## version 13 renames them (RENAMED_COUNTRIES).
const LEGACY_COUNTRY := "amerigo"
const LEGACY_CITY := "freedomville"
## v13: the made-up countries and cities became real ones (old id -> new id).
const RENAMED_COUNTRIES := {
	"amerigo": "us",
	"drizzlain": "gb",
	"baguettia": "fr",
	"teutonia": "de",
	"nordheim": "se",
	"costa_siesta": "mx",
	"carnavalia": "br",
	"neon_isles": "jp",
	"tiger_bay": "sg",
	"kangaria": "au",
	"maplestan": "ca",
	"borschtovia": "ru",
}
const RENAMED_CITIES := {
	"freedomville": "chicago",
	"port_hustle": "new_york",
	"lake_casserole": "cleveland",
	"sunbelt_springs": "phoenix",
	"londrizzle": "london",
	"muddleford": "manchester",
	"puddlesby": "glasgow",
	"croissy": "paris",
	"fromage_sur_mer": "marseille",
	"greveville": "lille",
	"punktlichburg": "berlin",
	"bratwursthausen": "leipzig",
	"autobahnstadt": "stuttgart",
	"hyggeby": "stockholm",
	"fjordvik": "gothenburg",
	"darkmonth": "umea",
	"ciudad_tardes": "mexico_city",
	"playa_manana": "cancun",
	"pueblo_hammock": "oaxaca",
	"rio_samba": "rio_de_janeiro",
	"sao_traffic": "sao_paulo",
	"praia_preguica": "salvador",
	"neo_shibuyama": "tokyo",
	"bullet_junction": "osaka",
	"quiet_cove": "kagoshima",
	"marina_glitter": "marina_bay",
	"hawker_heights": "tampines",
	"sydsun": "sydney",
	"melbrew": "melbourne",
	"outback_gap": "alice_springs",
	"toronta": "toronto",
	"poutineville": "montreal",
	"moosejaw_falls": "moose_jaw",
	"concretegrad": "moscow",
	"babushkovo": "yekaterinburg",
	"potato_oblast": "omsk",
}


static var _written: Dictionary[String, int] = {}  # path -> hash of the text last saved there


static func save(state: GameState, path: String) -> Error:
	return write_json(state.to_dict(), path)


## Writes data to a temp file then renames it, so a crash mid-write can't corrupt the file.
## The previous file is kept as backup_path(path), for read_json_or_backup().
static func write_json(data: Dictionary, path: String) -> Error:
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var tmp := path + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		return FileAccess.get_open_error()
	# full_precision keeps XP fractions exact, so a loaded life plays out like an unsaved one.
	var text := JSON.stringify(data, "\t", true, true)
	f.store_string(text)
	var write_err := f.get_error()
	f.close()
	if write_err != OK:
		DirAccess.remove_absolute(tmp)
		return write_err
	# Only a file that still parses becomes the backup, so a bad save can't replace a good one.
	if _is_intact(path):
		DirAccess.copy_absolute(path, backup_path(path))
	var err := DirAccess.rename_absolute(tmp, path)
	if err == OK:
		_written[path] = text.hash()
	return err


# Still the text saved last time, or else JSON that parses (slower).
static func _is_intact(path: String) -> bool:
	if not FileAccess.file_exists(path):
		return false
	if _written.has(path) and FileAccess.get_file_as_string(path).hash() == _written[path]:
		return true
	return read_json(path, true) != null


static func backup_path(path: String) -> String:
	return path + ".bak"


## True if the file or its backup exists.
static func exists(path: String) -> bool:
	return FileAccess.file_exists(path) or FileAccess.file_exists(backup_path(path))


## Removes the file and its backup.
static func delete(path: String) -> void:
	for p: String in [path, backup_path(path), path + ".tmp"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(p)


## Parsed JSON object from path, or null if the file is missing or not a JSON object.
## quiet skips the error for a corrupt file.
static func read_json(path: String, quiet: bool = false) -> Variant:
	if not FileAccess.file_exists(path):
		return null
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(path)) != OK \
			or typeof(json.data) != TYPE_DICTIONARY:
		if not quiet:
			push_error("SaveIO: corrupt file at %s (%s)" % [path, json.get_error_message()])
		return null
	return json.data


## Like read_json, but falls back to the backup when the file is missing or corrupt.
static func read_json_or_backup(path: String) -> Variant:
	var data: Variant = read_json(path, true)
	if data != null:
		return data
	data = read_json(backup_path(path), true)
	if data != null:
		push_warning("SaveIO: %s missing or corrupt, loaded the backup" % path)
	elif FileAccess.file_exists(path):
		push_error("SaveIO: corrupt file at %s and no usable backup" % path)
	return data


## Returns null if the file and its backup are missing or unreadable, or from a newer version.
static func load_state(path: String) -> GameState:
	var data: Variant = read_json_or_backup(path)
	if data == null:
		return null
	data = migrate(data)
	if data == null:
		return null
	return GameState.from_dict(data)


static func migrate(data: Dictionary) -> Variant:
	var v := int(data.get("version", 1))
	if v > GameState.SAVE_VERSION:
		push_error("SaveIO: save version %d is newer than game (%d)" % [v, GameState.SAVE_VERSION])
		return null
	while v < GameState.SAVE_VERSION:
		var upgraded: Variant = _migrate_step(v, data)
		if upgraded == null:
			push_error("SaveIO: no migration from version %d" % v)
			return null
		data = upgraded
		v += 1
		data["version"] = v
	return data


## Schooling implied by age alone: adults have a diploma (used for old saves and heirs).
static func education_for_age(age: int) -> Dictionary:
	var stage := ""
	var years := 0
	var degrees: Array[String] = []
	if age >= 18:
		degrees.append("high_school")
	elif age >= 12:
		stage = "secondary"
		years = age - 12
	elif age >= 5:
		stage = "primary"
		years = age - 5
	return {
		"stage": stage, "grades": 50, "major": "", "program": "",
		"years_in_stage": years, "degrees": degrees, "studied_this_year": false,
	}


## Upgrades data from from_version to from_version + 1. Add a case whenever
## GameState.SAVE_VERSION is bumped. Returns null if there is no migration.
static func _migrate_step(from_version: int, data: Dictionary) -> Variant:
	match from_version:
		1:
			# v2: pending events carry a target person; relationships were added.
			var pending: Array = data.get("pending_events", [])
			data["pending_events"] = pending.map(
					func(id: String) -> Dictionary: return {"id": id, "target": 0})
			data["relations"] = []
			return data
		2:
			# v3: education and careers. Schooling is inferred from age; adults get a diploma.
			var player: Dictionary = data.get("player", {})
			data["education"] = education_for_age(int(player.get("age", 0)))
			data["job"] = null
			data["retired"] = false
			data["pension"] = 0
			data["debt"] = 0
			data["applications"] = []
			return data
		3:
			# v4: money and assets. Nobody owns anything yet; the credit score starts fresh.
			data["home"] = null
			data["cars"] = []
			data["finances"] = {
				"credit_score": Finances.CREDIT_START, "missed_payments": 0, "investments": {},
				"items": [], "will": {}, "bankrupt_years": 0,
				"market": {"housing": Finances.MARKET_START},
			}
			return data
		4:
			# v5: prestige. Lives started before the skill tree have no bonuses.
			data["bonuses"] = {}
			data["pure_life"] = false
			data["milestones_this_life"] = []
			data["peak_net_worth"] = 0
			return data
		5:
			# v6: locations. Older lives took place in the default country, which has the
			# economy they were balanced for.
			data["country"] = LEGACY_COUNTRY
			data["city"] = LEGACY_CITY
			var player: Dictionary = data.get("player", {})
			player["country"] = LEGACY_COUNTRY
			data["player"] = player
			return data
		6:
			# v7: crime. Nobody has a record yet.
			data["legal"] = {}
			return data
		7:
			# v8: legacy. A life in progress is the first generation of its family.
			var player: Dictionary = data.get("player", {})
			data["dynasty"] = {"family_name": String(player.get("last_name", "")), "generation": 1}
			data["last_career"] = ""
			return data
		8:
			# v9: health. Everyone starts with a clean bill of health.
			data["health"] = {}
			return data
		9:
			# v10: pets and hobbies. Nobody has either yet.
			data["leisure"] = {}
			return data
		10:
			# v11: fame. Everyone starts out unknown.
			data["fame"] = {}
			return data
		11:
			# v12: time-slot mode. Existing lives keep yearly turns.
			data["slots"] = {}
			return data
		12:
			# v13: real countries and cities. Unknown ids are kept as they are.
			data["country"] = RENAMED_COUNTRIES.get(data.get("country", ""), data.get("country", ""))
			data["city"] = RENAMED_CITIES.get(data.get("city", ""), data.get("city", ""))
			var people: Array = [data.get("player", {})]
			for r: Dictionary in data.get("relations", []):
				people.append(r.get("person", {}))
			for person: Dictionary in people:
				if person.has("country"):
					person["country"] = RENAMED_COUNTRIES.get(person["country"], person["country"])
			var lived: Array = data.get("countries_lived", [])
			data["countries_lived"] = lived.map(
					func(c: Variant) -> Variant: return RENAMED_COUNTRIES.get(c, c))
			return data
		13:
			# v14: rental properties, and mortgages at a fixed rate. A mortgage in progress keeps
			# the rate today's credit score would get.
			data["properties"] = []
			var home: Variant = data.get("home")
			if typeof(home) == TYPE_DICTIONARY and int((home as Dictionary).get("mortgage", 0)) > 0:
				var finances: Dictionary = data.get("finances", {})
				var score := int(finances.get("credit_score", Finances.CREDIT_START))
				(home as Dictionary)["mortgage_rate"] = FinanceSystem.loan_rate(score)
			return data
		14:
			# v15: companies and shares. The market opens, and an index fund becomes shares,
			# once the life is loaded (Stocks.sync), as that needs the companies.
			(data.get("finances", {}) as Dictionary)["stocks"] = {}
			return data
		15:
			# v16: what I remember about my shares (StockMarket.from_dict fills in what's missing)
			# and cards about companies among the pending events.
			return data
		16:
			# v17: crypto is on the market. Coins join it, and money in MoonCoin becomes coins, once
			# the life is loaded (Stocks.sync).
			return data
	return null
