class_name LifeSystem
extends RefCounted
## Base for yearly systems (aging, finance, career…). TimeService calls them in order.


func on_year(_state: GameState) -> void:
	pass
