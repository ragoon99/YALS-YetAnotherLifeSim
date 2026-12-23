class_name BossSheet
extends RefCounted
## Who runs a company: their face, and the sheet with their story for EventModal.show_sheet.

const FACE := 76
const BADGE := 36
const LOCK := 28


## A boss's face, design_size px across. badge: the size of the company's mascot in the corner,
## 0 for none. boss: see CompanyStories.view.
static func face(boss: Dictionary, design_size: int, badge := 0, mood := "good") -> Control:
	var person := boss["person"] as LifeCharacter
	var image := Portrait.rect(person, design_size) if person != null \
			else Icons.art_rect("bosses/%s" % boss["company"], design_size)
	if badge == 0:
		return image
	var box := Control.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.custom_minimum_size = Vector2(design_size + 6, design_size + 4) * Palette.SCALE
	box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	box.add_child(image)
	image.size = image.custom_minimum_size
	var mascot := Icons.company(boss["company"], mood, badge)
	box.add_child(mascot)
	mascot.size = mascot.custom_minimum_size
	mascot.position = box.custom_minimum_size - mascot.size
	return box


## See EventModal.show_sheet.
static func sheet(boss: Dictionary, mood: String) -> Dictionary:
	var body: Array[Control] = [WorkSheets.speech(boss["says"])]
	var parts: Array[Dictionary] = boss["parts"]
	if not parts.is_empty():
		var story := UiKit.vbox(10)
		story.name = "Story"
		var top := UiKit.hbox(8)
		var title := UiKit.section(TextFormat.line("%s, so far") % boss["title"])
		title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		top.add_child(title)
		top.add_child(UiKit.label(TextFormat.line("Price that year"), &"Caption"))
		story.add_child(top)
		story.add_child(WorkSheets.rule())
		var line := UiKit.vbox(0)
		for i in parts.size():
			line.add_child(_part(parts[i], i == 0, i == parts.size() - 1))
		story.add_child(line)
		body.append(story)
	body.append(_next(boss["next"]))
	return {
		"header": WorkSheets.header(face(boss, FACE, BADGE, mood), boss["name"], boss["since"]),
		"body": body,
	}


static func _part(part: Dictionary, now: bool, first: bool) -> TimelineRow:
	var row := TimelineRow.new()
	row.mark = TimelineRow.Mark.RING if now else TimelineRow.Mark.DOT
	row.dot_color = Palette.positive
	row.gap = 12
	row.ends = first
	var column := UiKit.vbox(2)
	var top := UiKit.hbox(6)
	var age := UiKit.label(TextFormat.line("Age %d") % part["age"], &"LogAgeNow" if now else &"LogAge")
	age.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(age)
	top.add_child(MarketSheet.percent(int(part["percent"])))
	column.add_child(top)
	column.add_child(UiKit.label(part["text"], &"CardText", true))
	row.add_child(column)
	return row


static func _next(lines: Array[String]) -> VBoxContainer:
	var box := UiKit.vbox(10)
	box.add_child(WorkSheets.rule())
	var row := UiKit.hbox(12)
	row.add_child(Icons.art_slot("lock", LOCK, LOCK))
	var words := UiKit.vbox(0)
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.add_child(UiKit.label(lines[0], &"Strong", true))
	words.add_child(UiKit.label(lines[1], &"Caption", true))
	row.add_child(words)
	box.add_child(row)
	return box
