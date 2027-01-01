class_name LightService
extends Node
## Light that leads the way. A few lamps stand on the trail before each level's way on (its exits and beacon, then its
## stations): one near the goal and one further back, and never more than two in one view, so the eye follows the light
## to the next thing to do. Open ground away from the goals stays dark. Presentation only: lamps are not solid and
## change nothing that is saved. Zone 1 uses the lantern (world/lantern), Zone 2 the same lantern on grass
## (world/lamp_vale) and Zone 3 a steel lamp (world/lamp_lab), all from tools/art/pixel_v1/build_lamps.lua and
## build_zone1_props.lua. Under each lamp a faint pool of light is drawn on the ground in two hard pixel steps: pale
## yellow, not orange (orange is heat), and white in the lab, not blue (ice blue is cold).

const SHEET_PROP := preload("res://Scripts/World/Art/sheet_prop.gd")
const ANCHOR := preload("res://Scripts/World/Runtime/grounded_visual.gd")
const CORE := preload("res://Scripts/World/Zone3/PhaseworksCore/core_layout.gd")
const ROOMS := preload("res://Scripts/World/Zone3/Rooms/lab_rooms.gd")

const SHEETS := [
	"res://assets/pixel_v1/world/lantern",
	"res://assets/pixel_v1/world/lamp_vale",
	"res://assets/pixel_v1/world/lamp_lab"
]
const POOL_COLOURS := [Color("fff0a3"), Color("fff0a3"), Color("fcfdf5")]
const NONE := -999

## Distances back along the trail from a goal, in world units: one lamp near the goal, one further back.
const LEAD := [70.0, 260.0]
const SIDE := 30.0 ## From the trail's middle line to a lamp's foot.
const TRAIL_CLEAR := 20.0 ## No lamp foot this close to any trail line.
const SPOT_CLEAR := 36.0 ## Nor this close to a station, checkpoint, beacon or exit.
const LAMP_SPACING := 70.0
const GOAL_REACH := 140.0 ## A trail this close to a goal leads to it.
const MAX_LAMPS := 10 ## In one level.

## Lamps are few, so each one means "this way" (the screen must not fill with lamps). Within VIEW of a lamp (half the
## game's 640 by 360 view each way) stands at most PER_VIEW other lamp, the level's own lanterns (the Garden's)
## included.
const VIEW := Vector2(320, 180)
const PER_VIEW := 1

## Places where a lamp would hide something: in front of the sunny rock, and behind the keeper's hut.
const KEEP_FREE := {"Z2L1": [Vector2(8594, 6100), Vector2(8875, 5790)]}
var world: Node
var surface: RefCounted

## id -> Array of {"at", "height"}
var lamps: Dictionary = {}

## Connects this object to the parts of the game it works with. Call it once, before use.
func bind(host: Node) -> void:
	world = host
	surface = world.art_layers[0].surface if not world.art_layers.is_empty() else null
	for chunk: Node2D in world.chunks.values():
		var id: String = chunk.subregion_id
		if lamps.has(id) or not world.access.polygons.has(id):
			continue
		lamps[id] = []
		for spot: Vector2 in plan(id):
			_build(chunk, id, spot)

## The lamp places of one level. The same level always gives the same places.
func plan(id: String) -> Array:
	var lines := trails(id)
	var goals := goals_of(id)
	var places: Array = KEEP_FREE.get(id, []).duplicate()
	for goal: Vector2 in goals:
		places.append(goal)
	var model: RefCounted = world.geometry.region_models[id]
	var polygon: PackedVector2Array = world.access.polygons[id]
	for stop: Dictionary in model.data.exploration_stops:
		var at := Vector2(stop.ground_xy[0], stop.ground_xy[1])
		if Geometry2D.is_point_in_polygon(at, polygon):
			places.append(at)
	var district: Node = world.chunks.get(id + ".shell")
	if district != null and district.has_node("Layout/Checkpoints"):
		for marker: Node2D in district.get_node("Layout/Checkpoints").get_children():
			places.append(marker.global_position)
	var chosen: Array = []
	var lit := lanterns_of(id)
	for goal: Vector2 in goals:
		var line := _nearest_line(goal, lines)
		if line.is_empty():
			continue
		var walk := _walk_from(goal, line.points)
		var side := 1.0
		for lead in LEAD:
			if chosen.size() >= MAX_LAMPS:
				break
			var stop := _along(walk, lead)
			if stop.is_empty():
				break
			for flip in [side, -side]:
				var at: Vector2 = (stop.at + stop.normal * SIDE * flip).round()
				if _fits(id, at, lines, places, chosen, lit):
					chosen.append(at)
					lit.append(at)
					side = -flip
					break
	return chosen

## Lanterns the level already has (the Garden's details), so new lamps do not crowd them.
func lanterns_of(id: String) -> Array:
	var found: Array = []
	var district: Node = world.chunks.get(id + ".shell")
	if district == null or not district.has_node("Details"):
		return found
	for node: Node in district.get_node("Details").get_children():
		if node is Node2D and str(node.name).begins_with("Lamp"):
			found.append(node.global_position)
	return found

func _fits(id: String, at: Vector2, lines: Array, places: Array, chosen: Array, lit: Array) -> bool:
	if world.access.region_at(at) != id:
		return false
	# A trail lamp stands outdoors, never in the Core's hall (core_hall.gd) or against its walls.
	if id == "Z3L6" and CORE.inside_hall(at, 24.0):
		return false
	if ROOMS.inside(id, at, 28.0):
		return false
	if surface != null:
		var h: int = surface.height_at(floori(at.x), floori(at.y))
		if h == NONE:
			return false
		for o in [Vector2(-4, 0), Vector2(4, 0), Vector2(0, -2), Vector2(0, 2)]:
			if surface.height_at(floori(at.x + o.x), floori(at.y + o.y)) != h:
				return false
		# Not on a floor that comes or goes (a deck that opens later): the walking floor must be the painted ground.
		var floor: Variant = world.geometry.height_record(at).get("height")
		if floor == null or absf(float(floor) - h) > 2.0:
			return false
	if not world.geometry.standable(at, false, false, false):
		return false
	# Nothing grows or stands on the planks of a bridge.
	if world.geometry.height_record(at).get("kind", "") == "bridge":
		return false
	for line: Dictionary in lines:
		if _distance_to_line(at, line.points) < TRAIL_CLEAR:
			return false
	for p: Vector2 in places:
		if at.distance_to(p) < SPOT_CLEAR:
			return false
	for p: Vector2 in chosen:
		if at.distance_to(p) < LAMP_SPACING:
			return false
	var crowd := 0
	for p: Vector2 in lit:
		if absf(p.x - at.x) < VIEW.x and absf(p.y - at.y) < VIEW.y:
			crowd += 1
	if crowd > PER_VIEW:
		return false
	var site: Dictionary = world.landmarks.sites.get(id, {}) if world.get("landmarks") != null else {}
	if not site.is_empty() and absf(at.x - site.ground.x) < 80 and at.y > site.ground.y - 150 \
			and at.y < site.ground.y + 60:
		return false
	return true

## Stations of the level, its beacon and the ends of its exits.
func goals_of(id: String) -> Array:
	var found: Array = []
	var model: RefCounted = world.geometry.region_models[id]
	var polygon: PackedVector2Array = world.access.polygons[id]
	for station: Dictionary in model.data.stations:
		if station.get("subregion", "") == id:
			found.append(Vector2(station.ground_xy[0], station.ground_xy[1]))
	if world.get("waypoints") != null and world.waypoints.sites.has(id):
		found.append(world.waypoints.sites[id].ground)
	for c: Dictionary in world.connections:
		if c.source == id:
			found.append(Vector2(c.source_anchor[0], c.source_anchor[1]))
		if c.destination == id:
			found.append(Vector2(c.destination_anchor[0], c.destination_anchor[1]))
	# The way on (the exits, then the beacon) before the stations, so the few lamps mark the way through the level.
	found.reverse()
	# A hidden reservation of an old layout can stand in the water now; only goals on ground count.
	return found.filter(
		func(p: Vector2) -> bool: return Geometry2D.is_point_in_polygon(p, polygon) and not world.geometry.height_record(p).is_empty()
	)

func trails(id: String) -> Array:
	var model: RefCounted = world.geometry.region_models[id]
	var polygon: PackedVector2Array = world.access.polygons[id]
	var lines: Array = []
	for line: Dictionary in model.data.local_branches + model.data.review_routes:
		var points := PackedVector2Array(line.points.map(func(p: Array) -> Vector2: return Vector2(p[0], p[1])))
		var inside := 0
		for p in points:
			if Geometry2D.is_point_in_polygon(p, polygon):
				inside += 1
		if points.size() > 1 and inside * 2 >= points.size():
			lines.append({"points": points})
	return lines

func _nearest_line(goal: Vector2, lines: Array) -> Dictionary:
	var best: Dictionary = {}
	var gap := GOAL_REACH
	for line: Dictionary in lines:
		var d := _distance_to_line(goal, line.points)
		if d < gap:
			gap = d
			best = line
	return best

## The trail as a walk that ends at the point nearest the goal, read backwards from there: the longer side of the trail.
func _walk_from(goal: Vector2, points: PackedVector2Array) -> PackedVector2Array:
	var best := 0
	var gap := INF
	var foot := points[0]
	for i in range(1, points.size()):
		var p := Geometry2D.get_closest_point_to_segment(goal, points[i - 1], points[i])
		if goal.distance_to(p) < gap:
			gap = goal.distance_to(p)
			best = i
			foot = p
	var before := PackedVector2Array([foot])
	for i in range(best - 1, -1, -1):
		before.append(points[i])
	var after := PackedVector2Array([foot])
	for i in range(best, points.size()):
		after.append(points[i])
	return before if _length(before) >= _length(after) else after

func _length(points: PackedVector2Array) -> float:
	var total := 0.0
	for i in range(1, points.size()):
		total += points[i - 1].distance_to(points[i])
	return total

## The point a distance along a walk, and the walk's sideways direction there.
func _along(walk: PackedVector2Array, distance: float) -> Dictionary:
	var left := distance
	for i in range(1, walk.size()):
		var length := walk[i - 1].distance_to(walk[i])
		if length <= 0.0:
			continue
		if left <= length:
			var direction := (walk[i] - walk[i - 1]) / length
			return {"at": walk[i - 1] + direction * left, "normal": direction.orthogonal()}
		left -= length
	return {}

func _distance_to_line(at: Vector2, points: PackedVector2Array) -> float:
	var best := INF
	for i in range(1, points.size()):
		best = minf(best, at.distance_to(Geometry2D.get_closest_point_to_segment(at, points[i - 1], points[i])))
	return best

func _build(chunk: Node2D, id: String, at: Vector2) -> void:
	var zone := clampi(int(id.substr(1, 1)) - 1, 0, 2)
	var height := float(surface.height_at(floori(at.x), floori(at.y))) if surface != null else float(
		world.geometry.height_record(at).get("height", 0.0)
	)
	var anchor: Node2D = ANCHOR.new()
	anchor.name = "Lamp"
	anchor.position = at
	anchor.elevation = height
	world.district_art_parent(chunk).add_child(anchor)
	var pool := Pool.new()
	pool.colour = POOL_COLOURS[zone]
	anchor.visuals.add_child(pool)
	SHEET_PROP.attach(world.prop_art, anchor, SHEETS[zone], "on")
	lamps[id].append({"at": at, "height": height, "node": anchor}) # node: the light pass hangs the lamp's light on it

## A faint pool of light on the ground under a lamp: two 2:1 ellipses in hard pixel rows, drawn over the ground and
## under every prop and person.
class Pool extends Node2D:
	var colour := Color.WHITE
	func _ready() -> void:
		z_as_relative = false
		z_index = -50
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	func _draw() -> void:
		# The lamp hangs right of its post; the pool sits under the lamp.
		_ellipse(Vector2(8, 1), 38, colour * Color(1, 1, 1, 0.10))
		_ellipse(Vector2(8, 1), 22, colour * Color(1, 1, 1, 0.12))
	func _ellipse(centre: Vector2, half: int, tint: Color) -> void:
		var down := half / 2
		for dy in range(-down, down + 1):
			var w := int(round(half * sqrt(maxf(0.0, 1.0 - pow(float(dy) / (down + 0.5), 2.0)))))
			draw_rect(Rect2(centre.x - w, centre.y + dy, w * 2 + 1, 1), tint)
