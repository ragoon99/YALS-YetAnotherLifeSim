class_name TimeService
extends RefCounted
## Advances the world one tick (currently one year) and runs every registered system.
## Kept separate so a shorter tick (time-slot mode) can be added later.

var systems: Array[LifeSystem] = []


func register(system: LifeSystem) -> void:
	systems.append(system)


func advance(state: GameState) -> void:
	if not state.player.alive:
		return
	state.year += 1
	state.player.age += 1
	for system in systems:
		system.on_year(state)
		Ledger.settle(state, system.money_part())
		if not state.player.alive:
			break
