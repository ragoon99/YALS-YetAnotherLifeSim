class_name LifeLook
extends RefCounted
## How a life looks: its paper skin, how far its stage has come and what is in its room. Kept
## out of Skins and RoomScene, which the menu needs before the game has loaded.


## The skin for a life: its stage, or prison while locked up.
static func for_state(state: GameState) -> String:
	if state.legal.prison_years > 0 or state.legal.death_row:
		return Skins.PRISON
	return Skins.for_age(state.player.age)


## How much of the current stage (or prison sentence) has gone by, 0 to 1, or Skins.OPEN_END.
static func progress(state: GameState) -> float:
	var legal := state.legal
	if for_state(state) == Skins.PRISON:
		if legal.death_row or legal.sentence <= 0:
			return Skins.OPEN_END
		return clampf(1.0 - float(legal.prison_years) / legal.sentence, 0.0, 1.0)
	var start := 0
	for stage: Array in Skins.STAGES:
		var last := int(stage[1])
		if state.player.age <= last:
			if stage == Skins.STAGES.back():
				break
			return float(state.player.age - start) / (last - start)
		start = last
	return Skins.OPEN_END


## "3 years left" behind bars, "On death row", or "" outside.
static func time_left(state: GameState) -> String:
	var legal := state.legal
	if for_state(state) != Skins.PRISON:
		return ""
	if legal.death_row or legal.prison_years <= 0:
		return legal.status()
	if legal.prison_years == 1:
		return TextFormat.line("1 year left")
	return TextFormat.line("%d years left") % legal.prison_years


## "Childhood, 5 years until Teen years", for screen readers.
static func describe_stage(state: GameState) -> String:
	if for_state(state) == Skins.PRISON:
		return state.legal.status()
	for i in Skins.STAGES.size() - 1:
		var stage: Array = Skins.STAGES[i]
		var left := int(stage[1]) + 1 - state.player.age
		if left > 0:
			var next := TextFormat.line(String((Skins.STAGES[i + 1] as Array)[2]))
			var here := TextFormat.line(String(stage[2]))
			if left == 1:
				return TextFormat.line("%s, 1 year until %s") % [here, next]
			return TextFormat.line("%s, %d years until %s") % [here, left, next]
	return Skins.stage_name(for_state(state))


## What a life puts in the room: RoomScene.show_room's info.
static func room(state: GameState) -> Dictionary:
	var people: Array[LifeCharacter] = []
	var closest: Relationship = null
	for r in state.living(Relationship.ROMANTIC + Relationship.FAMILY):
		people.append(r.person)
		if closest == null or r.closeness > closest.closeness:
			closest = r
	var player := state.player
	var owns_home := FinanceSystem.living_situation(state) == "own"
	var spouses := state.living(["spouse"] as Array[String])
	return {
		"player": player,
		"skin": Palette.skin,
		"happiness": Attributes.value_of(player, "happiness"),
		"health": Attributes.value_of(player, "health") if player.alive else RoomScene.LOW_STAT,
		"season": state.slots.season if state.slots.enabled else player.age % StickerRoom.SKIES.size(),
		"cat": state.leisure.pets.any(func(p: Dictionary) -> bool: return p["kind"] == "cat"),
		"car": not state.cars.is_empty(),
		"home": owns_home or not state.properties.is_empty(),
		"keys": state.home != null or not state.cars.is_empty(),
		"degree": not state.education.degrees.is_empty(),
		"wedding": not spouses.is_empty(),
		"spouse": null if spouses.is_empty() else spouses[0].person,
		"memory": _in_memory(state),
		"people": people,
		"closest": null if closest == null else closest.person,
		"served": state.legal.served,
	}


# Whose picture hangs in my old age: of my family who died, the one I was closest to.
static func _in_memory(state: GameState) -> LifeCharacter:
	var closest: Relationship = null
	for r in state.relations:
		if not r.is_alive() and r.kind in Relationship.FAMILY + ["partner", "spouse"] \
				and (closest == null or r.closeness > closest.closeness):
			closest = r
	return null if closest == null else closest.person
