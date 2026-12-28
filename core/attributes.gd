class_name Attributes
extends RefCounted
## Attribute rules: inheritance, XP growth, age curve, checks and career fit.

const PHYSICAL: Array[String] = ["fitness"]
const MENTAL: Array[String] = ["logic", "creativity", "perception"]

## Display names, written out so the string extractor finds them.
const NAMES := {
	"fitness": "Fitness", "logic": "Logic", "creativity": "Creativity", "perception": "Perception",
	"charisma": "Charisma", "willpower": "Willpower",
}
const POTENTIAL_MIN := 5
const POTENTIAL_MAX := 100
const ADULT_AGE := 18
## From here on the body gets weaker.
const PRIME_AGE := 35
## Share of potential a newborn starts with, and the share reached by natural growth alone.
## Anything above ADULT_SHARE has to be trained.
const BIRTH_SHARE := 0.15
const ADULT_SHARE := 0.6
const CHILD_GROWTH_RATE := 0.15
const MIN_UNMET_FIT_CAP := 25
const PROGRESS_UNITS := 1000  # attr_progress is stored in thousandths of a point


## Translated display name of an attribute ("Charisma").
static func display_name(key: String) -> String:
	return TextFormat.line(String(NAMES.get(key, key.capitalize())))


static func random_potentials(rng: LifeRng) -> Dictionary:
	var out := {}
	for attr: String in LifeConst.ATTRIBUTES:
		out[attr] = clampi(roundi(rng.gauss(50.0, 15.0)), POTENTIAL_MIN, POTENTIAL_MAX)
	return out


## Child potential: parents' average pulled slightly toward 50, plus random variation.
static func inherit(rng: LifeRng, a: Dictionary, b: Dictionary) -> Dictionary:
	var out := {}
	for attr: String in LifeConst.ATTRIBUTES:
		var mid := (float(a.get(attr, 50)) + float(b.get(attr, 50))) / 2.0
		mid = lerpf(mid, 50.0, 0.2) + rng.gauss(0.0, 10.0)
		out[attr] = clampi(roundi(mid), POTENTIAL_MIN, POTENTIAL_MAX)
	return out


static func init_newborn(c: LifeCharacter) -> void:
	for attr: String in LifeConst.ATTRIBUTES:
		c.set_attr(attr, roundi(c.potentials[attr] * BIRTH_SHARE))
		c.attr_progress[attr] = 0


## Trained growth. Gains shrink near 100, and high potential learns faster.
static func add_xp(c: LifeCharacter, attr: String, amount: float) -> void:
	assert(amount >= 0.0, "add_xp amount must be >= 0")
	var value := c.get_attr(attr)
	var rate: float = (0.5 + c.potentials[attr] / 100.0) * (1.0 - value / 110.0)
	_add_progress(c, attr, amount * rate)


## Natural yearly change: childhood development, then age-related decline.
## decline scales physical age-related loss (1.0 = normal). body_age: how old the body is, if younger
## than the person (see Perks.body_age).
static func yearly_drift(c: LifeCharacter, decline: float = 1.0, body_age := -1) -> void:
	var body := c.age if body_age < 0 else body_age
	for attr: String in LifeConst.ATTRIBUTES:
		var value := c.get_attr(attr)
		if c.age <= ADULT_AGE:
			var target: float = c.potentials[attr] * ADULT_SHARE
			if value < target:
				_add_progress(c, attr, (target - value) * CHILD_GROWTH_RATE)
		elif attr in PHYSICAL and body > PRIME_AGE:
			_add_progress(c, attr, -value * _physical_decline_rate(body) * decline)
		elif attr in MENTAL and c.age > 65:
			_add_progress(c, attr, -(0.5 if c.age <= 80 else 1.0))


## Success chance for an event check: 50% at value == dc, ±2% per point, capped 5–95%.
static func check_chance(value: int, dc: int) -> float:
	return clampf(0.5 + (value - dc) / 50.0, 0.05, 0.95)


## Weighted 0–100 fit. Keys can be attributes or basic stats (e.g. "looks").
## Missing a minimum caps the fit at MIN_UNMET_FIT_CAP.
static func career_fit(c: LifeCharacter, weights: Dictionary, minimums: Dictionary = {}) -> int:
	var total_w := 0.0
	var score := 0.0
	for key: String in weights:
		total_w += float(weights[key])
		score += float(weights[key]) * value_of(c, key)
	var fit := score / total_w if total_w > 0.0 else 0.0
	for key: String in minimums:
		if value_of(c, key) < int(minimums[key]):
			fit = minf(fit, MIN_UNMET_FIT_CAP)
	return roundi(fit)


static func fit_stars(fit: int) -> int:
	return clampi(1 + fit / 20, 1, 5)


static func value_of(c: LifeCharacter, key: String) -> int:
	if c.attributes.has(key):
		return c.get_attr(key)
	return c.get_stat(key)


## Share of the current value lost per year. Proportional, so the elderly weaken but never hit 0.
static func _physical_decline_rate(age: int) -> float:
	if age <= 50:
		return 0.005
	if age <= 65:
		return 0.015
	return 0.025


# Accumulates fractional points; floor() keeps the carry correct for negative deltas too.
static func _add_progress(c: LifeCharacter, attr: String, delta: float) -> void:
	var units: int = c.attr_progress.get(attr, 0) + roundi(delta * PROGRESS_UNITS)
	var whole := floori(units / float(PROGRESS_UNITS))
	c.attr_progress[attr] = units - whole * PROGRESS_UNITS
	c.add_attr(attr, whole)
