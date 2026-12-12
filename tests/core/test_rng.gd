extends GutTest


func test_same_seed_same_sequence() -> void:
	assert_eq(_sequence(LifeRng.new(42), 20), _sequence(LifeRng.new(42), 20))


func test_different_seed_differs() -> void:
	assert_ne(_sequence(LifeRng.new(1), 20), _sequence(LifeRng.new(2), 20))


func test_round_trip_through_json_resumes_sequence() -> void:
	var r := LifeRng.new(-8_234_567_890_123)  # large 64-bit seed
	_sequence(r, 5)
	var restored := LifeRng.from_dict(
			JSON.parse_string(JSON.stringify(r.to_dict(), "", true, true)))
	assert_eq(_sequence(restored, 20), _sequence(r, 20))


func test_weighted_index_skips_zero_weights() -> void:
	var r := LifeRng.new(7)
	for i in 200:
		assert_eq(r.weighted_index([0, 5, 0]), 1)


func test_weighted_index_all_zero_returns_minus_one() -> void:
	assert_eq(LifeRng.new(7).weighted_index([0, -3]), -1)


func test_weighted_index_roughly_proportional() -> void:
	var r := LifeRng.new(99)
	var counts := [0, 0]
	for i in 10_000:
		counts[r.weighted_index([1, 3])] += 1
	assert_almost_eq(counts[1] / 10_000.0, 0.75, 0.03)


func _sequence(r: LifeRng, n: int) -> Array[int]:
	var out: Array[int] = []
	for i in n:
		out.append(r.randi_range(0, 1_000_000))
	return out
