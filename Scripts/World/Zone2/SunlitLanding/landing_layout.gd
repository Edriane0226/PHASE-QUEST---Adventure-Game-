class_name LandingLayout
extends RefCounted
## Z2L1 Sunlit Landing: where the whistle kettle puzzle stands, by the arrival. World ground units. The landing stage is
## a band of whole ground cells, so each edge runs in one straight line along an isometric diagonal. A cell (i, j) has
## its centre at ((i - j) * 20, (i + j) * 10): i runs down-right, j down-left.
##   stage    the keeper's landing stage, raised 60 above the grass, the keeper's hut and the level's exit on it
##   steps    two stone steps up to the stage's south-west face, 40 and 20; the ramp lies on them when it is down
##   opening  the edge of the stage at the top of the steps: shut while the ramp is up
## Read by landing_assembly.gd, landing_works.gd, sunlit_landing_world.gd and the tools.

## Bands as [i0, i1, j0, j1], whole cells, ends included.
const STAGE := [512, 516, 73, 76]
const STAGE_HEIGHT := 60.0
const STEPS := [[[513, 514, 77, 77], 40.0], [[513, 514, 78, 78], 20.0]]

## Places of the parts, the checkpoints, the exit and the story, in world units.
static var PLACES := {
	"pump": Vector2(8626, 5966),
	"spout": Vector2(8656, 5978),
	"fire": Vector2(8700, 6050),
	"basin": Vector2(8520, 6090),
	"rock": Vector2(8574, 6058),
	"ramp_foot": at(513.5, 79.2),
	"ramp_top": at(513.5, 76.5),
	"hut": at(515.2, 73.6),
	"exit": at(515.0, 75.3),
	"keeper": at(516.0, 75.4),
	"C1": Vector2(8575, 5960),
	"C2": Vector2(8690, 5945),
	"boat": Vector2(8296, 6152),
	"clue": Vector2(8352, 6136),
	"explore1": Vector2(8820, 6420),
	"explore2": Vector2(9980, 5800),
	"explore3": Vector2(8180, 5980),
}

## The places where the kettle can stand, by the part that holds it.
const SPOTS := {"pump": "spout", "fire": "fire", "rock": "rock"}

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

static func on_stage(point: Vector2) -> bool:
	return inside(STAGE, point)

## The stage's four edges as [a, b, name]. "steps" is the part of the south-west edge at the top of the steps.
static func edges() -> Array:
	var p := poly(STAGE)
	var o0 := at(STEPS[0][0][0] - 0.5, STAGE[3] + 0.5)
	var o1 := at(STEPS[0][0][1] + 0.5, STAGE[3] + 0.5)
	return [[p[0], p[1], "north_east"], [p[1], p[2], "south_east"], [p[2], o1, "south_west"], [o1, o0, "steps"],
		[o0, p[3], "south_west2"], [p[3], p[0], "north_west"]]
