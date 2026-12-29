class_name OrchardLayout
extends RefCounted
## Z2L2 Drying Orchard: where the wet belt puzzle stands, on the open ground between the arrival and the exit. World
## ground units. A cell (i, j) has its centre at ((i - j) * 20, (i + j) * 10): i runs down-right, j down-left.
##   crest   a low grassy mound of whole cells, raised 20: sun and wind. The crest line stands on it.
##   hollow  a small yard with hedges on its north-west, north-east and south-west sides: sun, no wind.
##   shade   under two orchard trees, where the wind blows between them: wind, no sun.
## Read by orchard_assembly.gd, orchard_works.gd, drying_orchard_world.gd and the tools.

## Bands as [i0, i1, j0, j1], whole cells, ends included.
const CREST := [474, 476, -6, -4]
const CREST_HEIGHT := 20.0
const HOLLOW := [477, 479, -14, -12]

## Places of the parts, the checkpoints, the exit and the story, in world units.
static var PLACES := {
	"trough": Vector2(9880, 4790),
	"clue": Vector2(9940, 4850),
	"line_still": at(478, -13),
	"line_shade": Vector2(9690, 4640),
	"line_crest": at(475, -5),
	"windmill": Vector2(9505, 4730),
	"wheels": Vector2(9528, 4756),
	"gate": Vector2(9455, 4800),
	"exit": Vector2(9415, 4797),
	"tree1": Vector2(9668, 4598),
	"tree2": Vector2(9722, 4608),
	"C1": Vector2(9740, 4740),
	"C2": Vector2(9495, 4830),
	"explore1": Vector2(10360, 4100),
	"explore2": Vector2(10700, 4630),
	"explore3": Vector2(10200, 3580),
}

## From a line's middle to the explorer who uses it: past its right-hand post, so that the belt stays in sight.
const LINE_STAND := Vector2(42, 14)

## Where the explorer stands to use each thing: at its right-hand end, never in front of the part that changes.
static var STANDS := {
	"trough": Vector2(9928, 4808),
	"line_still": at(478, -13) + LINE_STAND,
	"line_shade": Vector2(9690, 4640) + LINE_STAND,
	"line_crest": at(475, -5) + Vector2(42, 6),
	"pulley": Vector2(9572, 4769),
	"exit": Vector2(9415, 4797),
}

## Seconds a wet belt takes to dry on each line; it turns damp at DAMP of the way.
const DRY_SECONDS := {"line_crest": 6.0, "line_still": 20.0, "line_shade": 30.0}
const DAMP := 0.4

## Which lines are in the sun and which in the wind.
const SUN := {"line_crest": true, "line_still": true, "line_shade": false}
const WIND := {"line_crest": true, "line_still": false, "line_shade": true}
const LINES := ["line_crest", "line_still", "line_shade"]

static func at(i: float, j: float) -> Vector2:
	return Vector2((i - j) * 20.0, (i + j) * 10.0)

## The ground cell (i, j) that holds a world point, as fractions.
static func cell_of(point: Vector2) -> Vector2:
	return Vector2(point.x / 40.0 + point.y / 20.0, point.y / 20.0 - point.x / 40.0)

## The hedges round the hollow: [middle, along "a" or "b", strip in cell units [i0, i1, j0, j1]].
static func hedges() -> Array:
	var t := 0.18
	var h: Array = HOLLOW
	var i0: float = h[0] - 0.5
	var i1: float = h[1] + 0.5
	var j0: float = h[2] - 0.5
	var j1: float = h[3] + 0.5
	return [
		[at(i0, (j0 + j1) / 2), "b", [i0 - t, i0 + t, j0 - t, j1 + t]],
		[at((i0 + i1) / 2, j0), "a", [i0 - t, i1 + t, j0 - t, j0 + t]],
		[at((i0 + i1) / 2, j1), "a", [i0 - t, i1 + t, j1 - t, j1 + t]],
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
