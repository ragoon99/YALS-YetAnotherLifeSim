class_name StoryText
extends RefCounted
## Fills the placeholders of event text and the like from a life.

static var _amount_regex: RegEx = null


## Fills {first_name}, {name}, {age}, {year}, and with a target: {target}, {target_title},
## {target_name}, {target_age}, {target_gift} (their last gift to the player),
## {target_call} (what I call them: "Dad" or a first name), {target_partner} (their partner's first name) and {target_job} (their job title, "" if none).
## With career data loaded: {job_title}, {career}, {major}
## ("" when not applicable) and {top_careers} (the 3 best-fit careers).
## With asset data loaded: {home} (home name) and {car} (best car name), "" when none.
## Asset names start lowercase there, since event text uses them mid-sentence ("the {car}").
## {pet} and {pet_kind}: name and kind of the favorite pet ("" without pets).
## {followers}: the follower count, e.g. "12,345". {kept}: how full the shelf of keepsakes gets.
## {years_later}: since I met the target.
## The target as a word: {they} (she/he), {them} (her/him), {their}, {theirs}, {themself}, and
## {They}, {Their} at the start of a sentence.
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
		vars["target_call"] = target.call_name()
		vars["target_name"] = target.person.full_name()
		vars["target_age"] = target.person.age
		vars["target_gift"] = TextFormat.line(target.last_gift) if not target.last_gift.is_empty() else ""
		vars["target_partner"] = target.partner_name
		vars["target_job"] = NpcLife.job_title(state, target)
		_add_pronouns(target.person, vars)
		var years := p.age - target.met_age
		vars["years_later"] = TextFormat.line("A year later") if years <= 1 \
				else TextFormat.line("%d years later") % years
	TextFormat.note(text)
	var translated := TranslationServer.translate(text)
	if state.careers != null:
		_add_career_vars(state, translated, vars)
	if state.assets != null:
		var car := Money.best_car(state, state.assets)
		vars["home"] = ""
		if state.home != null:
			vars["home"] = _lower_first(state.assets.name_of("homes", state.home.def_id))
		vars["car"] = _lower_first(state.assets.name_of("cars", car.def_id)) if car != null else ""
	vars["kept"] = TextFormat.line("%d of %d") % [mini(state.leisure.keepsakes.size() + 1, GiftBox.ROOM),
			GiftBox.ROOM]
	vars["followers"] = TextFormat.count(state.fame.followers)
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
	return out if TextFormat.currency_symbol == "$" else out.replace("$", TextFormat.currency_symbol)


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
		var scaled := TextFormat.with_symbol(Countries.scale_money(state, value), "$")
		out += text.substr(last, m.get_start() - last) + scaled
		last = m.get_end()
	return out + text.substr(last)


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


static func _add_pronouns(person: LifeCharacter, vars: Dictionary) -> void:
	var her := person.gender == "female"
	vars["they"] = TextFormat.line("she" if her else "he")
	vars["them"] = TextFormat.line("her" if her else "him")
	vars["their"] = TextFormat.line("her#whose" if her else "his").get_slice("#", 0)
	vars["theirs"] = TextFormat.line("hers" if her else "his")
	vars["themself"] = TextFormat.line("herself" if her else "himself")
	vars["They"] = TextFormat.line("She" if her else "He")
	vars["Their"] = TextFormat.line("Her" if her else "His")


static func _lower_first(text: String) -> String:
	return text.left(1).to_lower() + text.substr(1)
