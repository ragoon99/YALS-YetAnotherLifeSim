class_name LifeRng
extends RefCounted
## Seeded RNG wrapper. All game randomness goes through this so a life is reproducible.

var _rng := RandomNumberGenerator.new()


func _init(seed_value: int = 0) -> void:
	_rng.seed = seed_value


func randi_range(from: int, to: int) -> int:
	return _rng.randi_range(from, to)


func randf() -> float:
	return _rng.randf()


func chance(p: float) -> bool:
	return _rng.randf() < p


func gauss(mean: float, deviation: float) -> float:
	return _rng.randfn(mean, deviation)


func pick(items: Array) -> Variant:
	assert(not items.is_empty(), "pick() on empty array")
	return items[_rng.randi_range(0, items.size() - 1)]


## Returns an index into weights, or -1 if all weights are <= 0.
func weighted_index(weights: Array) -> int:
	var total := 0.0
	for w: Variant in weights:
		total += maxf(float(w), 0.0)
	if total <= 0.0:
		return -1
	var roll := _rng.randf() * total
	for i in weights.size():
		roll -= maxf(float(weights[i]), 0.0)
		if roll < 0.0:
			return i
	return weights.size() - 1


# 64-bit seed/state would lose precision as JSON numbers, so they are saved as strings.
func to_dict() -> Dictionary:
	return {"seed": str(_rng.seed), "state": str(_rng.state)}


static func from_dict(d: Dictionary) -> LifeRng:
	var r := LifeRng.new()
	r._rng.seed = String(d.get("seed", "0")).to_int()
	r._rng.state = String(d.get("state", "0")).to_int()
	return r
