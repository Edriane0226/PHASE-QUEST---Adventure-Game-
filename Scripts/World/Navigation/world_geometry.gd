class_name WorldGeometry
extends RefCounted
## Puts the ground of all zones together into one map. It never fills in a gap that belongs to a puzzle.

const SUPPORT = preload("res://Scripts/World/Terrain/terrain_support_profiles.gd")

var models: Array = []
var access: RefCounted
var region_models: Dictionary = {}
var room_solids: Array = []

## The floors of two levels meet along a line, and rounding can leave a gap there far thinner than a pixel. Nobody falls
## through it: ground that misses less than this much of the box (in square units) still holds it.
const HAIRLINE := 0.5

## Connects this object to the parts of the game it works with. Call it once, before use.
func bind(values: Array, policy: RefCounted) -> void:
	models = values
	access = policy
	for m in models:
		m.prefix = 6
		for r in m.data.regions:
			region_models[r.id] = m

## The id of the level whose land holds this point, or "".
func region_at(point: Vector2) -> String:
	return access.region_at(point)

## The highest ground at a point, as a record with its height and body. {} where there is none.
func height_record(point: Vector2) -> Dictionary:
	var result: Dictionary = {}
	for m in models:
		var h: Dictionary = m.height_record(point)
		if not h.is_empty() and (result.is_empty() or h.height > result.height):
			result = h
	return result

func height_mainland(point: Vector2) -> float:
	var m: RefCounted = region_models.get(region_at(point))
	return m.height_mainland(point) if m else 0.0

## Whether solid ground holds the whole box.
func supported_box(box: Rect2, body_path := "") -> bool:
	var candidates: Array = []
	for m in models:
		var seen: Dictionary = {}
		for key in m.cells(box):
			for id in m.floor_bins.get(key, []):
				if seen.has(id):
					continue
				seen[id] = true
				var f: Dictionary = m.floors[id]
				if f.conditional and not m.science_open:
					continue
				if not body_path.is_empty() and f.body_path != body_path:
					continue
				if f.bounds.intersects(box):
					candidates.append(f.polygon)
	return SUPPORT.rectangle_supported(box, candidates) or _hairline(box, candidates)

func _hairline(box: Rect2, floors: Array) -> bool:
	if floors.size() < 2:
		return false
	var open: Array = [
		PackedVector2Array(
			[box.position, Vector2(box.end.x, box.position.y), box.end, Vector2(box.position.x, box.end.y)]
		)
	]
	for floor in floors:
		var next: Array = []
		for part in open:
			next.append_array(Geometry2D.clip_polygons(part, floor))
		open = next
	var missing := 0.0
	for part: PackedVector2Array in open:
		if Geometry2D.is_polygon_clockwise(part):
			return false
		var sum := 0.0
		for i in part.size():
			sum += (part[i] - box.position).cross(part[(i + 1) % part.size()] - box.position)
		missing += absf(sum * .5)
	return missing < HAIRLINE

## Whether the explorer's whole foot (or a carried load) fits here on open, permitted ground.
func standable(point: Vector2, cargo := false, landing := false, permission := true) -> bool:
	if not point.is_finite():
		return false
	var box := SUPPORT.cargo_clearance_rect(point) if cargo else SUPPORT.foot_rect(point)
	if permission and not access.box_allowed(box):
		return false
	var path: String = str(height_record(point).get("body_path", "")) if landing else ""
	if not supported_box(box, path):
		return false
	for m in models:
		if m.blocked_box(box, 11, path):
			return false
	for record in room_solids:
		if not is_instance_valid(record.owner) or not record.owner.is_inside_tree() \
				or record.owner.is_queued_for_deletion():
			continue
		# A wall whose bounds miss the box cannot overlap it; bounds are kept on the record (walls never move).
		if not record.has("bounds"):
			var wall: PackedVector2Array = record.polygon
			var bounds := Rect2(wall[0], Vector2.ZERO)
			for corner in wall:
				bounds = bounds.expand(corner)
			record.bounds = bounds
		if not record.bounds.intersects(box, true):
			continue
		if not Geometry2D.intersect_polygons(
			PackedVector2Array(
				[box.position, Vector2(box.end.x, box.position.y), box.end, Vector2(box.position.x, box.end.y)]
			),
			record.polygon
		).is_empty():
			return false
	return true
