class_name LifeSystem
extends RefCounted
## Base for yearly systems (aging, finance, career…). TimeService calls them in order.


func on_year(_state: GameState) -> void:
	pass


## The part of the books for what it does to my money without saying so itself (see Ledger).
func money_part() -> String:
	return "event"
