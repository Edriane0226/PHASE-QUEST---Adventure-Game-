class_name LandingLayout
extends RefCounted
## Z2L1 Sunlit Landing: where the whistle kettle puzzle stands, by the arrival. World ground units. The landing stage is
## a band of whole ground cells, so each edge runs in one straight line along an isometric diagonal. A cell (i, j) has
## its centre at ((i - j) * 20, (i + j) * 10): i runs down-right, j down-left.
##   bank     a grassy cliff from the lake to the sea, raised 60. It cuts the shore off from the valley
##   stage    the keeper's landing stage in the only gap of the bank, just as high, the keeper's hut and the exit on it
##   steps    two stone steps up to the stage's south-west face, 40 and 20; the ramp lies on them when it is down
##   back     two steps down behind the stage, 40 and 20, where the road goes on into the valley
##   opening  the edges of the stage at the top of both flights: shut while the ramp is up
## Read by landing_assembly.gd, landing_works.gd, sunlit_landing_world.gd and the tools.

## Bands as [i0, i1, j0, j1], whole cells, ends included.
const STAGE := [510, 516, 73, 76]
const STAGE_HEIGHT := 60.0
const STEPS := [[[513, 514, 77, 77], 40.0], [[513, 514, 78, 78], 20.0]]
const BACK_STEPS := [[[510, 512, 72, 72], 40.0], [[510, 512, 71, 71], 20.0]]

## The middle line of the bank in cells, on each side of the stage. The bank is one cell wider on both sides of it.
const BANK := [
	[[508, 75], [502, 75], [502, 66], [492, 66], [492, 58], [480, 58], [480, 51], [470, 51], [470, 38]],
	[[518, 75], [526, 75], [526, 86], [540, 86], [540, 94], [549, 94], [549, 112]]
]

## Higher and lower parts of the bank, so that it looks grown and not built: a band and its height.
const HUMPS := [
	[[494, 500, 65, 66], 80.0], [[481, 488, 57, 58], 80.0], [[472, 477, 50, 51], 80.0], [[469, 470, 44, 47], 80.0],
	[[494, 499, 68, 69], 20.0], [[495, 497, 68, 68], 40.0], [[482, 488, 60, 61], 20.0], [[483, 485, 60, 60], 40.0],
	[[527, 534, 85, 86], 80.0], [[540, 541, 88, 91], 80.0],
	[[528, 533, 88, 89], 20.0], [[529, 531, 88, 88], 40.0], [[542, 546, 96, 97], 20.0]
]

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

## The bank as bands of cells, one for each straight part.
static func bank() -> Array:
	var bands: Array = []
	for line: Array in BANK:
		for k in range(1, line.size()):
			var a: Array = line[k - 1]
			var b: Array = line[k]
			bands.append([mini(a[0], b[0]) - 1, maxi(a[0], b[0]) + 1, mini(a[1], b[1]) - 1, maxi(a[1], b[1]) + 1])
	return bands

## True on the valley's side of the bank, the stage included. The way there leads over the ramp.
static func inland(point: Vector2) -> bool:
	var line := PackedVector2Array()
	for k in range(BANK[0].size() - 1, -1, -1):
		line.append(at(BANK[0][k][0], BANK[0][k][1]))
	line.append_array([at(509.5, 76.5), at(516.5, 76.5)])
	for cell: Array in BANK[1]:
		line.append(at(cell[0], cell[1]))
	line.append_array([Vector2(11000, 7000), Vector2(11000, 4300), Vector2(8700, 4300)])
	return Geometry2D.is_point_in_polygon(point, line)

static func on_stage(point: Vector2) -> bool:
	return inside(STAGE, point)

## The stage's edges and the sides of the back steps as [a, b, name]. "steps" is the part of the south-west edge at the
## top of the front steps, "back" the part of the north-east edge at the top of the back steps.
static func edges() -> Array:
	var p := poly(STAGE)
	var o0 := at(STEPS[0][0][0] - 0.5, STAGE[3] + 0.5)
	var o1 := at(STEPS[0][0][1] + 0.5, STAGE[3] + 0.5)
	var back: Array = BACK_STEPS[0][0]
	var foot: float = BACK_STEPS[1][0][2] - 0.5
	var b0 := at(back[0] - 0.5, STAGE[2] - 0.5)
	var b1 := at(back[1] + 0.5, STAGE[2] - 0.5)
	return [[b0, b1, "back"], [b1, p[1], "north_east"], [at(back[0] - 0.5, foot), b0, "back_west"],
		[at(back[1] + 0.5, foot), b1, "back_east"], [p[1], p[2], "south_east"], [p[2], o1, "south_west"], [o1, o0, "steps"],
		[o0, p[3], "south_west2"], [p[3], p[0], "north_west"]]
