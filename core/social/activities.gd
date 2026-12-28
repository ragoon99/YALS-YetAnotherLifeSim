class_name Activities
extends RefCounted
## Things the player can go do: meet people, date, adopt, commit crimes, see a doctor, work
## out, get surgery (see Clinic), hobbies (Hobbies) and social media (Social).
## In prison, the list is the prison actions and the infirmary.
## Each activity has options; do_option() returns the result text.
## Besides "id" and "label", an option may say what its picture card shows (see OptionSheets):
## "name" (shorter than the label, without the price and odds), "cost" (what I pay, 0 when free),
## "odds" (0-100), "fact" (a short line; the card then takes a whole row), "group" and
## "group_note" (the heading it goes under), "play" (a mini-game) and "short" (greyed out: I
## can't afford it; from the cost when it isn't given).

const MIN_DATING_AGE := 16
const ADULT_AGE := 18
const DATE_CHECK_DC := 35
## A criminal record makes dates warier.
const RECORD_DATE_PENALTY := 10
## Fame helps a little: +10 appeal at fame 100.
const FAME_DATE_DIVISOR := 10
## Only a way to the sheets of PetDesk: it has no options of its own.
const GET_PET := "getpet"


## [{"id", "label"}] activities available right now.
static func available(state: GameState) -> Array[Dictionary]:
	if state.legal.in_prison():
		var inside := Prison.available(state)
		inside.append_array(Addiction.activities(state))
		inside.append_array(Clinic.activities(state))
		if state.slots.enabled:
			inside.append({"id": "care", "label": TextFormat.line("Self care")})
		return inside
	var age := state.player.age
	var out := Addiction.activities(state)
	if state.slots.enabled:
		out.append({"id": "care", "label": TextFormat.line("Self care")})
	out.append_array(PlayTime.activities(state))
	if state.outing_data != null:
		out.append_array(state.outing_data.activities(state))
	out.append_array(Casino.activities(state))
	out.append_array(_pastimes(state, [Fortune.ID, Party.ID]))
	if age >= 5:
		out.append({"id": "meet", "label": TextFormat.line("Meet new people")})
	if age >= 16:
		var committed := not state.living(["partner", "spouse"]).is_empty()
		out.append({"id": "date",
				"label": TextFormat.line("Go on a secret date" if committed else "Go on a date")})
	if age >= 21:
		out.append({"id": "adopt", "label": TextFormat.line("Adopt a child (%s)")
				% TextFormat.money(Family.ADOPTION_COST)})
	if state.pet_data != null and not state.pet_data.kinds.is_empty():
		if state.pet_data.can_get_pet(state):
			out.append({"id": GET_PET, "label": TextFormat.line("Get a pet")})
		elif PetMoments.has_asker(state) and not PetMoments.has_asked(state):
			out.append({"id": GET_PET, "label": TextFormat.line("Ask for a pet")})
	out.append_array(_pastimes(state, [Volunteer.ID, OddJobs.ID]))
	if state.crimes != null and not state.crimes.available(state).is_empty():
		out.append({"id": "crime", "label": TextFormat.line("Crime")})
	out.append_array(Clinic.activities(state))
	if state.hobby_data != null and not state.hobby_data.defs.is_empty() and age >= 5:
		out.append({"id": "hobbies", "label": TextFormat.line("Hobbies")})
	if state.outing_data != null:
		out.append_array(state.outing_data.library(state))
	out.append_array(_pastimes(state, [QuietTime.ID, TimeCapsule.ID]))
	if state.social_data != null and state.social_data.has_any(state) \
			and age >= Social.MIN_AGE:
		out.append({"id": "social", "label": TextFormat.line("Social media")})
	return out


static func _pastimes(state: GameState, ids: Array[String]) -> Array[Dictionary]:
	return state.pastime_data.rows(state, ids) if state.pastime_data != null \
			else [] as Array[Dictionary]


## [{"id", "label"}] options for one activity.
static func options(state: GameState, activity_id: String) -> Array[Dictionary]:
	if activity_id == "prison:escape":
		return [
			{"id": activity_id, "label": TextFormat.line("Do it")},
			{"id": "minigame:escape:yard",
				"label": TextFormat.line("Sneak across the yard (play)"),
				"name": TextFormat.line("Sneak across the yard"), "play": true},
		]
	if activity_id.begins_with("prison:"):
		return [{"id": activity_id, "label": TextFormat.line("Do it")}]
	if Clinic.is_activity(activity_id):
		return Clinic.options(state, activity_id)
	if Addiction.is_activity(activity_id):
		return Addiction.options(state, activity_id)
	if PlayTime.is_activity(activity_id):
		return PlayTime.options(state, activity_id)
	if activity_id in Outings.ACTIVITIES:
		return state.outing_data.options(state, activity_id)
	if activity_id.get_slice(":", 0) in Pastimes.ACTIVITIES:
		return state.pastime_data.options(state, activity_id)
	match activity_id:
		"meet":
			return [{"id": "meet", "label": TextFormat.line("Strike up a conversation")}]
		"date":
			var dates: Array[Dictionary] = [
				{"id": "date_male", "label": TextFormat.line("Date a man")},
				{"id": "date_female", "label": TextFormat.line("Date a woman")},
			]
			if state.dating_data != null and state.dating_data.is_ready():
				dates.append({"id": "minigame:date:male",
						"label": TextFormat.line("Chat up a man (play)"),
						"name": TextFormat.line("Chat up a man"), "play": true})
				dates.append({"id": "minigame:date:female",
						"label": TextFormat.line("Chat up a woman (play)"),
						"name": TextFormat.line("Chat up a woman"), "play": true})
			return dates
		"adopt":
			if Family.can_adopt(state):
				return [{"id": "adopt", "label": TextFormat.line("Start the adoption"),
						"cost": Family.ADOPTION_COST}]
		"crime":
			return crime_options(state)
		"care":
			return Slots.care_options(state)
		"pets":
			return state.pet_data.options(state)
		"hobbies":
			return state.hobby_data.options(state)
		"social":
			return state.social_data.options(state)
	return []


## One option per crime the player is old enough for, with the odds of pulling it off.
static func crime_options(state: GameState) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for def in state.crimes.available(state):
		var odds := roundi(Crimes.success_chance(state, def) * 100)
		out.append({
			"id": "crime:" + String(def["id"]),
			"label": "%s (%d%%)" % [TextFormat.line(String(def["name"])), odds],
			"name": TextFormat.line(String(def["name"])),
			"odds": odds,
		})
	if state.heist_data != null and state.heist_data.is_ready():
		for def in state.crimes.available(state):
			if def.get("planner", false):
				out.append({"id": "minigame:heist:" + String(def["id"]),
						"label": TextFormat.line("%s, step by step (play)")
								% TextFormat.line(String(def["name"])),
						"name": TextFormat.line("%s, step by step")
								% TextFormat.line(String(def["name"])),
						"play": true})
	return out


## Short description shown above the options.
static func prompt(state: GameState, activity_id: String) -> String:
	if activity_id.begins_with("prison:"):
		return Prison.prompt(state, activity_id.trim_prefix("prison:"))
	if Clinic.is_activity(activity_id):
		return Clinic.prompt(state, activity_id)
	if Addiction.is_activity(activity_id):
		return Addiction.prompt(state, activity_id)
	if PlayTime.is_activity(activity_id):
		return PlayTime.prompt(state, activity_id)
	if activity_id in Outings.ACTIVITIES:
		return state.outing_data.prompt(state, activity_id)
	if activity_id in Pastimes.ACTIVITIES:
		return state.pastime_data.prompt(state, activity_id)
	match activity_id:
		"care":
			return Slots.care_prompt(state)
		"meet":
			return TextFormat.line("Somewhere out there is a person who will laugh at my jokes.")
		"date":
			if not state.living(["partner", "spouse"]).is_empty():
				return TextFormat.line("I'm already in a relationship. This would be an affair.")
			return TextFormat.line("Time to put myself out there.")
		"adopt":
			if not Family.can_adopt(state):
				return TextFormat.line("Adoption costs %s. I can't afford it yet.") \
						% TextFormat.money(Family.ADOPTION_COST)
			return TextFormat.line("There are kids out there who need a home.")
		"crime":
			if state.legal.heat >= 50:
				return TextFormat.line("The police already know my face.")
			return TextFormat.line("Crime pays, until it doesn't.")
		"pets":
			return state.pet_data.prompt(state)
		"hobbies":
			return state.hobby_data.prompt(state)
		"social":
			return state.social_data.prompt(state)
		Casino.ID:
			return TextFormat.line("I know the dealer's kids by name.") \
					if Casino.has_problem(state) \
					else TextFormat.line("The carpet is designed to keep me here.")
	return ""


static func do_option(state: GameState, people: People, option_id: String) -> String:
	if option_id.begins_with("crime:"):
		var text := state.crimes.commit(state, option_id.trim_prefix("crime:"))
		if option_id == "crime:drug_deal":
			Addiction.maybe_offer(state, Addiction.DEALING_OFFER)
		return text
	if option_id.begins_with("prison:"):
		return Prison.act(state, option_id.trim_prefix("prison:"))
	if option_id.begins_with("care:"):
		return Slots.do_care(state, option_id)
	if option_id.begins_with("health:"):
		return Clinic.do_option(state, option_id)
	if option_id.begins_with(Addiction.CLEAN_PREFIX):
		return Addiction.do_option(state, option_id)
	if option_id.get_slice(":", 0) in ["go", "walk", "read"]:
		return state.outing_data.do_option(state, people, option_id)
	if option_id.get_slice(":", 0) in PlayTime.PREFIXES:
		return PlayTime.do_option(state, people, option_id)
	if option_id.get_slice(":", 0) in Pastimes.PREFIXES:
		return state.pastime_data.do_option(state, people, option_id)
	if option_id.begins_with("pets:"):
		return state.pet_data.do_option(state, option_id)
	if option_id.begins_with("hobby:"):
		return state.hobby_data.do_option(state, option_id)
	if option_id.begins_with("social:"):
		return state.social_data.do_option(state, option_id)
	match option_id:
		"meet":
			return _meet(state, people)
		"date_male":
			return _date(state, people, "male")
		"date_female":
			return _date(state, people, "female")
		"adopt":
			return Family.adopt(state, people)
	push_error("Activities: unknown option " + option_id)
	return ""


## Someone the player's age, give or take a few years.
static func make_date(state: GameState, people: People, gender: String) -> LifeCharacter:
	var span := date_ages(state.player.age)
	var age := clampi(state.player.age + state.rng.randi_range(-4, 4), span.x, span.y)
	return people.make(state, gender, age)


## [min, max] age of someone the player can date. Teens date teens (16–17); adults date
## adults from "half your age plus seven" up to 8 years older (at least 18).
static func date_ages(player_age: int) -> Vector2i:
	if player_age < ADULT_AGE:
		return Vector2i(MIN_DATING_AGE, ADULT_AGE - 1)
	var low := maxi(ADULT_AGE, player_age / 2 + 7)
	return Vector2i(low, maxi(low, player_age + 8))


## A date that went well: a new partner, or an affair when already committed.
static func start_dating(state: GameState, date: LifeCharacter, closeness_bonus: int) -> String:
	var p := state.player
	var committed := Love.promised(state) != null
	var closeness := state.rng.randi_range(40, 55) + _impression(state) + closeness_bonus
	Love.pair(state, state.add_relation(Relationship.create(date, "partner", mini(closeness, 100), p.age)))
	p.add_stat("happiness", 6)
	if committed:
		return TextFormat.line("I started seeing %s behind my partner's back. " +
				"What could go wrong?") % date.first_name
	return TextFormat.line("I went out with %s and it clicked. We're officially together!") \
			% date.first_name


static func _meet(state: GameState, people: People) -> String:
	var p := state.player
	if not state.rng.chance(Attributes.check_chance(p.get_attr("charisma"), 25)):
		p.add_stat("happiness", -2)
		return TextFormat.line("I tried to make a friend. They pretended to get a phone call.")
	var friend := make_friend(state, people).person
	return TextFormat.line("I met %s, who is %d. We're friends now, apparently.") \
			% [friend.first_name, friend.age]


## A new friend about my age.
static func make_friend(state: GameState, people: People) -> Relationship:
	var p := state.player
	var spread := 2 if p.age < 18 else 8
	var age := maxi(5, p.age + state.rng.randi_range(-spread, spread))
	var friend := people.make(state, people.random_gender(state.rng), age)
	var closeness := state.rng.randi_range(30, 45) + _impression(state)
	Attributes.add_xp(p, "charisma", Bonuses.xp_multiplier(state.bonuses))
	return state.add_relation(Relationship.create(friend, "friend", closeness, p.age))


## Success uses the average of Charisma and Looks, plus a little fame. Dating while committed
## creates an affair. With Winning Smile it always goes well.
static func _date(state: GameState, people: People, gender: String) -> String:
	var p := state.player
	if not Perks.has(state, "winning_smile") \
			and not state.rng.chance(Attributes.check_chance(Dating.appeal(state), DATE_CHECK_DC)):
		p.add_stat("happiness", -4)
		return TextFormat.line("My date left during the appetizers. Rude, but efficient.")
	return start_dating(state, make_date(state, people, gender), 0)


# Starting closeness bonus: the "first_impression" skill plus the family's reputation.
static func _impression(state: GameState) -> int:
	return Bonuses.whole(state.bonuses, "first_impression") + state.dynasty.impression_bonus()
