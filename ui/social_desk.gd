class_name SocialDesk
extends RefCounted
## Runs the social media sheets (see SocialSheets): keeps the way back, passes what I do to
## GameManager and shows what came of it. main.gd gives it the life screen, and choose() the index
## of the button that was tapped.

const ID := "social"
## Steps: my accounts, what to post on an app, the post afterwards, brand deals and leaving.
const HOME := "home"
const IDEAS := "ideas"
const POST := "post"
const ACCOUNTS := "accounts"
## Not a step: the dating app, which is LoveDesk's.
const DATING := "dating"

## The life changed: the pages need a refresh.
signal changed
## An option was picked, for the repeat pill.
signal picked(activity_id: String, option_id: String)
## The sheet is done with.
signal closed
signal dating_requested

var _life: LifeScreen
# Gives chips for what changed since a LifeSession.snapshot().
var _changes: Callable
var _step := HOME
var _platform := ""
var _banner: Dictionary = {}
var _options: Array[Dictionary] = []


func _init(life: LifeScreen, changes: Callable) -> void:
	_life = life
	_changes = changes


func open() -> void:
	_go_to(HOME)


## The button at index was tapped.
func choose(index: int) -> void:
	if index >= _options.size():  # "Not now" or "Done"
		if _step == HOME:
			_close()
		else:
			_go_to(HOME)
		return
	var option := _options[index]
	if option.get("open", "") == DATING:
		dating_requested.emit()
	elif option.has("open"):
		_platform = option.get("platform", "")
		_go_to(option["open"])
	else:
		_do(option["id"])


## Back or a tap outside: false when that closes the sheet, true when it went back a step.
func go_back() -> bool:
	if _step == HOME:
		_close()
		return false
	_go_to(HOME)
	return true


func _close() -> void:
	_life.hide_modal()
	closed.emit()


func _go_to(step: String) -> void:
	_step = step
	_banner = {}
	_show()


func _do(option_id: String) -> void:
	var state := GameManager.session.state
	var fame := state.fame
	var before := GameManager.session.snapshot()
	var followers := fame.followers
	var level := fame.level()
	var friend := Social.friend(state) if option_id == "social:do:friend" else null
	fame.last_post = {}
	if option_id.begins_with("social:post:"):
		picked.emit(ID, "social:post:%s:%s" % [_platform, Social.ANY])
	elif option_id.begins_with("social:do:"):
		picked.emit(ID, option_id)
	var closeness := _closeness()
	var text := GameManager.do_activity(option_id)
	var chips: Array[Dictionary] = []
	_add_chip(chips, TextFormat.line("Followers"), fame.followers - followers)
	chips.append_array(_changes.call(before) as Array)
	_add_chip(chips, TextFormat.line("Fame"), fame.level() - level)
	var about := friend if friend != null \
			else state.find_relation(int(fame.last_post.get("person", 0)))
	if about != null:
		_add_chip(chips, TextFormat.upper_first(about.call_name()),
				about.closeness - int(closeness.get(about.person.id, about.closeness)))
	changed.emit()
	if GameManager.session.is_over() or GameManager.session.in_court():
		_close()
		return
	_step = HOME if fame.last_post.is_empty() else POST
	_banner = {"text": text, "chips": chips}
	_show()


static func _closeness() -> Dictionary:
	var out := {}
	for r in GameManager.session.state.living():
		out[r.person.id] = r.closeness
	return out


static func _add_chip(chips: Array[Dictionary], what: String, change: int) -> void:
	if change != 0:
		chips.append({"kind": "positive" if change > 0 else "negative", "text": "%s %s%s" % [what,
				"+" if change > 0 else "−", TextFormat.count(absi(change))]})


func _show() -> void:
	var state := GameManager.session.state
	var social := state.social_data
	_options = []
	var sheet := {}
	match _step:
		HOME:
			for id in state.fame.platforms:
				_options.append({"open": IDEAS, "platform": id, "off": social.has_posted(state, id)})
			for platform in social.joinable(state):
				_options.append({"id": "social:join:" + String(platform["id"]),
						"platform": platform["id"]})
			if MaybeApp.is_on(state):
				_options.append({"open": DATING})
			var extras := social.extra_options(state)
			_options.append_array(extras)
			var has_accounts := not Social.account_options(state).is_empty()
			if has_accounts:
				_options.append({"open": ACCOUNTS})
			sheet = SocialSheets.home(state, _options, extras, _banner)
		IDEAS:
			var lists := social.ideas_for(state, _platform)
			_options.assign((lists["mine"] as Array) + (lists["any"] as Array))
			sheet = SocialSheets.ideas(social.get_platform(_platform), lists, go_back)
		POST:
			sheet = SocialSheets.post(state, _banner["chips"])
		ACCOUNTS:
			_options = Social.account_options(state)
			sheet = SocialSheets.accounts(state, _options, go_back)
	_life.show_sheet(sheet)
