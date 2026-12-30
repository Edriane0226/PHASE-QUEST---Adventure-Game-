class_name AirlockLayout
extends RefCounted
## Z3L1 The Particle Lab: where the airlock's door stands, on the plateau (height 120) by the exit. World ground
## units. A step along u is (1, 0.5), down right along the wall; along v it is (-1, 0.5), down left, out of the door
## toward the player. uv(u, v) is a place from the doorway's middle on the ground. door     the front wall of
## Aster's room runs along u (Rooms/lab_rooms.gd), with posts at u 26 to 31 and the doorway between them. The block of
## ice fills it and is solid; once it has melted the doorway can be walked through, into the room, where the exit is.
## way      the room's second door, in its back wall: shut until the ice is gone, then the way on to the next level. drain    the grating in the floor before the
## door, v 10 to 24. It is walked on. speaker  Aster's speaker on a stand to the right of the door. log      Aster's
## log on a lectern below the slope (the clue). Read by airlock_works.gd,
## vanishing_ice_lab_world.gd, the tools and the art (as numbers).

const AIRLOCK := Vector2(14495, 3310)
const POST := 31.0
const ROOM := "Z3L1"

## The things in Aster's room that are walked round, as u0, u1, v0, v1.
const FURNITURE := {
	"desk": [13.0, 69.0, -159.0, -137.0],
	"stool": [33.0, 45.0, -133.0, -121.0],
	"shelf": [77.0, 105.0, -166.0, -153.0],
	"bed": [-85.0, -59.0, -135.0, -83.0],
	"tins": [-83.0, -67.0, -73.0, -57.0],
	"bench_l": [-81.0, -37.0, -27.0, -9.0],
	"bench_r": [37.0, 89.0, -27.0, -9.0],
}

## Places of the things, the checkpoints and the story, in world units.
static var PLACES := {
	"airlock": AIRLOCK,
	"ice": AIRLOCK,
	"speaker": AIRLOCK + uv(52, 14),
	"log": Vector2(14532, 3905),
	"aster": AIRLOCK + uv(14, -108),
	"C1": Vector2(14495, 3430),
	"exit": Vector2(14495, 3261),
}

## Where the explorer stands: before the ice, beside it on the screen (the board opens here), and at the speaker.
static var STANDS := {
	"door": AIRLOCK + uv(0, 52),
	"speaker": AIRLOCK + uv(52, 42),
}

static func uv(u: float, v: float) -> Vector2:
	return Vector2(u - v, (u + v) * 0.5)

static func box(at: Vector2, u0: float, u1: float, v0: float, v1: float) -> PackedVector2Array:
	return PackedVector2Array([at + uv(u0, v0), at + uv(u1, v0), at + uv(u1, v1), at + uv(u0, v1)])

static func furniture_poly(id: String) -> PackedVector2Array:
	var at: Array = FURNITURE[id]
	return box(AIRLOCK, at[0], at[1], at[2], at[3])

## The room's second door, while it is shut.
static func way_poly() -> PackedVector2Array:
	return box(AIRLOCK, -56.0, -4.0, -174.0, -164.0)

## Its two posts, side 0 (left) and 1 (right).
static func way_post_poly(side: int) -> PackedVector2Array:
	return box(AIRLOCK, -57.0 if side == 0 else -9.0, -51.0 if side == 0 else -3.0, -174.0, -163.0)

## The doorway's two posts, side -1 (left) and 1 (right).
static func post_poly(side: float) -> PackedVector2Array:
	return box(AIRLOCK, minf(26.0 * side, POST * side), maxf(26.0 * side, POST * side), -7.0, 7.0)

## The doorway, while the ice fills it.
static func ice_poly() -> PackedVector2Array:
	return box(AIRLOCK, -26.0, 26.0, -7.0, 10.0)

static func inside(poly: PackedVector2Array, at: Vector2) -> bool:
	return Geometry2D.is_point_in_polygon(at, poly)
