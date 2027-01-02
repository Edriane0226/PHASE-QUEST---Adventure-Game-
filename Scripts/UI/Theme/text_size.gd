class_name TextSize
extends RefCounted
## The text sizes of the whole game, on a screen 720 high. Nothing a player reads is smaller than SMALL.
## Text that does not fit wraps, then its box grows or scrolls. It never shrinks.
## Large text (Settings) makes every size about 15% bigger. Words that are drawn ask of() for their size; a label or a
## button gets its size from apply(), and changes with the setting while it is on the screen (ui_theme.gd).
const SMALL := 20 # names of buttons, the story goal
const TAG := 22 # what a tap on an object does
const BODY := 24 # what people say, think and read
const TASK := 28
const HEADING := 30

## Words that stand in the world. The world is shown at twice its size, so this reads as BODY.
const WORLD := 12

const LARGE := 1.15

## The setting belongs to the phone, not to an adventure, so it has its own small file and a new game keeps it.
const PATH := "user://text.cfg"
const GROUP := "sized_text"
const POINTS := "text_points"
static var large := false

## How much bigger text is now, for the boxes around it.
static func grow() -> float:
	return LARGE if large else 1.0

static func of(points: float) -> int:
	return roundi(points * grow())

static func apply(view: Control, points: int) -> void:
	view.set_meta(POINTS, points)
	view.add_to_group(GROUP)
	refresh(view)

static func refresh(view: Control) -> void:
	var px := of(view.get_meta(POINTS))
	# Each override shapes the text again, so only a new size is set.
	if not view.has_theme_font_size_override("font_size") or view.get_theme_font_size("font_size") != px:
		view.add_theme_font_size_override("font_size", px)

static func read() -> void:
	var file := ConfigFile.new()
	large = file.load(PATH) == OK and bool(file.get_value("text", "large", false))

static func write() -> bool:
	var file := ConfigFile.new()
	file.set_value("text", "large", large)
	return file.save(PATH) == OK
