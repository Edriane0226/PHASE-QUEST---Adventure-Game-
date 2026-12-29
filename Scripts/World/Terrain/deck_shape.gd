class_name DeckShape
extends RefCounted
## Small sums on outlines, for the rivers and their banks (river_course.gd).

static func area(p: PackedVector2Array) -> float:
	var sum := 0.0
	for i in p.size():
		sum += p[i].cross(p[(i + 1) % p.size()])
	return absf(sum * .5)

## Joins two pieces, or returns nothing when they do not touch or would close a real pool in.
static func join(a: PackedVector2Array, b: PackedVector2Array) -> PackedVector2Array:
	var outer := PackedVector2Array()
	for p: PackedVector2Array in Geometry2D.merge_polygons(a, b):
		if Geometry2D.is_polygon_clockwise(p):
			if area(p) > 12000.0:
				return PackedVector2Array()
		elif not outer.is_empty():
			return PackedVector2Array()
		else:
			outer = p
	return outer

static func join_all(parts: Array) -> Array:
	var rest := parts.duplicate()
	var i := 0
	while i < rest.size():
		var changed := false
		for j in range(i + 1, rest.size()):
			var one := join(rest[i], rest[j])
			if one.is_empty():
				continue
			rest[i] = one
			rest.remove_at(j)
			changed = true
			break
		if not changed:
			i += 1
		else:
			i = 0
	return rest

static func _edge_distance(at: Vector2, line: PackedVector2Array) -> float:
	var least := INF
	for i in line.size():
		least = minf(
			least,
			at.distance_to(Geometry2D.get_closest_point_to_segment(at, line[i], line[(i + 1) % line.size()]))
		)
	return least
