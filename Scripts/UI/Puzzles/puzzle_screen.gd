class_name PuzzleScreen
extends Control
## The shared full-screen puzzle for Zone 3: puzzles are played on a screen of their own, by touch, mouse, keyboard or
## gamepad. This script holds what every puzzle needs: the safe area, the header with Help and Close, the speaker's
## bubble, sounds made in code, small flying dots and Reduced Effects. The puzzle itself extends it (particle_board.gd)
## and draws in paint(). To keep the puzzles lively, the screen fades in, slow motes drift behind the puzzle, a ring
## answers every touch, a wrong move gives a small shake, a cleared round a burst of gold and a solved puzzle a bigger
## one with a soft glow. They hang on the sounds the puzzles already play (feel()), so every puzzle gets them, and all
## of them stop with Reduced Effects. The sounds are files in the style of the game's other effects, and they follow the
## Sound effects setting. The screens draw pixel art from the interface kit (pixel_ui.gd, built by
## tools/art/pixel_v1/build_puzzle_kit.lua and build_interface.lua) at a whole-number scale, 2x at 720 high, the same
## pixel size as the rest of the interface: the header bar, the Help and Close buttons, the bubble, the answer buttons
## and the water molecule. Text stays in the lesson font. One finger at a time: the first touch arrives as the emulated
## mouse, so one path serves touch and mouse.

const FONT := preload("res://assets/fonts/InterfaceSans.tres")
const WATER_MODEL := preload("res://Scripts/UI/Science/water_molecules.gd")
const PIXEL := preload("res://Scripts/UI/Theme/pixel_ui.gd")

## The sizes of the words, from text_size.gd: labels, what people say, and titles.
const TEXT := preload("res://Scripts/UI/Theme/text_size.gd")
const SMALL: int = TEXT.SMALL
const BODY: int = TEXT.BODY
const TASK: int = TEXT.TASK

signal closed
signal solved
const BACK := Color("0a1c38")
const BAR := Color("1b5c7a")
const INK := Color("dcefff")

## Text on paper, kraft and gold (the bubble, the buttons, the answers), and the title on the leather bar.
const DARK := Color("08183f")
const CREAM := Color("e9e7db")
const GOLD := Color("f0d27a")
const TARGET := 48.0
const RATE := 22050
const SOUND_DIR := "res://assets/audio/Sfx/adv07/puzzle/"
const SOUND_DB := -10.0
const MOTES := 26
const OPEN_TIME := 0.25 # seconds the screen takes to fade in
const SHAKE_TIME := 0.25
var reduced := false
var heading := ""
var progress_text := ""
var speaker := "Aster"
var line := ""
var time := 0.0

## 1 at 720 high, less on a small screen.
var unit := 1.0
var safe := Rect2()
var header := Rect2()
var help_at := Rect2()
var close_at := Rect2()
var dots: Array[Dictionary] = []
var cheers: Array[Dictionary] = []
var answer_boxes: Array[Rect2] = []

## True after a key or the gamepad, until the next press: the focus is drawn only then.
var keys_used := false
var _voices: Array[AudioStreamPlayer] = []
var _sounds: Dictionary = {}
var _next_voice := 0
var _closing := false

## Liveliness (see the top): 0 to 1 while the screen fades in; motes behind the puzzle; rings where it was touched; the
## shake left after a wrong move and the offset it gives this frame; the glow after a solve and its colour.
var opening := 1.0
var motes: Array[Dictionary] = []
var touch_rings: Array[Dictionary] = []
var shake := 0.0
var shake_offset := Vector2.ZERO
var solve_glow := 0.0
var solve_glow_colour := Color("f0d27a")

## The order the answers of the open question are shown in: answer_order[place] is the answer's index in the puzzle's
## ANSWERS, where the right answer is listed first. shuffle_answers() deals a new order each time a question is asked,
## so the right answer is not always in the same place. Empty: the listed order.
var answer_order: Array[int] = []

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	mouse_filter = Control.MOUSE_FILTER_STOP
	focus_mode = Control.FOCUS_ALL
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for i in 10:
		var voice := AudioStreamPlayer.new()
		voice.volume_db = -8.0
		add_child(voice)
		_voices.append(voice)
	resized.connect(_fit)
	hide()

## Shows the puzzle screen and takes the focus.
func open_screen(reduced_effects: bool) -> void:
	reduced = reduced_effects
	add_to_group("teaching_modal")
	show()
	_fit()
	grab_focus.call_deferred()
	opening = 1.0 if reduced else 0.0
	shake = 0.0
	solve_glow = 0.0
	touch_rings.clear()
	_seed_motes()
	sound("open")

## The motes: small, slow, half warm and half cold, rising and swaying behind the puzzle.
func _seed_motes() -> void:
	motes.clear()
	if reduced:
		return
	for i in MOTES:
		motes.append({"at": Vector2(randf(), randf()), "rise": randf_range(0.008, 0.025), "sway": randf_range(0.0, TAU),
			"size": randf_range(1.5, 3.5), "warm": i % 2 == 0})

## Hides the puzzle screen at once.
func close_screen() -> void:
	if is_in_group("teaching_modal"):
		remove_from_group("teaching_modal")
	hide()

func say(words: String) -> void:
	line = words

# ---------------------------------------------------------------- for the puzzle to fill in

## Places everything inside "safe", under the header.
func layout() -> void:
	pass

## Draws the puzzle. The base class calls it inside _draw.
func paint() -> void:
	pass

## Moves the puzzle's own animation on. Called every frame by the base class.
func step(_delta: float) -> void:
	pass

## Shows how the puzzle is played.
func help() -> void:
	pass

func press(_at: Vector2, _finger: bool) -> void:
	pass

## A finger or the mouse moves while held down.
func drag(_at: Vector2) -> void:
	pass

func release(_at: Vector2) -> void:
	pass

## A focus step from the arrows or the stick.
func move_focus(_by: Vector2i) -> void:
	pass

## The accept key or gamepad button: uses what is chosen.
func accept() -> void:
	pass

# ---------------------------------------------------------------- frame and input

func _fit() -> void:
	safe = Rect2(Vector2.ZERO, size).grow(-8)
	if OS.has_feature("android"):
		var display := DisplayServer.get_display_safe_area()
		var inverse := get_viewport().get_screen_transform().affine_inverse()
		var from := inverse * Vector2(display.position)
		safe = safe.intersection(Rect2(from, inverse * Vector2(display.end) - from))
	unit = clampf(minf(safe.size.y / 704.0, safe.size.x / 1264.0), 0.5, 2.0)
	header = Rect2(safe.position, Vector2(safe.size.x, maxf(TARGET, 56 * unit)))
	var button := Vector2(header.size.y, header.size.y)
	close_at = Rect2(Vector2(header.end.x - button.x, header.position.y), button)
	help_at = Rect2(close_at.position - Vector2(button.x + 8, 0), button)
	layout()
	queue_redraw()

func _process(delta: float) -> void:
	if not visible:
		return
	time += delta
	opening = minf(1.0, opening + delta / OPEN_TIME)
	modulate.a = opening
	for mote in motes:
		mote.at.y -= mote.rise * delta
		if mote.at.y < -0.02:
			mote.at = Vector2(randf(), 1.02)
	for ring in touch_rings:
		ring.age += delta
	touch_rings = touch_rings.filter(func(ring): return ring.age < 0.35)
	shake = maxf(0.0, shake - delta)
	shake_offset = Vector2(
		sin(time * 70.0),
		cos(time * 53.0)
	) * 5.0 * unit * shake / SHAKE_TIME if shake > 0.0 else Vector2.ZERO
	solve_glow = maxf(0.0, solve_glow - delta * 0.8)
	for dot in dots:
		dot.life -= delta
		dot.speed.y += dot.fall * delta
		dot.at += dot.speed * delta
	dots = dots.filter(func(dot): return dot.life > 0)
	for shout in cheers:
		shout.age += delta
	cheers = cheers.filter(func(shout): return shout.age < 1.0)
	step(delta)
	queue_redraw()

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), BACK)
	_paint_motes()
	draw_set_transform(shake_offset)
	paint_header()
	paint()
	# The dots are square, in whole art pixels, like the art they burst from.
	var bit := art_scale()
	for dot in dots:
		var side := maxf(bit, roundf(dot.size * 2.0 * clampf(dot.life * 4, 0.2, 1.0) / bit) * bit)
		draw_rect(Rect2((dot.at - Vector2(side, side) / 2).snapped(Vector2(bit, bit)), Vector2(side, side)), dot.colour)
	draw_set_transform(Vector2.ZERO)
	for ring in touch_rings:
		var t: float = ring.age / 0.35
		draw_arc(ring.at, (10.0 + 26.0 * t) * unit, 0.0, TAU, 24, Color(INK, 0.5 * (1.0 - t)), 2.0 * unit)
	if solve_glow > 0.0:
		draw_rect(Rect2(Vector2.ZERO, size), Color(solve_glow_colour, 0.18 * solve_glow))

## Behind everything: a warm mote is a faint gold, a cold one a faint ice blue, each swaying as it rises.
func _paint_motes() -> void:
	for mote in motes:
		var at := Vector2((mote.at.x + 0.012 * sin(time * 0.7 + mote.sway)) * size.x, mote.at.y * size.y)
		draw_circle(at, mote.size * unit, Color("f0b86a", 0.16) if mote.warm else Color("9fd8f0", 0.16))

## The title bar. A puzzle whose pieces fly in from above paints it again over them.
func paint_header() -> void:
	var k := art_scale()
	draw_rect(Rect2(Vector2.ZERO, Vector2(size.x, header.end.y)), BAR)
	# The leather flap of the kit bag: only its stitched lower edge shows.
	nine("kit_canvas", "idle", Rect2(Vector2(-6 * k, -6 * k), Vector2(size.x + 12 * k, header.end.y + 10 * k)), k)
	var middle := header.get_center().y
	text(heading, Vector2(header.position.x + 8, middle), TASK, CREAM, HORIZONTAL_ALIGNMENT_LEFT)
	# In the middle, or further right when the title reaches that far.
	var title_end := header.position.x + 8 + FONT.get_string_size(heading, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size(TASK)).x
	var half := FONT.get_string_size(progress_text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size(BODY)).x / 2
	text(progress_text, Vector2(maxf(size.x / 2, title_end + 24 * unit + half), middle), BODY, GOLD)
	for pair in [[help_at, "?"], [close_at, "X"]]:
		var box: Rect2 = pair[0].grow(-3)
		nine("kit_plate", "normal", box, k)
		text(pair[1], box.get_center(), TASK, DARK)

## The scale the art is drawn at: whole pixels, 2 at 720 high, like the rest of the interface.
func art_scale() -> float:
	return maxf(1.0, roundf(2.0 * unit))

## A 9-slice frame at the art scale. pixel_ui.gd's nine() sets its own transform and clears it after, so the small
## shake of a wrong move is put back here.
func nine(group: String, tag: String, box: Rect2, scale := 0.0) -> void:
	PIXEL.nine(self, group, tag, Rect2(box.position + shake_offset, box.size), scale if scale > 0.0 else art_scale())
	draw_set_transform(shake_offset)

## A straight bar along a row or a column, in whole art pixels: "wide" art pixels across, its ends squared off half
## a width past the two points, so bars that meet at a corner join cleanly.
func pixel_bar(from: Vector2, to: Vector2, wide: float, colour: Color) -> void:
	var k := art_scale()
	var half := Vector2(wide, wide) * k / 2
	var a := (from.min(to) - half).snapped(Vector2(k, k))
	var b := (from.max(to) + half).snapped(Vector2(k, k))
	draw_rect(Rect2(a, b - a), colour)

## An arrow along a row or a column in whole art pixels: a shaft "thick" art pixels wide and a stepped head, with a
## one-pixel dark outline.
func pixel_arrow(from: Vector2, to: Vector2, colour: Color, thick := 2) -> void:
	for outline in [true, false]:
		_pixel_arrow(from, to, Color("08183f") if outline else colour, thick, 1.0 if outline else 0.0)

func _pixel_arrow(from: Vector2, to: Vector2, colour: Color, thick: int, grow: float) -> void:
	var k := art_scale()
	var across := absf(to.x - from.x) >= absf(to.y - from.y)
	var run := (to - from).x if across else (to - from).y
	var length := float(roundi(absf(run) / k))
	var way := signf(run)
	var origin := from.snapped(Vector2(k, k))
	var head := thick + 2
	# Rectangles in art pixels: u along the arrow from its start, v across it.
	var block := func(u0: float, u1: float, v0: float, v1: float) -> void:
		var a := Vector2(u0 * way, v0)
		var b := Vector2(u1 * way, v1)
		var p0 := origin + (a if across else Vector2(a.y, a.x)) * k
		var p1 := origin + (b if across else Vector2(b.y, b.x)) * k
		draw_rect(Rect2(p0.min(p1), (p1 - p0).abs()), colour)
	var v0 := -float(thick / 2)
	var v1 := v0 + thick
	block.call(-grow, length - head, v0 - grow, v1 + grow)
	# The head: columns that step in by a pixel each side, from the neck to a tip as wide as the shaft.
	for i in head:
		var out := float(head - i - 1) + grow
		block.call(length - head + i, length - head + i + 1 + (grow if i == head - 1 else 0.0), v0 - out, v1 + out)

## One frame of an interface sheet, centred on a point, at the art scale times "grow" (a whole number).
## "step" picks a frame within a tag that has several (Pip's sheet), going round.
func art(group: String, tag: String, at: Vector2, grow := 1, tint := Color.WHITE, step := 0) -> void:
	var sheet := PIXEL.sheet(group)
	if sheet.texture == null:
		return
	var extent: Vector2 = sheet.cell * art_scale() * grow
	draw_texture_rect_region(
		sheet.texture,
		Rect2((at - extent / 2).round(), extent),
		PIXEL.region(group, tag, step),
		tint
	)

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		if event.pressed:
			if not reduced:
				touch_rings.append({"at": event.position, "age": 0.0})
			if close_at.has_point(event.position):
				_closing = true
				sound("tap")
			elif help_at.has_point(event.position):
				sound("tap")
				help()
			else:
				press(event.position, event.device == InputEvent.DEVICE_ID_EMULATION)
		# Closing waits for the finger to lift: closed on the press, the same touch would also press the HUD below.
		elif _closing:
			_closing = false
			if close_at.grow(12).has_point(event.position):
				closed.emit()
		else:
			release(event.position)
	elif event is InputEventMouseMotion:
		drag(event.position)
		accept_event()
	elif event.is_action_pressed("ui_cancel"):
		accept_event()
		closed.emit()
	elif event.is_action_pressed("ui_accept"):
		accept_event()
		accept()
	else:
		for pair in [
			["ui_left", Vector2i.LEFT],
			["ui_right", Vector2i.RIGHT],
			["ui_up", Vector2i.UP],
			["ui_down", Vector2i.DOWN]
		]:
			if event.is_action_pressed(pair[0], true):
				accept_event()
				move_focus(pair[1])
				return

# ---------------------------------------------------------------- drawing helpers

## A text size for this screen, never under SMALL, and bigger with Large text.
func font_size(points: float) -> int:
	return TEXT.of(maxf(SMALL, points * unit))

## One line of text, centred on "at" up and down, and across unless told otherwise.
func text(value: String, at: Vector2, points: float, colour := INK, align := HORIZONTAL_ALIGNMENT_CENTER) -> void:
	if value.is_empty():
		return
	var px := font_size(points)
	var extent := FONT.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, px)
	var x := at.x - (extent.x / 2 if align == HORIZONTAL_ALIGNMENT_CENTER else 0.0)
	draw_string(
		FONT,
		Vector2(x, at.y + (FONT.get_ascent(px) - FONT.get_descent(px)) / 2),
		value,
		HORIZONTAL_ALIGNMENT_LEFT,
		-1,
		px,
		colour
	)

## How tall the speaker's bubble must be for some words.
func bubble_height(words: String, across: float) -> float:
	return FONT.get_multiline_string_size(
		words,
		HORIZONTAL_ALIGNMENT_LEFT,
		across - 20,
		font_size(BODY)
	).y + font_size(SMALL) + 28.0

## The speaker's bubble: the name, then the words, at the top of "area".
func bubble(area: Rect2) -> void:
	if line.is_empty():
		return
	var pad := 10.0
	var box := Rect2(area.position, Vector2(area.size.x, minf(area.size.y, bubble_height(line, area.size.x))))
	nine("kit_bubble", "idle", box, art_scale())
	text(
		speaker,
		box.position + Vector2(pad, pad + font_size(SMALL) / 2.0),
		SMALL,
		Color("9c3f16"),
		HORIZONTAL_ALIGNMENT_LEFT
	)
	var px := font_size(BODY)
	draw_multiline_string(
		FONT,
		box.position + Vector2(pad, pad + font_size(SMALL) + 6 + FONT.get_ascent(px)),
		line,
		HORIZONTAL_ALIGNMENT_LEFT,
		area.size.x - pad * 2,
		px,
		-1,
		DARK
	)

## Throws a few small dots from a point. Nothing with Reduced Effects.
func splash(at: Vector2, count: int, colour: Color, strength := 1.0) -> void:
	if reduced:
		return
	for i in count:
		dots.append(
			{
				"at": at,
				"speed": Vector2.from_angle(randf_range(-PI * 0.9, -PI * 0.1)) * randf_range(60, 190) * strength * unit,
				"fall": 520.0 * unit,
				"life": randf_range(0.25, 0.55),
				"size": randf_range(2, 5) * unit,
				"colour": colour
			}
		)

## A word that jumps up over the puzzle, such as "Whee!".
func cheer(words: String, at: Vector2) -> void:
	cheers.append({"text": words, "at": at, "age": 0.0})

## Draws the short words that rise after a success.
func paint_cheers() -> void:
	for shout in cheers:
		var px := font_size(46 * (1.0 + 0.25 * sin(minf(shout.age * 6, PI))))
		var wide := FONT.get_string_size(shout.text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
		var at: Vector2 = shout.at - Vector2(wide / 2, shout.age * 46 * unit)
		draw_string_outline(FONT, at, shout.text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, 10, BACK)
		draw_string(FONT, at, shout.text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, GOLD)

func arrow(from: Vector2, to: Vector2, colour: Color, thick: float) -> void:
	var back := (from - to).normalized()
	draw_line(from, to + back * thick * 2, colour, thick)
	draw_colored_polygon(
		PackedVector2Array(
			[
				to,
				to + back * thick * 2.4 + back.orthogonal() * thick * 1.6,
				to + back * thick * 2.4 - back.orthogonal() * thick * 1.6
			]
		),
		colour
	)

## Draws one water drop.
func drop(at: Vector2, r: float, colour := Color("3fb6e8")) -> void:
	draw_colored_polygon(
		PackedVector2Array(
			[at + Vector2(0, -r * 1.5), at + Vector2(r * 0.85, -r * 0.2), at + Vector2(-r * 0.85, -r * 0.2)]
		),
		colour
	)
	draw_circle(at + Vector2(0, r * 0.2), r, colour)

## One water particle, as in water_molecules.gd: red oxygen, two white hydrogens. Drawn from pz_mol_s, _m or _l, the
## size nearest to the old one at the art scale (a bigger one at twice the scale), turned to the nearest 45 degrees.
func molecule(at: Vector2, grow: float, spin: float) -> void:
	var wide := 52.0 * grow
	var k := art_scale()
	var turn := "r%d" % posmod(roundi(spin / (PI / 4)), 8)
	var best := "pz_mol_s"
	var near := INF
	for pair in [["pz_mol_s", 14.0], ["pz_mol_m", 18.0], ["pz_mol_l", 26.0]]:
		var off := absf(pair[1] * k - wide)
		if off < near:
			near = off
			best = pair[0]
	if PIXEL.has(best):
		art(best, turn, at, maxi(1, roundi(wide / (26.0 * k))) if best == "pz_mol_l" else 1)
		return
	_molecule_shapes(at, grow, spin)

func _molecule_shapes(at: Vector2, grow: float, spin: float) -> void:
	var a := at + Vector2(-15, 11).rotated(spin) * grow
	var b := at + Vector2(15, 11).rotated(spin) * grow
	draw_line(at, a, Color("d5e7ee"), 4 * grow)
	draw_line(at, b, Color("d5e7ee"), 4 * grow)
	draw_circle(at, 11 * grow, Color("df706c"))
	draw_circle(at + Vector2(-3, -4) * grow, 3 * grow, Color("ffd3bf"))
	draw_circle(a, 6 * grow, Color("f1f9fc"))
	draw_circle(b, 6 * grow, Color("f1f9fc"))

## The nine particles of water_molecules.gd in a state: "solid", "liquid" or "gas".
func particles(state: String, at: Vector2, grow: float) -> void:
	var clock := 0.4 if reduced else time
	for i in WATER_MODEL.MOLECULE_COUNT:
		molecule(at + WATER_MODEL.state_position(state, i, clock) * grow, 0.62 * grow, sin(clock * 0.6 + i) * 0.5)

# ---------------------------------------------------------------- a question with a few answers

## Lays out the boxes of a question's answers.
func place_answers(count: int) -> void:
	answer_boxes.clear()
	var wide := minf(620 * unit + 80, safe.size.x - 40)
	var tall := maxf(TARGET, 66 * unit)
	for i in count:
		answer_boxes.append(Rect2(size.x / 2 - wide / 2, size.y * 0.42 + i * (tall + 10 * unit), wide, tall))

## The answer under a press, or -1.
func answer_at(at: Vector2) -> int:
	for i in answer_boxes.size():
		if answer_boxes[i].has_point(at):
			return i
	return -1

## Puts the answers in a new random order.
func shuffle_answers(count: int) -> void:
	answer_order.clear()
	for i in count:
		answer_order.append(i)
	answer_order.shuffle()

## The answers in the order they are shown.
func shown_answers(answers: Array) -> Array:
	if answer_order.size() != answers.size():
		return answers
	return answer_order.map(func(i): return answers[i])

## The listed index of the answer shown in a place (-1 stays -1).
func listed_answer(place: int) -> int:
	if place < 0 or place >= answer_order.size():
		return place
	return answer_order[place]

## The place an answer is shown in, from its listed index.
func shown_place(listed: int) -> int:
	var place := answer_order.find(listed)
	return listed if place < 0 else place

## The question and its answers; or, once answered, the reply (the line last said).
func paint_question(question: String, answers: Array, aimed: int, answered: bool) -> void:
	text(speaker + " asks", Vector2(size.x / 2, size.y * 0.21), BODY, GOLD)
	text(question, Vector2(size.x / 2, size.y * 0.31), TASK)
	if answered:
		var wide := safe.size.x * 0.8
		draw_multiline_string(
			FONT,
			Vector2(size.x / 2 - wide / 2, size.y * 0.48),
			line,
			HORIZONTAL_ALIGNMENT_CENTER,
			wide,
			font_size(TASK),
			-1,
			GOLD
		)
		text("Tap to go on", Vector2(size.x / 2, size.y * 0.7), BODY, Color("b5e8f4"))
		return
	for i in answer_boxes.size():
		var box := answer_boxes[i]
		var on := keys_used and aimed == i
		nine("kit_plate", "focus" if on else "normal", box, art_scale())
		text(answers[i], box.get_center(), BODY, DARK)

# ---------------------------------------------------------------- sound

## "tap", "pick", "place", "turn", "warm", "cool", "no", "gurgle", "right", "win" (a round cleared), "solved", "open",
## "leave", or "pop0" to "pop11", each a step higher. A missing file falls back to a tone made here. Like the game's
## other effects, they follow the Sound effects setting, stay quiet while the app is in the background and dip the music
## for a moment (audio_manager.gd).
func sound(id: String) -> void:
	feel(id)
	if DisplayServer.get_name() == "headless":
		return
	var audio := get_node_or_null("/root/GameAudio")
	if audio != null:
		if not audio.sfx_enabled or audio.suspended:
			return
		audio.duck_until = Time.get_ticks_msec() + int(audio.DUCK_HOLD * 1000.0)
	if not _sounds.has(id):
		var path := SOUND_DIR + id + ".wav"
		_sounds[id] = load(path) if ResourceLoader.exists(path) else _make(id)
	var voice := _voices[_next_voice]
	_next_voice = (_next_voice + 1) % _voices.size()
	voice.stream = _sounds[id]
	voice.volume_db = SOUND_DB
	voice.play()

## What the screen does with a sound: a wrong move shakes it a little, a cleared round throws gold from the middle, a
## solved puzzle throws more, in warm and cold colours, and glows. Nothing with Reduced Effects.
func feel(id: String) -> void:
	if reduced:
		return
	var middle := safe.get_center()
	match id:
		"no":
			shake = SHAKE_TIME
		"win":
			splash(middle, 26, GOLD, 1.8)
			solve_glow = 0.6
			solve_glow_colour = GOLD
		"solved":
			for colour in [GOLD, Color("f0b86a"), Color("9fd8f0"), INK]:
				splash(middle, 14, colour, 2.4)
			solve_glow = 1.0
			solve_glow_colour = GOLD

static func _make(id: String) -> AudioStreamWAV:
	if id.begins_with("pop"):
		var steps := [0, 2, 4, 7, 9]
		var n := int(id.trim_prefix("pop"))
		return _tone([[440.0 * pow(2.0, (steps[n % 5] + 12 * (n / 5)) / 12.0), 0.16]], 0.0)
	match id:
		"tap", "pick", "place", "turn", "open", "leave":
			return _tone([[520.0, 0.06]], 0.0)
		"right":
			return _tone([[659.25, 0.1], [783.99, 0.16]], 0.0)
		"solved":
			return _tone([[523.25, 0.11], [659.25, 0.11], [783.99, 0.11], [1046.5, 0.34]], 0.0)
		"warm":
			return _tone([[180.0, 0.10], [260.0, 0.16]], 0.5)
		"cool":
			return _tone([[620.0, 0.10], [420.0, 0.16]], 0.2)
		"no":
			return _tone([[190.0, 0.10], [150.0, 0.16]], 0.0)
		"gurgle":
			return _tone(
				[[300.0, 0.09], [210.0, 0.09], [270.0, 0.09], [170.0, 0.09], [220.0, 0.09], [130.0, 0.14]],
				0.35
			)
		"win":
			return _tone([[523.25, 0.11], [659.25, 0.11], [783.99, 0.11], [1046.5, 0.34]], 0.0)
	return _tone([[440.0, 0.05]], 0.0)

## Notes one after another, each fading out; "breath" mixes in soft noise.
static func _tone(notes: Array, breath: float) -> AudioStreamWAV:
	var data := PackedByteArray()
	var phase := 0.0
	var soft := 0.0
	for note in notes:
		var count := int(note[1] * RATE)
		for i in count:
			var t := float(i) / count
			phase += TAU * note[0] / RATE
			soft = lerpf(soft, randf_range(-1, 1), 0.15)
			var value := (sin(phase) + 0.25 * sin(phase * 2)) * (1.0 - breath) + soft * 2.0 * breath
			value *= minf(1.0, t * 30.0) * pow(1.0 - t, 1.6) * 0.5
			var at := data.size()
			data.resize(at + 2)
			data.encode_s16(at, int(clampf(value, -1, 1) * 32000))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = RATE
	wav.data = data
	return wav
