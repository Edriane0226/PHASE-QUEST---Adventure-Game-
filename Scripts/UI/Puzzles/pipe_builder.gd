class_name PipeBuilder
extends "res://Scripts/UI/Puzzles/puzzle_screen.gd"
## The pipe builder (The Reversible Circuit): Finn is shut in behind door B, which opens when its window holds ice.
## Draw a pipe with a finger from the jar of ice to the door, put heaters and coolers on it and open the valve. Pip
## rides through; each change is written in the flowchart below. The rules are pipe_builder_rules.gd's. The art is
## built by tools/art/pixel_v1/build_puzzle_pipes.lua: rock and cold-air cells, the pipe (each cell's piece chosen by
## the cells it joins), the jar of ice, the door, the heater and cooler plates and the falling flakes. Pip rides as
## its own sprite (cast/pip: ice, drop, vapour). Moves: drag from the jar or the pipe's end to lay pipe, back over it
## to take it up; drag a heater or cooler to the pipe, or tap it and then the pipe; tap one on the pipe to take it
## off; tap the valve.

const RULES := preload("res://Scripts/Content/Puzzles/pipe_builder_rules.gd")
const CONTENT := preload("res://Scripts/Content/Learning/heat_particles.gd")

signal room_finished(index: int)
signal predicted(right: bool)
const MOST := Vector2i(7, 5)
const IN_COLOUR := Color("b8452f")
const OUT_COLOUR := Color("2e6fb0")

## The states' colours, from the palette (blue6, ice4, amber5), as in the light maze.
const STATE_COLOUR := {"solid": Color("dcefff"), "liquid": Color("6cc6cf"), "gas": Color("fff0a3")}
const AIR := Color("1a2f47")

## Cells Pip goes in a second, and how long it stops to change.
const PACE := 4.5
const CHANGING := 0.75
const LINES := {
	"room0": "Finn is locked in! A door opens when ice fills its window. Drag a pipe from the jar to the door.",
	"room1": "This door is high up. Liquid water can't run uphill, but vapor (water as a gas) can rise.",
	"room2": "Door B is the last one! Cold air blows across this pipe. It takes heat out of anything that passes through.",
	"home": "Ice fills the window, and the door opens!",
	"free": "Ice, water, vapor, water, then ice again. Door B is open, and Finn is out!",
}
const HELP := ["Drag from the jar to lay pipe. Drag back over it to take it up.",
	"Put heaters and coolers on the pipe. Then open the valve to send Pip along.",
	"Ice can't flow. Liquid water runs down or along. Vapor can go every way, even up.",
	"A heater puts heat in. A cooler takes heat out. Each one makes one change, like melting or freezing."]
const CHANGED := {
	"melting": "Melting! The heater put heat in, so Pip went from solid to liquid.",
	"freezing": "Freezing! Heat went out, so Pip went from liquid to solid.",
	"evaporation": "Evaporation! The heater put heat in, so Pip went from liquid to gas.",
	"condensation": "Condensation! Heat went out, so Pip went from gas to liquid.",
}

## Hints, not answers.
const STOPPED := {
	"ice": "Pip is still ice here, and ice can't flow. Should heat go in or out to melt it?",
	"climb": "Liquid water can't run uphill. Which change would let Pip rise?",
	"gap": "The pipe stops here. Drag it on to the door.",
	"window_liquid": "The window needs ice, but Pip is liquid water here. Should heat go in or out to freeze it?",
	"window_gas": "Pip is vapor here. Vapor must turn into liquid water before it can freeze.",
}
const QUESTION := "Pip is ice again. Is it the same water?"
const ANSWERS := ["Yes. It changed, and changed back", "No. The old water was used up", "No. The cooler made new water"]
const REPLIES := [
	"Yes! The same water changed and then changed back. These changes are reversible: they can be undone.",
	"No. Nothing was used up. The same particles only moved closer together or further apart. These changes are reversible.",
	"No. A cooler only takes heat out. The particles are the same ones as before. These changes are reversible."
]

var rules := RULES.new()

## "draw", "run" (Pip rides), "stuck" (the next press goes back to drawing), "clear", "question", "reply", "done".
var mode := "draw"
var board := Rect2()
var cell := 60.0
var tray := Rect2()
var side := Rect2()
var strip := Rect2()

## The heater or cooler in hand, or "".
var held := ""
var again := false
var pressing := false
var dragging := false

## The finger is laying pipe, from this cell.
var laying := false
var pressed_at := Vector2.ZERO
var finger := Vector2.ZERO
var ride: Dictionary = {}

## How many steps Pip has gone, and the last one it reached.
var along := 0.0
var reached := 0
var pause := 0.0
var wait := 0.0

## The focus for keys: a cell; or x = -1 for the left side, with y 0 heater, 1 cooler, 2 valve.
var aim := Vector2i.ZERO
var pen := false
var answer_aim := 0
var replied := false
var _help_step := 0

## Rides that stopped short and wrong answers, since the screen was opened (the world counts them as a first try that
## went wrong).
var wrong := 0

## Shows this screen or picture with the given content.
func present(start_room := 0, reduced_effects := false) -> void:
	heading = "The Reversible Circuit"
	wrong = 0
	rules.start(start_room)
	open_screen(reduced_effects)
	_begin(mini(start_room, RULES.ROOMS.size() - 1))
	# All three rooms done before: the question is what is left.
	if start_room >= RULES.ROOMS.size():
		_ask()
		say(LINES.free)

func _begin(index: int) -> void:
	rules.start(index)
	mode = "draw"
	held = ""
	pressing = false
	dragging = false
	laying = false
	pen = false
	_help_step = 0
	ride = {}
	along = 0.0
	reached = 0
	aim = rules.from
	cheers.clear()
	dots.clear()
	progress_text = "Room %d of %d: %s" % [index + 1, RULES.ROOMS.size(), RULES.ROOMS[index].name]
	say(LINES["room%d" % index])
	layout()

# ---------------------------------------------------------------- places

## Works out where everything stands for the current screen size.
func layout() -> void:
	var gap := 8.0 * unit
	var top := header.end.y + gap
	var tall := maxf(font_size(SMALL) * 2.9, 62 * unit)
	strip = Rect2(safe.position.x, safe.end.y - tall, safe.size.x, tall)
	var room := Rect2(safe.position.x, top, safe.size.x, strip.position.y - gap - top)
	var flank := clampf(room.size.x * 0.215, 172.0, 400.0 * unit)
	var middle := Rect2(room.position.x + flank + gap, room.position.y, room.size.x - (flank + gap) * 2, room.size.y)
	cell = floorf(minf(middle.size.x / MOST.x, middle.size.y / MOST.y))
	var extent := Vector2(MOST) * cell
	board = Rect2(middle.get_center() - extent / 2, extent)
	tray = Rect2(room.position, Vector2(flank, room.size.y))
	side = Rect2(room.end.x - flank, room.position.y, flank, room.size.y)
	place_answers(ANSWERS.size())

## The box on the screen of one board cell.
func box_of(at: Vector2i) -> Rect2:
	return Rect2(board.position + Vector2(at) * cell, Vector2(cell, cell))

## The middle on the screen of one board cell.
func middle_of(at: Vector2i) -> Vector2:
	return box_of(at).get_center()

func cell_at(at: Vector2) -> Vector2i:
	return Vector2i(((at - board.position) / cell).floor())

func tile_box(kind: String) -> Rect2:
	var tall := (tray.size.y - 16 * unit) * 0.34
	return Rect2(tray.position + Vector2(0, RULES.KINDS.find(kind) * (tall + 8 * unit)), Vector2(tray.size.x, tall))

func valve_box() -> Rect2:
	var top := tile_box("cooler").end.y + 8 * unit
	return Rect2(tray.position.x, top, tray.size.x, tray.end.y - top)

func lens() -> Rect2:
	var wide := minf(side.size.x, side.size.y * 0.42)
	return Rect2(side.get_center().x - wide / 2, side.end.y - wide, wide, wide)

func talk() -> Rect2:
	return Rect2(side.position, Vector2(side.size.x, side.size.y - lens().size.y - 6))

## The flowchart's boxes: changes are wider than states, as their names are longer.
func chart_boxes() -> Array[Rect2]:
	var count: int = RULES.ROOMS[rules.index].boxes
	var gap := 22.0 * unit
	var states := (count + 1) / 2
	var part := minf((strip.size.x - gap * (count - 1)) / (states * 0.62 + (count - states)), 190 * unit + 10)
	var x := size.x / 2 - (part * (states * 0.62 + (count - states)) + gap * (count - 1)) / 2
	var found: Array[Rect2] = []
	for k in count:
		var wide := part * (0.62 if k % 2 == 0 else 1.0)
		found.append(Rect2(x, strip.position.y, wide, strip.size.y))
		x += wide + gap
	return found

# ---------------------------------------------------------------- moves

func press(at: Vector2, _finger: bool) -> void:
	keys_used = false
	pen = false
	match mode:
		"question":
			_answer(answer_at(at))
		"reply":
			_leave()
		"draw", "stuck":
			_back_to_drawing()
			pressed_at = at
			finger = at
			pressing = true
			dragging = false
			laying = false
			for kind: String in RULES.KINDS:
				if tile_box(kind).has_point(at):
					if rules.stock(kind) > 0:
						again = held == kind
						held = kind
						sound("pick")
					return
			if valve_box().has_point(at):
				open_valve()
				return
			if board.has_point(at):
				_use(cell_at(at))

func _back_to_drawing() -> void:
	if mode != "stuck":
		return
	mode = "draw"
	ride = {}
	along = 0.0
	reached = 0

## A press on a cell: set down or take off a heater or cooler, or start laying pipe from there.
func _use(at: Vector2i) -> void:
	again = false
	if not held.is_empty():
		if rules.put(held, at):
			held = ""
			pressing = false
			sound("place")
		elif rules.cold.has(at):
			say("The cold air is already a cooler.")
		elif not rules.pipe.has(at):
			say("Lay the pipe first. Then put this on it.")
		return
	if rules.devices.has(at):
		held = rules.lift(at)
		sound("pick")
	elif rules.pipe.has(at):
		laying = true
	elif rules.extend(at):
		laying = true
		sound("pop%d" % mini(rules.pipe.size() - 2, 11))

## A finger or the mouse moves while held down.
func drag(at: Vector2) -> void:
	finger = at
	if not pressing or mode != "draw":
		return
	if not held.is_empty():
		if at.distance_to(pressed_at) > 10:
			dragging = true
	elif laying:
		lay_towards(cell_at(at), cell_at(pressed_at))

## Lays pipe cell by cell to the one under the finger, so a quick finger leaves no holes. Going back over the pipe takes
## it up. "started" is the cell first pressed: the pipe is cut back there once the finger leaves it.
func lay_towards(goal: Vector2i, started: Vector2i) -> void:
	if goal == rules.pipe.back():
		return
	var size_before := rules.pipe.size()
	if rules.pipe.has(goal):
		rules.cut_to(goal)
	else:
		if rules.pipe.has(started) and goal != started:
			rules.cut_to(started)
		# From now on the pipe's end follows the finger.
		for n in 12:
			var end: Vector2i = rules.pipe.back()
			var off := goal - end
			if off == Vector2i.ZERO:
				break
			var level := Vector2i(signi(off.x), 0)
			var upright := Vector2i(0, signi(off.y))
			var first := level if absi(off.x) >= absi(off.y) else upright
			var second := upright if first == level else level
			if not rules.extend(end + first) and not rules.extend(end + second):
				break
	pressed_at = middle_of(rules.pipe.back())
	if rules.pipe.size() != size_before:
		sound("pop%d" % mini(rules.pipe.size() - 1, 11))
	if rules.joined() and size_before != rules.pipe.size():
		say("The pipe reaches the door. Now put heaters and coolers on it, then open the valve.")

func release(at: Vector2) -> void:
	if not pressing:
		return
	pressing = false
	laying = false
	if held.is_empty():
		return
	if not dragging:
		if again:
			held = ""
		return
	dragging = false
	var near := pipe_near(at)
	if near.x >= 0 and rules.put(held, near):
		sound("place")
	held = ""

## The pipe cell a dropped heater or cooler lands on: the nearest within a cell, or (-1, -1).
func pipe_near(at: Vector2) -> Vector2i:
	var best := Vector2i(-1, -1)
	var far := cell
	for place in rules.pipe:
		var away := middle_of(place).distance_to(at)
		if away < far and not rules.cold.has(place):
			far = away
			best = place
	return best

## The arrow keys or the D-pad move the chosen place by one.
func move_focus(by: Vector2i) -> void:
	keys_used = true
	if mode == "question":
		answer_aim = posmod(answer_aim + by.y, ANSWERS.size())
		return
	if mode not in ["draw", "stuck"]:
		return
	_back_to_drawing()
	if pen:
		var goal: Vector2i = rules.pipe.back() + by
		if rules.pipe.has(goal):
			rules.cut_to(goal)
		elif not rules.extend(goal):
			return
		aim = rules.pipe.back()
		sound("pop%d" % mini(rules.pipe.size() - 1, 11))
		if rules.joined():
			pen = false
		return
	if aim.x < 0:
		if by.x > 0:
			aim = Vector2i(0, aim.y * 2)
		else:
			aim.y = clampi(aim.y + by.y, 0, 2)
		return
	aim += by
	if aim.x < 0:
		aim = Vector2i(-1, clampi(aim.y / 2, 0, 2))
	aim = Vector2i(mini(aim.x, rules.across - 1), clampi(aim.y, 0, rules.down - 1))

## The accept key or gamepad button: uses what is chosen.
func accept() -> void:
	keys_used = true
	match mode:
		"question":
			_answer(answer_aim)
		"reply":
			_leave()
		"draw", "stuck":
			_back_to_drawing()
			if pen:
				pen = false
			elif aim == Vector2i(-1, 2):
				open_valve()
			elif aim.x < 0:
				var kind: String = RULES.KINDS[aim.y]
				if rules.stock(kind) > 0:
					held = "" if held == kind else kind
					sound("pick")
			else:
				_use(aim)
				if laying:
					rules.cut_to(aim)
					pen = not rules.joined()
				laying = false
				pressing = false

## Shows how the puzzle is played.
func help() -> void:
	if mode not in ["draw", "stuck"]:
		return
	say(HELP[_help_step])
	_help_step = mini(_help_step + 1, HELP.size() - 1)

func open_valve() -> void:
	_back_to_drawing()
	if mode != "draw":
		return
	held = ""
	pressing = false
	laying = false
	pen = false
	ride = rules.run()
	along = 0.0
	reached = 0
	pause = 0.0
	mode = "run"
	sound("gurgle")
	_arrive(0)
	if reduced:
		for k in range(1, ride.steps.size()):
			_arrive(k)
		along = ride.steps.size() - 1
		pause = 0.0

func _answer(choice: int) -> void:
	if mode != "question" or choice < 0:
		return
	choice = listed_answer(choice)
	replied = choice == 0
	if not replied:
		wrong += 1
	mode = "reply"
	say(REPLIES[choice])
	sound("right" if replied else "tap")
	predicted.emit(replied)

func _leave() -> void:
	mode = "done"
	sound("leave")
	solved.emit()

# ---------------------------------------------------------------- time

## Moves the puzzle's own animation on. Called every frame by the base class.
func step(delta: float) -> void:
	if mode == "clear":
		wait += delta
		if wait > 3.0:
			_cleared()
	if mode != "run":
		return
	if pause > 0.0:
		pause -= delta
		return
	if along >= ride.steps.size() - 1:
		_ended()
		return
	along = minf(along + delta * PACE, reached + 1)
	if along >= reached + 1:
		_arrive(reached + 1)

## Pip has come to a step of its ride.
func _arrive(k: int) -> void:
	reached = k
	var row: Dictionary = ride.steps[k]
	if row.change.is_empty():
		return
	pause = CHANGING
	say(CHANGED[row.change])
	sound("warm" if CONTENT.change_heat(row.change) == "in" else "cool")
	splash(middle_of(row.cell), 10, STATE_COLOUR[row.state])

func _ended() -> void:
	if ride.end == "home":
		mode = "clear"
		wait = 0.0
		sound("win")
		splash(middle_of(rules.to), 20, GOLD, 1.6)
		say(LINES.free if rules.index == RULES.ROOMS.size() - 1 else LINES.home)
		return
	mode = "stuck"
	sound("no")
	wrong += 1
	say(STOPPED["window_" + ride.state if ride.end == "window" else ride.end])

func _cleared() -> void:
	var index := rules.index
	if index + 1 < RULES.ROOMS.size():
		_begin(index + 1)
	else:
		_ask()
	room_finished.emit(index)

func _ask() -> void:
	mode = "question"
	answer_aim = 0
	replied = false
	progress_text = "There and back"
	shuffle_answers(ANSWERS.size())

# ---------------------------------------------------------------- pictures (simple art)

## Draws the puzzle. The base class calls it inside _draw.
func paint() -> void:
	if mode in ["question", "reply", "done"]:
		paint_question(QUESTION, shown_answers(ANSWERS), answer_aim, mode != "question")
		return
	_paint_room()
	_paint_pipe()
	_paint_ends()
	for at: Vector2i in rules.devices:
		if at == rules.from:
			_paint_under_jar(rules.devices[at])
		else:
			_paint_device(rules.devices[at], middle_of(at), cell, true)
	_paint_pip()
	_paint_tray()
	bubble(talk())
	_paint_lens()
	_paint_chart()
	if keys_used and mode in ["draw", "stuck"]:
		var box := box_of(aim) if aim.x >= 0 else (
			[tile_box("heater"), tile_box("cooler"), valve_box()][aim.y] as Rect2
		)
		draw_rect(box.grow(1), GOLD if pen else Color.WHITE, false, 4)
	if dragging:
		_paint_device(held, finger - Vector2(0, cell * 0.7), cell, true)

func _paint_room() -> void:
	nine("pz_tank", "idle", board.grow(3 * art_scale()))
	for y in rules.down:
		for x in rules.across:
			var at := Vector2i(x, y)
			var box := box_of(at)
			draw_rect(box, AIR)
			if rules.rock.has(at):
				PIXEL.frame(self, "pz_room", "rock", box)
				continue
			PIXEL.frame(self, "pz_maze_tile", "floor_a" if (x + y) % 2 == 0 else "floor_b", box)
			if rules.cold.has(at):
				PIXEL.frame(self, "pz_room", "cold", box)
				for k in 4:
					var fall := 0.3 + k * 0.2 if reduced else fposmod(time * 0.5 + k * 0.27, 1.0)
					_flake(box.position + Vector2(0.2 + k * 0.2, 0.08 + fall * 0.6) * cell, cell * 0.07)
				_label("Cold air", middle_of(at) + Vector2(0, cell * 0.39))

func _flake(at: Vector2, _r: float) -> void:
	art("pz_bits", "flake", at.snapped(Vector2.ONE * art_scale()))

func _paint_pipe() -> void:
	var count := rules.pipe.size()
	for k in count:
		# Each cell's piece is chosen by the cells it joins: the one before it and the one after it.
		var joins: Array[String] = []
		for other in [k - 1, k + 1]:
			if other < 0 or other >= count:
				continue
			var way: Vector2i = rules.pipe[other] - rules.pipe[k]
			joins.append(
				{Vector2i(0, -1): "n", Vector2i(1, 0): "e", Vector2i(0, 1): "s", Vector2i(-1, 0): "w"}.get(way, "")
			)
		PIXEL.frame(self, "pz_pipe", _piece(joins), box_of(rules.pipe[k]))
	if mode == "draw" and not rules.joined() and held.is_empty():
		# The end to pull on: a gold frame that beats, in whole art pixels.
		var k := art_scale()
		var beat := 0.0 if reduced else roundf(sin(time * 5) * 1.5) * k
		var ring := box_of(rules.pipe.back()).grow(-cell * 0.12 + beat)
		for side in [
			Rect2(ring.position, Vector2(ring.size.x, k)),
			Rect2(Vector2(ring.position.x, ring.end.y - k), Vector2(ring.size.x, k)),
			Rect2(ring.position, Vector2(k, ring.size.y)),
			Rect2(Vector2(ring.end.x - k, ring.position.y), Vector2(k, ring.size.y))
		]:
			draw_rect(side, GOLD)

## The name of the pipe piece that joins these ways (pz_pipe's tags).
func _piece(joins: Array[String]) -> String:
	if joins.is_empty():
		return "dot"
	if joins.size() == 1:
		return "end_" + joins[0]
	var both := "".join(joins)
	if "n" in both and "s" in both:
		return "v"
	if "e" in both and "w" in both:
		return "h"
	return ("n" if "n" in both else "s") + ("e" if "e" in both else "w")

func _paint_ends() -> void:
	var jar := box_of(rules.from).grow(-cell * 0.14)
	# On a heater or a cooler the jar stands higher and smaller, so the plate never covers the ice in it.
	var raised := rules.devices.has(rules.from)
	PIXEL.frame(self, "pz_jar", "heated" if raised else "idle", box_of(rules.from))
	if not raised:
		_label("Jar", Vector2(jar.get_center().x, box_of(rules.from).position.y + font_size(SMALL) * 0.6))
	var door := box_of(rules.to).grow(-cell * 0.05)
	var open := mode == "clear"
	PIXEL.frame(self, "pz_cell_door", "open" if open else "shut", box_of(rules.to))
	_label(
		"Open!" if open else "Door B" if rules.index == 2 else "Door",
		Vector2(door.get_center().x, box_of(rules.to).position.y + font_size(SMALL) * 0.6)
	)

func _label(words: String, at: Vector2) -> void:
	var px := font_size(SMALL)
	var extent := Vector2(FONT.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x + 6, px * 1.2)
	draw_rect(Rect2(at - extent / 2, extent), BACK)
	text(words, at, SMALL)

## A heater (a plate with flames, an arrow in) or a cooler (a plate with a snowflake, an arrow out).
func _paint_device(kind: String, at: Vector2, across: float, named: bool) -> void:
	# The art is 40x32 with the plate in its lower half; the name goes on the plate. Always at the art scale, in the
	# tray as on the board, so its pixels match the rest.
	var k := art_scale()
	var place := (at + Vector2(0, 0.05) * across).snapped(Vector2(k, k))
	art("pz_device", kind, place)
	if named:
		text(kind.capitalize(), place + Vector2(0, 8 * k), SMALL)

## The plate under the jar: at the foot of the cell, scaled with the cell like the jar.
func _paint_under_jar(kind: String) -> void:
	var box := box_of(rules.from)
	var k := PIXEL.fit(Vector2(48, 48), box.size)
	var middle := box.get_center() + Vector2(0, 8 * k)
	PIXEL.frame(self, "pz_device", kind + "_under", Rect2(middle - Vector2(20, 16) * k, Vector2(40, 32) * k))
	text(kind.capitalize(), middle + Vector2(0, 8 * k), SMALL)

func _paint_pip() -> void:
	var state := "solid"
	var at := middle_of(rules.from)
	if not ride.is_empty():
		var k := mini(int(along), ride.steps.size() - 1)
		state = ride.steps[k].state
		at = middle_of(ride.steps[k].cell)
		if k + 1 < ride.steps.size():
			at = at.lerp(middle_of(ride.steps[k + 1].cell), along - k)
	# In a raised jar Pip sits higher too, and comes down to the pipe as the ride begins.
	if rules.devices.has(rules.from):
		at.y -= 8 * PIXEL.fit(Vector2(48, 48), Vector2(cell, cell)) * clampf(
			1.0 - (along if not ride.is_empty() else 0.0),
			0.0,
			1.0
		)
	# Pip's own forms: an ice cube, a drop, a shimmer of vapour. Its sheet's cells stand on their feet, so the
	# picture is lifted a little to sit in the middle of the pipe.
	var form: String = {"solid": "ice", "liquid": "drop", "gas": "vapour"}[state]
	art(
		"cast/pip",
		form,
		(at - Vector2(0, 2 * art_scale())).snapped(Vector2.ONE * art_scale()),
		1,
		Color.WHITE,
		0 if reduced else int(time / 0.26)
	)
	if mode == "stuck":
		text("!", at - Vector2(0, cell * 0.38), 34, GOLD)

func _paint_tray() -> void:
	for kind: String in RULES.KINDS:
		var box := tile_box(kind)
		var left := rules.stock(kind) - (1 if dragging and held == kind else 0)
		var chosen := held == kind
		nine("pz_tile", "chosen" if chosen else ("idle" if left > 0 else "empty"), box)
		if left > 0:
			_paint_device(
				kind,
				box.position + Vector2(box.size.x * 0.3, box.size.y * 0.42),
				minf(box.size.y, box.size.x * 0.55),
				false
			)
		text(
			"x %d" % left,
			box.position + Vector2(box.size.x * 0.76, box.size.y * 0.4),
			TASK,
			INK if left > 0 else Color("6a7f94")
		)
		text(
			"%s: heat %s" % [kind.capitalize(), RULES.HEAT[kind]],
			Vector2(box.get_center().x, box.end.y - font_size(SMALL) * 1.05),
			SMALL,
			INK if left > 0 else Color("6a7f94")
		)
	var valve := valve_box()
	var ready: bool = rules.joined() and mode in ["draw", "stuck"]
	nine("pz_button", "ready" if ready else "off", valve)
	text("Open the valve" if mode != "run" else "Pip is on the way", valve.get_center(), BODY)

func _paint_lens() -> void:
	var glass := lens()
	nine("pz_lens", "idle", glass)
	var state: String = "solid" if ride.is_empty() else ride.steps[reached].state
	particles(state, glass.get_center() + Vector2(0, glass.size.y * 0.06), glass.size.y / 225.0)
	text(
		"Pip: " + state,
		Vector2(glass.get_center().x, glass.position.y + font_size(SMALL) * 0.9),
		SMALL,
		STATE_COLOUR[state]
	)

func _paint_chart() -> void:
	var tokens := RULES.chart([] if ride.is_empty() else ride.steps.slice(0, reached + 1))
	var boxes := chart_boxes()
	for k in boxes.size():
		var box := boxes[k]
		if k > 0:
			pixel_arrow(
				Vector2(boxes[k - 1].end.x + 2 * art_scale(), box.get_center().y),
				Vector2(box.position.x - 2 * art_scale(), box.get_center().y),
				GOLD if k < tokens.size() else Color("2c5aa8"),
				2
			)
		if k >= tokens.size():
			nine("pz_tile", "empty", box)
			continue
		var token := tokens[k]
		if k % 2 == 0:
			nine("pz_lens", "idle", box)
			text(token.capitalize(), box.get_center(), SMALL, STATE_COLOUR[token])
			continue
		var heat := CONTENT.change_heat(token)
		nine("pz_shelf_" + heat, "lit", box)
		text(CONTENT.CHANGE_NAMES[token], box.get_center() - Vector2(0, box.size.y * 0.22), SMALL)
		text(CONTENT.HEAT_NAMES[heat], box.get_center() + Vector2(0, box.size.y * 0.24), SMALL)
