class_name TextFormat
extends RefCounted
## Translates source strings and fills placeholders.

## Shown before amounts. Set from the player's country by LifeSession (and on emigration);
## money is one internal unit, so only the symbol changes.
static var currency_symbol := "$"
## When true, source strings without an English translation are collected in missing
## (test_localization.gd uses this to find text that tools/extract_strings.gd can't see).
static var track_missing := false
static var missing: Dictionary = {}

static var _amount_regex: RegEx = null


## Fills {first_name}, {name}, {age}, {year}, and with a target: {target}, {target_title},
## {target_name}, {target_age}, {target_gift} (their last gift to the player),
## {target_partner} (their partner's first name) and {target_job} (their job title, "" if none).
## With career data loaded: {job_title}, {career}, {major}
## ("" when not applicable) and {top_careers} (the 3 best-fit careers).
## With asset data loaded: {home} (home name) and {car} (best car name), "" when none.
## Asset names start lowercase there, since event text uses them mid-sentence ("the {car}").
## {pet} and {pet_kind}: name and kind of the favorite pet ("" without pets).
## {followers}: the follower count, e.g. "12,345".
static func format(state: GameState, text: String, target: Relationship = null) -> String:
	var p := state.player
	var vars := {
		"first_name": p.first_name,
		"last_name": p.last_name,
		"name": p.full_name(),
		"age": p.age,
		"year": state.year,
	}
	if target != null:
		vars["target"] = target.person.first_name
		vars["target_title"] = target.title().to_lower()
		vars["target_name"] = target.person.full_name()
		vars["target_age"] = target.person.age
		vars["target_gift"] = line(target.last_gift) if not target.last_gift.is_empty() else ""
		vars["target_partner"] = target.partner_name
		vars["target_job"] = NpcLife.job_title(state, target)
	_note(text)
	var translated := TranslationServer.translate(text)
	if state.careers != null:
		_add_career_vars(state, translated, vars)
	if state.assets != null:
		var car := Money.best_car(state, state.assets)
		vars["home"] = ""
		if state.home != null:
			vars["home"] = _lower_first(state.assets.name_of("homes", state.home.def_id))
		vars["car"] = _lower_first(state.assets.name_of("cars", car.def_id)) if car != null else ""
	vars["followers"] = count(state.fame.followers)
	var pet := state.leisure.favorite()
	vars["pet"] = String(pet.get("name", ""))
	vars["pet_kind"] = state.pet_data.kind_name(pet["kind"]) \
			if state.pet_data != null and not pet.is_empty() else ""
	if state.countries != null and not state.country.is_empty():
		vars["country"] = state.countries.short_name(state.country)
		vars["city"] = state.countries.city_name(state.country, state.city)
	var out := translated.format(vars)
	# Event text writes amounts as "$5,000" in the default economy; show them in local prices
	# and currency (money effects are scaled the same way, see Countries.scale_money).
	if state.countries != null and not state.country.is_empty():
		out = _local_amounts(state, out)
	return out if currency_symbol == "$" else out.replace("$", currency_symbol)


## Translates a code-side string; callers apply % formatting afterwards.
static func line(text: String) -> String:
	_note(text)
	return TranslationServer.translate(text)


## 1st, 2nd, 3rd, 4th... 11th, 12th, 13th, 21st.
static func ordinal(n: int) -> String:
	var suffix := "th"
	if n % 100 < 11 or n % 100 > 13:
		match n % 10:
			1:
				suffix = "st"
			2:
				suffix = "nd"
			3:
				suffix = "rd"
	return "%d%s" % [n, suffix]


## 1234567 -> "$1,234,567", -50 -> "-$50" (with the current currency_symbol).
static func money(amount: int) -> String:
	return _with_symbol(amount, currency_symbol)


## Short form for tight spaces, three digits at most: 950 -> "$950", 16812 -> "$16.8K",
## 106500 -> "$107K", 2400000 -> "$2.4M", -16812 -> "-$16.8K". Exact amounts stay in money().
static func money_short(amount: int) -> String:
	var size := absi(amount)
	if size < 1000:
		return money(amount)
	var suffixes: Array[String] = ["K", "M", "B"]
	var step := 0
	var value := _short_round(size / 1000.0)
	# 999,960 rounds to 1000K, so it moves up to 1M.
	while value >= 1000.0 and step < suffixes.size() - 1:
		step += 1
		value = _short_round(size / pow(1000.0, step + 1))
	var digits := ("%.1f" % value).trim_suffix(".0")
	return ("-" if amount < 0 else "") + currency_symbol + digits + suffixes[step]


## "Invest in the truck ($2,000)" without the price.
static func without_price(label: String) -> String:
	var at := label.rfind(" (")
	if at > 0 and label.ends_with(")") and label.substr(at).contains(currency_symbol):
		return label.left(at)
	return label


# One decimal below 100 (16.8), whole numbers above (107).
static func _short_round(value: float) -> float:
	return snappedf(value, 0.1) if value < 99.95 else roundf(value)


## 1234567 -> "1,234,567" (counts such as followers).
static func count(amount: int) -> String:
	return _with_symbol(amount, "")


## "the flu" -> "The flu" (String.capitalize() would title-case every word).
static func upper_first(text: String) -> String:
	return text.left(1).to_upper() + text.substr(1)


# "$5,000" -> the scaled amount with the local symbol. Decimals ("$9.4 million") are left
# alone, since they're figures of speech rather than amounts paid.
static func _local_amounts(state: GameState, text: String) -> String:
	if _amount_regex == null:
		_amount_regex = RegEx.create_from_string("\\$(\\d[\\d,]*)(?![.,]?\\d)")
	var out := ""
	var last := 0
	for m in _amount_regex.search_all(text):
		var value := m.get_string(1).replace(",", "").to_int()
		# Keeps "$" so the caller's symbol swap applies once.
		var scaled := _with_symbol(Countries.scale_money(state, value), "$")
		out += text.substr(last, m.get_start() - last) + scaled
		last = m.get_end()
	return out + text.substr(last)


static func _with_symbol(amount: int, symbol: String) -> String:
	var digits := str(absi(amount))
	var out := ""
	while digits.length() > 3:
		out = "," + digits.right(3) + out
		digits = digits.left(-3)
	return ("-" if amount < 0 else "") + symbol + digits + out


static func _add_career_vars(state: GameState, text: String, vars: Dictionary) -> void:
	var careers := state.careers
	var job := state.job
	vars["job_title"] = careers.title(job) if job != null else ""
	vars["career"] = careers.career_name(job.career_id) if job != null else ""
	var major := state.education.major
	vars["major"] = careers.major_name(major) if not major.is_empty() else ""
	# Ranking every career is only worth doing when the text asks for it.
	if "{top_careers}" in text:
		vars["top_careers"] = careers.top_career_names(state.player)


static func _lower_first(text: String) -> String:
	return text.left(1).to_lower() + text.substr(1)


static func _note(text: String) -> void:
	if not track_missing or text.is_empty():
		return
	var en := TranslationServer.get_translation_object("en")
	if en == null or en.get_message(text) == &"":
		missing[text] = true
