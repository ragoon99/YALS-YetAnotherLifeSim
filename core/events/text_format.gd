class_name TextFormat
extends RefCounted
## Translates source strings and fills placeholders.


## Fills {first_name}, {name}, {age}, {year}, and with a target: {target}, {target_title},
## {target_name}, {target_age}.
static func format(state: GameState, text: String, target: Relationship = null) -> String:
	var p := state.player
	var vars := {
		"first_name": p.first_name,
		"last_name": p.last_name,
		"name": p.full_name(),
		"age": p.age,
		"year": state.year,
	}
	if target != null:
		vars["target"] = target.person.first_name
		vars["target_title"] = target.title().to_lower()
		vars["target_name"] = target.person.full_name()
		vars["target_age"] = target.person.age
	return TranslationServer.translate(text).format(vars)


## Translates a code-side string; callers apply % formatting afterwards.
static func line(text: String) -> String:
	return TranslationServer.translate(text)


## 1234567 -> "$1,234,567", -50 -> "-$50".
static func money(amount: int) -> String:
	var digits := str(absi(amount))
	var out := ""
	while digits.length() > 3:
		out = "," + digits.right(3) + out
		digits = digits.left(-3)
	return ("-$" if amount < 0 else "$") + digits + out
