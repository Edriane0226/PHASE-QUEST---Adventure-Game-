class_name SortingLayout
extends RefCounted
## Z3L2 The Heat Ledger: where the sorting desk stands, on the plateau (height 120) about 300 north of C0. World
## ground units. The art's iso units: u runs up-right, v up-left; a step of u or v is one unit across and half a unit
## up the screen. iso(u, v) turns them into a world offset. Every long edge here runs along u or v. bench       the
## lab bench, centre BENCH, u -11 to 11, v -40 to 40. Its long lit face (u = -9) faces down-left, toward the player.
## On it: Aster's ledger in the middle with the loose sample cards round it, and the cold store's box with its old
## label at v +32. The room round them is in Rooms/lab_rooms.gd. shelves     "Heat out" at v +67 from the bench and "Heat in" at v -67, left and right as in the
## puzzle; each u -8 to 8, v -20 to 20, open toward u = -8, a sign and a lamp on top, SHELF_TALL high in all. Read by
## sorting_works.gd, sample_sorting_world.gd, the tools and the art (build_zone3_bigsort.lua, as numbers).

const BENCH := Vector2(15800, 2310)
const SHELF_TALL := 80.0
const ROOM := "Z3L2"

## What else stands in the room and is walked round (Rooms/lab_rooms.gd), as u0, u1, v0, v1 in the room's own steps:
## u down right, v down left. The doorway's two posts, the bookcase, the console, and the two boxes on the floor.
const FURNITURE := {
	"post_l": [24.0, 29.0, 85.0, 95.0],
	"post_r": [83.0, 88.0, 85.0, 95.0],
	"case": [-104.0, -93.0, -56.0, -14.0],
	"console": [80.0, 104.0, -64.0, -48.0],
	"box_l": [-78.0, -66.0, 68.0, 80.0],
	"box_r": [92.0, 102.0, 43.0, 53.0],
}

## Places of the things, the checkpoint and the story, in world units.
static var PLACES := {
	"bench": BENCH,
	"box": BENCH + iso(0, 32),
	"out": BENCH + iso(0, 67),
	"in": BENCH + iso(0, -67),
	"aster": BENCH + Vector2(-76, -10), # by the bench's left end, seen over the front wall from outside
	"C1": Vector2(15860, 2500),
	"exit": Vector2(16488, 2531),
}

## Where the explorer stands: in front of the bench's lit face, at the ledger.
static var STANDS := {"cards": BENCH + iso(-42, 0)}

static func iso(u: float, v: float) -> Vector2:
	return Vector2(u - v, -(u + v) * 0.5)

static func bench_poly() -> PackedVector2Array:
	return box(BENCH, -11.0, 11.0, -41.0, 41.0)

static func shelf_poly(at: Vector2) -> PackedVector2Array:
	return box(at, -8.5, 8.5, -20.5, 20.5)

## A box footprint about a place, in iso units.
static func box(at: Vector2, u0: float, u1: float, v0: float, v1: float) -> PackedVector2Array:
	return PackedVector2Array([at + iso(u0, v0), at + iso(u1, v0), at + iso(u1, v1), at + iso(u0, v1)])

static func inside(poly: PackedVector2Array, at: Vector2) -> bool:
	return Geometry2D.is_point_in_polygon(at, poly)
