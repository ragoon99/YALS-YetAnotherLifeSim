class_name Dating
extends RefCounted
## Dating chat minigame (dating.json): three rounds of picking a line. The date has a hidden
## personality from their strongest attribute; each line's style moves their interest.
## Charisma reveals the personality's tell, and at higher levels shows the interest meter.
##
## Personality: {"id", "attrs": [attribute], "tell", "loves", "likes", "hates"} (styles).
## Prompt: {"text", "lines": {style: reply}}, one reply per style that answers the prompt.

const ROUNDS := 3
const LINES_PER_ROUND := 3
const STYLES: Array[String] = ["funny", "bold", "sweet", "clever", "weird"]
const SHIFT := {"loves": 25, "likes": 10, "neutral": 0, "hates": -20}
## Interest needed to become a couple.
const SUCCESS := 60
## Starting interest: BASE_INTEREST + appeal / APPEAL_DIVISOR.
const BASE_INTEREST := 30
const APPEAL_DIVISOR := 4
const TELL_CHARISMA := 35
const METER_CHARISMA := 70

var personalities: Array[Dictionary] = []
var prompts: Array[Dictionary] = []
var reactions: Dictionary = {}  # loves/likes/neutral/hates -> Array of texts


## A missing or malformed file leaves the lists empty (DataLoader reports the error).
func load_file(path: String) -> void:
	set_data(DataLoader.load_dict(path))


func set_data(data: Dictionary) -> void:
	personalities.clear()
	prompts.clear()
	var list: Array = data.get("personalities", [])
	for p: Dictionary in list:
		personalities.append(p)
	var prompt_list: Array = data.get("prompts", [])
	for p: Dictionary in prompt_list:
		prompts.append(p)
	reactions = data.get("reactions", {})


func is_ready() -> bool:
	return not personalities.is_empty() and prompts.size() >= ROUNDS


## The personality whose attributes the date is best at.
func personality_for(person: LifeCharacter) -> Dictionary:
	var best: Dictionary = {}
	var best_value := -1
	for p in personalities:
		for attr: String in p["attrs"]:
			if person.get_attr(attr) > best_value:
				best_value = person.get_attr(attr)
				best = p
	return best


## "loves", "likes", "neutral" or "hates".
static func feeling(personality: Dictionary, style: String) -> String:
	for key: String in ["loves", "likes", "hates"]:
		if String(personality.get(key, "")) == style:
			return key
	return "neutral"


## Charisma and Looks averaged, plus a little fame, minus a criminal record (as Activities).
static func appeal(state: GameState) -> int:
	var p := state.player
	var value := (p.get_attr("charisma") + p.get_stat("looks")) / 2 \
			+ state.fame.level() / Activities.FAME_DATE_DIVISOR
	if state.legal.has_record():
		value -= Activities.RECORD_DATE_PENALTY
	return value


## {"person": LifeCharacter, "personality": Dictionary, "interest": int, "tell": String,
## "show_interest": bool, "rounds": [{"prompt", "lines": [{"text", "style"}]}]}.
func build(state: GameState, person: LifeCharacter) -> Dictionary:
	var rng := state.rng
	var charisma := state.player.get_attr("charisma")
	var personality := personality_for(person)
	var prompt_pool := prompts.duplicate()
	var rounds: Array[Dictionary] = []
	for i in ROUNDS:
		var prompt: Dictionary = prompt_pool.pop_at(rng.randi_range(0, prompt_pool.size() - 1))
		var replies: Dictionary = prompt["lines"]
		var styles := STYLES.duplicate()
		var options: Array[Dictionary] = []
		for j in LINES_PER_ROUND:
			var style: String = styles.pop_at(rng.randi_range(0, styles.size() - 1))
			options.append({"text": TextFormat.line(String(replies[style])), "style": style})
		rounds.append({"prompt": TextFormat.line(String(prompt["text"])), "lines": options})
	return {
		"person": person,
		"personality": personality,
		"interest": BASE_INTEREST + appeal(state) / APPEAL_DIVISOR,
		"tell": TextFormat.line(String(personality.get("tell", ""))) \
				if charisma >= TELL_CHARISMA else "",
		"show_interest": charisma >= METER_CHARISMA,
		"rounds": rounds,
	}


## Interest after the given picks (one line index per round).
static func interest_after(date: Dictionary, picks: Array) -> int:
	var interest := int(date["interest"])
	var rounds: Array = date["rounds"]
	for i in mini(rounds.size(), picks.size()):
		var options: Array = rounds[i]["lines"]
		var pick := int(picks[i])
		if pick >= 0 and pick < options.size():
			interest += int(SHIFT[feeling(date["personality"], options[pick]["style"])])
	return clampi(interest, 0, 100)


## A reaction text for a feeling, picked without the life's RNG (it's only flavor).
func reaction(feeling_id: String, round_index: int) -> String:
	var pool: Array = reactions.get(feeling_id, [])
	if pool.is_empty():
		return ""
	return TextFormat.line(String(pool[round_index % pool.size()]))


## Problems in dating.json data, for the content linter.
static func validate(data: Dictionary) -> Array[String]:
	var problems: Array[String] = []
	var list: Array = data.get("personalities", [])
	if list.is_empty():
		problems.append("no personalities")
	var ids := {}
	for p: Dictionary in list:
		var id := String(p.get("id", ""))
		if id.is_empty() or ids.has(id):
			problems.append("missing or duplicate personality id '%s'" % id)
		ids[id] = true
		var attrs: Array = p.get("attrs", [])
		if attrs.is_empty():
			problems.append("%s: needs attrs" % id)
		for a: Variant in attrs:
			if String(a) not in LifeConst.ATTRIBUTES:
				problems.append("%s: unknown attribute '%s'" % [id, a])
		if String(p.get("tell", "")).is_empty():
			problems.append("%s: missing tell" % id)
		var used := {}
		for key: String in ["loves", "likes", "hates"]:
			var style := String(p.get(key, ""))
			if style not in STYLES or used.has(style):
				problems.append("%s: %s must be a different style from %s" % [id, key, STYLES])
			used[style] = true
	var prompt_list: Array = data.get("prompts", [])
	if prompt_list.size() < ROUNDS:
		problems.append("need at least %d prompts" % ROUNDS)
	for i in prompt_list.size():
		var prompt: Variant = prompt_list[i]
		if not prompt is Dictionary or String((prompt as Dictionary).get("text", "")).is_empty():
			problems.append("prompt %d: missing text" % i)
			continue
		var replies: Dictionary = (prompt as Dictionary).get("lines", {})
		for style in STYLES:
			if String(replies.get(style, "")).is_empty():
				problems.append("prompt %d: no line for style '%s'" % [i, style])
	var reaction_data: Dictionary = data.get("reactions", {})
	for key: String in SHIFT:
		if (reaction_data.get(key, []) as Array).is_empty():
			problems.append("no reactions for '%s'" % key)
	return problems
