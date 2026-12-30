class_name DiagramLayout
extends RefCounted
## Z3L3 The Diagram Door: where the light door stands, on the plateau (height 140) in front of the exit. World ground
## units.  The art's iso units: u runs up-right, v up-left; a step of u or v is one unit across and half a unit up the
## screen. iso(u, v) turns them into a world offset. Every long edge here runs along u or v. The set is large, so the
## player sees the diagram and what each room changed.
##   wall      the front wall of the cold passage (Rooms/lab_rooms.gd), middle DOOR; it faces down-left, toward the
##             player. The gate is in it (posts at v 26 to 31 either side), and the exit lies in the passage behind.
##   way       the passage's second door, in its right wall: shut until the light door opens, then the way on.
##   door      two halves in the gate, held by three bolts, one for each room; the diagram is a board over the gate.
##   lamp      the ice lamp, past the wall's right end; its beam goes to the eye on the gate's right post.
##   diagrams  Finn's crossed-out diagrams: three pinned on the wall left of the door (v +32 to +64), and three on the
##             ground on the way from the beacon.
## The gate, the door and the board share the pivot DOOR on the ground (build_zone3_bigdoor.lua); the rest have their own.
## Read by diagram_works.gd, frostprint_world.gd, the tools and the art (as numbers).

const DOOR := Vector2(18055, 3755)

## The gate with the board on it.
const TALL := 100.0

## Where the door is looked at and tapped.
const GLASS_H := 24.0
const POST := 31.0
const ROOM := "Z3L3"

## What stands in the passage and is walked round, as u0, u1, v0, v1 in the room's own steps: u down right, v down
## left. The second door's two posts, the bench under the coats, and the crates.
const FURNITURE := {
	"way_post_far": [79.0, 90.0, -89.0, -83.0],
	"way_post_near": [79.0, 90.0, -37.0, -31.0],
	"coats": [-76.0, -66.0, -78.0, -34.0],
	"crates": [-49.0, -9.0, -106.0, -87.0],
}

## The second door, while it is shut.
const WAY := [80.0, 88.0, -84.0, -36.0]

## Places of the things, the checkpoint and the story, in world units.
static var PLACES := {
	"door": DOOR,
	"lamp": DOOR + iso(-18, -84),
	"diagrams": DOOR + iso(-4, 48),
	"trail1": Vector2(17640, 3300),
	"trail2": Vector2(17760, 3440),
	"trail3": Vector2(17880, 3580),
	"aster": Vector2(17948, 3769),
	"C1": Vector2(17990, 3850),
	"exit": Vector2(18045, 3720),
}

## Where the explorer stands: far enough in front of the door to cover neither it nor the diagram.
static var STANDS := {"door": DOOR + iso(-52, 0)}

static func iso(u: float, v: float) -> Vector2:
	return Vector2(u - v, -(u + v) * 0.5)

static func door_poly() -> PackedVector2Array:
	return box(DOOR, -4.0, 4.0, -26.0, 26.0)

## The gate's two posts, side -1 (right) and 1 (left).
static func post_poly(side: float) -> PackedVector2Array:
	return box(DOOR, -5.0, 5.0, minf(26.0 * side, POST * side), maxf(26.0 * side, POST * side))

static func lamp_poly() -> PackedVector2Array:
	return box(PLACES.lamp, -8.0, 8.0, -13.0, 13.0)

## A box footprint about a place, in iso units.
static func box(at: Vector2, u0: float, u1: float, v0: float, v1: float) -> PackedVector2Array:
	return PackedVector2Array([at + iso(u0, v0), at + iso(u1, v0), at + iso(u1, v1), at + iso(u0, v1)])

static func inside(poly: PackedVector2Array, at: Vector2) -> bool:
	return Geometry2D.is_point_in_polygon(at, poly)
