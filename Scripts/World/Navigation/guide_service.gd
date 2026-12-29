class_name GuideService
extends Node2D
## Shows the way to the current task. The task is the one the HUD names: a sleeping beacon, the first task of the level
## not yet done (its "at" in chunk.quests), the way out, or the next level. It gives nothing away about how a puzzle is
## solved: a task with a choice of places has "area", and the marks go once the explorer is there. In the world: a gold
## arrow on the ground round the explorer while the place is out of view, and a gold pointer over the place when it is
## in view. The small map and the full map show the same place and a dotted way to it (world_map.gd). The way is found
## on the baked map (land, water, trails), so it goes over the bridges and never straight through a river. It is worked
## out in another thread. Presentation only: it opens, unlocks and saves nothing.

const MAP := preload("res://Scripts/World/Navigation/world_map.gd")
const ICONS := preload("res://Scripts/UI/WorldHUD/map_icons.gd")

## Closer than this the object's own glow is enough; in an area, closer than AREA.
const NEAR := 64.0
const AREA := 190.0

## The arrow points at the way this far ahead of the explorer.
const AHEAD := 150.0

## A new way is worked out when the explorer is this far from the old one.
const ASTRAY := 110.0

## The arrow goes round the explorer's middle, clear of the head and the feet.
const RING := Vector2(56, 44)
const WAIST := 20.0

## Where a puzzle piece stands in the way, the arrow moves out past it, up to this many times as far.
## Further out it would no longer belong to the explorer, so it hides until they step away.
const FURTHEST := 1.8

## Further than this the arrow helps as well, even when the place is already in view.
const LONG := 240.0
const OFF_TRAIL := 2.0
const LEDGE := 6.0
var world: Node

## {"at","height","text","kind","area","level"}; kind is "beacon", "task", "leave" or "next". Empty: nothing to show.
var target: Dictionary = {}
var path := PackedVector2Array()
var arrow: Sprite2D
var pointer: Sprite2D
var _clock := 0.0
var _age := 1.0
var _near := 0
var _task := -1
var _job: Dictionary = {}
var _grid: AStarGrid2D
var _grid_key := ""
var _data := PackedByteArray()
var _width := 0
var _asked := Vector2.INF

## Connects this object to the parts of the game it works with. Call it once, before use.
func bind(host: Node) -> void:
	world = host
	z_index = 1001 # over the fog, so a sleeping beacon can be found
	z_as_relative = false
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	process_priority = 101
	process_mode = Node.PROCESS_MODE_ALWAYS # the full map pauses the game and still needs the way
	arrow = Sprite2D.new()
	arrow.name = "Arrow"
	add_child(arrow)
	pointer = Sprite2D.new()
	pointer.name = "Pointer"
	pointer.texture = ICONS.texture("pointer")
	add_child(pointer)
	arrow.hide()
	pointer.hide()
	var picture: Texture2D = world.map_provider.map_texture if is_instance_valid(world.map_provider) else null
	var image: Image = picture.get_image() if picture != null else null
	if image != null and not image.is_empty():
		if image.get_format() != Image.FORMAT_RGB8:
			image.convert(Image.FORMAT_RGB8)
		_data = image.get_data()
		_width = image.get_width()

# ---------------------------------------------------------------- where to go

func find() -> Dictionary:
	var id: String = world.active_subregion_id
	if id.is_empty() or world.access == null or not is_instance_valid(world.waypoints):
		return {}
	if world.access.completed(id):
		return _next(id)
	if not world.waypoints.is_awake(id):
		return {"at": world.waypoints.sites[id].ground, "text": "Wake the beacon", "kind": "beacon", "level": id}
	var chunk: Node = world.active_chunk()
	if chunk == null or chunk.quests.is_empty():
		return {}
	for quest: Dictionary in chunk.quests:
		if quest.get("state", "") == "done":
			continue
		return {
			"at": quest.at,
			"text": str(quest.text),
			"kind": "task",
			"area": quest.get("area", false),
			"level": id
		} if quest.get("at") is Vector2 else {}
	var way_out := _exit(chunk)
	return {"at": way_out, "text": "Go to the exit", "kind": "leave", "level": id} if way_out.is_finite() else {}

func _exit(chunk: Node) -> Vector2:
	var provider: Node = chunk.runtime_provider
	if is_instance_valid(provider):
		var points: Variant = provider.get("points")
		if points is Dictionary and points.get("exit") is Vector2:
			return points.exit
		var pieces: Variant = provider.get("pieces")
		if pieces is Dictionary and is_instance_valid(pieces.get("exit")):
			return pieces.exit.global_position
	return Vector2.INF

## From a finished level: the next level's beacon, or the crossing when it lies in another land.
func _next(id: String) -> Dictionary:
	for row: Dictionary in world.access.rows:
		if not world.access.allowed(row.id) or world.access.completed(row.id):
			continue
		var result := {"text": "Go to %s" % row.name, "kind": "next", "level": row.id}
		if row.id.left(2) == id.left(2):
			if not world.waypoints.sites.has(row.id):
				return {}
			result.at = world.waypoints.sites[row.id].ground
			return result
		for c: Dictionary in world.connections:
			if c.source.left(2) == id.left(2) and c.destination.left(2) != id.left(2):
				result.at = Vector2(c.source_anchor[0], c.source_anchor[1])
				return result
		return {}
	return {}

## A line for the HUD when the level has no task left to name.
func extra_task() -> String:
	return str(target.text) if target.get("kind", "") in ["leave", "next"] else ""

func _aim() -> void:
	var next := find()
	if next.is_empty():
		target = {}
		path = PackedVector2Array()
		_asked = Vector2.INF
		return
	var moved: bool = target.is_empty() or next.at.distance_to(target.at) > 1.0
	next.height = float(world.geometry.height_record(next.at).get("height", 0.0)) if moved else target.height
	target = next
	if moved:
		path = PackedVector2Array()
		_asked = Vector2.INF
	_follow()
	if _task < 0 and (_asked != target.at or _off_path() > ASTRAY):
		_ask()

# ---------------------------------------------------------------- the way

func _follow() -> void:
	_near = 0
	var best := INF
	for i in path.size():
		var far := path[i].distance_squared_to(world.player.position)
		if far < best:
			best = far
			_near = i

func _off_path() -> float:
	return path[_near].distance_to(world.player.position) if not path.is_empty() else 0.0

func _ask() -> void:
	_asked = target.at
	if _data.is_empty():
		return
	var levels: Array = [world.active_subregion_id, target.level]
	var box := Rect2(world.player.position, Vector2.ZERO).expand(target.at)
	for id: String in levels:
		if world.access.polygons.has(id):
			for point: Vector2 in world.access.polygons[id]:
				box = box.expand(point)
	var open := PackedInt32Array()
	for id: String in world.map_provider.ids:
		if world.access.allowed(id):
			open.append(world.map_provider.ids.find(id) + 1)
	_job = {
		"from": cell(world.player.position),
		"to": cell(target.at),
		"box": Rect2i(cell(box.position), cell(box.end) - cell(box.position) + Vector2i.ONE),
		"open": open,
		"at": target.at
	}
	_task = WorkerThreadPool.add_task(_work.bind(_job), false, "Guide path")

static func cell(ground: Vector2) -> Vector2i:
	return Vector2i(((ground - Vector2(0, MAP.TOP)) / MAP.MAP_UNIT).floor())

static func ground(at: Vector2i) -> Vector2:
	return (Vector2(at) + Vector2.ONE * 0.5) * MAP.MAP_UNIT + Vector2(0, MAP.TOP)

## Runs in another thread. It reads only the job, the map's bytes and its own grid.
func _work(job: Dictionary) -> void:
	var key := str(job.box, job.open)
	if key != _grid_key:
		_grid_key = key
		_grid = _build(job.box.intersection(Rect2i(0, 0, _width, _data.size() / 3 / _width)), job.open)
	var found := PackedVector2Array()
	if _grid.is_in_boundsv(job.from) and _grid.is_in_boundsv(job.to):
		for spot: Vector2i in _grid.get_id_path(job.from, job.to, true):
			found.append(ground(spot))
	job.path = found

func _build(box: Rect2i, open: PackedInt32Array) -> AStarGrid2D:
	var grid := AStarGrid2D.new()
	grid.region = box
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	grid.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	grid.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	grid.update()
	grid.fill_weight_scale_region(box, OFF_TRAIL)
	var above := PackedInt32Array()
	above.resize(box.size.x)
	for y in range(box.position.y, box.end.y):
		var left := 0
		for x in range(box.position.x, box.end.x):
			var k := (y * _width + x) * 3
			var kind := roundi(_data[k + 1] / float(MAP.CLASS_STEP))
			var spot := Vector2i(x, y)
			if kind < 2 or not open.has(roundi(_data[k] / float(MAP.OWNER_STEP))):
				grid.set_point_solid(spot)
				kind = 0
			elif kind == 7:
				grid.set_point_weight_scale(spot, 1.0)
			else:
				var up := above[x - box.position.x]
				if (left > 1 and left < 7 and left != kind) or (up > 1 and up < 7 and up != kind):
					grid.set_point_weight_scale(spot, LEDGE)
			left = kind
			above[x - box.position.x] = kind
	return grid

func _collect() -> void:
	if _task < 0 or not WorkerThreadPool.is_task_completed(_task):
		return
	WorkerThreadPool.wait_for_task_completion(_task)
	_task = -1
	if not target.is_empty() and _job.at == target.at:
		path = _job.get("path", PackedVector2Array())
		_follow()
	_job = {}

## What is left of the way, for the maps.
func way() -> PackedVector2Array:
	return path.slice(mini(_near + 3, path.size())) if not path.is_empty() else path

## The place on the way that the arrow points at.
func ahead() -> Vector2:
	var here: Vector2 = world.player.position
	for i in range(_near, path.size()):
		if path[i].distance_to(here) >= AHEAD:
			return path[i]
	return target.at

# ---------------------------------------------------------------- in the world

func _reduced() -> bool:
	return world.get_node("/root/PlayerSave").data.get("extras", {}).get("level1_reduced_effects", false)

func _resting() -> bool:
	var input: Node = world.input_adapter
	return target.is_empty() or not input.modal.is_empty() or world.dead or world.hp <= 0 \
			or not world._transit.is_empty()

func _process(delta: float) -> void:
	if world == null or world.geometry == null or not is_instance_valid(world.player):
		return
	_clock += delta
	_age += delta
	_collect()
	if _age >= 0.25:
		_age = 0.0
		_aim()
	if _resting():
		arrow.hide()
		pointer.hide()
		return
	var far: float = world.player.position.distance_to(target.at)
	if far < (AREA if target.get("area", false) else NEAR):
		arrow.hide()
		pointer.hide()
		return
	var top: Vector2 = target.at - Vector2(0, target.height + (96.0 if target.kind == "beacon" else 72.0))
	var on_screen: Vector2 = get_viewport().get_canvas_transform() * top
	var seen: bool = get_viewport_rect().grow(-24).has_point(on_screen)
	pointer.visible = seen
	arrow.visible = not seen or far > LONG
	if seen:
		pointer.global_position = (top - Vector2(0, 0.0 if _reduced() else 3.0 + 3.0 * sin(_clock * 4.0))).round()
	if arrow.visible:
		var way_on: Vector2 = ahead() - world.player.position
		if way_on.is_zero_approx():
			arrow.hide()
			return
		arrow.texture = ICONS.arrow(way_on.angle())
		var reach := 1.0 if _reduced() else 1.0 + 0.07 * sin(_clock * 5.0)
		var middle: Vector2 = world.player.global_position - Vector2(0, world.player._display_floor + WAIST)
		var out := way_on.normalized() * RING
		var clear := _past_pieces(middle, out)
		if clear <= 0.0:
			arrow.hide()
			return
		arrow.global_position = (middle + out * reach * clear).round()

## How many times as far out the arrow must go so that it covers no puzzle piece. 0 when it cannot get past them.
func _past_pieces(middle: Vector2, out: Vector2) -> float:
	var glow: Node = world.get_node_or_null("InteractionGlow")
	if glow == null:
		return 1.0
	var pieces: Array[Rect2] = glow.kept_clear()
	if pieces.is_empty():
		return 1.0
	var extent := arrow.texture.get_size()
	var far := 1.0
	while far <= FURTHEST:
		var area := Rect2(middle + out * far - extent * .5, extent)
		if not pieces.any(func(box: Rect2) -> bool: return box.intersects(area)):
			return far
		far += 0.1
	return 0.0

func _exit_tree() -> void:
	if _task >= 0:
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1
