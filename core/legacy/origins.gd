class_name Origins
extends RefCounted
## What I choose before a new life with the Origins skills, besides where (see OriginPicker).

## Both parents' pay together from which a family is comfortable or well off.
const COMFORTABLE := 65000
const WELL_OFF := 110000


## Whether there's anything to choose: {"siblings", "trait": bool, "things": what the stork can bring}.
static func questions(bonuses: Dictionary, last_life: Dictionary) -> Dictionary:
	return {"siblings": Bonuses.flag(bonuses, "choose_siblings"),
			"trait": Bonuses.flag(bonuses, "choose_trait"),
			"things": last_life.get("things", []) if Bonuses.flag(bonuses, "lost_luggage") else []}


## A family with a newborn: {"name", "sub": "Lagos · Mom is a nurse, Dad stays home · two brothers",
## "note": how well off, "mother"}.
static func family(state: GameState) -> Dictionary:
	var mother := state.living(["mother"])[0]
	var father := state.living(["father"])[0]
	var parts := PackedStringArray()
	if state.countries != null and not state.country.is_empty():
		parts.append("%s, %s" % [state.countries.city_name(state.country, state.city),
				state.countries.short_name(state.country)])
	parts.append("%s, %s" % [_work(state, mother, TextFormat.line("Mom: %s"), TextFormat.line("Mom stays home")),
			_work(state, father, TextFormat.line("Dad: %s"), TextFormat.line("Dad stays home"))])
	var children := state.living(["sibling"]).size()
	parts.append(TextFormat.line("no other children") if children == 0
			else TextFormat.line("1 other child") if children == 1
			else TextFormat.line("%d other children") % children)
	var pay := _pay(state, mother) + _pay(state, father)
	return {"name": TextFormat.line("The %s family") % state.player.last_name, "sub": " · ".join(parts),
			"note": TextFormat.line("Well off") if pay >= WELL_OFF
			else TextFormat.line("Comfortable") if pay >= COMFORTABLE else TextFormat.line("Getting by"),
			"mother": mother.person}


static func _work(state: GameState, r: Relationship, works: String, home: String) -> String:
	var title := NpcLife.job_title(state, r)
	return home if title.is_empty() else works % title.to_lower()


static func _pay(state: GameState, r: Relationship) -> int:
	if r.career.is_empty() or state.careers == null:
		return 0
	var levels: Array = state.careers.get_career(r.career)["levels"]
	return int(levels[clampi(r.career_level, 1, levels.size()) - 1]["salary"])
