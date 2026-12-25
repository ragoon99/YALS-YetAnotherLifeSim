class_name Icons
extends RefCounted
## Icons in assets/icons. Controls (chevron, back, check...) are white line icons tinted by the
## theme; things and actions are illustrated (assets/icons/art) and keep their own colours.

const DIR := "res://assets/icons/%s.svg"
const ART_DIR := "res://assets/icons/art/%s.svg"
const FALLBACK := "sparkle"
const ART_FALLBACK := "star"
## Companies.FUND, spelled out: the menu needs icons before companies have loaded.
const FUND := "index_fund"

## Activity id (or its prefix before ":") -> [illustrated icon, group].
const ACTIVITIES := {
	"care": ["mugs", "body"],
	"doctor": ["doc", "body"],
	"fitness": ["gym", "body"],
	"surgery": ["looks", "body"],
	"meet": ["people", "love"],
	"date": ["heart", "love"],
	"adopt": ["bottle", "love"],
	"crime": ["mask", "crime"],
	"prison": ["lock", "crime"],
	"pets": ["paw", "fun"],
	"hobbies": ["palette", "fun"],
	"social": ["phone", "fame"],
}
## Money action id -> illustrated icon.
const MONEY := {
	"rent_home": "home",
	"buy_home": "home",
	"sell_home": "sell",
	"renovate": "roller",
	"stop_renting": "door",
	"move_city": "box",
	"emigrate": "globe",
	"buy_car": "car",
	"sell_car": "car",
	"invest": "chart",
	"withdraw": "coin",
	"pay_debt": "coin",
	"buy_item": "bag",
	"sell_item": "gem",
	"vacation": "plane",
	"write_will": "will",
	"borrow": "coin",
	# Asset sheet actions (the option's verb, or the action an option opens).
	"sell": "tag",
	"refinance": "percent",
	"insure": "shield",
	"uninsure": "shield",
	"rentout": "key",
	"movein": "move_in",
	"raise": "rent_up",
	"service": "wrench",
	"plan": "wrench",
	"noplan": "wrench",
	"mod": "sparkle_mod",
	"cash_out": "cash_out",
}
## Work and school action id -> illustrated icon.
const WORK := {
	"study": "lib",
	"skip_class": "moon",
	"clubs": "clubs",
	"cheat": "pen",
	"run_president": "sign",
	"drop_out": "door",
	"university": "school",
	"grad_school": "scroll",
	"find_job": "search",
	"quit": "box",
	"retire": "retired",
}
## Major or grad program id -> illustrated icon.
const COURSES := {
	"computer_science": "code",
	"math": "percent",
	"physics": "spark",
	"biology": "tree",
	"nursing": "heart",
	"business": "chart",
	"political_science": "flag",
	"education": "school",
	"communications": "chat",
	"english": "book",
	"history": "scroll",
	"fine_arts": "brush",
	"law": "scroll",
	"medical": "doc",
	"mba": "chart",
}
## Career id -> illustrated icon.
const CAREERS := {
	"fry_cook": "pot",
	"dog_walker": "paw",
	"cinema_usher": "camera",
	"warehouse_worker": "box",
	"construction_worker": "hammer",
	"retail_associate": "bag",
	"delivery_driver": "car_compact",
	"chef": "pot",
	"police_officer": "shield",
	"electrician": "wrench",
	"software_engineer": "code",
	"nurse": "heart",
	"teacher": "book",
	"accountant": "percent",
	"graphic_designer": "brush",
	"journalist": "news",
	"lawyer": "scroll",
	"doctor": "doc",
	"management_consultant": "chart",
	"pro_athlete": "soccer",
	"actor": "masks",
	"musician": "piano",
	"politician": "flag",
}
## Person action id -> illustrated icon.
const PERSON := {
	"befriend": "people",
	"ask_out": "heart",
	"study_together": "book",
	"copy_homework": "pen",
	"suck_up": "flower",
	"extra_help": "lib",
	"argue_grade": "storm",
	"make_peace": "flower",
	"stand_up": "medal",
	"spend_time": "mugs",
	"chat": "chat",
	"compliment": "flower",
	"gifts": "gift",
	"gift_cheap": "gift",
	"gift": "gift2",
	"gift_lavish": "gift3",
	"romantic_dinner": "heart",
	"ask_money": "coin",
	"prank": "joke",
	"propose": "gem",
	"try_for_baby": "bottle",
	"argue": "storm",
	"insult": "broken",
	"break_up": "broken",
	"divorce": "broken",
	"ask_raise": "coin",
	"ask_promotion": "trophy",
	"ask_improve": "search",
	"do_favour": "gift2",
	"argue_boss": "storm",
	"work_lunch": "mugs",
	"help_work": "book",
	"ask_out_work": "heart",
	"take_credit": "pen",
	"argue_coworker": "storm",
}
## Moves of a promotion race and answers to a job offer, in their order -> illustrated icon.
const RACE: Array[String] = ["hammer", "mask", "clubs"]
const OFFER: Array[String] = ["work", "coin", "mugs"]
## Person actions shown in the danger colour.
const PERSON_DANGER: Array[String] = ["argue", "insult", "break_up", "divorce",
		"take_credit", "argue_boss", "argue_coworker"]
## Asset mark from Money.summary() -> illustrated icon. What I own is a sticker, with a white edge.
const ASSETS := {"H": "own_home", "P": "own_townhouse", "C": "own_car", "I": "chart", "O": "gem"}
## Thing to buy (home, car, investment, item or neighbourhood id) -> illustrated icon.
const BUY := {
	"studio_apartment": "home_studio",
	"tiny_house": "home_tiny",
	"beige_condo": "home_condo",
	"townhouse": "townhouse",
	"suburban_house": "home_house",
	"warehouse_loft": "home_loft",
	"mansion": "home_mansion",
	"sky_penthouse": "home_penthouse",
	"rusty_hatchback": "car_hatch",
	"sensible_compact": "car_compact",
	"preloved_sedan": "car_sedan",
	"family_suv": "car_suv",
	"used_executive_sedan": "car_sedan",
	"smug_electric": "car_electric",
	"midlife_roadster": "car_roadster",
	"hypercar": "car_hyper",
	"index_fund": "chart",
	"stocks": "inv_stocks",
	"crypto": "inv_crypto",
	"designer_handbag": "item_handbag",
	"gaming_rig": "item_rig",
	"hot_tub": "item_hottub",
	"grand_piano": "piano",
	"yacht": "item_yacht",
	"downtown": "street_downtown",
	"old_town": "street_old_town",
	"suburbs": "street_suburbs",
	"rough_end": "street_rough_end",
}
## Hobby id -> illustrated icon.
const HOBBIES := {
	"guitar": "act",
	"piano": "piano",
	"painting": "brush",
	"writing": "pen",
	"coding": "code",
	"chess": "dice2",
	"soccer": "soccer",
	"running": "shoe",
	"photography": "camera",
	"cooking": "pot",
	"acting": "masks",
}
## Activity groups in the order they are listed.
const GROUP_NAMES := {
	"body": "Mind & body",
	"love": "Love",
	"crime": "Crime",
	"fun": "Leisure",
	"fame": "Fame",
}


static func named(icon: String) -> Texture2D:
	var path := DIR % icon
	if not ResourceLoader.exists(path):
		path = DIR % FALLBACK
	return load(path) as Texture2D


## Icon and group for an activity id such as "doctor" or "prison:work_out".
static func activity(activity_id: String) -> Array:
	var key := activity_id.get_slice(":", 0)
	if ACTIVITIES.has(key):
		return ACTIVITIES[key]
	return [ART_FALLBACK, "fun"]


## The icon of a career, a briefcase for one without its own.
static func course(id: String) -> String:
	return COURSES.get(id, "school")


static func career(id: String) -> String:
	return CAREERS.get(id, "work")


## Icon for the first section tab, by its translated name from Work.tab_label().
static func work_tab(tab_name: String) -> String:
	if tab_name in [TextFormat.line("School"), TextFormat.line("Studies")]:
		return "school"
	return "retired" if tab_name == TextFormat.line("Retired") else "work"


static func art(icon: String) -> Texture2D:
	var path := ART_DIR % icon
	if not ResourceLoader.exists(path):
		path = ART_DIR % ART_FALLBACK
	return load(path) as Texture2D


## A company's mascot with this mood's face ("good", "flat", "bad" or "bust"); a chart for the
## fund.
static func company(id: String, mood: String, design_size: int) -> TextureRect:
	return art_rect("chart" if id == FUND else "companies/%s_%s" % [id, mood],
			design_size)


## A piece to collect, or one of the collection's own icons ("shelf", "glass", "gap"…).
static func valuable(id: String, design_size: int) -> TextureRect:
	return art_rect("valuables/" + id, design_size)


## An illustrated icon, design_size px square. It sits on the paper: no tile behind it.
static func art_rect(icon: String, design_size: int) -> TextureRect:
	return _rect(art(icon), design_size)


## An illustrated icon centred in a wider square, so rows with different icons line up.
static func art_slot(icon: String, design_size: int, design_slot: int) -> CenterContainer:
	var slot := CenterContainer.new()
	slot.custom_minimum_size = Vector2.ONE * Palette.px(design_slot)
	slot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	slot.add_child(art_rect(icon, design_size))
	return slot


static func hobby_slot(hobby_id: String, design_size: int, design_slot: int) -> CenterContainer:
	return art_slot(String(HOBBIES.get(hobby_id, ART_FALLBACK)), design_size, design_slot)


## A line icon in one colour, for controls.
static func line_rect(icon: String, design_size: int, color: Color) -> TextureRect:
	var image := _rect(named(icon), design_size)
	image.self_modulate = color
	return image


static func _rect(texture: Texture2D, design_size: int) -> TextureRect:
	var image := TextureRect.new()
	image.texture = texture
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	image.custom_minimum_size = Vector2.ONE * Palette.px(design_size)
	image.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	image.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return image
