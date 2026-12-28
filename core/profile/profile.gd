class_name Profile
extends RefCounted
## Account-wide progress, kept across lives: Prestige Points, earned milestones and the
## unlocked skill tree nodes. Saved separately from life saves (see ProfileIO).

const VERSION := 2

var pp: int = 0
var earned: Dictionary = {}  # milestone id -> highest rank earned (1-based; 1 if unranked)
var unlocked: Array[String] = []
var pure_life: bool = false
var lives_played: int = 0
var best_score: int = 0
## Ribbon id -> lives that earned it (see Ribbons).
var ribbons: Dictionary = {}
## Outfits.json ids of the clothes earned so far (see EarnedClothes).
var clothes: Array[String] = []
## What the last life left for the next (see LastLife), {} before the first ended.
var last_life: Dictionary = {}


## Highest rank earned for a milestone, 0 if none.
func rank_of(milestone_id: String) -> int:
	return int(earned.get(milestone_id, 0))


func to_dict() -> Dictionary:
	return {
		"version": VERSION,
		"pp": pp,
		"earned": earned.duplicate(),
		"unlocked": unlocked.duplicate(),
		"pure_life": pure_life,
		"lives_played": lives_played,
		"best_score": best_score,
		"ribbons": ribbons.duplicate(),
		"clothes": clothes.duplicate(),
		"last_life": last_life.duplicate(true),
	}


static func from_dict(d: Dictionary) -> Profile:
	var p := Profile.new()
	p.pp = int(d.get("pp", 0))
	p.earned = DataLoader.int_values(d.get("earned", {}))
	var saved_unlocked: Array = d.get("unlocked", [])
	for id: Variant in saved_unlocked:
		p.unlocked.append(String(id))
	p.pure_life = bool(d.get("pure_life", false))
	p.lives_played = int(d.get("lives_played", 0))
	p.best_score = int(d.get("best_score", 0))
	p.ribbons = DataLoader.int_values(d.get("ribbons", {}))
	var saved_clothes: Array = d.get("clothes", [])
	for id: Variant in saved_clothes:
		p.clothes.append(String(id))
	p.last_life = d.get("last_life", {})
	return p
