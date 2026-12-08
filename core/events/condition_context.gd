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


func in_school() -> bool:
	return _state.education.in_school()


## "", "primary", "secondary", "university" or "grad_school".
func school_stage() -> String:
	return _state.education.stage


func grades() -> int:
	return _state.education.grades


## "high_school", "bachelor", "law", "medical" or "mba".
func has_degree(id: String) -> bool:
	return id in _state.education.degrees


func has_job() -> bool:
	return _state.job != null


## Career id, or "" without a job.
func career() -> String:
	return _state.job.career_id if _state.job != null else ""


## 1 = entry level; 0 without a job.
func job_level() -> int:
	return _state.job.level if _state.job != null else 0


## 0 without a job.
func performance() -> int:
	return _state.job.performance if _state.job != null else 0


func retired() -> bool:
	return _state.retired
