class_name HeatSorter
extends "res://Scripts/UI/Puzzles/puzzle_screen.gd"
## The swipe sorter (The Heat Ledger): little moving scenes of water come down the belt. Swipe each to the shelf for
## where the heat goes: "Heat out" on the left, "Heat in" on the right. After each card the Lens shows its particles.
## Three rounds: named samples, everyday water, particles only. The rules are heat_sorter_rules.gd's; the scenes are
## heat_sorter_pictures.gd's. The art is built by tools/art/pixel_v1/build_puzzle_sorter.lua: paper cards (pz_card),
## the two shelves (pz_shelf_in, pz_shelf_out, pz_shelf_icon), the heat arrow (pz_arrow) and the Lens window
## (pz_lens). The belt is drawn in code on the art's pixel grid. Pixel art is never turned freely, so a dragged card
## stays upright: the shelf lights up and the stamp names it. Moves: swipe the card, or tap a shelf, or press left or
## right.

const RULES := preload("res://Scripts/Content/Puzzles/heat_sorter_rules.gd")
const PICTURES := preload("res://Scripts/UI/Puzzles/heat_sorter_pictures.gd")
const MODEL := preload("res://Scripts/UI/Science/water_molecules.gd")
const CONTENT := preload("res://Scripts/Content/Learning/heat_particles.gd")

signal round_finished(index: int)
signal predicted(right: bool)
const IN_COLOUR := Color("8a4a2a")
const OUT_COLOUR := Color("2e6fb0")
const PAPER := Color("f3ead2")
const LEDGER_INK := Color("2b2a3a")

## Palette colours for what is drawn in code: the belt (ink2 rubber, ink3 ridges, ink4 rails, blue1 lines) and the
## ledger's middle rule (earth4).
const BELT := Color("2b2f3f")
const RIDGE := Color("434a58")
const RAIL := Color("7e8886")
const OUTLINE := Color("08183f")
const RULE_LINE := Color("bd9870")
const LINES := {
	"round0": "Each card shows water changing. Does heat go into the water, or out of it? Swipe the card to the right shelf.",
	"round1": "Now it is water you see every day, and the cards have no names. Look at the start and the end. What changed?",
	"round2": "Now you only see the particles. Are they speeding up or slowing down? Speeding up means heat went in.",
}
const RIGHT := {
	"melting": "Melting! Heat went in. The particles sped up and broke out of their places, so the solid became a liquid.",
	"freezing": "Freezing! Heat went out. The particles slowed down and settled into fixed places, so the liquid became a solid.",
	"evaporation": "Evaporation! Heat went in. The particles sped up and flew far apart, so the liquid became a gas.",
	"condensation": "Condensation! Heat went out. The particles slowed down and came close together, so the gas became a liquid.",
}

## Hints, not answers: the card comes round again.
const WRONG := {
	"melting": "Look again. Here a solid becomes a liquid. To break out of their places, must the particles speed up or slow down?",
	"freezing": "Look again. Here a liquid becomes a solid. To settle into fixed places, must the particles speed up or slow down?",
	"evaporation": "Look again. Here a liquid becomes a gas. To fly far apart, must the particles speed up or slow down?",
	"condensation": "Look again. Here a gas becomes a liquid. To come close together, must the particles speed up or slow down?",
}
const HELP := ["Watch the card. Is the water a solid, a liquid or a gas at the start? What is it at the end?",
	"Heat in makes particles speed up and spread out. Heat out makes them slow down and come together.",
	"Melting and evaporation: heat in. Freezing and condensation: heat out."]
const QUESTION := "Which two changes need heat to go in?"
const ANSWERS := ["Melting and evaporation", "Freezing and condensation", "Melting and freezing"]
const REPLIES := [
	"Yes! In both changes, heat goes in and the particles speed up.",
	"No. In freezing and condensation, heat goes out and the particles slow down. Heat goes in for melting and evaporation.",
	"Half right. Melting needs heat in, but freezing needs heat out. The other change with heat in is evaporation."
]

## One loop of a scene: before, changing, after.
const BEFORE := 0.7
const CHANGING := 2.2
const AFTER := 0.9

var rules := RULES.new()

## "play", "clear" (between rounds), "question", "reply", "ledger" (the last page), "done".
var mode := "play"
var rest := Rect2()
var shelves: Dictionary = {}
var lens := Rect2()
var talk := Rect2()
var offset := Vector2.ZERO
var grabbed := false
var grab_at := Vector2.ZERO
var drag_speed := 0.0
var last_at := Vector2.ZERO
var last_time := 0.0

## 1 as a card starts down the belt, 0 when it rests.
var enter := 0.0
var card_time := 0.0
var leaving: Array[Dictionary] = []
var glow := {"in": 0.0, "out": 0.0}
var wobble := 0.0
var wait := 0.0
var aim := 0
var replied := false

## What the Lens shows: {"change", "right"}, or empty.
var seen: Dictionary = {}
var seen_time := 0.0
var _help_step := 0

## Where the card being drawn stands: its place, turn and size. The glass of a Lens card is drawn inside it.
var _card_pose := Transform2D.IDENTITY

## The level opens it on the first round not finished. ask_first: the question after the round before was not answered
## yet.
func present(start_round := 0, reduced_effects := false, ask_first := false) -> void:
	heading = "The Heat Ledger"
	rules.restart(start_round)
	open_screen(reduced_effects)
	_begin(start_round)
	if ask_first:
		rules.index = start_round - 1
		mode = "question"
		aim = 0
		progress_text = ""
		shuffle_answers(ANSWERS.size())

func _begin(index: int) -> void:
	rules.start(index)
	mode = "play"
	seen = {}
	leaving.clear()
	cheers.clear()
	dots.clear()
	grabbed = false
	_help_step = 0
	say(LINES["round%d" % index])
	_next()

func _next() -> void:
	offset = Vector2.ZERO
	grabbed = false
	card_time = 0.0
	enter = 0.0 if reduced else 1.0
	var total: int = RULES.ROUNDS[rules.index].cards.size()
	progress_text = "%s: %d of %d" % [RULES.ROUNDS[rules.index].name, total - rules.belt.size(), total]

# ---------------------------------------------------------------- places

## Works out where everything stands for the current screen size.
func layout() -> void:
	var gap := 10.0 * unit
	var top := header.end.y + gap
	var room := Rect2(safe.position.x, top, safe.size.x, safe.end.y - top)
	var strip := maxf(104.0, 150.0 * unit)
	var main := Rect2(room.position, room.size - Vector2(0, strip + gap))
	var side := clampf(room.size.x * 0.2, 150.0, 340.0 * unit)
	shelves = {
		"out": Rect2(main.position, Vector2(side, main.size.y)),
		"in": Rect2(Vector2(main.end.x - side, main.position.y), Vector2(side, main.size.y))
	}
	var tall := main.size.y - gap * 2
	var wide := minf(main.size.x - side * 2 - gap * 6, tall * 1.36)
	rest = Rect2(main.get_center() - Vector2(wide, tall) / 2, Vector2(wide, tall))
	var across := minf(room.size.x, 1080.0 * unit)
	lens = Rect2(size.x / 2 - across / 2, room.end.y - strip, strip * 1.9, strip)
	talk = Rect2(lens.end.x + gap, lens.position.y, across - lens.size.x - gap, strip)
	place_answers(ANSWERS.size())

# ---------------------------------------------------------------- moves

func press(at: Vector2, _finger: bool) -> void:
	keys_used = false
	match mode:
		"question":
			_answer(answer_at(at))
		"reply":
			_begin(rules.index + 1)
		"ledger":
			mode = "done"
			sound("leave")
			solved.emit()
		"play":
			for shelf: String in shelves:
				if shelves[shelf].has_point(at):
					sort(shelf)
					return
			if rest.grow(12).has_point(at):
				grabbed = true
				grab_at = at - offset
				last_at = at
				last_time = time
				drag_speed = 0.0

## A finger or the mouse moves while held down.
func drag(at: Vector2) -> void:
	if not grabbed:
		return
	var passed := time - last_time
	if passed > 0.0:
		drag_speed = lerpf(drag_speed, (at.x - last_at.x) / passed, 0.6)
		last_at = at
		last_time = time
	offset = at - grab_at
	offset.y *= 0.35

func release(at: Vector2) -> void:
	if not grabbed:
		return
	drag(at)
	grabbed = false
	var side := leaning()
	# A quick flick counts from a shorter way off.
	if side.is_empty() and absf(offset.x) > rest.size.x * 0.1 and absf(drag_speed) > 700.0 * unit \
			and signf(drag_speed) == signf(offset.x):
		side = "in" if offset.x > 0 else "out"
	if not side.is_empty():
		sort(side)

## The shelf the card is far enough over to fall on, or "".
func leaning() -> String:
	if absf(offset.x) < rest.size.x * 0.3:
		return ""
	return "in" if offset.x > 0 else "out"

## The arrow keys or the D-pad move the chosen place by one.
func move_focus(by: Vector2i) -> void:
	keys_used = true
	if mode == "question":
		aim = posmod(aim + by.y, ANSWERS.size())
	elif mode == "play" and by.x != 0:
		sort("in" if by.x > 0 else "out")

## The accept key or gamepad button: uses what is chosen.
func accept() -> void:
	keys_used = true
	if mode == "question":
		_answer(aim)
	elif mode in ["reply", "ledger"]:
		press(Vector2.ZERO, false)

func sort(shelf: String) -> Dictionary:
	if mode != "play" or enter > 0.5:
		return {}
	var result: Dictionary = rules.sort_card(shelf)
	if result.is_empty():
		return result
	seen = {"change": result.change, "right": result.right}
	seen_time = 0.0
	if result.right:
		say(RIGHT[result.change])
		sound("pop%d" % mini(rules.streak - 1, 11))
		glow[shelf] = 1.0
		if not reduced:
			leaving.append(
				{
					"card": result.card,
					"from": rest.get_center() + offset,
					"to": shelves[shelf].get_center(),
					"turn": _turn(),
					"age": 0.0,
					"time": card_time
				}
			)
			splash(shelves[shelf].get_center(), 8, GOLD, 1.2)
			if rules.streak in [3, 5, 8, 12, 16]:
				cheer("%d in a row!" % rules.streak, rest.get_center())
	else:
		say(WRONG[result.change])
		sound("no")
		wobble = 0.0 if reduced else 0.5
		if not reduced:
			leaving.append(
				{
					"card": result.card,
					"from": rest.get_center() + offset,
					"to": rest.get_center() - Vector2(0, size.y),
					"turn": _turn(),
					"age": 0.0,
					"time": card_time
				}
			)
	_next()
	if rules.finished():
		mode = "clear"
		wait = 0.0
	return result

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

func _cleared() -> void:
	sound("win")
	var index := rules.index
	if index == 0:
		_begin(1)
	elif index == 1:
		mode = "question"
		aim = 0
		shuffle_answers(ANSWERS.size())
	else:
		mode = "ledger"
	round_finished.emit(index)

# ---------------------------------------------------------------- time

## Moves the puzzle's own animation on. Called every frame by the base class.
func step(delta: float) -> void:
	card_time += delta
	seen_time += delta
	enter = maxf(0.0, enter - delta * 4.0)
	wobble = maxf(0.0, wobble - delta)
	if not grabbed:
		offset = Vector2.ZERO if reduced else offset.lerp(Vector2.ZERO, minf(1.0, delta * 14))
	for gone in leaving:
		gone.age += delta
	leaving = leaving.filter(func(gone): return gone.age < 0.34)
	for shelf in glow:
		glow[shelf] = maxf(0.0, glow[shelf] - delta * 1.6)
	if mode == "clear":
		wait += delta
		if wait > 2.4:
			_cleared()

## Where a scene's change stands: 0 before, 1 after, going round.
static func amount(t: float) -> float:
	return clampf((fposmod(t, BEFORE + CHANGING + AFTER) - BEFORE) / CHANGING, 0.0, 1.0)

## The tilt of a dragged card. Always 0: pixel art is not turned freely, so the card stays upright.
func _turn() -> float:
	return 0.0

# ---------------------------------------------------------------- pictures

## Draws the puzzle. The base class calls it inside _draw.
func paint() -> void:
	if mode in ["question", "reply"]:
		paint_question(QUESTION, shown_answers(ANSWERS), aim, mode == "reply")
		return
	if mode in ["ledger", "done"]:
		_paint_ledger()
		return
	_paint_belt()
	for shelf in ["out", "in"]:
		_paint_shelf(shelf)
	if rules.belt.size() > 1 and mode == "play":
		# The next card waits behind, so the belt reads as a belt.
		var behind := Rect2(
			rest.position + Vector2(rest.size.x * 0.05, -7 * unit),
			Vector2(rest.size.x * 0.9, 20 * unit)
		)
		nine("pz_card", "idle", behind)
		draw_rect(behind, Color(0, 0, 0, 0.3))
	if mode == "play":
		var at := rest.get_center() + offset - Vector2(0, enter * enter * size.y * 0.7)
		if wobble > 0:
			at.x += sin(wobble * 45) * 9 * unit
		_paint_card(rules.card(), at, _turn(), 1.0, card_time)
		if grabbed and not leaning().is_empty():
			_paint_stamp(leaning(), at)
	for gone in leaving:
		var t: float = gone.age / 0.34
		_paint_card(gone.card, gone.from.lerp(gone.to, t * t), gone.turn * (1.0 + t), lerpf(1.0, 0.22, t), gone.time)
	paint_header()
	_paint_lens()
	bubble(talk)
	paint_cheers()

func _paint_belt() -> void:
	var wide := rest.size.x * 0.5
	var k := art_scale()
	var track := Rect2(
		roundf((rest.get_center().x - wide / 2) / k) * k,
		header.end.y,
		roundf(wide / k) * k,
		rest.end.y + 8 * unit - header.end.y
	)
	# A rubber belt between two steel rails; its ridges move down a whole art pixel at a time.
	draw_rect(track, BELT)
	for side in [track.position.x - 3 * k, track.end.x]:
		draw_rect(Rect2(side, track.position.y, 3 * k, track.size.y), OUTLINE)
		draw_rect(Rect2(side + k, track.position.y, k, track.size.y), RAIL)
	var gap := 8.0 * k
	var run := 0.0 if reduced else floorf((1.0 - enter) * 34.0 * unit / k) * k
	var y := track.position.y + fposmod(run, gap) - gap
	while y < track.end.y:
		if y >= track.position.y:
			draw_rect(Rect2(track.position.x, y, track.size.x, k), RIDGE)
		if y + k >= track.position.y:
			draw_rect(Rect2(track.position.x, y + k, track.size.x, k), OUTLINE)
		y += gap

func _paint_shelf(shelf: String) -> void:
	var box: Rect2 = shelves[shelf]
	var colour := IN_COLOUR if shelf == "in" else OUT_COLOUR
	var lean := clampf(offset.x / (rest.size.x * 0.3) * (1.0 if shelf == "in" else -1.0), 0.0, 1.0) if grabbed else 0.0
	nine("pz_shelf_" + shelf, "ready" if lean >= 1.0 else ("lit" if maxf(lean, glow[shelf]) > 0.35 else "idle"), box)
	var middle := box.get_center().x
	# The arrow points at the drop for heat in and away from it for heat out: direction, not only colour.
	art(
		"pz_shelf_icon",
		shelf,
		Vector2(middle, box.position.y + box.size.y * 0.2),
		2 if box.size.x >= 48 * art_scale() * 2.4 else 1
	)
	text("Heat in" if shelf == "in" else "Heat out", Vector2(middle, box.position.y + box.size.y * 0.4), 28)
	text(
		"swipe right" if shelf == "in" else "swipe left",
		Vector2(middle, box.position.y + box.size.y * 0.5),
		SMALL,
		Color("cfe4f2")
	)
	# One small card for each one sorted here.
	var cards: Array = rules.shelves[shelf]
	var w := minf(box.size.x / 5.4, 46 * unit)
	for k in cards.size():
		var place := Vector2(
			box.position.x + box.size.x / 2 + (k % 4 - 1.5) * w * 1.15,
			box.position.y + box.size.y * 0.64 + (k / 4) * w * 0.95
		)
		nine("pz_card", "idle", Rect2((place - Vector2(w, w * 0.75) / 2).round(), Vector2(w, w * 0.75).round()))
		text(CONTENT.CHANGE_NAMES[RULES.change_of(cards[k])].left(1), place, SMALL, LEDGER_INK)

## The name of the shelf a dragged card will fall on, since the card covers the shelf's own.
func _paint_stamp(shelf: String, at: Vector2) -> void:
	var words := "Heat in" if shelf == "in" else "Heat out"
	var box := Vector2(
		FONT.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size(30)).x + 36 * unit,
		font_size(30) * 1.7
	)
	var place := Rect2(at - Vector2(box.x / 2, rest.size.y * 0.36 + box.y / 2), box)
	nine("pz_shelf_" + shelf, "ready", place)
	text(words, place.get_center(), 30)

func _paint_card(id: String, at: Vector2, turn: float, grow: float, clock: float) -> void:
	if id.is_empty():
		return
	_card_pose = Transform2D(turn, Vector2(grow, grow), 0.0, at + shake_offset)
	draw_set_transform_matrix(_card_pose)
	var box := Rect2(-rest.size / 2, rest.size)
	draw_rect(Rect2(box.position + Vector2(5, 7) * unit, box.size), Color(0, 0, 0, 0.35))
	nine("pz_card", "idle", Rect2(at + box.position * grow, box.size * grow), maxf(1.0, roundf(art_scale() * grow)))
	draw_set_transform_matrix(_card_pose)
	var pad := 12.0 * unit
	var named: bool = RULES.ROUNDS[rules.index].named
	var below := font_size(BODY) * 1.5 + (font_size(BODY) * 1.4 if named else 0.0) + (
		font_size(SMALL) * 1.6 if PICTURES.VAPOUR.has(id) else 0.0
	)
	var picture := Rect2(box.position + Vector2(pad, pad), Vector2(box.size.x - pad * 2, box.size.y - pad * 2 - below))
	if reduced:
		# No motion: the start and the end side by side, each named under it, close together so both pictures can be
		# drawn at a whole scale big enough to read.
		var label := font_size(SMALL) * 1.6
		var half := Vector2((picture.size.x - pad) / 2, 0)
		# The scenes are drawn for a wide picture; a tall narrow one would cut them off.
		half.y = minf(picture.size.y - label, half.x / 1.5)
		var top := Vector2(0, (picture.size.y - half.y - label) / 2)
		var before := Rect2(picture.position + top, half)
		var after := Rect2(before.position + Vector2(half.x + pad, 0), half)
		_paint_scene(id, before, 0.0, 0.0)
		_paint_scene(id, after, 1.0, 0.0)
		# The Lens fills its whole box; a picture may be smaller than its box.
		var whole := id.begins_with("lens_")
		var left := before if whole else PICTURES.area(before)
		var right := after if whole else PICTURES.area(after)
		var under := left.end.y + label * 0.55
		text("Before", Vector2(left.get_center().x, under), SMALL, LEDGER_INK)
		text("After", Vector2(right.get_center().x, under), SMALL, LEDGER_INK)
		arrow(
			Vector2(picture.get_center().x - pad * 1.4, under),
			Vector2(picture.get_center().x + pad * 1.4, under),
			LEDGER_INK,
			4 * unit
		)
	else:
		_paint_scene(id, picture, amount(clock), clock)
	var y := picture.end.y + font_size(BODY) * 0.85
	text(RULES.CARDS[id].words, Vector2(0, y), BODY, LEDGER_INK)
	if named:
		y += font_size(BODY) * 0.5 + font_size(BODY) * 0.8
		text(CONTENT.CHANGE_NAMES[RULES.change_of(id)], Vector2(0, y), BODY, Color("8a4a2a"))
	if PICTURES.VAPOUR.has(id):
		text("Dots: vapor you cannot see", Vector2(0, box.end.y - pad * 1.5 - font_size(SMALL) * 0.5), SMALL, Color("5a5668"))
	draw_set_transform(shake_offset)

func _paint_scene(id: String, box: Rect2, t: float, clock: float) -> void:
	if id.begins_with("lens_"):
		PIXEL.nine(self, "pz_lens", "idle", box, art_scale(), _card_pose)
		_particles(RULES.change_of(id), box.get_center(), minf(box.size.y, box.size.x) / 190.0, t, clock)
	else:
		PICTURES.paint(self, id, box, t, clock)

## The nine particles of water_molecules.gd, part way through a change.
func _particles(change: String, at: Vector2, grow: float, t: float, clock: float) -> void:
	var row: Dictionary = MODEL.CHANGES[change]
	for i in MODEL.MOLECULE_COUNT:
		var from := MODEL.state_position(row.from, i, clock)
		molecule(
			at + from.lerp(MODEL.state_position(row.to, i, clock), t) * grow,
			0.62 * grow,
			sin(clock * 0.6 + i) * 0.5
		)

func _paint_lens() -> void:
	nine("pz_lens", "idle", lens)
	var label := font_size(SMALL)
	if seen.is_empty():
		text("Lens", lens.get_center() - Vector2(0, label * 0.7), BODY, Color("b5e8f4"))
		text("shows the particles", lens.get_center() + Vector2(0, label * 0.9), SMALL, Color("b5e8f4"))
		return
	var clock := 0.0 if reduced else time
	var t := 1.0 if reduced else amount(seen_time)
	var middle := Vector2(lens.position.x + lens.size.y * 0.5, lens.get_center().y)
	_particles(seen.change, middle, lens.size.y / 175.0, t, clock)
	var side := Vector2((lens.position.x + lens.size.y + lens.end.x) / 2, lens.get_center().y)
	if seen.right:
		# The way heat went, shown only once the card is sorted right.
		var into: bool = MODEL.CHANGES[seen.change].heat == "in"
		art("pz_arrow", "in_l" if into else "out_r", side - Vector2(0, label * 0.4))
		text("Heat in" if into else "Heat out", side + Vector2(0, label * 1.6), SMALL)
	else:
		text("?", side, 44, GOLD)

func _paint_ledger() -> void:
	var page := Rect2(
		size.x / 2 - minf(980 * unit, safe.size.x) / 2,
		header.end.y + 14 * unit,
		minf(980 * unit, safe.size.x),
		safe.end.y - header.end.y - 18 * unit
	)
	nine("pz_card", "idle", page)
	draw_rect(
		Rect2(roundf(page.get_center().x), page.position.y + page.size.y * 0.14, art_scale(), page.size.y * 0.6),
		RULE_LINE
	)
	text("Aster's ledger", Vector2(page.get_center().x, page.position.y + page.size.y * 0.07), 28, LEDGER_INK)
	for column in [
		["out", 0.25, ["freezing", "condensation"], "Particles slow down"],
		["in", 0.75, ["melting", "evaporation"], "Particles speed up"]
	]:
		var x: float = page.position.x + page.size.x * column[1]
		text(
			"Heat in" if column[0] == "in" else "Heat out",
			Vector2(x, page.position.y + page.size.y * 0.19),
			TASK,
			IN_COLOUR if column[0] == "in" else OUT_COLOUR
		)
		text(column[3], Vector2(x, page.position.y + page.size.y * 0.26), BODY, LEDGER_INK)
		for k in 2:
			var change: String = column[2][k]
			var row: Dictionary = MODEL.CHANGES[change]
			var y := page.position.y + page.size.y * (0.4 + k * 0.23)
			var tall := page.size.y * 0.19
			var glass := Rect2(x - page.size.x * 0.22, y - tall / 2, tall, tall)
			nine("pz_lens", "idle", glass)
			_particles(
				change,
				glass.get_center(),
				tall / 185.0,
				1.0 if reduced else amount(time + k * 1.3),
				0.0 if reduced else time
			)
			text(
				row.name,
				Vector2(glass.end.x + 14 * unit, y - font_size(BODY) * 0.6),
				BODY,
				LEDGER_INK,
				HORIZONTAL_ALIGNMENT_LEFT
			)
			text(
				"%s → %s" % [row.from, row.to],
				Vector2(glass.end.x + 14 * unit, y + font_size(BODY) * 0.8),
				BODY,
				Color("5a5668"),
				HORIZONTAL_ALIGNMENT_LEFT
			)
	text(
		"Longest run: %d in a row" % rules.best,
		Vector2(page.get_center().x, page.position.y + page.size.y * 0.81),
		BODY,
		Color("8a4a2a")
	)
	text("Tap to close the ledger", Vector2(page.get_center().x, page.position.y + page.size.y * 0.92), BODY, LEDGER_INK)
