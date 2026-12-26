class_name MomentPhoto
extends RefCounted
## A photo of something from my life log, for the birthday page: whoever it was about, what
## happened, what I got, a medal for a milestone, or else me at that age.

const TINTS: Array[String] = ["#F6E6CC", "#E4EEEA", "#F1E0E3"]
const TILTS: Array[float] = [-2.0, 1.5, -1.0]
const HEIGHT := 84
const FACE := 72
const THING := 46
const LETTERS := 30


## entry: from GameState.life_log, index: its place in the row.
static func build(state: GameState, entry: Dictionary, index: int) -> Control:
	var holder := Control.new()
	holder.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var photo := PanelContainer.new()
	photo.name = "Photo"
	photo.theme_type_variation = &"Polaroid"
	var column := UiKit.vbox(6)
	var paper := ColorRect.new()
	paper.color = Color(TINTS[index])
	paper.custom_minimum_size.y = Palette.px(HEIGHT)
	var image := picture(state, entry)
	var on_edge := image.has_meta("on_edge")
	image.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM if on_edge
			else Control.PRESET_CENTER, Control.PRESET_MODE_MINSIZE)
	paper.add_child(image)
	column.add_child(paper)
	column.add_child(UiKit.label(_short(LifeLog.text_of(entry)), &"PolaroidText", true))
	photo.add_child(column)
	photo.rotation_degrees = TILTS[index]
	holder.add_child(photo)
	holder.resized.connect(func() -> void:
		photo.size = Vector2(holder.size.x, 0)
		holder.custom_minimum_size.y = photo.get_combined_minimum_size().y)
	photo.minimum_size_changed.connect(func() -> void:
		holder.custom_minimum_size.y = photo.get_combined_minimum_size().y)
	return holder


## What's on it. The meta "on_edge" marks people, who are cut off by the photo's edge.
static func picture(state: GameState, entry: Dictionary) -> Control:
	if entry.get("kind", "") == "milestone":
		return Icons.art_rect("medal", THING)
	if entry.get("kind", "") == "present" and entry.has("art"):
		return IconSticker.rect(entry["art"], THING)
	var r := state.find_relation(int(entry.get("person", 0)))
	if r != null:
		return _face(Portrait.cut(r.person, FACE))
	if entry.has("art"):
		return IconSticker.rect(entry["art"], THING)
	if Icons.BUY.has(entry.get("thing", "")):
		return IconSticker.rect(Icons.BUY[entry["thing"]], THING)
	var age := int(entry["age"])
	var hard := state.year_score(age) < -2
	return _face(Portrait.cut(Obituary.at_age(state.player, age), FACE, true,
			"sad" if hard else "happy"))


## Whether an entry has something of its own to show, and not just me.
static func is_about(state: GameState, entry: Dictionary) -> bool:
	return entry.has("art") or Icons.BUY.has(entry.get("thing", "")) \
			or state.find_relation(int(entry.get("person", 0))) != null


static func _face(face: Control) -> Control:
	face.set_meta("on_edge", true)
	return face


# The first few words: up to the first stop, cut at a space. "For my birthday, " says nothing yet.
static func _short(text: String) -> String:
	var birthday := TextFormat.line("For my birthday, %s gave me %s.").get_slice("%s", 0)
	var first := text.trim_prefix(birthday)
	for stop: String in [".", ",", "!", "?"]:
		first = first.get_slice(stop, 0)
	if first.length() <= LETTERS:
		return first
	var cut := first.left(LETTERS)
	return cut.left(cut.rfind(" ")) + "…"
