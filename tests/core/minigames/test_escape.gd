extends GutTest
## Prison escape grid: guard movement and sight, move rules, solvable yards, and results.

var state: GameState


func before_each() -> void:
	state = GameState.new_life(5, 2000)
	state.player.age = 30
	state.legal.imprison(10)


func test_guards_walk_back_and_forth() -> void:
	var g := {"route": [Vector2i(0, 1), Vector2i(1, 1), Vector2i(2, 1)], "offset": 0}
	var walk := range(6).map(func(t: int) -> int: return EscapeGrid.guard_at(g, t).x)
	assert_eq(walk, [0, 1, 2, 1, 0, 1])
	assert_eq(EscapeGrid.facing(g, 0), Vector2i.RIGHT)
	assert_eq(EscapeGrid.facing(g, 2), Vector2i.LEFT)
	g["offset"] = 2
	assert_eq(EscapeGrid.guard_at(g, 0).x, 2)


func test_sight_stops_at_walls() -> void:
	var g := {"route": [Vector2i(0, 3), Vector2i(1, 3)], "offset": 0}
	var seen := EscapeGrid.seen_tiles(_yard([g]), 0)
	assert_true(seen.has(Vector2i(0, 3)))
	assert_true(seen.has(Vector2i(2, 3)))
	assert_false(seen.has(Vector2i(3, 3)), "vision range is 2")
	seen = EscapeGrid.seen_tiles(_yard([g], [Vector2i(2, 3)] as Array[Vector2i]), 0)
	assert_false(seen.has(Vector2i(2, 3)))


func test_moves_stay_in_the_yard() -> void:
	var yard := _yard([], [Vector2i(3, 5)] as Array[Vector2i])
	assert_false(EscapeGrid.can_move(yard, Vector2i(3, 6), Vector2i.UP), "wall")
	assert_false(EscapeGrid.can_move(yard, Vector2i(3, 6), Vector2i.DOWN), "edge")
	assert_true(EscapeGrid.can_move(yard, Vector2i(3, 6), Vector2i.ZERO), "wait")
	assert_false(EscapeGrid.can_move(yard, Vector2i(2, 1), Vector2i.UP), "outer wall")
	assert_true(EscapeGrid.can_move(yard, Vector2i(3, 1), Vector2i.UP), "gap")


func test_play_outcomes() -> void:
	var yard := _yard()
	var up: Array = []
	for i in 6:
		up.append(Vector2i.UP)
	assert_eq(EscapeGrid.play(yard, up)["outcome"], "escaped")
	assert_eq(EscapeGrid.play(yard, up.slice(0, 2))["outcome"], "playing")
	yard["moves"] = 3
	assert_eq(EscapeGrid.play(yard, up)["outcome"], "dawn")
	var guard := {"route": [Vector2i(3, 4)], "offset": 0}
	assert_eq(EscapeGrid.play(_yard([guard]), up)["outcome"], "caught")


func test_built_yards_are_solvable_and_scale_with_attributes() -> void:
	for seed_value in range(1, 31):
		var s := GameState.new_life(seed_value, 2000)
		var yard := EscapeGrid.build(s)
		var path := EscapeGrid.solve(yard)
		assert_false(path.is_empty(), "seed %d solvable" % seed_value)
		assert_gte(int(yard["moves"]), path.size())
		assert_eq(EscapeGrid.play(yard, path)["outcome"], "escaped")
	state.player.set_attr("agility", 10)
	state.player.set_attr("perception", 10)
	var slow := EscapeGrid.build(state)
	assert_eq(slow["preview"], 0)
	assert_eq(int(slow["moves"]), EscapeGrid.shortest_escape(slow) + EscapeGrid.SPARE_MOVES)
	state.player.set_attr("agility", 100)
	state.player.set_attr("perception", 100)
	var fast := EscapeGrid.build(state)
	assert_eq(fast["preview"], EscapeGrid.MAX_PREVIEW)
	assert_eq(int(fast["moves"]), EscapeGrid.shortest_escape(fast) + EscapeGrid.SPARE_MOVES + 4)


func test_escape_option_and_results() -> void:
	var ids := Activities.options(state, "prison:escape").map(
			func(o: Dictionary) -> String: return o["id"])
	assert_eq(ids, ["prison:escape", "minigame:escape:yard"])
	var yard := Minigames.setup(state, "minigame:escape:yard")
	assert_eq(yard["kind"], "escape")
	var careers := Careers.new()
	Minigames.finish(state, careers, "minigame:escape:yard", yard,
			{"moves": EscapeGrid.solve(yard)})
	assert_true(state.legal.fugitive)
	assert_false(state.legal.in_prison())
	var again := GameState.new_life(6, 2000)
	again.legal.imprison(10)
	var data := Minigames.setup(again, "minigame:escape:yard")
	Minigames.finish(again, careers, "minigame:escape:yard", data, {"moves": []})
	assert_has(again.legal.used_this_year, "escape")
	assert_false(again.legal.fugitive)
	assert_true(again.legal.prison_years == 10 + Prison.ESCAPE_FAIL_YEARS
			or not again.player.alive)


func _yard(guards: Array = [], walls: Array[Vector2i] = []) -> Dictionary:
	return {"size": EscapeGrid.SIZE, "start": Vector2i(3, 6), "gap": Vector2i(3, 0),
			"walls": walls, "guards": guards, "moves": 20, "preview": 0}
