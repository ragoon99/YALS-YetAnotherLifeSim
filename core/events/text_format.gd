class_name TextFormat
extends RefCounted
## Translates a source string and fills {placeholders} from the player.


static func format(state: GameState, text: String) -> String:
	var p := state.player
	var vars := {
		"first_name": p.first_name,
		"last_name": p.last_name,
		"name": p.full_name(),
		"age": p.age,
		"year": state.year,
	}
	return TranslationServer.translate(text).format(vars)
