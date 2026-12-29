class_name TerrainSupportProfiles
extends RefCounted
## Shapes of terrain pieces: where one can stand, what blocks, and where a carried thing fits. Pure data and sums; it
## loads nothing.

const VERSION := 1
const GRID := Vector2(80, 40)
const STEP := 20.0
const PLAYER_FOOT := Vector2(20, 22)
const LAYER_SOLID := 1
const LAYER_LOW := 2
const LAYER_PLAYER := 4
const LAYER_GATE := 8
const EPSILON := 0.0001
const BOUNDS_MARGIN := 0.01 # Slack on segment bounds before the pairwise crossing test
const DIAMOND := [[0, -20], [40, 0], [0, 20], [-40, 0]]
const BRIDGE_NE := [[-140, 30], [-60, 70], [140, -30], [60, -70]]
const BRIDGE_SE := [[-60, -70], [-140, -30], [60, 70], [140, 30]]
const CAVE := [[-32, -32], [32, -32], [32, 32], [-32, 32]]
const NONE := []
const DEFINITIONS := {
	"flat80x40": {"support": DIAMOND, "collider": "none", "height": "flat", "stable_while_occupied": true},
	"joined_ground80x40": {"support": DIAMOND, "collider": "none", "height": "flat", "stable_while_occupied": true},
	"edge80x40": {
		"support": DIAMOND,
		"collider": "exposed_edges",
		"layer": LAYER_SOLID,
		"height": "flat",
		"stable_while_occupied": true
	},
	"cliff80x40": {
		"support": DIAMOND,
		"collider": "exposed_edges",
		"layer": LAYER_SOLID,
		"height": "flat",
		"stable_while_occupied": true
	},
	"side_only": {"support": NONE, "collider": "none", "height": "none", "stable_while_occupied": false},
	"corner_overlay": {"support": NONE, "collider": "none", "height": "none", "stable_while_occupied": false},
	"water80x40": {"support": NONE, "collider": "none", "height": "none", "stable_while_occupied": false},
	"shore_water": {"support": NONE, "collider": "none", "height": "none", "stable_while_occupied": false},
	"shore80x40": {
		"support": DIAMOND,
		"collider": "exposed_edges",
		"layer": LAYER_SOLID,
		"height": "flat",
		"stable_while_occupied": true
	},
	"ramp_NE20": {
		"support": DIAMOND,
		"collider": "none",
		"height": "ramp",
		"direction": "NE",
		"rise": 20.0,
		"stable_while_occupied": true
	},
	"ramp_SE20": {
		"support": DIAMOND,
		"collider": "none",
		"height": "ramp",
		"direction": "SE",
		"rise": 20.0,
		"stable_while_occupied": true
	},
	"ramp_SW20": {
		"support": DIAMOND,
		"collider": "none",
		"height": "ramp",
		"direction": "SW",
		"rise": 20.0,
		"stable_while_occupied": true
	},
	"ramp_NW20": {
		"support": DIAMOND,
		"collider": "none",
		"height": "ramp",
		"direction": "NW",
		"rise": 20.0,
		"stable_while_occupied": true
	},
	"stairs_NE20": {
		"support": DIAMOND,
		"collider": "none",
		"height": "stairs",
		"direction": "NE",
		"rise": 20.0,
		"treads": 4,
		"stable_while_occupied": true
	},
	"stairs_SE20": {
		"support": DIAMOND,
		"collider": "none",
		"height": "stairs",
		"direction": "SE",
		"rise": 20.0,
		"treads": 4,
		"stable_while_occupied": true
	},
	"stairs_SW20": {
		"support": DIAMOND,
		"collider": "none",
		"height": "stairs",
		"direction": "SW",
		"rise": 20.0,
		"treads": 4,
		"stable_while_occupied": true
	},
	"stairs_NW20": {
		"support": DIAMOND,
		"collider": "none",
		"height": "stairs",
		"direction": "NW",
		"rise": 20.0,
		"treads": 4,
		"stable_while_occupied": true
	},
	"bridge_NE": {"support": BRIDGE_NE, "collider": "none", "height": "flat", "stable_while_occupied": true},
	"bridge_SE": {"support": BRIDGE_SE, "collider": "none", "height": "flat", "stable_while_occupied": true},
	"cave_threshold": {
		"support": CAVE,
		"collider": "portal_sides",
		"layer": LAYER_SOLID,
		"height": "flat",
		"stable_while_occupied": true
	},
	"fog_edge": {"support": NONE, "collider": "none", "height": "none", "stable_while_occupied": false},
	"access_barrier": {
		"support": NONE,
		"collider": "gate",
		"layer": LAYER_GATE,
		"height": "none",
		"stable_while_occupied": false,
		"defer_activation_while_occupied": true
	}
}

## The last few answers. The answer depends only on the rectangle and the polygons, so an equal rectangle with equal
## polygons (compared by value, in the same order) gets the same answer. The explorer standing still on a seam between
## floors asks the same question every physics tick, and the exact pass below is costly on a phone.
const _COVERED_KEEP := 4
static var _covered_memo: Array = [] # [rect, input copy, answer], newest last

static func ids() -> Array:
	return DEFINITIONS.keys()

## The entry with this id, or {} when there is none.
static func definition(id: String) -> Dictionary:
	var result: Dictionary = DEFINITIONS.get(id, {}).duplicate(true)
	if not result.is_empty():
		result.id = id
	return result

static func points(value: Array, origin := Vector2.ZERO) -> PackedVector2Array:
	var result := PackedVector2Array()
	for point in value:
		result.append(origin + Vector2(float(point[0]), float(point[1])))
	return result

static func polygon_for(id: String, origin := Vector2.ZERO) -> PackedVector2Array:
	return points(DEFINITIONS.get(id, {}).get("support", []), origin)

static func support_record(id: String, origin := Vector2.ZERO, elevation := 0.0, enabled := true) -> Dictionary:
	var spec := definition(id)
	return {
		"profile_id": id,
		"origin": origin,
		"polygon": polygon_for(id, origin),
		"elevation": elevation,
		"minimum_height": elevation,
		"maximum_height": elevation + float(spec.get("rise", 0.0)),
		"enabled": enabled,
		"support_active": not spec.get("support", []).is_empty(),
		"stable_while_occupied": spec.get("stable_while_occupied", false)
	}

static func height_at(id: String, at: Vector2, origin := Vector2.ZERO, base := 0.0) -> float:
	var spec := definition(id)
	if spec.is_empty() or spec.get("height") == "none":
		return NAN
	var rule: String = spec.get("height", "flat")
	if rule == "flat":
		return base
	var p := at - origin
	var factor := 0.0
	match spec.get("direction", ""):
		"NE":
			factor = p.x / 80.0 - p.y / 40.0 + 0.5
		"SE":
			factor = p.x / 80.0 + p.y / 40.0 + 0.5
		"SW":
			factor = -p.x / 80.0 + p.y / 40.0 + 0.5
		"NW":
			factor = -p.x / 80.0 - p.y / 40.0 + 0.5
	factor = clampf(factor, 0, 1)
	if rule == "stairs":
		factor = 0.0 if factor <= EPSILON else ceilf(
			factor * float(spec.get("treads", 4)) - EPSILON
		) / float(spec.get("treads", 4))
	return base + factor * float(spec.get("rise", 0))

static func surface_change_allowed(id: String, occupied: bool, requested_active: bool, current_active := true) -> bool:
	var spec := definition(id)
	if spec.is_empty():
		return false
	if occupied and current_active and not requested_active and spec.get("stable_while_occupied", false):
		return false
	if occupied and not current_active and requested_active and spec.get("defer_activation_while_occupied", false):
		return false
	return true

static func collision_polygons(id: String, edge_mask := 0, origin := Vector2.ZERO) -> Array[PackedVector2Array]:
	var result: Array[PackedVector2Array] = []
	var spec := definition(id)
	match spec.get("collider", ""):
		"exposed_edges":
			var top := points(DIAMOND, origin)
			for index in 4:
				if edge_mask & (1 << index) == 0:
					continue
				var start := top[index]
				var end := top[(index + 1) % 4]
				var normal := (end - start).orthogonal().normalized() * 1.0
				result.append(PackedVector2Array([start + normal, end + normal, end - normal, start - normal]))
		"portal_sides":
			result.append(points([[-96, -32], [-32, -32], [-32, 32], [-96, 32]], origin))
			result.append(points([[32, -32], [96, -32], [96, 32], [32, 32]], origin))
		"gate":
			result.append(points([[-48, -3], [48, -3], [48, 3], [-48, 3]], origin))
	return result

static func foot_rect(at: Vector2, size := PLAYER_FOOT, margin := 0.0) -> Rect2:
	return Rect2(at - size * 0.5, size).grow(maxf(0, margin))

static func cargo_clearance_rect(at: Vector2, cargo := "workshop_parts", margin := 0.0) -> Rect2:
	# Conservative projected body+held envelope, not a replacement physics collider. 96 carry frame metadata hand
	# anchors x77..114/y108..117 at.2923077, actor home(1,-14), held sprite fitted <=15x14wu above bottom-center grip.
	var bounds := Rect2(-13, -25, 27, 36) if cargo == "workshop_parts" else Rect2(-10, -11, 20, 22)
	return Rect2(at + bounds.position, bounds.size).grow(maxf(0, margin))

static func full_foot_supported(
	at: Vector2,
	surfaces: Array,
	size := PLAYER_FOOT,
	required_height := 0.0,
	margin := 0.0
) -> bool:
	return rectangle_supported(foot_rect(at, size, margin), surfaces, required_height)

static func rectangle_supported(rect: Rect2, surfaces: Array, required_height := 0.0) -> bool:
	if rect.size.x <= 0 or rect.size.y <= 0:
		return false
	var polygons: Array[PackedVector2Array] = []
	for surface in surfaces:
		if surface is PackedVector2Array:
			if surface.size() >= 3:
				polygons.append(surface)
		elif surface is Dictionary:
			if not surface.get("enabled", true) or not surface.get("support_active", true):
				continue
			if required_height < float(surface.get("minimum_height", surface.get("elevation", 0))) - EPSILON \
					or required_height > float(surface.get("maximum_height", surface.get("elevation", 0))) + EPSILON:
				continue
			var polygon: PackedVector2Array = surface.get("polygon", PackedVector2Array())
			if polygon.size() >= 3:
				polygons.append(polygon)
	return _rectangle_covered(rect, polygons)

static func clearance_is_open(at: Vector2, blocker_polygons: Array, cargo := "workshop_parts", margin := 0.0) -> bool:
	var rect := cargo_clearance_rect(at, cargo, margin)
	var box := PackedVector2Array(
		[rect.position, Vector2(rect.end.x, rect.position.y), rect.end, Vector2(rect.position.x, rect.end.y)]
	)
	for blocker in blocker_polygons:
		var polygon: PackedVector2Array = blocker
		if polygon.size() >= 3 and not Geometry2D.intersect_polygons(box, polygon).is_empty():
			return false
	return true

static func _inside_or_edge(point: Vector2, polygon: PackedVector2Array) -> bool:
	if Geometry2D.is_point_in_polygon(point, polygon):
		return true
	for index in polygon.size():
		if point.distance_to(
			Geometry2D.get_closest_point_to_segment(point, polygon[index], polygon[(index + 1) % polygon.size()])
		) <= EPSILON:
			return true
	return false

static func _convex(polygon: PackedVector2Array) -> bool:
	# Up to four corners only: a five-point star turns the same way at every corner but is not convex.
	if polygon.size() > 4:
		return false
	var sign := 0.0
	for index in polygon.size():
		var a := polygon[index]
		var b := polygon[(index + 1) % polygon.size()]
		var c := polygon[(index + 2) % polygon.size()]
		var turn := (b - a).cross(c - b)
		if absf(turn) <= EPSILON:
			continue
		if sign == 0.0:
			sign = signf(turn)
		elif signf(turn) != sign:
			return false
	return true

static func _rectangle_covered(rect: Rect2, input: Array[PackedVector2Array]) -> bool:
	if input.is_empty():
		return false
	for entry: Array in _covered_memo:
		if entry[0] == rect and entry[1] == input:
			return entry[2]
	var answer := _rectangle_covered_now(rect, input)
	_covered_memo.append([rect, input.duplicate(), answer])
	if _covered_memo.size() > _COVERED_KEEP:
		_covered_memo.pop_front()
	return answer

## One floor of any shape holds the whole rectangle: what it shares with the rectangle is the rectangle. The answer
## is the one the exact pass below gives, sooner: the plank decks (Scripts/World/Terrain/deck_shape.gd) have many corners.
static func _holds_all(rect: Rect2, corners: Array, polygon: PackedVector2Array) -> bool:
	var shared := 0.0
	for piece in Geometry2D.intersect_polygons(PackedVector2Array(corners), polygon):
		var sum := 0.0
		for i in piece.size():
			sum += (piece[i] - rect.position).cross(piece[(i + 1) % piece.size()] - rect.position)
		if Geometry2D.is_polygon_clockwise(piece):
			return false
		shared += absf(sum * .5)
	return shared > rect.get_area() - .001

static func _rectangle_covered_now(rect: Rect2, input: Array[PackedVector2Array]) -> bool:
	var corners := [rect.position, Vector2(rect.end.x, rect.position.y), rect.end, Vector2(rect.position.x, rect.end.y)]
	# A convex polygon that holds all four corners holds the whole rectangle. Cube floors are convex tiles, so this
	# answers almost every foot check without the exact pass below. Repeated identical polygons (stacked floors) are
	# dropped before that pass; they do not change the union.
	var polygons: Array[PackedVector2Array] = []
	var seen: Dictionary = {}
	for polygon in input:
		if seen.has(polygon):
			continue
		seen[polygon] = true
		polygons.append(polygon)
		var inside := true
		for corner: Vector2 in corners:
			if not Geometry2D.is_point_in_polygon(corner, polygon):
				inside = false
				break
		if inside and (_convex(polygon) or _holds_all(rect, corners, polygon)):
			return true
	for corner: Vector2 in corners:
		var covered := false
		# The native inside test on every polygon first; the edge-distance loop only when no polygon holds it.
		for polygon in polygons:
			if Geometry2D.is_point_in_polygon(corner, polygon):
				covered = true
				break
		if not covered:
			for polygon in polygons:
				if _inside_or_edge(corner, polygon):
					covered = true
					break
		if not covered:
			return false
	# Exact planar subdivision: vertical-slice ordering changes at vertices, polygon-edge intersections and where an
	# edge crosses rectangle top/bottom. Every open slab therefore has the same coverage topology; a midpoint slice
	# detects even an interior seam/hole that center/corners alone would miss. Leaving out edges that miss the
	# rectangle was tried and is not used: on seams where floors overlap by less than EPSILON it moves the slices and
	# changed 8 answers in 40,272 (tools/perf01/check_support.gd).
	var xs: Array[float] = [rect.position.x, rect.end.x]
	var segments: Array[PackedVector2Array] = []
	var owners: PackedInt32Array = []
	for p in polygons.size():
		var polygon := polygons[p]
		for index in polygon.size():
			var a := polygon[index]
			var b := polygon[(index + 1) % polygon.size()]
			segments.append(PackedVector2Array([a, b]))
			owners.append(p)
			if a.x > rect.position.x and a.x < rect.end.x:
				xs.append(a.x)
			if not is_equal_approx(a.y, b.y):
				for y in [rect.position.y, rect.end.y]:
					var factor: float = (y - a.y) / (b.y - a.y)
					if factor > 0 and factor < 1:
						var x: float = lerpf(a.x, b.x, factor)
						if x > rect.position.x and x < rect.end.x:
							xs.append(x)
	# Only a crossing inside the rectangle's x range adds an x, and it lies on both segments. So each segment is cut to
	# that x range, and a pair is tested only when both cut pieces exist and their bounds overlap. This saves long
	# parallel floor strips from being tested against every other strip. BOUNDS_MARGIN keeps rounding at a shared end
	# from dropping a crossing.
	var near: Array[PackedVector2Array] = []
	var bounds: Array[Rect2] = []
	var reach: PackedVector2Array = [] # each polygon's lowest and highest y within the rectangle's x range
	reach.resize(polygons.size())
	reach.fill(Vector2(INF, -INF))
	for s in segments.size():
		var segment := segments[s]
		var a := segment[0]
		var b := segment[1]
		var low := maxf(rect.position.x, minf(a.x, b.x))
		var high := minf(rect.end.x, maxf(a.x, b.x))
		if low > high + BOUNDS_MARGIN:
			continue
		var box: Rect2
		if absf(b.x - a.x) <= BOUNDS_MARGIN:
			box = Rect2(minf(a.x, b.x), minf(a.y, b.y), absf(b.x - a.x), absf(b.y - a.y))
		else:
			var y_low := lerpf(a.y, b.y, (low - a.x) / (b.x - a.x))
			var y_high := lerpf(a.y, b.y, (high - a.x) / (b.x - a.x))
			box = Rect2(low, minf(y_low, y_high), maxf(high - low, 0.0), absf(y_high - y_low))
		near.append(segment)
		bounds.append(box.grow(BOUNDS_MARGIN))
		var p := owners[s]
		reach[p] = Vector2(minf(reach[p].x, box.position.y), maxf(reach[p].y, box.end.y))
	for i in near.size():
		for j in range(i + 1, near.size()):
			if not bounds[i].intersects(bounds[j], true):
				continue
			var intersection: Variant = Geometry2D.segment_intersects_segment(
				near[i][0],
				near[i][1],
				near[j][0],
				near[j][1]
			)
			if intersection is Vector2 and intersection.x > rect.position.x and intersection.x < rect.end.x:
				xs.append(intersection.x)
	xs.sort()
	# The slices only need polygons that reach the rectangle's band within its x range. An interval wholly above the
	# band is always skipped by _slice_covered and one wholly below it is only met once the answer is already false, so
	# polygons whose part in the x range lies wholly above or below change no slice. A polygon adds crossings to a
	# slice only where its x range holds the slice (min <= x < max).
	var relevant: Array[PackedVector2Array] = []
	var spans: PackedVector2Array = []
	for p in polygons.size():
		if reach[p].x > rect.end.y + EPSILON + BOUNDS_MARGIN or reach[p].y < rect.position.y - EPSILON - BOUNDS_MARGIN:
			continue
		var polygon := polygons[p]
		var span := Vector2(INF, -INF)
		for point in polygon:
			span = Vector2(minf(span.x, point.x), maxf(span.y, point.x))
		relevant.append(polygon)
		spans.append(span)
	for index in range(xs.size() - 1):
		if xs[index + 1] - xs[index] <= EPSILON:
			continue
		if not _slice_covered((xs[index + 1] + xs[index]) * 0.5, rect, relevant, spans):
			return false
	return true

static func _slice_covered(
	x: float,
	rect: Rect2,
	polygons: Array[PackedVector2Array],
	spans: PackedVector2Array
) -> bool:
	var intervals: Array[Vector2] = []
	for p in polygons.size():
		if x < spans[p].x or x >= spans[p].y:
			continue
		var polygon := polygons[p]
		var ys: Array[float] = []
		for index in polygon.size():
			var a := polygon[index]
			var b := polygon[(index + 1) % polygon.size()]
			if (a.x <= x and x < b.x) or (b.x <= x and x < a.x):
				ys.append(lerpf(a.y, b.y, (x - a.x) / (b.x - a.x)))
		ys.sort()
		for index in range(0, ys.size() - 1, 2):
			intervals.append(Vector2(ys[index], ys[index + 1]))
	intervals.sort_custom(func(a: Vector2, b: Vector2): return a.x < b.x)
	var covered_to := rect.position.y
	for interval in intervals:
		if interval.y < covered_to - EPSILON:
			continue
		if interval.x > covered_to + EPSILON:
			return false
		covered_to = maxf(covered_to, interval.y)
		if covered_to >= rect.end.y - EPSILON:
			return true
	return false
