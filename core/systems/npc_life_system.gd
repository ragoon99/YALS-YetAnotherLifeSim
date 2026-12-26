class_name NpcLifeSystem
extends LifeSystem
## Yearly: everyone the player knows lives a year of their own life (see NpcLife).
## Only the MAX_LINES most important changes reach the feed, closest people first; the rest
## still happen. Some changes queue a reaction event (data/events/npc_life.json, "manual").

const MAX_LINES := 3
## Feed priority bonus for family and partners over friends and classmates.
const FAMILY_PRIORITY := 30
## Reactions: at most one a year, only from people at least this close.
const REACTION_CHANCE := 0.35
const REACTION_MIN_CLOSENESS := 35
## Change type -> manual event id.
const REACTIONS := {
	NpcLife.MARRIED: "npc_wedding_invite",
	NpcLife.BABY: "npc_new_baby",
	NpcLife.FIRED: "npc_fired_help",
	NpcLife.PROMOTED: "npc_promotion_party",
	NpcLife.RETIRED: "npc_retirement_party",
	NpcLife.MOVED_AWAY: "npc_moving_away",
	NpcLife.MOVED_BACK: "npc_moved_back",
	NpcLife.DIVORCED: "npc_divorce_comfort",
	NpcLife.FELL_ILL: "npc_illness_visit",
}
## Grandchild births use their own reaction.
const GRANDCHILD_REACTION := "npc_grandchild_born"

var people: People
## Reactions are queued only if this engine has them (tests may load a few events only).
var events: EventEngine


func _init(people_factory: People, event_engine: EventEngine = null) -> void:
	people = people_factory
	events = event_engine


func on_year(state: GameState) -> void:
	var news: Array[Dictionary] = []
	# A copy: grandchildren born this year join state.relations while we loop.
	for r in state.living():
		for change in NpcLife.advance(state, r, people):
			if r.kind in Crew.KINDS:
				Crew.note_life(state, r, change["type"])  # told on the Work page
				continue
			news.append({"relation": r, "type": change["type"], "text": change["text"],
					"priority": _priority(r)})
	news.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return int(a["priority"]) > int(b["priority"]))
	for item: Dictionary in news.slice(0, MAX_LINES):
		state.log_with({"person": (item["relation"] as Relationship).person.id}, String(item["text"]))
	_maybe_react(state, news)


static func _priority(r: Relationship) -> int:
	return r.closeness + (FAMILY_PRIORITY if r.is_family() or r.is_romantic() else 0)


# Queues a reaction for the most important change that has one.
func _maybe_react(state: GameState, news: Array[Dictionary]) -> void:
	if state.legal.in_prison():
		return
	for item in news:
		var r: Relationship = item["relation"]
		var type := String(item["type"])
		if not REACTIONS.has(type) or r.closeness < REACTION_MIN_CLOSENESS:
			continue
		if not state.rng.chance(REACTION_CHANCE):
			return
		var id := String(REACTIONS[type])
		if type == NpcLife.BABY and r.kind == "child":
			id = GRANDCHILD_REACTION
		if events == null or events.get_event(id).is_empty():
			return
		if not Conditions.evaluate(String(events.get_event(id).get("when", "")), state):
			continue
		state.pending_events.append({"id": id, "target": r.person.id})
		return
