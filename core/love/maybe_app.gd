class_name MaybeApp
extends RefCounted
## "Maybe", the dating app: MOST people to look at a year, about my age. One in six isn't who they
## say, which a sharp eye sees in the picture. A match leads to a first date with the dating chat.

const ID := "maybe"
const MOST := 5
const FAKES := 1.0 / 6.0
const SHARP := 45  # Perception
const MATCH_DC := 35
const DATE := "minigame:date:match"


## Whether it's on my phone: grown up, after dark isn't switched off, and phones have it by now.
static func is_on(state: GameState) -> bool:
	return state.love_data != null and state.love_data.is_ready() and Love.after_dark(state) \
			and state.year >= int(state.love_data.data["maybe"]["from_year"])


static func left(state: GameState) -> int:
	return maxi(MOST - state.love.looked, 0) + int(state.love.tonight.has("profile"))


## Whoever is on the screen: {"person", "line", "tags", "odd" ("" without one, or when I don't see
## it), "odds"}, {} when I've seen everybody.
static func current(state: GameState, people: People) -> Dictionary:
	if not is_on(state) or Nights.meets(state).is_empty():
		return {}
	if not state.love.tonight.has("profile"):
		if left(state) == 0:
			return {}
		_next(state, people)
	var tonight := state.love.tonight
	var profile: Dictionary = state.love_data.data["profiles"][tonight["profile"]]
	var who := Relationship.create(tonight["person"] as LifeCharacter, "stranger", 30, 0)
	var sharp := state.player.get_attr("perception") >= SHARP
	return {"person": who.person, "line": StoryText.format(state, profile["line"], who),
			"tags": (profile["tags"] as Array).map(func(t: Variant) -> String:
				return TextFormat.line(String(t))),
			"odd": StoryText.format(state, profile["odd"], who) if tonight["fake"] and sharp else "",
			"odds": roundi(match_chance(state) * 100.0)}


static func match_chance(state: GameState) -> float:
	return clampf(Attributes.check_chance(Dating.appeal(state), MATCH_DC), 0.1, 0.9)


static func _next(state: GameState, people: People) -> void:
	var profiles: Array = state.love_data.data["profiles"]
	var person := Nights.somebody(state, people)
	var fake := state.rng.chance(FAKES)
	var fits: Array[int] = []
	var all: Array[int] = []
	for i in profiles.size():
		var p: Dictionary = profiles[i]
		if fake != p.has("odd") or person.age < int(p.get("from", 0)) or person.age > int(p.get("until", 200)):
			continue
		all.append(i)
		if i not in state.love.profiles:
			fits.append(i)
	if fits.is_empty():
		for i in all:
			state.love.profiles.erase(i)
		fits = all
	var at: int = state.rng.pick(fits)
	state.love.profiles.append(at)
	state.love.looked += 1  # counts once I've seen them: closing the app brings nobody new
	state.love.tonight = {"person": person, "profile": at, "fake": fake, "place": ID}


## "no" or "maybe". {"text", "icon", "next": DATE after a match, or ""}.
static func swipe(state: GameState, yes: bool) -> Dictionary:
	if not state.love.tonight.has("profile"):
		return {}
	var tonight := state.love.tonight
	var data := state.love_data.data
	state.love.tonight = {}
	if not yes:
		return {"text": "", "icon": "phone", "next": ""}
	var who := Relationship.create(tonight["person"] as LifeCharacter, "stranger", 30, 0)
	if not state.rng.chance(match_chance(state)):
		return {"text": StoryText.format(state, data["maybe"]["no"], who), "icon": "broken", "next": ""}
	if tonight["fake"]:
		var truth := StoryText.format(state, data["profiles"][tonight["profile"]]["truth"], who)
		state.player.add_stat("happiness", -2)
		state.log_entry(truth)
		return {"text": truth, "icon": "mask", "next": ""}
	state.love.tonight = {"match": who.person}
	return {"text": StoryText.format(state, data["maybe"]["yes"], who), "icon": "heart", "next": DATE}
