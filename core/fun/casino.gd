class_name Casino
extends RefCounted
## The casino, with the money of the game only: from 18, and only where the law allows it. Three
## bets a year; the house keeps a bit of each one, so it never pays in the long run. Every bet can
## feed a habit (see Ailments.contract). With a gambling problem there is no limit, only the
## highest bet, and walking away takes willpower.
## A bet is paid when it's made, and a hand of blackjack is saved (Leisure.hand), so leaving the
## game undoes nothing.

const ID := "casino"
const MIN_AGE := 18
const BETS := 3
const BET := "bet"
## In the default economy.
const STAKES: Array[int] = [30, 300, 1200]
const HIGHEST := 2
const RED_CHANCE := 0.47
const SLOT_CHANCE := 0.09
## What comes back for a win, stake included.
const PAYS := {"blackjack": 2, "red": 2, "slots": 10}
const HABIT_CHANCE := 0.1
const SOBER_CHANCE := 0.25
const WIN_HAPPINESS := 4
const LOSS_HAPPINESS := -2
const PROBLEM_LOSS_HAPPINESS := -3
const WALK_AWAY_DC := 55
## Every time I fail to leave, the next try is easier.
const WALK_AWAY_STEP := 0.15
const TARGET := 21
const DEALER_STANDS := 17
const RANKS := 13
const SUITS := 4


static func activities(state: GameState) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if not is_open(state):
		return out
	var row := {"id": ID, "label": TextFormat.line("Casino")}
	if Addiction.is_banned(state):
		row["off"] = true
		row["note"] = TextFormat.line("closed to me until %d") % state.health.casino_ban
	out.append(row)
	return out


static func is_open(state: GameState) -> bool:
	return state.player.age >= MIN_AGE and not state.legal.in_prison() \
			and bool(Countries.law(state, "gambling")) and state.shows({"topic": "gambling"})


static func has_problem(state: GameState) -> bool:
	return state.health.has(Addiction.GAMBLING)


static func bets_made(state: GameState) -> int:
	return state.leisure.used_this_year.count(BET)


## -1 = no limit.
static func bets_left(state: GameState) -> int:
	return -1 if has_problem(state) else maxi(BETS - bets_made(state), 0)


static func stake(state: GameState, size: int) -> int:
	return maxi(Countries.scale_money(state, STAKES[HIGHEST if has_problem(state) else size]), 1)


static func can_bet(state: GameState, size: int) -> bool:
	# With a problem I find the time, slots or not.
	return is_open(state) and not Addiction.is_banned(state) and bets_left(state) != 0 \
			and (has_problem(state) or Slots.can_act(state)) \
			and state.leisure.hand.is_empty() and state.player.money >= stake(state, size)


## Plays "red" or "slots": {"text", "won", "net", "habit" (a warning, or "")}. {} if I can't.
static func play(state: GameState, game: String, size: int) -> Dictionary:
	if not can_bet(state, size):
		return {}
	var bet := _pay(state, size)
	var won := state.rng.chance(RED_CHANCE if game == "red" else SLOT_CHANCE)
	return _finish(state, game, bet, bet * int(PAYS[game]) if won else 0)


# Blackjack ------------------------------------------------------------------------------------

## Pays the bet and deals. False if I can't bet.
static func deal(state: GameState, size: int) -> bool:
	if not can_bet(state, size):
		return false
	var bet := _pay(state, size)
	state.leisure.hand = {"bet": bet, "me": [_card(state), _card(state)],
			"dealer": [_card(state), _card(state)]}
	return true


## Another card for me. Returns the end of the hand (see play, plus "me" and "dealer"), or {} while
## it goes on.
static func hit(state: GameState) -> Dictionary:
	var hand := state.leisure.hand
	if hand.is_empty():
		return {}
	(hand["me"] as Array).append(_card(state))
	return _end_hand(state) if total(hand["me"]) > TARGET else {}


## The dealer plays, and the hand ends.
static func stand(state: GameState) -> Dictionary:
	return {} if state.leisure.hand.is_empty() else _end_hand(state)


## The best count of these cards: an ace is 11 while that doesn't go over.
static func total(cards: Array) -> int:
	var sum := 0
	var aces := 0
	for card: Variant in cards:
		var rank := int(card) % RANKS
		sum += 11 if rank == 0 else mini(rank + 1, 10)
		aces += int(rank == 0)
	while sum > TARGET and aces > 0:
		sum -= 10
		aces -= 1
	return sum


## Chance in percent that one more card goes over.
static func bust_chance(cards: Array) -> int:
	var over := 0
	for rank in RANKS:
		over += int(total(cards + [rank]) > TARGET)
	return roundi(100.0 * over / RANKS)


static func _card(state: GameState) -> int:
	return state.rng.randi_range(0, RANKS * SUITS - 1)


static func _end_hand(state: GameState) -> Dictionary:
	var hand := state.leisure.hand
	state.leisure.hand = {}
	var me: Array = hand["me"]
	var dealer: Array = hand["dealer"]
	var mine := total(me)
	if mine <= TARGET:
		while total(dealer) < DEALER_STANDS:
			dealer.append(_card(state))
	var theirs := total(dealer)
	var bet := int(hand["bet"])
	var back := 0
	if mine <= TARGET:
		if theirs > TARGET or mine > theirs:
			back = bet * int(PAYS["blackjack"])
		elif mine == theirs:
			back = bet
	var result := _finish(state, "blackjack", bet, back, mine, theirs)
	result.merge({"me": me, "dealer": dealer})
	return result


# Money and habits -----------------------------------------------------------------------------

static func _pay(state: GameState, size: int) -> int:
	var bet := stake(state, size)
	state.player.money -= bet
	state.leisure.used_this_year.append(BET)
	return bet


static func _finish(state: GameState, game: String, bet: int, back: int, mine := 0,
		theirs := 0) -> Dictionary:
	var p := state.player
	var won := back > bet
	p.money += back
	var problem := has_problem(state)
	# Only the first bets of a year make me happy or get into my log.
	var early := bets_made(state) <= BETS
	if won and early:
		p.add_stat("happiness", WIN_HAPPINESS)
	elif back == 0 and (early or problem):
		p.add_stat("happiness", PROBLEM_LOSS_HAPPINESS if problem else LOSS_HAPPINESS)
	var text := _text(state, game, bet, back, mine, theirs, problem)
	if early:
		state.log_entry(text)
	var before := state.health.stage_of(Addiction.GAMBLING)
	var chance := SOBER_CHANCE if state.health.sober.has(Addiction.GAMBLING) else HABIT_CHANCE
	var habit := ""
	if state.ailments != null:
		state.ailments.contract(state, Addiction.GAMBLING, chance)
		var now := state.health.stage_of(Addiction.GAMBLING)
		if now > before:
			habit = TextFormat.line(String(state.ailments.get_def(Addiction.GAMBLING)[
					"habit" if now == Health.HABIT else "onset"]))
	return {"text": text, "won": won, "net": back - bet, "habit": habit}


static func _text(state: GameState, game: String, bet: int, back: int, mine: int, theirs: int,
		problem: bool) -> String:
	var amount := TextFormat.money(absi(back - bet))
	if back == 0 and problem:
		return TextFormat.line("I lost %s. I'm due for a win. I've been due for a while.") % amount
	match game:
		"red":
			return TextFormat.line("Red. I won %s and thanked the ball by name.") % amount if back > 0 \
					else TextFormat.line("Black. I lost %s, and the ball didn't even look sorry.") % amount
		"slots":
			return TextFormat.line("Three in a row! The machine screamed and gave me %s. I screamed too.") % amount \
					if back > 0 else TextFormat.line("Two cherries and a lemon. That's %s for a fruit salad.") % amount
	if back == bet:
		return TextFormat.line("We both had %d. I got my bet back, which felt like a gift.") % mine
	if back > 0:
		return TextFormat.line("The dealer went over and I won %s by sitting still.") % amount \
				if theirs > TARGET \
				else TextFormat.line("My %d beat %d, so I won %s. I nodded like I'd planned it.") \
				% [mine, theirs, amount]
	return TextFormat.line("I went over with %d and lost %s. One more card seemed like a friendly idea.") \
			% [mine, amount] if mine > TARGET \
			else TextFormat.line("The dealer's %d beat my %d. I lost %s and said 'good game' to a wall.") \
			% [theirs, mine, amount]


## Chance in percent that I manage to leave, with a problem. tries: how often I failed just now.
static func walk_away_chance(state: GameState, tries: int) -> int:
	if not has_problem(state) or not can_bet(state, HIGHEST):
		return 100
	return roundi(clampf(Attributes.check_chance(state.player.get_attr("willpower"), WALK_AWAY_DC)
			+ tries * WALK_AWAY_STEP, 0.05, 1.0) * 100)


static func walk_away(state: GameState, tries: int) -> bool:
	return state.rng.chance(walk_away_chance(state, tries) / 100.0)
