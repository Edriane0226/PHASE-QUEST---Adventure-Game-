class_name HUDPrompt
extends Control
## The words above the object the explorer can use now: what a tap on it will do. The
## words can be tapped too. The label is dark canvas, so it is never taken for the explorer's own thoughts, which are light.
## world_hud.gd sizes and places it; it is drawn again only when its words change.

const FONT = preload("res://assets/fonts/InterfaceSans.tres")
const PIXEL = preload("res://Scripts/UI/Theme/pixel_ui.gd")

const PAD := 16.0
var caption := ""
var enabled := true
var label_size := 16

## Where the arrow head stands along the edge, and whether the object is under the words (or over them).
var tip := 0.0
var under := true
var pressed := false

func write(words: String, can_use: bool, px: int) -> void:
	if words == caption and can_use == enabled and px == label_size:
		return
	caption = words
	enabled = can_use
	label_size = px
	queue_redraw()

## Points the arrow head at the object, given from this label's own corner.
func aim(at: Vector2) -> void:
	var along := roundf(clampf(at.x, 16, maxf(16, size.x - 16)) / 2) * 2
	var below := at.y > size.y / 2
	if along != tip or below != under:
		tip = along
		under = below
		queue_redraw()

func press(on: bool) -> void:
	if on != pressed:
		pressed = on
		queue_redraw()

func extent(widest: float) -> Vector2:
	var words := FONT.get_string_size(caption, HORIZONTAL_ALIGNMENT_LEFT, -1, label_size).x
	return Vector2(minf(widest, ceilf((words + PAD * 2) / 2) * 2), ceilf((FONT.get_height(label_size) + 16) / 2) * 2)

func _draw() -> void:
	var box := Rect2(Vector2.ZERO, size)
	PIXEL.nine(self, "kit_canvas", "idle", box)
	# A small arrow head towards the object.
	for n in 3:
		draw_rect(
			Rect2(Vector2(tip - 6 + n * 2, size.y + n * 2 if under else -2.0 - n * 2), Vector2(12 - n * 4, 2)),
			PIXEL.SEPIA
		)
	var base := size.y / 2 + (FONT.get_ascent(label_size) - FONT.get_descent(label_size)) / 2
	draw_string(
		FONT,
		Vector2(PAD, base).round(),
		caption,
		HORIZONTAL_ALIGNMENT_CENTER,
		size.x - PAD * 2,
		label_size,
		Color("ffd95c") if pressed else PIXEL.CREAM if enabled else Color("9fb4c4")
	)
