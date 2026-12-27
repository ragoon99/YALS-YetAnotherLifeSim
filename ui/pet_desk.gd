class_name PetDesk
extends RefCounted
## Runs the sheets about my pets (see PetSheets): keeps the way back, passes what I do to
## GameManager and tells what came of it on the sheet itself. main.gd gives it the life screen, and
## choose() the index of the button that was tapped.

## Steps that open: a pet's page, picking a trick, the show, one more good year, giving it away,
## getting a pet, asking for one, naming a new one, and what they cost.
const PAGE := "page"
const TRICKS := "tricks"
const SHOW := "show"
const GOOD := "good"
const LEAVE := "leave"
const NEW := "new"
const ASK := "ask"
const NAME := "name"
const COSTS := "costs"

## The life changed: the pages need a refresh.
signal changed
## An option was picked, for the repeat pill.
signal picked(activity_id: String, option_id: String)
## The sheet is done with.
signal closed

var _life: LifeScreen
# Gives chips for what changed since a LifeSession.snapshot().
var _changes: Callable
var _steps: Array[Array] = []  # [step, pet id], the open one last
var _banner: Dictionary = {}
var _options: Array[Dictionary] = []
var _name := ""  # picked for a new pet
var _told := ""  # how it came to me


func _init(life: LifeScreen, changes: Callable) -> void:
	_life = life
	_changes = changes


## told: what just happened, for a pet that needs a name.
func open(step: String, pet_id := 0, told := "") -> void:
	_steps = [[step, pet_id]]
	_banner = {}
	_told = told
	_show()


## The button at index was tapped.
func choose(index: int) -> void:
	var pet_id := int(_steps[-1][1])
	match String(_steps[-1][0]):
		NAME:
			GameManager.name_pet(pet_id, _name)
			_banner = {}
			_steps = [[PAGE, pet_id]]
			changed.emit()
			_show()
		COSTS:
			if index < _options.size():
				_go_to(PAGE, int(_options[index]["id"]))
			else:
				_close()
		SHOW:
			if index == 0:
				go_back()
			else:
				_do("pets:show:%d" % pet_id)
		LEAVE:
			if index == 0:
				_give_away(pet_id)
			else:
				go_back()
		_:
			if index >= _options.size():  # "Close" or "Not now"
				if _steps.size() > 1 and _steps[-1][0] != PAGE:
					go_back()
				else:
					_close()
			elif _options[index].has("open"):
				_go_to(_options[index]["open"], pet_id)
			else:
				_do(_options[index]["id"])


## Back or a tap outside: false when that closes the sheet, true when it went back a step.
func go_back() -> bool:
	if _steps[-1][0] == NAME:  # it keeps the name it came with
		GameManager.name_pet(int(_steps[-1][1]), "")
		changed.emit()
	if _steps.size() < 2:
		_close()
		return false
	_steps.pop_back()
	_banner = {}
	_show()
	return true


func _go_to(step: String, pet_id: int) -> void:
	_steps.append([step, pet_id])
	_banner = {}
	_show()


func _state() -> GameState:
	return GameManager.session.state


func _close() -> void:
	_life.hide_modal()
	closed.emit()


func _do(option_id: String) -> void:
	var state := _state()
	var before := GameManager.session.snapshot()
	if option_id.begins_with("pets:play:"):
		picked.emit("pets", option_id)
	state.leisure.extra = {}
	var text := GameManager.do_activity(option_id)
	var chips: Array[Dictionary] = []
	chips.append_array(state.leisure.extra.get("chips", []) as Array)
	chips.append_array(_changes.call(before) as Array)
	changed.emit()
	if GameManager.session.is_over() or GameManager.session.in_court():
		_close()
		return
	for pet in state.leisure.pets:
		if pet["new"]:
			_told = text
			_steps = [[NAME, int(pet["id"])]]
			_show()
			return
	_banner = {"text": text, "chips": chips}
	if _steps[-1][0] in [TRICKS, SHOW, GOOD]:
		_steps.pop_back()  # told on its page
	elif option_id.begins_with("pets:vet:") \
			and not PetMoments.good_year_options(state, state.leisure.get_pet(_steps[-1][1])).is_empty():
		_steps.append([GOOD, _steps[-1][1]])  # under what the vet said
	_show()


func _give_away(pet_id: int) -> void:
	var before := GameManager.session.snapshot()
	var text := GameManager.do_activity("pets:rehome:%d" % pet_id)
	changed.emit()
	var chips: Array[Dictionary] = _changes.call(before)
	_life.show_result(text, "", chips)


func _back() -> Array:
	if _steps.size() < 2:
		return []
	var before := _steps[-2]
	var title := TextFormat.line("My pets") if before[0] == COSTS \
			else String(_state().leisure.get_pet(int(before[1])).get("name", ""))
	return [title, go_back]


func _show() -> void:
	var state := _state()
	var data := state.pet_data
	var pet_id := int(_steps[-1][1])
	var view := data.view(state, pet_id)
	_options = []
	var sheet := {}
	match String(_steps[-1][0]):
		PAGE:
			_options.assign(view["cards"])
			if Pets.can_rehome(state, view):
				_options.append({"open": LEAVE})
			sheet = PetSheets.page(state, view, _banner, _back())
		TRICKS:
			_options = data.lessons(state, pet_id)
			sheet = PetSheets.tricks(view, _options, _back())
		SHOW:
			sheet = PetSheets.pet_show(view, Pets.show_facts(state, state.leisure.get_pet(pet_id)),
					_back())
		GOOD:
			_options = PetMoments.good_year_options(state, state.leisure.get_pet(pet_id))
			sheet = PetSheets.good_year(state, view, _options, _banner, _back())
		LEAVE:
			sheet = PetSheets.new_home(view, _back())
		NEW:
			_options = data.new_options(state)
			sheet = PetSheets.get_one(state, data.prompt(state), _options, _banner)
		ASK:
			_options = PetMoments.ask_options(state)
			sheet = PetSheets.ask(state, _options, _banner)
		NAME:
			sheet = PetSheets.name_it(view, data.some_names(state, state.leisure.get_pet(pet_id)), _told,
					func(name: String) -> void: _name = name)
		COSTS:
			var costs := data.costs(state)
			_options.assign(costs["pets"])
			sheet = PetSheets.costs(costs)
	_life.show_sheet(sheet)
