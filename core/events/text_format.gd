class_name TextFormat
extends RefCounted
## Translates source strings and formats amounts. Text about a life is filled in by StoryText;
## this stays small, because the menu needs it before the game has loaded.

## Shown before amounts. Set from the player's country by LifeSession (and on emigration);
## money is one internal unit, so only the symbol changes.
static var currency_symbol := "$"
## When true, source strings without an English translation are collected in missing
## (test_localization.gd uses this to find text that tools/extract_strings.gd can't see).
static var track_missing := false
static var missing: Dictionary = {}


## Translates a code-side string; callers apply % formatting afterwards.
static func line(text: String) -> String:
	note(text)
	return TranslationServer.translate(text)


## 1st, 2nd, 3rd, 4th... 11th, 12th, 13th, 21st.
static func ordinal(n: int) -> String:
	var suffix := "th"
	if n % 100 < 11 or n % 100 > 13:
		match n % 10:
			1:
				suffix = "st"
			2:
				suffix = "nd"
			3:
				suffix = "rd"
	return "%d%s" % [n, suffix]


## 1234567 -> "$1,234,567", -50 -> "-$50" (with the current currency_symbol).
static func money(amount: int) -> String:
	return with_symbol(amount, currency_symbol)


## Short form for tight spaces, three digits at most: 950 -> "$950", 16812 -> "$16.8K",
## 106500 -> "$107K", 2400000 -> "$2.4M", -16812 -> "-$16.8K". Exact amounts stay in money().
static func money_short(amount: int) -> String:
	var size := absi(amount)
	if size < 1000:
		return money(amount)
	var suffixes: Array[String] = ["K", "M", "B"]
	var step := 0
	var value := _short_round(size / 1000.0)
	# 999,960 rounds to 1000K, so it moves up to 1M.
	while value >= 1000.0 and step < suffixes.size() - 1:
		step += 1
		value = _short_round(size / pow(1000.0, step + 1))
	var digits := ("%.1f" % value).trim_suffix(".0")
	return ("-" if amount < 0 else "") + currency_symbol + digits + suffixes[step]


## "Invest in the truck ($2,000)" without the price.
static func without_price(label: String) -> String:
	var at := label.rfind(" (")
	if at > 0 and label.ends_with(")") and label.substr(at).contains(currency_symbol):
		return label.left(at)
	return label


# One decimal below 100 (16.8), whole numbers above (107).
static func _short_round(value: float) -> float:
	return snappedf(value, 0.1) if value < 99.95 else roundf(value)


## 1234567 -> "1,234,567" (counts such as followers).
static func count(amount: int) -> String:
	return with_symbol(amount, "")


## "the flu" -> "The flu" (String.capitalize() would title-case every word).
static func upper_first(text: String) -> String:
	return text.left(1).to_upper() + text.substr(1)


static func lower_first(text: String) -> String:
	return text.left(1).to_lower() + text.substr(1)


## 1234567, "$" -> "$1,234,567".
static func with_symbol(amount: int, symbol: String) -> String:
	var digits := str(absi(amount))
	var out := ""
	while digits.length() > 3:
		out = "," + digits.right(3) + out
		digits = digits.left(-3)
	return ("-" if amount < 0 else "") + symbol + digits + out


## Collects text without a translation while track_missing is on.
static func note(text: String) -> void:
	if not track_missing or text.is_empty():
		return
	var en := TranslationServer.get_translation_object("en")
	if en == null or en.get_message(text) == &"":
		missing[text] = true
