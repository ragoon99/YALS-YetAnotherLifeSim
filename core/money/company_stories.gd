class_name CompanyStories
extends RefCounted
## What people see of the companies' bosses and their stories: a part a year, a vote for the
## owners in the last one, then a good or a bad ending and somebody new. The luck and the state
## are in StockMarket (see boss()), the texts in Companies.

const HOW := {"for": "risky", "against": "good", "": "plain"}


## A boss and the story so far, {} when nobody runs the company: {"company", "person":
## LifeCharacter (null for a first boss, who has a drawing), "name", "runs" ("Runs Blorp"),
## "story" ("Her story: The Button, part 4"), "since", "says", "title", "parts" (newest first):
## [{"age", "percent", "text"}], "next": [what comes, a note], "part" ("The Button, part 4")}.
static func view(state: GameState, assets: Assets, id: String) -> Dictionary:
	var stocks := state.finances.stocks
	var boss := stocks.boss(id)
	if boss.is_empty() or not stocks.is_trading(id):
		return {}
	var tale := _tale(assets, id, boss)
	var company := assets.companies.name_of(id)
	var person := _person(boss)
	var pronoun := String(tale.get("pronoun", "his" if boss.get("gender") == "male" else "her"))
	var many := pronoun == "their"
	var told: Array = boss["told"]
	var title := TextFormat.line(String(tale["title"]))
	var part := title
	if told.size() > StockMarket.PARTS:
		part = TextFormat.line("%s, the end") % title
	elif not told.is_empty():
		part = TextFormat.line("%s, part %d") % [title, told.size()]
	var parts: Array[Dictionary] = []
	for i in range(told.size() - 1, -1, -1):
		var age := state.player.age - (state.year - int(told[i]["year"]))
		parts.append({"age": age, "percent": int(told[i]["percent"]),
				"text": _part(tale, boss, company, i)})
	return {
		"company": id,
		"person": person,
		"name": person.full_name() if person != null else TextFormat.line(String(tale["name"])),
		"runs": (TextFormat.line("Run %s") if many else TextFormat.line("Runs %s")) % company,
		"story": {"her": TextFormat.line("Her story: %s"), "his": TextFormat.line("His story: %s"),
				"their": TextFormat.line("Their story: %s")}[pronoun] % part,
		"since": _since(state.year - int(boss["since"]), company, many),
		"says": _filled(tale["says"], boss, company),
		"title": title,
		"part": part,
		"parts": parts,
		"next": _next(told.size(), company, stocks.shares(id) > 0),
	}


## The log's line about a story of mine that just ended.
static func ending(state: GameState, assets: Assets, id: String) -> String:
	var boss := state.finances.stocks.boss(id)
	return _part(_tale(assets, id, boss), boss, assets.companies.name_of(id), StockMarket.PARTS)


## The owners' vote, as CompanyEvents.view gives it.
static func vote_view(state: GameState, assets: Assets, id: String) -> Dictionary:
	var stocks := state.finances.stocks
	var boss := stocks.boss(id)
	var tale := _tale(assets, id, boss)
	var company := assets.companies.name_of(id)
	var who := view(state, assets, id)
	var count := stocks.shares(id)
	var mine := TextFormat.line("My only share gets a vote.") if count == 1 \
			else TextFormat.line("My %s get a vote.") % Stocks.shares_text(count)
	return {
		"id": CompanyEvents.VOTE,
		"text": "%s %s" % [_filled(tale["ask"], boss, company), mine],
		"choices": [
			_choice("for", TextFormat.line(String(tale["for"])),
					TextFormat.line("%s could soar or crash next year") % company),
			_choice("against", TextFormat.line(String(tale["against"])),
					TextFormat.line("A calmer year for %s") % company),
			_choice("", TextFormat.line("Use the ballot as a coaster"),
					TextFormat.line("The others decide")),
		],
		"card": {
			"company": id,
			"mood": "good",
			"boss": who,
			"kicker": who["name"],
			"relation": who["part"],
		},
	}


## Votes. Returns EventEngine.resolve's result.
static func vote(state: GameState, id: String, choice_index: int) -> Dictionary:
	var mine := String(["for", "against", ""][choice_index])
	var decided := state.finances.stocks.vote(id, mine)
	var text := ""
	if mine == "for":
		text = TextFormat.line("I voted for it. The others followed me, which worries me.")
	elif mine == "against":
		text = TextFormat.line("I voted against it. The others were glad somebody said it.")
	elif decided == "for":
		text = TextFormat.line("My ballot has a ring on it now. The others voted for it.")
	else:
		text = TextFormat.line("My ballot has a ring on it now. The others voted against it.")
	state.log_entry(text)
	return {"text": text, "success": true, "rolled": false}


static func _choice(id: String, label: String, hint: String) -> Dictionary:
	return {"id": id, "label": label, "hint": {"text": hint, "mood": HOW[id]}}


static func _tale(assets: Assets, id: String, boss: Dictionary) -> Dictionary:
	var index := int(boss["story"])
	var later := assets.companies.next_stories
	return assets.companies.get_def(id)["boss"] if index == StockMarket.NAMED \
			else later[index % later.size()]  # one may be gone from the data since the save


# Part i of a story: three to read, the one to vote on, and the ending.
static func _part(tale: Dictionary, boss: Dictionary, company: String, index: int) -> String:
	if index > StockMarket.PARTS - 1:
		return _filled(tale["good" if boss["good"] else "bad"], boss, company)
	if index == StockMarket.PARTS - 1:
		return "%s %s" % [_filled(tale["ask"], boss, company),
				TextFormat.line("Owners get to vote.")]
	return _filled(tale["parts"][index], boss, company)


static func _filled(text: String, boss: Dictionary, company: String) -> String:
	return TextFormat.line(text).replace("{boss}", String(boss.get("first", ""))) \
			.replace("{company}", company)


# A boss who came later looks like anyone else: hair and clothes follow from id and name.
static func _person(boss: Dictionary) -> LifeCharacter:
	if not boss.has("first"):
		return null
	var c := LifeCharacter.new()
	c.id = int(boss["face"])
	c.first_name = boss["first"]
	c.last_name = boss["last"]
	c.gender = boss["gender"]
	c.age = 35 + int(boss["face"]) % 30
	return c


static func _since(years: int, company: String, many: bool) -> String:
	if years <= 0:
		return TextFormat.line("New at %s") % company
	if years == 1:
		return (TextFormat.line("Have run %s for a year") if many
				else TextFormat.line("Has run %s for a year")) % company
	return (TextFormat.line("Have run %s for %d years") if many
			else TextFormat.line("Has run %s for %d years")) % [company, years]


static func _next(told: int, company: String, mine: bool) -> Array[String]:
	if told > StockMarket.PARTS:
		return [TextFormat.line("A new boss comes next year"), TextFormat.line("With a new story")]
	if told == 0:
		return [TextFormat.line("Part 1 comes next year") if mine
				else TextFormat.line("The story starts when I own shares"),
				TextFormat.line("Owners hear it first")]
	return [TextFormat.line("Part %d comes next year") % (told + 1),
			TextFormat.line("It can end well or badly for %s") % company]
