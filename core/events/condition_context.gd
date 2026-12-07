class_name ConditionContext
extends RefCounted
## Functions callable from condition expressions. Keep names short and readable for writers.
## Unknown stat/attribute keys return 0 instead of crashing (the linter reports them).

var _state: GameState


func _init(state: GameState) -> void:
	_state = state


func has_flag(key: String) -> bool:
	return _state.player.has_flag(key)


func has_trait(key: String) -> bool:
	return key in _state.player.traits


func stat(key: String) -> int:
	return _state.player.stats.get(key, 0)


func attr(key: String) -> int:
	return _state.player.attributes.get(key, 0)


func seen(event_id: String) -> bool:
	return _state.seen_events.has(event_id)


## True if the player has a living relation of this kind ("spouse", "friend"…).
func has_relation(kind: String) -> bool:
	return not _state.living([kind]).is_empty()


func relation_count(kind: String) -> int:
	return _state.living([kind]).size()
