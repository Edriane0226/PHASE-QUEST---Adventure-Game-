class_name WeatherLayer
extends Node2D
## The weather of the level the explorer is in, as hard pixels (weather_pixels.gd). Presentation only. The weather is
## fixed to the world, not the screen: the camera moves over it. It is drawn into one picture of the view, which is
## shown in one draw call and drawn again only when the weather's frame (every 50 ms) or the view changes. The drawing
## runs on a worker thread, so the game's frame pays only for showing the picture. Paused with the game (the clock
## stands still). Density 3 (dense); Reduced Effects is density 1 with fewer particles, no gusts, wind lines or dust
## devil, short splashes and glints that do not twinkle.

const PIXELS = preload("res://Scripts/World/Weather/weather_pixels.gd")
const SURFACE = preload("res://Scripts/World/Terrain/cube_surface.gd")
const WORKSHOP = preload("res://Scripts/World/Zone1/Workshop/workshop_layout.gd")
const CORE = preload("res://Scripts/World/Zone3/PhaseworksCore/core_layout.gd")
const ROOMS = preload("res://Scripts/World/Zone3/Rooms/lab_rooms.gd")

const DENSITY := 3.0
const REDUCED_DENSITY := 1.0

## Which weather each level has.
const PLACES := {
	"Z1L1": ["snow"],
	"Z1L2": ["snow"],
	"Z1L3": ["snow"],
	"Z1L4": ["snow"],
	"Z1L5": ["snow"],
	"Z1L6": ["snow"],
	"Z2L1": ["dust"],
	"Z2L2": ["dust"],
	"Z2L3": ["vapour"],
	"Z2L4": ["dust"],
	"Z2L5": ["vapour", "bubbles"],
	"Z2L6": ["vapour"],
	"Z3L1": ["frost"],
	"Z3L2": ["frost"],
	"Z3L3": ["frost"],
	"Z3L4": ["frost"],
	"Z3L5": ["frost"],
	"Z3L6": ["frost"],
}

## The story: no rain falls in the Vale until the Skybridge Engine (Z2L6) makes the first of it. From then on it rains
## over the whole Vale, and the things that steam still steam.
const RAIN_MAKER := ["vaporization_and_condensation", 6]
const RAINY := {
	"Z2L1": ["rain"],
	"Z2L2": ["rain"],
	"Z2L3": ["rain", "vapour"],
	"Z2L4": ["rain"],
	"Z2L5": ["rain", "vapour", "bubbles"],
	"Z2L6": ["rain", "vapour"]
}

## The Core stands in its hall (core_hall.gd): inside there are no crystals, only the bubbles in the Core's well.
const CORE_HALL := ["bubbles"]

## Live props that steam: vapour rises from their tops. Z2L3 Dewglass: the warm pond and the shed stove; Z2L5 Steamworks
## Garden: the boiler, its pipes and valve; Z2L6 Skybridge Engine: the heat tower. (The scenery boilers and tanks are
## hidden in the game, so they do not count.)
const VENTS := ["warm_pond", "shed_stove", "steam_boiler", "steam_pipes", "steam_valve", "rain_tower"]

## Vents and boiling props that are only hot in some states: an empty boiler and a closed valve give off nothing.
const HOT_STATES := {
	"steam_boiler": ["boiling"],
	"steam_pipes": ["venting"],
	"steam_valve": ["venting"],
	"rain_tower": ["steaming"]
}

## Props that hold boiling water: bubbles rise from their openings (the levels with bubbles have no open water). Offsets
## from the prop's pivot, from their builders: the Phaseworks Core's well (build_zone3_bigcore.lua, 88 up) and the top
## of the steam boiler's drum (build_zone2_bigsteam.lua).
const BOILING := {"core_drum": Vector2(0, -88), "steam_boiler": Vector2(0, -92)}
const VENT_EVERY := 1.0 # seconds between looks for vents and boiling props
const MARGIN := 8

## Microseconds a frame for looking up ground cells. 600 cells a frame (the rule before) took over 100 ms on a phone
## each time a walk brought new ground into view. Now the ground ahead is learned in small slices before it is needed;
## more time is taken only while the weather waits for it.
const LEARN_AHEAD := 1200
const LEARN_NOW := 2000
const LEARN_LOADING := 10000 # behind the loading screen, so the weather is there when it opens
const KEPT_CELLS := 30000 # with more than this the map starts again
const ON_SCREEN_FALL := 108 # snow seen on screen can land this far below it
const SPARE := 32 # painted beyond the view, so a moving camera needs no new picture until the next weather frame
const NEEDS_WATER := ["rain", "frost", "snow", "dust"] # also learns the ground's biome (GROUND_OF)

## Weather that covers the ground falls only over its own zone's ground, so the snow of Zone 1 stops at the thaw band
## and does not fall over the grass. Cells with no ground take the biome of a neighbour. Snow lands, so a flake is kept
## or left out by the ground it lands on, not by the ground behind it as it falls.
const GROUND_OF := {"snow": "snow", "dust": "grass", "rain": "grass", "frost": "lab"}
var world: Node
var profile: Node
var ground: Node
var clock := 0.0
var reduced := false
var kinds: Array = []
var particles := 0
var last_update_usec := 0 # the game's own cost each frame
var last_paint_usec := 0 # the worker's cost for the last picture
var _frame := -1
var _view := Rect2i() # the area asked for last
var _shown := Rect2i() # the area of the picture on screen
var _texture: ImageTexture
var _vents: Array = []
var _pots: Array = [] # openings of boiling props
var _sources: Array = [] # the vent and boiling props, found again only when props come or go
var _seen_actors := -1
var _vent_clock := 0.0

## Which ground cells are water, filled on this thread (the ground is read only here) and read by the worker. It is
## changed only while no picture is being painted. When the ground refreshes (it can freeze or thaw) the answers are
## learned again beside the old ones. Each new answer goes over the old one at the next picture, and the old ones left
## are dropped when the new ones are complete. The weather never waits for answers: it leaves out what would fall on
## ground not looked up yet.
var _wet := {}
var _wet_generation := -2 # the ground's refresh count the answers belong to (-1 with no ground)
var _wet_area := Rect2() # the area whose cells are all in _wet
var _biome := {} # the ground's biome of each cell in _wet, or "" when unknown
var _high := {} # how high the ground of each cell in _wet is drawn, so snow lands on top of raised ground

## What is being learned: answers not yet in the maps above, the area they will complete (_goal), the block of cells
## round it and the next cell to look at. The block is empty when there is nothing to learn. The ground on screen
## (_first) is learned before the rest of the area.
var _new := {"wet": {}, "biome": {}, "high": {}}
var _late := {"wet": {}, "biome": {}, "high": {}} # while _fresh: the answers in _new the maps above do not have yet
var _low := Vector2i.ZERO
var _top := Vector2i(-1, -1)
var _next := Vector2i.ZERO
var _goal := Rect2()
var _first := Rect2() # empty once it is learned
var _fresh := false # the maps above are out of date, and what is being learned will replace them
var _last_need := Rect2()
var _heading := Vector2.ZERO

## The picture is painted on a worker thread (WorkerThreadPool) from a job holding everything it needs.
var _task := -1
var _job := {}

## Connects this object to the parts of the game it works with. Call it once, before use.
func bind(host: Node) -> void:
	world = host
	profile = host.get_node("/root/PlayerSave")
	ground = host.get_node_or_null("Terrain")
	name = "Weather"
	z_index = 5 # over the ground, props and people; under the HUD
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF

## The Laboratory's rooms have no roof drawn, but nothing falls into them.
func id_is_lab() -> bool:
	return str(world.get("active_subregion_id")).begins_with("Z3")

## The weather where the explorer stands, or none (indoors in the Workshop). The Core's hall has its own.
func wanted() -> Array:
	if not is_instance_valid(world) or not is_instance_valid(world.get("player")):
		return []
	var id: String = str(world.get("active_subregion_id"))
	if id == "Z1L5" and WORKSHOP.inside_room(world.player.position):
		return []
	if id == "Z3L6" and CORE.inside_hall(world.player.position):
		return CORE_HALL
	return RAINY.get(id, PLACES[id]) if id.begins_with("Z2") \
			and profile.is_level_complete(RAIN_MAKER[0], RAIN_MAKER[1]) else PLACES.get(id, [])

func _find_sources() -> void:
	_vents.clear()
	_pots.clear()
	var director: Node = world.get("prop_art")
	if not is_instance_valid(director):
		return
	if director.actors.size() != _seen_actors:
		_seen_actors = director.actors.size()
		_sources.clear()
		for actor: Node in director.actors:
			# Every vent and boiling prop is a sheet prop, which names its sheet; catalog props never steam.
			if not is_instance_valid(actor) or not "base" in actor:
				continue
			var named := str(actor.base).get_file()
			if named in VENTS or BOILING.has(named):
				_sources.append(actor)
	for actor: Node in _sources:
		if not is_instance_valid(actor) or not actor.is_inside_tree() or actor.sheet == null:
			continue
		var sheet := str(actor.base).get_file()
		var anchor: Node2D = actor.sprite.get_parent()
		if not anchor.is_visible_in_tree():
			continue
		if HOT_STATES.has(sheet) and not actor.shown_state().trim_prefix("idle_") in HOT_STATES[sheet]:
			continue
		if sheet in VENTS:
			_vents.append(anchor.global_position - Vector2(0, roundf(actor.sheet.pivot.y * 0.85)))
		if BOILING.has(sheet):
			_pots.append(anchor.global_position + BOILING[sheet])

## The ground the weather can use around this view: every life tile it touches (weather_pixels.gd _lives; snow reaches
## further, to where its flakes land).
func _needed_ground(view: Rect2i) -> Rect2:
	var tile := PIXELS.LIFE_TILE
	var reach: Vector2i = PIXELS.SNOW_REACH if "snow" in kinds else Vector2i(16, 16)
	var x0 := floori((view.position.x - reach.x) / float(tile.x)) * tile.x
	var y0 := floori((view.position.y - 16) / float(tile.y)) * tile.y
	return Rect2(
		x0,
		y0,
		(floori((view.end.x + reach.x) / float(tile.x)) + 1) * tile.x - x0,
		(floori((view.end.y + reach.y) / float(tile.y)) + 1) * tile.y - y0
	).grow(40)

## Looks up some of the cells around this view, then some of those the explorer is walking towards. Runs every frame;
## the worker may be painting, so what is learned waits in _new until _take_learned.
func _learn_ground(view: Rect2i) -> void:
	var need := _needed_ground(view)
	if need.position != _last_need.position:
		if _last_need.has_area():
			_heading = (need.position - _last_need.position).sign()
		_last_need = need
	var waiting := _fresh or not _wet_area.encloses(need)
	if waiting:
		if _goal != need:
			_plan(need)
	elif _next.y > _top.y and _heading != Vector2.ZERO:
		# One more life tile on the side the view moves to.
		var step := _heading * Vector2(PIXELS.LIFE_TILE)
		var ahead := need.merge(Rect2(need.position + step, need.size))
		if not _wet_area.encloses(ahead) and _goal != ahead:
			_plan(ahead)
	if _next.y > _top.y:
		return
	var until := Time.get_ticks_usec() + (LEARN_AHEAD if not waiting else (LEARN_LOADING if _loading() else LEARN_NOW))
	var surface: Variant = ground.get("surface") if is_instance_valid(ground) else null
	while _next.y <= _top.y:
		if Time.get_ticks_usec() >= until:
			return
		var part := _first if _first.has_area() else _goal
		var cell := _next
		_next = Vector2i(_low.x, cell.y + 1) if cell.x >= _top.x else cell + Vector2i(1, 0)
		if _next.y > _top.y and _first.has_area():
			_first = Rect2()
			_block(_goal)
		if _new.wet.has(cell) or (not _fresh and _wet.has(cell)) or not part.has_point(SURFACE.GRID.center(cell)):
			continue
		var data: Dictionary = surface.info(cell) if surface != null else {}
		_new.wet[cell] = surface != null and data.k == SURFACE.EMPTY
		_new.high[cell] = int(data.get("h", 0))
		_new.biome[cell] = _ground_biome(surface, cell)
		if _fresh:
			for key: String in _late:
				_late[key][cell] = _new[key][cell]

func _loading() -> bool:
	var transition := get_node_or_null("/root/SceneTransition")
	return transition != null and transition.busy

## Starts on the cells of an area, those on screen first. Those already known are passed over.
func _plan(area: Rect2) -> void:
	_goal = area
	_first = Rect2(_view_rect()).grow_side(SIDE_BOTTOM, ON_SCREEN_FALL).grow(40).intersection(area)
	_block(_first if _first.has_area() else area)

## The block of cells round an area, from its first cell.
func _block(area: Rect2) -> void:
	var corners: Array[Vector2i] = [
		SURFACE.GRID.cell_at(area.position),
		SURFACE.GRID.cell_at(area.end),
		SURFACE.GRID.cell_at(Vector2(area.end.x, area.position.y)),
		SURFACE.GRID.cell_at(Vector2(area.position.x, area.end.y))
	]
	_low = corners[0]
	_top = corners[0]
	for c in corners:
		_low = _low.min(c)
		_top = _top.max(c)
	_next = _low

## Between two pictures: puts what was learned into the maps the worker reads.
func _take_learned() -> void:
	var done := _next.y > _top.y and _goal.has_area()
	if _fresh:
		# the old answers serve until then, where there is no new one
		if not done:
			_wet.merge(_late.wet, true)
			_biome.merge(_late.biome, true)
			_high.merge(_late.high, true)
			_late = {"wet": {}, "biome": {}, "high": {}}
			return
		_wet = _new.wet
		_biome = _new.biome
		_high = _new.high
		_new = {"wet": {}, "biome": {}, "high": {}}
		_late = {"wet": {}, "biome": {}, "high": {}}
		_fresh = false
	elif not _new.wet.is_empty():
		_wet.merge(_new.wet)
		_biome.merge(_new.biome)
		_high.merge(_new.high)
		_new = {"wet": {}, "biome": {}, "high": {}}
	if done:
		_wet_area = _goal

func _relearn() -> void:
	_new = {"wet": {}, "biome": {}, "high": {}}
	_late = {"wet": {}, "biome": {}, "high": {}}
	_top = Vector2i(-1, -1)
	_next = Vector2i.ZERO
	_goal = Rect2()
	_first = Rect2()
	_fresh = true

## The biome painted on a cell. A cell with no ground (water, a gap) takes the biome of a side that has ground.
func _ground_biome(surface: Variant, cell: Vector2i) -> String:
	if surface == null:
		return ""
	var data: Dictionary = surface.info(cell)
	if data.k != SURFACE.EMPTY:
		return surface.biome_of(cell, data)
	for side: Vector2i in SURFACE.SIDES.values():
		var other: Dictionary = surface.info(cell + side)
		if other.k != SURFACE.EMPTY:
			return surface.biome_of(cell + side, other)
	return ""

func _process(delta: float) -> void:
	var begin := Time.get_ticks_usec()
	_tick(delta)
	last_update_usec = Time.get_ticks_usec() - begin

func _exit_tree() -> void:
	if _task != -1:
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1

func _tick(delta: float) -> void:
	kinds = wanted()
	# Reduced Effects turns the weather off. Painting it kept a phone CPU core busy all the time.
	if profile.data.get("extras", {}).get("level1_reduced_effects", false):
		kinds = []
	clock = fmod(clock + delta, PIXELS.T * PIXELS.MS / 1000.0)
	if "vapour" in kinds or "bubbles" in kinds:
		_vent_clock -= delta
		if _vent_clock <= 0:
			_vent_clock = VENT_EVERY
			_find_sources()
	# The answers change only when the ground refreshes (cube_surface.gd generation), not every 10 seconds as before.
	# Learning them again stalled a phone for about four frames every 10 seconds.
	var watered: bool = kinds.any(func(kind: String) -> bool: return kind in NEEDS_WATER)
	if watered:
		var surface: Variant = ground.get("surface") if is_instance_valid(ground) else null
		var generation: int = surface.generation if surface != null else -1
		if generation != _wet_generation or (_wet.size() > KEPT_CELLS and not _fresh):
			_wet_generation = generation
			_relearn()
		_learn_ground(_padded(_view_rect()))
	if _task != -1:
		# still painting: the last picture stays
		if not WorkerThreadPool.is_task_completed(_task):
			return
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1
		_show(_job)
	if kinds.is_empty():
		if visible:
			hide()
			_frame = -1
		return
	show()
	var next_reduced: bool = profile.data.get("extras", {}).get("level1_reduced_effects", false)
	var t := floori(clock * 1000.0 / PIXELS.MS) % PIXELS.T
	var needed := _view_rect()
	if t == _frame and _view.encloses(needed) and next_reduced == reduced:
		return
	var view := _padded(needed)
	if watered:
		_take_learned()
	_frame = t
	reduced = next_reduced
	_view = view
	_job = {
		"kinds": kinds.duplicate(),
		"frame": t,
		"view": view,
		"reduced": reduced,
		"vents": _vents.duplicate(),
		"pots": _pots.duplicate(),
		"wet": _wet,
		"biome": _biome,
		"high": _high,
		"rooms": ROOMS.silhouettes() if id_is_lab() else ([] as Array[PackedVector2Array])
	}
	_task = WorkerThreadPool.add_task(_paint.bind(_job), false, "Weather")

static func _padded(needed: Rect2i) -> Rect2i:
	var corner := Vector2i(
		floori(needed.position.x / float(SPARE)),
		floori(needed.position.y / float(SPARE))
	) * SPARE - Vector2i.ONE * SPARE
	return Rect2i(corner, (needed.size / SPARE + Vector2i(3, 3)) * SPARE)

func _view_rect() -> Rect2i:
	var seen: Rect2 = get_viewport().get_canvas_transform().affine_inverse() * get_viewport_rect()
	return Rect2i(
		Vector2i(seen.position.floor()) - Vector2i.ONE * MARGIN,
		Vector2i(seen.size.ceil()) + Vector2i.ONE * MARGIN * 2
	)

## On the worker: paints the job's picture. Reads only the job (no nodes), and writes its results into it.
static func _paint(job: Dictionary) -> void:
	var begin := Time.get_ticks_usec()
	var view: Rect2i = job.view
	var wet: Dictionary = job.wet
	var water := func(at: Vector2i) -> bool: return wet.get(SURFACE.GRID.cell_at(Vector2(at)), false)
	var dry := func(at: Vector2i) -> bool: return not wet.get(SURFACE.GRID.cell_at(Vector2(at)), false)
	var biomes: Dictionary = job.biome
	var high: Dictionary = job.high
	var lands := func(at: Vector2i) -> Vector2i:
		var cell := SURFACE.GRID.cell_at(Vector2(at))
		if not biomes.has(cell):
			return Vector2i.ZERO # not looked up yet
		var here: String = biomes[cell]
		if here != "" and here != GROUND_OF.snow:
			return Vector2i.ZERO
		return Vector2i(2 if wet.get(cell, false) else 1, high.get(cell, 0))
	var out := {}
	var count := 0
	var density := REDUCED_DENSITY if job.reduced else DENSITY
	for kind: String in job.kinds:
		var extra: Variant = null
		match kind:
			"vapour":
				extra = job.vents
			"bubbles":
				extra = job.pots
			"rain":
				extra = water
			"frost":
				extra = dry
			"snow":
				extra = lands
		if not GROUND_OF.has(kind) or kind == "snow":
			count += PIXELS.draw(kind, out, job.frame, view, job.reduced, density, extra)
			continue
		# Drawn apart, then kept only over the kind's own ground.
		var part := {}
		count += PIXELS.draw(kind, part, job.frame, view, job.reduced, density, extra)
		var biome: Dictionary = job.biome
		var own: String = GROUND_OF[kind]
		for at: Vector2i in part:
			var under: String = biome.get(SURFACE.GRID.cell_at(Vector2(at)), "unknown")
			if (under == "" or under == own) and not _under_roof(at, job.rooms):
				out[at] = part[at]
	var image := Image.create_empty(view.size.x, view.size.y, false, Image.FORMAT_RGBA8)
	for at: Vector2i in out:
		var p := at - view.position
		if p.x >= 0 and p.y >= 0 and p.x < view.size.x and p.y < view.size.y:
			image.set_pixelv(p, PIXELS.COLOURS[out[at]])
	job.image = image
	job.particles = count
	job.usec = Time.get_ticks_usec() - begin

static func _under_roof(at: Vector2i, rooms: Array[PackedVector2Array]) -> bool:
	for room in rooms:
		# The left, back, right and near corners bound the room.
		if at.x >= room[0].x and at.x <= room[3].x and at.y >= room[2].y and at.y <= room[5].y \
				and Geometry2D.is_point_in_polygon(Vector2(at), room):
			return true
	return false

## Back on the game's thread: shows a finished picture.
func _show(job: Dictionary) -> void:
	var image: Image = job.image
	if _texture == null or _texture.get_size() != Vector2(image.get_size()):
		_texture = ImageTexture.create_from_image(image)
	else:
		_texture.update(image)
	_shown = job.view
	particles = job.particles
	last_paint_usec = job.usec
	queue_redraw()

func _draw() -> void:
	if _texture != null and visible:
		draw_texture(_texture, Vector2(_shown.position))
