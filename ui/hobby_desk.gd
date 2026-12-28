class_name HobbyDesk
extends Desk
## Runs the hobbies sheets (see HobbySheet). A step's id is the hobby's number in Hobbies.defs, or the one
## of a thing I made.

const MINE := "mine"
const ONE := "one"
const WORK := "work"
const WHO := "who"
const GIVE := "give"
const SWAP := "swap"
const NEW := "new"
const MADE := "made"
const THING := "thing"
const PRO := "pro"

var _project := ""  # what the people of WHO are asked for
var _wanted := ""  # the option that needs room, for SWAP


func open_hobby(hobby_id: String) -> void:
	_steps = [[MINE, 0]]
	_go_to(ONE, _number(hobby_id))


## The buttons of trying out for the job.
func choose(index: int) -> void:
	if _step() != PRO or index == 0:
		go_back()
		return
	var pro: Dictionary = _data().view(_state(), _hobby())["pro"]
	if _do(GameManager.do_work_option.bind("job:" + String(pro["career"]))):
		_back_to(ONE)


func _pick(what: String) -> void:
	var state := _state()
	if what.begins_with(HobbySheet.HOBBY):
		_go_to(ONE, _number(what.trim_prefix(HobbySheet.HOBBY)))
	elif what.begins_with(HobbySheet.THING):
		_go_to(THING, int(what.trim_prefix(HobbySheet.THING)))
	elif what.begins_with(HobbySheet.WHO):
		_project = what.trim_prefix(HobbySheet.WHO)
		_go_to(WHO, _id())
	elif what.begins_with(HobbySheet.PERSON):
		var person := int(what.trim_prefix(HobbySheet.PERSON))
		if _step() == GIVE:
			_act("hobby:give:%d:%d" % [_id(), person], MADE, state.find_relation(person))
		else:
			_act("hobby:work:%s:%s:%d" % [_hobby(), _project, person], ONE)
	elif what.begins_with(HobbySheet.SWAP):
		_take(_wanted + ":" + what.trim_prefix(HobbySheet.SWAP))
	elif not what.begins_with("hobby:"):
		_go_to(what, _id())
	else:
		_choose_option(what)


func _choose_option(option_id: String) -> void:
	match option_id.get_slice(":", 1):
		"start", "resume":
			if _data().has_room(_state()):
				_take(option_id)
			else:
				_wanted = option_id
				_go_to(SWAP, _id())
		"give":
			_go_to(GIVE, _id())
		"sell":
			_act(option_id, MADE)
		"rest":
			_act(option_id, MINE)
		"contest":
			if _do(GameManager.do_activity.bind(option_id)):
				if _state().pending_events.is_empty():
					_show()  # no time left this season
				else:
					_close()  # its card is up
		_:
			_act(option_id, ONE)


# Takes up a hobby, or picks it up again, and shows it.
func _take(option_id: String) -> void:
	var hobby := option_id.get_slice(":", 2)
	if not _do(GameManager.do_activity.bind(option_id)):
		return
	_steps = [[MINE, 0]]
	if hobby in _state().leisure.on_the_go:
		_steps.append([ONE, _number(hobby)])
	_show()


# Does it and goes back to that step, which tells what came of it.
func _act(option_id: String, step: String, with: Relationship = null) -> void:
	if _do(GameManager.do_activity.bind(option_id), with):
		_back_to(step)


func _back_to(step: String) -> void:
	while _steps.size() > 1 and _step() != step:
		_steps.pop_back()
	_show()


func _title_of(_named: String, _of: int) -> String:
	return TextFormat.line("Back")


func _show() -> void:
	var state := _state()
	var told := String(_banner.get("text", ""))
	var sheet := {}
	match _step():
		MINE:
			sheet = HobbySheet.mine(state, told, _pick)
			sheet["favorite"] = ["hobbies", changed.emit]
		ONE: sheet = HobbySheet.one(state, _hobby(), told, _pick)
		WORK: sheet = HobbySheet.work(state, _hobby(), _pick)
		WHO:
			var def := Projects.find(state, _hobby(), _project)
			sheet = HobbySheet.people(TextFormat.line(String(def["ask"])),
					Projects.takers(state, _hobby(), _project), _pick)
		GIVE: sheet = HobbySheet.people(TextFormat.line("Who gets it?"), Projects.takers(state, ""), _pick)
		SWAP: sheet = HobbySheet.swap(state, _pick)
		NEW: sheet = HobbySheet.fresh(state, told, _pick)
		MADE: sheet = HobbySheet.made(state, told, _pick)
		THING: sheet = HobbySheet.thing(state, _id(), _pick)
		PRO:
			_life.show_sheet(HobbySheet.go_pro(state, _data().view(state, _hobby()), go_back))
			return
	sheet["goes_back"] = _steps.size() > 1
	sheet["on_end"] = go_back
	_life.show_list(sheet)


func _data() -> Hobbies:
	return _state().hobby_data


func _hobby() -> String:
	return String(_data().defs[_id()]["id"])


func _number(hobby_id: String) -> int:
	return _data().defs.find(_data().get_def(hobby_id))
