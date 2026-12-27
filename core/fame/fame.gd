class_name Fame
extends RefCounted
## The player's fame and social media: fame (0–100), followers, joined platforms, sponsorship
## and scandals. Saved inside GameState. Rules live in Social and FameSystem.

const MAX_FAME := 100.0
## Fame tiers, lowest first: [minimum fame, name].
const TIERS: Array[Array] = [
	[0, "Nobody"], [10, "Local"], [30, "Known"], [55, "Famous"], [80, "Superstar"],
]
const FAMOUS := 55

var fame: float = 0.0
var peak_fame: int = 0
var followers: int = 0
var peak_followers: int = 0
## Platform ids (platforms.json) the player has joined.
var platforms: Array[String] = []
## Takes brand deals (sponsorship income) when popular enough.
var sponsored: bool = true
var scandals: int = 0
## Age of the latest scandal (-1 = never); sponsors stay away for a while after one.
var last_scandal: int = -1
## Viral posts in this life.
var virals: int = 0
## Sponsorship money earned in this life.
var sponsor_total: int = 0
## Posts and other social actions used this year ("post:glimpse", "do:live"…), reset yearly.
var used_this_year: Array[String] = []
## My age when I last went through my old posts (-1 = never).
var tidied_at: int = -1
## The year's big news I could post about (see Social.note): Social.FACTS -> person id.
var happened: Dictionary = {}
## The latest post as it looks (see Social). Not saved.
var last_post: Dictionary = {}


func level() -> int:
	return floori(fame)


func add_fame(amount: float) -> void:
	fame = clampf(fame + amount, 0.0, MAX_FAME)
	peak_fame = maxi(peak_fame, level())


func add_followers(amount: int) -> void:
	followers = maxi(0, followers + amount)
	peak_followers = maxi(peak_followers, followers)


## Whether my old posts are clean enough.
func has_tidied(age: int) -> bool:
	return tidied_at >= 0 and age - tidied_at < Social.TIDY_YEARS


func tier() -> String:
	return tier_for(level())


static func tier_for(value: int) -> String:
	var out := String(TIERS[0][1])
	for t: Array in TIERS:
		if value >= int(t[0]):
			out = String(t[1])
	return out


func to_dict() -> Dictionary:
	return {
		"fame": fame,
		"peak_fame": peak_fame,
		"followers": followers,
		"peak_followers": peak_followers,
		"platforms": platforms.duplicate(),
		"sponsored": sponsored,
		"scandals": scandals,
		"last_scandal": last_scandal,
		"virals": virals,
		"sponsor_total": sponsor_total,
		"used_this_year": used_this_year.duplicate(),
		"tidied_at": tidied_at,
		"happened": happened.duplicate(),
	}


static func from_dict(d: Dictionary) -> Fame:
	var f := Fame.new()
	f.fame = float(d.get("fame", 0.0))
	f.peak_fame = int(d.get("peak_fame", 0))
	f.followers = int(d.get("followers", 0))
	f.peak_followers = int(d.get("peak_followers", 0))
	var saved_platforms: Array = d.get("platforms", [])
	for id: Variant in saved_platforms:
		f.platforms.append(String(id))
	f.sponsored = bool(d.get("sponsored", true))
	f.scandals = int(d.get("scandals", 0))
	f.last_scandal = int(d.get("last_scandal", -1))
	f.virals = int(d.get("virals", 0))
	f.sponsor_total = int(d.get("sponsor_total", 0))
	f.tidied_at = int(d.get("tidied_at", -1))
	var saved_happened: Dictionary = d.get("happened", {})
	for kind: String in saved_happened:
		f.happened[kind] = int(saved_happened[kind])
	var saved_used: Array = d.get("used_this_year", [])
	for u: Variant in saved_used:
		f.used_this_year.append(String(u))
	return f
