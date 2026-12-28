class_name GameState
extends RefCounted
## Everything needed to resume a life. Serializes to a JSON-safe Dictionary.

## Grown-up themes with a switch in the settings: an event, ailment or crime can have a "topic".
const TOPICS: Array[String] = ["gambling", "drugs", "afterdark"]
const SAVE_VERSION := SavePreview.VERSION
const RECENT_PEOPLE_SIZE := 3
## Answered events kept to look back at.
const PAST_EVENTS_SIZE := 30
const UNKNOWN_YEAR := -1
## Oldest log lines are dropped past this many, so saves and the feed stay small.
const MAX_LOG_ENTRIES := 1500

var year: int = 2000
var player: LifeCharacter = LifeCharacter.new()
var rng: LifeRng = LifeRng.new()
## {"age", "text", "kind"?: "news"|"milestone"|"present"|"big", "changes"?} and what picture belongs to it:
## "person"? (id), "art"? (icon) and "thing"? (id of something from a shop).
var life_log: Array[Dictionary] = []
## The picture for whatever is logged while something is told: see log_with(). Not saved.
var log_about: Dictionary = {}
## Lines dropped from the front of life_log so far: the feed counts lines across drops.
var log_dropped: int = 0
## Sum of the basic stats at the start of each year (index = age), UNKNOWN_YEAR for years lived
## before this was kept. The difference between two years tells a good year from a hard one.
var year_marks: Array[int] = []
## Cap on life_log (0 = none, for the balance simulation, which reads whole lives).
var log_limit: int = MAX_LOG_ENTRIES
var seen_events: Dictionary = {}  # event id -> times seen
var event_last_age: Dictionary = {}  # event id -> player age when last seen
## Choice events waiting for the player: {"id": String, "target": int (person id, 0 = none),
## "company"?: the company it's about (see CompanyEvents), "piece"?: what's in the attic,
## "pastime"?: see Pastimes, "moment"?: see BigMoments}.
## Saved so an app kill loses nothing.
var pending_events: Array[Dictionary] = []
## The big things that happened as this year began (see BigMoments.tell). Not saved: what still has
## to be shown is in pending_events.
var moments: Array[Dictionary] = []
var relations: Array[Relationship] = []
## Person ids the player interacted with lately, newest first (People › Recent).
var recent_people: Array[int] = []
## Events already dealt with, newest last, as they were shown then: {"age", "text", "name" and
## "relation" (who it was about, or ""), "choice" ("" for a notice), "outcome", "tag", "good",
## "chips": [{"kind", "text"}]}.
var past_events: Array[Dictionary] = []
var next_person_id: int = 2  # 1 is the player
var education: Education = Education.new()
var job: Job = null  # null = no job
var retired: bool = false
var pension: int = 0  # yearly, from retirement
var debt: int = 0  # student debt, separate from money
## University and job applications made this year ("uni", "grad", "job:<career_id>"),
## so the player can't retry the same roll until next year.
var applications: Array[String] = []
var home: Home = null  # null = with parents or couch surfing (see FinanceSystem.living_situation)
var cars: Array[Car] = []
## Homes owned to rent out, apart from the one the player lives in.
var properties: Array[Home] = []
var finances: Finances = Finances.new()
## Skill tree effects for this life, copied from the profile at birth (see Bonuses).
## Empty in Pure Life.
var bonuses: Dictionary = {}
var pure_life: bool = false
## Ids of the clothes earned in any life (see EarnedClothes). The profile's own list, not saved here.
var earned_clothes: Array[String] = []
## How often I did what clothes are earned with: "cinema", "kitchen" (years), "guests" (the most at
## one party), "auction" (lots won) and "served" (sentences).
var tally: Dictionary = {}
## Milestones earned during this life: {"id", "rank", "name", "reward", "tier"}.
var milestones_this_life: Array[Dictionary] = []
var peak_net_worth: int = 0
## Where the player lives now (countries.json ids). The player's nationality is
## player.country. Empty in tests without country data.
var country: String = ""
var city: String = ""
## Heat, record, court case and prison time.
var legal: Legal = Legal.new()
## Ailments, addictions in recovery and fitness habits.
var health: Health = Health.new()
## Pets and hobby skills.
var leisure: Leisure = Leisure.new()
## Fame, followers and social media accounts.
var fame: Fame = Fame.new()
## Flings, nights out and what my partner doesn't know.
var love: LoveLife = LoveLife.new()
## Time-slot mode: seasons, slots and needs (off unless chosen for this life).
var slots: Slots = Slots.new()
## The family line: ancestors, generation and reputation.
var dynasty: Dynasty = Dynasty.new()
## The economy, shocks and headlines shown.
var world: World = World.new()
## Career of the latest job held (kept after quitting or retiring), for the family tree.
var last_career: String = ""
## Jobs ever started, and countries moved to (besides the birth country), for ribbons.
var jobs_held: int = 0
var countries_lived: Array[String] = []
## Ribbon ids earned by this life, set when it ends (see Ribbons).
var ribbons: Array[String] = []
## Career/major data for text placeholders. Runtime only (set by LifeSession), not saved.
var careers: Careers = null
## Asset catalog for text placeholders, conditions and net worth. Runtime only, not saved.
var assets: Assets = null
## Country data for factors, laws and names. Runtime only, not saved.
var countries: Countries = null
## Crime catalog for court and record rules. Runtime only, not saved.
var crimes: Crimes = null
## Ailment catalog for health rules and texts. Runtime only, not saved.
var ailments: Ailments = null
## Pet kinds and hobby definitions. Runtime only, not saved.
var pet_data: Pets = null
var hobby_data: Hobbies = null
## Places to go, walks and library books. Runtime only, not saved.
var outing_data: Outings = null
## Parties, volunteering, odd jobs, the diary... Runtime only, not saved.
var pastime_data: Pastimes = null
## Getting fired, a death, a promotion... Runtime only, not saved.
var moment_data: BigMoments = null
## Social media platforms and post styles. Runtime only, not saved.
var social_data: Social = null
## School clubs. Runtime only, not saved.
var school_data: School = null
## Workplace texts, moods and people rules. Runtime only, not saved.
var office_data: Office = null
## Gift items, likes and givers. Runtime only, not saved.
var gift_data: Gifts = null
## Exam quiz questions. Runtime only, not saved.
var quiz_data: Quiz = null
## Dating chat personalities and lines. Runtime only, not saved.
var dating_data: Dating = null
## Dates, nights in and out, flings. Runtime only, not saved.
var love_data: Love = null
## Heist planner steps. Runtime only, not saved.
var heist_data: Heist = null
## Themes (see TOPICS) switched off in the settings. Runtime only, not saved.
var hidden_topics: Array[String] = []
## World headlines and shocks. Runtime only, not saved.
var headline_data: Headlines = null
## Cards for what a perk did, until LifeSession shows them (see Perks.tell).
var perk_news: Array[Dictionary] = []


static func new_life(seed_value: int, birth_year: int) -> GameState:
	var s := GameState.new()
	s.rng = LifeRng.new(seed_value)
	s.year = birth_year
	return s


## True once the calendar has reached def's "from_year" (data that only exists from some year
## on: platforms, gadgets, investments...). Without one it has always been around.
func launched(def: Dictionary) -> bool:
	return year >= int(def.get("from_year", 0))


## False when def's "topic" (events, ailments, crimes) is switched off in the settings.
func shows(def: Dictionary) -> bool:
	return hidden_topics.is_empty() or String(def.get("topic", "")) not in hidden_topics


## Remembers the stats the current year starts with (once per year).
func mark_year() -> void:
	while year_marks.size() < player.age:
		year_marks.append(UNKNOWN_YEAR)
	if year_marks.size() == player.age:
		year_marks.append(_stat_sum())


## How much the basic stats changed during the year lived at age; 0 when not known.
func year_score(age: int) -> int:
	if age < 0 or age >= year_marks.size() or year_marks[age] == UNKNOWN_YEAR:
		return 0
	var end := year_marks[age + 1] if age + 1 < year_marks.size() else _stat_sum()
	return end - year_marks[age]


## kind "" is a line about my life; "news" is a world headline and "milestone" an award (both
## styled apart in the log).
func log_entry(text: String, kind: String = "", changes: Dictionary = {}) -> void:
	var entry := {"age": player.age, "text": text}
	if not kind.is_empty():
		entry["kind"] = kind
	if not changes.is_empty():
		entry["changes"] = changes
	if kind not in ["news", "milestone"]:
		entry.merge(log_about)
	life_log.append(entry)
	var extra := life_log.size() - log_limit
	if log_limit > 0 and extra > 0:
		life_log = life_log.slice(extra)
		log_dropped += extra


## Logs a line about somebody or something: "person", "art" and "thing" as in life_log.
func log_with(about: Dictionary, text: String, kind := "") -> void:
	var before := log_about
	log_about = about
	log_entry(text, kind)
	log_about = before


func take_person_id() -> int:
	next_person_id += 1
	return next_person_id - 1


func count(what: String) -> void:
	tally[what] = int(tally.get(what, 0)) + 1


func add_relation(r: Relationship) -> Relationship:
	relations.append(r)
	return r


func find_relation(person_id: int) -> Relationship:
	for r in relations:
		if r.person.id == person_id:
			return r
	return null


## Notes an interaction for the Recent section and the person's history.
func remember_interaction(r: Relationship, interaction_id: String, label: String,
		delta: int, text := "") -> void:
	r.remember(player.age, interaction_id, label, delta, text)
	recent_people.erase(r.person.id)
	recent_people.push_front(r.person.id)
	if recent_people.size() > RECENT_PEOPLE_SIZE:
		recent_people.resize(RECENT_PEOPLE_SIZE)


func remember_event(event: Dictionary) -> void:
	past_events.append(event)
	if past_events.size() > PAST_EVENTS_SIZE:
		past_events.pop_front()


## Living relations from recent_people, newest first.
func recent_relations() -> Array[Relationship]:
	var out: Array[Relationship] = []
	for id in recent_people:
		var r := find_relation(id)
		if r != null and r.is_alive():
			out.append(r)
	return out


## Sets died_at on relations that died since the last call.
func stamp_deaths() -> void:
	for r in relations:
		if not r.is_alive() and r.died_at == Relationship.NOT_DEAD:
			r.died_at = player.age


## Living relations, optionally only of the given kinds.
func living(kinds: Array[String] = []) -> Array[Relationship]:
	var out: Array[Relationship] = []
	for r in relations:
		if r.is_alive() and (kinds.is_empty() or r.kind in kinds):
			out.append(r)
	return out


func to_dict() -> Dictionary:
	return {
		"version": SAVE_VERSION,
		"year": year,
		"player": player.to_dict(),
		"rng": rng.to_dict(),
		"life_log": life_log.duplicate(true),
		"log_dropped": log_dropped,
		"year_marks": year_marks.duplicate(),
		"seen_events": seen_events.duplicate(),
		"event_last_age": event_last_age.duplicate(),
		"pending_events": pending_events.duplicate(true),
		"relations": relations.map(func(r: Relationship) -> Dictionary: return r.to_dict()),
		"recent_people": recent_people.duplicate(),
		"past_events": past_events.duplicate(true),
		"next_person_id": next_person_id,
		"education": education.to_dict(),
		"job": job.to_dict() if job != null else null,
		"retired": retired,
		"pension": pension,
		"debt": debt,
		"applications": applications.duplicate(),
		"home": home.to_dict() if home != null else null,
		"cars": cars.map(func(c: Car) -> Dictionary: return c.to_dict()),
		"properties": properties.map(func(h: Home) -> Dictionary: return h.to_dict()),
		"finances": finances.to_dict(),
		"bonuses": bonuses.duplicate(true),
		"pure_life": pure_life,
		"milestones_this_life": milestones_this_life.duplicate(true),
		"peak_net_worth": peak_net_worth,
		"country": country,
		"city": city,
		"legal": legal.to_dict(),
		"health": health.to_dict(),
		"leisure": leisure.to_dict(),
		"love": love.to_dict(),
		"fame": fame.to_dict(),
		"slots": slots.to_dict(),
		"dynasty": dynasty.to_dict(),
		"world": world.to_dict(),
		"last_career": last_career,
		"jobs_held": jobs_held,
		"tally": tally.duplicate(),
		"countries_lived": countries_lived.duplicate(),
		"ribbons": ribbons.duplicate(),
	}


static func from_dict(d: Dictionary) -> GameState:
	var s := GameState.new()
	s.year = int(d.get("year", 2000))
	s.player = LifeCharacter.from_dict(d.get("player", {}))
	s.rng = LifeRng.from_dict(d.get("rng", {}))
	var saved_log: Array = d.get("life_log", [])
	for e: Dictionary in saved_log:
		var entry := {"age": int(e.get("age", 0)), "text": String(e.get("text", ""))}
		if e.has("kind"):
			entry["kind"] = String(e["kind"])
		if e.has("changes"):
			var saved_changes: Dictionary = e["changes"]
			var changes := {}
			for key: String in saved_changes:
				changes[key] = int(saved_changes[key])
			entry["changes"] = changes
		if e.has("person"):
			entry["person"] = int(e["person"])
		for key: String in ["art", "thing", "title", "note"]:
			if e.has(key):
				entry[key] = String(e[key])
		if e.has("icons"):
			entry["icons"] = e["icons"]
		s.life_log.append(entry)
	s.log_dropped = int(d.get("log_dropped", 0))
	# Added without a save version bump: older saves start at the current year.
	var saved_marks: Array = d.get("year_marks", [])
	for mark: Variant in saved_marks:
		s.year_marks.append(int(mark))
	var extra := s.life_log.size() - MAX_LOG_ENTRIES
	if extra > 0:  # saved before the cap
		s.life_log = s.life_log.slice(extra)
		s.log_dropped += extra
	s.seen_events = DataLoader.int_values(d.get("seen_events", {}))
	s.event_last_age = DataLoader.int_values(d.get("event_last_age", {}))
	var saved_pending: Array = d.get("pending_events", [])
	for e: Dictionary in saved_pending:
		var pending := {"id": String(e.get("id", "")), "target": int(e.get("target", 0))}
		if e.has("company"):
			pending["company"] = String(e["company"])
		if e.has("piece"):
			pending["piece"] = String(e["piece"])
		if e.has("pastime"):
			pending["pastime"] = String(e["pastime"])
		if e.has("moment"):
			pending.merge({"moment": e["moment"], "with": int(e["with"]),
					"answers": (e["answers"] as Array).map(func(i: Variant) -> int: return int(i))})
		if e.has(SecondChance.KEY):
			pending[SecondChance.KEY] = int(e[SecondChance.KEY])
		s.pending_events.append(pending)
	var saved_relations: Array = d.get("relations", [])
	for r: Dictionary in saved_relations:
		s.relations.append(Relationship.from_dict(r))
	var saved_recent: Array = d.get("recent_people", [])
	for id: Variant in saved_recent:
		s.recent_people.append(int(id))
	var saved_past: Array = d.get("past_events", [])  # added without a save version bump
	for e: Dictionary in saved_past:
		s.past_events.append(_past_event_from(e))
	s.next_person_id = int(d.get("next_person_id", 2))
	s.education = Education.from_dict(d.get("education", {}))
	if typeof(d.get("job")) == TYPE_DICTIONARY:
		s.job = Job.from_dict(d["job"])
	s.retired = bool(d.get("retired", false))
	s.pension = int(d.get("pension", 0))
	s.debt = int(d.get("debt", 0))
	var saved_applications: Array = d.get("applications", [])
	for a: Variant in saved_applications:
		s.applications.append(String(a))
	if typeof(d.get("home")) == TYPE_DICTIONARY:
		s.home = Home.from_dict(d["home"])
	var saved_cars: Array = d.get("cars", [])
	for c: Dictionary in saved_cars:
		s.cars.append(Car.from_dict(c))
	var saved_properties: Array = d.get("properties", [])
	for h: Dictionary in saved_properties:
		s.properties.append(Home.from_dict(h))
	s.finances = Finances.from_dict(d.get("finances", {}))
	var saved_bonuses: Dictionary = d.get("bonuses", {})
	s.bonuses = saved_bonuses.duplicate(true)
	s.pure_life = bool(d.get("pure_life", false))
	var saved_milestones: Array = d.get("milestones_this_life", [])
	for m: Dictionary in saved_milestones:
		s.milestones_this_life.append({
			"id": String(m.get("id", "")),
			"rank": int(m.get("rank", 1)),
			"name": String(m.get("name", "")),
			"reward": int(m.get("reward", 0)),
			"tier": String(m.get("tier", "")),
		})
	s.peak_net_worth = int(d.get("peak_net_worth", 0))
	s.country = String(d.get("country", ""))
	s.city = String(d.get("city", ""))
	s.legal = Legal.from_dict(d.get("legal", {}))
	s.health = Health.from_dict(d.get("health", {}), s.player.age)
	s.leisure = Leisure.from_dict(d.get("leisure", {}))
	s.love = LoveLife.from_dict(d.get("love", {}))
	s.fame = Fame.from_dict(d.get("fame", {}))
	s.slots = Slots.from_dict(d.get("slots", {}))
	var saved_dynasty: Dictionary = d.get("dynasty", {})
	s.dynasty = Dynasty.from_dict(saved_dynasty)
	if not saved_dynasty.has("roots") and s.dynasty.generation == 1:
		s.dynasty.find_roots(s)
	s.world = World.from_dict(d.get("world", {}))
	s.last_career = String(d.get("last_career", ""))
	# Added without a save version bump: older saves simply start these at zero.
	s.jobs_held = int(d.get("jobs_held", 0))
	s.tally = DataLoader.int_values(d.get("tally", {}))
	var saved_countries: Array = d.get("countries_lived", [])
	for c: Variant in saved_countries:
		s.countries_lived.append(String(c))
	var saved_ribbons: Array = d.get("ribbons", [])
	for r: Variant in saved_ribbons:
		s.ribbons.append(String(r))
	if not (d.get("player", {}) as Dictionary).has("look"):  # from before people had looks
		FamilyLooks.fill(s)
	return s


func _stat_sum() -> int:
	var sum := 0
	for key in LifeConst.BASIC_STATS:
		sum += Attributes.value_of(player, key)
	return sum


static func _past_event_from(d: Dictionary) -> Dictionary:
	var chips: Array[Dictionary] = []
	var saved: Array = d.get("chips", [])
	for chip: Dictionary in saved:
		chips.append({"kind": String(chip.get("kind", "neutral")), "text": String(chip.get("text", ""))})
	var event := {"age": int(d.get("age", 0)), "good": bool(d.get("good", true)), "chips": chips}
	for key: String in ["text", "name", "relation", "choice", "outcome", "tag"]:
		event[key] = String(d.get(key, ""))
	return event
