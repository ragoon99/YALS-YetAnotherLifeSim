extends RefCounted
## A grown-up life with all love data for the tests about love.


static func session(seed_: int) -> LifeSession:
	var s := GameState.new_life(seed_, 2030)
	s.player.age = 34
	s.player.gender = "male"
	s.player.money = 5000
	var people := People.new()
	people.load_names("res://data/names.json")
	var interactions := Interactions.new()
	interactions.load_file("res://data/interactions.json")
	s.love_data = Love.new()
	for path: String in ["res://data/love.json", "res://data/after_dark.json"]:
		s.love_data.load_file(path)
	s.dating_data = Dating.new()
	s.dating_data.load_file("res://data/dating.json")
	s.ailments = Ailments.new()
	s.ailments.load_file("res://data/ailments.json")
	var events := EventEngine.new()
	events.load_dir("res://data/events")
	var out := LifeSession.new(s, events, people, interactions, Careers.new(), Assets.new())
	s.love.meets = "female"
	return out


static func person(state: GameState, age: int, gender := "female") -> LifeCharacter:
	var p := LifeCharacter.new()
	p.id = state.take_person_id()
	p.first_name = "Zuri"
	p.last_name = "Moyo"
	p.gender = gender
	p.age = age
	return p


static func add(state: GameState, kind: String, age: int, closeness: int,
		gender := "female") -> Relationship:
	return state.add_relation(Relationship.create(person(state, age, gender), kind, closeness, 20))
