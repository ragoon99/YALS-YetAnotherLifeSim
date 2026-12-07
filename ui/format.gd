class_name Format
extends RefCounted
## Display formatting shared by screens.


## 1234567 -> "$1,234,567", -50 -> "-$50".
static func money(amount: int) -> String:
	var digits := str(absi(amount))
	var out := ""
	while digits.length() > 3:
		out = "," + digits.right(3) + out
		digits = digits.left(-3)
	return ("-$" if amount < 0 else "$") + digits + out
