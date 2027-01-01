class_name DockLayout
extends RefCounted
## Z1L6 Frozen Dock: where the dry dock lies, on the neck of land where the river ends and the harbour begins. World
## ground units. Every piece of the dock is a band of whole ground cells, so each edge runs in one straight line along
## an isometric diagonal. A cell (i, j) has its centre at ((i - j) * 20, (i + j) * 10): i runs down-right (out to the
## harbour), j down-left.
##   basin    the dry dock: Finn's boat on its keel blocks, a stone floor
##   mouth    the water between the dock gate and the harbour; the land it covered is cut away
##   patch    the harbour ice in front of the gate that Thermal melts (its water cells only)
## Read by dock_assembly.gd, dock_works.gd, frozen_dock_world.gd and the tools.

## Bands as [i0, i1, j0, j1], whole cells, ends included.
const BASIN := [504, 509, 108, 110]
const MOUTH := [510, 512, 108, 110]
const PATCH := [510, 515, 105, 113]

## The rest of the harbour's ice, drawn until Finn is satisfied. (The warm light on the horizon was taken away: seen
## from above it was a yellow bar lying on the river.)
const HARBOUR_ICE := Vector2(8000, 6020)

## The ice that melts by the gate: its sheet's corner, and its looks, from whole to gone.
const MELTING_ICE := Vector2(7950, 6100)
const MELT_LOOKS := 8

## Places of the parts, the checkpoints, the exit and the story, in world units.
static var PLACES := {
	"centre": at(506.5, 109),
	"near_corner": at(509.5, 110.5),
	"gate": at(509.5, 109),
	"wheel": at(509.3, 111.8),
	"exit": at(508.2, 111.6),
	"finn": at(506, 111.7),
	"C1": at(507.2, 112.4),
	"C2": at(504.6, 112.2),
	"harbour": at(511, 109.5),
	"basin": at(507.5, 109.5),
	"clue": Vector2(7480, 6080),
	"explore1": Vector2(6950, 5440),
	"explore2": Vector2(7320, 5600),
	"explore3": Vector2(7990, 6420),
}

static func at(i: float, j: float) -> Vector2:
	return Vector2((i - j) * 20.0, (i + j) * 10.0)

## The ground cell (i, j) that holds a world point, as fractions.
static func cell_of(point: Vector2) -> Vector2:
	return Vector2(point.x / 40.0 + point.y / 20.0, point.y / 20.0 - point.x / 40.0)

## The polygon of a band of cells: a parallelogram along the two diagonals.
static func poly(band: Array) -> PackedVector2Array:
	var i0: float = band[0] - 0.5
	var i1: float = band[1] + 0.5
	var j0: float = band[2] - 0.5
	var j1: float = band[3] + 0.5
	return PackedVector2Array([at(i0, j0), at(i1, j0), at(i1, j1), at(i0, j1)])

static func inside(band: Array, point: Vector2) -> bool:
	var c := cell_of(point)
	return c.x >= band[0] - 0.5 and c.x <= band[1] + 0.5 and c.y >= band[2] - 0.5 and c.y <= band[3] + 0.5

## Every whole cell of a band [i from, i to, j from, j to].
static func cells(band: Array) -> Array:
	var result: Array = []
	for i in range(band[0], band[1] + 1):
		for j in range(band[2], band[3] + 1):
			result.append(Vector2i(i, j))
	return result

static func in_basin(point: Vector2) -> bool:
	return inside(BASIN, point)

## The four edges of the basin as [a, b, name]: the gate edge faces the harbour.
static func edges() -> Array:
	var p := poly(BASIN)
	return [[p[0], p[1], "north"], [p[1], p[2], "gate"], [p[2], p[3], "south"], [p[3], p[0], "west"]]

## The four corners of a rectangle as a polygon.
static func rect_poly(box: Rect2) -> PackedVector2Array:
	return PackedVector2Array(
		[box.position, Vector2(box.end.x, box.position.y), box.end, Vector2(box.position.x, box.end.y)]
	)
