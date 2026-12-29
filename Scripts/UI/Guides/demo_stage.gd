class_name DemoStage
extends Control
## Draws one demonstration clip (the format is described in Scripts/Content/Learning/demonstrations.gd) at a whole-number scale,
## in a pixel frame. The first-use pop-up (demonstration_panel.gd) and the Guides (guide_clip.gd) both use it. It keeps
## no clock of its own: whoever owns it sets "time".

const SHEET := preload("res://Scripts/World/Art/prop_sheet.gd")
const MODEL := preload("res://Scripts/UI/Science/water_molecules.gd")

const SHEETS := "res://assets/pixel_v1/%s"

## Beam colours from the palette's meaning pairs. Each mode also has its own dash shape, never colour alone.
## "sun" is sunlight; "light" and "water" are the lab door's light before and after it melts.
const BEAM := {
	"thermal": Color("d9741f"),
	"cryo": Color("6cc6cf"),
	"lens": Color("d6e489"),
	"sun": Color("f5b13d"),
	"light": Color("fcfdf5"),
	"water": Color("6cc6cf")
}
const GROUND := Color("c2c5bb")
const SKY := Color("e9e7db")
const FRAME_DARK := Color("08183f") # The clip is a print with a white edge (blue1, snow5)
const FRAME_LIGHT := Color("fcfdf5")
const LENS := Color("0d2f57")

var clip: Dictionary = {}
var reduced := false
var time := 0.0
var _sheets: Dictionary = {}

## Knob offset of the Fire stick at t, in art pixels: centred, then pushed inside the ring toward the target for half a
## second (looking), past the ring while the beam runs (firing), then let go. Reduced Effects shows the firing push, the
## gesture the clip teaches.
const STICK_RADIUS := 10
const STICK_RING := 6
const STICK_LOOK := 4
const STICK_FIRE := 9

func load_clip(value: Dictionary) -> void:
	clip = value
	for layer: Dictionary in clip.get("layers", []):
		_sheet(str(layer.sheet))
	queue_redraw()

func _sheet(key: String) -> RefCounted:
	if not _sheets.has(key):
		_sheets[key] = SHEET.read(SHEETS % key)
	return _sheets[key]

## The art scale that fits the control now.
func art_scale() -> int:
	var art := Vector2(clip.get("size", [176, 112])[0], clip.get("size", [176, 112])[1]) + Vector2(4, 4)
	return maxi(1, floori(minf(size.x / art.x, size.y / art.y)))

func _draw() -> void:
	if clip.is_empty():
		return
	var art := Vector2(clip.size[0], clip.size[1])
	var k := art_scale()
	var origin := ((size - art * k) / 2).floor()
	# The pixel frame: a dark line and a light inner line, one art pixel each.
	draw_rect(Rect2(origin - Vector2(2, 2) * k, (art + Vector2(4, 4)) * k), FRAME_DARK)
	draw_rect(Rect2(origin - Vector2(1, 1) * k, (art + Vector2(2, 2)) * k), FRAME_LIGHT)
	draw_rect(Rect2(origin, art * k), Color(str(clip.sky)) if clip.has("sky") else SKY)
	var ground := float(clip.get("ground", 20))
	draw_rect(Rect2(origin + Vector2(0, art.y - ground) * k, Vector2(art.x, ground) * k), GROUND)
	for band: Dictionary in clip.get("rects", []):
		if _shown(band, time):
			draw_rect(
				Rect2(origin + Vector2(band.rect[0], band.rect[1]) * k, Vector2(band.rect[2], band.rect[3]) * k),
				Color(str(band.colour))
			)
	if clip.has("sun"):
		_draw_sun(Vector2(clip.sun[0], clip.sun[1]), origin, k)
	for layer: Dictionary in clip.get("layers", []):
		_draw_layer(layer, origin, k)
	for view: Dictionary in clip.get("particles", []):
		_draw_particles(view, origin, k)
	for beam: Dictionary in clip.get("beams", []):
		_draw_beam(beam, origin, k)
	for arrow: Dictionary in clip.get("arrows", []):
		_draw_arrow(arrow, origin, k)
	if clip.has("stick"):
		_draw_stick(origin, k)

static func _shown(layer: Dictionary, t: float) -> bool:
	var spans: Array = layer.get("show", [])
	if spans.is_empty():
		return true
	for span: Array in spans:
		if t >= float(span[0]) and t < float(span[1]):
			return true
	return false

static func position_at(layer: Dictionary, t: float) -> Vector2:
	var path: Array = layer.get("path", [])
	var at := Vector2(layer.at[0], layer.at[1])
	if path.is_empty():
		return at
	if t <= float(path[0][0]):
		return Vector2(path[0][1], path[0][2])
	for i in range(1, path.size()):
		var a: Array = path[i - 1]
		var b: Array = path[i]
		if t <= float(b[0]):
			var span := maxf(0.001, float(b[0]) - float(a[0]))
			return Vector2(a[1], a[2]).lerp(Vector2(b[1], b[2]), (t - float(a[0])) / span).round()
	var last: Array = path.back()
	return Vector2(last[1], last[2])

## The clip and the time inside it at t. A step of 0 seconds lasts as long as its own clip.
static func step_at(sheet: RefCounted, layer: Dictionary, t: float) -> Array:
	var start := 0.0
	var steps: Array = layer.get("steps", [])
	for i in steps.size():
		var name := str(steps[i][0])
		var piece: Dictionary = sheet.clips.get(name, {})
		if piece.is_empty():
			continue
		var span := float(steps[i][1]) if float(steps[i][1]) > 0.0 else float(piece.length)
		# A third value of true plays the change backwards (ice melting along the frames of its freezing).
		if t < start + span or i == steps.size() - 1:
			return [piece, maxf(0.0, span - 0.001 - (t - start)) if steps[i].size() > 2 and steps[i][2] else t - start]
		start += span
	return [{}, 0.0]

func _draw_layer(layer: Dictionary, origin: Vector2, k: int) -> void:
	if not _shown(layer, time):
		return
	var sheet: RefCounted = _sheet(str(layer.sheet))
	if sheet == null:
		return
	var found := step_at(sheet, layer, time)
	var piece: Dictionary = found[0]
	if piece.is_empty():
		return
	var name := str(piece.name)
	# The new explorer's carry and fire clips loop as well; lift and aim play once and hold.
	var looping := name.begins_with("idle") or name.begins_with("walk") or name == "carry" or name.begins_with("carry_") or name.begins_with("fire")
	var frame := int(SHEET.frame_at(piece, float(found[1]), looping).x)
	var at := position_at(layer, time)
	var corner: Vector2 = origin + (at - sheet.pivot) * k
	# A piece bigger than the clip (the ice barrier) is cut at the print's edge.
	var place := Rect2(corner, sheet.cell * k)
	var shown := place.intersection(Rect2(origin, Vector2(clip.size[0], clip.size[1]) * k))
	if layer.has("wipe"):
		# Rubbed away from the left between two moments, in whole art pixels.
		var gone := floorf(
			clampf(
				(time - float(layer.wipe[0])) / maxf(0.001, float(layer.wipe[1]) - float(layer.wipe[0])),
				0.0,
				1.0
			) * sheet.cell.x
		) * k
		shown = shown.intersection(Rect2(place.position + Vector2(gone, 0), place.size - Vector2(gone, 0)))
	if not shown.has_area():
		return
	draw_texture_rect_region(
		sheet.texture,
		shown,
		Rect2(sheet.rects[frame].position + (shown.position - place.position) / k, shown.size / k)
	)

## Dashes from the device to the target. Thermal: long dashes; Cryo: dots; Vacuum: marks moving back to the
## device; Pressure: marks moving out. Under Reduced Effects the dashes hold still.
func _draw_beam(beam: Dictionary, origin: Vector2, k: int) -> void:
	if time < float(beam.start) or time >= float(beam.end):
		return
	var mode := str(beam.mode)
	var from := Vector2(beam.from[0], beam.from[1])
	var to := Vector2(beam.to[0], beam.to[1])
	var steps := int(from.distance_to(to))
	var phase := 0 if reduced else int(time * 24.0)
	var colour: Color = BEAM.get(mode, Color.WHITE)
	var pattern: Array = {
		"thermal": [5, 2],
		"cryo": [1, 2],
		"lens": [1, 3],
		"sun": [7, 1],
		"light": [7, 1],
		"water": [7, 1]
	}.get(mode, [3, 3])
	var period: int = pattern[0] + pattern[1]
	for s in steps + 1:
		if posmod(s - phase, period) >= pattern[0]:
			continue
		var p := from.lerp(to, float(s) / maxf(1.0, steps)).round()
		draw_rect(Rect2(origin + p * k, Vector2(k, k)), colour)
		if mode in ["thermal", "sun", "light", "water"]:
			draw_rect(Rect2(origin + (p + Vector2(0, 1)) * k, Vector2(k, k)), colour)

func stick_push(t: float) -> Vector2:
	var beams: Array = clip.get("beams", [])
	if beams.is_empty():
		return Vector2.ZERO
	var beam: Dictionary = beams[0]
	var direction := (Vector2(beam.to[0], beam.to[1]) - Vector2(beam.from[0], beam.from[1])).normalized()
	if reduced or (t >= float(beam.start) and t < float(beam.end)):
		return (direction * STICK_FIRE).round()
	if t >= float(beam.start) - 0.5 and t < float(beam.start):
		return (direction * STICK_LOOK).round()
	return Vector2.ZERO

## A pixel disc: one rect per row, so no smoothing.
func _disc(centre: Vector2, radius: int, origin: Vector2, k: int, colour: Color) -> void:
	for y in range(-radius, radius + 1):
		var half := floori(sqrt(float(radius * radius - y * y)))
		draw_rect(Rect2(origin + (centre + Vector2(-half, y)) * k, Vector2(half * 2 + 1, 1) * k), colour)

func _draw_stick(origin: Vector2, k: int) -> void:
	var at := Vector2(clip.stick[0], clip.stick[1])
	var push := stick_push(time)
	var firing := push.length() > STICK_RING
	var mode := str(clip.get("beams", [{}])[0].get("mode", ""))
	_disc(at, STICK_RADIUS, origin, k, FRAME_DARK)
	# The ring where firing starts: dotted while looking, solid while firing (shape, not colour alone).
	var dots := 24
	for i in dots:
		if not firing and i % 2 == 1:
			continue
		var p := (at + Vector2.from_angle(i * TAU / dots) * STICK_RING).round()
		draw_rect(Rect2(origin + p * k, Vector2(k, k)), BEAM.get(mode, Color.WHITE) if firing else FRAME_LIGHT)
	_disc(at + push, 3, origin, k, FRAME_LIGHT)
	_disc(at + push, 2, origin, k, BEAM.get(mode, Color.WHITE) if firing else SKY)

func _draw_sun(at: Vector2, origin: Vector2, k: int) -> void:
	_disc(at, 6, origin, k, BEAM.sun)
	for i in 8:
		var way := Vector2.from_angle(i * TAU / 8)
		for reach in [8, 9, 10]:
			draw_rect(Rect2(origin + (at + way * reach).round() * k, Vector2(k, k)), BEAM.sun)

## A heat arrow: gold and pointing at the thing for heat in, blue and pointing away for heat out (pz_arrow). It nudges
## one art pixel along its own direction; under Reduced Effects it holds still.
func _draw_arrow(arrow: Dictionary, origin: Vector2, k: int) -> void:
	if not _shown(arrow, time):
		return
	var sheet := _sheet("interface/pz_arrow")
	var name := str(arrow.clip)
	if sheet == null or not sheet.clips.has("idle_" + name):
		return
	var way: Vector2 = {"r": Vector2.RIGHT, "l": Vector2.LEFT, "u": Vector2.UP, "d": Vector2.DOWN}[name.right(1)]
	var at := Vector2(arrow.at[0], arrow.at[1]) + (
		Vector2.ZERO if reduced else way * roundf(1.0 + sin(time * 5.0) * 2.0)
	)
	draw_texture_rect_region(
		sheet.texture,
		Rect2(origin + (at - sheet.pivot) * k, sheet.cell * k),
		sheet.rects[sheet.clips["idle_" + name].frames[0]]
	)

## The Lens's particle model in a round window: "steps" are states (solid, liquid, gas) and changes (melting,...).
func _draw_particles(view: Dictionary, origin: Vector2, k: int) -> void:
	if not _shown(view, time):
		return
	var sheet := _sheet("interface/pz_mol_s")
	if sheet == null:
		return
	var at := Vector2(view.at[0], view.at[1])
	_disc(at, 43, origin, k, FRAME_LIGHT)
	_disc(at, 42, origin, k, LENS)
	var from := "solid"
	var to := "solid"
	var amount := 0.0
	var start := 0.0
	for step: Array in view.steps:
		var row: Dictionary = MODEL.CHANGES.get(str(step[0]), {})
		from = str(row.get("from", step[0]))
		to = str(row.get("to", step[0]))
		amount = clampf((time - start) / float(step[1]), 0.0, 1.0)
		start += float(step[1])
		if time < start:
			break
	for i in MODEL.MOLECULE_COUNT:
		var place: Vector2 = MODEL.state_position(from, i, time).lerp(MODEL.state_position(to, i, time), amount) * 0.46
		var turn := 0 if to == "solid" and from == "solid" else posmod(roundi(sin(time * 0.6 + i) * 1.2 / (PI / 4)), 8)
		draw_texture_rect_region(
			sheet.texture,
			Rect2(origin + ((at + place).round() - sheet.pivot) * k, sheet.cell * k),
			sheet.rects[sheet.clips["idle_r%d" % turn].frames[0]]
		)
