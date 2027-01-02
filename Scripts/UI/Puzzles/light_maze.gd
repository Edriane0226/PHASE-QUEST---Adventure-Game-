class_name LightMaze
extends "res://Scripts/UI/Puzzles/puzzle_screen.gd"
## The light maze (The Diagram Door): turn mirrors and put change tiles in the gates, so one beam goes from the ice
## lamp to water, to vapour and back. The beam carries a state of water: squares for solid, drops for liquid, loose
## dots for gas. After three rooms its way is the change-of-state diagram; the player adds "Heat in" or "Heat out" to
## each arrow and the door opens. The rules are light_maze_rules.gd's; the diagram is checked by heat_particles.gd.
## The art is built by tools/art/pixel_v1/build_puzzle_maze.lua: floor and wall tiles, mirrors at four drawn angles (a
## turn shows the angle between for a moment), gates, the round state lamps, the beam's marks, the tray's tiles, the
## door and its button. The beam and the diagram's arrows are drawn in whole art pixels here (pixel_bar, pixel_arrow
## in puzzle_screen.gd). Moves: tap a mirror to turn it; drag a tile to a gate, or tap the tile and then the gate; tap
## a full gate to empty it.

const RULES := preload("res://Scripts/Content/Puzzles/light_maze_rules.gd")
const CONTENT := preload("res://Scripts/Content/Learning/heat_particles.gd")

## A room is solved, the moment it is; the light still runs its way.
signal room_finished(index: int)

## The whole diagram is right, with the form the Journal keeps. The door is only starting to open.
signal diagram_right(placed: Dictionary)

## Every room is drawn at the size the largest needs, so the cells never shrink under a finger.
const MOST := Vector2i(7, 5)

## The light's colours, from the palette (blue6, ice4, amber5): the same as the lamps and marks in the art.
const LIGHT := {"solid": Color("dcefff"), "liquid": Color("6cc6cf"), "gas": Color("fff0a3")}
const FLOOR := Color("13273f")
const GLASS := Color("3c5c7c")
const IN_COLOUR := Color("b8452f")
const OUT_COLOUR := Color("2e6fb0")

## How fast the light runs, in cells a second.
const PACE := 8.0
const SWING := 0.16

## The heat tags as they stand on the page: two above the states, two below.
const TAG_ORDER := ["solid_liquid", "liquid_gas", "liquid_solid", "gas_liquid"]
const DOOR_AIM := 4
const LINES := {
	"room0": "The light starts as a solid. Turn the mirrors to aim it. Put a change tile in the gate, so the light reaches the Liquid lamp as a liquid.",
	"room1": "Two changes this time: solid to liquid, then liquid to gas. Light every lamp.",
	"room2": "All the way round: solid to liquid to gas, and then back to solid.",
	"round": "Solid, liquid, gas and back to solid. The light went all the way round!",
	"tags": "You made a change-of-state diagram! At each arrow, does heat go in or out? Tap a tag to choose.",
	"open": "A diagram shows the state a change starts from, the change, and the state it ends in. The door is open!",
}
const HELP := [
	"Tap a mirror to turn it. Drag a change tile into an empty gate.",
	"A gate lets the light through only if its change starts from the light's state. Melting needs a solid, for example.",
	"Melting starts from a solid. Condensation starts from a gas. Evaporation and freezing start from a liquid."
]
const RIGHT := {
	"melting": "Melting: solid to liquid. Now the light is a liquid.",
	"freezing": "Freezing: liquid to solid. Now the light is a solid.",
	"evaporation": "Evaporation: liquid to gas. Now the light is a gas.",
	"condensation": "Condensation: gas to liquid. Now the light is a liquid.",
}

var rules := RULES.new()

## "play", "shine" (the beam runs its solved way), "clear", "tags" (heat on the diagram), "open" (the door), "done".
var mode := "play"
var board := Rect2()
var cell := 60.0
var tray := Rect2()
var side := Rect2()
var beam: Dictionary = {}

## How many steps of the beam the light has run.
var head := 0.0
var reached := 0
var told := false

## The tile in hand, "" for none.
var held := ""
var pressing := false
var dragging := false

## The tile was already in hand when pressed again: letting go puts it back.
var again := false
var pressed_at := Vector2.ZERO
var finger := Vector2.ZERO

## Mirrors still swinging round: cell to time left.
var swing: Dictionary = {}
var wait := 0.0

## The focus for keys: a cell, or a tile's name.
var aim: Variant = null

## Arrow to "in" or "out", on the diagram page.
var tags: Dictionary = {}
var tag_aim := 0

## Tiles that did not fit and heat tags that were wrong, since the screen was opened.
var wrong := 0

## The door, 0 shut to 1 open.
var opened := 0.0
var _help_step := 0

## The level opens it on the first room not finished, or (3) on the diagram once all three are.
func present(start_room := 0, reduced_effects := false) -> void:
	heading = "The Diagram Door"
	wrong = 0
	rules.start(start_room)
	open_screen(reduced_effects)
	_begin(mini(start_room, RULES.ROOMS.size() - 1))
	if start_room >= RULES.ROOMS.size():
		_page()

func _begin(index: int) -> void:
	rules.start(index)
	mode = "play"
	held = ""
	pressing = false
	dragging = false
	aim = null
	_help_step = 0
	swing.clear()
	cheers.clear()
	dots.clear()
	progress_text = "Room %d of %d: %s" % [index + 1, RULES.ROOMS.size(), RULES.ROOMS[index].name]
	say(LINES["room%d" % index])
	head = 0.0
	reached = 0
	beam = {}
	layout()
	_relight()
	# The light's first dead end is part of the picture, not the player's mistake.
	told = true

## Works the beam out again. The light runs on from the first place it changed.
func _relight() -> void:
	var before: Array = beam.get("steps", [])
	beam = rules.trace()
	var same := 0
	while same < mini(before.size(), beam.steps.size()) and before[same] == beam.steps[same]:
		same += 1
	head = minf(head, maxi(0, same - 1))
	reached = mini(reached, maxi(0, same - 1))
	told = false
	if beam.won:
		mode = "shine"
		held = ""
		pressing = false
		dragging = false
	if reduced:
		head = _length()
	if beam.won:
		room_finished.emit(rules.index)

# ---------------------------------------------------------------- places

## Works out where everything stands for the current screen size.
func layout() -> void:
	var gap := 8.0 * unit
	var top := header.end.y + gap
	var room := Rect2(safe.position.x, top, safe.size.x, safe.end.y - top)
	var flank := clampf(room.size.x * 0.215, 172.0, 400.0 * unit)
	var middle := Rect2(room.position.x + flank + gap, room.position.y, room.size.x - (flank + gap) * 2, room.size.y)
	cell = floorf(minf(middle.size.x / MOST.x, middle.size.y / MOST.y))
	var extent := Vector2(rules.across, rules.down) * cell
	board = Rect2(middle.get_center() - extent / 2, extent)
	tray = Rect2(room.position, Vector2(flank, room.size.y))
	side = Rect2(room.end.x - flank, room.position.y, flank, room.size.y)

## The box on the screen of one board cell.
func box_of(at: Vector2i) -> Rect2:
	return Rect2(board.position + Vector2(at) * cell, Vector2(cell, cell))

## The middle on the screen of one board cell.
func middle_of(at: Vector2i) -> Vector2:
	return box_of(at).get_center()

func tile_box(change: String) -> Rect2:
	var k: int = rules.tiles().find(change)
	var gap := 8.0 * unit
	var top := font_size(SMALL) * 1.8
	var tall := minf((tray.size.y - top) / 4 - gap, 104 * unit + 8)
	return Rect2(tray.position + Vector2(0, top + k * (tall + gap)), Vector2(tray.size.x, tall))

func lens() -> Rect2:
	var wide := minf(side.size.x, side.size.y * 0.42)
	return Rect2(side.get_center().x - wide / 2, side.end.y - wide, wide, wide)

func talk() -> Rect2:
	return Rect2(side.position, Vector2(side.size.x, side.size.y - lens().size.y - 6))

## The diagram page: three states in a row, four arrows with their heat tags, and the button that opens the door.
func state_box(state: String) -> Rect2:
	var room := safe.end.y - header.end.y
	var tall := room * 0.29
	var k := CONTENT.STATES.find(state)
	return Rect2(
		size.x / 2 + (k - 1) * minf(size.x * 0.33, room * 0.9) - tall / 2,
		header.end.y + room * 0.39 - tall / 2,
		tall,
		tall
	)

func tag_box(slot: String) -> Rect2:
	var row: Dictionary = CONTENT.DIAGRAM[slot]
	var middle := (state_box(row.from).get_center() + state_box(row.to).get_center()) / 2
	var extent := Vector2(maxf(120, 170 * unit), maxf(TARGET, 54 * unit))
	var up := -1.0 if row.heat == "in" else 1.0
	return Rect2(middle + Vector2(0, up * (state_box("solid").size.y * 0.5 + extent.y * 0.56)) - extent / 2, extent)

func door_box() -> Rect2:
	var extent := Vector2(maxf(130, 220 * unit), maxf(TARGET, 58 * unit))
	return Rect2(Vector2(size.x / 2, tag_box("liquid_solid").get_center().y) - extent / 2, extent)

func page_talk() -> Rect2:
	var wide := minf(safe.size.x, 900 * unit)
	var top := door_box().end.y + 8 * unit
	return Rect2(size.x / 2 - wide / 2, top, wide, safe.end.y - top)

# ---------------------------------------------------------------- moves

func press(at: Vector2, _finger: bool) -> void:
	keys_used = false
	match mode:
		"tags":
			for slot: String in CONTENT.SLOTS:
				if tag_box(slot).has_point(at):
					_tag(slot)
					return
			if door_box().has_point(at):
				_try_door()
		"open":
			_leave()
		"play":
			for change: String in rules.tiles():
				if rules.in_tray(change) and tile_box(change).has_point(at):
					again = held == change
					held = change
					sound("pick")
					_hold(at)
					return
			if board.has_point(at):
				_use(Vector2i((at - board.position) / cell), at)

## A tap on a cell: turn a mirror, fill a gate with the tile in hand, or take its tile back.
func _use(at: Vector2i, where: Vector2) -> void:
	if rules.mirrors.has(at):
		rules.turn(at)
		sound("turn")
		if not reduced:
			swing[at] = SWING
		_relight()
	elif rules.gates.has(at):
		if not held.is_empty():
			_put(at)
			return
		held = rules.take(at)
		if held.is_empty():
			return
		again = false
		sound("pick")
		_relight()
		if not keys_used:
			_hold(where)

func _hold(at: Vector2) -> void:
	pressed_at = at
	finger = at
	pressing = true
	dragging = false

func _put(at: Vector2i) -> void:
	if not rules.place(held, at):
		return
	held = ""
	sound("place")
	_relight()

## A finger or the mouse moves while held down.
func drag(at: Vector2) -> void:
	finger = at
	if pressing and not held.is_empty() and at.distance_to(pressed_at) > 10:
		dragging = true

func release(at: Vector2) -> void:
	if not pressing:
		return
	pressing = false
	if not dragging:
		if again:
			held = ""
		return
	dragging = false
	var near := gate_near(at)
	if near.x >= 0:
		_put(near)
	else:
		held = ""

## The gate a dropped tile falls in: the nearest one within a cell, or (-1, -1).
func gate_near(at: Vector2) -> Vector2i:
	var best := Vector2i(-1, -1)
	var far := cell
	for gate: Vector2i in rules.gates:
		var away := middle_of(gate).distance_to(at)
		if away < far:
			far = away
			best = gate
	return best

## Where the keys can go: each mirror and gate, and each tile in the tray.
func _targets() -> Dictionary:
	var found := {}
	for at: Vector2i in rules.mirrors:
		found[at] = middle_of(at)
	for at: Vector2i in rules.gates:
		found[at] = middle_of(at)
	for change: String in rules.tiles():
		if rules.in_tray(change):
			found[change] = tile_box(change).get_center()
	return found

## The arrow keys or the D-pad move the chosen place by one.
func move_focus(by: Vector2i) -> void:
	keys_used = true
	if mode == "tags":
		if tag_aim == DOOR_AIM:
			if by.x != 0:
				tag_aim = 3 if by.x > 0 else 2
			elif by.y < 0:
				tag_aim = 0
		elif by.y != 0:
			tag_aim = DOOR_AIM if by.y > 0 and tag_aim >= 2 else tag_aim % 2 + (2 if by.y > 0 else 0)
		elif tag_aim >= 2 and by.x == (1 if tag_aim == 2 else -1):
			tag_aim = DOOR_AIM
		else:
			tag_aim = tag_aim / 2 * 2 + (1 if by.x > 0 else 0)
		return
	if mode != "play":
		return
	var found := _targets()
	if aim == null or not found.has(aim):
		aim = found.keys()[0]
		return
	var here: Vector2 = found[aim]
	var best := INF
	var next: Variant = aim
	for key: Variant in found:
		var off: Vector2 = found[key] - here
		var along := off.dot(Vector2(by))
		if along < 4:
			continue
		var cost := along + absf(off.dot(Vector2(by).orthogonal())) * 2.0
		if cost < best:
			best = cost
			next = key
	aim = next

## The accept key or gamepad button: uses what is chosen.
func accept() -> void:
	keys_used = true
	match mode:
		"tags":
			if tag_aim == DOOR_AIM:
				_try_door()
			else:
				_tag(TAG_ORDER[tag_aim])
		"open":
			_leave()
		"play":
			if aim is String and rules.in_tray(aim):
				held = aim
				sound("pick")
				# Straight to a gate that still needs a tile.
				for at: Vector2i in rules.gates:
					if rules.gates[at] == "":
						aim = at
						break
			elif aim is Vector2i:
				_use(aim, Vector2.ZERO)

## Shows how the puzzle is played.
func help() -> void:
	if mode != "play":
		return
	say(HELP[_help_step])
	_help_step = mini(_help_step + 1, HELP.size() - 1)

func _tag(slot: String) -> void:
	tags[slot] = "out" if tags.get(slot, "") == "in" else "in"
	sound("warm" if tags[slot] == "in" else "cool")

func ready_to_open() -> bool:
	return CONTENT.SLOTS.all(func(slot): return tags.has(slot))

## The finished diagram, in the form the Journal keeps.
func diagram() -> Dictionary:
	var placed := {}
	for slot: String in CONTENT.SLOTS:
		placed[slot] = {"change": CONTENT.DIAGRAM[slot].change, "heat": tags.get(slot, "")}
	return placed

## Checks the whole diagram. A wrong tag comes off, with the reason for the first; the right ones stay.
func _try_door() -> void:
	if mode != "tags" or not ready_to_open():
		return
	var result := CONTENT.check_diagram(diagram())
	if result.correct:
		mode = "open"
		opened = 1.0 if reduced else 0.0
		say(LINES.open)
		sound("win")
		diagram_right.emit(diagram())
		return
	wrong += 1
	var why := ""
	for slot: String in TAG_ORDER:
		if result.slots[slot].result == "right":
			continue
		tags.erase(slot)
		if why.is_empty():
			why = result.slots[slot].why
			tag_aim = TAG_ORDER.find(slot)
	say(why)
	sound("no")

func _leave() -> void:
	if opened < 1.0:
		return
	mode = "done"
	sound("leave")
	solved.emit()

# ---------------------------------------------------------------- time

## The beam's whole run in steps; it goes half a cell further when something stops it.
func _length() -> float:
	return beam.steps.size() - 1 + (0.0 if beam.end == "goal" else 0.5)

## Moves the puzzle's own animation on. Called every frame by the base class.
func step(delta: float) -> void:
	for at: Vector2i in swing.keys():
		swing[at] -= delta
		if swing[at] <= 0:
			swing.erase(at)
	if mode == "open":
		opened = minf(1.0, opened + delta * 0.8)
	if mode not in ["play", "shine", "clear"] or beam.is_empty():
		return
	head = minf(_length(), head + delta * PACE)
	while reached < mini(int(head), beam.steps.size() - 1):
		reached += 1
		_arrive(beam.steps[reached])
	if head >= _length() and not told:
		told = true
		_stopped()
	if mode == "clear":
		wait += delta
		if wait > 2.2:
			_cleared()

## The light has come through a cell.
func _arrive(row: Dictionary) -> void:
	if rules.gates.has(row.cell):
		say(RIGHT[rules.gates[row.cell]])
		sound("pop%d" % mini(reached, 11))
		splash(middle_of(row.cell), 8, LIGHT[row.state])
	elif rules.lamps.has(row.cell):
		sound("pop%d" % mini(reached, 11))
		splash(middle_of(row.cell), 12, GOLD, 1.3)

func _stopped() -> void:
	if beam.won:
		mode = "clear"
		wait = 0.0
		sound("win")
		if rules.index == 2:
			say(LINES.round)
		# Beside the board, so the lit way stays in full view.
		if not reduced:
			cheer("All lit!", Vector2(side.get_center().x, lens().position.y - 4 * unit))
		return
	var state: String = beam.state
	match beam.end:
		"gate":
			wrong += 1
			var change: String = rules.gates[beam.stop]
			say(
				"%s starts from a %s, but this light is a %s. Try another tile here." % [
					CONTENT.CHANGE_NAMES[change],
					RULES.row_of(change).from,
					state
				]
			)
			sound("no")
			splash(middle_of(beam.stop), 10, LIGHT[state])
		"lamp":
			say(
				"This lamp needs a %s, but the light is still a %s. Try a different change before this lamp." % [
					rules.lamps[beam.stop],
					state
				]
			)
			sound("no")
			splash(middle_of(beam.stop), 10, LIGHT[state])
		"empty":
			say("This gate is empty. The light is a %s. Which change starts from a %s?" % [state, state])
		"goal":
			say("Not yet! Light every lamp first, then send the light to the exit.")

func _cleared() -> void:
	var index := rules.index
	if index + 1 < RULES.ROOMS.size():
		_begin(index + 1)
	else:
		_page()

## The diagram the light has drawn, waiting for its heat.
func _page() -> void:
	mode = "tags"
	tags.clear()
	tag_aim = 0
	opened = 0.0
	cheers.clear()
	progress_text = "The diagram"
	say(LINES.tags)

# ---------------------------------------------------------------- pictures (simple art)

## Draws the puzzle. The base class calls it inside _draw.
func paint() -> void:
	if mode in ["tags", "open", "done"]:
		_paint_page()
		return
	_paint_room()
	_paint_beam()
	for at: Vector2i in rules.mirrors:
		_paint_mirror(at)
	for at: Vector2i in rules.gates:
		_paint_gate(at)
	for at: Vector2i in rules.lamps:
		_paint_lamp(at)
	_paint_tray()
	_paint_side()
	if keys_used and mode == "play" and aim != null and _targets().has(aim):
		draw_rect((box_of(aim) if aim is Vector2i else tile_box(aim)).grow(2), Color.WHITE, false, 4)
	if dragging:
		# Above the finger, so the finger does not hide it.
		var extent := Vector2(tray.size.x * 0.8, cell * 0.6)
		_paint_tile(held, Rect2(finger - Vector2(extent.x / 2, extent.y + cell * 0.2), extent), true, false)
	paint_cheers()

func _paint_room() -> void:
	nine("pz_tank", "idle", board.grow(3 * art_scale()))
	for y in rules.down:
		for x in rules.across:
			var at := Vector2i(x, y)
			var box := box_of(at)
			draw_rect(box, FLOOR)
			PIXEL.frame(
				self,
				"pz_maze_tile",
				"wall" if rules.walls.has(at) else ("floor_a" if (x + y) % 2 == 0 else "floor_b"),
				box
			)

## Where the light is after "along" steps.
func _point(along: float) -> Vector2:
	var k := mini(int(along), beam.steps.size() - 1)
	return middle_of(beam.steps[k].cell) + Vector2(beam.steps[k].way) * cell * (along - k)

## True once the light has come through a cell.
func _shone(at: Vector2i) -> bool:
	for k in mini(int(head) + 1, beam.steps.size()):
		if beam.steps[k].cell == at:
			return true
	return false

func _paint_beam() -> void:
	for k in beam.steps.size():
		if k >= head:
			break
		var to := head if k == beam.steps.size() - 1 else minf(head, k + 1.0)
		var colour: Color = LIGHT[beam.steps[k].state]
		var from := _point(k)
		# Not _point(to): at a whole step that is the next cell, reached straight on from this one.
		var end: Vector2 = from + Vector2(beam.steps[k].way) * cell * (to - k)
		# A glow three art pixels each side, then the bright core, all in whole art pixels.
		pixel_bar(from, end, 8, Color(colour, 0.22))
		pixel_bar(from, end, 2, colour)
	# Marks run along the beam and say what it carries without its colour.
	var run := 0.5 if reduced else fposmod(time * 1.6, 1.0)
	for k in beam.steps.size():
		if k + run < head:
			_mark(beam.steps[k].state, _point(k + run), cell * 0.115)
	_mark(beam.steps[mini(int(head), beam.steps.size() - 1)].state, _point(head), cell * 0.16)

## A state's mark: a square for solid, a drop for liquid, loose dots for gas.
## The art (pz_marks) is 12 pixels; a mark asked for at twice the usual size is drawn at twice the scale.
func _mark(state: String, at: Vector2, r: float) -> void:
	art("pz_marks", state, at, 2 if r >= cell * 0.15 and cell >= 24 * art_scale() * 2.5 else 1)

func _paint_mirror(at: Vector2i) -> void:
	var angle := PI / 4 if rules.mirrors[at] else -PI / 4
	if swing.has(at):
		angle -= PI / 2 * swing[at] / SWING
	# Four drawn angles, 45 degrees apart: the nearest one (screen y points down, so +45 degrees is "\").
	var step := posmod(roundi(angle / (PI / 4)), 4)
	PIXEL.frame(self, "pz_mirror", ["h", "d135", "v", "d45"][step], box_of(at))

func _paint_gate(at: Vector2i) -> void:
	var box := box_of(at).grow(-cell * 0.1)
	var middle := box.get_center()
	var change: String = rules.gates[at]
	if change.is_empty():
		var near := not held.is_empty() and (not dragging or gate_near(finger) == at)
		PIXEL.frame(self, "pz_gate", "near" if near else "empty", box)
		text("?", middle, 34, GOLD)
		return
	var passed := _shone(at)
	var bad: bool = beam.end == "gate" and beam.stop == at and head >= _length()
	PIXEL.frame(self, "pz_gate", "passed" if passed else ("bad" if bad else "set"), box)
	if passed:
		# What the change did, shown only once the light is through.
		var row := RULES.row_of(change)
		var lift := Vector2(0, -cell * 0.1)
		_mark(row.from, middle + lift - Vector2(cell * 0.24, 0), cell * 0.1)
		_mark(row.to, middle + lift + Vector2(cell * 0.24, 0), cell * 0.1)
		pixel_arrow(middle + lift - Vector2(cell * 0.11, 0), middle + lift + Vector2(cell * 0.11, 0), INK, 1)
	elif bad:
		text("X", middle - Vector2(0, cell * 0.1), 32, Color("ff8a70"))
	_label(CONTENT.CHANGE_NAMES[change], at, INK)

## A name plate along the bottom of a cell; a long name may stand out a little on both sides.
func _label(words: String, at: Vector2i, colour: Color) -> void:
	var px := font_size(SMALL)
	var extent := Vector2(FONT.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x + 8, px * 1.25)
	var plate := Rect2(Vector2(middle_of(at).x - extent.x / 2, box_of(at).end.y - extent.y), extent)
	draw_rect(plate, BACK)
	text(words, plate.get_center(), SMALL, colour)

func _paint_lamp(at: Vector2i) -> void:
	var middle := middle_of(at)
	var state: String = rules.lamps[at]
	var lit := _shone(at)
	var r := cell * 0.44
	PIXEL.frame(self, "pz_lamp", state if lit else "off", box_of(at))
	particles(state, middle - Vector2(0, r * 0.12), r * 0.0075)
	_label(state.capitalize(), at, LIGHT[state] if lit else INK)

func _paint_tray() -> void:
	text("Changes", Vector2(tray.get_center().x, tray.position.y + font_size(SMALL) * 0.8), SMALL, GOLD)
	for change: String in rules.tiles():
		var box := tile_box(change)
		# The first room shows what each change does; after that the name is enough to go on.
		if rules.in_tray(change) and not (dragging and held == change):
			_paint_tile(change, box, held == change, rules.index == 0)
		else:
			nine("pz_tile", "empty", box)

func _paint_tile(change: String, box: Rect2, chosen: bool, shown: bool) -> void:
	nine("pz_tile", "chosen" if chosen else "idle", box)
	text(CONTENT.CHANGE_NAMES[change], box.get_center() - Vector2(0, box.size.y * 0.2 if shown else 0.0), BODY)
	if not shown:
		return
	var row := RULES.row_of(change)
	text("%s → %s" % [row.from, row.to], box.get_center() + Vector2(0, box.size.y * 0.22), SMALL, Color("b5e8f4"))

func _paint_side() -> void:
	bubble(talk())
	var glass := lens()
	nine("pz_lens", "idle", glass)
	var state: String = beam.steps[mini(int(head), beam.steps.size() - 1)].state
	particles(state, glass.get_center() + Vector2(0, glass.size.y * 0.06), glass.size.y / 225.0)
	text("The light: " + state, Vector2(glass.get_center().x, glass.position.y + font_size(SMALL) * 0.9), SMALL, LIGHT[state])

func _paint_page() -> void:
	for slot: String in TAG_ORDER:
		var row: Dictionary = CONTENT.DIAGRAM[slot]
		var from := state_box(row.from)
		var to := state_box(row.to)
		var way := signf(to.position.x - from.position.x)
		# The top arrow's name is over it and the bottom arrow's is under it.
		var y := from.get_center().y - way * from.size.y * 0.1
		var a := Vector2(from.get_center().x + way * from.size.x * 0.56, y)
		var b := Vector2(to.get_center().x - way * to.size.x * 0.56, y)
		pixel_arrow(a, b, GOLD, 3)
		text(CONTENT.CHANGE_NAMES[row.change], Vector2((a.x + b.x) / 2, y - way * font_size(BODY) * 0.95), BODY)
		var box := tag_box(slot)
		var heat: String = tags.get(slot, "")
		var on: bool = keys_used and mode == "tags" and TAG_ORDER[mini(tag_aim, 3)] == slot and tag_aim != DOOR_AIM
		if heat.is_empty():
			nine("kit_plate", "focus" if on else "normal", box)
		else:
			nine("pz_shelf_" + heat, "ready" if on else "lit", box)
		text(
			"Heat?" if heat.is_empty() else CONTENT.HEAT_NAMES[heat],
			box.get_center(),
			BODY,
			DARK if heat.is_empty() else INK
		)
	for state: String in CONTENT.STATES:
		var box := state_box(state)
		nine("pz_lens", "idle", box)
		particles(state, box.get_center() - Vector2(0, box.size.y * 0.07), box.size.y / 225.0)
		text(state.capitalize(), Vector2(box.get_center().x, box.end.y - font_size(BODY) * 0.9), BODY, LIGHT[state])
	bubble(page_talk())
	var door := door_box()
	if mode == "tags":
		var ready := ready_to_open()
		nine("pz_button", "ready" if ready else "off", door)
		var aimed := keys_used and tag_aim == DOOR_AIM
		if aimed:
			nine("kit_plate", "focus", door.grow(3 * art_scale()))
		text("Open the door", door.get_center(), BODY, DARK if aimed else (INK if ready else Color("8ba0b5")))
	elif opened >= 1.0:
		text("Tap to go through", door.get_center(), BODY, GOLD)
	else:
		_paint_door()

## The two halves of the door slide apart, and the finished diagram shows again behind them.
func _paint_door() -> void:
	var top := header.end.y
	var slide := smoothstep(0.35, 1.0, opened) * size.x / 2
	for dir in [-1, 1]:
		var leaf := Rect2(-slide if dir < 0 else size.x / 2 + slide, top, size.x / 2, size.y - top)
		nine("pz_door", "idle", leaf)
		nine("pz_door", "idle", leaf.grow(-16 * art_scale()))
		var edge := leaf.end.x if dir < 0 else leaf.position.x
		pixel_bar(Vector2(edge, top), Vector2(edge, size.y), 4, LIGHT.gas)
