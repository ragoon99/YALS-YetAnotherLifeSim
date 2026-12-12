extends GutTest


func test_money_short() -> void:
	assert_eq(TextFormat.money_short(950), "$950")
	assert_eq(TextFormat.money_short(16812), "$16.8K")
	assert_eq(TextFormat.money_short(-16812), "-$16.8K")
	assert_eq(TextFormat.money_short(106_500), "$107K")
	assert_eq(TextFormat.money_short(99_960), "$100K")
	assert_eq(TextFormat.money_short(2_400_000), "$2.4M")
	assert_eq(TextFormat.money_short(5_000_000), "$5M")
	assert_eq(TextFormat.money_short(999_960), "$1M")
	assert_eq(TextFormat.money_short(1_250_000_000), "$1.3B")


func test_money() -> void:
	assert_eq(TextFormat.money(0), "$0")
	assert_eq(TextFormat.money(999), "$999")
	assert_eq(TextFormat.money(1000), "$1,000")
	assert_eq(TextFormat.money(1234567), "$1,234,567")
	assert_eq(TextFormat.money(-50), "-$50")
	assert_eq(TextFormat.money(-1500), "-$1,500")


func test_ordinal_suffixes() -> void:
	var expected := {1: "1st", 2: "2nd", 3: "3rd", 4: "4th", 11: "11th", 12: "12th", 13: "13th",
			21: "21st", 22: "22nd", 101: "101st", 111: "111th"}
	for n: int in expected:
		assert_eq(TextFormat.ordinal(n), expected[n])
