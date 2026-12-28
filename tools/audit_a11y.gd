extends SceneTree
## Accessibility audit: walks the main screens at every text size and reports
## tap targets smaller than MIN_TARGET design px, screens wider than the viewport (with the
## control that makes them wide) and places beside or in a list where a finger can't scroll it.
## Needs a renderer for real text layout:
## xvfb-run -a godot --path . --rendering-driver opengl3 --resolution 720x1280 -s tools/audit_a11y.gd
## Add `-- --shots <dir>` to save a PNG of every screen that has a problem.
## Add `-- --size <0-2>` for one text size only, to run the three side by side (each with its own
## XDG_DATA_HOME).
## Exits 1 when it finds problems. Uses throwaway save, profile and settings files.

const LONG_LINE := "I got a job as a Popcorn Supervisor at Half a Pair. My mother has told everyone."
const MAIN_PATH := "res://ui/main.tscn"
const TMP_DIR := "user://a11y_tmp"
const SEED := 7
## Android's minimum is 48 dp; one design px is about one dp on a 412-wide phone.
const MIN_TARGET := 48
## How close to the side of the screen a finger may start to scroll.
const EDGE := 4.0
const AUDIT_AGE := 30
const MAX_STEPS := 4000

var _main: Control
var _problems: Dictionary = {}  # "size label: problem" -> true, so repeats count once
var _shots_dir := ""


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var shots_at := args.find("--shots")
	if shots_at >= 0 and shots_at + 1 < args.size():
		_shots_dir = args[shots_at + 1]
		DirAccess.make_dir_recursive_absolute(_shots_dir)
	var size_at := args.find("--size")
	var only := int(args[size_at + 1]) if size_at >= 0 and size_at + 1 < args.size() else -1
	await process_frame
	DirAccess.make_dir_recursive_absolute(TMP_DIR)
	GameManager.save_path = TMP_DIR + "/current.json"
	ProfileManager.profile_path = TMP_DIR + "/profile.json"
	Settings.path = TMP_DIR + "/settings.cfg"
	for size in Settings.TEXT_SCALES.size():
		if only >= 0 and size != only:
			continue
		SaveIO.delete(TMP_DIR + "/current.json")
		SaveIO.delete(TMP_DIR + "/profile.json")
		ProfileManager.load_profile()
		Settings.load_settings()
		Settings.reduce_motion = true
		Settings.text_size = size
		Settings.save_settings()
		await _audit_all(Settings.TEXT_SIZE_NAMES[size])
	for f in DirAccess.get_files_at(TMP_DIR):
		DirAccess.remove_absolute(TMP_DIR.path_join(f))
	var lines: Array = _problems.keys()
	lines.sort()
	for line: String in lines:
		print(line)
	print("audit_a11y: %d problems" % lines.size())
	quit(1 if not lines.is_empty() else 0)


func _audit_all(size_name: String) -> void:
	seed(SEED)
	_main = (load(MAIN_PATH) as PackedScene).instantiate()
	root.add_child(_main)
	await _settle()
	await _check(size_name, "Main menu")
	var menu := _screen()
	menu.call("show_settings")
	await _check(size_name, "Settings")
	(menu.get("_settings") as Control).hide()
	var help := menu.get("_help") as HelpPage
	for page: String in [HelpPage.NEWS, HelpPage.BUG, HelpPage.SENT, HelpPage.ABOUT,
			HelpPage.PRIVACY, HelpPage.LICENCES]:
		help.open(page)
		await _check(size_name, "Help: " + page)
	help.call("_go", HelpPage.LICENCE, "Inter")
	await _check(size_name, "Help: licence")
	_main.call("show_main_menu")
	await _settle()
	(_screen().get_node("%CustomLifeButton") as Button).pressed.emit()
	await _check(size_name, "Custom life")
	_main.call("show_main_menu")
	await _settle()
	(_screen().get_node("%NewLifeButton") as Button).pressed.emit()
	await _settle()
	await _check(size_name, "Event")
	while _screen() is LifeScreen and _age() < AUDIT_AGE:
		await _step()
	if _screen() is LifeScreen:
		(_screen() as LifeScreen).show_collection(MirrorPage.earned_sheet("medal", Callable(), Callable()))
		await _check(size_name, "Clothes I've earned")
		(_screen() as LifeScreen).hide_modal()
	if _screen() is LifeScreen:
		await _check_event_about_someone(size_name)
		var life := _screen() as LifeScreen
		while _modal().visible or life.needs_answer() or life.is_recap_open():
			await _step()
		if not GameManager.session.state.past_events.is_empty():
			life.call("_look_at", 1)
			await _check(size_name, "Earlier event")
			life.call("_look_at", 0)
		# Something to do again, on the People page and in the person's sheet.
		for r in GameManager.session.state.relations:
			if r.is_alive():
				GameManager.interact(r.person.id, "spend_time")
				_main.call("_refresh")
				break
		for tab in LifeScreen.TAB_NAMES.size():
			life.show_tab(tab, false)
			await _check(size_name, "Life tab %s" % LifeScreen.TAB_NAMES[tab])
		life.show_tab(0, false)
		var world := GameManager.session.state
		world.log_entry("BREAKING: A mysterious virus shuts the world down. Everyone learns "
				+ "to bake bread.", "news", {"health": -4, "happiness": -8})
		world.world.news_read_age = -1
		_main.call("_refresh")
		await _check(size_name, "Unread news")
		life.news_requested.emit()
		await _check(size_name, "World news")
		life.modal_outside_pressed.emit()
		if world.player.age >= Money.MIN_AGE:
			await _check_market(size_name, life, world)
			await _check_collection(size_name, life, world)
			await _check_school(size_name, life, world)
		if world.job == null and not world.education.in_school():
			life.work_action_selected.emit("find_job")
			await _check(size_name, "Find a job")
			life.modal_outside_pressed.emit()
		life.log_requested.emit()
		await _check(size_name, "Life log")
		life.character_requested.emit()
		await _check(size_name, "Character sheet")
		for r in GameManager.session.state.relations:
			if r.is_alive():
				life.person_selected.emit(r.person.id)
				await _check(size_name, "Person sheet")
				await _check_kindness(size_name, r)
				break
		life.hide_modal()
		if world.player.age >= Money.MIN_AGE:
			await _check_options(size_name, life, world)
			await _check_abilities(size_name, life, world)
	var recap_seen := false
	var steps := 0
	while _screen() is LifeScreen and steps < MAX_STEPS:
		steps += 1
		await _step()
		if not recap_seen and _screen() is LifeScreen \
				and (_screen() as LifeScreen).is_recap_open():
			recap_seen = true
			await _check(size_name, "Recap")
	await _check(size_name, "Obituary")
	if (_screen().get_node("%MoreHeirsButton") as Button).is_visible_in_tree():
		_main.call("_show_heirs")
		await _check(size_name, "Who to play on as")
		_main.call("_close_sheet")
	(_screen().get_node("%NewLifeButton") as Button).pressed.emit()
	await _check(size_name, "New life sheet")
	for tab in 3:
		_main.call("show_prestige", tab)
		await _check(size_name, "Prestige tab %d" % tab)
	_main.call("show_prestige", PrestigeScreen.TREE)
	for branch in _branches():
		(_screen() as PrestigeScreen).open_branch(branch)
		await _check(size_name, "Skills, %s" % branch["name"])
	(_screen() as PrestigeScreen).close_dialog()
	await _check_births(size_name)
	_main.queue_free()
	await _settle()


func _branches() -> Array[Dictionary]:
	return PrestigeView.build(ProfileManager.profile, ProfileManager.milestones, ProfileManager.tree,
			ProfileManager.currency_short())["branches"]


# What the stork asks before a life with every Origins skill, and the three families.
func _check_births(size_name: String) -> void:
	_main.call("show_main_menu")
	await _settle()
	var things: Array[Dictionary] = [
		{"name": "A signed novel by somebody I've never heard of", "icon": "book"},
		{"name": "A teapot", "icon": "mugs"},
	]
	var picked := {"siblings": 2, "trait": "nerd", "luggage": things[0]}
	var nothing := func() -> void: pass
	_main.call("_open_birth_sheet", BirthSheets.questions({"siblings": true, "trait": true, "things": things},
			GameManager.traits(), Callable(), func(_picked: Dictionary) -> void: pass, picked))
	await _check(size_name, "What the stork asks")
	_main.call("_open_birth_sheet", BirthSheets.trait_list(GameManager.traits(), picked, nothing))
	await _check(size_name, "The stork's traits")
	_main.call("_open_birth_sheet", BirthSheets.thing_list(things, picked, nothing))
	await _check(size_name, "Things from my last life")
	_main.call("_open_birth_sheet", BirthSheets.storks(GameManager.families({}),
			func(_family: Dictionary) -> void: pass))
	await _check(size_name, "Three storks")
	_main.call("_close_sheet")


# What the skills of the tree put on a card and on my sheet.
func _check_perks(size_name: String, life: LifeScreen, state: GameState) -> void:
	var session: LifeSession = GameManager.session
	var bonuses := state.bonuses.duplicate(true)
	for perk in Bonuses.FLAG_KEYS:
		state.bonuses[perk] = true
	session.notices.clear()
	state.pending_events.assign([{"id": "adult_couch_stairs", "target": 0}])
	_main.set("_outcome", {})
	_main.call("_show_card")
	await _check(size_name, "Card to let pass by")
	state.pending_events.assign([{"id": "adult_couch_stairs", "target": 0, SecondChance.KEY: 0}])
	_main.call("_show_card")
	await _check(size_name, "Second chance")
	state.pending_events.clear()
	Perks.die(state, "old age")
	session._drop_stale_pending()
	_main.set("_next_notice", 0)
	_main.call("_show_card")
	await _check(size_name, "Not today")
	life.character_requested.emit()
	await _check(size_name, "Character sheet, skills that work once")
	life.hide_modal()
	state.bonuses = bonuses
	session.notices.clear()


# A long one: their sticker takes room beside the words.
func _check_event_about_someone(size_name: String) -> void:
	var state := GameManager.session.state
	var pending := state.pending_events
	state.pending_events = [{"id": "npc_illness_visit", "target": state.relations[0].person.id}]
	_main.call("_show_card")
	await _check(size_name, "Event about someone")
	state.pending_events = pending
	_main.call("_show_card")


# The stamped study row, the final exam with the longest question, its report card and the courses.
func _check_school(size_name: String, life: LifeScreen, state: GameState) -> void:
	var mine := state.education
	var age := state.player.age
	var applied := state.applications.duplicate()
	var school := Education.new()
	school.stage = "secondary"
	state.education = school
	state.player.age = EducationSystem.SECONDARY_END_AGE - 1
	life.show_tab(2, false)
	_main.call("_refresh")
	await _check(size_name, "School, last year")
	life.work_action_selected.emit("study")
	await _check(size_name, "School, exam or books")
	(_modal().get_node("%Choices").get_child(0) as Button).pressed.emit()
	var quiz := _main.get_child(-1) as QuizScreen
	var data := GameManager.session.current_minigame()
	var list: Array = data["questions"]
	list[0] = _longest_question(state)
	data["hints"] = 1
	quiz.setup(data)
	quiz.use_hint()
	quiz.answer(1)
	await _check(size_name, "Exam, wrong answer")
	quiz.ask_to_leave()
	await _check(size_name, "Exam, leaving")
	quiz.go_back()
	quiz.finished.emit({"score": 0})
	await _check(size_name, "School, studied")
	for score in Study.EXAM_QUESTIONS + 1:
		var card := ReportCard.new(Study.report(state, score))
		_main.add_child(card)
		await _check(size_name, "Report card, %d right" % score)
		card.free()
	school.stage = ""
	school.scholarship = true
	school.add_degree("high_school")
	state.player.age = EducationSystem.SECONDARY_END_AGE
	state.applications.assign(["exam:4"])
	life.work_action_selected.emit("university")
	await _check(size_name, "Courses")
	(_modal().get_node("%Choices").find_children("*", "Button", true, false)[0] as Button) \
			.pressed.emit()
	await _check(size_name, "A course")
	_main.call("_close_popup")
	life.modal_outside_pressed.emit()
	state.education = mine
	state.player.age = age
	state.applications.assign(applied)
	_main.call("_refresh")


# Every option sheet, with as much on it as there can be: rich, ill, in debt, with pets and an
# account, then at school and in prison. The life goes on with the riches.
func _check_options(size_name: String, life: LifeScreen, state: GameState) -> void:
	var age := state.player.age
	var mine := state.education
	state.player.money = 123456789
	for id: String in ["migraine", "heart_disease"]:
		state.health.add(id, state.player.age, true)
	state.health.used_this_year.clear()
	(state.pet_data.give(state, "raccoon", 4))["health"] = 50
	state.pet_data.give(state, "dog", 9)
	state.fame.platforms.append("glimpse")
	state.fame.followers = 5000000
	state.leisure.hobbies = {"cooking": 34.0, "piano": 56.0}
	state.leisure.last_practice = {"cooking": age, "piano": age - 3}
	state.leisure.used_this_year.clear()
	state.slots.enabled = true
	await _check_actions(size_name, life, 2, GameManager.session.activities())
	state.slots.enabled = false
	await _check_hobbies(size_name, state)
	life.hide_modal()
	await _check_pets(size_name, life, state)
	await _check_gifts(size_name, life, state)
	await _check_love(size_name, life, state)
	await _check_social(size_name, life, state)
	await _check_moments(size_name, life, state)
	await _check_many_people(size_name, life, state)
	var waiting := state.pending_events.duplicate()
	for id: String in ["volunteer_thanks", "shelter_dog"]:
		state.pending_events.append({"id": id, "target": 0})
		_main.call("_open_here", "volunteer", Callable())
		await _check(size_name, "Event over my tab, " + id)
		life.hide_modal()
		state.pending_events.assign(waiting)
	_main.call("_next_step")
	state.job = GameManager.session.careers.hire(state,
			GameManager.session.careers.get_career("accountant"))
	state.job.salary = 123456
	state.finances.loan = 0
	await _check_actions(size_name, life, 1, GameManager.session.money_actions())
	state.debt = 98765
	state.finances.loan = 43210
	state.finances.investments["stocks"] = 123456
	state.player.age = 66
	state.cars.append(Car.from_dict({"def_id": "midlife_roadster", "value": 45000}))
	var more: Array[Dictionary] = []
	for id: String in ["pay_debt", "invest@stocks", "withdraw@stocks", "mod@0"]:
		more.append({"id": id})
	await _check_actions(size_name, life, 1, more)
	await _check_actions(size_name, life, 0, GameManager.session.work_actions())
	state.education = Education.new()
	state.education.stage = "secondary"
	state.education.club = "band"
	state.player.age = 16
	await _check_actions(size_name, life, 0, GameManager.session.work_actions())
	state.player.age = 30
	state.legal.imprison(9)
	_main.call("_refresh")
	await _check_actions(size_name, life, 2, GameManager.session.activities())
	state.legal.release()
	state.education = mine
	state.player.age = age
	_main.call("_refresh")
	await _check_fun(size_name, life, state)


# Every sheet, and posts by the longest handle with the longest words under them.
func _check_social(size_name: String, life: LifeScreen, state: GameState) -> void:
	var social := state.social_data
	var fame := Fame.from_dict(state.fame.to_dict())
	var year := state.year
	var called := [state.player.first_name, state.player.last_name]
	state.year = maxi(year, 2030)
	state.fame.platforms.clear()
	life.activity_selected.emit(SocialDesk.ID)
	await _check(size_name, "Social media, new")
	life.hide_modal()
	state.player.first_name = "Wwwwwwwwwwwwwwww"
	state.fame.platforms.assign(["glimpse", "yapper"])
	state.fame.used_this_year.assign(["post:yapper"])
	state.fame.followers = 123456789
	state.fame.fame = 40.0
	life.activity_selected.emit(SocialDesk.ID)
	await _check(size_name, "Social media")
	var desk := _main.get("_social") as SocialDesk
	desk.set("_platform", "glimpse")
	for step: String in [SocialDesk.IDEAS, SocialDesk.ACCOUNTS]:
		desk.call("_go_to", step)
		await _check(size_name, "Social media, " + step)
	var said: Array = []
	for pool: String in ["good", "bad", "viral", "scandal", "work"]:
		said.append_array(social.comments[pool] as Array)
	said.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return (String(a["by"]) + String(a["text"])).length() > (String(b["by"]) + String(b["text"])).length())
	var long := said.slice(0, 3).map(func(line: Dictionary) -> Dictionary:
		return {"by": line["by"], "text": line["text"], "person": 0})
	var friend := 0
	for r in state.living():
		friend = r.person.id
	for id: String in ["my_pet", "my_friend", "g_soup"]:
		var idea := social.get_idea(id)
		state.fame.last_post = {"platform": "glimpse", "idea": id, "icon": idea["icon"], "good": true,
				"likes": 123456789, "count": 1234567, "comments": long, "person":
				friend if id == "my_friend" else 0, "text": "%s\n%s" % [LONG_LINE, LONG_LINE]}
		desk.set("_banner", {"chips": [{"kind": "positive", "text": "Followers +123,456,789"},
				{"kind": "positive", "text": "Happiness +7"}, {"kind": "positive", "text": "Fame +9"}]
				as Array[Dictionary]})
		desk.set("_step", SocialDesk.POST)
		desk.call("_show")
		await _check(size_name, "Social media, post " + id)
	life.hide_modal()
	state.player.first_name = called[0]
	state.player.last_name = called[1]
	state.fame = fame
	state.year = year


# The cards of what nobody should miss: three deaths on one, a break-up, a lost job, good news.
func _check_moments(size_name: String, life: LifeScreen, state: GameState) -> void:
	var waiting := state.pending_events.duplicate()
	var notices := GameManager.session.notices.duplicate()
	var people := state.relations.duplicate()
	var before := state.moments.duplicate()
	life.show_tab(0, false)
	for kind: String in ["died", "left", "divorced", "sentenced", "fired", "ill", "promoted"]:
		state.moments.clear()
		state.pending_events.clear()
		GameManager.session.notices.clear()
		for i in 3 if kind == "died" else 1:
			var c := LifeCharacter.from_dict(state.player.to_dict())
			c.id = state.take_person_id()
			c.first_name = ["Wwwwwwwwwwww", "Mmmmmmmmmmmm", "Alexandria"][i]
			c.age = 88
			c.alive = kind != "died"
			state.add_relation(Relationship.create(c, "grandmother" if kind == "died" else "ex", 60, 0))
			BigMoments.tell(state, kind, "My grandmother %s died of a broken heart at 88." % c.first_name,
					{"person": c.id if kind in ["died", "left", "divorced"] else 0, "was": "grandmother"
					if kind == "died" else "partner", "name": c.first_name, "loss": 10,
					"sub": "Grandmother, 1966 – 2054", "chips": BigMoments.happiness_chips(-10)})
		var big := BigMoments.offer(state)
		state.pending_events.assign(big["ask"] as Array)
		for told: Dictionary in big["tell"]:
			GameManager.session.notices.append({"text": told["text"], "target": 0, "art": told["art"],
					"card": told["card"], "before": GameManager.session.snapshot(),
					"after": GameManager.session.snapshot()})
		_main.call("_start_year")
		_main.call("_refresh")
		_main.call("_show_card")
		await _check(size_name, "Big moment, " + kind)
	life.log_requested.emit()
	await _check(size_name, "Life log, big moments")
	life.hide_modal()
	state.moments.assign(before)
	state.relations.assign(people)
	state.pending_events.assign(waiting)
	GameManager.session.notices.assign(notices)
	_main.call("_start_year")
	_main.call("_refresh")
	_main.call("_show_card")


# More than thirty friends: the page keeps three, and a sheet has them all.
func _check_many_people(size_name: String, life: LifeScreen, state: GameState) -> void:
	var people := state.relations.duplicate()
	for i in 34:
		var c := LifeCharacter.from_dict(state.player.to_dict())
		c.id = state.take_person_id()
		c.first_name = "Wwwwwwwwwwwwwwww" if i % 5 == 0 else "Hana"
		state.add_relation(Relationship.create(c, "friend", 3 * i, 10))
	_main.call("_refresh")
	life.show_tab(1, false)
	await _check(size_name, "People, many friends")
	life.people_requested.emit("Friends")
	await _check(size_name, "All my friends")
	life.hide_modal()
	life.show_tab(0, false)
	state.relations.assign(people)
	_main.call("_refresh")


# My birthday gifts with long names, and a full shelf of keepsakes.
func _check_gifts(size_name: String, life: LifeScreen, state: GameState) -> void:
	var kept := state.leisure.keepsakes.duplicate()
	var got := state.leisure.gifts.duplicate()
	var mom := state.relations[0]
	var list: Array[Dictionary] = [
		{"relation": mom, "tier": 1, "item": "concert tickets", "cash": 0, "like": "music",
			"attr": "creativity"},
		{"relation": mom, "tier": -1, "item": "a self-help book called 'Why People Leave'", "cash": 0},
	]
	GiftBox.fill(state, list)
	_main.call("_refresh")
	life.show_tab(0, false)
	await _check(size_name, "A birthday in the log")
	life.gifts_requested.emit()
	await _check(size_name, "Birthday gifts")
	life.choice_made.emit(0)
	await _check(size_name, "Birthday gifts, one")
	(_main.get("_sheets") as GiftDesk).call("_go_to", GiftDesk.PASS, 1)
	await _check(size_name, "Birthday gifts, passing on")
	life.hide_modal()
	state.leisure.keepsakes.clear()
	for i in GiftBox.ROOM:
		state.leisure.keepsakes.append({"item": "a self-help book called 'Why People Leave'",
				"from": mom.person.id, "name": "Wwwwwwwwwww", "age": 88, "of": ""})
	_main.call("_open_keepsakes")
	await _check(size_name, "Keepsakes")
	(_main.get("_sheets") as GiftDesk).call("_go_to", GiftDesk.SWAP, 1)
	await _check(size_name, "Keepsakes, making room")
	life.hide_modal()
	state.leisure.keepsakes.assign(kept)
	state.leisure.gifts = got
	_main.call("_refresh")


# My love life with long names: our page, every night in and out, the app and a fling.
func _check_love(size_name: String, life: LifeScreen, state: GameState) -> void:
	var relations := state.relations.duplicate()
	var waiting := state.pending_events.duplicate()
	var was := LoveLife.from_dict(state.love.to_dict())
	var kept := state.leisure.keepsakes.duplicate()
	var p := state.player
	var before := [p.age, p.money, state.year, state.home]
	p.age = 45
	p.money = 123456789
	state.year = 2031
	state.love.meets = "male"
	state.pending_events.clear()
	state.home = null
	var who := _lover(state, "partner")
	life.show_tab(1, false)
	life.person_selected.emit(who.person.id)
	await _check(size_name, "Love, their page")
	var desk := LoveDesk.new(life, _main.get("_changes_since") as Callable)
	_main.call("_use_desk", desk)
	var id := who.person.id
	for day in 5:  # another set of dates and another mood each
		p.age = 45 + day
		if day > 2:
			p.flags[Abilities.FLAG + "creativity"] = true
		desk.open(LoveDesk.DATE, id)
		await _check(size_name, "Love, a date %d" % day)
	p.age = 45
	p.flags.erase(Abilities.FLAG + "creativity")
	for def: Dictionary in state.love_data.data["dates"]:
		desk.set("_thing", def["id"])
		desk.call("_go_to", LoveDesk.SCENE, id)
		await _check(size_name, "Love, on a date: %s" % def["id"])
	desk.open(LoveDesk.NIGHT, id)
	await _check(size_name, "Love, a night")
	desk.set("_steps", [[LoveDesk.DONE, id]] as Array[Array])
	desk.set("_banner", {"text": "We danced in the kitchen until the smoke alarm joined in. Dinner was toast.",
			"title": "Dance in the kitchen", "know": "Now I know: she'd take a slow dance over any present.",
			"chips": [{"text": "Closeness +9", "kind": "relation"}, {"text": "Happiness +2", "kind": "positive"},
			{"text": "Wolfeschlegelstein: Happiness +4", "kind": "relation"}] as Array[Dictionary]})
	desk.call("_show")
	await _check(size_name, "Love, after a date")
	who.kind = "casual"
	life.person_selected.emit(id)
	await _check(size_name, "Love, casual")
	life.choice_made.emit(2)
	await _check(size_name, "Love, the rules")
	life.hide_modal()
	state.relations.erase(who)
	state.love.meets = ""
	_main.call("_open_love", LoveDesk.OUT)
	await _check(size_name, "Love, who I meet")
	life.choice_made.emit(2)
	await _check(size_name, "Love, a night out")
	life.choice_made.emit(0)
	await _check(size_name, "Love, a stranger")
	state.love.tonight["yes"] = true
	(_main.get("_sheets") as LoveDesk).call("_go_to", LoveDesk.WHERE)
	await _check(size_name, "Love, where")
	life.choice_made.emit(0)
	await _check(size_name, "Love, the door")
	life.choice_made.emit(0)
	await _check(size_name, "Love, the morning")
	life.choice_made.emit(4)
	await _check(size_name, "Love, the end")
	life.hide_modal()
	_main.call("_open_love", LoveDesk.OUT)
	life.choice_made.emit(2)
	await _check(size_name, "Love, speed dating")
	for i in Nights.SPEED_ROUNDS:
		life.choice_made.emit(0)
	await _check(size_name, "Love, one tick")
	life.hide_modal()
	state.love.tonight = {}
	_main.call("_open_social")
	await _check(size_name, "Love, the app on my phone")
	p.attributes["perception"] = 90
	_main.call("_open_love", LoveDesk.APP, 0, ["My phone", _main.get("_open_social")])
	state.love.tonight["fake"] = true
	var profiles: Array = state.love_data.data["profiles"]
	for i in profiles.size():
		if (profiles[i] as Dictionary).has("odd"):
			state.love.tonight["profile"] = i
	(_main.get("_sheets") as LoveDesk).call("_show")
	await _check(size_name, "Love, somebody in the app")
	life.hide_modal()
	state.love.tonight = {}
	for def: Dictionary in state.love_data.data["flings"]:
		Flings.start(state, _lover(state, "stranger").person, def["id"])
		_main.call("_open_love", LoveDesk.FLING)
		await _check(size_name, "Love, fling %s" % def["id"])
		state.love.fling["left"] = 0
		(_main.get("_sheets") as LoveDesk).call("_show")
		await _check(size_name, "Love, goodbye %s" % def["id"])
		life.hide_modal()
		Flings.forget(state)
	life.show_tab(0, false)
	var cards: Array[String] = [Love.HANDSHAKE, Arrivals.DOCTOR, Nights.TWO_LINES,
			Nights.TWO_LINES_THEIRS, Nights.ANSWER, Flings.BACK]
	for event_id: String in cards + Nights.COMEBACKS + Nights.MORNINGS:
		var about := _lover(state, "stranger")
		state.pending_events.assign([{"id": event_id, "target": about.person.id}])
		_main.call("_next_step")
		await _check(size_name, "Card %s" % event_id)
		state.relations.erase(about)
	state.pending_events.assign(waiting)
	state.relations.assign(relations)
	state.love = was
	state.leisure.keepsakes.assign(kept)
	p.age = before[0]
	p.money = before[1]
	state.year = before[2]
	state.home = before[3]
	_main.call("_next_step")
	_main.call("_refresh")


# What strong attributes open: the answers, the card, my sheet and each ability in its place.
func _check_abilities(size_name: String, life: LifeScreen, state: GameState) -> void:
	var session: LifeSession = GameManager.session
	var p := state.player
	var before := p.to_dict()
	var waiting := state.pending_events.duplicate()
	var notices := session.notices.duplicate()
	for attr: String in LifeConst.ATTRIBUTES:
		p.set_attr(attr, 78)
		p.flags.erase(Abilities.FLAG + attr)
		p.flags.erase(Abilities.TOLD + attr)
	life.show_tab(0, false)
	for i in LifeConst.ATTRIBUTES.size():
		state.pending_events.clear()
		session.notices.assign([Abilities.on_year(state).merged(
				{"target": 0, "before": session.snapshot(), "after": session.snapshot()})])
		_main.call("_start_year")
		_main.call("_refresh")
		_main.call("_show_card")
		await _check(size_name, "New ability %d" % i)
		if i == 1:
			life.character_requested.emit()
			await _check(size_name, "Character sheet, two abilities")
			life.hide_modal()
	session.notices.clear()
	life.character_requested.emit()
	await _check(size_name, "Character sheet, all abilities")
	life.hide_modal()
	await _check_perks(size_name, life, state)
	for perk: String in Perks.ANSWERS:
		state.bonuses[perk] = true
	for ev in session.events.events:
		var choices: Array = ev.get("choices", [])
		if choices.is_empty() or not (choices[-1] as Dictionary).has("opened_by") or ev.has("target"):
			continue
		state.pending_events.assign([{"id": ev["id"], "target": 0}])
		_main.call("_show_card")
		await _check(size_name, "Extra answer, " + String(ev["id"]))
	state.pending_events.clear()
	var money := p.money
	p.money = 10000000
	state.crimes.open_case(state, "fraud")
	_main.call("_show_card")
	await _check(size_name, "In court, speaking for myself")
	state.legal.case = {}
	_main.call("_show_card")
	life.show_tab(3, false)
	life.money_action_selected.emit("frugal")
	await _check(size_name, "A frugal year")
	life.hide_modal()
	life.show_tab(0, false)
	p.money = money
	p.flags = (before["flags"] as Dictionary).duplicate(true)
	p.attributes.merge(before["attributes"] as Dictionary, true)
	state.pending_events.assign(waiting)
	session.notices.assign(notices)
	_main.call("_start_year")
	_main.call("_refresh")
	_main.call("_show_card")


func _lover(state: GameState, kind: String) -> Relationship:
	var person := LifeCharacter.new()
	person.id = state.take_person_id()
	person.first_name = "Wolfeschlegelstein"
	person.last_name = "Hausenbergerdorff"
	person.gender = "female"
	person.age = 45
	return state.add_relation(Relationship.create(person, kind, 82, 30))


func _check_hobbies(size_name: String, state: GameState) -> void:
	state.leisure.on_the_go = ["cooking"]
	for def: Dictionary in state.hobby_data.defs:
		if not state.leisure.hobbies.has(def["id"]):
			state.leisure.take_up(def["id"], 71.0, state.player.age)
			Projects.meet_teacher(state, def["id"])
	state.leisure.on_the_go = ["painting", "photography"]
	var person := state.living()[0].person.id
	for i in 3:
		state.hobby_data.do_option(state, "hobby:work:painting:portrait:%d" % person)
		state.leisure.works["painting"]["over"] = Projects.FLOP if i == 0 else Projects.MADE
		Projects.resolve(state, Projects.FLOP + ":painting" if i == 0 else Projects.MADE + ":painting", 0)
	state.hobby_data.do_option(state, "hobby:work:photography:everybody")
	state.pending_events.clear()
	_main.call("_open_hobbies")
	await _check(size_name, "Hobbies, all of them")
	var desk: HobbyDesk = _main.get("_sheets")
	for steps: Array in [["hobby_of:photography", "work"], ["hobby_of:painting", "work", "who:portrait"],
			["hobby_of:painting", "pro"], ["hobby_of:chess", "hobby:resume:chess"], ["made", "thing:1"]]:
		for step: String in steps:
			desk.call("_pick", step)
			await _check(size_name, "Hobbies, " + step)
		for step: String in steps:
			desk.go_back()
	state.leisure.hobbies = {"cooking": 34.0}
	desk.call("_pick", HobbySheet.NEW)
	await _check(size_name, "Hobbies, a new one")


# Everything about pets, with long names: the People and Assets tabs, their sheets and their cards.
func _check_pets(size_name: String, life: LifeScreen, state: GameState) -> void:
	var data := state.pet_data
	var age := state.player.age
	var pets := state.leisure.pets.duplicate()
	var waiting := state.pending_events.duplicate()
	state.pending_events.clear()
	state.leisure.pets.clear()
	var dog := data.give(state, "dog", 4)
	dog.merge({"name": "Wwwwwwwwwwwwwwww", "tricks": ["sit", "paw", "roll"], "ribbons": 12}, true)
	var old := data.give(state, "raccoon", 4)
	old.merge({"age": int(old["lifespan"]) - 1, "health": 30, "warned": true}, true)
	_main.call("_refresh")
	for tab: int in [1, 3]:
		life.show_tab(tab, false)
		await _check(size_name, "Pets on tab %d" % tab)
	life.show_tab(1, false)
	for step: Array in [[PetDesk.PAGE, dog], [PetDesk.PAGE, old], [PetDesk.TRICKS, dog],
			[PetDesk.SHOW, dog], [PetDesk.GOOD, old], [PetDesk.LEAVE, dog], [PetDesk.NEW, dog],
			[PetDesk.NAME, dog], [PetDesk.COSTS, dog]]:
		var id := int((step[1] as Dictionary)["id"])
		life.pet_selected.emit(PetDesk.PAGE, id)
		if step[0] in [PetDesk.TRICKS, PetDesk.SHOW, PetDesk.GOOD, PetDesk.LEAVE]:
			(_main.get("_pets") as PetDesk).call("_go_to", step[0], id)  # with the way back
		elif step[0] != PetDesk.PAGE:
			life.pet_selected.emit(step[0], id)
		await _check(size_name, "Pets, %s, %s" % [step[0], (step[1] as Dictionary)["kind"]])
		if step[0] == PetDesk.PAGE and step[1] == dog:
			(_modal().get_node("%Choices").get_child(0) as Button).pressed.emit()
			await _check(size_name, "Pets, after a walk")
		life.hide_modal()
	for def in data.kinds:  # "Rescue raccoon · less than a year old" beside "2 of 2 times left"
		state.leisure.pets.clear()
		var young := data.give(state, def["id"], 0)
		young["name"] = "Mr. Whiskers"
		life.pet_selected.emit(PetDesk.PAGE, int(young["id"]))
		await _check(size_name, "Pets, a young %s" % def["id"])
		life.hide_modal()
	state.leisure.pets.assign([dog, old])
	PetMoments.on_grown_up(state)
	old["bond"] = 90
	PetMoments.on_died(state, old, false)
	state.leisure.collars.append(state.leisure.goodbyes[-1])
	_main.call("_open_collection", "shelves")
	await _check(size_name, "What's left of a pet")
	life.hide_modal()
	life.show_tab(0, false)
	while not state.pending_events.is_empty():
		_main.call("_next_step")
		await _check(size_name, "Card %s" % state.pending_events[0]["pastime"])
		state.pending_events.pop_front()
	state.leisure.pets.clear()
	state.player.age = 9
	life.pet_selected.emit(PetDesk.ASK, 0)
	await _check(size_name, "Pets, asking for one")
	life.hide_modal()
	state.player.age = age
	state.leisure.pets.assign(pets)
	state.pending_events.assign(waiting)
	_main.call("_next_step")
	_main.call("_refresh")


# The sheets that stay open, with what happened on top: company from a long list, a full fort, a hand
# of blackjack, every addiction at its worst, staying clean, and the events with a scene.
func _check_fun(size_name: String, life: LifeScreen, state: GameState) -> void:
	var age := state.player.age
	var people := state.relations.duplicate()
	state.pending_events.clear()
	state.country = ""  # the usual laws, which allow a casino
	state.leisure.used_this_year.clear()
	state.leisure.fort = 2
	for i in 34:
		var person := LifeCharacter.new()
		person.first_name = "Maximiliane"
		person.last_name = "Konstantinopolskaya"
		person.age = 9
		person.id = state.take_person_id()
		state.add_relation(Relationship.create(person, "friend", 99 - i * 3, 0))
	Settings.set_favorite(Outings.GO, true)
	var tried := {8: ["goout", "explore", "library", "playground", "hide", "lemonade", "fort",
				"party"],
			30: ["goout", "explore", "library", "casino", "party", "volunteer", "oddjobs"]}
	for at: int in tried:
		state.player.age = at
		_main.call("_refresh")
		life.show_tab(4, false)
		await _check(size_name, "Activities at %d" % at)
		for id: String in tried[at]:
			life.activity_selected.emit(id)
			await _check(size_name, "%s at %d" % [id, at])
			_modal().choice_selected.emit(0)
			await _check(size_name, "%s at %d, after" % [id, at])
			if id == Outings.GO:
				(_modal().find_child("Everybody", true, false) as Button).pressed.emit()
				await _check(size_name, "Everybody at %d" % at)
				life.modal_outside_pressed.emit()
			life.hide_modal()
	Settings.set_favorite(Outings.GO, false)
	await _check_pastimes(size_name, life, state)
	state.leisure.hand = {"bet": 123456, "me": [0, 13, 26, 1, 14, 27, 2], "dealer": [12, 7]}
	life.activity_selected.emit(Casino.ID)
	await _check(size_name, "Blackjack")
	_modal().choice_selected.emit(1)
	await _check(size_name, "Blackjack, after")
	life.hide_modal()
	for def in state.ailments.defs:
		var id := String(def["id"])
		if not state.ailments.is_addiction(id):
			continue
		state.health.add(id, 30, true)
		for a in state.health.ailments:
			a["stage"] = Health.OUT_OF_CONTROL
		state.health.helpers[id] = state.relations[-1].person.id
		life.activity_selected.emit(Addiction.PROBLEM_PREFIX + id)
		await _check(size_name, "Addiction, " + id)
		if id == Addiction.GAMBLING:
			state.leisure.used_this_year.clear()
			life.activity_selected.emit(Casino.ID)
			_modal().choice_selected.emit(1)
			await _check(size_name, "Casino with a problem")
		life.hide_modal()
		state.health.remove(id)
		state.health.sober[id] = 3
		life.activity_selected.emit(Addiction.CLEAN_PREFIX + id)
		await _check(size_name, "Clean, " + id)
		life.hide_modal()
		state.health.sober.erase(id)
	for event in GameManager.session.events.events:
		if not event.has("scene"):
			continue
		state.pending_events.assign([{"id": event["id"], "target": state.relations[-1].person.id}])
		_main.call("_open_scene")
		await _check(size_name, "Scene, " + String(event["id"]))
		_modal().choice_selected.emit((event["choices"] as Array).size() - 1)
		await _check(size_name, "Scene, %s, after" % event["id"])
		life.modal_outside_pressed.emit()
	state.pending_events.clear()
	state.health.ailments.clear()
	state.health.habits.clear()
	state.relations.assign(people)
	state.player.age = age
	state.player.set_stat("health", 90)
	_main.call("_refresh")
	_main.call("_next_step")


# kind: whose rows these are, the Work (0), Assets (1) or Activities (2) page's.
func _check_actions(size_name: String, life: LifeScreen, kind: int,
		actions: Array[Dictionary]) -> void:
	var opened: Signal = [life.work_action_selected, life.money_action_selected,
			life.activity_selected][kind]
	life.show_tab(kind + 2, false)
	for action in actions:
		if kind == 0 and action["id"] == "study":
			continue  # done at once, without a sheet
		opened.emit(action["id"])
		await _check(size_name, "Options %s at %d" % [action["id"], _age()])
		life.hide_modal()


# What I do for somebody, and the sheets that lead back to them.
func _check_kindness(size_name: String, r: Relationship) -> void:
	if GameManager.session.state.player.age < 8 or r.kind in Crew.KINDS or r.person.age < 3:
		return
	var happiness := r.person.get_stat("happiness")
	r.person.set_stat("happiness", 20)
	GameManager.session.state.player.money = maxi(GameManager.session.state.player.money, 1000)
	_main.call("_open_person", r.person.id)
	await _check(size_name, "Person sheet, unhappy")
	_main.call("_ask_interaction", "break_up", "Break up")
	await _check(size_name, "Break up?")
	_main.call("_open_gifts")
	await _check(size_name, "Gifts")
	_modal().choice_selected.emit(0)
	await _check(size_name, "A gift given")
	_main.call("_open_gifts")
	_modal().choice_selected.emit(0)
	await _check(size_name, "Another gift")
	r.person.set_stat("happiness", happiness)


# The sheets with a second step, and the events made from my life.
func _check_pastimes(size_name: String, life: LifeScreen, state: GameState) -> void:
	state.pending_events.clear()
	state.leisure.used_this_year.clear()
	state.player.money = 1000000
	state.leisure.diary.clear()
	for i in 12:
		state.leisure.diary.append({"age": 14 + i, "mood": "lot", "line": LONG_LINE})
	life.activity_selected.emit(QuietTime.ID)
	await _check(size_name, "Quiet time")
	for button: Button in _modal().get_node("%Choices").find_children("*", "Button", true, false):
		if button.accessibility_name.begins_with(TextFormat.line("Write in my diary")):
			button.pressed.emit()
			break
	await _check(size_name, "Diary")
	_modal().choice_selected.emit(0)
	await _check(size_name, "Diary, the page")
	life.hide_modal()
	life.activity_selected.emit(TimeCapsule.ID)
	for i in TimeCapsule.THINGS:
		(_modal().find_child("CapsuleTiles", true, false).get_child(i) as Button).pressed.emit()
	await _check(size_name, "Time capsule")
	_modal().choice_selected.emit(0)
	await _check(size_name, "Time capsule, buried")
	life.hide_modal()
	life.activity_selected.emit(Fortune.ID)
	await _check(size_name, "Fortune teller")
	_modal().choice_selected.emit(0)
	await _check(size_name, "Three cards")
	(_modal().find_child("Card0", true, false) as Button).pressed.emit()
	await _check(size_name, "The card")
	life.hide_modal()
	state.leisure.capsule["open"] = state.year
	state.dynasty.parent_diary = {"name": "Maximiliane", "gender": "female",
			"pages": state.leisure.diary.duplicate(true)}
	for id: String in ["diary", "capsule", "job:warehouse_worker"]:
		state.pending_events.clear()
		Pastimes.queue(state, id)
		_main.call("_open_scene")
		await _check(size_name, "Scene, " + id)
		_modal().choice_selected.emit(0)
		await _check(size_name, "Scene, %s, after" % id)
		life.modal_outside_pressed.emit()


func _longest_question(state: GameState) -> Dictionary:
	var longest := {"q": "", "answers": []}
	for q in state.quiz_data.questions:
		if String(q["q"]).length() > String(longest["q"]).length():
			longest = q
	return {"q": longest["q"], "answers": longest["answers"], "correct": 0}


# My money: a year I kept something of and one I spent too much in, what I have, and my life.
func _check_books(size_name: String, life: LifeScreen, state: GameState) -> void:
	var before := state.finances.ledger
	var books := Ledger.new()
	state.finances.ledger = books
	Ledger.open(state)
	books.from_age = 0
	books.years.clear()
	for age in range(maxi(state.player.age - 40, 0), state.player.age + 1):
		var is_now := age == state.player.age
		books.years.append({"age": age, "worth": 1234567 - age * 98765, "parts": {
			"salary": [123456, 0, 1], "cash_gifts": [1234, 0, 3], "luck": [1200, 0, 1],
			"dividends": [600, 0, 1], "living": [0, 34567, 1], "tax": [0, 23456, 1],
			"mortgage": [0, 12345 if is_now else 98765, 1], "upkeep": [0, 2345, 1],
			"car_loan": [0, 4567, 1], "student": [0, 3456, 1], "children": [0, 7890, 1],
			"pets": [0, 890, 4], "outings": [0, 1234, 12], "dates": [0, 345, 3],
			"health": [0, 3456, 2], "stolen": [0, 1234, 1], "homes": [0, 65432, 1],
		}, "moves": {"inheritance": [456789, "Maximiliana"]} if age % 20 == 3 else {}})
	var at := {}
	for step: Array in [["year", 0], ["year", 1], ["have", 0], ["life", 0]]:
		at.merge({"tab": step[0], "age": state.player.age - int(step[1])}, true)
		_main.call("_open_books", at)
		await _check(size_name, "My money, %s %d" % step)
	_main.call("_open_books_part", "home", state.player.age)
	await _check(size_name, "My money, a piece of the note")
	life.modal_outside_pressed.emit()
	state.finances.ledger = before


# A sheet for each kind of thing I own, full and long, and those with things to arrange.
func _check_kinds(size_name: String, life: LifeScreen, state: GameState) -> void:
	var debt := state.debt
	state.debt = 34567
	for i in 6:
		var home := Home.new()
		home.def_id = "studio"
		home.value = 1234567
		home.last_value = 1123456
		home.condition = 20
		home.tenant = "Maximilianopoulos" if i < 5 else ""
		state.properties.append(home)
		var car := Car.new()
		car.def_id = "used_hatchback"
		car.value = 123456
		car.last_value = 234567
		car.loan = 98765
		car.serviced = true
		car.condition = 20
		state.cars.append(car)
	var held := state.finances.stocks.owned()
	if held.is_empty():
		state.finances.stocks.add_shares("beige", 4000, 76000)
	state.finances.investments["crypto"] = 1234567
	_main.call("_refresh")
	for kind: String in ["homes", "cars", "shares", "loans", "move"]:
		life.shop_picked.emit(KindSheets.PICK + kind)
		await _check(size_name, "Assets, " + kind)
		life.modal_outside_pressed.emit()
	state.finances.investments.erase("crypto")
	if held.is_empty():
		state.finances.stocks.sell("beige", 4000, 0, state.player.age)
	state.properties.clear()
	state.cars.clear()
	state.debt = debt
	_main.call("_refresh")


# My shelves with a nearly full set, a piece, the dealer, a sale, the expert, a full set and a
# burglary.
func _check_collection(size_name: String, life: LifeScreen, state: GameState) -> void:
	var c := state.finances.collection
	var piece := {"luck": 1.3, "guess": 1.1, "known": false, "condition": Collection.Condition.GOOD,
			"fake": false, "paid": 123456, "got": 12, "how": "", "owners": []}
	for id: String in ["dragon_red", "dragon_blue", "dragon_green", "dragon_violet", "tiara",
			"court_shoes", "missed_coin"]:
		c.pieces[id] = piece.duplicate()
	c.stock.assign(["dragon_gold", "banana", "gold_watch"].map(func(id: String) -> Dictionary:
			return piece.merged({"id": id})))
	state.home = Home.new()
	state.home.def_id = "studio"
	state.home.insured = true
	state.player.money = 80000
	_main.call("_refresh")
	life.show_tab(3, false)
	await _settle()
	var section := life.find_children("Row_mine", "", true, false)[0] as Control
	(life.find_children("*", "MoneyPage", true, false)[0] as MoneyPage).ensure_control_visible(section)
	await _check(size_name, "My things")
	await _check_books(size_name, life, state)
	await _check_kinds(size_name, life, state)
	for pick: String in ["mine", "stuff", "shops", "home", "offer", "piece:tiara", "sell:dragon_red", "expert:tiara",
			"dealer", "do:buy:dragon_gold"]:
		life.shop_picked.emit(CollectionSheets.PICK + pick)
		await _check(size_name, "Collection, " + pick)
	c.stolen = {"id": "tiara", "worth": 123456, "paid": 10000, "age": state.player.age, "seen": false}
	_main.call("_show_year_sheet")
	await _check(size_name, "Collection, burglary")
	life.modal_outside_pressed.emit()
	var giver := state.relations[0]
	for def in state.assets.valuables.gifts:
		if def["piece"] == "ocean_duck":
			Presents.give(state, giver, def)
			Presents.note(state, giver)
	_main.call("_show_year_sheet")
	await _check(size_name, "A birthday present")
	life.shop_picked.emit(CollectionSheets.PICK + "piece:ocean_duck")
	await _check(size_name, "Collection, a present")
	life.modal_outside_pressed.emit()
	_main.call("_show_stage_recap", GameManager.session.snapshot().merged({"age": 29, "log": 0}))
	await _check(size_name, "Recap with photos")
	life.close_recap()
	await _check_auction(size_name, life, state)
	await _check_copies(size_name, life, state)
	await _check_will(size_name, life, state)
	life.show_tab(0, false)


# The lots, the regulars, selling, the room on my turn, with another amount and at the end.
func _check_auction(size_name: String, life: LifeScreen, state: GameState) -> void:
	var c := state.finances.collection
	c.lots.clear()
	c.stock.clear()
	for id: String in ["dragon_gold", "late_watch", "haunted_mirror", "rude_letter"]:
		Auction._add_lot(c, state.assets.valuables, id, [] as Array[String])
	_main.call("_refresh")
	for pick: String in ["auction", "regulars", "consign", "where:dragon_red", "least:dragon_red",
			"lot:dragon_gold"]:
		life.shop_picked.emit(CollectionSheets.PICK + pick)
		await _check(size_name, "Auction, " + pick)
	var room := _main.get_node(^"Auction") as AuctionScreen
	(room.find_child("Other", true, false) as Button).pressed.emit()
	await _check(size_name, "Auction, other amount")
	room.go_back()
	room.go_back()
	room.skip()
	await _check(size_name, "Auction, lost")
	room.go_back()
	life.shop_picked.emit(CollectionSheets.PICK + "put:dragon_red:98765432")
	await _check(size_name, "Auction, my own piece")
	room = _main.get_node(^"Auction") as AuctionScreen
	room.skip()
	await _check(size_name, "Auction, it comes home")
	room.go_back()
	life.modal_outside_pressed.emit()


# An odd lot, both answers of the expert, a copy of mine, Zoya's box and the attic.
func _check_copies(size_name: String, life: LifeScreen, state: GameState) -> void:
	var c := state.finances.collection
	c.sale = {}
	c.lots.clear()
	for id: String in ["dragon_gold", "gold_watch"]:
		Auction._add_lot(c, state.assets.valuables, id, [] as Array[String])
		c.lots[-1].merge({"odd": true, "fake": id == "gold_watch", "start": 1234}, true)
	var shoes: Dictionary = c.pieces["court_shoes"]
	shoes.merge({"fake": true, "known": true}, true)
	FleaMarket.fill(state, state.assets)
	for pick: String in ["auction", "odd:dragon_gold", "do:check:dragon_gold", "do:check:gold_watch",
			"auction", "mine", "piece:court_shoes", "copy:court_shoes", "where:court_shoes",
			"sell:court_shoes", "flea"]:
		life.shop_picked.emit(CollectionSheets.PICK + pick)
		await _check(size_name, "Copies, " + pick)
	life.modal_outside_pressed.emit()


# My will with three children, a full set and an heirloom, and what's left to me.
func _check_will(size_name: String, life: LifeScreen, state: GameState) -> void:
	var c := state.finances.collection
	var ids: Array[int] = []
	for i in 3:
		var kid := LifeCharacter.new()
		kid.id = state.take_person_id()
		kid.first_name = ["Bartholomew", "Nina", "Sasha"][i]
		kid.gender = "female"
		kid.age = 20 - i
		state.add_relation(Relationship.create(kid, "child", 80, 20))
		ids.append(kid.id)
	var red: Dictionary = c.pieces["dragon_red"]
	c.pieces["dragon_gold"] = red.duplicate()
	c.pieces["missed_coin"]["owners"] = [
		{"name": "Vera", "gender": "female", "from": 1961, "to": 2027, "how": "auction"},
		{"name": "Olga", "gender": "female", "from": 2027, "to": 2079, "how": "heir"}]
	Will.give_piece(state, state.assets, "dragon_gold", ids[0])
	Will.give_piece(state, state.assets, "missed_coin", ids[1])
	Will.set_share(state, ids[0], 30)
	Will.give_things(state, Will.FAIR)
	for pick: String in ["will", "willmoney", "willshares", "willthings", "gift", "who:money",
			"who:missed_coin", "who:dragon_gold", "piece:missed_coin"]:
		life.shop_picked.emit(CollectionSheets.PICK + pick)
		await _check(size_name, "Will, " + pick)
	c.left = {"ids": c.pieces.keys(), "gender": "female", "seen": false}
	_main.call("_show_left")
	await _check(size_name, "What was left to me")
	life.modal_outside_pressed.emit()


# The market, a company to buy and to sell, the fund, my shares and a bankruptcy.
func _check_market(size_name: String, life: LifeScreen, state: GameState) -> void:
	var stocks := state.finances.stocks
	if not stocks.is_trading("beige"):  # it went bankrupt in this life
		stocks.drop("beige")
		stocks.add_late(state.assets.companies, "beige", 4)
		stocks.meet_bosses(state.assets.companies, state.year)
	for id: String in ["beige", Companies.FUND]:
		stocks.add_shares(id, 12345, 99999)
	stocks.paid = {"beige": 4321, Companies.FUND: 1234}
	state.player.money += 100000
	_main.call("_refresh")
	stocks.boss("beige").merge({"story": 0, "vote": "", "good": true, "gender": "female",
			"first": "Alexandra", "last": "Konstantinopolskaya", "face": 7,
			"told": [{"year": state.year - 1, "percent": -23}, {"year": state.year, "percent": 137}]},
			true)
	state.year = maxi(state.year, 2020)
	stocks.launch(state.assets.companies, "trust", {"born": state.year, "jumped": 0, "told": 0})
	stocks.add_late(state.assets.companies, "nap", 4)
	stocks.add_shares("nap", 12345, 99999)
	stocks.launch(state.assets.companies, "gravel", {"born": state.year - 1, "burst": 0, "told": 1})
	stocks.add_shares("gravel", 200, 800)
	stocks.launch(state.assets.companies, "cloudy",
			{"born": state.year, "good": 1, "bought": 0, "asked": 0, "told": 1})
	for pick: String in ["market", "company:" + String(stocks.news[0]["id"]), "company:beige",
			"company:nap", "company:trust", "company:gravel", "company:cloudy",
			"company:" + Companies.FUND, "boss:beige"]:
		life.shop_picked.emit(pick)
		await _check(size_name, "Shares, " + pick)
	life.modal_outside_pressed.emit()
	for pending: Dictionary in [{"id": WildCards.CRAZE, "target": 0, "company": "gravel"},
			{"id": WildCards.FIRST, "target": 0, "company": "cloudy"}]:
		stocks.wild_of(pending["company"])["born"] = state.year
		var kept := state.pending_events.duplicate()
		state.pending_events.assign([pending])
		_main.call("_show_card")
		await _check(size_name, "Card, " + String(pending["id"]))
		state.pending_events.assign(kept)
		_main.call("_show_card")
	life.show_card("notice", {"bond_change": 0, "event": {
		"text": "They asked why I bought 40 shares. I said I love antlers in my coffee.",
		"icon": "search", "kicker": "The market police", "relation": "", "position": 1, "total": 1,
		"button": "Go to court",
		"chips": [{"kind": "negative", "text": "Charged with insider trading"},
			{"kind": "negative", "text": "Profit −$123,456"}] as Array[Dictionary],
	}})
	await _check(size_name, "The market police")
	life.show_tab(3, false)
	await _check(size_name, "My shares")
	life.show_tab(0, false)
	life.show_card("notice", {"bond_change": 0, "event": {
		"text": "Bagsy has run out of money, and of bags. My 20 shares are now a nice piece of paper.",
		"kicker": "Bagsy", "company": "bagsy", "mood": "bust", "relation": "Went bankrupt",
		"position": 1, "total": 3,
		"chips": [{"kind": "negative", "text": "My shares −$240"}] as Array[Dictionary],
	}})
	await _check(size_name, "Bankrupt company")
	var line: Array[int] = [120, 90, 140, 1530]
	for total: int in [1, 3]:  # with the tiny line, and with "Event 1 of 3" in its place
		life.show_card("event", {"event": {
			"text": "My 12,345 shares are worth 12 times what I paid. I'm telling people it was a plan.",
			"kicker": "Pelmeni Bros", "company": "pelmeni", "mood": "good", "line": line,
			"trend": ["▲ 1175%", 1], "relation": "since I was 30", "position": 1, "total": total,
			"choices": [{"label": "Sell them all",
					"hint": {"text": "I get $1,234,567 after tax", "mood": "good"}},
				{"label": "Buy 10 more while it's cheap",
					"hint": {"text": "$1,234,567 from the bank", "mood": "risky"}}],
		}})
		await _check(size_name, "Hold or sell, 1 of %d" % total)
	for chart: Dictionary in [{"values": line, "sold": "Sold, $1,234,567", "to": "$2,345,678"},
			{"values": line, "from": "$1,200", "to": "$1,530"}]:
		life.show_card("notice", {"bond_change": 0, "event": {
			"text": "Kept, they'd be worth $2,345,678 now. I'm fine. This is my fine face.",
			"kicker": "What if", "company": "pelmeni", "mood": "good", "stamp": chart.has("from"),
			"relation": "I sold Pelmeni Bros at 34", "position": 1, "total": 1, "chart": chart,
			"button": "Let it go",
			"chips": [{"kind": "negative", "text": "Missed $1,111,111"}] as Array[Dictionary],
		}})
		await _check(size_name, "Card with a chart")
	var vote := CompanyStories.vote_view(state, state.assets, "beige")
	var event: Dictionary = vote["card"]
	event.merge({"text": vote["text"], "choices": vote["choices"], "position": 1, "total": 3})
	life.show_card("event", {"event": event})
	await _check(size_name, "Owners' vote")
	var friend := LifeCharacter.new()
	friend.first_name = "Konstantin"
	friend.age = 40
	for tip: Dictionary in [{"text": "“Buy Pelmeni Bros. My dentist's neighbour says it'll be huge.”",
			"relation": "Coworker · tips: 12 right, 23 wrong", "choices": [
				{"label": "Buy 20 shares", "hint": {"text": "$1,234 each, $24,927 from the bank",
						"mood": "plain"}},
				{"label": "Ask how he knows", "hint": {"text": "Logic check · could go either way",
						"mood": "risky"}},
				{"label": "Say I'll think about it", "hint": {"text": "I won't", "mood": "plain"}}]}]:
		tip.merge({"person": friend, "closeness": 60, "company": "pelmeni", "mood": "flat",
				"position": 1, "total": 2})
		life.show_card("event", {"event": tip})
		await _check(size_name, "Stock tip")
	if state.job != null:
		var employer := state.job.employer
		state.job.employer = "beige"
		_main.call("_refresh")
		life.show_tab(2, false)
		await _check(size_name, "Work at a company on the market")
		life.show_tab(0, false)
		state.job.employer = employer
	_main.call("_next_step")


func _screen() -> Control:
	return _main.get_child(0) as Control


func _modal() -> EventModal:
	return _screen().get_node("%EventModal") as EventModal


func _age() -> int:
	return GameManager.session.state.player.age


func _step() -> void:
	var life := _screen() as LifeScreen
	var card := life.get_node("%EventCard") as EventCard
	var race := _main.get_child(-1) as RaceScreen
	if race != null:
		race.moves()[0].pressed.emit()
	elif life.is_recap_open():
		life.close_recap()
	elif not _modal().visible and card.needs_answer():
		card.choices()[0].pressed.emit()
	elif _modal().visible:
		var choices := _modal().get_node("%Choices")
		var popups: Dictionary = (_main.get_script() as GDScript).get_script_constant_map()["PopupMode"]
		if choices.get_child_count() > 0 and choices.get_child(0) is Button \
				and _main.get("_mode") not in [popups["ACTIVITY"], popups["WORK"]]:
			(choices.get_child(0) as Button).pressed.emit()
		else:  # a sheet to look at, or the doctor an answer led to, which stays open
			life.modal_outside_pressed.emit()
	elif GameManager.session.in_court():  # news that leads to a case: "Go to court"
		var buttons := card.find_children("*", "Button", true, false).filter(
				func(b: Button) -> bool: return b.is_visible_in_tree())
		(buttons[-1] as Button).pressed.emit()
	else:
		(_screen().get_node("%AgeUpButton") as Button).pressed.emit()
	await process_frame


func _settle() -> void:
	for i in 8:
		await process_frame
	for i in 90:  # a long list is still filling
		var before := get_node_count()
		await process_frame
		if get_node_count() == before:
			break
	await process_frame


func _check(size_name: String, where: String) -> void:
	await _settle()
	var before := _problems.size()
	var screen := _screen()
	var extra := screen.get_combined_minimum_size().x - root.get_visible_rect().size.x
	if extra > 1.0:
		_problems["[%s] %s: %d px too wide, because of %s" % [size_name, where,
				ceili(extra / Palette.SCALE), _widest(screen)]] = true
	# A sheet grows over the edges without making the screen larger.
	var panel := screen.get_node_or_null("%EventModal/%Panel") as Control
	if panel != null and panel.is_visible_in_tree():
		extra = panel.get_combined_minimum_size().x - root.get_visible_rect().size.x
		if extra > 1.0:
			_problems["[%s] %s: sheet %d px too wide, because of %s" % [size_name, where,
					ceili(extra / Palette.SCALE), _widest(panel)]] = true
		extra = panel.size.y - root.get_visible_rect().size.y
		if extra > 1.0:
			_problems["[%s] %s: sheet %d px too tall" % [size_name, where,
					ceili(extra / Palette.SCALE)]] = true
	for node in _main.find_children("*", "Control", true, false):
		var control := node as Control
		if not control.is_visible_in_tree():
			continue
		var rect := control.get_global_rect()
		var label := "[%s] %s: %s" % [size_name, where, _describe(control)]
		if control is BaseButton and control.mouse_filter != Control.MOUSE_FILTER_IGNORE:
			var small := minf(rect.size.x, rect.size.y) / Palette.SCALE
			if small < MIN_TARGET - 0.5:
				_problems["%s is %d px (min %d)" % [label, roundi(small), MIN_TARGET]] = true
	_check_scrolling("[%s] %s" % [size_name, where])
	if not _shots_dir.is_empty() and _problems.size() > before:
		var file := "%s_%s.png" % [size_name, where.to_snake_case()]
		root.get_texture().get_image().save_png(_shots_dir.path_join(file))


# A drag has to reach the list wherever it starts: also on the empty edge of its page or sheet.
func _check_scrolling(label: String) -> void:
	var screen := root.get_visible_rect()
	for node in _main.find_children("*", "ScrollContainer", true, false):
		var scroll := node as ScrollContainer
		var bar := scroll.get_v_scroll_bar()
		if not scroll.is_visible_in_tree() or bar.max_value - bar.page < 1.0:
			continue
		var rect := scroll.get_global_rect().intersection(screen)
		for row in 12:
			var y := lerpf(rect.position.y + 4.0, rect.end.y - 4.0, row / 11.0)
			for x: float in [EDGE, 36.0, 60.0, screen.size.x / 2.0, screen.size.x - 60.0,
					screen.size.x - 36.0, screen.size.x - EDGE]:
				var motion := InputEventMouseMotion.new()
				motion.position = Vector2(x, y)
				root.push_input(motion, true)
				var under := root.gui_get_hovered_control()
				if under == null:
					continue
				var at := under
				while at != null and at != scroll and at.mouse_filter != Control.MOUSE_FILTER_STOP:
					at = at.get_parent() as Control
				if at is LineEdit or at is TextEdit or at is ScrollBar:
					continue  # these need the finger for themselves
				if at == scroll or (at is ScrollContainer and scroll.is_ancestor_of(at)):
					continue
				if at != null and not scroll.is_ancestor_of(at) and not at.is_ancestor_of(scroll):
					continue  # something else lies over the list
				_problems["%s: %s doesn't scroll from %s%s" % [label, scroll.name,
						_path(at) if at != null else "nothing",
						"" if scroll.is_ancestor_of(at) else " (edge)"]] = true


# Follows the child with the widest minimum down to the control that sets the width: a leaf,
# or a row whose children add up.
func _widest(control: Control) -> String:
	var current := control
	while true:
		if current is HBoxContainer or current is GridContainer:
			break
		var widest: Control = null
		for child in current.get_children():
			var c := child as Control
			if c == null or not c.visible or c.top_level:
				continue
			if widest == null or c.get_combined_minimum_size().x > widest.get_combined_minimum_size().x:
				widest = c
		if widest == null:
			break
		current = widest
	return "%s (min %d px)" % [_path(current), roundi(current.get_combined_minimum_size().x / Palette.SCALE)]


# "Parent/Child" with the text, enough to find the node in its scene.
func _path(control: Control) -> String:
	return "%s/%s" % [control.get_parent().name, _describe(control)]


func _describe(control: Control) -> String:
	var text := ""
	if control is Button:
		text = (control as Button).text
	elif control is Label:
		text = (control as Label).text
	text = text.replace("\n", " ").left(30)
	return "%s \"%s\"" % [control.name, text] if not text.is_empty() else String(control.name)
