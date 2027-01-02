class_name PhaseLoading
extends Control
## The loading screen: the explorer runs along a road through the three lands at dusk, in the game's own 2:1 view and
## with the game's own tiles and props. Each lamp they pass lights and gives the land its colours back. They wait at the
## laboratory gate while the world is built (one long frame, so nothing can move then), and the gate opens when it is
## ready. scene_transition.gd sets page, reduced and progress, and calls prepare() and release() around a run. Reduced
## Effects: the explorer stands at the gate from the start, no snow falls, and only the lamps change.

const SHEET := preload("res://Scripts/World/Art/prop_sheet.gd")
const FONT := preload("res://assets/fonts/InterfaceSans.tres")
const TEXT := preload("res://Scripts/UI/Theme/text_size.gd")

const ROOT := "res://assets/pixel_v1/"
const NIGHT := Color("08183f")
const PALE := Color("fcfdf5")
const GOLD := Color("f5b23c")
const UNLIT := Color("2c5aa8")

## One fact for each load.
const PAGES := [
	["Melting", "Ice takes in heat and melts into liquid water."],
	["Freezing", "Water gives off heat and freezes into ice."],
	["Evaporation", "Water takes in heat and turns into water vapor."],
	["Condensation", "Water vapor gives off heat and turns into drops of water."],
	["Heat and particles", "Heat makes particles move faster. When heat goes out, they slow down."],
	["Reversible changes", "Ice melts into water, and water can freeze into ice again. It is still the same water."],
]

## Progress waits here until the world is ready.
const HOLD := 0.8

## The ground is a strip of cells: u runs down the road (to the lower right), v across it (to the lower left).
const WIDE := 6
const ROAD := [3, 4]
const LANE := 3.5 # the line the explorer runs on
const GRASS_FROM := 5
const LAB_FROM := 12

## The run, in cells. One run loop covers 64 pixels (explorer.meta.json) in 0.64 s, a cell of road is 22.4 pixels, and
## the way to the gate takes 1.7 s, so the boots do not slide.
## They stop well before the gate, or it would hide them.
const STOP := 11.0
const START := STOP - 7.6
const THROUGH := STOP + 3.6
const GATE := 14.1

## Lamps beside the road: cell along the road and sheet. A lamp lights as the explorer passes it.
const LAMPS := [
	[4.2, "world/lantern"],
	[6.4, "world/lamp_vale"],
	[8.6, "world/lamp_vale"],
	[12.6, "world/lamp_lab"],
	[16.0, "world/lamp_lab"]
]
const LAMP_V := 2.1

## Everything that stands on the ground: sheet, clip, u, v.
const PROPS := [
	["zone_1/tree_pine", "", -7.0, 0.3],
	["zone_1/tree_pine", "", -5.0, 1.2],
	["zone_1/tree_young", "", -3.2, 0.2],
	["zone_1/rocks", "", -2.4, 5.0],
	["zone_1/tree_pine", "", -1.6, 0.6],
	["zone_1/shelter", "idle_warm", 1.6, 0.6],
	["zone_1/tree_young", "", -0.6, 5.1],
	["zone_1/shrub", "", 2.6, 5.0],
	["zone_1/tree_birch", "", 4.4, 0.4],
	["zone_1/rocks", "", 0.8, 5.1],
	["zone_2/flowers", "", 5.6, 5.0],
	["zone_2/windmill", "idle_turning", 6.4, 0.6],
	["zone_2/tree_ripe", "", 8.4, 0.2],
	["zone_2/flowers", "", 8.6, 5.1],
	["zone_2/keeper_hut", "", 9.5, 0.4],
	["zone_2/rocks", "", 10.6, 5.0],
	["zone_3/lab_gate", "gate", GATE, LANE],
	["zone_3/lab_planter", "", 12.9, 5.0],
	["world/landmark_z3l5", "", 16.4, 0.0],
	["zone_3/telescope", "", 17.4, 5.0],
	["zone_3/lab_planter", "", 19.6, 0.6],
	["zone_3/lab_planter", "", 20.4, 5.0],
	["world/landmark_z3l6", "", 22.0, 0.2],
]
const DUSK := Color(0.40, 0.47, 0.74)
const LIT := Color(1.0, 0.98, 0.94)
const MARGIN := 60.0
const COLUMN := 520.0
const NE := 1
const SW := 4
const NW := 8

var learning := true
var reduced := false
var page := 0
var clock := 0.0
var progress := 0.0:
	set(value):
		progress = value
		_redraw()
var stage: Control
var words: Control
var _sheets := {}
var _scale := 3.0
var _origin := Vector2.ZERO

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	stage = _layer("Stage", CanvasItem.TEXTURE_FILTER_NEAREST, _draw_stage)
	words = _layer("Words", CanvasItem.TEXTURE_FILTER_LINEAR, _draw_words)
	resized.connect(_redraw)

func _layer(title: String, filter: CanvasItem.TextureFilter, paint: Callable) -> Control:
	var layer := Control.new()
	layer.name = title
	layer.texture_filter = filter
	layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.draw.connect(paint)
	add_child(layer)
	layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return layer

func _redraw() -> void:
	queue_redraw()
	if stage != null:
		stage.queue_redraw()
		words.queue_redraw()

func _process(delta: float) -> void:
	if not is_visible_in_tree() or not learning or reduced:
		return
	# The world is built in one long frame: do not let the picture jump over it.
	clock += minf(delta, 0.05)
	_redraw()

## Reads the art before the screen shows, so that the first frames are not late.
func prepare() -> void:
	for land in ["snow", "grass", "lab"]:
		for part in ["cap", "path", "path_over", "side", "edge", "decal"]:
			_sheet("terrain/%s_%s" % [land, part])
	for key in ["terrain/band_thaw_over", "terrain/band_kerb_edge", "cast/explorer"]:
		_sheet(key)
	for lamp in LAMPS:
		_sheet(lamp[1])
	for prop in PROPS:
		_sheet(prop[0])

func release() -> void:
	_sheets.clear()

func _sheet(key: String) -> RefCounted:
	if not _sheets.has(key):
		_sheets[key] = SHEET.read(ROOT + key)
	return _sheets[key]

# ---------------------------------------------------------------- the run

## How far along the road the run is at this progress.
static func reach(at: float) -> float:
	if at <= HOLD:
		return lerpf(START, STOP, at / HOLD)
	return lerpf(STOP, THROUGH, (at - HOLD) / (1.0 - HOLD))

func explorer_at() -> float:
	return maxf(STOP, reach(progress)) if reduced else reach(progress)

## 0 dark, 1 lit. The last lamp stands behind the gate, so it lights only when the world is ready.
func lamp(i: int) -> float:
	return clampf((reach(progress) - minf(LAMPS[i][0], THROUGH - 0.8)) / 0.6, 0.0, 1.0)

## How much light falls on a place, in steps, so that the light keeps the look of the tiles.
func light(at: Vector2) -> float:
	var sum := 0.0
	for i in LAMPS.size():
		sum = maxf(sum, lamp(i) * clampf(1.5 - at.distance_to(Vector2(LAMPS[i][0], LAMP_V + 1.0)) / 3.2, 0.0, 1.0))
	sum = maxf(sum, 0.75 * clampf(1.4 - at.distance_to(Vector2(explorer_at(), LANE)) / 2.4, 0.0, 1.0))
	return ceilf(sum * 5.0) / 5.0

func tint(at: Vector2) -> Color:
	return DUSK.lerp(LIT, light(at))

# ---------------------------------------------------------------- drawing

## A place on the ground in art pixels.
static func ground(at: Vector2) -> Vector2:
	return Vector2((at.x - at.y) * 20.0, (at.x + at.y) * 10.0)

static func scatter(u: int, v: int, salt: int) -> int:
	return absi((u * 73856093) ^ (v * 19349663) ^ (salt * 83492791)) / 7

static func land(u: int) -> String:
	return "snow" if u < GRASS_FROM else "grass" if u < LAB_FROM else "lab"

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), NIGHT if learning else Color(0.08, 0.10, 0.12, 0.12))

func _stamp(key: String, frame: int, at: Vector2, colour: Color) -> void:
	var sheet := _sheet(key)
	if sheet == null:
		return
	stage.draw_texture_rect_region(
		sheet.texture,
		Rect2((_origin + (at - sheet.pivot).round() * _scale).round(), sheet.cell * _scale),
		sheet.rects[frame % sheet.rects.size()],
		colour
	)

func _put(key: String, clip: String, at: Vector2, colour: Color, time := 0.0, loops := true) -> void:
	var sheet := _sheet(key)
	if sheet == null:
		return
	var row: Dictionary = sheet.clips.get(clip, sheet.clips.values()[0])
	_stamp(key, int(SHEET.frame_at(row, time, loops).x), ground(at), colour)

func _draw_stage() -> void:
	if not learning or size.x < 1.0:
		return
	_scale = maxf(1.0, floorf(size.y / 240.0))
	# The camera follows at half the explorer's speed, so they also cross the screen.
	var seen := (explorer_at() + STOP) / 2.0 - 0.6
	_origin = (Vector2(size.x * 0.55, size.y * 0.52) - ground(Vector2(seen, LANE)) * _scale).round()
	var middle := roundi(seen)
	var reach_u := ceili(size.x / (20.0 * _scale) / 2.0) + 9
	for u in range(middle - reach_u, middle + reach_u):
		for v in WIDE:
			_cell(u, v)
	var standing := []
	for prop in PROPS:
		standing.append([prop[2] + prop[3], prop])
	for i in LAMPS.size():
		standing.append([LAMPS[i][0] + LAMP_V, i])
	standing.append([explorer_at() + LANE, "explorer"])
	standing.sort_custom(func(a, b): return a[0] < b[0])
	for row in standing:
		_shadow(row[1])
	for row in standing:
		_stand(row[1])
	if not reduced:
		_snow()

func _cell(u: int, v: int) -> void:
	var at := ground(Vector2(u, v))
	var here := land(u)
	var colour := tint(Vector2(u, v))
	var on_road := v in ROAD
	if on_road:
		_stamp("terrain/%s_path" % here, scatter(u, v, 1) % 6, at, colour)
		_stamp("terrain/%s_path_over" % here, NE if v == ROAD[0] else SW, at, colour)
	else:
		_stamp("terrain/%s_cap" % here, [0, 1, 0, 1, 0, 1, 0, 1, 2, 3, 4, 5, 6, 7][scatter(u, v, 2) % 14], at, colour)
	if u == GRASS_FROM:
		_stamp("terrain/band_thaw_over", NW, at, colour)
	elif u == LAB_FROM:
		_stamp("terrain/band_kerb_edge", NW, at, colour)
	if v == 0:
		_stamp("terrain/%s_edge" % here, NE, at, colour)
	if v == WIDE - 1:
		# The cliff under the near side fades into the night.
		for deep in 2:
			_stamp(
				"terrain/%s_side" % here,
				scatter(u, deep, 3) % 4,
				at + Vector2(0, deep * 20),
				colour.lerp(NIGHT, [0.0, 0.6][deep])
			)
		_stamp("terrain/%s_edge" % here, SW, at, colour)
	elif not on_road and scatter(u, v, 4) % 9 == 0:
		_stamp("terrain/%s_decal" % here, scatter(u, v, 5) % 6, at, colour)

func _shadow(thing: Variant) -> void:
	var dark := Color(1, 1, 1, 0.35)
	if thing is int:
		_dark("" + LAMPS[thing][1], Vector2(LAMPS[thing][0], LAMP_V), dark)
	elif thing is String:
		var at := _origin + ground(Vector2(explorer_at(), LANE)) * _scale
		for row in range(-2, 3):
			var half: float = [10, 9, 6][absi(row)] * _scale
			stage.draw_rect(
				Rect2(at + Vector2(-half, row * _scale), Vector2(half * 2.0, _scale)),
				Color(0.08, 0.08, 0.12, 0.35)
			)
	else:
		_dark(thing[0], Vector2(thing[2], thing[3]), dark)

func _dark(key: String, at: Vector2, colour: Color) -> void:
	var sheet := _sheet(key)
	if sheet == null or sheet.shadow == null:
		return
	var under: RefCounted = sheet.shadow
	stage.draw_texture_rect_region(
		under.texture,
		Rect2((_origin + (ground(at) - under.pivot).round() * _scale).round(), under.cell * _scale),
		under.rects[0],
		colour
	)

func _stand(thing: Variant) -> void:
	if thing is int:
		var at := Vector2(LAMPS[thing][0], LAMP_V)
		var on := lamp(thing)
		_put(
			LAMPS[thing][1],
			"idle_on" if on >= 1.0 else "to_on_from_off" if on > 0.0 else "idle_off",
			at,
			tint(at) if on <= 0.0 else Color.WHITE,
			clock if on >= 1.0 else on * 0.2
		)
	elif thing is String:
		var waits := reduced or is_equal_approx(progress, HOLD)
		_put(
			"cast/explorer",
			"idle_south_east" if waits else "run_south_east",
			Vector2(explorer_at(), LANE),
			Color.WHITE,
			clock
		)
	else:
		var at := Vector2(thing[2], thing[3])
		var clip: String = thing[1]
		var time := clock
		if clip == "gate":
			# It opens in the first part of the last step, before the explorer is there.
			var open := clampf((progress - HOLD) / (1.0 - HOLD) * 2.0, 0.0, 1.0)
			clip = "idle_closed" if open <= 0.0 else "idle_open" if open >= 1.0 else "to_open_from_closed"
			time = open * _sheet(thing[0]).clips["to_open_from_closed"].length * 0.99
		_put(thing[0], clip, at, tint(at), time)

## Snow falls over the first land only.
func _snow() -> void:
	for i in 70:
		var u := -9.0 + fposmod(sin(i * 127.1) * 43758.5, 1.0) * (GRASS_FROM + 8.0)
		var v := fposmod(sin(i * 311.7) * 24634.6, 1.0) * WIDE
		var high := 90.0 - fposmod(clock * (22.0 + i % 5 * 4.0) + i * 37.0, 90.0)
		var at := ground(Vector2(u, v)) + Vector2(roundf(sin(clock * 1.3 + i) * 3.0), -roundf(high))
		stage.draw_rect(Rect2(_origin + at.round() * _scale, Vector2.ONE * _scale), Color(PALE, 0.8))

# ---------------------------------------------------------------- words

## The words are in proportion on a screen lower than 720, as the road is, and bigger with Large text.
func text_scale() -> float:
	return minf(1.0, size.y / 720.0) * TEXT.grow()

## The words stand in the empty corner under the road. Measured from the bottom, inside the phone's safe area.
func text_box() -> Rect2:
	var safe := Rect2(Vector2.ZERO, size)
	if OS.has_feature("android"):
		var display := DisplayServer.get_display_safe_area()
		var inverse := get_viewport().get_screen_transform().affine_inverse()
		safe = safe.intersection(
			Rect2(
				inverse * Vector2(display.position),
				inverse * Vector2(display.end) - inverse * Vector2(display.position)
			)
		)
	# Large text keeps its corner: the margins and the column stay, or the longer facts would reach the road.
	var k := text_scale()
	var place := minf(1.0, size.y / 720.0)
	var tall := 70.0 * k + FONT.get_multiline_string_size(
		PAGES[page][1],
		HORIZONTAL_ALIGNMENT_LEFT,
		COLUMN * place,
		roundi(TEXT.BODY * k)
	).y
	return Rect2(safe.position.x + MARGIN * place, safe.end.y - 40.0 * place - tall, COLUMN * place, tall)

func _draw_words() -> void:
	if not learning:
		return
	var box := text_box()
	var k := text_scale()
	var small := roundi(TEXT.BODY * k)
	words.draw_string(
		FONT,
		box.position + Vector2(0, 30 * k),
		PAGES[page][0],
		HORIZONTAL_ALIGNMENT_LEFT,
		-1,
		roundi(32 * k),
		GOLD
	)
	words.draw_multiline_string(
		FONT,
		box.position + Vector2(0, 44 * k + FONT.get_ascent(small)),
		PAGES[page][1],
		HORIZONTAL_ALIGNMENT_LEFT,
		box.size.x,
		small,
		-1,
		PALE
	)
	# The road walked, as dashes.
	for i in 20:
		words.draw_rect(
			Rect2(box.position + Vector2(i * 20.0 * k, box.size.y - 4.0 * k), Vector2(12, 4) * k),
			GOLD if progress * 20.0 >= i + 1.0 - 0.001 else UNLIT
		)
