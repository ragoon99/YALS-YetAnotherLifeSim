class_name Relationship
extends RefCounted
## The player's link to another person, with the person embedded.

const FAMILY: Array[String] = [
	"mother", "father", "grandmother", "grandfather", "sibling", "child", "grandchild",
]
const ROMANTIC: Array[String] = ["partner", "spouse", "affair"]
## Everybody with a spark (see Love).
const LOVERS: Array[String] = ["partner", "spouse", "affair", "casual", "fling"]
const HISTORY_SIZE := 5
const NOT_DEAD := -1
const UNKNOWN_DEATH := -2
## player_gift_age before the player's first gift, money_asked_age before they first asked.
const NEVER := -100
## usual_happiness before I changed how happy they are.
const NOT_CHANGED := -1

var person: LifeCharacter
# mother, father, grandmother, grandfather, sibling, child, friend, partner, spouse,
# affair, ex, classmate, teacher, rival, grandchild, boss, coworker, casual, fling, stranger
# (somebody from one night, who is only here while a card is about them)
var kind: String = ""
var closeness: int = 50
var met_age: int = 0  # player's age when they met
var interactions_this_year: int = 0
## Player's age when this person died; NOT_DEAD while alive, UNKNOWN_DEATH for old saves.
var died_at: int = NOT_DEAD
## Newest first: [{"age": player age, "id": interaction id, "label": its untranslated label,
## "delta": closeness change, "text": what happened, as shown then ("" in older saves)}].
var history: Array[Dictionary] = []
## Gifts: what this person likes (gifts.json like id), whether the player found out,
## the player's age at their last gift to this person, and the last item they gave the player
## (untranslated; "" after a cash gift).
var likes: String = ""
var likes_known: bool = false
var player_gift_age: int = NEVER
var last_gift: String = ""
## The player's age when they last asked this person for money.
var money_asked_age: int = NEVER
## Set once the player's inheritance from this person (if any) was paid.
var estate_settled: bool = false
## Their own life (see NpcLife): career id ("" = none) and 1-based level, retired, partner's
## first name ("" = single), married, number of kids, living far away, seriously ill.
## life_seeded is false until NpcLife fills these in for the person's age.
var career: String = ""
var career_level: int = 0
var retired: bool = false
var partner_name: String = ""
var married: bool = false
var kids: int = 0
var away: bool = false
var ill: bool = false
var life_seeded: bool = false
## At work (see Crew): this year's mood (data/office.json id), whether it's news from their own
## life, and what they remember ("grudge", "owes_me"...).
var mood: String = ""
var mood_fresh: bool = false
var marks: Array[String] = []
## How their tips about shares turned out (see StockTips).
var tips_right: int = 0
var tips_wrong: int = 0
## What I did to their happiness (see Kindness): how happy they are without me, what already
## counted this year and how much happier that made them.
var usual_happiness: int = NOT_CHANGED
var kind_acts: Array[String] = []
var happiness_from_me: int = 0
## Love (see Love): how much we still want to, Love.NO_SPARK before it was lit; my age when we got
## together; dates and nights this year and years in a row without one; whether I found out what
## makes them feel loved; whether we live together.
var spark: int = -1
var together_age: int = NEVER
var dates: int = 0
var nights: int = 0
var dull_years: int = 0
var love_known: bool = false
var moved_in: bool = false
## Something casual: "" before we talked about it, "only" (only us) or "open".
var rules: String = ""
## Where somebody is from ("From the bar"), untranslated, and whether we have a child together
## without being a couple.
var from_where: String = ""
var coparent: bool = false


static func create(p: LifeCharacter, relation_kind: String, start_closeness: int,
		player_age: int) -> Relationship:
	var r := Relationship.new()
	r.person = p
	r.kind = relation_kind
	r.closeness = clampi(start_closeness, 0, 100)
	r.met_age = player_age
	return r


func add_closeness(delta: int) -> void:
	closeness = clampi(closeness + delta, 0, 100)


func add_spark(delta: int) -> void:
	spark = clampi(spark + delta, 0, 100)


func is_alive() -> bool:
	return person.alive


## Remembers an interaction for the person sheet, keeping the newest HISTORY_SIZE.
func remember(player_age: int, interaction_id: String, label: String, delta: int,
		text := "") -> void:
	history.push_front({"age": player_age, "id": interaction_id, "label": label, "delta": delta,
			"text": text})
	if history.size() > HISTORY_SIZE:
		history.resize(HISTORY_SIZE)


## Id of the last interaction with this person, or "".
func last_interaction() -> String:
	return String(history[0]["id"]) if not history.is_empty() else ""


func is_family() -> bool:
	return kind in FAMILY


func is_romantic() -> bool:
	return kind in ROMANTIC


## Whether there's a spark between us, however long it lasts.
func is_lover() -> bool:
	return kind in LOVERS


## Who comes first when I pick somebody: my partner (0), another love (1), everybody else (2).
func love_rank() -> int:
	return 0 if kind in ["spouse", "partner"] else 1 if is_lover() else 2


## "Mom", "Grandpa", "Brother", "Wife", "Friend"… (translated)
func title() -> String:
	return TextFormat.line(_title_source())


## What I call them: "Dad", or their first name.
func call_name() -> String:
	return title() if kind in ["mother", "father", "grandmother", "grandfather"] \
			else person.first_name


func to_dict() -> Dictionary:
	return {
		"person": person.to_dict(),
		"kind": kind,
		"closeness": closeness,
		"met_age": met_age,
		"interactions_this_year": interactions_this_year,
		"died_at": died_at,
		"history": history,
		"likes": likes,
		"likes_known": likes_known,
		"player_gift_age": player_gift_age,
		"last_gift": last_gift,
		"money_asked_age": money_asked_age,
		"estate_settled": estate_settled,
		"career": career,
		"career_level": career_level,
		"retired": retired,
		"partner_name": partner_name,
		"married": married,
		"kids": kids,
		"away": away,
		"ill": ill,
		"life_seeded": life_seeded,
		"mood": mood,
		"mood_fresh": mood_fresh,
		"marks": marks.duplicate(),
		"tips_right": tips_right,
		"tips_wrong": tips_wrong,
		"usual_happiness": usual_happiness,
		"kind_acts": kind_acts.duplicate(),
		"happiness_from_me": happiness_from_me,
		"spark": spark,
		"together_age": together_age,
		"dates": dates,
		"nights": nights,
		"dull_years": dull_years,
		"love_known": love_known,
		"moved_in": moved_in,
		"rules": rules,
		"from_where": from_where,
		"coparent": coparent,
	}


static func from_dict(d: Dictionary) -> Relationship:
	var r := Relationship.new()
	r.person = LifeCharacter.from_dict(d.get("person", {}))
	r.kind = d.get("kind", "friend")
	r.closeness = int(d.get("closeness", 50))
	r.met_age = int(d.get("met_age", 0))
	r.interactions_this_year = int(d.get("interactions_this_year", 0))
	var unknown := NOT_DEAD if r.person.alive else UNKNOWN_DEATH
	r.died_at = int(d.get("died_at", unknown))
	var saved: Array = d.get("history", [])
	for h: Dictionary in saved:
		r.history.append({
			"age": int(h.get("age", 0)),
			"id": String(h.get("id", "")),
			"label": String(h.get("label", "")),
			"delta": int(h.get("delta", 0)),
			"text": String(h.get("text", "")),
		})
	# Gift fields were added without a save version bump. People already dead in older
	# saves count as settled, so loading doesn't pay old inheritances.
	r.likes = String(d.get("likes", ""))
	r.likes_known = bool(d.get("likes_known", false))
	r.player_gift_age = int(d.get("player_gift_age", NEVER))
	r.last_gift = String(d.get("last_gift", ""))
	r.money_asked_age = int(d.get("money_asked_age", NEVER))
	r.estate_settled = bool(d.get("estate_settled", not r.person.alive))
	# NPC life fields, also without a bump: unseeded people get a life on the next Age Up.
	r.career = String(d.get("career", ""))
	r.career_level = int(d.get("career_level", 0))
	r.retired = bool(d.get("retired", false))
	r.partner_name = String(d.get("partner_name", ""))
	r.married = bool(d.get("married", false))
	r.kids = int(d.get("kids", 0))
	r.away = bool(d.get("away", false))
	r.ill = bool(d.get("ill", false))
	r.life_seeded = bool(d.get("life_seeded", false))
	r.mood = String(d.get("mood", ""))
	r.mood_fresh = bool(d.get("mood_fresh", false))
	var saved_marks: Array = d.get("marks", [])
	for m: Variant in saved_marks:
		r.marks.append(String(m))
	r.tips_right = int(d.get("tips_right", 0))
	r.tips_wrong = int(d.get("tips_wrong", 0))
	r.usual_happiness = int(d.get("usual_happiness", NOT_CHANGED))
	var acts: Array = d.get("kind_acts", [])
	for act: Variant in acts:
		r.kind_acts.append(String(act))
	r.happiness_from_me = int(d.get("happiness_from_me", 0))
	# Love fields, also without a bump: a couple from an older save is doing fine.
	r.spark = int(d.get("spark", Love.OLD_SAVE_SPARK if r.is_lover() else Love.NO_SPARK))
	r.together_age = int(d.get("together_age", r.met_age if r.is_lover() else NEVER))
	r.dates = int(d.get("dates", 0))
	r.nights = int(d.get("nights", 0))
	r.dull_years = int(d.get("dull_years", 0))
	r.love_known = bool(d.get("love_known", false))
	r.moved_in = bool(d.get("moved_in", false))
	r.rules = String(d.get("rules", ""))
	r.from_where = String(d.get("from_where", ""))
	r.coparent = bool(d.get("coparent", false))
	return r


## Tags describing their life, for an event's "target_life" filter (see NpcLife.TAGS).
func life_tags() -> Array[String]:
	var tags: Array[String] = []
	if retired:
		tags.append("retired")
	elif not career.is_empty():
		tags.append("employed")
	elif person.age >= 18:
		tags.append("unemployed")
	if married:
		tags.append("married")
	elif not partner_name.is_empty():
		tags.append("dating")
	else:
		tags.append("single")
	if kids > 0:
		tags.append("parent")
	if away:
		tags.append("away")
	if ill:
		tags.append("ill")
	return tags


func _title_source() -> String:
	var g := person.gender
	match kind:
		"mother":
			return "Mom"
		"father":
			return "Dad"
		"grandmother":
			return "Grandma"
		"grandfather":
			return "Grandpa"
		"sibling":
			return "Sister" if g == "female" else "Brother"
		"child":
			return "Daughter" if g == "female" else "Son"
		"grandchild":
			return "Granddaughter" if g == "female" else "Grandson"
		"spouse":
			return "Wife" if g == "female" else "Husband"
		"partner":
			return "Girlfriend" if g == "female" else "Boyfriend"
		"affair":
			return "Secret lover"
		"casual":
			return "It's casual"
		"fling":
			return "A fling"
		"stranger":
			return from_where if not from_where.is_empty() else "Somebody"
		"ex", "friend" when coparent:
			return "My child's mom" if g == "female" else "My child's dad"
		"ex":
			return "Ex"
		"classmate":
			return "Classmate"
		"teacher":
			return "Teacher"
		"rival":
			return "Rival"
		"boss":
			return "Boss"
		"coworker":
			return "Coworker"
	return "Friend"
