extends GutTest


func test_advance_ages_player_and_year() -> void:
	var s := GameState.new_life(1, 2000)
	var t := TimeService.new()
	t.advance(s)
	assert_eq(s.player.age, 1)
	assert_eq(s.year, 2001)


func test_systems_run_in_order_and_stop_after_death() -> void:
	var s := GameState.new_life(1, 2000)
	var t := TimeService.new()
	var before := CountingSystem.new()
	var after := CountingSystem.new()
	t.register(before)
	t.register(KillSystem.new())
	t.register(after)
	t.advance(s)
	assert_eq(before.calls, 1)
	assert_eq(after.calls, 0)


func test_dead_player_does_not_age() -> void:
	var s := GameState.new_life(1, 2000)
	s.player.alive = false
	TimeService.new().advance(s)
	assert_eq(s.player.age, 0)


class CountingSystem extends LifeSystem:
	var calls := 0


	func on_year(_state: GameState) -> void:
		calls += 1


class KillSystem extends LifeSystem:
	func on_year(state: GameState) -> void:
		state.player.alive = false
