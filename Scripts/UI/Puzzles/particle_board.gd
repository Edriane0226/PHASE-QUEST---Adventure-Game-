class_name ParticleBoard
extends "res://Scripts/UI/Puzzles/puzzle_screen.gd"
## The particle board (The Particle Lab): the player looks into the ice with the Lens and drags Heat onto its particles.
## First they shake, then they pop loose and run into the tray. The tray holds ten, so it must be emptied with the
## drain. Three boards; Pip is frozen in the third. The rules are particle_board_rules.gd's; this draws them and passes
## the moves on. Moves: drag a tool onto the board, or tap a tool and then press on the board. Keys and gamepad: the
## arrows move the 3 x 3 frame; left of the board are the tools, below it is the drain; accept uses what is chosen.

const RULES := preload("res://Scripts/Content/Puzzles/particle_board_rules.gd")

signal board_finished(index: int)
signal predicted(right: bool)
const HEAT := "heat"
const COLD := "cold"
const DRAIN := "drain"
const FLAME := Color("e0604a")
const FROST := Color("5aa8e0")

## Palette colours (tools/art/pixel_v1/palette.lua) for what is still drawn in code: water ice3 with an ice4 surface,
## the gauge's fill amber4 with an amber5 top, the pipe ink4 steel with an ink6 top line and a blue1 outline.
const WATER := Color("2f8fa6")
const WATER_TOP := Color("6cc6cf")
const AMBER := Color("f5b23c")
const AMBER_TOP := Color("fff0a3")
const STEEL := Color("7e8886")
const STEEL_TOP := Color("c2c5bb")
const OUTLINE := Color("08183f")

## A finger covers what is under it, so a dragged tool works this far above it.
const ABOVE_FINGER := 60.0
const LINES := {
	"open0": "This ice is a solid. Its particles sit close together and shake in place. Drag Heat onto the ice to give it heat.",
	"open1": "More ice, but the same tray. The tray holds ten particles of water. When it is nearly full, tap the drain wheel.",
	"open2": "Pip is frozen inside this ice! Melt all of it, and empty the tray before it spills.",
	"shake": "Heat went in. The particles shake faster, but they still stay in their places, so it is still a solid. Give it more heat.",
	"loose": "More heat, and the particles broke out of their places! Now they slide past each other. The ice melted into liquid water.",
	"full": "Stop! The tray is full. Tap the drain wheel to empty it, then melt more ice.",
	"cool": "Heat went out, so the particles slow down. Melting needs heat to go in.",
	"solid": "This is still ice. Taking heat out only makes it colder. Which way should the heat go to melt it?",
	"drained": "Down the drain. The floor is dry!",
	"pip": "Pip is free! Now melt the rest of the ice.",
	"clear": "All the ice is liquid water now, and not one drop spilled!",
}
const HELP := [
	"Drag Heat onto one piece of ice, then onto the same piece again. The first time, its particles shake faster. The second time, they break loose.",
	"Heat makes particles move faster. When they move fast enough, they break out of their places. Then the solid becomes a liquid.",
	"When the tray says \"nearly full\", tap the drain wheel. The water runs away and the tray is empty again."
]
const QUESTION := "If more heat goes into ice, what will its particles do?"
const ANSWERS := ["Move faster and slide past each other", "Stop moving", "Disappear"]
const REPLIES := [
	"Yes! Let's try it on a bigger piece.",
	"No. Heat makes particles move faster, not slower. Watch what happens on the next board.",
	"No. The particles are all still there. Only their places change. Watch what happens on the next board."
]
const CHEERS := ["Whee!", "Splash!", "Wow!"]

var rules := RULES.new()
var chosen := HEAT

## "play", "clear" (a finished board is celebrated), "question", "reply", "done".
var mode := "play"
var board := Rect2()
var cell := 72.0
var tray_box := Rect2()
var wheel := Rect2()
var tools: Dictionary = {}
var speed_bar := Rect2()
var talk := Rect2()

## The square aimed at, or -1. Without a pointer the focus is on "board", a tool or the drain.
var aim := -1
var focus := "board"
var dragging := ""
var drag_at := Vector2.ZERO
var finger := false
var flying: Array[Dictionary] = []
var rings: Array[Dictionary] = []
var cracks: Dictionary = {}
var tray_shown := 0.0
var speed_shown := 0.2
var wheel_turn := 0.0
var wheel_to := 0.0
var tray_shake := 0.0
var slide := 0.0
var wait := 0.0
var replied := false

## Which filling of the tray a falling particle belongs to: one that lands after the drain opened runs straight out.
var _filling := 0
var _told: Dictionary = {}
var _help_step := 0

## ask_first: the question between boards 1 and 2 was left open, so it comes back before the board.
func present(start_board := 0, reduced_effects := false, ask_first := false) -> void:
	heading = "The Particle Lab"
	_told.clear()
	rules.refused = 0
	open_screen(reduced_effects)
	_begin(start_board)
	if ask_first:
		mode = "question"
		aim = 0
		say("")
		shuffle_answers(ANSWERS.size())

func _begin(index: int) -> void:
	rules.start(index)
	mode = "play"
	chosen = HEAT
	focus = "board"
	dragging = ""
	_help_step = 0
	flying.clear()
	rings.clear()
	cheers.clear()
	cracks.clear()
	dots.clear()
	_filling += 1
	tray_shown = 0.0
	speed_shown = 0.2
	slide = 0.0 if reduced else 1.0
	progress_text = "Board %d of %d" % [index + 1, RULES.BOARDS.size()]
	aim = rules.width * (rules.height / 2) + rules.width / 2
	say(LINES["open%d" % index])
	layout()

# ---------------------------------------------------------------- places

## Works out where everything stands for the current screen size.
func layout() -> void:
	var gap := 10.0 * unit
	var tray_tall := maxf(50.0, 78.0 * unit)
	var label_tall := font_size(BODY) + 8.0
	var top := header.end.y + gap * 1.6
	var room := Rect2(safe.position.x, top, safe.size.x, safe.end.y - top)
	var side := clampf(room.size.x * 0.24, 190.0, 420.0 * unit)
	cell = minf(
		(room.size.x - side * 2 - gap * 2) / rules.width,
		(room.size.y - tray_tall - label_tall - gap * 2) / rules.height
	)
	cell = clampf(cell, 24.0, 104.0 * unit)
	var extent := Vector2(rules.width, rules.height) * cell
	var tray_top := room.end.y - label_tall - tray_tall
	board = Rect2(Vector2(size.x / 2 - extent.x / 2, top + (tray_top - gap - top - extent.y) / 2), extent)
	var tray_wide := clampf(extent.x, 380.0 * unit, room.size.x - side * 2)
	tray_box = Rect2(size.x / 2 - tray_wide / 2, tray_top, tray_wide, tray_tall)
	var turn := maxf(60.0, 92.0 * unit)
	wheel = Rect2(tray_box.end.x + gap * 2.5, tray_top + (tray_tall - turn) / 2, turn, turn)
	var tool_size := clampf(118.0 * unit, 72.0, (side - gap * 3) / 2)
	var tool_top := room.end.y - label_tall - tool_size
	tools = {
		HEAT: Rect2(room.position.x + gap, tool_top, tool_size, tool_size),
		COLD: Rect2(room.position.x + gap * 2 + tool_size, tool_top, tool_size, tool_size)
	}
	speed_bar = Rect2(
		room.position.x + gap * 2,
		top + label_tall,
		maxf(24, 40 * unit),
		maxf(40, tool_top - top - label_tall - gap * 2)
	)
	talk = Rect2(room.end.x - side + gap, top, side - gap, minf(wheel.position.y, tray_top) - top - gap)
	place_answers(ANSWERS.size())

func square_rect(i: int) -> Rect2:
	return Rect2(board.position + Vector2(i % rules.width, i / rules.width) * cell, Vector2(cell, cell))

func square_at(at: Vector2) -> int:
	if not board.has_point(at):
		return -1
	var place := ((at - board.position) / cell).floor()
	return mini(int(place.y), rules.height - 1) * rules.width + mini(int(place.x), rules.width - 1)

# ---------------------------------------------------------------- moves

func press(at: Vector2, by_finger: bool) -> void:
	keys_used = false
	finger = by_finger
	if mode == "question":
		_answer(answer_at(at))
		return
	if mode == "reply":
		_begin(1)
		return
	if mode != "play":
		return
	for id: String in tools:
		if tools[id].grow(6).has_point(at):
			chosen = id
			dragging = id
			drag_at = at
			aim = -1
			sound("pick")
			return
	if wheel.grow(8).has_point(at):
		_drain()
		return
	if board.has_point(at):
		# A press on the board works where it is; only a tool carried from its button is lifted above the finger.
		dragging = chosen
		finger = false
		drag(at)

## A finger or the mouse moves while held down.
func drag(at: Vector2) -> void:
	if dragging.is_empty():
		return
	drag_at = at
	aim = square_at(_tool_tip())

## What the dragged tool points at: above the finger, or right under the mouse.
func _tool_tip() -> Vector2:
	return drag_at - Vector2(0, ABOVE_FINGER) if finger else drag_at

func release(at: Vector2) -> void:
	if dragging.is_empty():
		return
	drag(at)
	dragging = ""
	if aim >= 0 and mode == "play":
		use(chosen, aim)

## The arrow keys or the D-pad move the chosen place by one.
func move_focus(by: Vector2i) -> void:
	keys_used = true
	if mode == "question":
		aim = posmod(maxi(aim, 0) + by.y, ANSWERS.size())
		return
	if mode != "play":
		return
	match focus:
		"board":
			if aim < 0:
				aim = 0
				return
			var place := Vector2i(aim % rules.width, aim / rules.width) + by
			if place.x < 0:
				focus = COLD
			elif place.y >= rules.height:
				focus = DRAIN
			else:
				aim = clampi(place.y, 0, rules.height - 1) * rules.width + clampi(place.x, 0, rules.width - 1)
		COLD:
			focus = HEAT if by.x < 0 else ("board" if by.x > 0 else COLD)
		HEAT:
			focus = COLD if by.x > 0 else HEAT
		DRAIN:
			focus = "board" if by.y < 0 else (COLD if by.x < 0 else DRAIN)
	if focus == "board" and aim < 0:
		aim = 0

## The accept key or gamepad button: uses what is chosen.
func accept() -> void:
	keys_used = true
	match mode:
		"question":
			_answer(clampi(aim, 0, ANSWERS.size() - 1))
		"reply":
			_begin(1)
		"play":
			if focus == "board":
				use(chosen, aim)
			elif focus == DRAIN:
				_drain()
			else:
				chosen = focus
				focus = "board"
				sound("pick")

## Uses a tool on a square; returns the rules' answer.
func use(id: String, square: int) -> Dictionary:
	if mode != "play" or square < 0:
		return {}
	var result: Dictionary = rules.heat(square) if id == HEAT else rules.cool(square)
	match result.result:
		"ok":
			if not reduced:
				rings.append(
					{"at": square_rect(square).get_center(), "age": 0.0, "colour": FLAME if id == HEAT else FROST}
				)
			sound("warm" if id == HEAT else "cool")
			if id == COLD:
				say(LINES.cool)
			else:
				_heated(result)
		"full":
			say(LINES.full)
			sound("no")
			tray_shake = 0.4
		"solid":
			say(LINES.solid)
			sound("no")
		"empty":
			sound("no")
	return result

func _heated(result: Dictionary) -> void:
	if not result.shaken.is_empty():
		_tell("shake")
	var count := 0
	for i: int in result.loosed:
		cracks[i] = 0.35
		var is_pip: bool = i == rules.pip
		var goal := Vector2(
			lerpf(tray_box.position.x, tray_box.end.x, randf_range(0.1, 0.9)),
			tray_box.position.y + tray_box.size.y * 0.4
		)
		if is_pip:
			goal = tray_box.position + Vector2(cell * 0.35, -cell * 0.2)
		flying.append(
			{
				"from": square_rect(i).get_center(),
				"to": goal,
				"wait": 0.0 if reduced else count * 0.05,
				"age": 0.0,
				"long": 0.01 if reduced else randf_range(0.62, 0.74),
				"pip": is_pip,
				"filling": _filling,
				"note": count,
				"popped": false,
				"spin": randf_range(-5, 5)
			}
		)
		count += 1
	if count > 0:
		_tell("loose")
	if result.loosed.has(rules.pip):
		say(LINES.pip)
	if count >= 6 and not reduced:
		cheer(CHEERS[rules.used % CHEERS.size()], square_rect(result.loosed[count / 2]).get_center())
	if rules.finished():
		mode = "clear"
		wait = 0.0
		say(LINES.clear)

## A line of the lesson, said the first time it happens.
func _tell(id: String) -> void:
	if _told.has(id):
		return
	_told[id] = true
	say(LINES[id])

func _drain() -> void:
	var gone := rules.drain()
	wheel_to += TAU * 0.75
	_filling += 1
	if gone > 0:
		sound("gurgle")
		say(LINES.drained)
		splash(Vector2(wheel.get_center().x, tray_box.end.y), 14, WATER.lightened(0.3), 0.7)
	else:
		sound("tap")

## Shows how the puzzle is played.
func help() -> void:
	if mode != "play":
		return
	say(HELP[_help_step])
	_help_step = mini(_help_step + 1, HELP.size() - 1)

func _answer(choice: int) -> void:
	if mode != "question" or choice < 0:
		return
	choice = listed_answer(choice)
	replied = choice == 0
	mode = "reply"
	say(REPLIES[choice])
	sound("right" if replied else "tap")
	predicted.emit(replied)

# ---------------------------------------------------------------- time

## Moves the puzzle's own animation on. Called every frame by the base class.
func step(delta: float) -> void:
	for bit in flying:
		bit.wait -= delta
		if bit.wait > 0:
			continue
		if not bit.popped:
			bit.popped = true
			sound("pop%d" % mini(bit.note, 11))
			splash(bit.from, 3, INK, 0.6)
		bit.age += delta
		if bit.age >= bit.long and not bit.pip:
			splash(bit.to, 4, WATER.lightened(0.35), 0.8)
	flying = flying.filter(func(bit): return bit.age < bit.long or bit.pip)
	for ring in rings:
		ring.age += delta
	rings = rings.filter(func(ring): return ring.age < 0.4)
	for i in cracks.keys():
		cracks[i] -= delta
		if cracks[i] <= 0:
			cracks.erase(i)
	var coming := flying.filter(func(bit): return bit.filling == _filling and not bit.pip).size()
	var level := float(maxi(0, rules.tray - coming))
	tray_shown = level if reduced else move_toward(tray_shown, level, delta * 26.0)
	speed_shown = rules.speed() if reduced else lerpf(speed_shown, rules.speed(), minf(1.0, delta * 6))
	wheel_turn = wheel_to if reduced else move_toward(wheel_turn, wheel_to, delta * 11)
	tray_shake = maxf(0.0, tray_shake - delta)
	slide = maxf(0.0, slide - delta * 3.2)
	if mode == "clear":
		wait += delta
		# The last tray runs out by itself, then the next board comes.
		if rules.tray > 0 and wait > 1.2:
			rules.drain()
			_filling += 1
			wheel_to += TAU
			sound("gurgle")
		if wait > 2.6:
			_cleared()

func _cleared() -> void:
	var index := rules.index
	sound("win")
	if index == 0:
		mode = "question"
		aim = 0
		say("")
		shuffle_answers(ANSWERS.size())
	elif index + 1 < RULES.BOARDS.size():
		_begin(index + 1)
	else:
		mode = "done"
	board_finished.emit(index)
	if mode == "done":
		solved.emit()

# ---------------------------------------------------------------- pictures The final art, from
# tools/art/pixel_v1/build_puzzle_kit.lua: the ice cubes in a glass tank (pz_ice, pz_tank), the speed gauge's glass
# tube (pz_gauge), the steel drip tray (pz_tray), the brass drain wheel (pz_valve), the Heat burner and the Cold pack
# (pz_tools, pz_held) and Pip's portrait (cast/pip_portrait).

## Draws the puzzle. The base class calls it inside _draw.
func paint() -> void:
	if mode in ["question", "reply"]:
		paint_question(QUESTION, shown_answers(ANSWERS), aim, mode == "reply")
		return
	_paint_speed()
	_paint_board()
	_paint_tray()
	_paint_tools()
	for bit in flying:
		_paint_flying(bit)
	for ring in rings:
		draw_arc(
			ring.at,
			cell * (0.4 + ring.age * 4.5),
			0,
			TAU,
			48,
			Color(ring.colour, 1.0 - ring.age * 2.5),
			7 * unit,
			true
		)
	paint_cheers()
	bubble(talk)
	if not dragging.is_empty():
		_paint_held()
	text(
		"Model, not actual size",
		Vector2(
			help_at.position.x - 12 - FONT.get_string_size(
				"Model, not actual size",
				HORIZONTAL_ALIGNMENT_LEFT,
				-1,
				font_size(SMALL)
			).x,
			header.get_center().y
		),
		SMALL,
		Color("b5e8f4"),
		HORIZONTAL_ALIGNMENT_LEFT
	)

func _paint_speed() -> void:
	text(
		"Speed",
		Vector2(speed_bar.position.x, speed_bar.position.y - font_size(BODY) * 0.7),
		BODY,
		INK,
		HORIZONTAL_ALIGNMENT_LEFT
	)
	draw_rect(speed_bar, Color("172b3b"))
	var k := art_scale()
	nine("pz_gauge", "idle", speed_bar, k)
	# The fill rises in whole art pixels: amber, a lighter line on top.
	var inside := speed_bar.grow(-3 * k)
	var fill := floorf(inside.size.y * speed_shown / k) * k
	if fill > 0:
		draw_rect(Rect2(inside.position.x, inside.end.y - fill, inside.size.x, fill), AMBER)
		draw_rect(Rect2(inside.position.x, inside.end.y - fill, inside.size.x, minf(k, fill)), AMBER_TOP)
	var beside := Vector2(speed_bar.end.x + 14 * unit, speed_bar.position.y + font_size(BODY))
	text("Heat used: %d" % rules.used, beside, BODY, INK, HORIZONTAL_ALIGNMENT_LEFT)
	text("Goal: %d" % rules.target, beside + Vector2(0, font_size(TASK)), BODY, GOLD, HORIZONTAL_ALIGNMENT_LEFT)

func _paint_board() -> void:
	nine("pz_tank", "idle", board.grow(3 * art_scale()), art_scale())
	for i in rules.squares.size():
		var box := square_rect(i)
		if slide > 0:
			box.position.x += slide * slide * size.x * 0.5
		var state: int = rules.squares[i]
		if cracks.has(i) and not reduced:
			draw_rect(box.grow(-3 * unit), Color(1, 1, 1, cracks[i] * 2))
		if state == RULES.LOOSE:
			continue
		var shaking := state == RULES.SHAKING
		var at := box.get_center()
		if not reduced:
			at += Vector2(sin(time * 41 + i * 2.1), cos(time * 37 + i * 1.3)) * (0.045 if shaking else 0.008) * cell
		PIXEL.frame(
			self,
			"pz_ice",
			"warm" if shaking else "solid",
			Rect2(box.position + (at - box.get_center()).round(), box.size).grow(-2 * unit)
		)
		if i == rules.pip:
			_pip(at, cell * 0.25, shaking)
		else:
			molecule(at, cell / 76.0, 0.0)
		if shaking:
			for turn in [0.0, PI]:
				draw_arc(
					box.get_center() + Vector2.from_angle(turn) * cell * 0.24,
					cell * 0.2,
					turn - 0.8,
					turn + 0.8,
					10,
					GOLD,
					3.5 * unit,
					true
				)
	if aim >= 0 and mode == "play" and (not dragging.is_empty() or (keys_used and focus == "board")):
		var lit: Array[int] = rules.block(aim)
		var frame := square_rect(lit[0]).merge(square_rect(lit.back()))
		var colour := FLAME if chosen == HEAT else FROST
		draw_rect(frame, Color(colour, 0.22))
		draw_rect(frame, colour.lightened(0.25), false, 5 * unit)

func _paint_tray() -> void:
	var shift := Vector2(sin(tray_shake * 60) * 7 * unit, 0) if tray_shake > 0 and not reduced else Vector2.ZERO
	var box := Rect2(tray_box.position + shift, tray_box.size)
	var inside := box.grow_individual(-8 * unit, 0, -8 * unit, -8 * unit)
	var px := art_scale()
	# The pipe from the tray to the drain wheel: steel, a dark outline, a light line along the top.
	var pipe := Rect2(box.end.x - 3 * px, box.end.y - 9 * px, wheel.get_center().x - box.end.x + 3 * px, 6 * px)
	draw_rect(pipe, OUTLINE)
	draw_rect(pipe.grow(-px), STEEL)
	draw_rect(Rect2(pipe.position + Vector2(px, px), Vector2(pipe.size.x - 2 * px, px)), STEEL_TOP)
	nine("pz_tray", "idle", box, px)
	inside = box.grow_individual(-3 * px, -3 * px, -3 * px, -3 * px)
	if tray_shown > 0:
		var top := inside.end.y - inside.size.y * 0.86 * tray_shown / RULES.TRAY_SIZE
		var surface := PackedVector2Array()
		for k in 25:
			var wave := 0.0 if reduced else sin(time * 5 + k * 0.7) * minf(2.5 * unit, (inside.end.y - top) * 0.4)
			surface.append(Vector2(lerpf(inside.position.x, inside.end.x, k / 24.0), top + wave))
		surface.append(inside.end)
		surface.append(Vector2(inside.position.x, inside.end.y))
		draw_colored_polygon(surface, WATER)
		draw_polyline(surface.slice(0, 25), WATER_TOP, art_scale())
		# The particles in it slide past each other: that is what liquid means.
		for k in roundi(tray_shown):
			var drift := 0.0 if reduced else sin(time * (0.8 + k % 3 * 0.25) + k * 1.7)
			var bob := 0.0 if reduced else cos(time * 1.3 + k * 2.3) * 4 * unit
			molecule(
				Vector2(
					lerpf(inside.position.x, inside.end.x, (k + 0.5 + drift * 0.3) / RULES.TRAY_SIZE),
					inside.end.y - inside.size.y * 0.26 + bob
				),
				0.6 * unit,
				drift
			)
	var near := rules.tray >= RULES.TRAY_SIZE - 2
	var below := tray_box.end.y + font_size(BODY) * 0.8
	text(
		"Tray %d of %d%s" % [rules.tray, RULES.TRAY_SIZE, "  nearly full!" if near else ""],
		Vector2(tray_box.get_center().x, below),
		BODY,
		GOLD if near else INK
	)
	var middle := wheel.get_center()
	var blink := near and not reduced and fmod(time, 0.8) < 0.4
	# Four drawn turns, 22.5 degrees apart, make a quarter turn; the four-spoked wheel then looks the same again.
	PIXEL.frame(
		self,
		"pz_valve",
		"%s%d" % ["lit" if blink else "turn", posmod(roundi(wheel_turn / (PI / 8)), 4)],
		wheel
	)
	text("Drain", Vector2(middle.x, maxf(below, wheel.end.y + font_size(BODY) * 0.5)), BODY)
	if keys_used and focus == DRAIN:
		draw_rect(wheel.grow(4), INK, false, 4)

func _paint_tools() -> void:
	for id: String in tools:
		var box: Rect2 = tools[id]
		# Different in shape as well as colour: Heat is round with a burner flame, Cold is square with a cold pack.
		var look := "_down" if dragging == id else ("_on" if chosen == id else "")
		PIXEL.frame(self, "pz_tools", ("heat" if id == HEAT else "cold") + look, box)
		text("Heat" if id == HEAT else "Cold", box.get_center() + Vector2(0, box.size.y * 0.25), BODY)
		text(
			"heat in" if id == HEAT else "heat out",
			Vector2(box.get_center().x, box.end.y + font_size(SMALL) * 0.7),
			SMALL,
			Color("b5e8f4")
		)
		if keys_used and focus == id:
			draw_rect(box.grow(4), INK, false, 4)

func _paint_held() -> void:
	var at := _tool_tip()
	if finger:
		draw_line(drag_at, at, Color(INK, 0.5), 3 * unit)
	art("pz_held", "heat" if dragging == HEAT else "cold", at)

func _paint_flying(bit: Dictionary) -> void:
	if bit.wait > 0:
		if bit.pip:
			_pip(bit.from, cell * 0.25, true)
		else:
			molecule(bit.from, cell / 76.0, 0.0)
		return
	var t := clampf(bit.age / bit.long, 0, 1)
	# Up a little first, then down the front of the ice.
	var at: Vector2 = bit.from.lerp(bit.to, t) + Vector2(0, -sin(t * PI) * cell * 0.9)
	if bit.pip:
		if t >= 1 and not reduced:
			at.y -= absf(sin(time * 5)) * 8 * unit
		_pip(at, cell * 0.25, false, true)
	else:
		molecule(at, cell / 76.0 * lerpf(1.1, 0.6, t), bit.spin * t)

## Pip in the ice, worried while its ice shakes, happy once it is free: Pip's portrait (cast/pip_portrait).
func _pip(at: Vector2, r: float, worried: bool, free := false) -> void:
	PIXEL.frame(
		self,
		"cast/pip_portrait",
		"happy" if free else ("worried" if worried else "neutral"),
		Rect2(at - Vector2(r, r) * 1.6, Vector2(r, r) * 3.2)
	)
