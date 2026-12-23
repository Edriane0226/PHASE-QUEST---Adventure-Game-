extends RefCounted
## Z3L2 The Heat Ledger (ADV-14, 20 December 2026, docs/plans/pixel-art/adv-14/z3l2/report.md): where the sorting room
## stands, on the plateau (height 120) about 300 north of C0. World ground units. Its places are those of ADV-06; the
## warm plate, its papers and the tongs are gone.
## The art's iso units: u runs up-right, v up-left; a step of u or v is one unit across and half a unit up the screen.
## iso(u, v) turns them into a world offset. Every long edge here runs along u or v (D25).
##   bench       the lab bench, centre BENCH, u -7 to 7, v -42 to 42, its top TOP high. Its long lit face (u = -7)
##               faces down-left, toward the player. On it: Aster's ledger in the middle with the loose sample cards
##               round it, a sample box at v +34 (an old label on its lid) and another at v -34.
##   shelves     "Heat out" at v +110 from the bench and "Heat in" at v -110, left and right as in the puzzle; each
##               u -6 to 6, v -14 to 14, SHELF_TALL high, open toward u = -6. A sign board and a lamp on top.
##   dividers    two low glass panels between the bays, at v +70 and v -70, u -18 to 10, 12 high.
## The bench and the ledger share one frame whose pivot is BENCH on the ground (build_zone3_sorting.lua).
## Read by sorting_works.gd, sample_sorting_world.gd, the tools and the art (as numbers).

const BENCH := Vector2(15800, 2310)
const TOP := 16.0
const SHELF_TALL := 40.0

static func iso(u: float, v: float) -> Vector2:
	return Vector2(u - v, -(u + v) * 0.5)

## Places of the things, the checkpoint and the story, in world units.
static var PLACES := {
	"bench": BENCH,
	"box_a": BENCH + iso(0, 34),
	"box_b": BENCH + iso(0, -34),
	"out": BENCH + iso(0, 110),
	"in": BENCH + iso(0, -110),
	"divider_west": BENCH + iso(-4, 70),
	"divider_east": BENCH + iso(-4, -70),
	"aster": Vector2(15880, 2440),
	"C1": Vector2(15860, 2500),
	"exit": Vector2(16488, 2531),
}

## Where the explorer stands: in front of the bench's lit face, at the ledger.
static var STANDS := {"cards": BENCH + iso(-30, 0)}

static func bench_poly() -> PackedVector2Array:
	return box(BENCH, -7.5, 7.5, -42.5, 42.5)

static func shelf_poly(at: Vector2) -> PackedVector2Array:
	return box(at, -6.5, 6.5, -14.5, 14.5)

static func divider_poly(at: Vector2) -> PackedVector2Array:
	return box(at, -14.0, 14.0, -1.0, 1.0)

## A box footprint about a place, in iso units.
static func box(at: Vector2, u0: float, u1: float, v0: float, v1: float) -> PackedVector2Array:
	return PackedVector2Array([at + iso(u0, v0), at + iso(u1, v0), at + iso(u1, v1), at + iso(u0, v1)])

static func inside(poly: PackedVector2Array, at: Vector2) -> bool:
	return Geometry2D.is_point_in_polygon(at, poly)
