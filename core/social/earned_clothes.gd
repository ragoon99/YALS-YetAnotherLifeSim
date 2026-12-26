class_name EarnedClothes
extends RefCounted
## Clothes for the mirror that are earned once and stay mine in every later life ("earn" in
## data/outfits.json). They are kept in the Profile; looks only.


## What I've earned by now and not had before. have: ids of the pieces that are mine already.
static func new_ones(state: GameState, have: Array[String]) -> Array[String]:
	var out: Array[String] = []
	if state.player.age < Outfit.MIN_AGE:
		return out
	var ctx: ConditionContext = null
	var inputs: Array = []
	for def: Dictionary in Outfit.data()["pieces"]:
		if not def.has("earn") or def["id"] in have:
			continue
		if ctx == null:
			ctx = ConditionContext.new(state)
			inputs = Conditions.inputs_for(state)
		if Conditions.evaluate(String((def["earn"] as Dictionary)["when"]), state, ctx, inputs):
			out.append(def["id"])
	return out
