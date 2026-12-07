extends GutTest


func test_money():
	assert_eq(Format.money(0), "$0")
	assert_eq(Format.money(999), "$999")
	assert_eq(Format.money(1000), "$1,000")
	assert_eq(Format.money(1234567), "$1,234,567")
	assert_eq(Format.money(-50), "-$50")
	assert_eq(Format.money(-1500), "-$1,500")
