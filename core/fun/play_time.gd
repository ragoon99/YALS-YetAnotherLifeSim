class_name PlayTime
extends RefCounted
## Kid games, two afternoons a year: the playground, hide and seek, a lemonade stand and a tree
## fort. They're there while I'm a child, and the playground and the fort again with a child of
## my own. Activity ids "playground", "hide", "lemonade" and "fort"; option ids "play:…",
## "hide:…", "lemon:…" and "fort:…".

const ACTIVITIES: Array[String] = ["playground", "hide", "lemonade", "fort"]
const PREFIXES: Array[String] = ["play", "hide", "lemon", "fort"]
const AFTERNOONS := 2
const AFTERNOON := "afternoon"
const FORT_STEP := "fort_step"
## [from, to] age for each game; with a child of my own it's the child's age.
const AGES := {"playground": [4, 10], "hide": [4, 10], "lemonade": [7, 12], "fort": [7, 12]}
const PARENT_AGE := 18
const STEPS: Array[String] = ["Floor", "Walls", "Roof", "Flag"]
const BUILD: Array[String] = ["Build the floor", "Build the walls", "Build the roof", "Raise the flag"]
const HELP_BUILD: Array[String] = ["Help with the floor", "Help with the walls", "Help with the roof",
		"Hold the ladder for the flag"]
const XP := 2.0
const KID_CLOSENESS := 5
const FRIEND_CLOSENESS := 3
const FALL_CHANCE := 0.15
const FRIEND_CHANCE := 0.3
const HIDING := {"curtain": 0.35, "closet": 0.6, "bush": 0.75}
## A cup, in the default economy.
const CUPS := {"cheap": 6, "normal": 12, "luxury": 30}
const SUNNY_CHANCE := 0.6


static func activities(state: GameState) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var kid := my_kid(state)
	var age := state.player.age if kid == null else kid.person.age
	var mate := playmate(state)
	for id in ACTIVITIES:
		var ages: Array = AGES[id]
		if age < int(ages[0]) or age > int(ages[1]) \
				or (kid == null and state.player.age >= PARENT_AGE) \
				or (kid != null and id in ["hide", "lemonade"]) \
				or (id == "hide" and mate == null):
			continue
		var row := {"id": id, "label": title(state, id), "off": afternoons_left(state) <= 0,
				"group_note": afternoons_text(state)}
		if kid != null:
			row["group_title"] = TextFormat.line("With %s") % kid.person.first_name
		if id == "hide":
			row["note"] = TextFormat.line("with %s") % mate.person.first_name
		elif id == "fort":
			row["note"] = _fort_note(state, kid)
		out.append(row)
	return out


static func is_activity(activity_id: String) -> bool:
	return activity_id in ACTIVITIES


static func title(state: GameState, activity_id: String) -> String:
	match activity_id:
		"playground":
			return TextFormat.line("Playground")
		"hide":
			return TextFormat.line("Hide and seek")
		"lemonade":
			return TextFormat.line("Lemonade stand")
	return TextFormat.line("My tree fort") if state.player.age < PARENT_AGE \
			else TextFormat.line("Tree fort")


static func afternoons_left(state: GameState) -> int:
	return maxi(AFTERNOONS - state.leisure.used_this_year.count(AFTERNOON), 0)


static func afternoons_text(state: GameState) -> String:
	return TextFormat.line("%d of %d afternoons left") % [afternoons_left(state), AFTERNOONS]


## The youngest child of mine who's old enough to play, once I'm grown up; else null.
static func my_kid(state: GameState) -> Relationship:
	if state.player.age < PARENT_AGE:
		return null
	var best: Relationship = null
	var kinds: Array[String] = ["child"]
	for r in state.living(kinds):
		if r.person.age >= 4 and r.person.age <= 12 and not r.away \
				and (best == null or r.person.age < best.person.age):
			best = r
	return best


## Another child to play with: the sibling or friend I like best, or null.
static func playmate(state: GameState) -> Relationship:
	var best: Relationship = null
	var kinds: Array[String] = ["sibling", "friend", "classmate"]
	for r in state.living(kinds):
		if r.person.age >= 4 and r.person.age <= 14 and not r.away and not r.ill \
				and (best == null or r.closeness > best.closeness):
			best = r
	return best


## Steps built of my fort, or of my child's.
static func fort_steps(state: GameState) -> int:
	var kid := my_kid(state)
	return state.leisure.fort if kid == null \
			else int(state.leisure.kid_forts.get(str(kid.person.id), 0))


static func options(state: GameState, activity_id: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var kid := my_kid(state)
	match activity_id:
		"playground":
			if kid != null:
				var together := TextFormat.line("%s +%d · Happiness +2") % [kid.person.first_name,
						KID_CLOSENESS]
				out = [
					_option("play:slide", StoryText.format(state, "Take {target} down the slide", kid),
							together),
					_option("play:swing", StoryText.format(state, "Push {target} on the swing", kid),
							together),
					_option("play:climb", StoryText.format(state, "Climb after {target}", kid),
							together),
				]
			else:
				out = [
					_option("play:slide", TextFormat.line("Go down the big slide"),
							TextFormat.line("Willpower · Happiness +3")),
					_option("play:swing", TextFormat.line("Swing as high as I can"),
							TextFormat.line("Agility · I might fall off")),
					_option("play:climb", TextFormat.line("Climb with the other kids"),
							TextFormat.line("Endurance · I might make a friend")),
				]
		"hide":
			out = [
				_option("hide:curtain", TextFormat.line("Behind the curtain"),
						TextFormat.line("My shoes stick out")),
				_option("hide:closet", TextFormat.line("In the closet"),
						TextFormat.line("Dark, but clever")),
				_option("hide:bush", TextFormat.line("In the neighbor's bush"),
						TextFormat.line("Prickly · trains agility")),
			]
			for option in out:
				option["chance"] = roundi(float(HIDING[String(option["id"]).get_slice(":", 1)]) * 100)
		"lemonade":
			out = [
				_option("lemon:cheap", TextFormat.line("Cheap cups"),
						TextFormat.line("Sells out · Charisma")),
				_option("lemon:normal", TextFormat.line("Normal cups"),
						TextFormat.line("Depends on the weather")),
				_option("lemon:luxury", TextFormat.line("'Luxury' cups"),
						TextFormat.line("%s will buy at least one") % _best_customer(state)),
			]
			for option in out:
				option["price"] = TextFormat.money(cup(state, String(option["id"]).get_slice(":", 1)))
		"fort":
			var steps := fort_steps(state)
			if steps < STEPS.size():
				var done := FORT_STEP in state.leisure.used_this_year
				var build := _option("fort:build",
						TextFormat.line(BUILD[steps] if kid == null else HELP_BUILD[steps]),
						TextFormat.line("Done this year") if done
						else TextFormat.line("Creativity · this year's step"))
				build["off"] = done
				out.append(build)
			if steps > 0:
				var guest := kid if kid != null else playmate(state)
				if guest != null:
					out.append(_option("fort:meet", TextFormat.line("Have a club meeting"),
							TextFormat.line("With %s · closer friends") % guest.person.first_name)
							if kid == null else _option("fort:meet",
							StoryText.format(state, "Visit {target}'s club", kid),
							TextFormat.line("%s +%d · Happiness +2") % [kid.person.first_name,
							KID_CLOSENESS]))
	if afternoons_left(state) <= 0:
		for option in out:
			option["off"] = true
	return out


static func prompt(state: GameState, activity_id: String) -> String:
	var kid := my_kid(state)
	if afternoons_left(state) <= 0:
		return TextFormat.line("It's getting dark, and someone is calling my name. Next year.") \
				if kid == null else StoryText.format(state,
				"It's getting dark, and I'm the one calling {target} home. Next year.", kid)
	match activity_id:
		"playground":
			return TextFormat.line("The slide is hot and the line is long.") if kid == null \
					else StoryText.format(state,
					"{target} is already at the top of something. I have the bags.", kid)
		"hide":
			return StoryText.format(state, "{target} counts to twenty, and skips eleven.",
					playmate(state))
		"lemonade":
			return TextFormat.line("Mom's lemons, my profit.") \
					if not state.living(["mother"] as Array[String]).is_empty() \
					else TextFormat.line("Someone else's lemons, my profit.")
	return TextFormat.line("No grown-ups. Someone may bring snacks.") if kid == null \
			else TextFormat.line("One grown-up allowed, if I know the password.")


static func do_option(state: GameState, people: People, option_id: String) -> String:
	if afternoons_left(state) <= 0:
		return ""
	state.leisure.used_this_year.append(AFTERNOON)
	var what := option_id.get_slice(":", 1)
	match option_id.get_slice(":", 0):
		"play":
			return _play(state, people, what)
		"hide":
			return _hide(state, what)
		"lemon":
			return _sell(state, what)
		"fort":
			return _build(state) if what == "build" else _meeting(state)
	push_error("PlayTime: unknown option " + option_id)
	return ""


## The price of one cup.
static func cup(state: GameState, kind: String) -> int:
	return maxi(Countries.scale_money(state, int(CUPS[kind])), 1)


static func _option(id: String, name: String, fact: String) -> Dictionary:
	return {"id": id, "name": name, "label": name, "fact": fact}


static func _fort_note(state: GameState, kid: Relationship) -> String:
	var steps := fort_steps(state)
	if kid != null and steps == 0 and state.leisure.fort > 0:
		return TextFormat.line("like mine was")
	if steps >= STEPS.size():
		return TextFormat.line("finished")
	return TextFormat.line("%d of %d built") % [steps, STEPS.size()]


static func _train(state: GameState, attr: String) -> void:
	Attributes.add_xp(state.player, attr, XP * Bonuses.xp_multiplier(state.bonuses))


static func _play(state: GameState, people: People, what: String) -> String:
	var p := state.player
	var kid := my_kid(state)
	if kid != null:
		p.add_stat("happiness", 2)
		kid.add_closeness(KID_CLOSENESS)
		var texts := {
			"slide": "I got stuck halfway down the slide. {target} fetched other children to look.",
			"swing": "{target} wanted to go higher. So did I. A mother asked me to give someone else a turn.",
			"climb": "{target} climbed to the top and waved. I climbed to the middle and called it the top.",
		}
		return StoryText.format(state, String(texts[what]), kid)
	match what:
		"slide":
			_train(state, "willpower")
			p.add_stat("happiness", 3)
			return TextFormat.line("The slide was hot. I went down it eleven times, because I'm brave and don't learn.")
		"swing":
			_train(state, "agility")
			if state.rng.chance(FALL_CHANCE):
				p.add_stat("health", -3)
				return TextFormat.line("I swung so high that I left. The landing was in the sandbox, mostly.")
			p.add_stat("happiness", 3)
			return TextFormat.line("At the very top I could see our house, and someone waving me home. I didn't see that.")
	_train(state, "endurance")
	if state.rng.chance(FRIEND_CHANCE):
		var friend := Activities.make_friend(state, people)
		return TextFormat.line("At the top of the climbing frame sat %s. There was room for two, so now we're friends.") \
				% friend.person.first_name
	p.add_stat("happiness", 2)
	return TextFormat.line("We climbed until somebody cried. It wasn't me this time.")


static func _hide(state: GameState, where: String) -> String:
	var mate := playmate(state)
	mate.add_closeness(FRIEND_CLOSENESS)
	if where == "bush":
		_train(state, "agility")
	if not state.rng.chance(float(HIDING[where])):
		state.player.add_stat("happiness", 1)
		var found := {
			"curtain": "{target} said hello to my shoes. I said hello back, which gave it away.",
			"closet": "I sneezed in a fur coat. {target} opened the door and said 'bless you'.",
			"bush": "The neighbor's dog found me first and told {target} everything.",
		}
		return StoryText.format(state, String(found[where]), mate)
	state.player.add_stat("happiness", 4)
	return StoryText.format(state,
			"{target} gave up after an hour. I stayed hidden a little longer, to be sure I'd won.", mate)


static func _sell(state: GameState, kind: String) -> String:
	_train(state, "charisma")
	var p := state.player
	var sold := state.rng.randi_range(12, 18)
	var text := "I sold %d cups before lunch. One man bought two and used the second to wash his hands."
	if kind == "normal":
		sold = state.rng.randi_range(10, 15)
		text = "The sun was on my side: I sold %d cups. It should ask for a share."
		if not state.rng.chance(SUNNY_CHANCE):
			sold = state.rng.randi_range(2, 4)
			text = "It rained. I sold %d cups, and each was fuller than when I poured it."
	elif kind == "luxury":
		sold = state.rng.randi_range(2, 6)
		text = "I sold %d luxury cups. They have an umbrella and a story about my grandmother."
	p.money += sold * cup(state, kind)
	p.add_stat("happiness", 3 if sold > 4 else 1)
	return TextFormat.line(text) % sold


static func _best_customer(state: GameState) -> String:
	for kind: String in ["father", "mother", "grandfather", "grandmother"]:
		var kinds: Array[String] = [kind]
		for r in state.living(kinds):
			return r.person.first_name
	return TextFormat.line("The neighbor")


static func _build(state: GameState) -> String:
	var step := fort_steps(state)
	state.leisure.used_this_year.append(FORT_STEP)
	var kid := my_kid(state)
	if kid == null:
		state.leisure.fort = step + 1
	else:
		state.leisure.kid_forts[str(kid.person.id)] = step + 1
		kid.add_closeness(KID_CLOSENESS)
	_train(state, "creativity")
	state.player.add_stat("happiness", 3)
	if kid != null:
		var ours: Array[String] = [
			"{target} and I put up the floor. I measured twice. {target} jumped on it once, which counts as a test.",
			"The walls are up. {target} left a gap for a window, and one for arguments.",
			"I held the roof and {target} held the nails. We both still have all our fingers.",
			"{target} raised the flag. I was told the password, and that it changes tomorrow.",
		]
		return StoryText.format(state, ours[step], kid)
	var texts: Array[String] = [
		"The floor is up. It leans a little toward the house, like it's listening.",
		"The fort has walls now, and one window by accident.",
		"The roof is on. It keeps out the rain, except when it rains.",
		"The flag is up and the fort is finished. The password is a secret, mostly from me.",
	]
	return TextFormat.line(texts[step])


static func _meeting(state: GameState) -> String:
	var kid := my_kid(state)
	var guest := kid if kid != null else playmate(state)
	guest.add_closeness(KID_CLOSENESS)
	state.player.add_stat("happiness", 2)
	if kid != null:
		return StoryText.format(state,
				"I crouched through a whole meeting of {target}'s club. I was voted in as a guest. I brought the snacks.",
				kid)
	return StoryText.format(state,
			"{target} and I held a meeting. We voted on snacks. Snacks won, two to nothing.", guest)
