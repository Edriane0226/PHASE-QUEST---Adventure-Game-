class_name WaterMolecules
extends Node2D
## Magnified model of water's particles. One oxygen and two hydrogen atoms stay bonded in every state; only how the
## molecules are arranged and how fast they move changes.
##   solid:  close together in rows, vibrating in place
##   liquid: close together, sliding past each other
##   gas:    far apart, moving fast
## show(from, to, progress, heat) draws one of the four changes part way; show_state(state) draws one state at rest.
## Beside the model: an arrow for heat (into the model for "Heat in", out of it for "Heat out": the direction carries
## the meaning, not the colour alone) and a speed bar that rises and falls with heat.
## Reduced Effects (reduced = true) stops the motion: a still of the same arrangement.
## liquid_fraction and change_name are kept for the melting lesson in map_lesson_scenario.gd.

const FONT = preload("res://assets/fonts/InterfaceSans.tres")
const PIXEL = preload("res://Scripts/UI/Theme/pixel_ui.gd")

## The molecule is the puzzles' pixel sprite (pz_mol_l, 26 pixels, 8 turns 45 degrees apart), drawn at a whole number
## of screen pixels to each art pixel.
const MOLECULE_SHEET := "pz_mol_l"
const MOLECULE_CELL := 26.0
const MOLECULE_WIDE := 30.0
const MOLECULE_COUNT := 9
const RADIUS := 83.0

## The four changes of the Grade 6 competency: the state before, the state after, and where the heat goes.
const CHANGES := {
	"melting": {"from": "solid", "to": "liquid", "heat": "in", "name": "Melting"},
	"freezing": {"from": "liquid", "to": "solid", "heat": "out", "name": "Freezing"},
	"evaporation": {"from": "liquid", "to": "gas", "heat": "in", "name": "Evaporation"},
	"condensation": {"from": "gas", "to": "liquid", "heat": "out", "name": "Condensation"},
}
const STATE_LINES := {
	"solid": "Solid: close together, vibrating in place",
	"liquid": "Liquid: close together, sliding past each other",
	"gas": "Gas: far apart, moving fast",
}

## How fast the particles move in each state, 0 to 1, for the speed bar.
const SPEED := {"solid": 0.2, "liquid": 0.5, "gas": 0.95}
const HEAT_IN := Color("e0604a")
const HEAT_OUT := Color("5aa8e0")
var from_state := "solid"
var to_state := "solid"

## 0: the arrangement of from_state; 1: that of to_state.
var progress := 0.0

## "in", "out" or "" (no arrow).
var heat := ""
var change_name := ""
var reduced := false
var clock := 0.0

## The melting lesson's control: 0 is ice, 1 is liquid water.
var liquid_fraction: float:
	get:
		return progress if from_state == "solid" and to_state == "liquid" else 0.0
	set(value):
		from_state = "solid"
		to_state = "liquid"
		heat = "in"
		progress = clampf(value, 0.0, 1.0)
		if change_name.is_empty():
			change_name = "Melting"

func _ready() -> void:
	# Pixel art stays sharp, even inside a card that filters smoothly.
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

func _process(delta: float) -> void:
	if not reduced:
		clock += delta
	queue_redraw()

## One of CHANGES, part way through (0 to 1).
func show_change(change: String, amount: float) -> void:
	var row: Dictionary = CHANGES.get(change, {})
	if row.is_empty():
		return
	from_state = row.from
	to_state = row.to
	heat = row.heat
	change_name = row.name
	progress = clampf(amount, 0.0, 1.0)
	queue_redraw()

## One state at rest, with no heat arrow.
func show_state(state: String) -> void:
	if not SPEED.has(state):
		return
	from_state = state
	to_state = state
	heat = ""
	change_name = ""
	progress = 0.0
	queue_redraw()

static func state_position(state: String, index: int, time: float) -> Vector2:
	match state:
		"solid":
			var fixed := Vector2((index % 3 - 1) * 38, (index / 3 - 1) * 34)
			return fixed + Vector2(sin(time * 10 + index), cos(time * 11 + index)) * 1.3
		"liquid":
			# Close together: they wander round one another, never far from the middle.
			var angle := float(index) * TAU / 9.0 + time * (0.35 + float(index % 3) * 0.07)
			if index == 4:
				return Vector2(sin(time * 0.8) * 15, cos(time * 0.9) * 14)
			return Vector2(cos(angle) * 50, sin(angle) * 44)
		"gas":
			# Far apart and fast: each crosses the whole space on its own path.
			var speed_x := 1.7 + float(index % 4) * 0.37
			var speed_y := 1.3 + float(index % 3) * 0.41
			return Vector2(sin(time * speed_x + index * 1.9) * 66, cos(time * speed_y + index * 2.7) * 62)
	return Vector2.ZERO

func molecule_position(index: int) -> Vector2:
	return state_position(from_state, index, clock).lerp(state_position(to_state, index, clock), progress)

func speed() -> float:
	return lerpf(SPEED.get(from_state, 0.2), SPEED.get(to_state, 0.2), progress)

func _draw() -> void:
	draw_circle(Vector2.ZERO, RADIUS, Color(0.035, 0.09, 0.13, 0.85))
	draw_arc(Vector2.ZERO, RADIUS, 0, TAU, 80, Color("b5e8f4"), 2, true)
	_text("WATER MOLECULES · H₂O", -RADIUS - 27, 16)
	var sheet := PIXEL.sheet(MOLECULE_SHEET)
	var screen := maxf(0.01, get_global_transform_with_canvas().get_scale().x)
	var extent := Vector2.ONE * MOLECULE_CELL * maxf(1.0, roundf(MOLECULE_WIDE * screen / MOLECULE_CELL)) / screen
	for i in range(MOLECULE_COUNT):
		var at := molecule_position(i)
		var spin := 0.0 if from_state == "solid" and to_state == "solid" else sin(clock * 0.6 + i) * (0.4 + speed())
		if sheet.texture != null:
			draw_texture_rect_region(
				sheet.texture,
				Rect2(at - extent / 2, extent),
				PIXEL.region(MOLECULE_SHEET, "r%d" % posmod(roundi(spin / (PI / 4)), 8))
			)
			continue
		var hydrogen_a := at + Vector2(-11, 8).rotated(spin)
		var hydrogen_b := at + Vector2(11, 8).rotated(spin)
		draw_line(at, hydrogen_a, Color("d5e7ee"), 3, true)
		draw_line(at, hydrogen_b, Color("d5e7ee"), 3, true)
		draw_circle(at, 7, Color("df706c"))
		draw_circle(at + Vector2(-2, -2), 2, Color("ffd3bf"))
		draw_circle(hydrogen_a, 4, Color("f1f9fc"))
		draw_circle(hydrogen_b, 4, Color("f1f9fc"))
	_draw_speed(Vector2(-RADIUS - 34, 0))
	if not heat.is_empty():
		_draw_heat(Vector2(RADIUS + 34, 0))
	var line: String = STATE_LINES.get(to_state if progress >= 0.95 else from_state, "")
	if from_state != to_state and progress > 0.05 and progress < 0.95:
		line = change_name + ": the arrangement changes"
	_text(line, RADIUS + 24, 15)
	_text("Red: oxygen · White: hydrogen", RADIUS + 46, 12)
	_text("Same molecules · Model, not actual size", RADIUS + 65, 12)

## The speed bar: an outlined column whose fill rises with the particles' speed.
func _draw_speed(at: Vector2) -> void:
	var box := Rect2(at + Vector2(-9, -55), Vector2(18, 110))
	draw_rect(box, Color("172b3b"))
	var fill := box.size.y * speed()
	draw_rect(Rect2(box.position.x + 3, box.end.y - fill, box.size.x - 6, fill), Color("f0d27a"))
	draw_rect(box, Color("d5e7ee"), false, 2)
	_text("Speed", box.end.y + 18, 12, at.x)

## The heat arrow: pointing at the model for heat in, away from it for heat out.
func _draw_heat(at: Vector2) -> void:
	var colour := HEAT_IN if heat == "in" else HEAT_OUT
	var tip := at + Vector2(-16, 0) if heat == "in" else at + Vector2(16, 0)
	var tail := at + Vector2(16, 0) if heat == "in" else at + Vector2(-16, 0)
	var back := (tail - tip).normalized()
	draw_line(tail, tip + back * 8, colour, 6)
	draw_colored_polygon(
		PackedVector2Array([tip, tip + back * 12 + Vector2(0, 10), tip + back * 12 - Vector2(0, 10)]),
		colour
	)
	_text("Heat in" if heat == "in" else "Heat out", at.y + 30, 13, at.x)

func _text(value: String, y: float, font_size: int, x := 0.0) -> void:
	var width := FONT.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	draw_string_outline(
		FONT,
		Vector2(x - width / 2, y),
		value,
		HORIZONTAL_ALIGNMENT_LEFT,
		-1,
		font_size,
		4,
		Color("182b36")
	)
	draw_string(FONT, Vector2(x - width / 2, y), value, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Color.WHITE)
