class_name WaterWheel
extends "res://Scripts/UI/Puzzles/puzzle_screen.gd"
## The water wheel (The Phaseworks Core): Pip rides round a large wheel, solid, liquid, gas and back. Tap the change
## each gate needs. Right taps make the wheel faster and fill the Core; a wrong or late one only slows it, and Pip
## waits. Finn asks two questions after each round, six in all. At the end Pip is ice, the cartridge is whole and the
## Core starts. The rules and the questions are water_wheel_rules.gd's. The art (build_puzzle_wheel.lua): the wheel
## turned by frames (pz_wheel), the Core (pz_core), the stations (pz_station), the gates and their arrows (pz_wgate),
## the sorter's shelves as buttons and Pip (cast/pip). The wheel is drawn at its own scale, whole when one is near,
## and the rim sits where rim() says. Moves: tap a button (heat out on the left, heat in on the right); or arrows and
## Enter.

const RULES := preload("res://Scripts/Content/Puzzles/water_wheel_rules.gd")
const CONTENT := preload("res://Scripts/Content/Learning/heat_particles.gd")

signal round_finished(index: int)
signal answered(id: String, right: bool)
const IN_COLOUR := Color("8a4a2a")
const OUT_COLOUR := Color("2e6fb0")
const STATE_COLOUR := {"solid": Color("dcefff"), "liquid": Color("6cc6cf"), "gas": Color("fff0a3")}

## The rim of pz_wheel, in art pixels from its middle.
const WHEEL_RIM := 100.0

## The Core's ring of parts, in art pixels from the middle, and the unlit colour (blue2).
const PARTS_IN := 48.5
const PARTS_OUT := 52.5
const PART_DARK := Color("1d3d82")
const LINES := {
	"round0": "Pip rides the wheel and changes state at every gate. At each gate, should heat go in or out?",
	"round1": "Now tap the name of the change. Careful: sometimes the wheel turns back!",
	"round2": "Full speed! The stations have no names now. Look at the particles to see each state.",
	"back": "The wheel turns back! Every change can be undone.",
	"core": "Pip is ice again, so the cartridge is whole, and the Core starts! The same water goes round and round.",
}
const HELP := ["Look at what Pip is now, and what Pip must become at the next station. Tap the change between them.",
	"Pip waits at the gate. There is no hurry.",
	"Heat in: melting, evaporation. Heat out: condensation, freezing."]
const RIGHT := {
	"melting": "Melting! Heat went in, so Pip went from solid to liquid.",
	"freezing": "Freezing! Heat went out, so Pip went from liquid to solid.",
	"evaporation": "Evaporation! Heat went in, so Pip went from liquid to gas.",
	"condensation": "Condensation! Heat went out, so Pip went from gas to liquid.",
}

## Along one leg, station to station: where the gate stands, and where Pip waits for it.
const GATE := 0.5
const WAITS := 0.36

## Legs a second: at the start of each round, more for each right tap in a row, and at most.
const PACE := [0.34, 0.4, 0.5]
const PACE_MORE := 0.045
const PACE_MOST := 1.0

var rules := RULES.new()

## "turn", "gap" (a round is over), "question", "reply", "core", "done".
var mode := "turn"
var hub := Vector2.ZERO
var radius := 200.0
var flanks: Dictionary = {}
var lens := Rect2()
var talk := Rect2()

## How far Pip is along the leg, 0 to 1.
var along := 0.0

## The gate ahead has its right answer: Pip dashes through.
var ready_to_pass := false
var waited := false

## A short stop after a wrong tap, so tapping everything is no quicker than thinking.
var locked := 0.0
var flash := {}
var wait := 0.0
var aim := ""
var ask := 0
var answer_aim := 0
var replied := false
var core_time := 0.0
var _help_step := 0

## Wrong taps at the gates and wrong answers to Finn, since the screen was opened (the world counts them as a first try
## that went wrong).
var wrong := 0

## The cells of the Core's ring of parts, in art pixels from the middle, with the share of the way round each is at
## (0 to 1). Worked out once.
var _part_cells: Array = []

## Opens at a round, or at one of Finn's questions (start_question, 0 to 5), or at the Core starting once all are done
## (start_question 6 or more). The world keeps the finished rounds and the answered questions.
func present(start_round := 0, reduced_effects := false, start_question := -1) -> void:
	heading = "The Phaseworks Core"
	rules.restart()
	core_time = 0.0
	wrong = 0
	open_screen(reduced_effects)
	if start_question >= RULES.QUESTIONS.size():
		rules.start(RULES.ROUNDS.size() - 1)
		flash.clear()
		cheers.clear()
		dots.clear()
		_start_core()
	elif start_question >= 0:
		rules.start(floori(start_question / 2.0))
		flash.clear()
		cheers.clear()
		dots.clear()
		_ask(start_question)
	else:
		_begin(start_round)

func _begin(index: int) -> void:
	rules.start(index)
	mode = "turn"
	speaker = "Aster"
	along = 0.0
	ready_to_pass = false
	waited = false
	locked = 0.0
	_help_step = 0
	flash.clear()
	cheers.clear()
	dots.clear()
	aim = rules.choices()[0]
	progress_text = "Round %d of %d: %s" % [index + 1, RULES.ROUNDS.size(), RULES.ROUNDS[index].name]
	say(LINES["round%d" % index])

# ---------------------------------------------------------------- places

## Works out where everything stands for the current screen size.
func layout() -> void:
	var gap := 8.0 * unit
	var top := header.end.y + gap
	var strip := maxf(92.0, 124.0 * unit)
	var room := Rect2(safe.position.x, top, safe.size.x, safe.end.y - strip - gap - top)
	var flank := clampf(room.size.x * 0.23, 172.0, 420.0 * unit)
	flanks = {
		"out": Rect2(room.position, Vector2(flank, room.size.y)),
		"in": Rect2(Vector2(room.end.x - flank, room.position.y), Vector2(flank, room.size.y))
	}
	hub = room.get_center()
	# Room for a station outside the rim at each side.
	radius = minf(room.size.y, room.size.x - flank * 2 - gap * 2) / 2 / 1.25
	# The art's rim at a whole scale when one is near, and the places on the rim with it.
	radius = WHEEL_RIM * wheel_scale()
	hub = hub.round()
	var across := minf(room.size.x, 1100.0 * unit)
	lens = Rect2(size.x / 2 - across / 2, safe.end.y - strip, strip * 1.55, strip)
	talk = Rect2(lens.end.x + gap, lens.position.y, across - lens.size.x - gap, strip)
	_place_choices()

func _place_choices() -> void:
	place_answers(RULES.QUESTIONS[ask].choices.size())

## A button: heat out on the left and heat in on the right, one to a side or two.
func button_box(choice: String) -> Rect2:
	if choice in CONTENT.HEATS:
		return flanks[choice]
	var box: Rect2 = flanks[CONTENT.change_heat(choice)]
	var gap := 10.0 * unit
	var tall := (box.size.y - gap) / 2
	# The colder change is below, as solid is on the wheel.
	var low := choice in ["melting", "freezing"]
	return Rect2(box.position + Vector2(0, tall + gap if low else 0.0), Vector2(box.size.x, tall))

## A place on the rim: 0 solid at the bottom, 1 liquid on the right, 2 gas at the top, 3 liquid on the left.
func rim(at: float) -> Vector2:
	return hub + Vector2.from_angle(PI / 2 - at * PI / 2) * radius

func pip_at() -> Vector2:
	if mode == "core":
		return rim(fposmod(core_time * 0.8, 4.0) if not reduced else 0.0)
	return rim(rules.place + rules.way * along)

func pip_state() -> String:
	if mode == "core":
		return RULES.STATIONS[int(fposmod(core_time * 0.8 + 0.5, 4.0))] if not reduced else "solid"
	return rules.from_state() if rules.finished() or along < GATE else rules.to_state()

# ---------------------------------------------------------------- moves

func press(at: Vector2, _finger: bool) -> void:
	keys_used = false
	match mode:
		"question":
			_answer(answer_at(at))
		"reply":
			_after_reply()
		"core":
			if core_time > 1.5:
				_leave()
		"turn":
			for choice: String in rules.choices():
				if button_box(choice).has_point(at):
					choose(choice)
					return

func choose(choice: String) -> void:
	if mode != "turn" or ready_to_pass or locked > 0 or along >= GATE:
		return
	var needed: String = rules.change()
	var from: String = rules.from_state()
	var to: String = rules.to_state()
	var right := rules.answer(choice)
	flash[choice] = {"left": 0.35, "right": right}
	if right:
		ready_to_pass = true
		say(RIGHT[needed])
		sound("pop%d" % mini(rules.streak - 1, 11))
		return
	locked = 0.5
	sound("no")
	wrong += 1
	if choice in CONTENT.HEATS:
		say(
			"Heat %s makes particles %s. Pip is %s and must become %s." % [
				choice,
				"speed up" if choice == "in" else "slow down",
				from,
				to
			]
		)
		return
	for slot: String in CONTENT.DIAGRAM:
		var row: Dictionary = CONTENT.DIAGRAM[slot]
		if row.change != choice:
			continue
		if row.from != from:
			say(
				"%s starts from a %s, but Pip is %s." % [
					CONTENT.CHANGE_NAMES[choice],
					row.from,
					("a " + from) if RULES.ROUNDS[rules.index].named else ("not a " + row.from)
				]
			)
		else:
			say("%s makes a %s. Look again at the next station." % [CONTENT.CHANGE_NAMES[choice], row.to])

## The arrow keys or the D-pad move the chosen place by one.
func move_focus(by: Vector2i) -> void:
	keys_used = true
	if mode == "question":
		answer_aim = posmod(answer_aim + by.y, answer_boxes.size())
		return
	if mode != "turn":
		return
	if aim in CONTENT.HEATS:
		if by.x != 0:
			aim = "in" if by.x > 0 else "out"
		return
	# Two by two: evaporation and melting on the right, condensation and freezing on the left.
	var heat := CONTENT.change_heat(aim)
	var low := aim in ["melting", "freezing"]
	if by.x != 0:
		heat = "in" if by.x > 0 else "out"
	if by.y != 0:
		low = by.y > 0
	aim = ("melting" if low else "evaporation") if heat == "in" else ("freezing" if low else "condensation")

## The accept key or gamepad button: uses what is chosen.
func accept() -> void:
	keys_used = true
	match mode:
		"question":
			_answer(answer_aim)
		"reply":
			_after_reply()
		"core":
			if core_time > 1.5:
				_leave()
		"turn":
			choose(aim)

## Shows how the puzzle is played.
func help() -> void:
	if mode != "turn":
		return
	say(HELP[_help_step])
	_help_step = mini(_help_step + 1, HELP.size() - 1)

func _ask(number: int) -> void:
	ask = number
	mode = "question"
	speaker = "Finn"
	answer_aim = 0
	progress_text = "Finn's question %d of %d" % [number + 1, RULES.QUESTIONS.size()]
	_place_choices()

func _answer(choice: int) -> void:
	if mode != "question" or choice < 0:
		return
	var row: Dictionary = RULES.QUESTIONS[ask]
	replied = choice == row.correct
	mode = "reply"
	say(row.feedback[choice])
	sound("right" if replied else "tap")
	if not replied:
		wrong += 1
	answered.emit(row.id, replied)

## Two questions after each round, then the next round, or the Core.
func _after_reply() -> void:
	sound("tap")
	if ask % 2 == 0:
		_ask(ask + 1)
	elif rules.index + 1 < RULES.ROUNDS.size():
		_begin(rules.index + 1)
	else:
		_start_core()

func _start_core() -> void:
	mode = "core"
	speaker = "Aster"
	core_time = 0.0
	progress_text = "The Core starts!"
	say(LINES.core)
	sound("solved")
	splash(hub, 40, GOLD, 2.2)

func _leave() -> void:
	mode = "done"
	sound("leave")
	solved.emit()

# ---------------------------------------------------------------- time

func pace() -> float:
	return minf(PACE_MOST, PACE[rules.index] + PACE_MORE * rules.streak)

## Moves the puzzle's own animation on. Called every frame by the base class.
func step(delta: float) -> void:
	locked = maxf(0.0, locked - delta)
	for choice: String in flash.keys():
		flash[choice].left -= delta
		if flash[choice].left <= 0:
			flash.erase(choice)
	if mode == "core":
		core_time += delta
		return
	if mode == "gap":
		wait += delta
		if wait > 2.0:
			_ask(rules.index * 2)
			round_finished.emit(rules.index)
		return
	if mode != "turn":
		return
	var before := along
	if ready_to_pass:
		along = 1.0 if reduced else minf(1.0, along + delta * (pace() * 3.2 if along < GATE else pace() * 1.8))
	else:
		along = WAITS if reduced else minf(WAITS, along + delta * pace())
		if along >= WAITS and before < WAITS and not reduced:
			waited = false
		elif along >= WAITS and not waited and not reduced:
			# Only a real wait slows the wheel, not the moment Pip arrives.
			wait += delta
			if wait > 1.2:
				waited = true
				rules.slow()
	if along < WAITS:
		wait = 0.0
	if before < GATE and along >= GATE:
		_through()
	if along >= 1.0:
		_arrive()

func _through() -> void:
	var to: String = rules.to_state()
	sound("warm" if CONTENT.change_heat(rules.change()) == "in" else "cool")
	splash(rim(rules.place + rules.way * GATE), 12, STATE_COLOUR[to], 1.2)

func _arrive() -> void:
	var back := rules.go_on()
	# One shout at a time over the Core.
	cheers.clear()
	along = 0.0
	ready_to_pass = false
	waited = false
	wait = 0.0
	if rules.finished():
		mode = "gap"
		sound("win")
		if not reduced:
			cheer("Round done!", hub)
		return
	if back:
		say(LINES.back)
		sound("gurgle")
		if not reduced:
			cheer("Back!", hub)
	elif rules.streak in [5, 10, 15, 20, 25] and not reduced:
		cheer("%d in a row!" % rules.streak, hub)

# ---------------------------------------------------------------- pictures

## Draws the puzzle. The base class calls it inside _draw.
func paint() -> void:
	if mode in ["question", "reply"]:
		var row: Dictionary = RULES.QUESTIONS[ask]
		paint_question(row.prompt, row.choices, answer_aim, mode == "reply")
		return
	_paint_wheel()
	_paint_core()
	for k in 4:
		_paint_station(k)
	if mode != "core" and mode != "done":
		_paint_gates()
		for choice: String in rules.choices():
			_paint_button(choice)
	_paint_pip(pip_at(), pip_state())
	_paint_lens()
	bubble(talk)
	if mode == "core" and core_time > 1.5:
		text("Tap to go on", Vector2(flanks["in"].get_center().x, hub.y), BODY, GOLD)
	paint_cheers()

## The wheel's scale: the rim of pz_wheel is WHEEL_RIM art pixels out. A whole scale when one is a little smaller
## than the room allows, so the pixels stay square; otherwise the exact fit.
func wheel_scale() -> float:
	var fit := radius / WHEEL_RIM
	var whole := floorf(fit)
	return whole if whole >= 1.0 and (fit - whole) / fit <= 0.25 else fit

## One frame of a sheet centred on a point, at the wheel's scale.
func _sprite(group: String, tag: String, at: Vector2) -> void:
	var sheet := PIXEL.sheet(group)
	if sheet.texture == null:
		return
	var extent: Vector2 = sheet.cell * wheel_scale()
	draw_texture_rect_region(sheet.texture, Rect2((at - extent / 2).round(), extent), PIXEL.region(group, tag))

func _paint_wheel() -> void:
	# The paddles show the turn of the wheel and its speed: a frame every 5 degrees, twelve paddles repeat every 30.
	var turn := 0.0
	if not reduced:
		turn = core_time * 1.2 if mode == "core" else (rules.place + rules.way * along) * PI / 2
	_sprite("pz_wheel", "t%d" % posmod(roundi(rad_to_deg(turn) / 5.0), 6), hub)

func _parts_ring() -> Array:
	if not _part_cells.is_empty():
		return _part_cells
	var reach := ceili(PARTS_OUT)
	for y in range(-reach, reach):
		for x in range(-reach, reach):
			var middle := Vector2(x + 0.5, y + 0.5)
			var r := middle.length()
			if r < PARTS_IN or r > PARTS_OUT:
				continue
			_part_cells.append([Vector2(x, y), fposmod(middle.angle() + PI / 2, TAU) / TAU])
	return _part_cells

## The Core fills one part for every gate passed.
func _paint_core() -> void:
	var s := wheel_scale()
	var full := float(rules.passed) / RULES.total()
	if mode == "core":
		full = 1.0
	if mode == "core":
		_sprite("pz_core", "on%d" % (0 if reduced else posmod(floori(core_time * 6), 4)), hub)
	else:
		_sprite("pz_core", "fill%d" % floori(full * 8), hub)
	var parts := RULES.total()
	var lit := parts if mode == "core" else rules.passed
	var cell := Vector2(ceilf(s), ceilf(s))
	for pair: Array in _parts_ring():
		var share: float = pair[1] * parts
		# A gap of a pixel or so between parts.
		if share - floorf(share) < 0.12:
			continue
		draw_rect(Rect2(hub + pair[0] * s, cell), GOLD if floori(share) < lit else PART_DARK)
	if mode == "core":
		return
	var r := radius * 0.46
	text("The Core", hub - Vector2(0, r * 0.32), BODY, INK)
	text("%d%%" % floori(full * 100), hub + Vector2(0, r * 0.08), 30, GOLD)
	if rules.streak > 1:
		text("%d in a row" % rules.streak, hub + Vector2(0, r * 0.5), SMALL, INK)

func _paint_station(k: int) -> void:
	var at := rim(k)
	var state: String = RULES.STATIONS[k]
	var r := radius * 0.235
	var next: bool = mode == "turn" and k == rules.ahead()
	var named: bool = RULES.ROUNDS[rules.index].named or mode == "core"
	if next:
		_sprite("pz_station", "next%d" % (0 if reduced or sin(time * 6) < 0 else 1), at)
	_sprite("pz_station", state if named else "plain", at)
	particles(state, at, r * 0.0085)
	if not named:
		return
	var px := font_size(SMALL)
	var words := state.capitalize()
	var plate := Vector2(FONT.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x + 10, px * 1.25)
	# Outside the glass, so it hides no particles: under it, but over the lowest one.
	var middle := at + Vector2(0, (r + plate.y * 0.62) * (-1.0 if k == 0 else 1.0))
	draw_rect(Rect2(middle - plate / 2, plate), BACK)
	text(words, middle, SMALL, STATE_COLOUR[state])

func _paint_gates() -> void:
	for k in 4:
		var at := rim(k + GATE)
		var out := (at - hub).normalized()
		var ahead: bool = mode == "turn" and posmod(rules.place if rules.way > 0 else rules.place - 1, 4) == k
		var open: bool = ahead and (ready_to_pass or along >= GATE)
		# Two posts across the rim, and a bar between them until the answer is right. Gates 0 and 2 run top left to
		# bottom right ("back"), 1 and 3 bottom left to top right ("slash").
		_sprite(
			"pz_wgate",
			"%s_%s" % ["back" if k % 2 == 0 else "slash", "open" if open else ("ahead" if ahead else "idle")],
			at
		)
		if not ahead or open:
			continue
		# The way Pip is going, just inside the rim.
		var along_rim := out.orthogonal() * (
			1.0 if (
				rim(rules.place + rules.way * 0.6) - rim(rules.place + rules.way * 0.4)
			).dot(out.orthogonal()) > 0 else -1.0
		)
		_sprite(
			"pz_wgate",
			"arrow_%s%s" % ["s" if along_rim.y > 0 else "n", "e" if along_rim.x > 0 else "w"],
			hub + out * radius * 0.72
		)

func _paint_button(choice: String) -> void:
	var box := button_box(choice)
	var heat: String = choice if choice in CONTENT.HEATS else CONTENT.change_heat(choice)
	var shown: Dictionary = flash.get(choice, {})
	var focused := keys_used and aim == choice
	var look := "ready" if focused else ("lit" if not shown.is_empty() and shown.right else "idle")
	nine("pz_shelf_" + heat, look, box)
	# Waiting (after a wrong tap, or while Pip goes through) and a wrong tap darken the button.
	if (not shown.is_empty() and not shown.right) or (shown.is_empty() and (locked > 0 or ready_to_pass)):
		draw_rect(box.grow(-art_scale()), Color(BACK, 0.45))
	var tall := box.size.y
	if choice in CONTENT.HEATS:
		# The drop with heat going into it, or out of it, as on the sorter's shelves.
		var grow := 2 if box.size.x >= 48 * art_scale() * 2.4 else 1
		art("pz_shelf_icon", heat, box.position + Vector2(box.size.x / 2, tall * 0.36), grow)
		text(CONTENT.HEAT_NAMES[heat], box.position + Vector2(box.size.x / 2, tall * 0.62), 28)
		return
	text(CONTENT.CHANGE_NAMES[choice], box.get_center() - Vector2(0, tall * 0.08), TASK)
	# The last round leaves the heat out of it: the name is enough.
	if RULES.ROUNDS[rules.index].named:
		text(
			CONTENT.HEAT_NAMES[heat],
			box.get_center() + Vector2(0, tall * 0.2),
			SMALL,
			Color("ffdf9a") if heat == "in" else Color("dcefff")
		)
	if not shown.is_empty() and not shown.right:
		text("X", box.position + Vector2(box.size.x * 0.5, tall * 0.18), TASK, Color("f08a7c"))

func _paint_pip(at: Vector2, state: String) -> void:
	if locked > 0 and not reduced:
		at.x += sin(locked * 60) * 5 * unit
	var form: String = {"solid": "ice", "liquid": "drop", "gas": "vapour"}[state]
	art(
		"cast/pip",
		form,
		(at - Vector2(0, 4 * art_scale())).snapped(Vector2.ONE * art_scale()),
		2,
		Color.WHITE,
		0 if reduced else int(time / 0.26)
	)

func _paint_lens() -> void:
	nine("pz_lens", "idle", lens)
	var state := pip_state()
	particles(state, Vector2(lens.position.x + lens.size.y * 0.5, lens.get_center().y), lens.size.y / 190.0)
	var x := (lens.position.x + lens.size.y + lens.end.x) / 2 - 4 * unit
	text("Pip", Vector2(x, lens.get_center().y - font_size(SMALL) * 0.6), SMALL)
	# In the last round the player reads Pip's particles.
	if RULES.ROUNDS[rules.index].named or mode == "core":
		text(state, Vector2(x, lens.get_center().y + font_size(SMALL) * 0.8), SMALL, STATE_COLOUR[state])
