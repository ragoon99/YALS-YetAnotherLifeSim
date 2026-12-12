extends GutTest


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
