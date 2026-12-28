extends SceneTree
## Plays many lives with random event choices plus simple social, school/work and money
## routines (see _social_turn, _work_turn, _money_turn), and prints balance statistics.
## Run: godot --headless --path . -s tools/simulate.gd -- --lives 1000 --seed 1
## Optional: --assets <path> / --countries <path> / --tree <path> to use other data files.
## Prestige: milestones are checked with a fresh profile per life (per-milestone earn rates).
## --max-tree plays every life with the whole skill tree unlocked. --profile-run plays all lives
## on one profile that buys the cheapest available node after each life, to see how many
## lives the full tree takes.
## Locations: results are also broken down by birth country. --country <id> forces every
## birth there (as with the Origins skill).
## Legacy: --dynasty continues each life as its eldest living child when there is one, and
## reports how long families last and how wealth moves across generations.
## Crime: CRIMINAL_SHARE of lives commit crimes often, the rest rarely (see _crime_turn).
## Health: everyone treats what they know about and can afford, some work out (_health_turn).
## Leisure: some lives keep pets, most practice one or two hobbies (_leisure_turn).
## Fame: SOCIAL_SHARE of lives post on social media every year (_fame_turn).
## Gifts: birthday gifts and inheritances run unless --no-gifts (for a baseline).
## World: the economic cycle, shocks and headlines run unless --no-world (for a baseline).
## Love: --no-dates never goes on a date with a partner and never makes love;
## --no-love leaves dates and everything after dark out.
## Era: --birth-year <year> (default 2000) starts every life then, like a custom life.

const MAX_AGE := 130
## Lives after which the profile run reports the PP earned so far.
const PP_CHECKPOINTS: Array[int] = [10, 25, 50, 75, 100, 150, 200, 300]
const CRIMINAL_SHARE := 0.1
const SOCIAL_SHARE := 0.6
const GAMBLER_SHARE := 0.1
## How often an outing, a kid game or a book is done in a year it could be.
const FUN_SHARE := 0.4
## How often somebody with a partner goes on a date in a year, and a single one on a night out.
const DATE_SHARE := 0.7
const NIGHT_OUT_SHARE := 0.25
## How often a sensible player says no to drugs.
const SAYS_NO := 0.9
## Coworker actions a sensible player mostly avoids.
const UNKIND_AT_WORK: Array[String] = ["take_credit", "argue_boss", "argue_coworker"]

var _collector: LifeRng


func _init() -> void:
	var args := _parse_args(OS.get_cmdline_user_args())
	var lives := int(args.get("lives", "1000"))
	var base_seed := int(args.get("seed", "1"))

	var love := Love.new()
	for path: String in ["res://data/love.json", "res://data/after_dark.json"]:
		love.load_file(path)
	var dating := Dating.new()
	dating.load_file("res://data/dating.json")
	var generator := LifeGenerator.new()
	generator.load_data("res://data/names.json", "res://data/traits.json")
	generator.load_countries(String(args.get("countries", "res://data/countries.json")))
	var engine := EventEngine.new()
	engine.load_dir("res://data/events")
	var interactions := Interactions.new()
	interactions.load_file("res://data/interactions.json")
	var careers := Careers.new()
	careers.load_files("res://data/careers.json", "res://data/majors.json")
	var assets := Assets.new()
	assets.load_file(String(args.get("assets", "res://data/assets.json")))
	assets.companies.load_file("res://data/companies.json")
	assets.valuables.load_file()
	var crimes := Crimes.new()
	crimes.load_file("res://data/crimes.json")
	var ailments := Ailments.new()
	ailments.load_file("res://data/ailments.json")
	var pets := Pets.new()
	pets.load_file("res://data/pets.json")
	var hobbies := Hobbies.new()
	hobbies.load_file("res://data/hobbies.json")
	var school := School.new()
	school.load_file("res://data/school.json")
	var office := Office.new()
	office.load_file("res://data/office.json")
	var gifts := Gifts.new()
	gifts.load_file("res://data/gifts.json")
	var headlines := Headlines.new()
	headlines.load_file("res://data/headlines.json")
	var outings := Outings.new()
	outings.load_file("res://data/outings.json")
	var pastimes := Pastimes.new()
	pastimes.load_file()
	var big := BigMoments.new()
	big.load_file()
	var social := Social.new()
	social.load_file("res://data/platforms.json")
	var ribbons := Ribbons.new()
	ribbons.load_file("res://data/ribbons.json")
	var ribbon_counts := {}  # ribbon id -> lives that earned it
	var ribbons_total := 0
	var milestones := Milestones.new()
	milestones.load_file("res://data/milestones.json")
	var tree := SkillTree.new()
	tree.load_file(String(args.get("tree", "res://data/skill_tree.json")))
	var max_tree := args.has("max-tree")
	var dynasty_mode := args.has("dynasty")
	var slot_mode := args.has("slots")
	var birth_year := int(args.get("birth-year", "2000"))
	var kept_seasons := 0
	var neglected_seasons := 0
	var slot_seasons := 0
	var carry: GameState = null  # finished life whose eldest child plays next (--dynasty)
	var family_lengths: Array[int] = []  # generations per finished family
	var worth_by_gen := {}  # generation (capped at 4) -> Array[int] net worths
	var best_streak := 0
	var profile_run := args.has("profile-run")
	var shared_profile := Profile.new()
	var tree_done_at := 0  # life number when the profile run owned every node
	var pp_by_life: Array[String] = []  # "lives: PP earned so far" at PP_CHECKPOINTS

	var ages: Array[int] = []
	var causes := {}
	var fired := {}
	var money: Array[int] = []
	var events_seen := 0
	var married := 0
	var divorced := 0
	var had_affair := 0
	var kids_total := 0
	var relations_total := 0
	var diplomas := 0
	var bachelors := 0
	var grad_degrees := 0
	var career_years := {}  # career id -> lives where it was the main career
	var stint_levels := {}  # fit stars at hire -> [total max level, stints]
	var net_worths: Array[int] = []
	var reached_40 := 0
	var owned_at_40 := 0
	var owned_at_death := 0
	var invested_at_death := 0
	var collected: Array[int] = []  # worth of the collection at death, where there was one
	var sets_filled := 0
	var bankrupt := 0
	var foreclosed := 0
	var repossessed := 0
	var forced_country := String(args.get("country", ""))
	# birth country -> {"lives", "ages": Array, "worth": Array, "bankrupt", "moved"}
	var by_country := {}
	var bankrupt_profile := {}  # situation the year before going bankrupt -> lives
	var crime_lives := 0  # lives that committed at least one crime
	var convicted := 0
	var imprisoned := 0
	var prison_years: Array[int] = []  # total sentence years, per imprisoned life
	var escaped := 0
	var death_row := 0
	var worth_record: Array[int] = []
	var worth_clean: Array[int] = []
	var milestone_counts := {}  # "id rank" -> lives that earned it
	var milestones_total := 0
	var pp_total := 0
	var lives_with_milestone := 0
	var ailment_lives := {}  # ailment id -> lives that had it
	var health_spent: Array[int] = []
	var ailments_had_total := 0
	var addicted_lives := 0
	var gym_lives := 0  # lives with 10+ workout years
	var pet_lives := 0
	var pets_total := 0
	var presents: Array[int] = []  # real birthday presents per life
	var pro_ages: Array[int] = []  # my age when a hobby was first good enough for a job
	var pro_jobs := 0  # lives that made a job of one
	var hobby_50 := 0  # lives with a hobby at 50+
	var hobby_90 := 0
	var hobby_wins := 0
	var hobby_lives := {}  # hobby id -> lives that took it up
	var fame_tiers := {}  # peak fame tier -> lives
	var peak_followers: Array[int] = []
	var sponsor_totals: Array[int] = []  # lives with any brand deal money
	var scandal_lives := 0
	var viral_total := 0
	var company_cards := {}  # kind of card about a company (see CompanyEvents) -> times shown
	var attr_totals := {}
	for attr: String in LifeConst.ATTRIBUTES:
		attr_totals[attr] = 0

	for i in lives:
		var profile := shared_profile if profile_run else Profile.new()
		var bonuses := {}
		if max_tree:
			bonuses = tree.bonuses(tree.node_ids())
		elif profile_run:
			bonuses = tree.bonuses(profile.unlocked)
		var life_options := {"bonuses": bonuses, "slots": slot_mode}
		if not forced_country.is_empty():
			bonuses = bonuses.duplicate()
			bonuses["choose_country"] = true
			life_options = {"bonuses": bonuses, "country": forced_country, "slots": slot_mode}
		var state: GameState = null
		if carry != null:
			var heir_id := int(Succession.heirs(carry)[0]["id"])
			state = generator.create_heir(carry, heir_id,
					{"bonuses": bonuses, "careers": careers, "slots": slot_mode})
			carry = null
		else:
			state = generator.create(base_seed + i, birth_year, life_options)
		_collector = null if args.has("no-collect") \
				else LifeRng.new(hash([base_seed + i, "collect"]))
		state.log_limit = 0  # stats below read the whole life's log
		var birth_country := state.country
		state.gift_data = null if args.has("no-gifts") else gifts
		state.school_data = school
		state.outing_data = outings
		state.pastime_data = pastimes
		state.love_data = null if args.has("no-love") else love
		state.love.meets = "both"
		state.dating_data = dating
		state.moment_data = big
		state.office_data = null if args.has("no-office") else office
		state.headline_data = headlines
		var session := LifeSession.new(state, engine, generator.people, interactions, careers,
				assets, generator.countries, crimes, ailments, pets, hobbies,
				social)
		if args.has("no-world"):
			session.time.systems = session.time.systems.filter(
					func(s: LifeSystem) -> bool: return not s is WorldSystem)
		var criminal := state.rng.chance(CRIMINAL_SHARE)
		var poster := state.rng.chance(SOCIAL_SHARE)
		var gambler := state.rng.chance(GAMBLER_SHARE)
		var favorites: Array[String] = []  # hobbies this life sticks with
		for n in state.rng.randi_range(0, 2):
			favorites.append(String(state.rng.pick(hobbies.defs)["id"]))
		var committed := false
		var years_by_career := {}
		var stints: Array[Dictionary] = []  # {"job": Job, "stars": int, "max_level": int}
		var went_bankrupt := false
		var pro_age := -1
		var manual_seen := {}  # manual events (reactions) resolved this life; the engine only counts rolls
		while not session.is_over() and session.state.player.age < MAX_AGE:
			var before := _money_situation(session.state)
			_answer_events(session, company_cards, manual_seen)  # what last year's outings led to
			if session.is_over():
				break
			session.age_up()
			if pro_age < 0 and session.state.leisure.max_skill() >= Hobbies.PRO_SKILL:
				pro_age = session.state.player.age
			for told in session.notices:
				if told.has("card"):
					var card: Dictionary = told["card"]
					var mood := String(card.get("mood", "caught"))  # by the market police
					var kind := mood if mood in ["bust", "caught"] else "told_" + mood
					company_cards[kind] = int(company_cards.get(kind, 0)) + 1
			# Time-slot mode: needs every season, the yearly routine spread over the seasons
			# (season -1 = yearly mode, where everything runs every turn).
			var season := -1
			if slot_mode and not session.is_over():
				season = session.state.slots.season
				_care_turn(session)
			if not went_bankrupt and session.state.finances.bankrupt_years > 0:
				went_bankrupt = true
				for tag in before:
					bankrupt_profile[tag] = int(bankrupt_profile.get(tag, 0)) + 1
			_court_turn(session)
			var inside := session.state.legal.in_prison()
			if inside:
				_prison_turn(session)
			elif season in [-1, 1]:
				_social_turn(session)
				if not args.has("no-dates"):
					_love_turn(session)
			_answer_events(session, company_cards, manual_seen)
			if session.is_over():
				break
			if season in [-1, 0]:
				_health_turn(session)
			if session.is_over():
				break
			if season in [-1, 2]:
				_leisure_turn(session, favorites)
				_fun_turn(session, gambler)
				if poster:
					_fame_turn(session)
			if session.state.legal.in_prison():
				continue
			if season in [-1, 3]:
				committed = _crime_turn(session, criminal) or committed
				_court_turn(session)
			if session.state.legal.in_prison():
				continue
			if season in [-1, 0]:
				_work_turn(session)
				_money_turn(session)
				_track_job(session, years_by_career, stints)
				# Yearly bookkeeping: once per year, right after the year tick.
				milestones.check(session.state, profile, "year")
				if session.state.player.age == 40:
					reached_40 += 1
					owned_at_40 += int(session.state.home != null and session.state.home.is_owned())
		milestones.check(session.state, profile, "death")
		kept_seasons += session.state.slots.kept_seasons
		neglected_seasons += session.state.slots.neglected_seasons
		slot_seasons += maxi(session.state.player.age - Slots.NEEDS_AGE, 0) * Slots.SEASONS.size()
		for id in ribbons.earned_by(session.state):
			ribbon_counts[id] = int(ribbon_counts.get(id, 0)) + 1
			ribbons_total += 1
		var earned := session.state.milestones_this_life
		for m in earned:
			var key := "%s %d" % [m["id"], m["rank"]]
			milestone_counts[key] = int(milestone_counts.get(key, 0)) + 1
			pp_total += int(m["reward"])
		milestones_total += earned.size()
		lives_with_milestone += int(not earned.is_empty())
		if profile_run:
			profile.lives_played += 1
			_buy_cheapest_nodes(tree, profile)
			if tree_done_at == 0 and profile.unlocked.size() == tree.node_ids().size():
				tree_done_at = i + 1
			if i + 1 in PP_CHECKPOINTS:
				pp_by_life.append("%d: %d" % [i + 1, pp_total])
		var p := session.state.player
		var legal := session.state.legal
		var dyn := session.state.dynasty
		var gen_key := mini(dyn.generation, 4)
		var gen_worth: Array = worth_by_gen.get(gen_key, [])
		gen_worth.append(session.net_worth())
		worth_by_gen[gen_key] = gen_worth
		best_streak = maxi(best_streak, dyn.career_streak(session.state.last_career))
		if dynasty_mode and not Succession.heirs(session.state).is_empty():
			carry = session.state
		else:
			family_lengths.append(dyn.generation)
		crime_lives += int(committed)
		convicted += int(legal.has_record())
		var sentenced := _sum(legal.record.map(func(r: Dictionary) -> int: return r["years"]))
		if sentenced > 0:
			imprisoned += 1
			prison_years.append(sentenced)
		escaped += int(legal.escapes > 0)
		death_row += int(legal.death_row or p.has_flag("commuted"))
		if legal.has_record():
			worth_record.append(session.net_worth())
		else:
			worth_clean.append(session.net_worth())
		net_worths.append(session.net_worth())
		owned_at_death += int(session.state.home != null and session.state.home.is_owned())
		invested_at_death += int(session.state.finances.has_investments())
		sets_filled += session.state.finances.collection.full_sets.size()
		if not session.state.finances.collection.pieces.is_empty():
			collected.append(Collecting.total(session.state, assets))
		ages.append(p.age)
		var health := session.state.health
		for id in health.history:
			ailment_lives[id] = int(ailment_lives.get(id, 0)) + 1
		ailments_had_total += health.history.size()
		addicted_lives += int(health.history.any(func(id: String) -> bool:
			return ailments.is_addiction(id)))
		gym_lives += int(health.workout_years >= 10)
		health_spent.append(health.spent)
		var leisure := session.state.leisure
		pet_lives += int(leisure.pets_had > 0)
		pets_total += leisure.pets_had
		presents.append(session.state.life_log.filter(func(entry: Dictionary) -> bool:
			return entry.get("kind", "") == "present").size())
		if pro_age >= 0:
			pro_ages.append(pro_age)
		pro_jobs += int(years_by_career.keys().any(func(id: String) -> bool:
			return bool(careers.get_career(id).get("hobby_only", false))))
		hobby_50 += int(leisure.max_skill() >= 50)
		hobby_90 += int(leisure.max_skill() >= 90)
		hobby_wins += leisure.wins
		for id: String in leisure.hobbies:
			hobby_lives[id] = int(hobby_lives.get(id, 0)) + 1
		var fame := session.state.fame
		var fame_tier := Fame.tier_for(fame.peak_fame)
		fame_tiers[fame_tier] = int(fame_tiers.get(fame_tier, 0)) + 1
		peak_followers.append(fame.peak_followers)
		if fame.sponsor_total > 0:
			sponsor_totals.append(fame.sponsor_total)
		scandal_lives += int(fame.scandals > 0)
		viral_total += fame.virals
		money.append(p.money)
		var cause: String = p.flags.get("death_cause", "still alive at %d" % MAX_AGE)
		causes[cause] = int(causes.get(cause, 0)) + 1
		for id: String in session.state.seen_events:
			fired[id] = int(fired.get(id, 0)) + 1
			events_seen += int(session.state.seen_events[id])
		for id: String in manual_seen:
			fired[id] = int(fired.get(id, 0)) + 1
		for attr: String in LifeConst.ATTRIBUTES:
			attr_totals[attr] += p.get_attr(attr)
		var edu := session.state.education
		diplomas += int(edu.has_degree("high_school"))
		bachelors += int(edu.has_degree("bachelor"))
		grad_degrees += int(Education.GRAD_DEGREES.any(
				func(d: String) -> bool: return edu.has_degree(d)))
		if not years_by_career.is_empty():
			var main: String = years_by_career.keys().reduce(func(a: String, b: String) -> String:
				return a if years_by_career[a] >= years_by_career[b] else b)
			career_years[main] = int(career_years.get(main, 0)) + 1
		for stint in stints:
			var totals: Array = stint_levels.get(stint["stars"], [0, 0])
			stint_levels[stint["stars"]] = [totals[0] + stint["max_level"], totals[1] + 1]
		var log_text := "\n".join(session.state.life_log.map(
				func(e: Dictionary) -> String: return e["text"]))
		if "they said yes" in log_text:
			married += 1
		divorced += int(p.has_flag("divorced"))
		if "behind my partner's back" in log_text:
			had_affair += 1
		bankrupt += int("declared bankruptcy" in log_text)
		var cs: Dictionary = by_country.get(birth_country, {
			"lives": 0, "ages": [], "worth": [], "bankrupt": 0, "moved": 0,
		})
		cs["lives"] += 1
		(cs["ages"] as Array).append(p.age)
		(cs["worth"] as Array).append(session.net_worth())
		cs["bankrupt"] += int("declared bankruptcy" in log_text)
		cs["moved"] += int(session.state.country != birth_country)
		by_country[birth_country] = cs
		foreclosed += int("foreclosed on my" in log_text)
		repossessed += int("repossessed my" in log_text)
		kids_total += session.state.relations.filter(
				func(r: Relationship) -> bool: return r.kind == "child").size()
		relations_total += session.state.relations.size()

	ages.sort()
	money.sort()
	net_worths.sort()
	print("== %d lives (seeds %d..%d)" % [lives, base_seed, base_seed + lives - 1])
	print("Lifespan: mean %.1f, median %d, p10 %d, p90 %d, min %d, max %d" % [
		_mean(ages), _pct(ages, 0.5), _pct(ages, 0.1), _pct(ages, 0.9), ages[0], ages[-1]])
	print("Events per life: %.1f" % (float(events_seen) / lives))
	print("Money at death: median %d, p90 %d, max %d" % [
			_pct(money, 0.5), _pct(money, 0.9), money[-1],
	])
	print("Net worth at death: median %d, p10 %d, p90 %d" % [
		_pct(net_worths, 0.5), _pct(net_worths, 0.1), _pct(net_worths, 0.9)])
	print("Home owners: %.1f%% at 40 (of %d lives reaching 40), %.1f%% at death" % [
		100.0 * owned_at_40 / maxi(reached_40, 1), reached_40, 100.0 * owned_at_death / lives])
	print(("Investments at death %.1f%%, bankruptcy %.1f%%, foreclosure %.1f%%, "
			+ "repossession %.1f%%") % [
		100.0 * invested_at_death / lives, 100.0 * bankrupt / lives, 100.0 * foreclosed / lives,
		100.0 * repossessed / lives])
	collected.sort()
	if not collected.is_empty():
		print("Collections: %.1f%% at death, median worth %d, p90 %d, sets filled %.2f a life" % [
				100.0 * collected.size() / lives, _pct(collected, 0.5), _pct(collected, 0.9),
				float(sets_filled) / lives])
	print("Social: married %.1f%%, divorced %.1f%%, affair %.1f%%, kids %.2f, people known %.1f" % [
		100.0 * married / lives, 100.0 * divorced / lives, 100.0 * had_affair / lives,
		float(kids_total) / lives, float(relations_total) / lives])
	print("Education: diploma %.1f%%, bachelor %.1f%%, grad degree %.1f%%" % [
		100.0 * diplomas / lives, 100.0 * bachelors / lives, 100.0 * grad_degrees / lives])
	print("Main career (most years worked), top 10:")
	var ranked := career_years.keys()
	ranked.sort_custom(func(a: String, b: String) -> bool: return career_years[a] > career_years[b])
	for id: String in ranked.slice(0, 10):
		print("  %-22s %5.1f%%" % [id, 100.0 * career_years[id] / lives])
	print("  (no full-time career: %.1f%%)" % (100.0 - 100.0 * _sum(career_years.values()) / lives))
	print("Average highest job level by fit stars at hire (full-time jobs):")
	for stars in range(1, 6):
		var totals: Array = stint_levels.get(stars, [0, 0])
		var avg: float = float(totals[0]) / totals[1] if totals[1] > 0 else 0.0
		print("  %d stars: %.2f  (%d jobs)" % [stars, avg, totals[1]])
	print("Death causes:")
	for cause: String in causes:
		print("  %-28s %5.1f%%" % [cause, 100.0 * causes[cause] / lives])
	print("Average final attributes:")
	for attr: String in LifeConst.ATTRIBUTES:
		print("  %-12s %5.1f" % [attr, float(attr_totals[attr]) / lives])
	var tags := bankrupt_profile.keys()
	tags.sort()
	print("Bankrupt lives, situation the year before (%d lives):" % bankrupt)
	for tag: String in tags:
		print("  %-24s %5.1f%%" % [tag, 100.0 * bankrupt_profile[tag] / maxi(bankrupt, 1)])
	worth_record.sort()
	worth_clean.sort()
	prison_years.sort()
	print(("Crime: committed %.1f%%, convicted %.1f%%, imprisoned %.1f%% (median %d years), "
			+ "escaped %.1f%%, death row %.1f%%") % [
		100.0 * crime_lives / lives, 100.0 * convicted / lives, 100.0 * imprisoned / lives,
		_pct(prison_years, 0.5) if not prison_years.is_empty() else 0,
		100.0 * escaped / lives, 100.0 * death_row / lives])
	print("Net worth at death: record median %d (%d lives), clean median %d" % [
		_pct(worth_record, 0.5) if not worth_record.is_empty() else 0, worth_record.size(),
		_pct(worth_clean, 0.5) if not worth_clean.is_empty() else 0])
	if dynasty_mode:
		family_lengths.sort()
		print("Dynasty: %d families finished, generations median %d, max %d; best career streak %d"
				% [family_lengths.size(),
				_pct(family_lengths, 0.5) if not family_lengths.is_empty() else 0,
				family_lengths[-1] if not family_lengths.is_empty() else 0, best_streak])
		for gen in range(1, 5):
			var values: Array[int] = []
			values.assign(worth_by_gen.get(gen, []))
			values.sort()
			if not values.is_empty():
				print("  generation %s: %d lives, median net worth %d" % [
					str(gen) if gen < 4 else "4+", values.size(), _pct(values, 0.5)])
	_print_health(ailments, ailment_lives, causes, health_spent, lives, ailments_had_total,
			addicted_lives, gym_lives)
	print(("Leisure: had a pet %.1f%%, pets per life %.2f; best hobby 50+ %.1f%%, 90+ %.1f%%, "
			+ "wins per life %.2f") % [100.0 * pet_lives / lives, float(pets_total) / lives,
		100.0 * hobby_50 / lives, 100.0 * hobby_90 / lives, float(hobby_wins) / lives])
	pro_ages.sort()
	presents.sort()
	print("Hobby at %d+ in %.1f%% of lives, at %d (median); a job only from a hobby in %.1f%%" % [
		Hobbies.PRO_SKILL, 100.0 * pro_ages.size() / lives,
		_pct(pro_ages, 0.5) if not pro_ages.is_empty() else -1, 100.0 * pro_jobs / lives])
	print("Real birthday presents per life: median %d, most %d" % [_pct(presents, 0.5), presents[-1]])
	for def in hobbies.defs:
		print("  %-12s taken up in %5.1f%% of lives" % [
			def["id"], 100.0 * int(hobby_lives.get(def["id"], 0)) / lives])
	peak_followers.sort()
	sponsor_totals.sort()
	print(("Fame: peak followers median %d, p90 %d, max %d; scandal %.1f%%, virals per life %.2f, "
			+ "brand deals %.1f%% (lifetime median %d)") % [
		_pct(peak_followers, 0.5), _pct(peak_followers, 0.9), peak_followers[-1],
		100.0 * scandal_lives / lives, float(viral_total) / lives,
		100.0 * sponsor_totals.size() / lives,
		_pct(sponsor_totals, 0.5) if not sponsor_totals.is_empty() else 0])
	for t: Array in Fame.TIERS:
		print("  peak %-10s %5.1f%%" % [t[1], 100.0 * int(fame_tiers.get(t[1], 0)) / lives])
	if slot_mode:
		print("Slots: %.1f%% of seasons well kept, %.1f%% neglected" % [
			100.0 * kept_seasons / maxi(slot_seasons, 1),
			100.0 * neglected_seasons / maxi(slot_seasons, 1)])
	print("Cards about companies, per life:")
	for kind: String in company_cards:
		print("  %-12s %.2f" % [kind, float(company_cards[kind]) / lives])
	print("Ribbons: %.2f per life" % (float(ribbons_total) / lives))
	for def in ribbons.defs:
		print("  %-18s %5.1f%%" % [def["id"], 100.0 * int(ribbon_counts.get(def["id"], 0)) / lives])
	_print_countries(by_country)
	_print_milestones(milestones, milestone_counts, lives, milestones_total, pp_total,
			lives_with_milestone)
	if max_tree:
		print("(--max-tree: every life had the whole skill tree)")
	if profile_run:
		print("Profile run: %d PP earned, %d of %d nodes owned (%d PP of %d spent); %s" % [
			pp_total, shared_profile.unlocked.size(), tree.node_ids().size(),
			tree.total_cost() - _unowned_cost(tree, shared_profile), tree.total_cost(),
			("tree finished after %d lives" % tree_done_at) if tree_done_at > 0
					else "tree not finished",
		])
		print("PP earned by life " + ", ".join(pp_by_life))
	print("Events: share of lives where each fired")
	var never: Array[String] = []
	var needs_dynasty: Array[String] = []
	for ev in engine.events:
		var n: int = fired.get(ev["id"], 0)
		if n == 0:
			if not dynasty_mode and _needs_heir(String(ev.get("when", ""))):
				needs_dynasty.append(ev["id"])
			else:
				never.append(ev["id"])
		print("  %-22s %5.1f%%" % [ev["id"], 100.0 * n / lives])
	if not never.is_empty():
		print("NEVER FIRED: " + ", ".join(never))
	if not needs_dynasty.is_empty():
		print("(only for heirs, see --dynasty: %s)" % ", ".join(needs_dynasty))
	quit()


## True for conditions that only hold from the second generation on.
func _needs_heir(when: String) -> bool:
	return "generation()" in when or "career_streak()" in when or "reputation()" in when


## Tags describing the money situation, for the bankruptcy breakdown.
func _money_situation(state: GameState) -> Array[String]:
	var tags: Array[String] = []
	tags.append("unemployed" if state.job == null and not state.retired else "working/retired")
	if state.legal.in_prison():
		tags.append("in prison")
	if state.home != null and state.home.mortgage > 0:
		tags.append("mortgage")
	if state.home != null and state.home.rented:
		tags.append("renting")
	if state.debt > 0:
		tags.append("student debt")
	if state.cars.any(func(c: Car) -> bool: return c.loan > 0):
		tags.append("car loan")
	if state.living(["child"]).size() >= 2:
		tags.append("2+ kids")
	if Education.GRAD_DEGREES.any(func(d: String) -> bool: return state.education.has_degree(d)):
		tags.append("grad degree")
	tags.append("age < 40" if state.player.age < 40 else "age 40+")
	return tags


## Criminal lives commit a crime most years from 14 to 50; everyone else rarely does.
## Picks the crime with the best odds among a random three. Returns true if one was tried.
func _crime_turn(session: LifeSession, criminal: bool) -> bool:
	var state := session.state
	var rng := state.rng
	var age := state.player.age
	if age < 14 or age > 50 or not rng.chance(0.5 if criminal else 0.003):
		return false
	var options := session.activity_options("crime").filter(
			func(o: Dictionary) -> bool: return not Minigames.is_minigame(o["id"]))
	if options.is_empty():
		return false
	var best: Dictionary = {}
	var best_odds := -1.0
	for i in 3:
		var o: Dictionary = rng.pick(options)
		var odds := Crimes.success_chance(state, state.crimes.get_crime(
				String(o["id"]).trim_prefix("crime:")))
		if odds > best_odds:
			best = o
			best_odds = odds
	session.do_activity(best["id"])
	return true


## Pleads guilty to small charges, otherwise hires the best lawyer it can afford.
func _court_turn(session: LifeSession) -> void:
	if not session.in_court() or session.is_over():
		return
	var options := session.court_options()
	var crime_id := Court.case_crime(session.state)
	var guilty := session.state.crimes.sentence_range(crime_id)[1] <= 2
	session.do_court_option(options[0]["id"] if guilty else options[-1]["id"])


## Treats each known ailment with the likeliest cure it can afford (keeping half its money),
## gets checkups more often with age, and sometimes works out, diets or gets surgery.
func _health_turn(session: LifeSession) -> void:
	var state := session.state
	var rng := state.rng
	var age := state.player.age
	var ids := session.activities().map(func(a: Dictionary) -> String: return a["id"])
	if "doctor" in ids:
		if rng.chance(0.3 if age >= 40 else 0.05):
			session.do_activity("health:checkup")
		var best := {}  # ailment id -> [odds, option id]
		for o in session.activity_options("doctor"):
			var parts := String(o["id"]).split(":")
			if parts.size() < 4:
				continue
			var t := state.ailments.get_treatment(parts[2], parts[3])
			if Ailments.price(state, int(t["cost"])) > state.player.money / 2:
				continue
			var odds := Ailments.treatment_chance(state, t, parts[2])
			if odds > float((best.get(parts[2], [0.0, ""]) as Array)[0]):
				best[parts[2]] = [odds, o["id"]]
		for id: String in best:
			if rng.chance(0.85) and not session.is_over():
				session.do_activity(String(best[id][1]))
	if "fitness" in ids:
		if age >= 18 and state.player.money >= 3000 and rng.chance(0.15):
			session.do_activity("health:gym")
		if rng.chance(0.1):
			session.do_activity("health:run")
		if rng.chance(0.08):
			session.do_activity("health:diet")
	if "surgery" in ids and state.player.money > 100000 and rng.chance(0.01):
		session.do_activity("health:surgery:touch_up")


## Takes up favorite hobbies when old enough, works on something most of the time, enters contests,
## sells or gives away some of what it made, and sometimes gets a pet, plays with it and takes it to the vet when it's unwell.
func _leisure_turn(session: LifeSession, favorites: Array[String]) -> void:
	var state := session.state
	var rng := state.rng
	var ids := session.activities().map(func(a: Dictionary) -> String: return a["id"])
	if "hobbies" in ids:
		for id in favorites:
			_hobby_turn(session, id)
		for thing: Dictionary in state.leisure.made.duplicate():
			if String(thing["state"]).is_empty() and int(thing["price"]) > 0 and rng.chance(0.1):
				session.do_activity("hobby:sell:%d" % thing["id"])
	_pet_turn(session)


func _hobby_turn(session: LifeSession, id: String) -> void:
	var state := session.state
	var rng := state.rng
	var options := session.activity_options("hobbies").map(
			func(o: Dictionary) -> String: return o["id"])
	if "hobby:start:" + id in options and rng.chance(0.6):
		session.do_activity("hobby:start:" + id)
	if not state.leisure.hobbies.has(id) or not state.hobby_data.goes_on(state, id):
		return
	var open := Projects.choices(state, id).filter(
			func(c: Dictionary) -> bool: return not c["off"])
	for contest: Dictionary in open.filter(func(c: Dictionary) -> bool: return c["contest"]):
		if rng.chance(0.5):
			session.do_activity(contest["id"])
	open = open.filter(func(c: Dictionary) -> bool: return not c["contest"])
	if state.leisure.works.has(id) or open.is_empty() or not rng.chance(0.6):
		return
	var work: Dictionary = rng.pick(open)
	var option := String(work["id"])
	if work["who"]:
		option += ":%d" % (rng.pick(Projects.takers(state, id, option.get_slice(":", 3))) as Dictionary)["id"]
	session.do_activity(option)


# Like somebody who cares, most of the time.
func _pet_turn(session: LifeSession) -> void:
	var state := session.state
	var rng := state.rng
	var leisure := state.leisure
	if PetMoments.has_asker(state) and rng.chance(0.2):
		session.do_activity(String((rng.pick(PetMoments.ask_options(state)) as Dictionary)["id"]))
	if leisure.pets.is_empty() and state.player.money > 10000 and rng.chance(0.08):
		session.do_activity("pets:adopt" if rng.chance(0.6) else "pets:buy:" + String(
				rng.pick(state.pet_data.kinds)["id"]))
	for pet: Dictionary in leisure.pets.duplicate():
		var id := int(pet["id"])
		if rng.chance(0.7):
			session.do_activity("pets:play:%d" % id)
		var lessons := state.pet_data.lessons(state, id)
		if not lessons.is_empty() and rng.chance(0.6):
			session.do_activity(lessons[0]["id"])
		if Pets.can_show(state, pet) and rng.chance(0.6):
			session.do_activity("pets:show:%d" % id)
		if int(pet["health"]) < 60 or (Pets.is_old(pet) and rng.chance(0.4)):
			session.do_activity("pets:vet:%d" % id)
		for way: Dictionary in PetMoments.good_year_options(state, pet).slice(2):
			session.do_activity(way["id"])


## Answers the waiting events at random, mostly sensibly for a race and a drug offer. Counts what came
## up in company_cards and manual_seen.
func _answer_events(session: LifeSession, company_cards: Dictionary,
		manual_seen: Dictionary) -> void:
	while session.has_pending() and not session.is_over():
		var current := session.current_event()
		if current.has("card") and session.state.pending_events[0].has("company"):
			company_cards[current["id"]] = int(company_cards.get(current["id"], 0)) + 1
		if current.get("manual", false):
			manual_seen[current["id"]] = true
		var choices: Array = current["choices"]
		var pick := session.state.rng.randi_range(0, choices.size() - 1)
		if current.get("office", "") == "race" and session.state.rng.chance(0.85):
			pick = 0  # most players outwork the rival
		if String(current["id"]).begins_with("drugs_offer") \
				and session.state.rng.chance(SAYS_NO):
			pick = 0
		session.choose(pick)
		_court_turn(session)


## Goes out, walks, reads and plays the kid games now and then, keeps going to the group after a
## cure, and visits the casino: a gambler every year, others rarely.
func _fun_turn(session: LifeSession, gambler: bool) -> void:
	var state := session.state
	var rng := state.rng
	for row in session.activities():
		var id := String(row["id"])
		if id == Casino.ID:
			for i in Casino.BETS:
				if Casino.can_bet(state, 0) and state.player.money > 2000 \
						and rng.chance(0.8 if gambler else 0.03):
					session.casino(String(rng.pick(["red", "slots"])), 0)
			continue
		if not (id in Outings.ACTIVITIES or PlayTime.is_activity(id)
				or id in Pastimes.ACTIVITIES or id.begins_with(Addiction.CLEAN_PREFIX)) \
				or not rng.chance(FUN_SHARE):
			continue
		var option := _fun_option(session, id)
		if option.has("open"):  # a second step: the diary's mood, the fortune teller's card
			option = _fun_option(session, option["open"])
		if not option.is_empty() and not session.is_over():
			session.do_activity(String(option["id"]))


# One of the options I can take and afford, {} without any.
func _fun_option(session: LifeSession, id: String) -> Dictionary:
	var state := session.state
	var options := session.activity_options(id).filter(func(o: Dictionary) -> bool:
		return not o.get("off", false) and int(o.get("cost", 0)) * 20 <= state.player.money)
	return {} if options.is_empty() else state.rng.pick(options)


## Joins one or two platforms and posts once a year on each, mostly wholesome.
func _fame_turn(session: LifeSession) -> void:
	var state := session.state
	var rng := state.rng
	if state.player.age > 60 or "social" not in session.activities().map(
			func(a: Dictionary) -> String: return a["id"]):
		return
	var fame := state.fame
	if fame.platforms.size() < 2 and rng.chance(0.3):
		var joins := session.activity_options("social").filter(
				func(o: Dictionary) -> bool: return String(o["id"]).begins_with("social:join:"))
		if not joins.is_empty():
			session.do_activity(String(rng.pick(joins)["id"]))
	for id: String in fame.platforms.duplicate():
		if rng.chance(0.5):
			var lists := state.social_data.ideas_for(state, id)
			var ideas: Array = (lists["mine"] as Array) + (lists["any"] as Array)
			if not ideas.is_empty() and not state.social_data.has_posted(state, id):
				session.do_activity((rng.pick(ideas) as Dictionary)["id"])
	if rng.chance(0.3):
		var extras := state.social_data.extra_options(state).filter(
				func(o: Dictionary) -> bool: return not o["off"])
		if not extras.is_empty():
			session.do_activity((rng.pick(extras) as Dictionary)["id"])


## Behaves, works out, asks for parole when it can and sometimes tries to escape.
func _prison_turn(session: LifeSession) -> void:
	var rng := session.state.rng
	var ids := session.activities().map(func(a: Dictionary) -> String: return a["id"])
	for id: String in ["prison:appeal", "prison:behave", "prison:workout", "prison:parole"]:
		if id in ids and session.state.legal.in_prison():
			session.do_activity(id)
	if "prison:escape" in ids and session.state.legal.in_prison() and rng.chance(0.1):
		session.do_activity("prison:escape")


## Time-slot mode: tops up any need below half, lowest first.
func _care_turn(session: LifeSession) -> void:
	var state := session.state
	if state.player.age < Slots.NEEDS_AGE:
		return
	var by_need := {"energy": "care:rest", "hunger": "care:eat", "hygiene": "care:wash"}
	var order: Array[String] = Slots.NEEDS.duplicate()
	order.sort_custom(func(a: String, b: String) -> bool:
		return float(state.slots.needs[a]) < float(state.slots.needs[b]))
	for need in order:
		if float(state.slots.needs[need]) < 50.0 and Slots.can_act(state):
			session.do_activity(by_need[need])


## A rough "typical player": socializes, dates, marries, has kids, keeps family close.
## Uses the session's RNG so runs stay reproducible.
func _social_turn(session: LifeSession) -> void:
	var state := session.state
	var rng := state.rng
	var age := state.player.age
	var single := state.living(["partner", "spouse"]).is_empty()
	if age >= 5 and rng.chance(0.25):
		session.do_activity("meet")
	if age >= 18 and age <= 50 and single and rng.chance(0.35):
		session.do_activity(rng.pick(["date_male", "date_female"]))
	elif age >= 18 and not single and rng.chance(0.005):
		session.do_activity(rng.pick(["date_male", "date_female"]))  # rare cheater
	for r in state.living(["partner", "spouse"]):
		_do_if_offered(session, r, "spend_time" if state.love_data == null or state.legal.in_prison() else "chat")
	for r in state.living(["partner"]):
		if age >= 22 and r.closeness >= 60 and rng.chance(0.5):
			session.interact(r.person.id, "propose")
	for r in state.living(["spouse"]):
		var kids := state.living(["child"]).size()
		if age >= 24 and age <= 42 and kids < 3 and rng.chance(0.5):
			_do_if_offered(session, r, "try_for_baby")
	# Spend time with a couple of random people.
	var known := state.living()
	for i in mini(2, known.size()):
		var r: Relationship = rng.pick(known)
		_do_if_offered(session, r, "spend_time")


func _do_if_offered(session: LifeSession, r: Relationship, action: String) -> void:
	if session.person_actions(r.person.id).any(func(a: Dictionary) -> bool: return a["id"] == action):
		session.interact(r.person.id, action)


## A date and a night with a partner, a night out now and then without one, and the end of whatever
## came of it.
func _love_turn(session: LifeSession) -> void:
	var state := session.state
	var rng := state.rng
	if state.love_data == null:
		return
	for r in state.living(["partner", "spouse"]):
		if not rng.chance(DATE_SHARE):
			continue
		var free := state.love_data.dates(state, r).filter(func(d: Dictionary) -> bool:
			return not d["off"] and int(d["cost"]) * 20 < state.player.money + 1)
		if not free.is_empty():
			session.love("date", "%s:%d" % [rng.pick(free)["id"], rng.randi_range(0, 2)], r.person.id)
		if Nights.can_make_love(state, r) and Nights.in_the_mood(r):
			session.love("night", "careful", r.person.id)
		if Love.can_move_in(state, r):
			session.love("move_in", "", r.person.id)
	if Love.promised(state) == null and Love.after_dark(state) and state.player.age < 70 \
			and rng.chance(NIGHT_OUT_SHARE):
		var places := Nights.places(state).filter(func(p: Dictionary) -> bool:
			return not p["off"] and p["id"] != "speed")
		if not places.is_empty() and session.love("out", rng.pick(places)["id"]).get("next", "") == "stranger":
			if session.love("stranger", rng.pick(["talk", "number", "home"])).get("next", "") == "home":
				session.love("one_night", "theirs:" + ("careful" if rng.chance(0.8) else "not"))
				session.love("morning", rng.pick(["breakfast", "number", "sneak", "thank"]))
	while not state.love.fling.is_empty() and not session.is_over() and not state.legal.in_prison():
		var rows: Array = Flings.view(state)["rows"]
		var open := rows.filter(func(m: Dictionary) -> bool: return not m["off"])
		if Flings.left(state) > 0:
			session.love("memory", rng.pick(open)["id"])
		else:
			session.love("goodbye", rng.pick(["proper", "address", "leave"]))


## A rough "typical student/worker": studies sometimes, goes to university when it can,
## takes the best-fit job, works hard sometimes and retires at 65.
func _work_turn(session: LifeSession) -> void:
	var state := session.state
	var rng := state.rng
	var careers := session.careers
	var actions := session.work_actions().map(func(a: Dictionary) -> String: return a["id"])
	if "study" in actions and rng.chance(0.5):
		session.do_work_option("study")
	if "clubs" in actions and state.education.club.is_empty() and rng.chance(0.4):
		var clubs := session.work_options("clubs")
		if not clubs.is_empty():
			session.do_work_option(rng.pick(clubs)["id"])
	if "cheat" in actions and rng.chance(0.1):
		session.do_work_option("cheat")
	if "run_president" in actions and rng.chance(0.15):
		session.do_work_option("run_president")
	if "university" in actions and state.player.age < 30 and rng.chance(0.7):
		var majors := session.work_options("university")
		if not majors.is_empty():
			session.do_work_option(_best_major(state, careers))
	if "grad_school" in actions and rng.chance(0.2):
		var programs := session.work_options("grad_school")
		if not programs.is_empty():
			session.do_work_option(rng.pick(programs)["id"])
	var job := state.job
	var wants_job: bool = job == null \
			or (careers.get_career(job.career_id).get("part_time", false) \
			and not state.education.in_school())
	if "find_job" in actions and wants_job and (not state.education.in_school() or rng.chance(0.3)):
		_apply_jobs(session, 3)
	if state.job != null:
		_office_turn(session)
		if "retire" in actions and state.player.age >= 65:
			session.do_work_option("retire")


## Changes work style now and then (never past a safe All in), asks for raises when allowed and
## otherwise does something with one or two people at work.
func _office_turn(session: LifeSession) -> void:
	var state := session.state
	var rng := state.rng
	var job := state.job
	if job.style_years == 0 and rng.chance(0.5):
		session.set_work_style(rng.pick([Job.COAST, Job.STEADY, Job.STEADY, Job.ALL_IN, Job.ALL_IN]))
	elif job.style == Job.ALL_IN and job.style_years >= CareerSystem.SAFE_YEARS \
			and rng.chance(0.7):
		session.set_work_style(Job.STEADY)
	for r in state.living(Crew.KINDS):
		if state.job == null:
			return
		# Now and then something unkind; mostly not.
		var ids := session.person_actions(r.person.id).map(
				func(a: Dictionary) -> String: return a["id"]).filter(
				func(id: String) -> bool:
					return not (id in UNKIND_AT_WORK) or rng.chance(0.15))
		if "ask_raise" in ids and rng.chance(0.7):
			session.interact(r.person.id, rng.pick(["ask_raise", "ask_raise_high"]))
		elif not ids.is_empty() and rng.chance(0.25):
			session.interact(r.person.id, rng.pick(ids))


## Applies to up to `count` openings (full-time only when out of school) until hired:
## usually the best fits, sometimes a random one first so every fit level shows up in the stats.
func _apply_jobs(session: LifeSession, count: int) -> void:
	var state := session.state
	var listings := session.careers.listings(state).filter(func(l: Dictionary) -> bool:
		var career: Dictionary = l["career"]
		return state.education.in_school() or not career.get("part_time", false))
	if not listings.is_empty() and state.rng.chance(0.3):
		listings.push_front(listings.pop_at(state.rng.randi_range(0, listings.size() - 1)))
	for listing: Dictionary in listings.slice(0, count):
		var option_id := "job:" + String(listing["career"]["id"])
		if option_id in state.applications:
			continue
		var held := state.job
		session.do_work_option(option_id)
		if state.job != held:
			return


## A rough "typical spender": moves out at 22–25 when rent fits the budget, buys the
## biggest home a mortgage allows (keeping a cash cushion), a car when it's cheap relative to
## savings (replaced once worn out), invests half the surplus cash, and takes the odd vacation.
func _money_turn(session: LifeSession) -> void:
	var state := session.state
	var rng := state.rng
	var p := state.player
	if p.age < Money.MIN_AGE:
		return
	var assets := session.assets
	var income := FinanceSystem.net_income(state)
	var situation := FinanceSystem.living_situation(state)
	if situation == "couch" or (situation == "parents" and p.age >= 22 and rng.chance(0.4)):
		var best_rent := ""
		var lowest := income * 3 / 10 + 1
		for o in session.money_options("rent_home"):
			var rent := Money.home_rent(state, assets.home(String(o["id"]).trim_prefix("rent:")))
			if rent < lowest:
				best_rent = o["id"]
				lowest = rent
		if not best_rent.is_empty():
			session.do_money_option(best_rent)
	if situation != "own" and p.age >= 25:
		var best_buy := ""
		var best_price := 0
		# Old town has the prices the economy was balanced for.
		for o in session.money_options("buy_home@old_town"):
			var parts := String(o["id"]).split(":")
			var price := Money.home_price(state, assets.home(parts[1]), assets.hood(parts[3]))
			var left_after_down := p.money - FinanceSystem.mortgage_down_payment(price)
			if parts[2] == "mortgage" and left_after_down >= 20000 and price > best_price:
				best_buy = o["id"]
				best_price = price
		if not best_buy.is_empty():
			session.do_money_option(best_buy)
	# Locked-in mortgage rates: refinance once the credit score earns a better one.
	if session.money_options("sheet:home").any(
			func(o: Dictionary) -> bool: return o["id"] == "refinance:home"):
		session.do_money_option("refinance:home")
	# Broke and jobless: give up the rental and move back in with family or a friend's couch.
	if situation == "rent" and state.job == null and not state.retired and p.money < 0:
		session.do_money_option("stop_renting")
	# Worn-out cars crash more, so they get sold and replaced.
	if not state.cars.is_empty() and state.cars[0].condition < 40 and state.cars[0].loan == 0:
		session.do_money_option("sellcar:0")
	if state.cars.is_empty():
		var best_car := ""
		var best_car_price := 0
		for o in session.money_options("buy_car"):
			var parts := String(o["id"]).split(":")
			var price := int(assets.car(parts[1]).get("price", 0))
			if parts[2] == "cash" and price * 3 <= p.money and price > best_car_price:
				best_car = o["id"]
				best_car_price = price
		if not best_car.is_empty():
			session.do_money_option(best_car)
	# Now and then, try to move abroad (any country that would take the player).
	if p.age >= 22 and p.age <= 50 and rng.chance(0.01):
		var visas := session.money_options("emigrate")
		if not visas.is_empty():
			session.do_money_option(String(rng.pick(visas)["id"]))
	# Keeps a year of bills in cash before investing.
	var bills := FinanceSystem.yearly_expenses(state, assets) \
			+ FinanceSystem.loan_payments_due(state)
	var cushion := maxi(10000, bills)
	if p.money > cushion:
		var stocks := state.finances.stocks
		var fund: String = Companies.FUND if rng.chance(0.75) else rng.pick(["company", "coin"])
		var coins := WildMarket.coins(stocks, assets.companies)
		fund = rng.pick(stocks.listed(assets.companies)) if fund == "company" or (
				fund == "coin" and coins.is_empty()) else rng.pick(coins) if fund == "coin" else fund
		var target := (p.money - cushion) / 2
		for amount: int in [100000, 10000, 1000]:
			if amount <= target:
				session.trade("buy", fund, mini(amount / stocks.price(fund),
						Stocks.max_buy(state, assets, fund)))
				break
	if _collector != null:
		_collect_turn(session, cushion)
	if rng.chance(0.15):
		var trip := ""
		var trip_price := 0
		for o in session.money_options("vacation"):
			var price := int(assets.vacation(String(o["id"]).trim_prefix("vac:")).get("price", 0))
			if price * 20 <= p.money and price > trip_price:
				trip = o["id"]
				trip_price = price
		if not trip.is_empty():
			session.do_money_option(trip)


## Now and then buys something from the dealer with spare money, has it looked at, or sells.
## Rolls its own dice, so lives with and without a collection (--no-collect) can be compared.
func _collect_turn(session: LifeSession, cushion: int) -> void:
	var state := session.state
	var c := state.finances.collection
	var rng := _collector
	if rng.chance(0.25):
		for offer in Collecting.offers(state, session.assets):
			if int(offer["price"]) * 4 <= state.player.money - cushion:
				session.collect("buy", offer["id"])
				session.collect("expert" if rng.chance(0.5) else "restore", offer["id"])
				break
	if rng.chance(0.3):
		_bid_at_auction(session, cushion)
	if rng.chance(0.3) and FleaMarket.is_open(state) \
			and int(FleaMarket.view(state, session.assets)["price"]) < state.player.money - cushion:
		session.flea("take")
	if state.finances.will_things.is_empty() and rng.chance(0.05):
		Will.give_things(state, Will.FAIR)
	if not c.pieces.is_empty() and rng.chance(0.05):
		var id := String(rng.pick(c.pieces.keys()))
		session.auction("sell", id,
				int(Auction.least_view(state, session.assets, id)["proud" if rng.chance(0.5) else "fair"])
				if Auction.can_sell(state) else 0)
	if not c.pieces.is_empty() and rng.chance(0.05):
		session.collect("sell", rng.pick(c.pieces.keys()))
	if not c.covered and rng.chance(0.2):
		session.collect("cover", "on")


# Goes for one lot, up to about what I think it's worth, now and then with a big jump.
func _bid_at_auction(session: LifeSession, cushion: int) -> void:
	var state := session.state
	var c := state.finances.collection
	for lot in c.lots:
		if lot["odd"] and _collector.chance(0.5):
			session.collect("check", lot["id"])
		var most := mini(roundi(Collecting.worth(c, session.assets.valuables, lot["id"], lot) * 0.95),
				(state.player.money - cushion) / 4)
		if int(lot["start"]) > most or session.auction("enter", lot["id"]).is_empty():
			continue
		while not c.live.is_empty():
			var next := Auction.next_bid(c.live)
			var amount := roundi(next * 1.3) if _collector.chance(0.2) else next
			if amount > most:
				amount = next
			if amount > most or session.auction("bid", "", amount).is_empty():
				session.auction("stop")
		return


func _print_countries(by_country: Dictionary) -> void:
	if by_country.is_empty() or by_country.has(""):
		return
	print("By birth country: lives, mean lifespan, median net worth, bankruptcy, emigrated")
	var ids := by_country.keys()
	ids.sort_custom(func(a: String, b: String) -> bool:
		return by_country[a]["lives"] > by_country[b]["lives"])
	for id: String in ids:
		var cs: Dictionary = by_country[id]
		var ages: Array[int] = []
		ages.assign(cs["ages"])
		var worth: Array[int] = []
		worth.assign(cs["worth"])
		worth.sort()
		var n: int = cs["lives"]
		print("  %-14s %4d  %5.1f  %12d  %5.1f%%  %5.1f%%" % [
			id, n, _mean(ages), _pct(worth, 0.5), 100.0 * cs["bankrupt"] / n,
			100.0 * cs["moved"] / n,
		])


func _print_milestones(milestones: Milestones, counts: Dictionary, lives: int, total: int,
		pp: int, lives_with_any: int) -> void:
	print("Milestones: %.2f per life, %.2f PP per life, %.1f%% of lives earn at least one" % [
		float(total) / lives, float(pp) / lives, 100.0 * lives_with_any / lives])
	var by_tier := {}
	var rows: Array[String] = []
	for def in milestones.defs:
		var ranks := Milestones.ranks(def)
		for r in ranks.size():
			var key := "%s %d" % [def["id"], r + 1]
			var tier: String = ranks[r]["tier"]
			var n := int(counts.get(key, 0))
			by_tier[tier] = maxf(float(by_tier.get(tier, 0.0)), 100.0 * n / lives)
			var label := String(def["id"]) + (" %d" % (r + 1) if ranks.size() > 1 else "")
			rows.append("  %-24s %-10s %5.1f%%" % [label, tier, 100.0 * n / lives])
	print("Highest earn rate per tier (targets: gold <= ~3%, legendary <= ~0.5%):")
	for tier in Milestones.TIERS:
		print("  %-10s %5.1f%%" % [tier, float(by_tier.get(tier, 0.0))])
	print("Milestone earn rates:")
	for row in rows:
		print(row)


# Buys the cheapest node the profile can afford, repeatedly (ties by id).
func _buy_cheapest_nodes(tree: SkillTree, profile: Profile) -> void:
	while true:
		var best := ""
		for id in tree.node_ids():
			if tree.can_unlock(profile, id).is_empty() \
					and (best.is_empty() or tree.cost(id) < tree.cost(best) \
					or (tree.cost(id) == tree.cost(best) and id < best)):
				best = id
		if best.is_empty():
			return
		tree.unlock(profile, best)


func _unowned_cost(tree: SkillTree, profile: Profile) -> int:
	var total := 0
	for id in tree.node_ids():
		if id not in profile.unlocked:
			total += tree.cost(id)
	return total


func _best_major(state: GameState, careers: Careers) -> String:
	var best := ""
	var best_score := -1
	for major in careers.majors:
		var score := 0
		for attr: String in major.get("attrs", []):
			score += state.player.get_attr(attr)
		if score > best_score:
			best = "uni:" + String(major["id"])
			best_score = score
	return best


func _track_job(session: LifeSession, years_by_career: Dictionary,
		stints: Array[Dictionary]) -> void:
	var job := session.state.job
	if job == null or session.careers.get_career(job.career_id).get("part_time", false):
		return
	years_by_career[job.career_id] = int(years_by_career.get(job.career_id, 0)) + 1
	if stints.is_empty() or stints[-1]["job"] != job:
		var fit := Careers.fit(session.state.player, session.careers.get_career(job.career_id))
		stints.append({"job": job, "stars": Attributes.fit_stars(fit), "max_level": job.level})
	stints[-1]["max_level"] = maxi(stints[-1]["max_level"], job.level)


func _print_health(ailments: Ailments, ailment_lives: Dictionary, causes: Dictionary,
		spent: Array[int], lives: int, had_total: int, addicted: int, gym: int) -> void:
	spent.sort()
	print(("Health: %.2f kinds of ailment per life, addiction %.1f%%, 10+ workout years %.1f%%, "
			+ "medical spending median %d, p90 %d") % [
		float(had_total) / lives, 100.0 * addicted / lives, 100.0 * gym / lives,
		_pct(spent, 0.5), _pct(spent, 0.9)])
	for def in ailments.defs:
		var id := String(def["id"])
		var died := int(causes.get(String(def.get("death", "")), 0)) if def.has("death") else 0
		print("  %-16s had %5.1f%%, died of it %4.1f%%" % [
			id, 100.0 * int(ailment_lives.get(id, 0)) / lives, 100.0 * died / lives])


func _sum(values: Array) -> int:
	var total := 0
	for v: int in values:
		total += v
	return total


## "--key value" pairs; a "--flag" without a value is stored as "true".
func _parse_args(raw: PackedStringArray) -> Dictionary:
	var out := {}
	for i in raw.size():
		if not raw[i].begins_with("--"):
			continue
		var has_value := i + 1 < raw.size() and not raw[i + 1].begins_with("--")
		out[raw[i].substr(2)] = raw[i + 1] if has_value else "true"
	return out


func _mean(values: Array[int]) -> float:
	var total := 0
	for v in values:
		total += v
	return float(total) / values.size()


func _pct(sorted_values: Array[int], p: float) -> int:
	return sorted_values[clampi(int(p * sorted_values.size()), 0, sorted_values.size() - 1)]
