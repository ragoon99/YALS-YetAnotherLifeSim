class_name LoveLife
extends RefCounted
## What is remembered about my love life besides the people in it (see Love, Nights, Flings).

const MOST_PAST := 12

## Who I meet: "female", "male", "both", or "" until I was asked.
var meets: String = ""
## This year: nights out, happiness from nights, and cards about grown-up things (see
## EventEngine.roll_from).
var outings: int = 0
var glad: int = 0
var cards: int = 0
## The dating app this year: how many of its people I looked at, and which profiles they had.
var looked: int = 0
var profiles: Array[int] = []
## Lines told lately, so they don't come twice in a row: list name -> indices.
var told: Dictionary = {}
## My age at the last one of these, by name ("trip", "fling", "handshake").
var last: Dictionary = {}
## What my partner doesn't know: [{"from": partner's person id, "with": first name, "age"}].
var secrets: Array[Dictionary] = []
## People from one night who may come back: [{"person": dict, "due": my age, "event": id,
## "met": where from, "then": my age when we met}].
var past: Array[Dictionary] = []
## The fling that is on: {"id": person id, "kind", "left": memories still to pick, "cards": ids,
## "picked": ids}, {} for none.
var fling: Dictionary = {}
## A baby on the way after a night with somebody I'm not with: their person id, 0 for none.
var expecting: int = 0
## The stranger of tonight, a match in the app or the three at speed dating (see Nights). Not saved.
var tonight: Dictionary = {}


func new_year() -> void:
	outings = 0
	glad = 0
	cards = 0
	looked = 0
	tonight = {}


func years_since(what: String, age: int) -> int:
	return age - int(last.get(what, -100))


## Keeps somebody for later; the oldest are forgotten first.
func remember(entry: Dictionary) -> void:
	past.append(entry)
	if past.size() > MOST_PAST:
		past.pop_front()


func to_dict() -> Dictionary:
	return {
		"meets": meets, "outings": outings, "glad": glad, "cards": cards, "looked": looked,
		"profiles": profiles.duplicate(), "told": told.duplicate(true), "last": last.duplicate(),
		"secrets": secrets.duplicate(true), "past": past.duplicate(true),
		"fling": fling.duplicate(true), "expecting": expecting,
	}


static func from_dict(d: Dictionary) -> LoveLife:
	var l := LoveLife.new()
	l.meets = String(d.get("meets", ""))
	l.outings = int(d.get("outings", 0))
	l.glad = int(d.get("glad", 0))
	l.cards = int(d.get("cards", 0))
	l.looked = int(d.get("looked", 0))
	l.profiles.assign(_ints(d.get("profiles", [])))
	var lists: Dictionary = d.get("told", {})
	for key: String in lists:
		l.told[key] = _ints(lists[key])
	var ages: Dictionary = d.get("last", {})
	for key: String in ages:
		l.last[key] = int(ages[key])
	var kept: Array = d.get("secrets", [])
	for s: Dictionary in kept:
		l.secrets.append({"from": int(s["from"]), "with": String(s["with"]), "age": int(s["age"])})
	var people: Array = d.get("past", [])
	for p: Dictionary in people:
		l.past.append({"person": p["person"], "due": int(p["due"]), "event": String(p["event"]),
				"met": String(p.get("met", "")), "then": int(p.get("then", p["due"]))})
	var on: Dictionary = d.get("fling", {})
	if not on.is_empty():
		l.fling = {"id": int(on["id"]), "kind": String(on["kind"]), "left": int(on["left"]),
				"cards": on["cards"], "picked": on["picked"]}
		if on.has("stayed"):
			l.fling["stayed"] = true
	l.expecting = int(d.get("expecting", 0))
	return l


static func _ints(list: Variant) -> Array[int]:
	var out: Array[int] = []
	for i: Variant in list as Array:
		out.append(int(i))
	return out
