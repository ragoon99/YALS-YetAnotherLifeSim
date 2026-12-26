class_name Gifts
extends RefCounted
## Gifts both ways (gifts.json), plus inheritances.
## The player gives gifts in three tiers (person interactions with "special": "gift").
## A gift that matches what the person likes counts for more and reveals that like.
## Once a year (GiftSystem) people give the player birthday gifts: whether and how much
## depends on closeness, their kind, and whether the player gave them a gift lately.
## Now and then somebody really close gives a piece for my collection instead (see Presents).
## When a parent or grandparent dies, the player inherits a share weighted by closeness.
##
## Data: "givers": {kind: base yearly chance}, "cash": [cheap, thoughtful, generous] amounts,
## "likes": [{"id", "name", "attr", "cheap": [items], "thoughtful": [...], "generous": [...]}],
## where an item is a string or {"text", "from_year"} for things that only exist from that year;
## "handmade": [items from young children], "snubs": [passive-aggressive items].
## Items start lowercase with an article ("a signed novel"), since text uses them mid-sentence.

enum Tier { CHEAP, THOUGHTFUL, GENEROUS }

const TIER_KEYS: Array[String] = ["cheap", "thoughtful", "generous"]
## Player gifts: closeness gained per tier, and the multiplier when the gift fits.
const GIVE_CLOSENESS: Array[int] = [4, 8, 14]
const FIT_MULTIPLIER := 1.75
## Chance a gift fits without knowing the person's like: base + charisma / CHARISMA_DIVISOR.
const FIT_BASE_CHANCE := 0.2
const CHARISMA_DIVISOR := 250.0
## Received gifts: happiness per tier (all gifts together add at most MAX_YEAR_HAPPINESS), and
## the XP the year's first generous item gives in its like's attribute.
const RECEIVE_HAPPINESS: Array[int] = [1, 3, 6]
const MAX_YEAR_HAPPINESS := 8
const GENEROUS_XP := 1.0
## A gift from someone the player gifted within this many years counts as reciprocity.
const RECIPROCITY_YEARS := 1
const RECIPROCITY_CHANCE := 0.25
const RECIPROCITY_SCORE := 10
const ROMANTIC_SCORE := 10
const SCORE_NOISE := 15
const THOUGHTFUL_SCORE := 55
const GENEROUS_SCORE := 85
## Below this closeness, someone who still gives a gift gives a snub.
const SNUB_CLOSENESS := 30
const SNUB_HAPPINESS := -2
## Closeness below MIN_CHANCE_CLOSENESS gives no gifts; full base chance from FULL_CHANCE_CLOSENESS.
const MIN_CHANCE_CLOSENESS := 10
const FULL_CHANCE_CLOSENESS := 60
## Givers younger than this give handmade things.
const HANDMADE_MAX_AGE := 12
const MIN_GIVER_AGE := 4
## Adults (player 10+) get cash from these kinds half of the time.
const CASH_KINDS: Array[String] = ["mother", "father", "grandmother", "grandfather"]
const CASH_MIN_AGE := 10
const CASH_SHARE := 0.5
## Small gifts all share one line: the best one, then this many by name.
const NAMED_GIFTS := 3
## Inheritance: estate range (default economy) per kind, the share the player gets while the
## deceased's partner (the other parent or grandparent) lives, and the closeness rules.
const ESTATES := {
	"mother": [3000, 30000], "father": [3000, 30000],
	"grandmother": [1000, 15000], "grandfather": [1000, 15000],
}
const SURVIVING_PARTNER_SHARE := 0.3
const CUT_OUT_CLOSENESS := 20
const MIN_WEIGHT := 0.15
## Wills from relatives at least this close count toward "favorite_heir" (The Favorite
## milestone), which needs FAVORITE_WILLS of them.
const FAVORITE_CLOSENESS := 95
const FAVORITE_WILLS := 3
const FULL_WEIGHT_CLOSENESS := 80
const PARTNERS := {
	"mother": "father", "father": "mother",
	"grandmother": "grandfather", "grandfather": "grandmother",
}

var givers: Dictionary = {}
var cash: Array[int] = [10, 30, 120]
var likes: Array[Dictionary] = []
var handmade: Array[String] = []
var snubs: Array[String] = []

var _by_id: Dictionary = {}


## A missing or malformed file leaves the catalog empty (DataLoader reports the error).
func load_file(path: String) -> void:
	set_data(DataLoader.load_dict(path))


func set_data(data: Dictionary) -> void:
	likes.clear()
	handmade.clear()
	snubs.clear()
	_by_id.clear()
	var saved_givers: Dictionary = data.get("givers", {})
	givers = saved_givers.duplicate()
	var saved_cash: Array = data.get("cash", [10, 30, 120])
	cash.assign(saved_cash.map(func(v: Variant) -> int: return int(v)))
	var list: Array = data.get("likes", [])
	for def: Dictionary in list:
		likes.append(def)
		_by_id[def["id"]] = def
	var handmade_list: Array = data.get("handmade", [])
	handmade.assign(handmade_list)
	var snub_list: Array = data.get("snubs", [])
	snubs.assign(snub_list)


## Problems in gifts.json likes: every tier needs a list whose items are strings or
## {"text", "from_year"}, with at least one string so a 1950 life has something to give.
static func validate(data: Dictionary) -> Array[String]:
	var problems: Array[String] = []
	var list: Array = data.get("likes", [])
	if list.is_empty():
		problems.append("no likes")
	for def: Dictionary in list:
		var id := String(def.get("id", "?"))
		for key in TIER_KEYS:
			var items: Array = def.get(key, [])
			var timeless := 0
			for entry: Variant in items:
				if typeof(entry) == TYPE_STRING:
					timeless += 1
				elif typeof(entry) != TYPE_DICTIONARY \
						or typeof((entry as Dictionary).get("text")) != TYPE_STRING \
						or typeof((entry as Dictionary).get("from_year")) not in [TYPE_INT, TYPE_FLOAT]:
					problems.append("%s.%s: items are text or {text, from_year}" % [id, key])
			if timeless == 0:
				problems.append("%s.%s: needs an item without from_year" % [id, key])
	return problems


func is_ready() -> bool:
	return not likes.is_empty()


## Translated name of a like ("books").
func like_name(like_id: String) -> String:
	var def: Dictionary = _by_id.get(like_id, {})
	return TextFormat.line(String(def.get("name", like_id)))


## Gives r a like if they have none yet (people made before gifts existed, or new people).
func ensure_like(state: GameState, r: Relationship) -> void:
	if r.likes.is_empty() and is_ready():
		r.likes = String(state.rng.pick(likes)["id"])


## Untranslated item of this like and tier, picked at random.
func item(state: GameState, like_id: String, tier: int) -> String:
	var def: Dictionary = _by_id.get(like_id, likes[0])
	var items: Array = []
	for entry: Variant in def.get(TIER_KEYS[tier], []):
		if typeof(entry) == TYPE_STRING:
			items.append(entry)
		elif state.launched(entry as Dictionary):
			items.append((entry as Dictionary)["text"])
	return String(state.rng.pick(items)) if not items.is_empty() else "a gift"


## The player gives r a gift of this tier. Logs and returns the text.
func give(state: GameState, r: Relationship, tier: int, closeness_scale: float) -> String:
	ensure_like(state, r)
	state.player.money -= cost(state, tier)
	var fits := r.likes_known or state.rng.chance(fit_chance(state))
	var like_id := r.likes if fits else _other_like(state, r.likes)
	var gift := TextFormat.line(item(state, like_id, tier))
	var gain := float(GIVE_CLOSENESS[tier]) * (FIT_MULTIPLIER if fits else 1.0)
	r.add_closeness(roundi(gain * closeness_scale))
	Kindness.apply(r, Kindness.GIFT, {Kindness.HAPPINESS:
			Kindness.LOVED_GIFT_HAPPINESS if fits else Kindness.GIFT_HAPPINESS})
	r.player_gift_age = state.player.age
	var name := r.person.first_name
	var text: String
	if fits and not r.likes_known:
		r.likes_known = true
		text = TextFormat.line("I gave %s %s. Their face lit up. Note to self: %s loves %s.") \
				% [name, gift, name, like_name(r.likes)]
	elif fits:
		text = TextFormat.line("I gave %s %s. I know them well, and it shows.") % [name, gift]
	else:
		text = TextFormat.line("I gave %s %s. They said 'oh, how nice' in a voice I didn't love.") \
				% [name, gift]
	state.log_entry(text)
	return text


static func cost(state: GameState, tier: int) -> int:
	return Countries.scale_money(state, [20, 50, 300][tier])


static func fit_chance(state: GameState) -> float:
	return clampf(FIT_BASE_CHANCE + state.player.get_attr("charisma") / CHARISMA_DIVISOR, 0.0, 0.9)


## Chance r gives the player a gift this year.
func give_chance(state: GameState, r: Relationship) -> float:
	if r.person.age < MIN_GIVER_AGE:
		return 0.0
	var base := float(givers.get(r.kind, 0.0))
	var t := inverse_lerp(MIN_CHANCE_CLOSENESS, FULL_CHANCE_CLOSENESS, r.closeness)
	var chance := base * clampf(t, 0.0, 1.0)
	if base > 0.0 and reciprocates(state, r):
		chance += RECIPROCITY_CHANCE
	return minf(chance, 1.0)


static func reciprocates(state: GameState, r: Relationship) -> bool:
	return state.player.age - r.player_gift_age <= RECIPROCITY_YEARS


## Yearly birthday gifts. Returns [{"relation", "tier" (-1 = snub), "item", "cash"}],
## best first, after applying them and logging them.
func birthday(state: GameState) -> Array[Dictionary]:
	var received: Array[Dictionary] = []
	if not is_ready() or state.player.age < 1:
		return received
	var happiness_before := state.player.get_stat("happiness")
	var giver := Presents.maybe(state)
	for r in state.living():
		ensure_like(state, r)
		if r != giver and state.rng.chance(give_chance(state, r)):
			received.append(_receive(state, r, received))
	var gained := state.player.get_stat("happiness") - happiness_before
	if gained > MAX_YEAR_HAPPINESS:
		state.player.add_stat("happiness", MAX_YEAR_HAPPINESS - gained)
	received.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			return int(a["tier"]) > int(b["tier"]))
	_log_received(state, received, giver != null)
	if giver != null:
		Presents.note(state, giver)  # last, so it's on top
	return received


## Inheritance from relations who died since their estate was last settled. Returns the total.
func settle_estates(state: GameState) -> int:
	var total := 0
	for r in state.relations:
		if r.is_alive() or r.estate_settled:
			continue
		r.estate_settled = true
		if ESTATES.has(r.kind) and r.died_at != Relationship.UNKNOWN_DEATH:
			total += _inherit(state, r)
	return total


## Share of an estate the player gets from r: 0 below CUT_OUT_CLOSENESS, then MIN_WEIGHT..1.
static func estate_weight(r: Relationship) -> float:
	if r.closeness < CUT_OUT_CLOSENESS:
		return 0.0
	var t := inverse_lerp(CUT_OUT_CLOSENESS, FULL_WEIGHT_CLOSENESS, r.closeness)
	return lerpf(MIN_WEIGHT, 1.0, clampf(t, 0.0, 1.0))


# so_far: gifts already received this year (only the first generous item gives XP).
func _receive(state: GameState, r: Relationship, so_far: Array[Dictionary]) -> Dictionary:
	var p := state.player
	var out := {"relation": r, "tier": Tier.CHEAP, "item": "", "cash": 0}
	if r.closeness < SNUB_CLOSENESS:
		out["tier"] = -1
		out["item"] = String(state.rng.pick(snubs)) if not snubs.is_empty() else "a card"
		p.add_stat("happiness", SNUB_HAPPINESS)
		r.last_gift = out["item"]
		return out
	var score := r.closeness + state.rng.randi_range(-SCORE_NOISE, SCORE_NOISE)
	if reciprocates(state, r):
		score += RECIPROCITY_SCORE
	if r.is_romantic():
		score += ROMANTIC_SCORE
	var tier := Tier.CHEAP
	if score >= GENEROUS_SCORE:
		tier = Tier.GENEROUS
	elif score >= THOUGHTFUL_SCORE:
		tier = Tier.THOUGHTFUL
	out["tier"] = tier
	if r.person.age <= HANDMADE_MAX_AGE and not handmade.is_empty():
		out["item"] = String(state.rng.pick(handmade))
		p.add_stat("happiness", RECEIVE_HAPPINESS[Tier.THOUGHTFUL])
	elif r.kind in CASH_KINDS and p.age >= CASH_MIN_AGE and state.rng.chance(CASH_SHARE):
		var amount := roundi(cash[tier] * (0.75 + state.rng.randf() * 0.75))
		out["cash"] = Countries.scale_money(state, amount)
		p.money += int(out["cash"])
		p.add_stat("happiness", RECEIVE_HAPPINESS[tier])
	else:
		# The giver picks from the player's side: a random like, weighted to nothing.
		var like: Dictionary = state.rng.pick(likes)
		out["item"] = item(state, String(like["id"]), tier)
		p.add_stat("happiness", RECEIVE_HAPPINESS[tier])
		var had_generous := so_far.any(func(g: Dictionary) -> bool:
				return int(g["tier"]) == Tier.GENEROUS and int(g["cash"]) == 0)
		if tier == Tier.GENEROUS and not had_generous:
			Attributes.add_xp(p, String(like.get("attr", "logic")), GENEROUS_XP)
	r.last_gift = out["item"] if out["cash"] == 0 else ""
	return out


# "For my birthday, Imani gave me a novel. Also socks, $20 in cash and 2 cards."; a snub has a line
# of its own. present: a real one is logged above it.
func _log_received(state: GameState, received: Array[Dictionary], present: bool) -> void:
	var kind := received.filter(func(g: Dictionary) -> bool: return int(g["tier"]) >= 0)
	if kind.size() < received.size():
		var snub: Dictionary = received[kind.size()]
		_log_gift(state, snub, TextFormat.line("For my birthday, %s gave me %s. Message received.")
				% [_giver_name(snub), TextFormat.line(snub["item"])])
	if kind.is_empty():
		return
	var text := ""
	var also := kind
	if not present:
		text = _best_text(kind[0])
		also = kind.slice(1)
	if not also.is_empty():
		text = (text + " " + TextFormat.line("Also %s.") % _listed(also)).strip_edges()
	if present:
		state.log_entry(text)
	else:
		_log_gift(state, kind[0], text)


func _best_text(g: Dictionary) -> String:
	if int(g["cash"]) > 0:
		return TextFormat.line("For my birthday, %s slipped me %s.") \
				% [_giver_name(g), TextFormat.money(int(g["cash"]))]
	return (TextFormat.line("For my birthday, %s went all out: %s!") if int(g["tier"]) == Tier.GENEROUS
			else TextFormat.line("For my birthday, %s gave me %s.")) \
			% [_giver_name(g), TextFormat.line(g["item"])]


static func _giver_name(g: Dictionary) -> String:
	return (g["relation"] as Relationship).person.first_name


static func _log_gift(state: GameState, g: Dictionary, text: String) -> void:
	state.log_with({"person": (g["relation"] as Relationship).person.id}, text)


# "a sweatband, socks, $30 in cash and 2 cards". What doesn't fit came as a card.
static func _listed(list: Array[Dictionary]) -> String:
	var parts: Array[String] = []
	var money := 0
	var cards := 0
	for g in list:
		if int(g["cash"]) > 0:
			money += int(g["cash"])
		elif parts.size() < NAMED_GIFTS:
			parts.append(TextFormat.line(g["item"]))
		else:
			cards += 1
	if money > 0:
		parts.append(TextFormat.line("%s in cash") % TextFormat.money(money))
	if cards > 0:
		parts.append(TextFormat.line("a card") if cards == 1 else TextFormat.line("%d cards") % cards)
	if parts.size() == 1:
		return parts[0]
	return TextFormat.line("%s and %s") % [", ".join(parts.slice(0, -1)), parts[-1]]


func _inherit(state: GameState, r: Relationship) -> int:
	var about := {"person": r.person.id}
	var name := r.person.first_name
	var title := r.title().to_lower()
	var weight := estate_weight(r)
	if weight <= 0.0:
		state.log_with(about, TextFormat.line("My %s %s left me out of the will. We weren't close.")
				% [title, name])
		return 0
	var range_: Array = ESTATES[r.kind]
	var estate := state.rng.randi_range(int(range_[0]), int(range_[1]))
	var heirs := 1 + state.living(["sibling"]).size()
	var share := estate * weight / heirs
	var partner_kind: String = PARTNERS[r.kind]
	var partner_kinds: Array[String] = [partner_kind]
	if not state.living(partner_kinds).is_empty():
		share *= SURVIVING_PARTNER_SHARE
	var amount := Countries.scale_money(state, roundi(share))
	state.player.money += amount
	if r.closeness >= FAVORITE_CLOSENESS:
		var count := int(state.player.flags.get("favorite_wills", 0)) + 1
		state.player.flags["favorite_wills"] = count
		if count >= FAVORITE_WILLS:
			state.player.flags["favorite_heir"] = true
	if weight >= 0.75:
		state.log_with(about, TextFormat.line("My %s %s left me %s in the will, and a note that made me cry.")
				% [title, name, TextFormat.money(amount)])
	else:
		state.log_with(about, TextFormat.line("My %s %s left me %s in the will.")
				% [title, name, TextFormat.money(amount)])
	return amount


func _other_like(state: GameState, like_id: String) -> String:
	var others := likes.filter(func(d: Dictionary) -> bool: return d["id"] != like_id)
	return String(state.rng.pick(others)["id"]) if not others.is_empty() else like_id
