class_name LifeSession
extends RefCounted
## Runs one life: Age Up, yearly events, the player's choices and death.
## The UI talks only to this class (through GameManager).

var state: GameState
var events: EventEngine
var time := TimeService.new()
## Weight for 0, 1, 2, 3… events per year.
var events_per_year_weights: Array = [25, 45, 22, 8]


func _init(game_state: GameState, event_engine: EventEngine) -> void:
	state = game_state
	events = event_engine
	time.register(AgingSystem.new())
	# Drop pending ids whose events were removed from the data since the save.
	state.pending_events.assign(state.pending_events.filter(
			func(id: String) -> bool: return not events.get_event(id).is_empty()))


func is_over() -> bool:
	return not state.player.alive


func has_pending() -> bool:
	return not state.pending_events.is_empty()


## Advances a year, applies automatic events and queues choice events.
## Returns the texts of automatic events, for the feed.
func age_up() -> Array[String]:
	assert(not has_pending(), "resolve pending events before aging up")
	var auto_texts: Array[String] = []
	time.advance(state)
	if is_over():
		return auto_texts
	var count := maxi(state.rng.weighted_index(events_per_year_weights), 0)
	for ev in events.roll(state, count):
		if EventEngine.has_choices(ev):
			state.pending_events.append(ev["id"])
		else:
			auto_texts.append(events.apply_auto(state, ev))
			if is_over():
				break
	return auto_texts


## The first event waiting for a choice, or {} if none.
func current_event() -> Dictionary:
	return events.get_event(state.pending_events[0]) if has_pending() else {}


## Resolves the first pending event. Returns EventEngine.resolve's result.
func choose(choice_index: int) -> Dictionary:
	assert(has_pending(), "no pending event")
	var ev := events.get_event(state.pending_events.pop_front())
	var result := events.resolve(state, ev, choice_index)
	if is_over():
		state.pending_events.clear()
	return result
