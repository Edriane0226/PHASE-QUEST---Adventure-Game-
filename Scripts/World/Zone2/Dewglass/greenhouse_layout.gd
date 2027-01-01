class_name GreenhouseLayout
extends RefCounted
## Z2L3 Dewglass Greenhouse: where the cold window puzzle stands, on the clear ground south of Reed, beside the old
## glass workroom (now the drying shed). World ground units. A cell (i, j) has its centre at ((i - j) * 20, (i + j) *
## 10): i runs down-right, j down-left.
##   greenhouse  a glass room of 6 x 6 whole cells. Tall glass on its two back sides (north-west and north-east, away
##               from the camera); a low frame on the two front sides, with a door in the south-west side. No roof.
##   inside      the warm pond (west corner), the window in the north-east wall with its thermometer and gutter, the
##               watering can under the gutter's spout (east), the plant bed along the south-east side.
##   shed        the old workroom (modular room "dewglass-workroom", origin (11160, 6260), 6 x 6): a stove and a fan
##               blowing hot dry air at its window.
##   field       Reed's corn field, dried out, on the meadow north of the greenhouse: fenced, solid as a whole, with the
##               level's landmark (the scarecrow) standing in it.
## Read by greenhouse_assembly.gd, greenhouse_works.gd, dewglass_world.gd and the tools.

## The greenhouse as [i0, i1, j0, j1], whole cells, ends included.
const HOUSE := [594, 599, 23, 28]

## The door: a gap in the south-west side (j = 28.5) from i DOOR[0] to DOOR[1].
const DOOR := [595.6, 597.4]

## The window: a section of the north-east side (j = 22.5) from i PANE[0] to PANE[1]: three cells.
const PANE := [593.5, 596.5]

## The pond and the bed, as edges in cell units [i0, i1, j0, j1].
const POND := [593.75, 595.35, 26.3, 28.3]
const BED := [598.6, 599.3, 24.9, 28.0]

## The shed: the modular room's origin (its top corner) and size in cells.
const SHED_ORIGIN := Vector2(11160, 6260)
const SHED_SIZE := 6.0
const SHED_ROOM := "dewglass-workroom"

## The scarecrow's place: the level's landmark (assets/world/fog_v1, tools/world/fog/move_landmark.gd). The field is laid
## out from it, u up-right and v up-left, 20 to a cell (see field_at).
const FIELD := Vector2(11640, 5640)

## The fence, as edges from the scarecrow [u0, u1, v0, v1].
const FIELD_FENCE := [-100, 100, -160, 100]

## The corn: blocks of 3 by 3 cells [u, v, look]. The scarecrow stands in the block left out.
const FIELD_CORN := [
	[-60, 60, "a"], [0, 60, "d"], [60, 60, "b"],
	[-60, 0, "e"], [60, 0, "c"],
	[-60, -60, "f"], [0, -60, "b"], [60, -60, "d"],
	[-60, -120, "c"], [0, -120, "a"], [60, -120, "e"],
]

## Places of the parts, the checkpoints, the exit and the story, in world units.
static var PLACES := {
	"pane": at(595.0, 22.5),
	"spout": at(598.0, 22.55),
	"can": at(598.3, 23.3),
	"bed": at((BED[0] + BED[1]) / 2.0, (BED[2] + BED[3]) / 2.0),
	"pond": at((POND[0] + POND[1]) / 2.0, (POND[2] + POND[3]) / 2.0),
	"door": at(596.5, 28.5),
	"shed_pane": shed(2.5, 0.0),
	"shed_stove": shed(4.4, 0.9),
	"C1": Vector2(11345, 6310),
	"C2": Vector2(11110, 6640),
	"exit": Vector2(11378.56, 7135.86),
	"explore1": Vector2(11700, 5850),
	"explore2": Vector2(11460, 5290),
	"explore3": Vector2(11740, 6950),
}

## Where the explorer stands to use each thing: beside it or a step back, so that both the thing and its partner show.
static var STANDS := {
	"pane": at(595.4, 24.2),
	"can": at(597.2, 24.6),
	"bed": at(597.1, 26.1),
	"shed_pane": shed(2.5, 1.05),
	"exit": Vector2(11378.56, 7135.86),
}

## Seconds of Cryo to bring the window down to the blue band; how long it then stays cool; how long after the mist the
## drops come; how long the running drops take to fill the can.
const COOL_SECONDS := 2.0
const STAY_COOL := 12.0
const DROPS_AFTER := 1.5
const FILL_SECONDS := 8.0

## The can is "half" from this much full.
const HALF := 0.5

static func at(i: float, j: float) -> Vector2:
	return Vector2((i - j) * 20.0, (i + j) * 10.0)

## A point of the field, from the scarecrow: u up-right, v up-left.
static func field_at(u: float, v: float) -> Vector2:
	return FIELD + Vector2(u - v, -(u + v) * 0.5)

## The solid ground of the field: the fence and a little more, so that nobody stands in its rails.
static func field_solid() -> PackedVector2Array:
	var f: Array = FIELD_FENCE
	return PackedVector2Array([field_at(f[0] - 5, f[2] - 5), field_at(f[1] + 5, f[2] - 5),
		field_at(f[1] + 5, f[3] + 5), field_at(f[0] - 5, f[3] + 5)])

## The ground cell (i, j) that holds a world point, as fractions.
static func cell_of(point: Vector2) -> Vector2:
	return Vector2(point.x / 40.0 + point.y / 20.0, point.y / 20.0 - point.x / 40.0)

## A point in the shed in its own cells (u along its north-east wall, v along its north-west wall).
static func shed(u: float, v: float) -> Vector2:
	return SHED_ORIGIN + Vector2((u - v) * 20.0, (u + v) * 10.0)

## The walls: [middle, along "a" or "b", "back" or "front", strip in cell units [i0, i1, j0, j1]], one per cell side,
## leaving out the window (drawn by its own sheet, but still solid) and the door gap.
static func walls() -> Array:
	var h: Array = HOUSE
	var i0: float = h[0] - 0.5
	var i1: float = h[1] + 0.5
	var j0: float = h[2] - 0.5
	var j1: float = h[3] + 0.5
	var result: Array = []
	for i in range(h[0], h[1] + 1):
		if not (i >= PANE[0] and i <= PANE[1]):
			result.append([at(i, j0), "a", "back"])
		if not (i >= DOOR[0] and i <= DOOR[1]):
			result.append([at(i, j1), "a", "front"])
	for j in range(h[2], h[3] + 1):
		result.append([at(i0, j), "b", "back"])
		result.append([at(i1, j), "b", "front"])
	return result

## The solid lines of the walls, in cell units [i0, i1, j0, j1]: the back sides whole (window included), the front
## sides with the door gap.
static func wall_strips() -> Array:
	var t := 0.12
	var h: Array = HOUSE
	var i0: float = h[0] - 0.5
	var i1: float = h[1] + 0.5
	var j0: float = h[2] - 0.5
	var j1: float = h[3] + 0.5
	return [
		[i0 - t, i0 + t, j0 - t, j1 + t],
		[i0 - t, i1 + t, j0 - t, j0 + t],
		[i1 - t, i1 + t, j0 - t, j1 + t],
		[i0 - t, DOOR[0], j1 - t, j1 + t],
		[DOOR[1], i1 + t, j1 - t, j1 + t],
	]

## The polygon of a band of whole cells: a parallelogram along the two diagonals.
static func poly(band: Array) -> PackedVector2Array:
	return strip([band[0] - 0.5, band[1] + 0.5, band[2] - 0.5, band[3] + 0.5])

## The polygon of a band given by its edges in cell units.
static func strip(e: Array) -> PackedVector2Array:
	return PackedVector2Array([at(e[0], e[2]), at(e[1], e[2]), at(e[1], e[3]), at(e[0], e[3])])

static func inside(band: Array, point: Vector2) -> bool:
	var c := cell_of(point)
	return c.x >= band[0] - 0.5 and c.x <= band[1] + 0.5 and c.y >= band[2] - 0.5 and c.y <= band[3] + 0.5
