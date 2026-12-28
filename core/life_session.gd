class_name LifeSession
extends RefCounted
## Runs one life: Age Up, yearly events, the player's choices, people, activities,
## school, work and money.
## The UI talks only to this class (through GameManager).

## A gift I pass on is remembered like a small one from a shop.
const PASS_ON := "gift_cheap"

var state: GameState
var events: EventEngine
var people: People
var interactions: Interactions
var careers: Careers
var assets: Assets
var countries: Countries
var crimes: Crimes
var ailments: Ailments
var pet_data: Pets
var hobby_data: Hobbies
var social_data: Social
var time := TimeService.new()
## Weight for 0, 1, 2, 3… events per year.
var events_per_year_weights: Array[int] = [25, 45, 22, 8]
## Chance per year of one extra event drawn only from once-in-a-lifetime events ("once": true,
## e.g. the first day of school or a driving test), which the full pool would otherwise drown out.
var milestone_event_chance := 0.6
## Events of the year just started that needed no answer, for the Life page (runtime only):
## [{"text", "target": person id or 0, "art"?, "before", "after": see snapshot(), "card"?: how one
## about a company looks (see CompanyEvents)}].
var notices: Array[Dictionary] = []
## The snapshot() right after a verdict: what the sentence then costs is on cards of its own.
var after_verdict: Dictionary = {}
# The minigame being played: its option id and Minigames.setup() data (runtime only).
var _minigame_id := ""
var _minigame: Dictionary = {}
var _asset_system: AssetSystem
# The part of the books for what happens to my money now (see Ledger).
var _part := "rest"


func _init(game_state: GameState, event_engine: EventEngine, people_factory: People,
		interaction_data: Interactions, career_data: Careers, asset_data: Assets,
		country_data: Countries = null, crime_data: Crimes = null,
		ailment_data: Ailments = null, pets: Pets = null, hobbies: Hobbies = null,
		social: Social = null) -> void:
	state = game_state
	events = event_engine
	people = people_factory
	interactions = interaction_data
	careers = career_data
	assets = asset_data
	state.careers = careers
	state.assets = assets
	countries = country_data
	state.countries = countries
	TextFormat.currency_symbol = Countries.symbol(state)
	crimes = crime_data if crime_data != null else Crimes.new()
	state.crimes = crimes
	ailments = ailment_data if ailment_data != null else Ailments.new()
	state.ailments = ailments
	pet_data = pets if pets != null else Pets.new()
	hobby_data = hobbies if hobbies != null else Hobbies.new()
	state.pet_data = pet_data
	state.hobby_data = hobby_data
	social_data = social if social != null else Social.new()
	state.social_data = social_data
	time.register(WorldSystem.new())
	time.register(AgingSystem.new())
	time.register(HealthSystem.new(ailments))
	time.register(LeisureSystem.new(pet_data, hobby_data))
	time.register(FameSystem.new())
	time.register(CrimeSystem.new(crimes))
	time.register(RelationshipSystem.new(people))
	time.register(LoveSystem.new(people))
	time.register(NpcLifeSystem.new(people, events))
	time.register(GiftSystem.new())
	time.register(EducationSystem.new(careers, people))
	time.register(CareerSystem.new(careers, people, events))
	_asset_system = AssetSystem.new(assets, people)
	time.register(_asset_system)
	time.register(FinanceSystem.new(assets))
	Ledger.open(state)
	# Saves from before school people existed get their class now.
	School.sync_people(state, people)
	Stocks.sync(state, assets)
	Ledger.settle(state, "shares")
	Collecting.sync(state, assets)
	# Also drops pending events removed from the data, or whose target is gone, since the save.
	_drop_stale_pending()
	if not is_over():
		state.mark_year()


func is_over() -> bool:
	return not state.player.alive


func has_pending() -> bool:
	return not state.pending_events.is_empty()


## Stats, attributes, money and (with r) closeness right now, to tell later what something changed.
func snapshot(r: Relationship = null) -> Dictionary:
	var stats := {}
	for key in LifeConst.BASIC_STATS:
		stats[key] = Attributes.value_of(state.player, key)
	return {
		"stats": stats,
		"attributes": state.player.attributes.duplicate(),
		"money": state.player.money,
		"closeness": r.closeness if r != null else -1,
		"them": r.person.stats.duplicate() if r != null else {},
	}


## Advances a year, applies automatic events and queues choice events.
## Returns the texts of automatic events, for the feed.
## In time-slot mode this ends a season; the yearly tick only runs after Winter.
func age_up() -> Array[String]:
	_begin("event")
	var texts := _advance()
	_cover_child()
	state.stamp_deaths()
	_seed_new_people()
	return texts


## The first event waiting for a choice, or {} if none. One about a company has a "card".
func current_event() -> Dictionary:
	if not has_pending():
		return {}
	var pending := state.pending_events[0]
	if pending.has(SecondChance.KEY):
		return SecondChance.view(state, events.open_event(state, pending["id"]), pending, current_target())
	return CompanyEvents.view(state, assets, pending) if pending.has("company") \
			else Attic.view(state, assets) if pending.has("piece") \
			else Pastimes.view(state, pending["pastime"]) if pending.has("pastime") \
			else state.moment_data.view(state, pending) if pending.has("moment") \
			else events.open_event(state, pending["id"])


## The person the current event is about, or null.
func current_target() -> Relationship:
	if not has_pending():
		return null
	return state.find_relation(int(state.pending_events[0]["target"]))


## Resolves the first pending event. Returns EventEngine.resolve's result.
func choose(choice_index: int) -> Dictionary:
	assert(has_pending(), "no pending event")
	var target := current_target()
	state.log_about = _about(target, String(current_event().get("art", "")))
	var pending: Dictionary = state.pending_events.pop_front()
	_begin("shares" if pending.has("company") else "things" if pending.has("piece")
			else Ledger.of_activity("hobby:contest")
			if String(pending.get("pastime", "")).get_slice(":", 0) in Projects.CARDS
			else "outings" if pending.has("pastime")
			else events.money_part(String(pending.get("id", ""))))
	if pending.has("piece"):
		state.log_about = {"art": "valuables/" + String(pending["piece"])}
	var result := {}
	state.leisure.extra = {}
	if pending.has("company"):
		result = CompanyEvents.resolve(state, assets, pending, choice_index)
		if result.has("again"):
			state.pending_events.push_front(pending)
	elif pending.has("piece"):
		result = Attic.resolve(state, assets, choice_index)
	elif pending.has("pastime"):
		result = Pastimes.resolve(state, pending["pastime"], choice_index)
	elif pending.has("moment"):
		result = state.moment_data.resolve(state, pending, choice_index)
	else:
		var ev := events.open_event(state, pending["id"])
		var option := choice_index
		choice_index = int(pending.get(SecondChance.KEY, choice_index))
		if not (ev.has("office") or ev.has("arrival") or ev.has("scene") \
				or ev.has("body") or pending.has(SecondChance.KEY)) \
				and SecondChance.offers(state, ev["choices"][choice_index]):
			var tried: Dictionary = ev["choices"][choice_index]
			var works := state.rng.chance(EventEngine.success_chance(state, tried, target))
			if not works:
				pending[SecondChance.KEY] = choice_index
				state.pending_events.push_front(pending)
				state.log_about = {}
				return {"asks_again": true, "text": "", "success": false, "rolled": true}
			result = EventEngine.apply_choice(state, tried, true, target)
		elif pending.has(SecondChance.KEY):
			result = SecondChance.resolve(state, ev["choices"][choice_index], option, target)
		else:
			result = Advancement.resolve_event(state, people, ev["office"], choice_index, target) \
					if ev.has("office") \
					else Arrivals.resolve(state, people, ev, choice_index, target) \
					if ev.has("arrival") else events.resolve(state, ev, choice_index, target)
		GiftSystem.on_answer(state, pending["id"], choice_index, target, result["text"])
		var choice: Dictionary = ev.get("choices", [])[choice_index]
		if choice.has("starts") and result["success"]:
			Flings.start(state, target.person, choice["starts"])
			result["opens"] = "fling"
	Nights.tidy(state)
	state.log_about = {}
	if not state.leisure.party.is_empty() and String(pending.get("id", "")) in Party.moment_ids():
		result["party"] = state.leisure.party
		state.leisure.party = {}
	if is_over():
		state.pending_events.clear()
	_drop_stale_pending()
	return result


## True while a court case is open; resolve it with do_court_option() before aging up.
func in_court() -> bool:
	return Court.has_case(state)


func court_prompt() -> String:
	return Court.prompt(state)


func court_options() -> Array[Dictionary]:
	return Court.options(state)


func do_court_option(option_id: String) -> String:
	_begin("court")
	var was_inside := state.legal.in_prison()
	var lost := Court.at_stake(state)
	var text := Court.resolve(state, option_id)
	state.log_entry(text)
	_drop_stale_pending()
	after_verdict = snapshot()
	if state.legal.in_prison() and not was_inside:
		var had_cards := state.moments.size()
		Court.go_inside(state, lost)
		var asked: Array[Dictionary] = BigMoments.offer(state, had_cards)["ask"]
		state.pending_events.assign(asked + state.pending_events)
	return text


## Empty when time-slot mode has no slot left this season. with_used: see Interactions.available.
func person_actions(person_id: int, with_used := false) -> Array[Dictionary]:
	if not Slots.can_act(state):
		return []
	return interactions.available(state, state.find_relation(person_id), with_used)


func interact(person_id: int, interaction_id: String) -> Dictionary:
	if not Slots.can_act(state):
		return {"text": Slots.out_of_time(), "rolled": false, "success": false}
	Slots.spend(state)
	state.log_about = {"person": person_id}
	_begin("gifts")
	var result := interactions.perform(state, people, state.find_relation(person_id), interaction_id)
	state.log_about = {}
	_drop_stale_pending()
	return result


## A birthday gift (see GiftBox): "use", "back", "keep", "keep:<index of what makes room>" or
## "pass:<person id>". Returns what came of it.
func do_gift(gift_id: int, option: String) -> String:
	_begin("gifts")
	var verb := option.get_slice(":", 0)
	var gift := GiftBox.find(state, gift_id)
	var takes_time: bool = verb == "pass" or (verb == "use"
			and GiftBox.thing_of(state, gift).get("use", "") in GiftBox.TOGETHER)
	if takes_time and not Slots.can_act(state):
		return Slots.out_of_time()
	var text := ""
	if verb == "pass":
		var to := state.find_relation(option.get_slice(":", 1).to_int())
		if to not in gift_takers(gift_id):
			return ""
		var before := to.closeness
		text = GiftBox.pass_on(state, gift_id, to, Interactions.closeness_scale(to))
		if not text.is_empty():
			state.remember_interaction(to, PASS_ON, "I gave {target} a gift.", to.closeness - before, text)
			to.interactions_this_year += 1
	elif option.begins_with("keep:"):
		text = GiftBox.keep(state, gift_id, option.get_slice(":", 1).to_int())
	else:
		text = GiftBox.act(state, gift_id, verb)
	if takes_time and not text.is_empty():
		Slots.spend(state)
	Ledger.settle(state, _part)
	return text


## Love and nights (see Love, Nights, MaybeApp and Flings). person_id and option depend on the verb:
## with a person "date" ("<date>:<answer>", "" for a quiet evening), "move_in", "night" ("careful",
## "nature" or "film"), "casual"; on my
## own "out" (a place), "stranger", "one_night" ("mine:careful"), "morning", "answer", "tick",
## "swipe" ("yes" or "no"), "memory" and "goodbye". Returns what the function there gives, {} when it
## can't be done, or only a "text" when there's no time left this season.
func love(verb: String, option := "", person_id := 0) -> Dictionary:
	if state.love_data == null or is_over() or state.legal.in_prison():
		return {}
	var r := state.find_relation(person_id)
	if verb in ["date", "move_in", "night", "casual"] and (r == null or not r.is_alive()
			or not r.is_lover()):
		return {}
	var takes_time := verb in ["date", "move_in", "night", "out"] \
			or (verb == "casual" and option in ["see", "stay"])
	if takes_time and not Slots.can_act(state):
		return {"text": Slots.out_of_time(), "icon": "clock"}
	_begin("dates")
	var what := option.get_slice(":", 0)
	var how := option.get_slice(":", 1) if ":" in option else ""
	var result := {}
	match verb:
		"date":
			result = state.love_data.go_on(state, r, option)
		"move_in":
			result = Love.move_in(state, r)
		"night":
			result = Nights.spend(state, people, r, option)
		"casual":
			result = Nights.with_casual(state, r, option)
		"out":
			result = Nights.go_out(state, people, option)
		"stranger":
			result = Nights.approach(state, option)
		"one_night":
			result = Nights.one_night(state, what, how == "careful")
		"morning":
			result = Nights.leave(state, option)
		"answer":
			result = {"text": Nights.answer(state, option.to_int()), "icon": "chat"}
		"tick":
			result = Nights.tick(state, option.to_int())
		"swipe":
			result = MaybeApp.swipe(state, option == "yes")
		"memory":
			result = Flings.pick(state, option)
		"goodbye":
			result = Flings.goodbye(state, option)
		_:
			push_error("LifeSession: unknown love verb " + verb)
	if takes_time and not result.is_empty():
		Slots.spend(state)
	_drop_stale_pending()
	return result


## Those I could pass a gift on to, the closest first: whoever I could buy one for.
func gift_takers(gift_id: int) -> Array[Relationship]:
	var from := int(GiftBox.find(state, gift_id).get("from", 0))
	var def := interactions.get_def(PASS_ON).duplicate()
	def.erase("requires_money")
	var out := state.living().filter(func(r: Relationship) -> bool:
		return r.person.id != from and Interactions.is_allowed(state, r, def))
	out.sort_custom(func(a: Relationship, b: Relationship) -> bool:
		return a.closeness > b.closeness)
	return out


func activities() -> Array[Dictionary]:
	return Activities.available(state)


func activity_options(activity_id: String) -> Array[Dictionary]:
	if not Slots.can_act(state):
		return []
	return Activities.options(state, activity_id)


func activity_prompt(activity_id: String) -> String:
	return _with_slots(Activities.prompt(state, activity_id))


func do_activity(option_id: String) -> String:
	if not option_id.begins_with("hobby:") or Hobbies.takes_slot(option_id):
		if not Slots.can_act(state):
			return Slots.out_of_time()
		Slots.spend(state)
	_begin(Ledger.of_activity(option_id))
	var text := Activities.do_option(state, people, option_id)
	if not text.is_empty():
		state.log_entry(text)
	_drop_stale_pending()
	return text


## At the casino: "blackjack" (deal), "hit", "stand", "red" or "slots", for a stake of
## Casino.STAKES. Returns what came of it (see Casino.play), {} while a hand goes on.
## In time-slot mode each hand or spin takes a slot, unless I have a gambling problem.
func casino(verb: String, size: int) -> Dictionary:
	_begin("casino")
	var result := _casino(verb, size)
	Ledger.settle(state, _part)
	return result


func _casino(verb: String, size: int) -> Dictionary:
	if verb == "hit":
		return Casino.hit(state)
	if verb == "stand":
		return Casino.stand(state)
	if not Casino.can_bet(state, size):
		return {}
	if not Casino.has_problem(state):
		Slots.spend(state)
	if verb == "blackjack":
		Casino.deal(state, size)
		return {}
	return Casino.play(state, verb, size)


## After a theme was switched off in the settings.
func drop_hidden_events() -> void:
	if Love.AFTER_DARK in state.hidden_topics:
		Flings.forget(state)
		state.love.past.clear()
		state.love.tonight = {}
		state.love.expecting = 0
	state.pending_events.assign(state.pending_events.filter(_pending_is_valid))
	Nights.tidy(state)


## Changes how I work, until I change it again. Takes no time and isn't logged.
func set_work_style(style: String) -> void:
	Work.set_style(state, style)


## {"title": String, "lines": Array[String]} for the Work tab.
func work_summary() -> Dictionary:
	return Work.summary(state, careers)


func work_actions() -> Array[Dictionary]:
	return Work.actions(state, careers)


func work_options(action_id: String) -> Array[Dictionary]:
	if not Slots.can_act(state):
		return []
	return Work.options(state, careers, action_id)


func work_prompt(action_id: String) -> String:
	return _with_slots(Work.prompt(state, careers, action_id))


func do_work_option(option_id: String) -> String:
	if not Slots.can_act(state):
		return Slots.out_of_time()
	Slots.spend(state)
	_begin("study")
	var text := Work.do_option(state, careers, option_id)
	if not text.is_empty():
		state.log_entry(text)
	School.sync_people(state, people)
	_drop_stale_pending()
	return text


## See Minigames.setup. option_id comes from work, activity or person options.
func minigame_setup(option_id: String) -> Dictionary:
	Slots.spend(state)
	_minigame_id = option_id
	_minigame = Minigames.setup(state, option_id, people)
	return _minigame


## setup() data of the minigame being played, or {}.
func current_minigame() -> Dictionary:
	return _minigame


## Applies a played minigame (see Minigames.finish) and logs its text.
func finish_minigame(option_id: String, result: Dictionary) -> String:
	if option_id != _minigame_id:
		push_error("LifeSession: minigame %s wasn't started" % option_id)
		return ""
	_begin(Ledger.of_minigame(option_id))
	var text := Minigames.finish(state, careers, option_id, _minigame, result)
	_minigame_id = ""
	_minigame = {}
	if not text.is_empty():
		state.log_entry(text)
	_drop_stale_pending()
	return text


## {"net_worth": int, "lines": Array[String]} for the Money tab.
func money_summary() -> Dictionary:
	return Money.summary(state, assets)


func money_actions() -> Array[Dictionary]:
	return Money.actions(state, assets)


func money_options(action_id: String) -> Array[Dictionary]:
	return Money.options(state, assets, action_id)


## Buys or sells shares ("buy" / "sell"). Returns what happened, "" if it can't be done.
func trade(side: String, id: String, count: int) -> String:
	_begin("shares")
	var text := Stocks.trade(state, assets, side, id, count)
	if not text.is_empty():
		state.log_entry(text)
	_drop_stale_pending()
	return text


## Does something with the collection (see Collecting.act). Returns what happened, "" if it
## can't be done.
func collect(verb: String, id: String) -> String:
	_begin("things")
	var text := Collecting.act(state, assets, verb, id)
	Ledger.settle(state, _part)
	if not text.is_empty():
		state.log_with({"art": "valuables/" + id}, text)
	return text


## Zoya's box: puts back what I'm holding ("dig"), or buys it ("take"). Returns what to tell.
func flea(verb: String) -> String:
	if verb == "dig":
		FleaMarket.dig(state)
		return ""
	var c := state.finances.collection
	var id := String(c.box[c.box_at]["id"]) if FleaMarket.is_open(state) else ""
	_begin("things")
	var text := FleaMarket.take(state, assets)
	Ledger.settle(state, _part)
	if not text.is_empty():
		state.log_with({"art": "valuables/" + id}, text)
	return text


## At the auction: "enter" (id: a lot), "bid" (amount), "stop" or "sell" (id: my piece, amount: the
## least I'd take). Returns the steps to show (see Auction), none if it can't be done.
func auction(verb: String, id := "", amount := 0) -> Array[Dictionary]:
	_begin("things")
	var live := state.finances.collection.live
	var steps: Array[Dictionary] = []
	match verb:
		"enter":
			steps = Auction.enter(state, assets, id)
		"bid", "stop":
			id = String(live.get("id", ""))
			steps = Auction.bid(state, assets, amount) if verb == "bid" else Auction.stop(state, assets)
		"sell":
			steps = Auction.sell(state, assets, id, amount)
	Ledger.settle(state, _part)
	if not steps.is_empty() and int(steps[-1]["call"]) == Auction.HAMMER:
		var text := Auction.log_text(state, assets, id, verb == "sell")
		if not text.is_empty():
			state.log_with({"art": "valuables/" + id}, text)
	return steps


## A buying screen (see Shop.view).
func shop_view(action_id: String) -> Dictionary:
	return Shop.view(state, assets, action_id)


## One thing I own, for its sheet (see Money.sheet). {} when it's gone.
func money_sheet(asset_id: String) -> Dictionary:
	return Money.sheet(state, assets, asset_id)


func money_prompt(action_id: String) -> String:
	return Money.prompt(state, assets, action_id)


func do_money_option(option_id: String) -> String:
	_begin(Ledger.of_money(option_id))
	var lived := [state.country, state.city]
	var text := Money.do_option(state, assets, option_id)
	if lived != [state.country, state.city] and Perks.has(state, "firm_handshake"):
		var friend := Activities.make_friend(state, people)
		text += " " + TextFormat.line("%s from next door helped with the boxes, and stayed for dinner. We're friends now.") \
				% friend.person.first_name
	if not text.is_empty():
		var parts := option_id.split(":")
		state.log_with({"thing": parts[1]} if parts[0] in ["buy", "car", "item"] else {}, text)
	Ledger.settle(state, _part)
	Stocks.sync(state, assets)  # I may have moved abroad
	Ledger.settle(state, "shares")
	_drop_stale_pending()
	return text


## A milestone about my shares gets a card, instead of this year's question about a company if
## there is one: that one waits a year. One that can't wait stays, and the milestone is only in
## the log. prize: "+2 Prestige Points".
func tell_milestone(earned: Dictionary, prize: String) -> void:
	var stocks := state.finances.stocks
	var news := CompanyEvents.milestone_card(state, earned, prize)
	if news.is_empty() or is_over():
		return
	var waiting := state.pending_events.filter(
			func(p: Dictionary) -> bool: return p.has("company"))
	if waiting.is_empty() and stocks.card_age == state.player.age:
		return
	if waiting.any(func(p: Dictionary) -> bool: return p["id"] in CompanyEvents.THIS_YEAR_ONLY):
		return
	for pending: Dictionary in waiting:
		stocks.ask_again(pending["company"])
		state.pending_events.erase(pending)
	stocks.card_age = state.player.age
	_tell(news)


func net_worth() -> int:
	return Estate.net_worth(state, assets)


func _advance() -> Array[String]:
	assert(not has_pending() and not in_court(), "resolve pending events before aging up")
	var auto_texts: Array[String] = []
	notices.clear()
	state.perk_news.clear()
	if state.slots.enabled:
		var year_over := Slots.end_season(state, auto_texts)
		for text in auto_texts:
			state.log_entry(text)
		if not state.player.alive or not year_over:
			return auto_texts
	state.moments.clear()
	state.fame.happened.clear()
	Ledger.close_year(state, net_worth())
	time.advance(state)
	# Systems may queue events whose target a later system removed (e.g. a classmate's news).
	state.pending_events.assign(state.pending_events.filter(_pending_is_valid))
	state.peak_net_worth = maxi(state.peak_net_worth, net_worth())
	if is_over():
		return auto_texts
	Perks.lose_record(state)
	auto_texts.append_array(_tell_perks())
	state.mark_year()
	Stocks.invest_yearly(state, assets)
	Ledger.settle(state, "shares")
	var big := BigMoments.offer(state)
	for notice: Dictionary in big["tell"]:
		notices.append({"text": notice["text"], "target": 0, "art": notice["art"],
				"before": snapshot(null), "after": snapshot(null), "card": notice["card"]})
		auto_texts.append(notice["text"])
	var ability := Abilities.on_year(state)
	if not ability.is_empty():
		notices.append(ability.merged({"target": 0, "before": snapshot(null), "after": snapshot(null)}))
		auto_texts.append(ability["text"])
	for bust in _asset_system.busts:
		auto_texts.append(_tell_bust(bust))
	if Employer.is_gone(state):  # without shares of it
		auto_texts.append(_tell_bust({"id": state.job.employer, "shares": 0, "lost": 0}))
	var returned := Copies.result(state, assets)
	Ledger.settle(state, "things")
	if not returned.is_empty():
		auto_texts.append(_tell(returned))
	if state.pastime_data != null:
		state.pastime_data.on_year(state, people, events)
		Ledger.settle(state, "outings")
	var found := Attic.offer(state, assets)
	if not found.is_empty():
		state.pending_events.append(found)
	var company := CompanyEvents.pick(state, assets)
	if company.has("card"):
		auto_texts.append(_tell(company))
	elif not company.is_empty():
		state.pending_events.append(company)
	var count := maxi(state.rng.weighted_index(events_per_year_weights), 0)
	var picks: Array[Dictionary] = []
	var pool := events.eligible(state)
	if state.rng.chance(milestone_event_chance):
		picks.append_array(events.roll_from(pool, state, 1, true))
		for picked in picks:
			pool.erase(picked["event"])
	picks.append_array(events.roll_from(pool, state, count))
	for picked in picks:
		var ev: Dictionary = picked["event"]
		var target: Relationship = picked["target"]
		if ev.has("meet"):
			target = Nights.stranger(state, Nights.somebody(state, people), ev["meet"]["from"])
		if EventEngine.has_choices(ev):
			state.pending_events.append({
				"id": ev["id"],
				"target": target.person.id if target else 0,
			})
		else:
			var before := snapshot(target)
			state.log_about = _about(target, String(ev.get("art", "")))
			auto_texts.append(events.apply_auto(state, ev, target))
			Ledger.settle(state, events.money_part(ev["id"]))
			state.log_about = {}
			notices.append({
				"text": auto_texts[-1],
				"target": target.person.id if target else 0,
				"art": ev.get("art", ""),
				"before": before,
				"after": snapshot(target),
			})
			if is_over():
				break
	auto_texts.append_array(_tell_perks())
	if not is_over():
		state.pending_events.assign((big["ask"] as Array[Dictionary]) + state.pending_events)
	return auto_texts


# My shares of a company became worthless, or it was where I worked: a notice for the Life page.
func _tell_bust(bust: Dictionary) -> String:
	Ledger.move(state, "bust", -int(bust["lost"]), assets.companies.name_of(bust["id"]))
	var story := TextFormat.line(String(assets.companies.get_def(bust["id"])["bust"]))
	if assets.companies.is_coin(bust["id"]):
		state.finances.stocks.card_age = state.player.age
		return _tell({"text": story, "happiness": Stocks.COIN_BUST_HAPPINESS, "card": {
			"company": bust["id"],
			"mood": "bust",
			"kicker": assets.companies.name_of(bust["id"]),
			"relation": TextFormat.line("Worth nothing now"),
			"chips": [{"kind": "negative", "text": "%s −%s" % [CompanyEvents.mine(bust["shares"],
					assets.companies.unit_of(bust["id"])), TextFormat.money(int(bust["lost"]))]}],
		}})
	var fired: bool = Employer.is_gone(state) and state.job.employer == bust["id"]
	var mine := TextFormat.line("I worked there.") if fired \
			else TextFormat.line("My only share is now a nice piece of paper.") \
			if int(bust["shares"]) == 1 \
			else TextFormat.line("My %s are now a nice piece of paper.") \
			% Stocks.shares_text(bust["shares"])
	state.finances.stocks.card_age = state.player.age
	var chips: Array[Dictionary] = []
	if fired:
		chips.append({"kind": "negative", "text": TextFormat.line("My job is gone")})
	if int(bust["shares"]) > 0:
		chips.append({"kind": "negative", "text": TextFormat.line("My shares −%s")
				% TextFormat.money(int(bust["lost"]))})
	if fired:
		chips.append({"kind": "positive", "text": TextFormat.line("Severance +%s")
				% TextFormat.money(Employer.close(state))})
		_drop_stale_pending()  # a race for a promotion there, say
	return _tell({"text": "%s %s" % [story, mine],
			"happiness": Employer.HAPPINESS if fired else Stocks.BUST_HAPPINESS, "card": {
		"company": bust["id"],
		"mood": "bust",
		"kicker": assets.companies.name_of(bust["id"]),
		"relation": TextFormat.line("Went bankrupt"),
		"chips": chips,
	}})


# The cards of what my skills did (see Perks.tell).
func _tell_perks() -> Array[String]:
	var texts: Array[String] = []
	for news in state.perk_news:
		texts.append(news["text"])
		notices.append(news.merged({"target": 0, "before": snapshot(null), "after": snapshot(null)}))
	state.perk_news.clear()
	return texts


## Whether I can let the card I'm looking at pass by, with Daydreamer: only this year's events, not a
## call from the office or something big.
func can_daydream() -> bool:
	return has_pending() and not in_court() and Perks.can_daydream(state) \
			and state.pending_events[0].keys().all(func(key: String) -> bool:
				return key in ["id", "target"]) \
			and not current_event().has("office") and not current_event().has("arrival")


## Returns what to say about it.
func daydream() -> String:
	assert(can_daydream(), "no card to let pass by")
	state.pending_events.pop_front()
	return Perks.daydream(state)


# The picture for what's logged about an event (see GameState.life_log).
static func _about(target: Relationship, art: String) -> Dictionary:
	var out := {}
	if target != null:
		out["person"] = target.person.id
	if not art.is_empty():
		out["art"] = art
	return out


# Something about a company that needs no answer (see CompanyEvents.pick). A milestone is in the
# log already.
func _tell(news: Dictionary) -> String:
	var before := snapshot(null)
	state.player.add_stat("happiness", int(news["happiness"]))
	var card: Dictionary = news["card"]
	if not card.has("milestone"):
		state.log_entry(card.get("logged", news["text"]))
	var notice := {"text": news["text"], "target": 0, "before": before, "after": snapshot(null),
			"card": card}
	if card.has("court"):
		notices.push_front(notice)  # it leads to the open case, which comes before the rest
	else:
		notices.append(notice)
	return news["text"]


# A new job's people arrive and an old one's leave. People met since the last call (a date, a
# friend, a new class) arrive with a job and a life, so their sheet isn't empty until the next
# Age Up.
func _seed_new_people() -> void:
	Crew.sync(state, people)
	for r in state.living():
		if not r.life_seeded:
			NpcLife.seed_life(state, r, people)


# After an action, drops pending events whose condition no longer holds
# (e.g. a work event queued in the same year as a choice that got me fired).
func _drop_stale_pending() -> void:
	_cover_child()
	_tell_perks()
	state.stamp_deaths()
	_seed_new_people()
	state.pending_events.assign(state.pending_events.filter(func(p: Dictionary) -> bool:
		if not _pending_is_valid(p):
			return false
		return p.has("company") or p.has("piece") or p.has("pastime") or p.has("moment") \
				or Conditions.evaluate(events.get_event(p["id"]).get("when", ""), state)))
	if not state.leisure.party.is_empty() and not state.pending_events.any(
			func(p: Dictionary) -> bool: return String(p.get("id", "")) in Party.moment_ids()):
		state.leisure.party = {}


# A child can't owe anybody: the family pays what's missing.
func _cover_child() -> void:
	Ledger.settle(state, _part)
	if state.player.age < Attributes.ADULT_AGE:
		state.player.money = maxi(state.player.money, 0)
		Ledger.settle(state, "covered")


# What I do next belongs to this part of the books. Whatever came before is booked first.
func _begin(part: String) -> void:
	Ledger.settle(state, "rest")
	_part = part


func _pending_is_valid(p: Dictionary) -> bool:
	if p.has("company"):
		return Stocks.can_trade(state) and CompanyEvents.is_valid(state, assets, p)
	if p.has("piece"):
		return Attic.is_valid(state, p["piece"])
	if p.has("pastime"):
		return Pastimes.is_valid(state, p["pastime"])
	if p.has("moment"):
		return state.moment_data != null
	var ev := events.get_event(p["id"])
	if ev.is_empty() or EventEngine.is_prison_event(ev) != state.legal.in_prison() \
			or not state.shows(ev):
		return false
	if ev.has("target"):
		var r := state.find_relation(int(p["target"]))
		return r != null and r.is_alive()
	return true


# Adds the season's slots (or that none are left) under a prompt in time-slot mode.
func _with_slots(prompt: String) -> String:
	if not state.slots.enabled:
		return prompt
	var note := Slots.status(state) if Slots.can_act(state) else Slots.out_of_time()
	return prompt + "\n" + note
