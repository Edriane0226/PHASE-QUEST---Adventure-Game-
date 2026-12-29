extends RefCounted
## Z3L1 The Particle Lab (ADV-14, 20 December 2026, docs/plans/pixel-art/adv-14/z3l1/layout-plan.md; PX-31, 28 December
## 2026: the glass room is now one large doorway): where the airlock's door stands, on the plateau (height 120) by the
## exit. World ground units. A step along u is (1, 0.5), down right along the wall; along v it is (-1, 0.5), down left,
## out of the door toward the player. uv(u, v) is a place from the doorway's middle on the ground.
##   door     the wall runs along u: a piece of 18 at each end, posts at u 26 to 31, the doorway between them. The block
##            of ice fills it and is solid; once it has melted the doorway can be walked through, on to the exit.
##   drain    the grating in the floor before the door, v 10 to 24. It is walked on.
##   speaker  Aster's speaker on a stand to the right of the door.
##   log      Aster's log on a lectern beside the worktop below the slope (the clue).
## Read by airlock_works.gd, vanishing_ice_lab_world.gd, the tools and the art (as numbers).

const AIRLOCK := Vector2(14495, 3310)
const POST := 31.0
const WALLS := [-40.0, 40.0]

static func uv(u: float, v: float) -> Vector2:
	return Vector2(u - v, (u + v) * 0.5)

## Places of the things, the checkpoints and the story, in world units.
static var PLACES := {
	"airlock": AIRLOCK,
	"ice": AIRLOCK,
	"speaker": AIRLOCK + uv(52, 14),
	"log": Vector2(14532, 3905),
	"aster": AIRLOCK + uv(-46, 24),
	"C1": Vector2(14495, 3430),
	"exit": Vector2(14495, 3261),
}

## Where the explorer stands: before the ice, beside it on the screen (the board opens here), and at the speaker.
static var STANDS := {
	"door": AIRLOCK + uv(0, 52),
	"speaker": AIRLOCK + uv(52, 42),
}

static func box(at: Vector2, u0: float, u1: float, v0: float, v1: float) -> PackedVector2Array:
	return PackedVector2Array([at + uv(u0, v0), at + uv(u1, v0), at + uv(u1, v1), at + uv(u0, v1)])

static func wall_poly(u: float) -> PackedVector2Array:
	return box(AIRLOCK, u - 9.0, u + 9.0, -4.0, 4.0)

## The doorway's two posts, side -1 (left) and 1 (right).
static func post_poly(side: float) -> PackedVector2Array:
	return box(AIRLOCK, minf(26.0 * side, POST * side), maxf(26.0 * side, POST * side), -7.0, 7.0)

## The doorway, while the ice fills it.
static func ice_poly() -> PackedVector2Array:
	return box(AIRLOCK, -26.0, 26.0, -7.0, 10.0)

static func inside(poly: PackedVector2Array, at: Vector2) -> bool:
	return Geometry2D.is_point_in_polygon(at, poly)
