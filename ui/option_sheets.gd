class_name OptionSheets
extends RefCounted
## The sheet with the options of one activity, or of one thing to do at school, at work or with
## money, for EventModal.show_sheet: a small scene, the title and what I think of it, then a
## picture card for every option (see Activities for what an option says about its card).
## The buttons are the options in their order, then "Not now".

const CARD_HEIGHT := 58
const PICTURE := 32
const GAP := 8
const FADE := 0.4
const GOOD_ODDS := 60
const RISKY_ODDS := 25
## Activity or money action (or its part before ":") -> its scene in data/option_scenes.json.
## Small questions without one get their picture beside the title.
const SCENES := {
	"care": "care",
	"meet": "meet",
	"date": "date",
	"adopt": "adopt",
	"crime": "crime",
	"doctor": "doctor",
	"fitness": "fitness",
	"surgery": "surgery",
	"pets": "pets",
	"social": "social",
	"prison": "prison",
	"move_city": "move",
	"emigrate": "abroad",
	"vacation": "vacation",
	"hobbies": "hobbies",
	"goout": "goout",
	"explore": "city",
	"library": "library",
	"playground": "kids",
	"hide": "kids",
	"lemonade": "kids",
	"fort": "kids",
	"casino": "casino",
	"mind": "circle",
	"mind:alcohol": "bar",
	"clean": "circle",
	"party": "party",
	"volunteer": "helpers",
	"oddjobs": "yard",
	"quiet": "nook",
	"capsule": "garden",
	"fortune": "tent",
}
## Option id, or the start of it up to a ":" -> its picture. The longest match counts.
const PICTURES := {
	"care:rest": "moon",
	"care:eat": "pot",
	"care:wash": "duck",
	"meet": "chat",
	"date_male": "heart",
	"date_female": "heart",
	"minigame:date": "chat",
	"minigame:heist": "mask",
	"minigame:escape": "moon",
	"adopt": "bottle",
	"crime:shoplift": "bag",
	"crime:pickpocket": "wallet",
	"crime:burglary": "lock",
	"crime:car_theft": "car",
	"crime:drug_deal": "pills",
	"crime:assault": "glove",
	"crime:fraud": "scroll",
	"crime:heist": "safe",
	"health:checkup": "checkup",
	"health:treat": "pills",
	"health:treat:alcohol": "chairs",
	"health:treat:alcohol:rehab": "doc",
	"health:treat:gambling": "chairs",
	"health:treat:gambling:rehab": "doc",
	"health:treat:painkillers:rehab": "doc",
	"health:treat:drugs:rehab": "doc",
	"health:treat:drugs:meetings": "chairs",
	"health:treat:nicotine:cold_turkey": "ban",
	"clean:group": "chairs",
	"clean:call": "phone",
	"clean:help": "hands",
	"clean:ban": "ban",
	"go:cinema": "film",
	"go:karaoke": "mic",
	"go:concert": "band",
	"go:museum": "museum",
	"walk:downtown": "street_downtown",
	"walk:old_town": "street_old_town",
	"walk:suburbs": "street_suburbs",
	"walk:rough_end": "street_rough_end",
	"read:whodunit": "search",
	"read:science": "spark",
	"read:poetry": "pen",
	"read:survival": "medal",
	"read:star": "people",
	"read:jokes": "joke",
	"play:slide": "slide",
	"play:swing": "swing",
	"play:climb": "climb",
	"hide:curtain": "curtain",
	"hide:closet": "closet",
	"hide:bush": "bush",
	"lemon": "lemon",
	"fort:build": "hammer",
	"fort:meet": "people",
	"casino:blackjack": "cards",
	"casino:red": "wheel",
	"casino:slots": "slots",
	"party:dinner": "dinner",
	"party:home": "home",
	"party:hall": "disco",
	"party:cake": "cake",
	"party:costume": "masks",
	"party:sleepover": "moon",
	"help:soup": "soup",
	"help:shelter": "dog1",
	"help:park": "rake",
	"help:home": "book",
	"quiet:meditate": "candle",
	"quiet:diary": "diary",
	"quiet:phone": "quietphone",
	"capsule:dig": "spade",
	"capsule:bury": "spade",
	"fortune": "ball8",
	"health:gym": "gym",
	"health:run": "shoe",
	"health:diet": "apple",
	"health:surgery:touch_up": "looks",
	"health:surgery:makeover": "sparkle_mod",
	"pets:adopt": "home",
	"pets:buy:dog": "dog",
	"pets:buy:cat": "cat",
	"pets:buy:rabbit": "rabbit",
	"pets:buy:hamster": "hamster",
	"pets:buy:goldfish": "goldfish",
	"pets:buy:parrot": "parrot",
	"pets:buy:snake": "snake",
	"pets:buy:horse": "horse",
	"pets:buy:tortoise": "tortoise",
	"pets:buy:raccoon": "raccoon",
	"social:join:glimpse": "glimpse",
	"social:join:clipclop": "clipclop",
	"social:join:yapper": "yapper",
	"social:join:linkedout": "linkedout",
	"social:sponsors": "coin",
	"social:delete": "door",
	"prison:behave": "leaf",
	"prison:workout": "gym",
	"prison:study": "book",
	"prison:join_gang": "people",
	"prison:leave_gang": "door",
	"prison:parole": "will",
	"prison:escape": "spade",
	"prison:appeal": "scroll",
	"skip_class": "moon",
	"club:drama": "masks",
	"club:sports": "soccer",
	"club:band": "act",
	"club:debate": "chat",
	"club:chess": "dice2",
	"club:greek": "people",
	"club:lab": "book",
	"leave_club": "door",
	"cheat": "pen",
	"run_president": "sign",
	"drop_out": "door",
	"quit": "box",
	"retire": "retired",
	"city": "street_downtown",
	"vac:camping": "tent",
	"vac:beach_weekend": "parasol",
	"vac:theme_park": "ferris",
	"vac:city_tour": "globe",
	"vac:cruise": "ship",
	"vac:private_island": "palm",
	"borrow": "coin",
	"paydebt": "coin",
	"invest": "chart",
	"withdraw": "cash_out",
	"mod": "sparkle_mod",
	"stop_renting": "door",
}
## The last part of a post's id -> its picture.
const POSTS := {
	"wholesome": "heart",
	"edgy": "flame",
	"thirst": "looks",
	"rant": "storm",
}


## Lists longer than this have no groups and show FIRST_CARDS at once, more than fit on a screen.
const LONG_LIST := 40
const FIRST_CARDS := 16


## picture: the icon the page shows for this action. info: see RoomScene.show_room.
## A long list (every country) has only its first cards in "buttons"; "later" makes the others,
## which EventModal adds while the sheet is already open.
static func build(state: GameState, source: String, title: String, prompt: String,
		picture: String, options: Array[Dictionary], info: Dictionary) -> Dictionary:
	var scene := scene_of(source)
	var buttons: Array[Control] = []
	var group := ""
	var first := FIRST_CARDS if options.size() > LONG_LIST else options.size()
	for option: Dictionary in options.slice(0, first):
		var its_group := String(option.get("group", ""))
		if its_group != group:
			buttons.append(heading(its_group, String(option.get("group_note", ""))))
			group = its_group
		buttons.append(card(state, option, options.size() == 1))
	var sheet := {
		"header": header(title, prompt, scene, picture,
				_chip(state, source, options)),
		"body": [] as Array[Control],
		"buttons": buttons,
		"grid": true,
		"fade": true,
	}
	var later: Array[Callable] = []
	for option: Dictionary in options.slice(first):
		later.append(card.bind(state, option, false))
	sheet["later"] = later
	if not scene.is_empty():
		sheet["scene"] = scene
		sheet["info"] = info
	if options.is_empty():
		buttons.append(ok())
	else:
		sheet["footer"] = not_now()
	return sheet


static func scene_of(source: String) -> String:
	return SCENES.get(source, SCENES.get(source.get_slice(":", 0), ""))


## The picture of an option; a country has its flag instead ("").
static func picture_of(id: String) -> String:
	if id.begins_with("visa:"):
		return ""
	if id.begins_with("rent:"):
		return Icons.BUY.get(id.trim_prefix("rent:"), "home")
	if id.begins_with("hobby:"):
		return "trophy" if id.begins_with("hobby:compete:") \
				else Icons.HOBBIES.get(id.get_slice(":", 2), Icons.ART_FALLBACK)
	if id.begins_with("social:post:"):
		return POSTS.get(id.get_slice(":", 3), Icons.ART_FALLBACK)
	var key := id
	if id.begins_with("clean:"):  # "clean:<ailment>:<what>"
		key = "clean:" + id.get_slice(":", 2)
	while not PICTURES.has(key):
		var cut := key.rfind(":")
		if cut < 0:
			return Icons.ART_FALLBACK
		key = key.left(cut)
	return PICTURES[key]


## "68% · Good odds", in its colour.
static func odds_hint(odds: int) -> Dictionary:
	var mood := "good"
	var words := TextFormat.line("Good odds")
	if odds < RISKY_ODDS:
		mood = "bad"
		words = TextFormat.line("Bad idea")
	elif odds < GOOD_ODDS:
		mood = "risky"
		words = TextFormat.line("Risky")
	return {"text": "%d%% · %s" % [odds, words], "mood": mood}


## The title with a chip on the right (or null), over what I think of it.
static func header(title: String, prompt: String, scene: String, picture: String,
		chip: Control) -> Control:
	var words := UiKit.vbox(2)
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var top := UiKit.hbox(10)
	var name := UiKit.label(title, &"CardTitle", true)
	name.name = "SheetTitle"
	name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(name)
	if chip != null:
		chip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		top.add_child(chip)
	words.add_child(top)
	var thought := UiKit.label(prompt, &"Tagline", true)
	thought.name = "SheetPrompt"
	words.add_child(thought)
	if not scene.is_empty():
		return words
	var row := UiKit.hbox(12)
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(Icons.art_slot(picture, 40, 40))
	row.add_child(words)
	return row


# How much the police want me, or what I have to spend.
static func _chip(state: GameState, source: String, options: Array[Dictionary]) -> Control:
	if source == "crime":
		return pill("flame", TextFormat.line("Heat %d") % state.legal.heat, &"ChipNeutral",
				&"ChipNeutralText")
	if options.any(func(o: Dictionary) -> bool: return int(o.get("cost", 0)) > 0):
		return pill("coin", TextFormat.money(state.player.money), &"ChipGold", &"ChipGoldText")
	return null


static func pill(icon: String, text: String, look: StringName,
		text_look: StringName) -> PanelContainer:
	var box := PanelContainer.new()
	box.name = "SheetChip"
	box.theme_type_variation = look
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var row := UiKit.hbox(5)
	row.add_child(Icons.art_slot(icon, 16, 16))
	row.add_child(UiKit.label(text, text_look))
	box.add_child(row)
	return box


static func heading(text: String, note: String) -> HBoxContainer:
	var row := UiKit.hbox(8)
	var title := UiKit.section(text)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	row.add_child(title)
	if not note.is_empty():
		row.add_child(UiKit.label(note, &"Small"))
	return row


## An option's card. alone: the only option of its sheet. An option with "off" can't be chosen,
## and "room_for" has the other hints it can get, so its place stays the same. "chance" (0-100) or
## "price" (a text) stands on the right, or both, "picture" is an icon for an id without one, and
## "wide" takes the whole row.
static func card(state: GameState, option: Dictionary, alone: bool) -> Button:
	var id := String(option["id"])
	var cost := int(option.get("cost", -1))
	var short := bool(option.get("short", cost > 0 and cost > state.player.money))
	var play := bool(option.get("play", false))
	var fact := String(option.get("fact", ""))
	var hint := AssetSheets.hint_of(option)
	if option.has("odds"):
		hint = odds_hint(int(option["odds"]))
	elif play:
		hint = {"text": TextFormat.line("Mini-game: my choices set the odds"), "mood": "plain"}
	elif not fact.is_empty():
		hint = {"text": fact, "mood": "plain"}
	var price := "" if cost < 0 else TextFormat.line("Free") if cost == 0 else TextFormat.money(cost)
	# The price goes on the line under the name, or on the right when that line is taken.
	var price_right := not price.is_empty() and (alone or not hint.is_empty())
	if not price.is_empty() and not price_right:
		hint = {"text": price, "mood": "plain"}
	var lead := Icons.art_slot(option["picture"], PICTURE, PICTURE) if option.has("picture") \
			else _picture(id)
	var button := UiKit.choice(String(option.get("name", option["label"])), hint, lead,
			&"ChoiceButton", CARD_HEIGHT)
	# The label mostly has the price and the odds in it.
	button.accessibility_name = String(option["label"])
	if not fact.is_empty():
		button.accessibility_name += ", " + fact
	if cost > 0 and not String(option["label"]).contains(price):
		button.accessibility_name += ", " + price
	button.disabled = bool(option.get("off", false))
	button.set_meta(ChoiceGrid.ROOM_FOR, option.get("room_for", []))
	button.set_meta(ChoiceGrid.WHOLE_ROW, price_right or play or bool(option.get("wide", false)) or not fact.is_empty()
			or option.has("chance") or option.has("price"))
	var content := button.get_node("Margin/Content") as HBoxContainer
	(content.get_node("Chevron") as Control).visible = option.has("open")
	var amount: Label = null
	if price_right:
		amount = UiKit.label(price, &"Strong")
		amount.name = "CardPrice"
		amount.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		content.add_child(amount)
	elif option.has("chance") or option.has("price"):
		amount = UiKit.label(String(option.get("price", "")), &"Strong")
		if option.has("chance"):
			amount.text = "%d%%" % int(option["chance"])
			amount.theme_type_variation = StringName(
					"Chance" + String(odds_hint(int(option["chance"]))["mood"]).capitalize())
		amount.name = "CardEnd"
		amount.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		button.accessibility_name += ", " + amount.text
		if option.has("chance") and option.has("price"):
			button.accessibility_name += ", " + String(option["price"])
			var both := UiKit.vbox(0)
			both.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			var pay := UiKit.label(String(option["price"]), &"Strong")
			amount.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			pay.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			if button.disabled:
				pay.add_theme_color_override("font_color", Palette.muted)
			both.add_child(pay)
			both.add_child(amount)
			content.add_child(both)
		else:
			content.add_child(amount)
	elif play:
		content.add_child(Icons.art_slot("dice", 22, 22))
	if short:
		button.accessibility_name += ", " + TextFormat.line("I can't afford it")
	if short or button.disabled:
		lead.modulate.a = FADE
		var name := content.get_node("Words").get_child(0) as Label
		for text: Label in ([name, amount] if amount != null else [name]):
			text.add_theme_color_override("font_color", Palette.muted)
	return button


static func _picture(id: String) -> Control:
	if not id.begins_with("visa:"):
		return Icons.art_slot(picture_of(id), PICTURE, PICTURE)
	var slot := CenterContainer.new()
	slot.custom_minimum_size = Vector2.ONE * Palette.px(PICTURE)
	slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	slot.add_child(Flags.icon(id.trim_prefix("visa:"), 28, 21))
	return slot


static func not_now() -> Button:
	var button := Button.new()
	button.name = "NotNow"
	button.text = TextFormat.line("Not now")
	button.theme_type_variation = &"TextButton"
	button.custom_minimum_size.y = Palette.px(48)
	return button


## The same for a sheet that asks nothing.
static func close_link() -> Button:
	var button := not_now()
	button.name = "Close"
	button.text = TextFormat.line("Close")
	return button


static func ok() -> Button:
	var button := Button.new()
	button.text = TextFormat.line("OK")
	button.theme_type_variation = &"ChoiceButton"
	button.custom_minimum_size.y = Palette.px(48)
	return button
