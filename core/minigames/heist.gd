class_name Heist
extends RefCounted
## Heist planner (heist.json): pick one option per step (crew, way in, tools, getaway).
## Each option shifts the crime's odds, payout, heat, arrest and murder chances, and some
## cost money up front. Then the crime is rolled once with those changes (Crimes.commit).
##
## Option: {"id", "name", "text", "success"?, "payout"? (multiplier), "heat"?, "caught"?,
## "murder"?, "cost"? (default economy), "attr"? (success from that attribute)}.

## Success from an "attr" option: (attribute - 50) / ATTR_DIVISOR.
const ATTR_DIVISOR := 200.0
const MIN_SUCCESS := 0.02
const EFFECTS: Array[String] = ["success", "payout", "heat", "caught", "murder"]

var steps: Array[Dictionary] = []


## A missing or malformed file leaves the list empty (DataLoader reports the error).
func load_file(path: String) -> void:
	set_data(DataLoader.load_dict(path))


func set_data(data: Dictionary) -> void:
	steps.clear()
	var list: Array = data.get("steps", [])
	for s: Dictionary in list:
		steps.append(s)


func is_ready() -> bool:
	return not steps.is_empty()


## The plan for a crime, with every number resolved for this player and country:
## {"crime", "base": {"success", "payout": [min, max], "heat", "caught", "murder"},
## "money", "steps": [{"id", "name", "options": [{"id", "name", "text", "cost", "success",
## "payout", "heat", "caught", "murder"}]}]}.
func plan(state: GameState, crime: Dictionary) -> Dictionary:
	var factor := Countries.factor(state, "salary")
	var range_value: Array = crime.get("payout", [0, 0])
	var base := {
		"success": Crimes.success_chance(state, crime),
		"payout": [roundi(int(range_value[0]) * factor), roundi(int(range_value[1]) * factor)],
		"heat": int(crime.get("heat", 0)),
		"caught": float(crime.get("caught", 0.5)) + state.legal.heat / Crimes.HEAT_CAUGHT_DIVISOR,
		"murder": float(crime.get("murder_chance", 0.0)),
	}
	var out_steps: Array[Dictionary] = []
	for s in steps:
		var options: Array[Dictionary] = []
		for o: Dictionary in s["options"]:
			var success := float(o.get("success", 0.0))
			if o.has("attr"):
				success += (state.player.get_attr(String(o["attr"])) - 50) / ATTR_DIVISOR
			options.append({
				"id": o["id"],
				"name": TextFormat.line(String(o["name"])),
				"text": TextFormat.line(String(o.get("text", ""))),
				"cost": roundi(int(o.get("cost", 0)) * factor),
				"success": success,
				"payout": float(o.get("payout", 1.0)),
				"heat": int(o.get("heat", 0)),
				"caught": float(o.get("caught", 0.0)),
				"murder": float(o.get("murder", 0.0)),
			})
		out_steps.append({"id": s["id"], "name": TextFormat.line(String(s["name"])),
				"options": options})
	return {"crime": crime["id"], "base": base, "money": state.player.money, "steps": out_steps}


## The plan's numbers for some picks (step id -> option id; missing steps count as nothing):
## {"success", "payout": [min, max], "heat", "caught", "murder", "cost", "complete": bool,
## "affordable": bool, "mods": {} for Crimes.commit}.
static func summarize(plan_data: Dictionary, picks: Dictionary) -> Dictionary:
	var base: Dictionary = plan_data["base"]
	var mods := {"success": 0.0, "payout": 1.0, "heat": 0, "caught": 0.0, "murder": 0.0}
	var cost := 0
	var complete := true
	for s: Dictionary in plan_data["steps"]:
		var option := _option(s, String(picks.get(s["id"], "")))
		if option.is_empty():
			complete = false
			continue
		cost += int(option["cost"])
		mods["success"] += float(option["success"])
		mods["payout"] *= float(option["payout"])
		mods["heat"] += int(option["heat"])
		mods["caught"] += float(option["caught"])
		mods["murder"] += float(option["murder"])
	var payout_range: Array = base["payout"]
	return {
		"success": clampf(float(base["success"]) + mods["success"], MIN_SUCCESS,
				Crimes.MAX_SUCCESS),
		"payout": [roundi(int(payout_range[0]) * mods["payout"]),
				roundi(int(payout_range[1]) * mods["payout"])],
		"heat": maxi(int(base["heat"]) + mods["heat"], 0),
		"caught": clampf(float(base["caught"]) + mods["caught"], 0.0, 1.0),
		"murder": clampf(float(base["murder"]) + mods["murder"], 0.0, 1.0),
		"cost": cost,
		"complete": complete,
		"affordable": cost <= int(plan_data["money"]),
		"mods": mods,
	}


## Problems in heist.json data, for the content linter.
static func validate(data: Dictionary) -> Array[String]:
	var problems: Array[String] = []
	var list: Array = data.get("steps", [])
	if list.is_empty():
		problems.append("no steps")
	var step_ids := {}
	for s: Dictionary in list:
		var sid := String(s.get("id", ""))
		if sid.is_empty() or step_ids.has(sid):
			problems.append("missing or duplicate step id '%s'" % sid)
		step_ids[sid] = true
		if String(s.get("name", "")).is_empty():
			problems.append("%s: missing name" % sid)
		var options: Array = s.get("options", [])
		if options.size() < 2:
			problems.append("%s: needs at least 2 options" % sid)
		var ids := {}
		for o: Dictionary in options:
			var oid := String(o.get("id", ""))
			if oid.is_empty() or ids.has(oid):
				problems.append("%s: missing or duplicate option id '%s'" % [sid, oid])
			ids[oid] = true
			for key: String in ["name", "text"]:
				if String(o.get(key, "")).is_empty():
					problems.append("%s.%s: missing %s" % [sid, oid, key])
			if o.has("attr") and String(o["attr"]) not in LifeConst.ATTRIBUTES:
				problems.append("%s.%s: unknown attribute '%s'" % [sid, oid, o["attr"]])
			if float(o.get("payout", 1.0)) <= 0.0 or int(o.get("cost", 0)) < 0:
				problems.append("%s.%s: payout must be > 0 and cost >= 0" % [sid, oid])
			for key: String in o:
				if key not in EFFECTS and key not in ["id", "name", "text", "cost", "attr"]:
					problems.append("%s.%s: unknown key '%s'" % [sid, oid, key])
	return problems


static func _option(s: Dictionary, option_id: String) -> Dictionary:
	for o: Dictionary in s["options"]:
		if o["id"] == option_id:
			return o
	return {}
