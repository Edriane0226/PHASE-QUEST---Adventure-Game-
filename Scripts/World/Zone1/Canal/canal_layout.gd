class_name CanalLayout
extends RefCounted
## Z1L4 Two-State Canal: where the canal lies. The lock is built: its basin, plug, fork and road channel are bands of
## whole ground cells, so their banks run straight along the isometric diagonals. The village channel, the pond and the
## island are natural water and land with curved banks (tools/world/rivers/course.json). A cell (i, j) has its centre at
## ((i - j) * 20, (i + j) * 10): i runs down-right, j down-left.
##   basin    the lock basin at the end of the Stillwater river, crossed by the walkway
##   plug     the ice plug in the basin's south mouth
##   fork     where the canal splits; the sluice board sits in one of its two mouths
##   village  the village channel: down-left from the fork, round the island, then down-right to the pond, past the
##   wheel
##   road     the road channel: down-right from the fork to a low wall by the pond. Frozen, it is the road to the island
## Read by canal_assembly.gd, canal_waterworks.gd, canal_world.gd and the tools.

const RIVERS = preload("res://Scripts/World/Terrain/river_course.gd")

## Bands as [i0, i1, j0, j1], whole cells, ends included.
const BASIN := [386, 391, 29, 34]
const PLUG := [386, 391, 35, 35]
const FORK := [386, 391, 36, 41]
const ROAD := [392, 401, 36, 41]

## The walkway over the basin, from the west bank to the east bank. Always ground.
const WALKWAY := [384, 394, 32, 34]

## Six cells across: 107 units at the narrowest. A jump moves 104 and needs 22 more than the gap.
const WIDTH := 6

## The floor under the frozen road: the channel and one cell under each bank, so a foot that stands half on the bank
## and half on the ice stands on one floor. The village channel's ice reaches as far under its banks.
const ROAD_ICE := [392, 401, 35, 42]
const ICE_REACH := 22.0

## The pond is the open water beyond these bands: it is never dry and never freezes.
const POND := [[400, 440, 20, 49], [406, 440, 49, 80]]

## Which way the water runs in each channel (for the flow marks): +i is "se", +j is "sw". The village channel turns.
const RUNS := {"fork": "sw", "road": "se"}

## Places of the parts, the checkpoints, the exit and the story, in world units.
const PLACES := {
	"plug": Vector2(7070, 4235),
	"walkway_plug": Vector2(7100, 4225),
	## Where the explorer stands to pull the handle: beside its post, so the lever stays in view.
	"handle": Vector2(7198, 4284),
	"handle_post": Vector2(7160, 4280),
	"board_road": Vector2(7060, 4300),
	"board_village": Vector2(6940, 4300),
	"road": Vector2(7130, 4335),
	"village": Vector2(6850, 4312),
	"road_bank": Vector2(7200, 4300),
	"wall": Vector2(7260, 4400),
	"wheel": Vector2(6990, 4545),
	"exit": Vector2(6960, 4420),
	"C1": Vector2(6930, 4215),
	"C2": Vector2(6940, 4390),
	"clue": Vector2(6930, 4180),
	"carter": Vector2(7000, 4460),
	"explore1": Vector2(7300, 4230),
	"explore2": Vector2(7060, 4410),
	"explore3": Vector2(7300, 4470),
}

## The sluice board out of the water: on a rack along the road channel's east bank, as wide cells as the board is long.
const REST := [396.95, 401.65, 34.95]

## What is left of the footbridge to the island, on both banks of the road channel: the state of its picture, the place
## on the channel's edge, and the band that is solid. The ice road stays free on both sides of it.
const LOST_BRIDGE := [
	{"state": "far", "at": [395.95, 35.5], "solid": [395.8, 396.1, 34.9, 35.7]},
	{"state": "near", "at": [395.95, 41.5], "solid": [395.8, 396.1, 41.3, 42.1]},
]

## The village by the pond, whose troughs the wheel fills: houses on the east shore.
const HOUSES := [
	{
		"at": Vector2(7330, 4560),
		"half": Vector2(50, 25),
		"sheet": "res://assets/pixel_v1/zone_1/shelter",
		"cold": "cold",
		"warm": "warm"
	},
	{
		"at": Vector2(7395, 4650),
		"half": Vector2(60, 40),
		"sheet": "res://assets/pixel_v1/world/mill_wheelhouse",
		"cold": "cold",
		"warm": "working"
	},
	{
		"at": Vector2(7300, 4700),
		"half": Vector2(50, 25),
		"sheet": "res://assets/pixel_v1/zone_1/shelter",
		"cold": "cold",
		"warm": "warm"
	},
]

static var _village := PackedVector2Array()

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

## The bands of each built channel, by name. The village channel is village().
static func bands(id: String) -> Array:
	match id:
		"basin":
			return [BASIN]
		"plug":
			return [PLUG]
		"fork":
			return [FORK]
		"road":
			return [ROAD]
	return []

## The village channel: the curved water round the island, up to the pond.
static func village() -> PackedVector2Array:
	if _village.is_empty():
		var c: Dictionary = RIVERS.course()
		for piece in RIVERS.without(
			[c.village],
			[c.island, poly(FORK), poly(ROAD), poly(POND[0]), poly(POND[1])] + c.water
		):
			if _village.is_empty() or absf(area(piece)) > absf(area(_village)):
				_village = piece
	return _village

static func island() -> PackedVector2Array:
	return RIVERS.course().island

static func area(points: PackedVector2Array) -> float:
	var total := 0.0
	for i in points.size():
		total += points[i].cross(points[(i + 1) % points.size()])
	return total * 0.5

## Which way the water runs at a place in a channel.
static func run_at(id: String, point: Vector2) -> String:
	if id != "village":
		return RUNS.get(id, "")
	return "sw" if cell_of(point).x < 391.5 else "se"

static func in_channel(id: String, point: Vector2) -> bool:
	if id == "village":
		return Geometry2D.is_point_in_polygon(point, village())
	for band in bands(id):
		if inside(band, point):
			return true
	return false

## Every polygon of open water the canal adds. The island lies inside the last.
static func cuts() -> Array:
	return [poly(BASIN), poly(PLUG), poly(FORK), poly(ROAD), RIVERS.course().village]

static func water_at(point: Vector2) -> bool:
	if RIVERS.within(point, [poly(BASIN), poly(PLUG), poly(FORK), poly(ROAD)] + RIVERS.course().water):
		return true
	return Geometry2D.is_point_in_polygon(point, RIVERS.course().village) \
			and not Geometry2D.is_point_in_polygon(point, island())

static func on_island(point: Vector2) -> bool:
	return Geometry2D.is_point_in_polygon(point, island()) and not in_channel("road", point) \
			and not in_channel("village", point)

## The four corners of a rectangle as a polygon.
static func rect_poly(box: Rect2) -> PackedVector2Array:
	return PackedVector2Array(
		[box.position, Vector2(box.end.x, box.position.y), box.end, Vector2(box.position.x, box.end.y)]
	)
