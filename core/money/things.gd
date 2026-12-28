class_name Things
extends RefCounted
## "My things" on the Assets tab: what I own (the collection and the big things from the fancy
## shop) and where to buy and sell it, with what's new this year.

const FANCY_ICON := "item_yacht"


## {"value" (text, "" when I own nothing), "change" (money, this year), "own" and "news" (small
## lines), "can_go": to the shops, not from prison, "pets": see Pets.costs (none while my parents pay)}. {} when there's nothing to show.
static func section_view(state: GameState, assets: Assets) -> Dictionary:
	var collection := Collecting.section_view(state, assets)
	var stuff := stuff_worth(state, assets)
	var pets := {"pets": []}
	if state.pet_data != null and state.player.age >= Pets.MIN_AGE:
		pets = state.pet_data.costs(state)
	if collection.is_empty() and state.finances.items.is_empty() and (pets["pets"] as Array).is_empty() \
			and state.leisure.collars.is_empty() and state.leisure.keepsakes.is_empty():
		return {}
	var out := {"value": "", "change": 0, "own": owned_text(state), "news": _news(state, assets),
			"can_go": can_go(state), "pets": pets}
	if not collection.is_empty() and int(collection["count"]) > 0:
		out["value"] = Collecting.span_text(int(collection["low"]) + stuff,
				int(collection["high"]) + stuff)
		out["change"] = collection["gain"]
	elif stuff > 0:
		out["value"] = TextFormat.money(stuff)
	return out


static func can_go(state: GameState) -> bool:
	return Collecting.can_collect(state)


## "7 pieces, 2 big things".
static func owned_text(state: GameState) -> String:
	var pieces := state.finances.collection.pieces.size()
	var big := state.finances.items.size()
	var bits: Array[String] = []
	if pieces > 0:
		bits.append(TextFormat.line("1 piece") if pieces == 1
				else TextFormat.line("%d pieces") % pieces)
	if big > 0:
		bits.append(TextFormat.line("1 big thing") if big == 1
				else TextFormat.line("%d big things") % big)
	var kept := state.leisure.collars.size() + state.leisure.keepsakes.size()
	if kept > 0:
		bits.append(TextFormat.line("1 keepsake") if kept == 1
				else TextFormat.line("%d keepsakes") % kept)
	return ", ".join(bits) if not bits.is_empty() else TextFormat.line("Nothing worth stealing")


static func stuff_worth(state: GameState, assets: Assets) -> int:
	var sum := 0
	for id in state.finances.items:
		sum += Estate.item_resale(assets, id)
	return sum


## The big things: {"id", "name", "sub", "value"}, each once.
static func stuff(state: GameState, assets: Assets) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var seen := {}
	for id in state.finances.items:
		if seen.has(id):
			continue
		seen[id] = true
		out.append({
			"id": id,
			"name": assets.name_of("items", id),
			"sub": TextFormat.line("Bought for %s") % TextFormat.money(
					int(assets.item(id).get("price", 0))),
			"value": TextFormat.money(Estate.item_resale(assets, id)),
		})
	return out


## What I kept of my pets, the family's too, the newest first: {"icon", "name", "sub"}.
static func keepsakes(state: GameState) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if state.pet_data == null:
		return out
	for gone in state.leisure.collars:
		out.push_front({"icon": PetMoments.keepsake_art(gone, state.pet_data),
				"name": PetMoments.keepsake_name(gone, state.pet_data),
				"sub": "%s · %s" % [TextFormat.upper_first(state.pet_data.kind_name(gone["kind"])),
						PetMoments.years_text(gone)]})
	return out


## Where I can go: {"pick", "icon", "name", "sub", "news", "is_new"}.
static func shops(state: GameState, assets: Assets) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if not can_go(state):
		return out
	var c := state.finances.collection
	var stock := Collecting.offers(state, assets).size()
	out.append({"pick": "dealer", "icon": "valuables/odile",
			"name": TextFormat.line("Odile, the dealer"),
			"sub": TextFormat.line("Buys and sells all year"),
			"news": TextFormat.line("Nothing left this year") if stock == 0
			else TextFormat.line("1 new thing") if stock == 1
			else TextFormat.line("%d new things") % stock, "is_new": stock > 0})
	if Auction.can_bid(state):
		out.append({"pick": "auction", "icon": "auction/klonk",
				"name": TextFormat.line("The auction"),
				"sub": TextFormat.line("Mr Klonk and the regulars, once a year"),
				"news": Auction.note(state, assets), "is_new": Auction.open_lots(c) > 0})
	var left := c.box.size() - c.box_at
	out.append({"pick": "flea", "icon": "valuables/zoya",
			"name": TextFormat.line("The flea market"),
			"sub": TextFormat.line("One box, once a year. Half of it is copies"),
			"news": TextFormat.line("Nothing new to me this year") if FleaMarket.has_nothing_new(state)
			else TextFormat.line("The box is gone until next year") if left <= 0
			else TextFormat.line("Not opened yet") if c.box_at == 0
			else TextFormat.line("One thing left in the box") if left == 1
			else TextFormat.line("%d things left in the box") % left, "is_new": left > 0})
	if state.player.age >= Collecting.ADULT_AGE:
		out.append({"pick": "fancy", "icon": FANCY_ICON,
				"name": TextFormat.line("The fancy shop"),
				"sub": TextFormat.line("Hot tubs, a piano, a yacht"), "news": "", "is_new": false})
	return out


# "4 auction lots · 3 new at Odile's · 1 box".
static func _news(state: GameState, assets: Assets) -> String:
	if not can_go(state):
		return TextFormat.line("I can't go anywhere right now") if state.legal.in_prison() \
				else TextFormat.line("When I'm bigger")
	var bits: Array[String] = []
	var c := state.finances.collection
	var lots := Auction.open_lots(c) if Auction.can_bid(state) else 0
	if lots > 0:
		bits.append(TextFormat.line("1 auction lot") if lots == 1
				else TextFormat.line("%d auction lots") % lots)
	var stock := Collecting.offers(state, assets).size()
	if stock > 0:
		bits.append(TextFormat.line("%d new at Odile's") % stock)
	if FleaMarket.is_open(state):
		bits.append(TextFormat.line("1 box"))
	return " · ".join(bits) if not bits.is_empty() else TextFormat.line("Nothing new until next year")
