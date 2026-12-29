class_name TrailDressing
extends Node
## Where a trail runs a long way past plain ground, a small group of the level's own dressing stands beside it, so the
## walk always has something to steer by. Each group is 3 to 5 copies of trees, rocks and plants already in the level
## (planters in the lab), on one height of whole ground, beside the trail and out of every lane, like the groups of step
## 4 (walk_survey.gd --focus=groups). Presentation only: scenery is not solid in the campaign and nothing here is saved.
## The same level always gets the same groups.

const PIECE := preload("res://Scripts/World/Runtime/authored_grounded_visual.gd")

const NONE := -999
const STEP := 120.0 ## Along a trail between looks.
const PLAIN := 200.0 ## A trail point with no tree, rock, shrub or planter this close is plain ground.
const RUN := 3 ## Plain looks in a row before a group is added (a stretch of about 360).
const GROUP_GAP := 420.0 ## Between two added groups.
const OFFSET := [80.0, 100.0, 120.0] ## From the trail to the group's middle.
const TREE_LANE := 36.0
const LOW_LANE := 18.0
const SPOT_CLEAR := 60.0
const LAMP_CLEAR := 40.0

## Places in a group around its middle, in ground units across (down is half): the first takes the biggest piece.
const SLOTS := [
	Vector2(0, 0), Vector2(22, 0), Vector2(-20, 4), Vector2(8, 10), Vector2(-8, -9), Vector2(30, 8),
	Vector2(-30, -6)
]
var world: Node
var surface: RefCounted

## id -> Array of {"at", "pieces"}
var groups: Dictionary = {}

## Connects this object to the parts of the game it works with. Call it once, before use.
func bind(host: Node) -> void:
	world = host
	surface = world.art_layers[0].surface if not world.art_layers.is_empty() else null
	if surface == null:
		return
	var by_level := {}
	for prop in world.props:
		if not is_instance_valid(prop) or not prop is Node2D or not dressing(prop):
			continue
		var id: String = world.access.region_at(prop.global_position)
		if id.is_empty():
			continue
		if not by_level.has(id):
			by_level[id] = []
		by_level[id].append(prop)
	for id: String in by_level:
		groups[id] = []
		_dress(id, by_level[id])

static func dressing(prop: Node) -> bool:
	var asset: String = prop.get_meta("asset_id", "")
	if asset.contains("reed"):
		return false
	for word in ["snow_", "sun_", "flower", "planter", "tree", "rock", "shrub", "tuft", "bush", "stone"]:
		if asset.contains(word):
			return true
	return false

static func rank(prop: Node) -> int:
	var asset: String = prop.get_meta("asset_id", "")
	if asset.contains("tree") or asset.contains("planter"):
		return 0
	if asset.contains("rock") or asset.contains("stone") or asset.contains("shrub") or asset.contains("bush"):
		return 1
	return 2

func _dress(id: String, pieces: Array) -> void:
	var kinds: Array = [[], [], []]
	for prop: Node2D in pieces:
		if prop.get_node_or_null("Visuals/Artwork") is Sprite2D:
			kinds[rank(prop)].append(prop)
	if kinds[0].is_empty() and kinds[1].is_empty():
		return
	var lines := _trails(id)
	var places := _places(id)
	var lamps: Array = world.lights.lamps.get(id, []).map(
		func(l: Dictionary) -> Vector2: return l.at
	) if world.get("lights") != null else []
	# Tufts and flowers are too small to steer by: only bigger pieces end a plain stretch.
	var near: Array = pieces.filter(func(p: Node2D) -> bool: return rank(p) < 2).map(
		func(p: Node2D) -> Vector2: return p.global_position
	)
	var added: Array = []
	var seed := 0
	for line: Dictionary in lines:
		var points: PackedVector2Array = line.points
		var run := 0
		var along := 0.0
		for i in range(1, points.size()):
			var length := points[i - 1].distance_to(points[i])
			if length <= 0.0:
				continue
			var direction := (points[i] - points[i - 1]) / length
			while along <= length:
				var at := points[i - 1] + direction * along
				along += STEP
				if near.any(func(p: Vector2) -> bool: return p.distance_to(at) < PLAIN):
					run = 0
					continue
				run += 1
				if run < RUN:
					continue
				if added.any(func(p: Vector2) -> bool: return p.distance_to(at) < GROUP_GAP):
					continue
				seed += 1
				var middle := _middle(id, at, direction.orthogonal(), seed, lines, places, lamps)
				if not middle.is_finite():
					continue
				var made := _group(id, middle, kinds, seed, lines, places, lamps)
				if made.size() < 3:
					for piece: Node in made:
						piece.queue_free()
					continue
				for piece: Node2D in made:
					world.props.append(piece)
				near.append(middle)
				added.append(middle)
				groups[id].append({"at": middle, "pieces": made.size()})
				run = 0
			along -= length

func _middle(id: String, at: Vector2, normal: Vector2, seed: int, lines: Array, places: Array, lamps: Array) -> Vector2:
	for k in OFFSET.size() * 2:
		var side := 1.0 if (k + seed) % 2 == 0 else -1.0
		var p: Vector2 = (at + normal * side * OFFSET[k / 2]).round()
		var h := _height(p)
		if h != NONE and _fits(id, p, h, 0, lines, places, lamps):
			return p
	return Vector2.INF

func _group(id: String, middle: Vector2, kinds: Array, seed: int, lines: Array, places: Array, lamps: Array) -> Array:
	var height := _height(middle)
	# One or two big pieces, one middle piece, then small ones: 3 to 5 in all.
	var wanted: Array = []
	var big: Array = kinds[0] if not kinds[0].is_empty() else kinds[1]
	wanted.append(big[seed * 7 % big.size()])
	if seed % 2 == 0:
		wanted.append(big[(seed * 13 + 3) % big.size()])
	if not kinds[1].is_empty():
		wanted.append(kinds[1][(seed * 5 + 1) % kinds[1].size()])
	if not kinds[2].is_empty():
		wanted.append(kinds[2][(seed * 3 + 2) % kinds[2].size()])
		if seed % 3 != 0:
			wanted.append(kinds[2][(seed * 11 + 5) % kinds[2].size()])
	var made: Array = []
	var slots: Array = SLOTS.duplicate()
	var turn := seed % 4
	for source: Node2D in wanted:
		var spot := Vector2.INF
		for s in slots.size():
			var o: Vector2 = slots[s]
			if turn % 2 == 1:
				o.x = -o.x
			var p: Vector2 = (middle + o).round()
			if _fits(id, p, height, rank(source), lines, places, lamps):
				spot = p
				slots.remove_at(s)
				break
		if spot.is_finite():
			made.append(_copy(source, spot, height))
	return made

func _copy(source: Node2D, at: Vector2, height: int) -> Node2D:
	var old: Sprite2D = source.get_node("Visuals/Artwork")
	var piece: Node2D = PIECE.new()
	piece.name = "Trail_" + str(source.name)
	var visuals := Node2D.new()
	visuals.name = "Visuals"
	piece.add_child(visuals)
	var art := Sprite2D.new()
	art.name = "Artwork"
	art.texture = old.texture
	art.region_enabled = old.region_enabled
	art.region_rect = old.region_rect
	art.position = old.position
	art.scale = old.scale
	art.centered = old.centered
	art.offset = old.offset
	art.texture_filter = old.texture_filter
	visuals.add_child(art)
	piece.set_meta("asset_id", source.get_meta("asset_id", ""))
	piece.set_meta("trail_dressing", true)
	piece.elevation = float(height)
	var parent: Node2D = source.get_parent()
	piece.position = parent.to_local(at)
	parent.add_child(piece)
	if world.get("prop_art") != null:
		world.prop_art.attach_known(art)
	return piece

func _height(at: Vector2) -> int:
	return surface.height_at(floori(at.x), floori(at.y))

## Whole ground of the group's height in the level, out of every lane, clear of the player's goals, lamps, rooms and
## the landmark.
func _fits(id: String, at: Vector2, height: int, size: int, lines: Array, places: Array, lamps: Array) -> bool:
	if world.access.region_at(at) != id or _height(at) != height:
		return false
	for o in [
		Vector2(-6, 0), Vector2(6, 0), Vector2(0, -3), Vector2(0, 3), Vector2(-4, -2), Vector2(4, -2),
		Vector2(-4, 2), Vector2(4, 2)
	]:
		if surface.height_at(floori(at.x + o.x), floori(at.y + o.y)) != height:
			return false
	if not world.geometry.standable(at, false, false, false):
		return false
	# Nothing grows or stands on the planks of a bridge.
	if world.geometry.height_record(at).get("kind", "") == "bridge":
		return false
	var lane := TREE_LANE if size == 0 else LOW_LANE
	for line: Dictionary in lines:
		if _distance_to_line(at, line.points) < lane:
			return false
	for p: Vector2 in places:
		if at.distance_to(p) < SPOT_CLEAR:
			return false
	for p: Vector2 in lamps:
		if at.distance_to(p) < LAMP_CLEAR:
			return false
	var site: Dictionary = world.landmarks.sites.get(id, {}) if world.get("landmarks") != null else {}
	if not site.is_empty() and absf(at.x - site.ground.x) < 80 and at.y > site.ground.y - 150 \
			and at.y < site.ground.y + 90:
		return false
	return true

## Stations, exploration stops, checkpoints, the beacon and exit ends.
func _places(id: String) -> Array:
	var found: Array = []
	var model: RefCounted = world.geometry.region_models[id]
	var polygon: PackedVector2Array = world.access.polygons[id]
	for station: Dictionary in model.data.stations:
		if station.get("subregion", "") == id:
			found.append(Vector2(station.ground_xy[0], station.ground_xy[1]))
	for stop: Dictionary in model.data.exploration_stops:
		var at := Vector2(stop.ground_xy[0], stop.ground_xy[1])
		if Geometry2D.is_point_in_polygon(at, polygon):
			found.append(at)
	var district: Node = world.chunks.get(id + ".shell")
	if district != null and district.has_node("Layout/Checkpoints"):
		for marker: Node2D in district.get_node("Layout/Checkpoints").get_children():
			found.append(marker.global_position)
	if world.get("waypoints") != null and world.waypoints.sites.has(id):
		found.append(world.waypoints.sites[id].ground)
	for c: Dictionary in world.connections:
		if c.source == id:
			found.append(Vector2(c.source_anchor[0], c.source_anchor[1]))
		if c.destination == id:
			found.append(Vector2(c.destination_anchor[0], c.destination_anchor[1]))
	# A hidden reservation of an old layout can stand in the water now; only places on ground count.
	return found.filter(func(p: Vector2) -> bool: return not world.geometry.height_record(p).is_empty())

func _trails(id: String) -> Array:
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

func _distance_to_line(at: Vector2, points: PackedVector2Array) -> float:
	var best := INF
	for i in range(1, points.size()):
		best = minf(best, at.distance_to(Geometry2D.get_closest_point_to_segment(at, points[i - 1], points[i])))
	return best
