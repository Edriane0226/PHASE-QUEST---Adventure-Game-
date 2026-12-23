extends RefCounted
## Z1L4 Two-State Canal (ADV-04, 6 December 2026, docs/plans/pixel-art/adv-04/z1l4/layout-plan.md): where the canal
## lies. Every piece of water is a band of whole ground cells, so each bank runs in one straight line along an isometric
## diagonal (D25). A cell (i, j) has its centre at ((i - j) * 20, (i + j) * 10): i runs down-right, j down-left.
##   basin    the lock basin at the end of the Stillwater river, crossed by the walkway
##   plug     the ice plug in the basin's south mouth
##   fork     where the canal splits; the sluice board sits in one of its two mouths
##   village  the village channel: down-left from the fork, then down-right to the pond, past the waterwheel
##   road     the road channel: down-right from the fork to a low wall by the pond. Frozen, it is the road to the island
## Read by canal_assembly.gd, canal_waterworks.gd, canal_world.gd and the tools.

## Bands as [i0, i1, j0, j1], whole cells, ends included.
const BASIN := [386, 391, 29, 34]
const PLUG := [386, 391, 35, 35]
const FORK := [386, 391, 36, 41]
const VILLAGE := [[386, 391, 42, 55], [392, 409, 50, 55]]
const ROAD := [392, 401, 36, 41]
## The walkway over the basin, from the west bank to the east bank. Always ground.
const WALKWAY := [384, 394, 32, 34]
## Six cells across: 107 units at the narrowest. A jump moves 104 and needs 22 more than the gap.
const WIDTH := 6
## The floor under frozen water: the channel and one cell under each low bank, so a foot that stands half on the
## bank and half on the ice stands on one floor. The plateau bank of the village channel is higher and is left alone.
const ICE_FLOORS := {"road":[[392, 401, 35, 42]], "village":[[386, 392, 42, 55], [392, 409, 49, 56]]}
## The island: inside the village channel, the road channel and the pond. The canal lays its ground, so all four of
## its edges run along the diagonals; the pond beyond its east edge is cut to match. Its north-east corner stands
## 104 units from the east shore, which no jump crosses.
const ISLAND := [392, 399, 42, 49]
const POND := [400, 405, 42, 49]
## Which way the water runs in each stretch (for the flow marks): +i is "se", +j is "sw".
const RUNS := {"fork":"sw", "village0":"sw", "village1":"se", "road":"se"}

## Places of the parts, the checkpoints, the exit and the story, in world units.
const PLACES := {
	"plug": Vector2(7070, 4235),
	"walkway_plug": Vector2(7100, 4225),
	"handle": Vector2(7160, 4280),
	"board_road": Vector2(7060, 4300),
	"board_village": Vector2(6940, 4300),
	"road": Vector2(7130, 4335),
	"village": Vector2(6870, 4335),
	"road_bank": Vector2(7200, 4300),
	"wall": Vector2(7260, 4400),
	"wheel": Vector2(6990, 4545),
	"exit": Vector2(6960, 4420),
	"C1": Vector2(6930, 4215),
	"C2": Vector2(6940, 4390),
	"clue": Vector2(6930, 4180),
	"drag_island": Vector2(7050, 4375),
	"carter": Vector2(7000, 4460),
	"explore1": Vector2(7300, 4230),
	"explore2": Vector2(7060, 4410),
	"explore3": Vector2(7300, 4470),
}
## The village by the pond, whose troughs the wheel fills: houses on the east shore.
const HOUSES := [
	{"at": Vector2(7330, 4560), "sheet": "res://assets/pixel_v1/zone_1/shelter", "cold": "cold", "warm": "warm"},
	{"at": Vector2(7395, 4650), "sheet": "res://assets/pixel_v1/world/mill_wheelhouse", "cold": "cold", "warm": "working"},
	{"at": Vector2(7300, 4700), "sheet": "res://assets/pixel_v1/zone_1/shelter", "cold": "cold", "warm": "warm"},
]

static func at(i: float, j: float) -> Vector2:
	return Vector2((i - j) * 20.0, (i + j) * 10.0)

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

static func cells(band: Array) -> Array:
	var result: Array = []
	for i in range(band[0], band[1] + 1):
		for j in range(band[2], band[3] + 1): result.append(Vector2i(i, j))
	return result

## The bands of each channel, by name.
static func bands(id: String) -> Array:
	match id:
		"basin": return [BASIN]
		"plug": return [PLUG]
		"fork": return [FORK]
		"village": return VILLAGE
		"road": return [ROAD]
	return []

static func in_channel(id: String, point: Vector2) -> bool:
	for band in bands(id):
		if inside(band, point): return true
	return false

## Every polygon of open water the canal adds.
static func cuts() -> Array:
	var result: Array = [poly(BASIN), poly(PLUG), poly(FORK), poly(ROAD), poly(POND)]
	for band in VILLAGE: result.append(poly(band))
	return result

static func on_island(point: Vector2) -> bool:
	return inside(ISLAND, point) and not in_channel("road", point) and not in_channel("village", point)

## The line along the middle of a band, in the way its water runs.
static func centre_line(band: Array, run: String) -> Array:
	var mi: float = (band[0] + band[1]) * 0.5
	var mj: float = (band[2] + band[3]) * 0.5
	if run == "se": return [at(band[0] - 0.5, mj), at(band[1] + 0.5, mj)]
	return [at(mi, band[2] - 0.5), at(mi, band[3] + 0.5)]

static func rect_poly(box: Rect2) -> PackedVector2Array:
	return PackedVector2Array([box.position, Vector2(box.end.x, box.position.y), box.end, Vector2(box.position.x, box.end.y)])
