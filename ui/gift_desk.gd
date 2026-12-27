class_name GiftDesk
extends Desk
## Runs the sheets about my birthday gifts and the shelf of the ones I kept (see GiftSheets).

## Steps that open: this year's box, one gift, who gets it, my keepsakes, and what makes room on the
## full shelf.
const BOX := "box"
const GIFT := "gift"
const PASS := "pass"
const SHELF := "shelf"
const SWAP := "swap"

var _options: Array[Dictionary] = []
var _takers: Array[Relationship] = []
var _picked := -1  # on the shelf


func choose(index: int) -> void:
	match _step():
		BOX:
			var gifts: Array = _state().leisure.gifts["list"]
			if index < gifts.size():
				_go_to(GIFT, int(gifts[index]["id"]))
			elif index == gifts.size() and not _state().leisure.gifts["thanked"]:
				_do(func() -> String:
					var count := GameManager.thank_for_gifts()
					return TextFormat.line("I thanked everyone. They pretended it was nothing.") if count > 1 \
							else TextFormat.line("I said thank you, and meant most of it."))
				_show()
			else:
				_close()
		GIFT:
			if index >= _options.size():
				go_back()
				return
			var option := String(_options[index]["id"])
			if option == "pass":
				_go_to(PASS, _id())
			elif option == "keep" and _state().leisure.keepsakes.size() >= GiftBox.ROOM:
				_picked = -1
				_go_to(SWAP, _id())
			else:
				_deal(option)
		PASS:
			if index < _takers.size():
				_deal("pass:%d" % _takers[index].person.id, _takers[index])
			else:
				go_back()
		SWAP:
			if index == 0 and _picked >= 0:
				_deal("keep:%d" % _picked)
			else:
				go_back()
		SHELF:
			_close()


# Does something with the gift and tells it on the box.
func _deal(option: String, with: Relationship = null) -> void:
	var id := _id()
	var giver := with
	if giver == null:
		giver = _state().find_relation(int(GiftBox.find(_state(), id)["from"]))
	if _do(GameManager.do_gift.bind(id, option), giver):
		_steps.assign(_steps.filter(func(step: Array) -> bool: return step[0] == BOX))
		if _steps.is_empty():
			_steps = [[BOX, 0]]
		_show()


func _title_of(step: String, id: int) -> String:
	if step == GIFT:
		return GiftBox.view(_state(), GiftBox.find(_state(), id))["name"]
	return GiftBox.title(_state().player.age)


func _show() -> void:
	var state := _state()
	var sheet := {}
	match _step():
		BOX:
			sheet = GiftSheets.box(GiftBox.box(state), _banner, _back())
		GIFT:
			var gift := GiftBox.find(state, _id())
			_options = GiftBox.options(state, gift)
			sheet = GiftSheets.gift(GiftBox.view(state, gift), _options, _back())
		PASS:
			_takers = GameManager.session.gift_takers(_id())
			sheet = GiftSheets.takers(GiftBox.view(state, GiftBox.find(state, _id())), _takers, _back())
		SHELF:
			sheet = GiftSheets.shelf(GiftBox.shelf(state), {}, Callable(), _back())
		SWAP:
			sheet = GiftSheets.shelf(GiftBox.shelf(state), GiftBox.view(state,
					GiftBox.find(state, _id())), func(at: int) -> void: _picked = at, _back())
	_life.show_sheet(sheet)
