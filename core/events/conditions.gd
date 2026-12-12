class_name Conditions
extends RefCounted
## Condition DSL for events and milestones, evaluated with Godot's Expression class.
## Example: "age >= 13 and attr('charisma') > 60 and not has_flag('married')"
## Variables: age, money, year, gender. Functions: see ConditionContext.

const INPUTS: PackedStringArray = ["age", "money", "year", "gender"]

static var _cache: Dictionary = {}


## Pass ctx and inputs when evaluating many conditions against the same state.
static func evaluate(src: String, state: GameState, ctx: ConditionContext = null,
		inputs: Array = []) -> bool:
	if src.strip_edges().is_empty():
		return true
	var expr := _parse(src)
	if expr == null:
		return false
	if ctx == null:
		ctx = ConditionContext.new(state)
	if inputs.is_empty():
		inputs = _inputs(state)
	var result: Variant = expr.execute(inputs, ctx, false)
	if expr.has_execute_failed():
		push_error("Conditions: failed to run '%s': %s" % [src, expr.get_error_text()])
		return false
	return bool(result)


## Returns "" if src parses and runs against a fresh state, otherwise the error text.
## Used by the content linter.
static func validate(src: String) -> String:
	if src.strip_edges().is_empty():
		return ""
	var expr := Expression.new()
	if expr.parse(src, INPUTS) != OK:
		return expr.get_error_text()
	var state := GameState.new()
	var result: Variant = expr.execute(_inputs(state), ConditionContext.new(state), false)
	if expr.has_execute_failed():
		return expr.get_error_text()
	if typeof(result) != TYPE_BOOL:
		return "expression does not return a bool"
	return ""


static func inputs_for(state: GameState) -> Array:
	return _inputs(state)


static func _parse(src: String) -> Expression:
	if _cache.has(src):
		return _cache[src]
	var expr := Expression.new()
	if expr.parse(src, INPUTS) != OK:
		push_error("Conditions: cannot parse '%s': %s" % [src, expr.get_error_text()])
		expr = null
	_cache[src] = expr
	return expr


static func _inputs(state: GameState) -> Array:
	var p := state.player
	return [p.age, p.money, state.year, p.gender]
