class_name LifeGenerator
extends RefCounted
## Creates a newborn player with a family: parents, grandparents and older siblings.
## The player's attribute potentials are inherited from the real parents.
## create_heir() continues a finished life as one of its children instead (Legacy).

## "prodigy" bonus: one mental attribute gets at least this potential and starts at PRODIGY_START.
const PRODIGY_POTENTIAL := 90
const PRODIGY_START := 50
## Adult heirs had a life before taking over: maybe a spouse and children, maybe a degree.
const HEIR_SPOUSE_AGE := 25
const HEIR_SPOUSE_CHANCE := 0.65
const HEIR_KIDS_AGE := 26
const HEIR_KID_WEIGHTS: Array[int] = [25, 30, 30, 15]  # 0, 1, 2, 3 children
const HEIR_DEGREE_AGE := 22
const HEIR_DEGREE_SMARTS := 50
const HEIR_JOB_CHANCE := 0.75
const HEIR_RETIRE_AGE := 65
## An adult heir climbs one job level per this many years since 22 (never to the top level).
const HEIR_YEARS_PER_LEVEL := 8
## Custom life limits: earliest birth year and longest first or last name.
const MIN_BIRTH_YEAR := 1950
const MAX_NAME_LENGTH := 24

## "siblings" when I didn't choose how many.
const ANY := -1
const MOST_SIBLINGS := 4
## No more are born when I chose.
const SIBLINGS_CHOSEN := "siblings_chosen"

var people := People.new()
var traits: Array[Dictionary] = []
## Birth country/city and name pools. Without it, lives have no country (default economy).
var countries: Countries = null


func load_data(names_path: String, traits_path: String) -> void:
	people.load_names(names_path)
	var trait_defs: Array = DataLoader.load_dict(traits_path).get("traits", [])
	for tr_def: Dictionary in trait_defs:
		traits.append(tr_def)


func load_countries(path: String) -> void:
	countries = Countries.new()
	countries.load_file(path)


## options may override "first_name", "last_name", "gender" and "look" (custom life; see Looks);
## a blank name or an unknown gender or look is picked at random. "country" and "city" are used
## only with the "choose_country" / "choose_city" bonuses (Origins skills); otherwise, or when
## unknown, they are picked at random. "stork_place" [country, city] is a random pick made earlier (see
## pick_birthplace) so a custom life's rolled name fits where it is born; used when the
## player can't choose the country. With their skills "siblings" (how many) and "trait" (its id) count
## too, and "last_hobby" {"hobby", "skill"} comes back (see LastLife).
func create(seed_value: int, birth_year: int, options: Dictionary = {}) -> GameState:
	var state := GameState.new_life(seed_value, birth_year)
	var rng := state.rng
	var p := state.player
	p.id = 1
	var bonuses: Dictionary = options.get("bonuses", {})
	var country_id := String(options.get("country", "")) \
			if Bonuses.flag(bonuses, "choose_country") else ""
	var city_id := String(options.get("city", "")) if Bonuses.flag(bonuses, "choose_city") else ""
	var stork: Array = options.get("stork_place", [])
	if country_id.is_empty() and stork.size() == 2:
		country_id = String(stork[0])
		city_id = String(stork[1])
	_place_birth(state, country_id, city_id)
	var region := Countries.region(state, state.country)
	var gender := String(options.get("gender", ""))
	p.gender = gender if gender in People.GENDERS else people.random_gender(rng)
	p.first_name = clean_name(String(options.get("first_name", "")))
	if p.first_name.is_empty():
		p.first_name = people.random_first_name(rng, p.gender, region)
	p.last_name = clean_name(String(options.get("last_name", "")))
	if p.last_name.is_empty():
		p.last_name = people.random_last_name(rng, region)
	p.look = Looks.from_dict(options.get("look", {}))
	if p.look.is_empty():
		p.look = FamilyLooks.suggest(state.country, p.gender, hash([seed_value, "look"]))

	state.bonuses = bonuses.duplicate(true)
	state.pure_life = bool(options.get("pure_life", false))
	state.slots.enabled = bool(options.get("slots", false))

	var parents := _add_parents(state)
	p.potentials = Attributes.inherit(rng, parents[0].potentials, parents[1].potentials)
	_assign_traits(state, Bonuses.whole(bonuses, "trait_slots"))
	if Bonuses.flag(bonuses, "choose_trait"):
		_add_trait(state, String(options.get("trait", "")))
	var prodigy_attr := _apply_potential_bonuses(state)
	Attributes.init_newborn(p)
	if not prodigy_attr.is_empty():
		p.set_attr(prodigy_attr, PRODIGY_START)
	_add_grandparents(state, parents, seed_value)
	for parent in parents:
		state.dynasty.add_root(parent, _parent_kind(parent))
	_add_older_siblings(state, parents, int(options.get("siblings", ANY))
			if Bonuses.flag(bonuses, "choose_siblings") else ANY)

	p.set_stat("health", roundi(rng.gauss(85.0, 8.0)))
	p.set_stat("happiness", roundi(rng.gauss(75.0, 10.0)))
	p.set_stat("smarts", roundi(rng.gauss(30.0 + p.potentials["logic"] * 0.4, 12.0)))
	p.set_stat("looks", roundi(rng.gauss(50.0, 18.0)))
	for stat: String in LifeConst.BASIC_STATS:
		p.add_stat(stat, roundi(Bonuses.nested(bonuses, "start_stat", stat)))
	var soul: Dictionary = options.get("last_hobby", {})
	if Bonuses.flag(bonuses, "old_soul") and not String(soul.get("hobby", "")).is_empty():
		p.flags[LastLife.SOUL] = String(soul["hobby"])
		p.flags[LastLife.SOUL_SKILL] = int(soul["skill"])
	state.dynasty.family_name = p.last_name
	state.log_entry(StoryText.format(state, "I was born as {name}."))
	return state


## The next generation: the life continues as a living child of the finished life in `old`.
## The heir keeps their body and age, lives where the parent lived and starts with their
## share of the estate (the family home instead of cash when the share covers its equity) and the
## pieces left to them.
## The other parent, the other children and the parent's parents come along as mother/father,
## siblings and grandparents. options: "bonuses" (birth-only bonuses are dropped, see
## Succession), "pure_life" and "careers" (Careers; adult heirs usually have a job).
## `old` is not changed.
func create_heir(old: GameState, heir_id: int, options: Dictionary = {}) -> GameState:
	var heir_rel := old.find_relation(heir_id)
	assert(heir_rel != null and heir_rel.kind == "child" and heir_rel.is_alive(), "not an heir")
	var s := GameState.new()
	s.rng = LifeRng.new(old.rng.randi_range(0, 0x7fffffff))
	s.year = old.year
	s.countries = old.countries
	s.country = old.country
	s.city = old.city
	s.next_person_id = old.next_person_id
	s.dynasty = Dynasty.from_dict(old.dynasty.to_dict())
	s.dynasty.record_death(old)
	s.dynasty.generation += 1
	s.bonuses = Succession.heir_bonuses(options.get("bonuses", {}))
	s.pure_life = bool(options.get("pure_life", false))
	s.slots.enabled = bool(options.get("slots", old.slots.enabled))

	var p := _copy(heir_rel.person)
	p.id = 1
	p.flags.clear()
	s.player = p
	if p.traits.is_empty():
		_assign_traits(s)
	s.education = Education.from_dict(SaveIO.education_for_age(p.age))
	if p.age >= HEIR_DEGREE_AGE and p.get_stat("smarts") >= HEIR_DEGREE_SMARTS:
		s.education.add_degree("bachelor")
		p.flags["came_with_degree"] = true
	var inherited := _inherit(old, s, heir_id)
	# The family pets stay with the family.
	for pet in old.leisure.mine():
		s.leisure.pets.append(pet.duplicate(true))
	s.leisure.collars = old.leisure.collars.duplicate(true)
	var called := TextFormat.line("Mom" if old.player.gender == "female" else "Dad")
	GiftBox.pass_down(old, s, called)
	Projects.pass_down(old, s, called)
	s.leisure.next_pet_id = old.leisure.next_pet_id
	var careers: Careers = options.get("careers", null)
	if careers != null:
		_give_heir_job(s, careers)
	var parent_id := s.take_person_id()
	QuietTime.pass_on(old, s)
	TimeCapsule.pass_on(old, s, heir_id, parent_id)  # first: the dealer can't have what's in it
	Heirlooms.move_in(old, s, Succession.things(old, heir_id))

	var parent := _copy(old.player)
	parent.id = parent_id
	s.add_relation(Relationship.create(parent, _parent_kind(parent), heir_rel.closeness, 0))
	for r in old.living(["spouse"]):
		s.add_relation(Relationship.create(_copy(r.person), _parent_kind(r.person), 60, 0))
	for r in old.living(["child"]):
		if r.person.id != heir_id:
			s.add_relation(Relationship.create(_copy(r.person), "sibling", 50, 0))
	for r in old.living(["mother", "father"]):
		var kind := "grandmother" if r.person.gender == "female" else "grandfather"
		s.add_relation(Relationship.create(_copy(r.person), kind, 50, 0))

	_add_heir_family(s)

	var title := TextFormat.line("Mom" if parent.gender == "female" else "Dad")
	s.log_entry(TextFormat.line(
			"I'm %s, %d. %s is gone, and the %s family story continues with me.")
			% [p.first_name, p.age, title, s.dynasty.family_name])
	if inherited > 0:
		s.log_entry(TextFormat.line("I inherited %s.") % TextFormat.money(inherited))
	if s.home != null:
		s.log_entry(TextFormat.line("The family home is mine now."))
	return s


## A random {"first", "last", "gender"} name from the country's name pool (default pool for ""
## or an unknown country). An unknown gender gets a random one, returned in "gender".
func random_name(rng: LifeRng, country_id: String, gender: String) -> Dictionary:
	var region := ""
	if countries != null:
		region = String(countries.get_country(country_id).get("names", ""))
	if gender not in People.GENDERS:
		gender = people.random_gender(rng)
	return {
		"first": people.random_first_name(rng, gender, region),
		"last": people.random_last_name(rng, region),
		"gender": gender,
	}


## A typed name: edge spaces trimmed, inner runs of spaces collapsed, MAX_NAME_LENGTH at most.
static func clean_name(text: String) -> String:
	var words := text.strip_edges().split(" ", false)
	return " ".join(words).left(MAX_NAME_LENGTH).strip_edges()


## A custom birth year kept between MIN_BIRTH_YEAR and current_year.
static func clamp_birth_year(year: int, current_year: int) -> int:
	return clampi(year, MIN_BIRTH_YEAR, current_year)


## A random [country, city] the way a life with no chosen place gets one, or [] without
## country data.
func pick_birthplace(rng: LifeRng) -> Array:
	if countries == null or countries.defs.is_empty():
		return []
	return countries.pick_birth(rng)


func _place_birth(state: GameState, country_id: String, city_id: String) -> void:
	if countries == null or countries.defs.is_empty():
		return
	state.countries = countries
	if countries.has(country_id):
		state.country = country_id
		var known := not countries.city(country_id, city_id).is_empty()
		state.city = city_id if known else countries.pick_city(state.rng, country_id)
	else:
		var place := countries.pick_birth(state.rng)
		state.country = place[0]
		state.city = place[1]
	state.player.country = state.country


## Returns [mother, father].
func _add_parents(state: GameState) -> Array[LifeCharacter]:
	var rng := state.rng
	var mother_age := clampi(roundi(rng.gauss(29.0, 5.0)), 18, 44)
	var father_age := clampi(mother_age + roundi(rng.gauss(2.0, 4.0)), 18, 55)
	var mother := people.make(state, "female", mother_age, state.player.last_name)
	var father := people.make(state, "male", father_age, state.player.last_name)
	var looks := FamilyLooks.parents(state.player.look)
	mother.look = looks[0]
	father.look = looks[1]
	state.add_relation(Relationship.create(mother, "mother", rng.randi_range(65, 85), 0))
	state.add_relation(Relationship.create(father, "father", rng.randi_range(60, 85), 0))
	return [mother, father]


## Each parent's own parents; older grandparents are less likely to still be alive. The family
## tree also names the ones I never met.
func _add_grandparents(state: GameState, parents: Array[LifeCharacter], seed_value: int) -> void:
	var rng := state.rng
	# Their names come from their own dice, so a seed still gives the same life.
	var past := LifeRng.new(hash([seed_value, "roots"]))
	var region := Countries.region(state, state.country)
	for parent in parents:
		# The father's side shares the family name; the mother's side has her maiden name.
		var family_name := state.player.last_name if parent.gender == "male" \
				else people.random_last_name(rng, region)
		var base_age := parent.age + clampi(roundi(rng.gauss(28.0, 5.0)), 18, 45)
		for gender: String in ["female", "male"]:
			var age := base_age + rng.randi_range(-3, 3)
			var kind := "grandmother" if gender == "female" else "grandfather"
			var lifespan := rng.gauss(80.0, 8.0)
			if age > lifespan:
				var gone := LifeCharacter.new()
				gone.first_name = people.random_first_name(past, gender, region)
				gone.last_name = family_name
				gone.age = clampi(floori(lifespan), age - parent.age, age)
				gone.alive = false
				state.dynasty.add_root(gone, kind, _parent_kind(parent))
				continue
			var gp := people.make(state, gender, age, family_name)
			gp.look = FamilyLooks.parents(parent.look)[0 if gender == "female" else 1]
			state.dynasty.add_root(gp, kind, _parent_kind(parent))
			state.add_relation(Relationship.create(gp, kind, rng.randi_range(45, 75), 0))


# chosen: how many, or ANY. All of them are there when I'm born.
func _add_older_siblings(state: GameState, parents: Array[LifeCharacter], chosen := ANY) -> void:
	var rng := state.rng
	var mother := parents[0]
	var max_age := mother.age - 18
	var count := rng.weighted_index([50, 35, 15]) if chosen == ANY else clampi(chosen, 0, MOST_SIBLINGS)
	if chosen != ANY:
		state.player.flags[SIBLINGS_CHOSEN] = true
		max_age = maxi(max_age, count)
	var age := 0
	for i in count:
		age += rng.randi_range(1, 5) if chosen == ANY \
				else rng.randi_range(1, maxi(1, (max_age - age) / (count - i)))
		if age > max_age:
			break
		var genes := Attributes.inherit(rng, mother.potentials, parents[1].potentials)
		var sib := people.make(state, people.random_gender(rng), age, state.player.last_name, genes,
				Family.names_of(state, "sibling"))
		FamilyLooks.inherit(sib, mother.look, parents[1].look)
		state.add_relation(Relationship.create(sib, "sibling", rng.randi_range(45, 70), 0))


# 1–2 distinct traits; each nudges attribute potentials.
func _assign_traits(state: GameState, extra_slots: int = 0) -> void:
	var rng := state.rng
	var pool := traits.duplicate()
	var count := (1 if rng.chance(0.6) else 2) + extra_slots
	for i in mini(count, pool.size()):
		var t: Dictionary = pool.pop_at(rng.randi_range(0, pool.size() - 1))
		_give_trait(state, t)


# The one I chose, or a random one if I didn't or have it already.
func _add_trait(state: GameState, id: String) -> void:
	var pool := traits.filter(func(t: Dictionary) -> bool: return t["id"] not in state.player.traits)
	var chosen := pool.filter(func(t: Dictionary) -> bool: return t["id"] == id)
	if not pool.is_empty():
		_give_trait(state, chosen[0] if not chosen.is_empty() else state.rng.pick(pool) as Dictionary)


func _give_trait(state: GameState, t: Dictionary) -> void:
	state.player.traits.append(t["id"])
	var bias: Dictionary = t.get("potential", {})
	for attr: String in bias:
		state.player.potentials[attr] = clampi(state.player.potentials[attr] + int(bias[attr]),
				Attributes.POTENTIAL_MIN, Attributes.POTENTIAL_MAX)


# Adds the "potential" bonuses and applies "prodigy". Returns the prodigy attribute, or "".
func _apply_potential_bonuses(state: GameState) -> String:
	var p := state.player
	for attr: String in LifeConst.ATTRIBUTES:
		var bonus := roundi(Bonuses.nested(state.bonuses, "potential", attr))
		p.potentials[attr] = mini(p.potentials[attr] + bonus, Attributes.POTENTIAL_MAX)
	if not Bonuses.flag(state.bonuses, "prodigy"):
		return ""
	var attr: String = state.rng.pick(Attributes.MENTAL)
	p.potentials[attr] = maxi(p.potentials[attr], PRODIGY_POTENTIAL)
	return attr


# An adult heir's own household: maybe a spouse, then 0–3 children with them.
func _add_heir_family(s: GameState) -> void:
	var rng := s.rng
	var p := s.player
	if p.age < HEIR_SPOUSE_AGE or not rng.chance(HEIR_SPOUSE_CHANCE):
		return
	var other := "male" if p.gender == "female" else "female"
	var gender := other if rng.chance(0.9) else p.gender
	var age := maxi(HEIR_SPOUSE_AGE - 2, p.age + rng.randi_range(-4, 4))
	var mate := people.make(s, gender, age)
	s.add_relation(Relationship.create(mate, "spouse", rng.randi_range(55, 80), p.age))
	if p.age < HEIR_KIDS_AGE:
		return
	var oldest := mini(p.age - 20, 30)
	for i in rng.weighted_index(HEIR_KID_WEIGHTS):
		var genes := Attributes.inherit(rng, p.potentials, mate.potentials)
		var kid_age := rng.randi_range(0, maxi(oldest, 0))
		var kid := people.make(s, people.random_gender(rng), kid_age, p.last_name, genes,
				Family.names_of(s, "child"))
		FamilyLooks.inherit(kid, Looks.of(p), mate.look)
		s.add_relation(Relationship.create(kid, "child", rng.randi_range(65, 85), p.age - kid_age))


# Working-age heirs usually already have a full-time job in the career that fits them best,
# a level or two up depending on age.
static func _give_heir_job(s: GameState, careers: Careers) -> void:
	var p := s.player
	if p.age < EducationSystem.SECONDARY_END_AGE or p.age >= HEIR_RETIRE_AGE \
			or not s.rng.chance(HEIR_JOB_CHANCE):
		return
	for listing in careers.listings(s):
		var career: Dictionary = listing["career"]
		if career.get("part_time", false):
			continue
		var job := careers.hire(s, career)
		var top := careers.level_count(job.career_id)
		job.level = clampi(1 + (p.age - 22) / HEIR_YEARS_PER_LEVEL, 1, maxi(top - 1, 1))
		job.salary = Careers.local_salary(s, career, job.level, int(listing["fit"]))
		s.job = job
		s.last_career = job.career_id
		return


# Gives the heir their share: the family home when the share covers its equity, the rest in
# cash. Returns the share's total value.
static func _inherit(old: GameState, s: GameState, heir_id: int) -> int:
	var share := Succession.inheritance(old, heir_id)
	if share <= 0:
		return 0
	s.player.flags["inherited"] = true
	var home := old.home
	if home != null and home.is_owned():
		var equity := home.value - home.mortgage
		if equity > 0 and share >= equity:
			s.home = Home.from_dict(home.to_dict())
			s.player.money += share - equity
			return share
	s.player.money += share
	return share


static func _copy(c: LifeCharacter) -> LifeCharacter:
	return LifeCharacter.from_dict(c.to_dict())


static func _parent_kind(c: LifeCharacter) -> String:
	return "mother" if c.gender == "female" else "father"
