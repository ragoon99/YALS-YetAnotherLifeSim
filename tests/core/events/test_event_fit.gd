extends GutTest
## Every event fits whoever it can happen to: nothing about bills for children, and no boss, pet or
## children in the text of somebody who may have none.

const MOST_FOR_A_CHILD := 60  # design money a choice may cost
## Words in an event's text -> what its condition or target must ask for (one of them).
const NEEDS := {
	"\\b([Mm]y (new )?(coworkers?|boss)|[Aa] coworker|my manager|HR)\\b":
			["has_job(", "desk_job(", "career(", "coworker", "boss", "retired(", "career_streak("],
	"\\b[Mm]y (landlord|roommate)\\b": ["rents("],
	"\\{car\\}": ["has_car("],
	"\\{home\\}": ["owns_home(", "rents(", "home_tier("],
	"\\{pet\\}": ["has_pet"],
	"\\b[Mm]y (dog|cat|parrot|raccoon)\\b|the (dog|cat) (leaves|approves)|to the cat\\b": ["has_pet"],
	"\\b[Mm]y (grand)?(children|child|kids)\\b": ["child"],
	"\\{major\\}|\\b[Pp]rofessor": ["in_school("],
	"\\{job_title\\}": ["has_job("],
	"\\b[Ss]mart fridge|\\bgroup chat|\\bvideo[- ]call|\\bsocial media": ["year >=", "on_social_media("],
}

var _engine := EventEngine.new()


func before_all() -> void:
	_engine.load_dir("res://data/events")


func test_what_the_text_names_is_there() -> void:
	for ev in _engine.events:
		if ev.get("manual", false) or ev.get("prison", false):
			continue
		var asks := "%s %s" % [ev.get("when", ""), ev.get("target", [])]
		var texts := _texts(ev)
		for words: String in NEEDS:
			var regex := RegEx.create_from_string(words)
			var one_of: Array = NEEDS[words]
			for text in texts:
				var found := regex.search(text)
				if found != null:
					assert_true(one_of.any(func(need: String) -> bool: return need in asks),
							"%s: “%s” in “%s”" % [ev["id"], found.get_string(), text])


## Also for the events that need a famous, wanted or foreign child, which no test life would be.
func test_children_have_no_grown_up_bills() -> void:
	var adults_only := RegEx.create_from_string("age >= (\\d+)")
	for ev in _engine.events:
		if ev.get("prison", false):
			continue
		var from := 0
		for found in adults_only.search_all(String(ev.get("when", ""))):
			from = maxi(from, int(found.get_string(1)))
		var choices: Array = ev.get("choices", [])
		for choice: Dictionary in choices:
			for age in range(from, Attributes.ADULT_AGE):
				assert_lte(_cost(choice, age), MOST_FOR_A_CHILD, "%s at %d" % [ev["id"], age])


func test_desk_jobs_are_careers() -> void:
	var careers := Careers.new()
	careers.load_files("res://data/careers.json", "res://data/majors.json")
	var ids := careers.careers.map(func(c: Dictionary) -> String: return c["id"])
	for id in ConditionContext.DESK_JOBS:
		assert_has(ids, id)


func test_a_doctor_who_is_free_for_me_has_no_price() -> void:
	var choices: Array = _engine.get_event("health_symptom_search")["choices"]
	var state := GameState.new()
	state.player.age = 14
	assert_eq(EventEngine.choice_hint(state, choices[1] as Dictionary), {})
	state.player.age = 30
	assert_string_contains(EventEngine.choice_hint(state, choices[1] as Dictionary)["text"], "Costs")


# Everything an event can say.
func _texts(ev: Dictionary) -> Array[String]:
	var out: Array[String] = [String(ev["text"])]
	var choices: Array = ev.get("choices", [])
	for choice: Dictionary in choices:
		out.append(String(choice["label"]))
		for part: Dictionary in [choice, choice.get("success", {}), choice.get("fail", {})]:
			out.append(String(part.get("text", "")))
	return out


# The most a choice can cost at that age.
func _cost(choice: Dictionary, age: int) -> int:
	var most := 0
	for part: Dictionary in [choice, choice.get("success", {}), choice.get("fail", {})]:
		var effects: Array = part.get("effects", [])
		for effect: Dictionary in effects:
			if effect.has("money"):
				var money: Variant = Effects.money_for_age(age, effect)
				var amount: float = (money as Array)[0] if money is Array else money
				most = maxi(most, int(-amount))
	return most
