extends RefCounted
## Z3L1 The Particle Lab (ADV-14, 20 December 2026, docs/plans/pixel-art/adv-14/z3l1/layout-plan.md): where the glass
## airlock stands, at the lab door on the plateau (height 120) by the exit. World ground units. A lattice step along a
## is (20, 10), along b is (-20, 10). Its places are those of ADV-06; the pump and the heat lamp are gone.
##   airlock  a glass room, centre AIRLOCK, a -HALF_A to HALF_A, b -HALF_B to HALF_B, 48 high. Its outer door, always
##            open, is in the face at b = +HALF_B (facing south-west, toward the player). The inner doorway, the lab
##            door, is in the face at b = -HALF_B; the ice block fills it.
##   speaker  Aster's speaker on a post south of the door.
##   log      Aster's log on a lectern beside the worktop below the slope (the clue).
## The airlock sheets share one frame whose pivot is the airlock's middle on the ground (build_zone3_airlock.lua).
## Read by airlock_works.gd, vanishing_ice_lab_world.gd, the tools and the art (as numbers).

const AIRLOCK := Vector2(14495, 3310)
const HALF_A := 1.5
const HALF_B := 1.0

static func lat(a: float, b: float) -> Vector2:
	return Vector2((a - b) * 20.0, (a + b) * 10.0)

## Places of the things, the checkpoints and the story, in world units.
static var PLACES := {
	"airlock": AIRLOCK,
	"door": AIRLOCK + lat(0.0, HALF_B),
	"ice": AIRLOCK + lat(0.0, -0.65),
	"tray": AIRLOCK,
	"speaker": Vector2(14470, 3392),
	"log": Vector2(14532, 3905),
	"aster": AIRLOCK + lat(0.0, HALF_B + 0.25),
	"C1": Vector2(14495, 3430),
	"exit": Vector2(14495, 3261),
}

## Where the explorer stands: at the open door, looking in at the ice (the board opens here), and at the speaker.
static var STANDS := {
	"door": AIRLOCK + lat(0.0, 2.0),
	"speaker": Vector2(14470, 3410),
}

## The airlock's footprint.
static func airlock_poly() -> PackedVector2Array:
	return diamond(AIRLOCK, HALF_A + 0.05, HALF_B + 0.05)

## A diamond footprint about a place, half sizes in lattice units.
static func diamond(at: Vector2, ha: float, hb: float) -> PackedVector2Array:
	return PackedVector2Array([at + lat(-ha, -hb), at + lat(ha, -hb), at + lat(ha, hb), at + lat(-ha, hb)])

static func inside(poly: PackedVector2Array, at: Vector2) -> bool:
	return Geometry2D.is_point_in_polygon(at, poly)
