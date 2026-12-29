class_name RiverCourse
extends RefCounted
## Gives the rivers their natural course. The recorded map has straight channels with slanted decks; here the old
## channels become land, the new water is cut out of the land, bridges of the land itself cross it, and thin walls line
## the new banks and the open edges of the bridges. Runs once per zone, after the hills are built, so no hill changes.
## The course is drawn in tools/world/rivers/course.json. Water that a level makes itself (the pool of Z1L3, the canal
## of Z1L4) is still land here: the level cuts it.

const DECK := preload("res://Scripts/World/Terrain/deck_shape.gd")

const DATA := "res://World/Data/rivers.json"

## A bridge is measured in steps along the walk (u) and across it toward the viewer (w), each (2, 1) units of the world, so
## one tile is ten steps. HALF: half the width at the middle. SIDE: how far the shores are known to each side.
const HALF := 21.0
const SIDE := 44

## Half the width of the trail on a bridge: three rows of tiles.
const WAY := 15.0
const WALL := 4.0

## A dropped deck that reached at least this much open sea was a jetty: no land takes its place.
const JETTY := 3000.0

## Filled land smaller than this (square units) that touches no other ground is a scrap in the river, and is left out.
## A jump could land on it, although nothing leads there.
const SCRAP := 2000.0

static var _course: Dictionary = {}

## The course as polygons, all with the same winding. Read once.
static func course() -> Dictionary:
	if not _course.is_empty():
		return _course
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(DATA))
	for key in ["water", "before", "cuts", "open"]:
		var parts: Array = []
		for values in data[key]:
			parts.append(outline(values))
		_course[key] = parts
	# A river that runs into another is one water with it.
	_course.water = DECK.join_all(_course.water)
	_course.sea = data.sea.map(
		func(b: Array) -> PackedVector2Array: return outline(
			[[b[0], b[1]], [b[0] + b[2], b[1]], [b[0] + b[2], b[1] + b[3]], [b[0], b[1] + b[3]]]
		)
	)
	_course.bridges = data.bridges.map(func(p: Array) -> Vector2: return Vector2(p[0], p[1]))
	_course.village = outline(data.canal.village)
	_course.island = outline(data.canal.island)
	_course.trails = data.get("trails", [])
	return _course

static func outline(values: Array) -> PackedVector2Array:
	var result := PackedVector2Array()
	for p in values:
		result.append(Vector2(p[0], p[1]))
	if Geometry2D.is_polygon_clockwise(result):
		result.reverse()
	return result

static func within(at: Vector2, parts: Array) -> bool:
	return parts.any(func(part: PackedVector2Array) -> bool: return Geometry2D.is_point_in_polygon(at, part))

## Whether a recorded tree or rock would now stand in a river.
static func drowned(at: Vector2) -> bool:
	return within(at, course().water + course().cuts)

## A trail that the river cuts, led over the nearest bridge (tools/world/rivers/reroute_trails.gd). Any other stays.
static func trail(id: String, points: Array) -> Array:
	if points.size() < 2:
		return points
	for line: Dictionary in course().trails:
		if line.id == id and _near(line.from, points[0]) and _near(line.to, points[-1]):
			return line.points
	return points

static func _near(a: Array, b: Array) -> bool:
	return Vector2(a[0], a[1]).distance_to(Vector2(b[0], b[1])) < 1.0

static func finish(model: RefCounted) -> void:
	var c := course()
	for line: Dictionary in model.data.local_branches + model.data.review_routes:
		line.points = trail(str(line.get("id", "")), line.points)
	var floors: Array = model.floors
	model.floors = []
	model.floor_bins = {}
	model.bridges = []
	model.arches = []
	model.flats = {}
	var decks: Array = []
	for record in floors:
		if record.kind == "bridge" and not record.get("unpainted", false):
			decks.append(record)
			continue
		if record.kind != "mainland" or c.water.all(
			func(r: PackedVector2Array) -> bool: return not model.box_of(r).intersects(record.bounds)
		):
			model.index_record(record, model.floors, model.floor_bins)
			continue
		for piece in without([record.polygon], c.water):
			if DECK.area(piece) < 1.0:
				continue
			var copy: Dictionary = record.duplicate()
			copy.polygon = piece
			model.index_record(copy, model.floors, model.floor_bins)
	var gone: Array = c.water + c.sea
	var fills: Array = []
	# The old channel is land wherever the new river does not run.
	for index in model.region_polygons.size():
		for water in c.before:
			for part in Geometry2D.intersect_polygons(water, model.region_polygons[index]):
				_fill(fills, without([part], gone), model.data.regions[index].id)
	# So are the slivers beside it that only the old deck covered.
	for record in decks:
		var beside: Array = floors.filter(
			func(f): return f.kind != "bridge" and f.bounds.intersects(record.bounds)
		).map(func(f): return f.polygon)
		var open: Array = without([record.polygon], beside + c.before)
		if open.reduce(func(sum: float, p: PackedVector2Array) -> float: return sum + DECK.area(p), 0.0) < JETTY:
			_fill(fills, without(open, gone), record.region)
	var land: Array = model.floors + fills
	for piece: Dictionary in fills:
		if not _is_scrap(piece, land):
			model.add_floor(piece.polygon, piece.region, "mainland")
	for at: Vector2 in c.bridges:
		if model.region_at(at) == "":
			continue
		var arch := arch_at(at, model.region_at(at).begins_with("Z3"))
		if arch.is_empty():
			push_warning("No river under the bridge at %s" % at)
			continue
		_add(model, arch)
		_level(model, arch)
	_banks(model)

static func without(parts: Array, cuts: Array) -> Array:
	for cut: PackedVector2Array in cuts:
		var next: Array = []
		for part in parts:
			var pieces: Array = Geometry2D.clip_polygons(part, cut)
			# A cut that lies wholly inside a floor would leave a hole contour: split the floor through the cut first.
			if pieces.any(func(p): return Geometry2D.is_polygon_clockwise(p)):
				var box := _box(part).grow(4)
				var middle := _box(cut).get_center().x
				for half: Rect2 in [
					Rect2(box.position, Vector2(middle - box.position.x, box.size.y)),
					Rect2(Vector2(middle, box.position.y), Vector2(box.end.x - middle, box.size.y))
				]:
					for side in Geometry2D.intersect_polygons(
						part,
						outline(
							[
								[half.position.x, half.position.y],
								[half.end.x, half.position.y],
								[half.end.x, half.end.y],
								[half.position.x, half.end.y]
							]
						)
					):
						next.append_array(without([side], [cut]))
			else:
				next.append_array(pieces)
		parts = next
	return parts

static func _box(points: PackedVector2Array) -> Rect2:
	var box := Rect2(points[0], Vector2.ZERO)
	for p in points:
		box = box.expand(p)
	return box

## Collects land for the old channel, each piece a little wider so that it meets its neighbours.
static func _fill(fills: Array, pieces: Array, region: String) -> void:
	for piece in pieces:
		if DECK.area(piece) < 2.0:
			continue
		for wide in Geometry2D.offset_polygon(piece, 1.0):
			fills.append({"polygon": wide, "region": region, "bounds": _box(wide)})

## Whether a filled piece is small and touches none of the other ground.
static func _is_scrap(piece: Dictionary, land: Array) -> bool:
	if DECK.area(piece.polygon) >= SCRAP:
		return false
	var near: Rect2 = piece.bounds.grow(1.0)
	for grown in Geometry2D.offset_polygon(piece.polygon, 0.5):
		for other: Dictionary in land:
			if is_same(other, piece) or not near.intersects(other.bounds):
				continue
			if not Geometry2D.intersect_polygons(grown, other.polygon).is_empty():
				return false
	return true

## The rivers at a bridge. Zone 3 keeps its recorded channel, which the sea boxes hold open.
static func _waters(at: Vector2) -> Array:
	var c := course()
	return c.water if within(at, c.water) else c.before.filter(
		func(r: PackedVector2Array) -> bool: return Geometry2D.is_point_in_polygon(at, r)
	)

## A place as steps along and across a bridge, and back.
static func axes(arch: Dictionary, point: Vector2) -> Vector2:
	var p: Vector2 = point - arch.at
	return Vector2((p.x + 2.0 * arch.dir * p.y) * .25, (2.0 * p.y - arch.dir * p.x) * .25)

static func place(arch: Dictionary, u: float, w: float) -> Vector2:
	return arch.at + Vector2(2.0 * u - 2.0 * arch.dir * w, arch.dir * u + w)

## The two shores on the line across at w.
static func shores(arch: Dictionary, w: float) -> Vector2:
	var k := clampf(w + SIDE, 0.0, SIDE * 2.0 - .001)
	var i := int(k)
	return Vector2(lerpf(arch.starts[i], arch.starts[i + 1], k - i), lerpf(arch.ends[i], arch.ends[i + 1], k - i))

## How far along a bridge a place is: 0 at one shore, 1 at the other.
static func along(arch: Dictionary, point: Vector2) -> float:
	var on := axes(arch, point)
	var ends := shores(arch, on.y)
	return (on.x - ends.x) / maxf(1.0, ends.y - ends.x)

static func _hash(a: int, b: int) -> float:
	var n := (a * 374761393 + b * 668265263) & 0x7fffffff
	n = ((n ^ (n >> 13)) * 1274126177) & 0x7fffffff
	return ((n ^ (n >> 16)) & 0xffff) / 65536.0

## Smooth noise along a line, 0 to 1.
static func wave(x: float, salt: int) -> float:
	var i := floori(x)
	return lerpf(_hash(i, salt), _hash(i + 1, salt), smoothstep(0.0, 1.0, x - i))

## A bridge of the land itself, over the river in the shorter way. It widens into both banks, so it has no hard end.
static func arch_at(at: Vector2, built: bool) -> Dictionary:
	var best := {}
	var least := INF
	var waters := _waters(at)
	for dir: int in [1, -1]:
		# The trail lies on whole tiles: the middle of the bridge is the middle of a row of them.
		var row := (2.0 * at.y - dir * at.x) * .25
		var off := roundf(row / 10.0) * 10.0 - row
		var arch := {
			"at": at + Vector2(-2.0 * dir * off, off),
			"dir": dir,
			"built": built,
			"starts": PackedFloat32Array(),
			"ends": PackedFloat32Array()
		}
		var known := {}
		for way: int in [1, -1]:
			var last := Vector2.INF
			for k in SIDE + 1:
				var w := k * way
				var line := PackedVector2Array([place(arch, -250.0, w), place(arch, 250.0, w)])
				var here := Vector2.INF
				var most := 0.0
				for water in waters:
					for part in Geometry2D.intersect_polyline_with_polygon(line, water):
						var a := axes(arch, part[0]).x
						var b := axes(arch, part[-1]).x
						if a > b:
							var c := a
							a = b
							b = c
						if last == Vector2.INF:
							if a <= 0.0 and b >= 0.0:
								here = Vector2(a, b)
							continue
						var shared := minf(b, last.y) - maxf(a, last.x)
						if shared > most:
							most = shared
							here = Vector2(a, b)
				if last == Vector2.INF:
					if here == Vector2.INF:
						break
				elif here == Vector2.INF:
					here = last
				# Where the river bends or forks beside the bridge, the bank is followed only so far.
				else:
					here = Vector2(
						clampf(here.x, last.x - 2.0, last.x + 2.0),
						clampf(here.y, last.y - 2.0, last.y + 2.0)
					)
				known[w] = here
				last = here
		if known.size() != SIDE * 2 + 1 or known[0].y - known[0].x >= least:
			continue
		least = known[0].y - known[0].x
		for w in range(-SIDE, SIDE + 1):
			arch.starts.append(known[w].x)
			arch.ends.append(known[w].y)
		best = arch
	if best.is_empty():
		return best
	# The outline, a little past both shores; then only what lies over the water.
	var line := PackedVector2Array()
	for side: int in [-1, 1]:
		var edge := PackedVector2Array()
		for k in 33:
			var t := k / 32.0
			var w: float = side * _half(best, t, side)
			var ends := shores(best, w)
			if k == 0:
				edge.append(place(best, ends.x - 30.0, w))
			edge.append(place(best, lerpf(ends.x, ends.y, t), w))
			if k == 32:
				edge.append(place(best, ends.y + 30.0, w))
		if side == 1:
			edge.reverse()
		line.append_array(edge)
	var most := 0.0
	for water in waters:
		for part in Geometry2D.intersect_polygons(line, water):
			if DECK.area(part) > most and not Geometry2D.is_polygon_clockwise(part):
				most = DECK.area(part)
				best.outline = part
	best.waters = waters
	# Where the bridge meets each bank, in one line from edge to edge.
	best.shores = []
	for end in 2:
		var points := PackedVector2Array()
		var low: float = -_half(best, float(end), -1)
		var high: float = _half(best, float(end), 1)
		for k in 13:
			var w := lerpf(low, high, k / 12.0)
			points.append(place(best, shores(best, w)[end], w))
		best.shores.append(points)
	return best

static func _half(arch: Dictionary, t: float, side: int) -> float:
	var far := absf(2.0 * t - 1.0)
	if arch.built:
		return HALF + 5.0 * smoothstep(.72, .88, far)
	return HALF + 15.0 * pow(far, 4.0) + 3.5 * (wave(t * 7.0 + arch.at.x, 5 if side > 0 else 9) - .5)

## A step of the hills never crosses a bridge: the bridge and the land at its ends lie at the height most of the bridge
## has, in whole blocks of the hills, so the step stands back on the land.
static func _level(model: RefCounted, arch: Dictionary) -> void:
	var grid = preload("res://Scripts/World/Terrain/terrain_relief.gd")
	var counts := {}
	var low := Vector2i(1 << 20, 1 << 20)
	var high := -low
	var box := _box(arch.outline)
	for y in range(floori(box.position.y / 10.0), ceili(box.end.y / 10.0) + 1):
		for x in range(floori(box.position.x / 20.0), ceili(box.end.x / 20.0) + 1):
			var at := Vector2(x * 20, y * 10)
			if posmod(x + y, 2) != 0 or not Geometry2D.is_point_in_polygon(at, arch.outline):
				continue
			var cell: Vector2i = grid.cell_at(at)
			low = low.min(cell)
			high = high.max(cell)
			var h := roundi(model.base_height_mainland(at))
			counts[h] = int(counts.get(h, 0)) + 1
	if counts.size() < 2:
		return
	var level: int = counts.keys().reduce(func(a: int, b: int) -> int: return a if counts[a] >= counts[b] else b)
	# Two more tiles along the walk, then out to whole blocks.
	var way := Vector2i(2, 0) if arch.dir > 0 else Vector2i(0, 2)
	var from: Vector2i = grid.block_of(low - way) * grid.BLOCK
	var to: Vector2i = (grid.block_of(high + way) + Vector2i.ONE) * grid.BLOCK
	for i in range(from.x, to.x):
		for j in range(from.y, to.y):
			model.flats[Vector2i(i, j)] = float(level)

## The floor of a bridge, a little wider than the water, so no hairline stays open along the shore.
static func _add(model: RefCounted, arch: Dictionary) -> void:
	model.arches.append(arch)
	for wide in Geometry2D.offset_polygon(arch.outline, 1.5, Geometry2D.JOIN_MITER):
		for region in model.data.regions:
			for piece in Geometry2D.intersect_polygons(wide, model.polygon(region.permission_polygon)):
				if piece.size() < 3 or DECK.area(piece) < 4.0:
					continue
				model.add_floor(piece, region.id, "bridge")
				model.floors[-1].arch = arch
				model.bridges.append(piece)

## The walls of the old banks go, and so does anything solid that would now stand in the water. New walls line the
## water where land meets it, along the edges of the bridges too.
static func _banks(model: RefCounted) -> void:
	var c := course()
	# Zone 3 keeps its recorded channel, but its walls follow the new bridge.
	var channels: Array = []
	for arch in model.arches:
		if not within(arch.at, c.water):
			channels.append_array(_waters(arch.at))
	var kept: Array = []
	var homes := {}
	for record in model.blockers:
		var shape: CollisionPolygon2D = record.get("shape")
		if shape != null:
			homes[record.region] = shape.get_parent().get_parent()
		if shape == null or record.gate or record.has("station") or record.source_path != "":
			kept.append(record)
			continue
		var middle: Vector2 = record.bounds.get_center()
		var bank: bool = record.layer == 1 and c.before.any(
			func(line): return Array(record.polygon).all(
				func(p: Vector2) -> bool: return DECK._edge_distance(p, line) < 6.0
			)
		)
		var beside: bool = bank and channels.any(func(line): return DECK._edge_distance(record.polygon[0], line) < 6.0)
		if (bank and (beside or not within(middle, c.sea))) or (not bank and drowned(middle)):
			shape.disabled = true
		else:
			kept.append(record)
	model.blockers = []
	model.blocker_bins = {}
	for record in kept:
		model.index_record(record, model.blockers, model.blocker_bins)
	var waters: Array = c.water + channels
	# As wide as the floor of the bridge, so the cut reaches into both banks.
	for arch in model.arches:
		waters = without(waters, Geometry2D.offset_polygon(arch.outline, 1.5, Geometry2D.JOIN_MITER))
	var bodies := {}
	for water: PackedVector2Array in waters:
		for line in shore(
			water,
			func(at: Vector2) -> String: return "" if within(at, c.cuts) or model.height_record(at).is_empty() else model.region_at(at)
		):
			var region: String = line[2]
			if not homes.has(region):
				continue
			for piece in without([wall(line[0], line[1])], c.open):
				if DECK.area(piece) < 2.0:
					continue
				if not bodies.has(region):
					var body := StaticBody2D.new()
					body.name = "RiverBank"
					body.collision_layer = 1
					body.collision_mask = 4
					homes[region].add_child(body)
					bodies[region] = body
				var shape := CollisionPolygon2D.new()
				bodies[region].add_child(shape)
				shape.polygon = shape.global_transform.affine_inverse() * piece
				model.add_blocker(piece, region, 1)
				model.blockers[-1].shape = shape
				model.blockers[-1].original_layer = 1

## A thin wall along a line, a little longer than it, so two walls meet at a corner.
static func wall(from: Vector2, to: Vector2) -> PackedVector2Array:
	var along := (to - from).normalized()
	var side := along.orthogonal() * WALL * .5
	return PackedVector2Array([from - along - side, to + along - side, to + along + side, from - along + side])

## Straight stretches [from, to, land] along the outline of a water. land_at names the land at a point just outside it,
## or "" where there is none.
static func shore(water: PackedVector2Array, land_at: Callable) -> Array:
	var result: Array = []
	var from := water[-1]
	var i := 0
	while i < water.size():
		# As far along the curve as one straight wall follows it.
		var last := i
		while last + 1 < water.size() and from.distance_to(water[last + 1]) < 60.0:
			var straight := true
			for k in range(i, last + 1):
				if water[k].distance_to(Geometry2D.get_closest_point_to_segment(water[k], from, water[last + 1])) > 1.0:
					straight = false
					break
			if not straight:
				break
			last += 1
		var to := water[last]
		var steps := maxi(1, ceili(from.distance_to(to) / 12.0))
		var out := (to - from).normalized().orthogonal() * 7.0
		if Geometry2D.is_point_in_polygon((from + to) * .5 + out, water):
			out = -out
		var start := -1
		var region := ""
		for s in steps + 1:
			var here := ""
			if s < steps:
				here = land_at.call(from.lerp(to, (s + .5) / steps) + out)
				# The recorded land can start a few units further from the water.
				if here == "":
					here = land_at.call(from.lerp(to, (s + .5) / steps) + out * 2.0)
			if here == region:
				continue
			if region != "":
				result.append([from.lerp(to, float(start) / steps), from.lerp(to, float(s) / steps), region])
			region = here
			start = s
		from = to
		i = last + 1
	return result
