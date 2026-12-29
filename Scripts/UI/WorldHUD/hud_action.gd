class_name HUDAction
extends Button
## One round HUD button: its picture, its state and its touch shape. It sends a signal; world_input.gd decides what
## happens.

const FONT = preload("res://assets/fonts/InterfaceSans.tres")
const PIXEL = preload("res://Scripts/UI/Theme/pixel_ui.gd")

var caption := ""
var glyph: Texture2D
var tint := Color("536a45")

## "circle" is a brass dial, "stick" the Fire stick, "object" a thing with its name under it (the Journal, the Guides and
## the stopwatch, named by "object"), "tag" a luggage tag with words, "none" only a place to tap.
var shape := "circle"
var object := ""
var locked := false
var selected := false
var reduced := false
var visual_override := ""

## The device mode this button stands for (thermal, cryo, lens). Selected, its rim takes the mode's colour. Set by
## world_hud.gd.
var mode := ""

## The big dial in the middle always wears the chosen mode's rim.
var wears_mode := false
var label_size := 14

## Shape "stick" (the Fire stick): the push, 0 to 1 of the reach; where firing starts; the reach as a share of the
## width. Set by world_hud.gd.
var stick := Vector2.ZERO
var fire_at := 0.6
var reach := 0.42

func _ready() -> void:
	for key in ["normal", "hover", "pressed", "disabled", "focus"]:
		add_theme_stylebox_override(key, StyleBoxEmpty.new())
	focus_mode = Control.FOCUS_ALL
	for event in [mouse_entered, mouse_exited, button_down, button_up, focus_entered, focus_exited]:
		event.connect(queue_redraw)
	resized.connect(queue_redraw)

func state_name() -> String:
	if not visual_override.is_empty():
		return visual_override
	if disabled:
		return "disabled"
	if locked:
		return "locked"
	if is_pressed():
		return "pressed"
	if has_focus():
		return "focus"
	if is_hovered():
		return "hovered"
	return "selected" if selected else "idle"

func _has_point(at: Vector2) -> bool:
	var p := (at - size / 2) / (size / 2)
	if shape in ["circle", "stick"]:
		return p.length_squared() <= 1
	return Rect2(Vector2.ZERO, size).has_point(at)

## Every state is a frame of the pixel kit drawn at 2x. The states differ in shape as well as colour: pressed reverses
## the light edge, disabled is grey with a broken rim, focus adds a light inner ring, selected takes the mode's rim and
## a tick.
func _draw() -> void:
	if shape == "none":
		return
	var state := state_name()
	var center := size / 2
	var tag := _art_state(state)
	if shape == "stick":
		_draw_stick(state, center)
		return
	var box := Rect2(Vector2.ZERO, size)
	if shape == "object":
		PIXEL.frame(
			self,
			"kit_objects",
			object + "_" + (tag if tag in ["normal", "pressed", "disabled", "focus"] else "normal"),
			Rect2(0, 0, size.x, size.x),
			Color.WHITE,
			2.0 if absf(size.x / 32.0 - 2.0) < .08 else size.x / 32.0
		)
		_caption(size.y - 3)
		return
	if shape == "tag":
		PIXEL.nine(self, "kit_tag", tag if tag in ["normal", "pressed", "disabled", "focus"] else "normal", box)
		PIXEL.frame(self, "kit_eyelet", "idle", Rect2(10, center.y - 9, 18, 18))
		var room := size.x - 46.0
		var words := FONT.get_string_size(caption, HORIZONTAL_ALIGNMENT_LEFT, -1, label_size).x
		var base := center.y + (
			FONT.get_ascent(label_size) - FONT.get_descent(label_size)
		) / 2 + (2.0 if state == "pressed" else 0.0)
		draw_string(
			FONT,
			Vector2(32 + maxf(0, (room - words) / 2), base).round(),
			caption,
			HORIZONTAL_ALIGNMENT_LEFT,
			room,
			label_size,
			Color("454b57") if state == "disabled" else PIXEL.SEPIA
		)
		return
	PIXEL.frame(self, _round_group(), tag, box)
	var icon: Texture2D = PIXEL.kit_icon("lock") if locked or state == "locked" else glyph
	if icon:
		var k := PIXEL.icon_scale(34.0, minf(size.x, size.y))
		var side := 24.0 * k
		var at := Vector2(center.x - side / 2, center.y - side / 2 - (2 * k if not caption.is_empty() else 0.0)).round()
		if state == "pressed":
			at.y += k
		draw_texture_rect(
			icon,
			Rect2(at, Vector2.ONE * side),
			false,
			Color(1, 1, 1, .55 if state == "disabled" else 1.0)
		)
	if not caption.is_empty():
		_caption(size.y - 1)
	_draw_selected_mark()

## The frame for a state: a selected mode button wears its mode's rim; hover shows as focus.
func _art_state(state: String) -> String:
	match state:
		"disabled", "locked":
			return "disabled"
		"pressed":
			return "pressed"
		"focus", "hovered":
			return "focus"
	if (selected or wears_mode) and not mode.is_empty():
		return mode
	return "normal"

## The round sheet nearest this button's size at 2x.
func _round_group() -> String:
	return "kit_dial_%d" % PIXEL.sized("kit_dial", minf(size.x, size.y))

func _caption(baseline: float) -> void:
	var width := FONT.get_string_size(caption, HORIZONTAL_ALIGNMENT_LEFT, -1, label_size).x
	var at := Vector2(roundf(size.x / 2 - width / 2), baseline)
	draw_string_outline(FONT, at, caption, HORIZONTAL_ALIGNMENT_LEFT, -1, label_size, 5, PIXEL.SEPIA)
	draw_string(FONT, at, caption, HORIZONTAL_ALIGNMENT_LEFT, -1, label_size, PIXEL.CREAM)

## The Fire stick: the big round base, a dashed ring where firing starts, and a knob that follows the thumb. Inside the
## ring the knob is plain (looking); past it the knob is pressed and the ring turns solid (firing). Shape and fill both
## change, never colour alone.
func _draw_stick(state: String, center: Vector2) -> void:
	var cells := PIXEL.sized("kit_dial", size.x)
	var k := PIXEL.fit(Vector2.ONE * cells, size)
	var rad := cells * .5 * k
	# Drawn inside the base, so a full push never leaves the screen: the finger may travel further than the knob.
	var span := rad * .52
	var firing := stick.length() >= fire_at and state != "disabled"
	PIXEL.frame(
		self,
		"kit_dial_%d" % cells,
		"disabled" if state == "disabled" else ("pressed" if firing else "normal"),
		Rect2(Vector2.ZERO, size)
	)
	var ring := span * fire_at
	var light: Color = Color("fff0a3") if firing else Color("b4f5e3")
	# The ring in art pixels: solid when firing, every other step when only looking.
	var steps := maxi(12, int(TAU * ring / k))
	for i in steps:
		if not firing and (i * 16 / steps) % 2 == 1:
			continue
		var p := (center + Vector2.from_angle(i * TAU / steps) * ring) / k
		draw_rect(Rect2(p.floor() * k, Vector2.ONE * k), light)
	var knob := ((center + stick * span) / k).round() * k
	var ball := PIXEL.sized("kit_knob", cells * .56 * PIXEL.SCALE)
	var r := ball * .5 * k
	PIXEL.frame(
		self,
		"kit_knob_%d" % ball,
		"pressed" if firing else "normal",
		Rect2(knob - Vector2.ONE * r, Vector2.ONE * r * 2)
	)
	if glyph:
		var side := 24.0 * PIXEL.icon_scale(26.0, ball * k)
		draw_texture_rect(
			glyph,
			Rect2(knob - Vector2.ONE * side / 2, Vector2.ONE * side),
			false,
			Color(1, 1, 1, .55 if state == "disabled" else 1.0)
		)
	if stick.is_zero_approx() and not caption.is_empty():
		_caption(size.y - 1)

func _draw_selected_mark() -> void:
	if not selected:
		return
	# A dark tick in a light square, top right: selection does not rest on the rim colour alone.
	var k := 2.0
	var at := (Vector2(size.x * .78, size.y * .18) / k).round() * k - Vector2(2, 2) * k
	draw_rect(Rect2(at - Vector2.ONE * k, Vector2(6, 6) * k), PIXEL.INK)
	draw_rect(Rect2(at, Vector2(4, 4) * k), PIXEL.TEXT)
	for p in [Vector2(0, 1), Vector2(1, 2), Vector2(2, 1), Vector2(3, 0)]:
		draw_rect(Rect2(at + p * k, Vector2.ONE * k), PIXEL.INK)
