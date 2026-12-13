class_name Relationship
extends RefCounted
## The player's link to another person, with the person embedded.

const FAMILY: Array[String] = ["mother", "father", "grandmother", "grandfather", "sibling", "child"]
const ROMANTIC: Array[String] = ["partner", "spouse", "affair"]
const HISTORY_SIZE := 5
const NOT_DEAD := -1
const UNKNOWN_DEATH := -2
## player_gift_age before the player's first gift.
const NEVER := -100

var person: LifeCharacter
# mother, father, grandmother, grandfather, sibling, child, friend, partner, spouse,
# affair, ex, classmate, teacher, rival
var kind: String = ""
var closeness: int = 50
var met_age: int = 0  # player's age when they met
var interactions_this_year: int = 0
## Player's age when this person died; NOT_DEAD while alive, UNKNOWN_DEATH for old saves.
var died_at: int = NOT_DEAD
## Newest first: [{"age": player age, "id": interaction id, "label": its untranslated label,
## "delta": closeness change}].
var history: Array[Dictionary] = []
## Gifts: what this person likes (gifts.json like id), whether the player found out,
## the player's age at their last gift to this person, and the last item they gave the player
## (untranslated; "" after a cash gift).
var likes: String = ""
var likes_known: bool = false
var player_gift_age: int = NEVER
var last_gift: String = ""
## Set once the player's inheritance from this person (if any) was paid.
var estate_settled: bool = false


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


func is_alive() -> bool:
	return person.alive


## Remembers an interaction for the person sheet, keeping the newest HISTORY_SIZE.
func remember(player_age: int, interaction_id: String, label: String, delta: int) -> void:
	history.push_front({"age": player_age, "id": interaction_id, "label": label, "delta": delta})
	if history.size() > HISTORY_SIZE:
		history.resize(HISTORY_SIZE)


## Id of the last interaction with this person, or "".
func last_interaction() -> String:
	return String(history[0]["id"]) if not history.is_empty() else ""


func is_family() -> bool:
	return kind in FAMILY


func is_romantic() -> bool:
	return kind in ROMANTIC


## "Mom", "Grandpa", "Brother", "Wife", "Friend"… (translated)
func title() -> String:
	return TextFormat.line(_title_source())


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
		"estate_settled": estate_settled,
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
		})
	# Gift fields were added without a save version bump. People already dead in older
	# saves count as settled, so loading doesn't pay old inheritances.
	r.likes = String(d.get("likes", ""))
	r.likes_known = bool(d.get("likes_known", false))
	r.player_gift_age = int(d.get("player_gift_age", NEVER))
	r.last_gift = String(d.get("last_gift", ""))
	r.estate_settled = bool(d.get("estate_settled", not r.person.alive))
	return r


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
		"spouse":
			return "Wife" if g == "female" else "Husband"
		"partner":
			return "Girlfriend" if g == "female" else "Boyfriend"
		"affair":
			return "Secret lover"
		"ex":
			return "Ex"
		"classmate":
			return "Classmate"
		"teacher":
			return "Teacher"
		"rival":
			return "Rival"
	return "Friend"
