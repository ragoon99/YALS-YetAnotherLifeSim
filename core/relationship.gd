class_name Relationship
extends RefCounted
## The player's link to another person, with the person embedded.

const FAMILY: Array[String] = ["mother", "father", "grandmother", "grandfather", "sibling", "child"]
const ROMANTIC: Array[String] = ["partner", "spouse", "affair"]

var person: LifeCharacter
# mother, father, grandmother, grandfather, sibling, child, friend, partner, spouse,
# affair, ex
var kind: String = ""
var closeness: int = 50
var met_age: int = 0  # player's age when they met
var interactions_this_year: int = 0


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
	}


static func from_dict(d: Dictionary) -> Relationship:
	var r := Relationship.new()
	r.person = LifeCharacter.from_dict(d.get("person", {}))
	r.kind = d.get("kind", "friend")
	r.closeness = int(d.get("closeness", 50))
	r.met_age = int(d.get("met_age", 0))
	r.interactions_this_year = int(d.get("interactions_this_year", 0))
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
	return "Friend"
