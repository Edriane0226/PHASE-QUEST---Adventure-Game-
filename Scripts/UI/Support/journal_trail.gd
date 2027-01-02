class_name JournalTrail
extends Control
## One land of the Journal, a trail drawn by hand (kit_trail) with a stop for each level. A finished level has a red
## stamp, the next one a brass pin, one not reached yet a dashed ring. A stop is a real button, so keys and touch work
## as they do on a row; the chosen one has the highlighter's swash under its name.

const PIXEL := preload("res://Scripts/UI/Theme/pixel_ui.gd")
const FONT := preload("res://assets/fonts/InterfaceSans.tres")

## The same places as TRAILS in tools/art/pixel_v1/build_kit.lua, in art pixels.
const STOPS := {
	"gardens": [
		Vector2(52, 34),
		Vector2(176, 28),
		Vector2(200, 96),
		Vector2(84, 108),
		Vector2(46, 182),
		Vector2(176, 190)
	],
	"vale": [
		Vector2(190, 30),
		Vector2(72, 36),
		Vector2(44, 108),
		Vector2(166, 104),
		Vector2(200, 180),
		Vector2(70, 190)
	],
	"laboratory": [
		Vector2(46, 44),
		Vector2(128, 92),
		Vector2(204, 36),
		Vector2(200, 128),
		Vector2(46, 136),
		Vector2(126, 194)
	]
}
const AREA := Vector2(248, 236)
const STOP := Vector2(140, 108)
const TEXT := preload("res://Scripts/UI/Theme/text_size.gd")
var land := ""
var chosen: Button

func setup(id: String) -> Control:
	land = id
	custom_minimum_size = AREA * 2
	size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	return self

## place: 0 to 5 along the trail. state: "done", "next" or "locked".
func add_stop(place: int, words: String, state: String) -> Button:
	var stop := Button.new()
	stop.name = "Stop%d" % place
	for look in ["normal", "hover", "pressed", "disabled", "focus"]:
		stop.add_theme_stylebox_override(look, StyleBoxEmpty.new())
	stop.tooltip_text = words
	stop.position = STOPS[land][place] * 2 - Vector2(STOP.x / 2, 28)
	stop.size = STOP
	stop.disabled = state == "locked"
	stop.draw.connect(_draw_stop.bind(stop, words, state))
	for event in [stop.focus_entered, stop.focus_exited, stop.mouse_entered, stop.mouse_exited]:
		event.connect(stop.queue_redraw)
	add_child(stop)
	return stop

func choose(stop: Button) -> void:
	chosen = stop
	for child in get_children():
		child.queue_redraw()

func _draw() -> void:
	PIXEL.frame(self, "kit_trail", land, Rect2(Vector2.ZERO, AREA * 2))

func _draw_stop(stop: Button, words: String, state: String) -> void:
	PIXEL.frame(stop, "kit_stop", state, Rect2(STOP.x / 2 - 28, 0, 56, 56))
	if state == "locked":
		return
	var px := TEXT.of(TEXT.SMALL)
	var tall := px + 4 # from one line of a name to the next
	# The name, on at most two lines, on a slip of paper so the drawing never runs through it.
	var lines: Array[String] = [""]
	for word in words.trim_prefix("The ").split(" "):
		var longer := (lines[-1] + " " + word).strip_edges()
		if FONT.get_string_size(longer, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x <= STOP.x - 6 or lines[-1].is_empty():
			lines[-1] = longer
		else:
			lines.append(word)
	for i in mini(2, lines.size()):
		var wide := FONT.get_string_size(lines[i], HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
		var at := Vector2((STOP.x - wide) / 2, 58 + i * tall)
		stop.draw_rect(
			Rect2(at - Vector2(4, 0), Vector2(wide + 8, tall)),
			Color("fff0a3") if stop == chosen else Color("e9e7db")
		)
		stop.draw_string(
			FONT,
			at + Vector2(0, px - 1),
			lines[i],
			HORIZONTAL_ALIGNMENT_LEFT,
			-1,
			px,
			Color("9c3f16") if stop == chosen else PIXEL.SEPIA
		)
	if stop.has_focus() or stop.is_hovered():
		stop.draw_rect(Rect2(1, 1, STOP.x - 2, STOP.y + 1), Color("2c5aa8"), false, 2)
