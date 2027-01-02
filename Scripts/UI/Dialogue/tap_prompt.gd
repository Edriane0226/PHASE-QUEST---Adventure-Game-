class_name TapPrompt
extends Button
## "Click to Continue": the quiet line at the bottom of a story picture in place of Skip and Next. Small words that
## breathe, between two thin lines, with a gold diamond that bobs under them. The screen around it goes on as well (its
## owner listens for the tap); this stays a real button, so the keyboard, a gamepad and the checks can press it. Reduced
## Effects holds it still.

const FONT := preload("res://assets/fonts/InterfaceSans.tres")

const TEXT := preload("res://Scripts/UI/Theme/text_size.gd")

const PALE := Color("fcfdf5")
const GOLD := Color("f5b23c")
const INK := Color("08183f")
const RUST := Color("9c3f16")

## Half widths of the diamond's rows, in art pixels.
const DIAMOND := [0, 1, 2, 3, 2, 1, 0]

## Nothing goes on in the first moment of a page, so a double tap turns one page.
const GUARD := 250
const APPEAR := 0.5
var on_paper := false
var reduced := false
var _time := 0.0
var _since := 0
var _step := -1

static func words() -> String:
	return "Tap to Continue" if OS.has_feature("android") \
			or DisplayServer.is_touchscreen_available() else "Click to Continue"

func _init(paper := false) -> void:
	on_paper = paper
	flat = true
	focus_mode = Control.FOCUS_ALL
	for state in ["normal", "hover", "pressed", "disabled", "focus", "hover_pressed"]:
		add_theme_stylebox_override(state, StyleBoxEmpty.new())
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	custom_minimum_size = Vector2(300, 48)
	accessibility_name = "Continue"
	restart()

## A new page: the prompt fades in again.
func restart() -> void:
	_time = 0.0
	_since = Time.get_ticks_msec()
	queue_redraw()

## True for a press of the left button (a touch arrives as one too) on a page that has been up for a moment.
func takes(event: InputEvent) -> bool:
	return event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed \
			and Time.get_ticks_msec() - _since >= GUARD

func _process(delta: float) -> void:
	if not is_visible_in_tree() or reduced:
		return
	_time += delta
	# Drawn again ten times a second at most: the diamond moves by whole art pixels.
	if int(_time * 10.0) != _step:
		_step = int(_time * 10.0)
		queue_redraw()

func _draw() -> void:
	var line := words()
	var font_size := TEXT.of(TEXT.SMALL)
	var shown := 1.0 if reduced else clampf(_time / APPEAR, 0.0, 1.0) * (0.78 + 0.22 * cos(_time * 2.6))
	var ink := Color(INK if on_paper else PALE, shown)
	var mark := Color(RUST if on_paper else GOLD, clampf(shown * 1.3, 0.0, 1.0))
	var width := FONT.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var middle := Vector2(roundf(size.x / 2.0), 20.0)
	draw_string(FONT, Vector2(middle.x - width / 2.0, middle.y), line, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, ink)
	for side: float in [-1.0, 1.0]:
		# A line that thins out away from the words, in three pieces.
		for piece in 3:
			var from := middle.x + side * (width / 2.0 + 14.0 + piece * 14.0)
			draw_rect(
				Rect2(minf(from, from + side * 14.0), middle.y - 7.0, 14.0, 2.0),
				Color(ink, shown * (0.7 - piece * 0.24))
			)
	var bob: float = 0.0 if reduced else [0.0, 2.0, 4.0, 2.0][int(_time * 5.0) % 4]
	for row in DIAMOND.size():
		var half: float = DIAMOND[row]
		draw_rect(Rect2(middle.x - half * 2.0 - 1.0, middle.y + 8.0 + bob + row * 2.0, half * 4.0 + 2.0, 2.0), mark)
