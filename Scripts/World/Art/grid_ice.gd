class_name GridIce
extends RefCounted
## Ice laid tile by tile on the ground's own diamonds (40 by 20), as the terrain painter lays land: each tile lit on
## its north-west edges and shaded on its south-east edges, some with a crack. Flat engine shapes in palette colours,
## hard edges. Used where water freezes over in play (the Frozen Dock's walkway and harbour).

const GRID = preload("res://Scripts/World/Terrain/terrain_relief.gd")

const ICE := Color("b4f5e3")
const ICE_ALT := Color("a3e8dc")
const ICE_LIT := Color("fcfdf5")
const ICE_DEEP := Color("6cc6cf")

## Draws ice over `area` (world ground units) into `parent`, whose origin stands at `origin`. With `only` given, a
## tile is drawn only where it returns true for the tile's centre (for example, where there is open water).
static func lay(parent: Node2D, origin: Vector2, area: PackedVector2Array, only := Callable()) -> void:
	var box := Rect2(area[0], Vector2.ZERO)
	for p in area:
		box = box.expand(p)
	var first := GRID.cell_at(box.position)
	var last := GRID.cell_at(box.end)
	for cx in range(mini(first.x, last.x) - 6, maxi(first.x, last.x) + 7):
		for cy in range(mini(first.y, last.y) - 6, maxi(first.y, last.y) + 7):
			var at := GRID.center(Vector2i(cx, cy))
			if only.is_valid() and not only.call(at):
				continue
			var diamond := PackedVector2Array(
				[at + Vector2(0, -10), at + Vector2(20, 0), at + Vector2(0, 10), at + Vector2(-20, 0)]
			)
			for piece: PackedVector2Array in Geometry2D.intersect_polygons(diamond, area):
				var shifted := PackedVector2Array()
				for p in piece:
					shifted.append((p - origin).round())
				var tone := absi(cx * 7 + cy * 13) % 5
				_poly(parent, shifted, ICE if tone != 0 else ICE_ALT)
				var whole := true
				for p in diamond:
					whole = whole and Geometry2D.is_point_in_polygon(p, area)
				if not whole:
					continue
				var top: Vector2 = at - origin
				for edge in [
					[top + Vector2(-20, 0), top + Vector2(0, -10), ICE_LIT],
					[top + Vector2(0, 10), top + Vector2(20, 0), ICE_DEEP]
				]:
					var line := Line2D.new()
					line.width = 1
					line.default_color = edge[2]
					line.antialiased = false
					line.points = PackedVector2Array([edge[0].round(), edge[1].round()])
					parent.add_child(line)
				if tone == 2:
					for s in 4:
						_poly(
							parent,
							_rect(Rect2((top + Vector2(-8 + s * 4, -2 + (s % 2) * 2)).round(), Vector2(4, 1))),
							ICE_DEEP
						)

static func _rect(box: Rect2) -> PackedVector2Array:
	return PackedVector2Array(
		[box.position, Vector2(box.end.x, box.position.y), box.end, Vector2(box.position.x, box.end.y)]
	)

static func _poly(parent: Node2D, points: PackedVector2Array, color: Color) -> void:
	var shape := Polygon2D.new()
	shape.polygon = points
	shape.color = color
	shape.antialiased = false
	parent.add_child(shape)
