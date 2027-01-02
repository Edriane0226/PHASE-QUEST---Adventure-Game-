class_name WipeReveal
extends "res://Scripts/UI/Puzzles/puzzle_screen.gd"
## Wipe and reveal (The Four-Change Observatory): choose the warm hand (heat in) or the cold hand (heat out) and rub
## the glass. Snow melts off the dome and shows the stars; fog evaporates off the mirror and shows the last page of
## Finn's log. Then four jobs, one for each change. At the end the page's wrong idea, "Ice is broken water", is
## answered with particles. The rules are wipe_reveal_rules.gd's. Vapour cannot be seen: dots stand for it. The art is
## built by tools/art/pixel_v1/build_puzzle_wipe.lua: the pictures under the glass (pz_wipe_big, pz_wipe_small) and
## the two mittens (pz_mitten). What lies on the glass is the rules' grid of cells: each cell is one pixel of a small
## picture, which is enlarged smoothly to the art's pixel size and then shown with sharp pixels, so the edge of a
## wiped place steps in art pixels and fades over a few of them. Moves: tap a hand, then rub with a finger; or the
## arrows move the hand as it rubs, and Enter changes hands.

const RULES := preload("res://Scripts/Content/Puzzles/wipe_reveal_rules.gd")
const CONTENT := preload("res://Scripts/Content/Learning/heat_particles.gd")

signal room_finished(index: int)
signal predicted(right: bool)
const IN_COLOUR := Color("b8452f")
const OUT_COLOUR := Color("2e6fb0")

## The states' colours, from the palette (blue6, ice4, amber5), as in the light maze.
const STATE_COLOUR := {"solid": Color("dcefff"), "liquid": Color("6cc6cf"), "gas": Color("fff0a3")}

## What lies on the glass, from the palette: snow (snow5), the ice in the crack (ice5), frost (blue6), fog (snow3).
const SNOW := Color("fcfdf5")
const CRACK_ICE := Color("b4f5e3")

## The drawn look of a cover (tags of pz_wipe_small), for the covers that would otherwise be one flat colour.
const LOOKS := {"crack": "crack_ice", "lens": "fog", "snow": "snow"}
const FROST := Color("dcefff")
const FOG := Color("98b9d7")

## The fill round a picture that does not fill its patch, and the patch frames (blue4, amber4).
const EDGE := {
	"dome": Color("08183f"),
	"mirror": Color("4d6a94"),
	"snow": Color("08183f"),
	"crack": Color("7e8886"),
	"words": Color("4d6a94"),
	"lens": Color("241a68")
}
const FRAME := Color("4f85c9")

## A 4x4 ordered dither's thresholds, 0 to 255.
const DITHER: PackedByteArray = [8, 136, 40, 168, 200, 72, 232, 104, 56, 184, 24, 152, 248, 120, 216, 88]
const FRAME_DONE := Color("f5b23c")
const PAPER_INK := Color("4a3524")

## The bare mirror glass (snow1, as in the art): the words are written in it, unseen until mist settles round them.
const MIRROR := Color("4d6a94")
const LINES := {
	"room0": "Snow covers the dome. Choose the warm hand or the cold hand, then rub the glass with your finger.",
	"room1": "Tiny drops of water fog the mirror. What must the drops turn into, so the glass is clear?",
	"room2": "Four jobs, and each one needs a different change. Choose the right hand for each job.",
	"none": "Choose a hand first: warm or cold?",
}
const HELP := ["Tap a hand. Then rub the glass with a finger.",
	"The warm hand puts heat in. The cold hand takes heat out.",
	"Heat in: melting, evaporation. Heat out: condensation, freezing."]

## What Aster says when a patch begins to change: the change that the job needs, and the ones that only look like it.
const CHANGING := {
	"melting": "Melting! Heat goes in, and the particles break out of their places.",
	"freezing": "Freezing! Heat goes out, and the particles settle into fixed places.",
	"evaporation": "Evaporation! Heat goes in, and the particles fly far apart.",
	"condensation": "Condensation! Heat goes out, and the particles come close together.",
}
const ASIDE := {
	"mirror_freezing": "Freezing! The drops turned into frost, and the frost still hides the glass.",
	"lens_freezing": "Freezing! The drops turned into frost, and the frost still hides the glass.",
}

## A hand that changes nothing there: hints, not answers.
const STUCK := {
	"dome": "Snow is solid already. Taking heat out only makes it colder.",
	"snow": "Snow is solid already. Taking heat out only makes it colder.",
	"mirror": "This is frost now. Taking more heat out only makes it colder.",
	"lens": "This is frost now. Taking more heat out only makes it colder.",
	"crack": "The water dries up, but more drips in. What could plug the crack?",
	"words": "The glass is warm, so the vapor in the air keeps its heat and stays a gas. Nothing forms on the glass.",
}
const DONE := {
	"dome": "The snow melted and ran off as water. Look, stars!",
	"mirror": "The drops evaporated into vapor. Behind them is the last page of Finn's log.",
	"snow": "Melted! The snow ran off as water.",
	"crack": "Frozen! The water turned to ice, and the ice plugs the crack.",
	"words": "The vapor lost heat on the cold glass and condensed into drops. Someone wrote here!",
	"lens": "Evaporated! The drops turned into vapor, and the lens is clear.",
}
const JOBS := {"snow": "Clear the snow", "crack": "Stop the leak", "words": "Find the words", "lens": "Clear the fog"}
const QUESTION := "The old page says: Ice is broken water. Is it?"
const ANSWERS := [
	"No. The same particles, set in place",
	"Yes. Freezing breaks the particles",
	"Yes. Ice has different particles"
]
const REPLIES := [
	"Yes! Ice and water are made of the same particles. In ice they sit in fixed places. Nothing is broken.",
	"No. No particle breaks. They slow down and settle into fixed places. Ice is the same water.",
	"No. They are the same particles. In ice they stay in place, and in water they slide past each other."
]

## How long a finished room stays in view.
const LOOK := 3.6

var rules := RULES.new()

## "rub", "clear" (look at what was hidden), "question", "reply", "done".
var mode := "rub"
var board := Rect2()
var cell := 16.0
var tray := Rect2()
var side := Rect2()

## "in" for the warm hand, "out" for the cold one, "" before the first choice.
var hand := ""
var rubbing := false

## Where the hand is on the screen.
var glove := Vector2.ZERO

## The last thing said about a patch, so one stroke does not repeat it.
var said := ""

## What the Lens shows: the state before and after the last change, and how long ago it was.
var seen := {"from": "solid", "to": "solid"}
var seen_time := 9.0
var wait := 0.0
var answer_aim := 0
var replied := false

## Id to {"image", "texture", "dirty"}: the snow or fog, one pixel a cell, drawn smooth.
var covers: Dictionary = {}
var _help_step := 0

## Hands that changed nothing, wrong changes and wrong answers, since the screen was opened (the world counts them as a
## first try that went wrong).
var wrong := 0

## Shows this screen or picture with the given content.
func present(start_room := 0, reduced_effects := false) -> void:
	heading = "The Four-Change Observatory"
	wrong = 0
	open_screen(reduced_effects)
	_begin(mini(start_room, RULES.ROOMS.size() - 1))
	# All three done before: the last page's question is what is left.
	if start_room >= RULES.ROOMS.size():
		_ask()

func _begin(index: int) -> void:
	rules.start(index)
	mode = "rub"
	hand = ""
	rubbing = false
	said = ""
	_help_step = 0
	seen_time = 9.0
	cheers.clear()
	dots.clear()
	covers.clear()
	for id: String in rules.patches:
		var size_in_cells: Vector2i = RULES.PATCHES[id].size
		var image := Image.create_empty(size_in_cells.x, size_in_cells.y, false, Image.FORMAT_RGBA8)
		var sharp := CanvasTexture.new()
		sharp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		covers[id] = {"image": image, "texture": null, "sharp": sharp, "dirty": true}
		_freshen(id)
	var first: String = RULES.PATCHES[rules.patches.keys()[0]].start
	seen = {"from": first, "to": first}
	progress_text = "%d of %d: %s" % [index + 1, RULES.ROOMS.size(), RULES.ROOMS[index].name]
	say(LINES["room%d" % index])
	layout()
	glove = board.get_center()

# ---------------------------------------------------------------- places

## Works out where everything stands for the current screen size.
func layout() -> void:
	var gap := 8.0 * unit
	var top := header.end.y + gap
	var room := Rect2(safe.position.x, top, safe.size.x, safe.end.y - top)
	var flank := clampf(room.size.x * 0.215, 172.0, 400.0 * unit)
	var middle := Rect2(room.position.x + flank + gap, room.position.y, room.size.x - (flank + gap) * 2, room.size.y)
	cell = minf(middle.size.x / RULES.BOARD.x, middle.size.y / RULES.BOARD.y)
	var extent := Vector2(RULES.BOARD) * cell
	board = Rect2(middle.get_center() - extent / 2, extent)
	tray = Rect2(room.position, Vector2(flank, room.size.y))
	side = Rect2(room.end.x - flank, room.position.y, flank, room.size.y)
	place_answers(ANSWERS.size())

func hand_box(which: String) -> Rect2:
	var tall := (tray.size.y - 16 * unit) * 0.4
	return Rect2(tray.position + Vector2(0, 0.0 if which == "in" else tall + 8 * unit), Vector2(tray.size.x, tall))

func meter_box() -> Rect2:
	var top := hand_box("out").end.y + 8 * unit
	return Rect2(tray.position.x, top, tray.size.x, tray.end.y - top)

func lens() -> Rect2:
	var wide := minf(side.size.x, side.size.y * 0.42)
	return Rect2(side.get_center().x - wide / 2, side.end.y - wide, wide, wide)

func talk() -> Rect2:
	return Rect2(side.position, Vector2(side.size.x, side.size.y - lens().size.y - 6))

func patch_box(id: String) -> Rect2:
	return Rect2(board.position + Vector2(RULES.PATCHES[id].at) * cell, Vector2(RULES.PATCHES[id].size) * cell)

# ---------------------------------------------------------------- moves

func press(at: Vector2, _finger: bool) -> void:
	keys_used = false
	match mode:
		"question":
			_answer(answer_at(at))
		"reply":
			_leave()
		"rub":
			for which: String in CONTENT.HEATS:
				if hand_box(which).has_point(at):
					_take(which)
					return
			if not board.has_point(at):
				return
			if hand.is_empty():
				say(LINES.none)
				sound("no")
				return
			rubbing = true
			said = ""
			glove = at
			_rub_to(at)

## A finger or the mouse moves while held down.
func drag(at: Vector2) -> void:
	if rubbing:
		_rub_to(at)

func release(_at: Vector2) -> void:
	rubbing = false

func _take(which: String) -> void:
	hand = which
	said = ""
	sound("warm" if which == "in" else "cool")

## Rubs from where the hand is to a new place, in steps small enough that a quick finger leaves no gaps.
func _rub_to(at: Vector2) -> void:
	var from := glove
	var count := maxi(1, ceili(from.distance_to(at) / (cell * 0.6)))
	for k in count:
		glove = from.lerp(at, float(k + 1) / count)
		_touch(0.17)
	glove = at

func _touch(strength: float) -> void:
	var at := (glove - board.position) / cell
	var id := rules.patch_at(at)
	if mode != "rub" or id.is_empty() or rules.patches[id].done:
		return
	var result := rules.rub(id, at, hand, strength)
	covers[id].dirty = true
	if not result.changed.is_empty():
		var change: String = result.changed[0].change
		_show_change(change)
		if said != id + change:
			said = id + change
			if ASIDE.has(id + "_" + change):
				wrong += 1
			say(ASIDE.get(id + "_" + change, CHANGING[change]))
		for row in result.changed:
			if dots.size() < 70 and randf() < 0.3:
				_loosen(patch_box(id).position + (Vector2(row.cell) + Vector2(0.5, 0.5)) * cell, change)
	elif result.stuck > 0 and result.warming == 0 and said != id + "stuck":
		said = id + "stuck"
		wrong += 1
		say(STUCK[id])
		sound("no")
	if result.finished:
		_finish(id)

func _show_change(change: String) -> void:
	for slot: String in CONTENT.DIAGRAM:
		var row: Dictionary = CONTENT.DIAGRAM[slot]
		if row.change == change and (seen.from != row.from or seen.to != row.to):
			seen = {"from": row.from, "to": row.to}
			seen_time = 0.0

## A drop that runs down as snow melts, or a dot of vapour that rises as fog dries.
func _loosen(at: Vector2, change: String) -> void:
	if reduced:
		return
	at += Vector2(randf_range(-0.6, 0.6), randf_range(-0.6, 0.6)) * cell
	if change == "melting":
		dots.append(
			{
				"at": at,
				"speed": Vector2(0, 60) * unit,
				"fall": 700.0 * unit,
				"life": 0.7,
				"size": 4.5 * unit,
				"colour": STATE_COLOUR.liquid
			}
		)
	elif change == "evaporation":
		dots.append(
			{
				"at": at,
				"speed": Vector2(randf_range(-40, 40), -70) * unit,
				"fall": -120.0 * unit,
				"life": 0.8,
				"size": 4.0 * unit,
				"colour": Color.WHITE
			}
		)

func _finish(id: String) -> void:
	say(DONE[id])
	said = ""
	splash(patch_box(id).get_center(), 18, GOLD, 1.5)
	if not rules.solved():
		sound("pop%d" % (rules.patches.values().filter(func(patch): return patch.done).size() * 2))
		return
	rubbing = false
	mode = "clear"
	wait = 0.0
	sound("win")

## The arrow keys or the D-pad move the chosen place by one.
func move_focus(by: Vector2i) -> void:
	keys_used = true
	if mode == "question":
		answer_aim = posmod(answer_aim + by.y, ANSWERS.size())
		return
	if mode != "rub":
		return
	var goal := (glove + Vector2(by) * cell * 1.6).clamp(
		board.position + Vector2(cell, cell) / 2,
		board.end - Vector2(cell, cell) / 2
	)
	if hand.is_empty():
		say(LINES.none)
	else:
		_rub_to(goal)
	glove = goal

## The accept key or gamepad button: uses what is chosen.
func accept() -> void:
	keys_used = true
	match mode:
		"question":
			_answer(answer_aim)
		"reply":
			_leave()
		"rub":
			_take("out" if hand == "in" else "in")

## Shows how the puzzle is played.
func help() -> void:
	if mode != "rub":
		return
	say(HELP[_help_step])
	_help_step = mini(_help_step + 1, HELP.size() - 1)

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
	seen_time += delta
	# A hand held still goes on working.
	if rubbing:
		_touch(minf(delta, 0.05) * 1.6)
	for id: String in covers:
		if covers[id].dirty:
			_freshen(id)
	if mode == "clear":
		wait += delta
		if wait > LOOK:
			_cleared()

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
	progress_text = "The last page"
	shuffle_answers(ANSWERS.size())

## What lies on the glass in a cell: snow, fog, frost, the ice in a crack or nothing.
func _cover(id: String, state: int) -> Color:
	match id:
		"dome", "snow":
			return Color(SNOW, 1.0 if state == 0 else 0.0)
		"crack":
			return Color(CRACK_ICE, 1.0 if state == 0 else 0.0)
	return [FROST, FOG, Color(FOG, 0.0)][state]

func _freshen(id: String) -> void:
	var patch: Dictionary = rules.patches[id]
	var image: Image = covers[id].image
	var wide := image.get_width()
	for k in patch.state.size():
		var now: int = patch.state[k]
		var heat: float = patch.heat[k]
		var colour := _cover(id, now)
		if heat != 0.0:
			colour = colour.lerp(_cover(id, clampi(now + (1 if heat > 0 else -1), 0, 2)), absf(heat) * 0.6)
		image.set_pixel(k % wide, k / wide, colour)
	# Enlarged smoothly to one pixel for every two art pixels, then each pixel is either on or off by a 4x4 ordered
	# dither, so the edge of a wiped place is a band of dithered art pixels, not a blur.
	var across := maxi(1, roundi(cell / art_scale() / 2.0))
	var shown: Image = image.duplicate()
	shown.resize(image.get_width() * across, image.get_height() * across, Image.INTERPOLATE_BILINEAR)
	var data: PackedByteArray = shown.get_data()
	var wide_shown: int = shown.get_width()
	for i in range(3, data.size(), 4):
		var p := i >> 2
		data[i] = 255 if data[i] > DITHER[((p / wide_shown) & 3) * 4 + ((p % wide_shown) & 3)] else 0
	if LOOKS.has(id):
		_wear(id, data, wide_shown, shown.get_height())
	shown.set_data(wide_shown, shown.get_height(), false, Image.FORMAT_RGBA8, data)
	var texture: ImageTexture = covers[id].texture
	if texture == null or texture.get_size() != Vector2(shown.get_size()):
		texture = ImageTexture.create_from_image(shown)
		covers[id].texture = texture
		covers[id].sharp.diffuse_texture = texture
	else:
		texture.update(shown)
	covers[id].dirty = false

## Gives the covered pixels of a cover their drawn look, on the picture's own place in the patch. Frost keeps its own
## plain white, so it cannot be taken for fog.
func _wear(id: String, data: PackedByteArray, wide: int, tall: int) -> void:
	var look := _look(id, wide, tall)
	if look.size() != data.size():
		return
	for i in range(0, data.size(), 4):
		if data[i + 3] == 0 or (id == "lens" and data[i] > 186):
			continue
		data[i] = look[i]
		data[i + 1] = look[i + 1]
		data[i + 2] = look[i + 2]

## A look at the cover's size, made once for each size.
func _look(id: String, wide: int, tall: int) -> PackedByteArray:
	var kept: Dictionary = covers[id].get("look", {})
	if kept.get("size") == Vector2i(wide, tall):
		return kept.data
	var sheet := PIXEL.sheet("pz_wipe_small")
	if sheet.texture == null:
		return PackedByteArray()
	var source: Image = (sheet.texture as CanvasTexture).diffuse_texture.get_image()
	if source.is_compressed():
		source.decompress()
	var part := source.get_region(Rect2i(PIXEL.region("pz_wipe_small", LOOKS[id])))
	var box := patch_box(id)
	var k := maxf(1.0, floorf(minf(box.size.x / sheet.cell.x, box.size.y / sheet.cell.y)))
	var corner: Vector2 = (box.size - sheet.cell * k) / 2
	var out := Image.create_empty(wide, tall, false, Image.FORMAT_RGBA8)
	for y in tall:
		for x in wide:
			var at := ((Vector2(x + 0.5, y + 0.5) / Vector2(wide, tall) * box.size - corner) / k).floor()
			out.set_pixel(
				x,
				y,
				part.get_pixel(clampi(int(at.x), 0, part.get_width() - 1), clampi(int(at.y), 0, part.get_height() - 1))
			)
	covers[id].look = {"size": Vector2i(wide, tall), "data": out.get_data()}
	return covers[id].look.data

# ---------------------------------------------------------------- pictures

## Draws the puzzle. The base class calls it inside _draw.
func paint() -> void:
	if mode in ["question", "reply", "done"]:
		paint_question(QUESTION, shown_answers(ANSWERS), answer_aim, mode != "question")
		return
	for id: String in rules.patches:
		_paint_patch(id)
	_paint_hands()
	bubble(talk())
	_paint_lens()
	if mode == "rub" and (rubbing or keys_used):
		_paint_glove(glove, hand, RULES.REACH * cell)

func _paint_patch(id: String) -> void:
	var box := patch_box(id)
	match id:
		"dome":
			_paint_sky(box)
		"mirror":
			_paint_page(box)
		"snow":
			_paint_window(box)
		"crack":
			_paint_crack(box)
		"words":
			_paint_words_mirror(box)
		"lens":
			_paint_telescope(box)
	draw_texture_rect(covers[id].sharp, box, false)
	if id == "words":
		# The words are in the colour of the bare glass: nothing to see until mist settles round them.
		text("Ice is still water.", box.get_center() - Vector2(0, box.size.y * 0.04), TASK, MIRROR)
		text("F.", box.get_center() + Vector2(box.size.x * 0.3, box.size.y * 0.2), TASK, MIRROR)
		_paint_vapour(box, not rules.patches[id].done)
	var done: bool = rules.patches[id].done
	var k := art_scale()
	for side in [
		Rect2(box.position, Vector2(box.size.x, 2 * k)),
		Rect2(Vector2(box.position.x, box.end.y - 2 * k), Vector2(box.size.x, 2 * k)),
		Rect2(box.position, Vector2(2 * k, box.size.y)),
		Rect2(Vector2(box.end.x - 2 * k, box.position.y), Vector2(2 * k, box.size.y))
	]:
		draw_rect(side, FRAME_DONE if done else FRAME)
	if JOBS.has(id):
		var words: String = JOBS[id] + (": done" if done else "")
		var px := font_size(SMALL)
		var plate := Rect2(
			box.position,
			Vector2(FONT.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x + 14, px * 1.5)
		)
		draw_rect(plate, BACK)
		text(words, plate.get_center(), SMALL, GOLD if done else INK)

func _place(box: Rect2, x: float, y: float) -> Vector2:
	return box.position + Vector2(x, y) * box.size

## A picture filling a patch at the biggest whole scale that fits, centred; the rest in the picture's edge colour.
func _picture(id: String, group: String, tag: String, box: Rect2) -> Rect2:
	draw_rect(box, EDGE[id])
	var sheet := PIXEL.sheet(group)
	if sheet.texture == null:
		return box
	var k := maxf(1.0, floorf(minf(box.size.x / sheet.cell.x, box.size.y / sheet.cell.y)))
	var extent: Vector2 = sheet.cell * k
	var place := Rect2((box.get_center() - extent / 2).round(), extent)
	draw_texture_rect_region(sheet.texture, place, PIXEL.region(group, tag))
	return place

func _paint_sky(box: Rect2) -> void:
	var place := _picture("dome", "pz_wipe_big", "dome", box)
	if reduced:
		return
	# A few stars twinkle: single art pixels that brighten and fade.
	var k := place.size.x / 352.0
	for n in 12:
		var at := place.position + Vector2(
			floorf(fposmod(0.31 + n * 0.6180, 1.0) * 340 + 6),
			floorf(fposmod(0.17 + n * 0.4142, 1.0) * 160 + 6)
		) * k
		draw_rect(Rect2(at, Vector2(k, k)), Color(SNOW, 0.5 + 0.5 * sin(time * 2 + n * 1.7)))

func _paint_page(box: Rect2) -> void:
	_picture("mirror", "pz_wipe_big", "page", box)
	var page := Rect2(_place(box, 0.16, 0.1), box.size * Vector2(0.68, 0.8))
	text("Finn's log: the last page", _place(page, 0.5, 0.13), BODY, PAPER_INK)
	text("Old lesson, in another hand:", _place(page, 0.5, 0.31), BODY, PAPER_INK)
	text("Ice is broken water.", _place(page, 0.5, 0.56), 32, Color("7a2f22"))
	text("S.", _place(page, 0.8, 0.8), TASK, Color("7a2f22"))

func _paint_window(box: Rect2) -> void:
	_picture("snow", "pz_wipe_small", "window", box)

func _paint_crack(box: Rect2) -> void:
	var place := _picture("crack", "pz_wipe_small", "crack", box)
	var crack := PackedVector2Array()
	for p in [[32, 31], [51, 44], [70, 35], [90, 52], [109, 44], [131, 57]]:
		crack.append(_place(place, p[0] / 160.0, p[1] / 104.0))
	if rules.patches.crack.done:
		return
	var px := art_scale()
	for n in 4:
		var from: Vector2 = crack[n + 1]
		var fall := 0.3 + n * 0.15 if reduced else fposmod(time * 0.7 + n * 0.31, 1.0)
		art(
			"pz_marks",
			"liquid",
			Vector2(from.x, lerpf(from.y, box.end.y - 8 * px, fall * fall)).snapped(Vector2(px, px))
		)
	draw_rect(
		Rect2(
			_place(box, 0.12, 0.93).snapped(Vector2(px, px)),
			(box.size * Vector2(0.76, 0.05)).snapped(Vector2(px, px))
		),
		STATE_COLOUR.liquid
	)

func _paint_words_mirror(box: Rect2) -> void:
	_picture("words", "pz_wipe_small", "words", box)

func _paint_vapour(box: Rect2, shown: bool) -> void:
	if not shown:
		return
	var clock := 0.0 if reduced else time
	for k in 14:
		var at := _place(
			box,
			0.5 + 0.46 * sin(clock * (0.5 + k % 4 * 0.13) + k * 1.9),
			0.48 + 0.3 * cos(clock * (0.4 + k % 3 * 0.17) + k * 2.7)
		)
		var bit := art_scale()
		draw_rect(Rect2(at.snapped(Vector2(bit, bit)), Vector2(2 * bit, 2 * bit)), Color(SNOW, 0.85))
	var px := font_size(SMALL)
	var plate := Rect2(
		Vector2(box.position.x, box.end.y - px * 1.5),
		Vector2(FONT.get_string_size("Dots: unseen vapor", HORIZONTAL_ALIGNMENT_LEFT, -1, px).x + 12, px * 1.5)
	)
	draw_rect(plate, BACK)
	text("Dots: unseen vapor", plate.get_center(), SMALL, Color("b5e8f4"))

func _paint_telescope(box: Rect2) -> void:
	_picture("lens", "pz_wipe_small", "lens", box)

## A mitten with an arrow: heat goes out of the warm hand into the glass, and out of the glass into the cold one.
func _paint_mitten(at: Vector2, _r: float, which: String) -> void:
	art("pz_mitten", "warm" if which == "in" else "cold", at.snapped(Vector2.ONE * art_scale()))

func _paint_glove(at: Vector2, which: String, r: float) -> void:
	# The hand's reach: a ring of dots, each a whole art pixel.
	var k := art_scale()
	var colour := INK if which.is_empty() else (Color("f5b23c") if which == "in" else Color("84b8ee"))
	for n in 28:
		draw_rect(
			Rect2(
				(at + Vector2.from_angle(n * TAU / 28) * r).snapped(Vector2(k, k)) - Vector2(k, k),
				Vector2(2 * k, 2 * k)
			),
			colour
		)
	if which.is_empty():
		return
	# Beside the finger, so it is not under it.
	_paint_mitten(at + Vector2(r * 1.1, -r * 0.9), r * 0.62, which)

func _paint_hands() -> void:
	for which: String in CONTENT.HEATS:
		var box := hand_box(which)
		var chosen := hand == which
		nine("pz_tile", "chosen" if chosen else "idle", box)
		_paint_mitten(
			box.position + Vector2(box.size.x * 0.5, box.size.y * 0.4),
			minf(box.size.y * 0.3, box.size.x * 0.25),
			which
		)
		text(
			"Warm hand: heat in" if which == "in" else "Cold hand: heat out",
			Vector2(box.get_center().x, box.end.y - font_size(SMALL) * 1.1),
			SMALL
		)
	var box := meter_box()
	var full := 0.0
	for id: String in rules.patches:
		full += rules.share(id) / rules.patches.size()
	text("Done: %d%%" % floori(full * 100), Vector2(box.get_center().x, box.position.y + box.size.y * 0.3), SMALL, GOLD)
	var bar := Rect2(box.position + Vector2(0, box.size.y * 0.58), Vector2(box.size.x, box.size.y * 0.3))
	var k := art_scale()
	bar = Rect2(bar.position.snapped(Vector2(k, k)), bar.size.snapped(Vector2(k, k)))
	nine("pz_gauge", "idle", bar)
	var inside := bar.grow(-3 * k)
	var fill := floorf(inside.size.x * full / k) * k
	if fill > 0:
		draw_rect(Rect2(inside.position, Vector2(fill, inside.size.y)), Color("f5b23c"))
		draw_rect(Rect2(inside.position, Vector2(fill, k)), Color("fff0a3"))

func _paint_lens() -> void:
	var glass := lens()
	nine("pz_lens", "idle", glass)
	var t := 1.0 if reduced else clampf(seen_time / 1.2, 0.0, 1.0)
	var clock := 0.4 if reduced else time
	var grow := glass.size.y / 225.0
	var middle := glass.get_center() + Vector2(0, glass.size.y * 0.06)
	for i in WATER_MODEL.MOLECULE_COUNT:
		var from: Vector2 = WATER_MODEL.state_position(seen.from, i, clock)
		molecule(
			middle + from.lerp(WATER_MODEL.state_position(seen.to, i, clock), t) * grow,
			0.62 * grow,
			sin(clock * 0.6 + i) * 0.5
		)
	var words: String = seen.to.capitalize() if seen.from == seen.to else "%s to %s" % [seen.from.capitalize(), seen.to]
	text(words, Vector2(glass.get_center().x, glass.position.y + font_size(SMALL) * 0.9), SMALL, STATE_COLOUR[seen.to])
