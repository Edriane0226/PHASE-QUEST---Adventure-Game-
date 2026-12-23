extends RefCounted
## Z2L5 Steamworks Garden (ADV-05, 7 December 2026, docs/plans/pixel-art/adv-05/z2l5/layout-plan.md): where the steam
## yard stands, on the flat ground (height 40) between the beacon and the exit. World ground units. A lattice step
## along a is (20, 10), along b is (-20, 10).
##   boiler  an iron kettle on a brick firebox, centre BOILER, a and b -0.8 to 0.8. Its water glass and the firebox door
##           face the front (b +0.8).
##   tap     the garden tap, a standpipe with a hose into the boiler's side.
##   lift    the steam lift, a platform on a piston in a pit, centre LIFT, a and b -0.9 to 0.9. It rises from the yard
##           (RISE 0) to the gantry (RISE 60); half way is 30.
##   gantry  a wooden deck at the lift's top, beside it along b (b -3.9 to -0.9 from LIFT, a -1.4 to 1.4), with the
##           engine plan on a desk at its far end. Nothing else reaches it.
##   valve   the red wheel valve on the lift's exhaust pipe, with the vent stack above it.
##   coil    the cold coil in its tub of spring water, with the bucket and the return pipe back to the boiler.
## Read by steam_assembly.gd, steam_works.gd, steamworks_garden_world.gd, the art builder (as numbers) and the tools.

const BOILER := Vector2(12960, 7290)
const HALF_BOILER := 0.8
const LIFT_HALF := 0.9
const RISE := 60.0
const HALF_RISE := 30.0
const GANTRY_A := 1.4
const GANTRY_B := [-3.9, -0.9]

static func lat(a: float, b: float) -> Vector2:
	return Vector2((a - b) * 20.0, (a + b) * 10.0)

static var LIFT := BOILER + lat(0.6, -4.4)
static var TAP := BOILER + lat(0, 3.2)
static var VALVE := LIFT + lat(2.4, 0.6)
static var COIL := LIFT + lat(4.2, -0.4)

## Places of the things, the checkpoints, the exit and the story, in world units.
static var PLACES := {
	"boiler": BOILER,
	"firebox": BOILER + lat(0.2, 0.9),
	"tap": TAP,
	"lift": LIFT,
	"gantry": LIFT + lat(0, -2.4),
	"desk": LIFT + lat(0, -3.3),
	"valve": VALVE,
	"coil": COIL,
	"finn": BOILER + lat(-1.2, 1.4),
	"coat": BOILER + lat(-2.6, 0.6),
	"C1": BOILER + lat(2.5, 2.5),
	"C2": VALVE + lat(0, 2.0),
	"exit": Vector2(13192, 7095),
}

## Where the explorer stands to use each thing: beside it, in front, never inside it.
static var STANDS := {
	"tap": TAP + lat(-0.3, 1.0),
	"firebox": BOILER + lat(0.3, 1.9),
	"valve": VALVE + lat(1.0, 0.6),
	"desk": LIFT + lat(0, -2.3),
	"finn": BOILER + lat(-1.7, 2.3),
	"exit": Vector2(13192, 7095),
}

## Seconds: the water boils this long after the fire catches (or the water comes back); the ride to half way, the
## stop there, the sinking back; the ride from bottom to top; the wait at a stop before a working lift moves again;
## the first drops in the coil after steam reaches it; how long Thermal keeps the coil's tub warm; how long a ride
## with the valve shut runs before Reed asks.
const BOIL_AFTER := 2.0
const HALF_SECONDS := 2.0
const HALF_STOP := 1.0
const SINK_SECONDS := 3.0
const TOP_SECONDS := 4.0
const STOP_WAIT := 0.6
const DRIP_AFTER := 1.0
const TUB_WARM := 8.0

## The lift's platform, as a polygon, a little inside its edges (the part a rider stands on).
static func platform_poly(inset := 0.0) -> PackedVector2Array:
	var h := LIFT_HALF - inset
	return PackedVector2Array([LIFT + lat(-h, -h), LIFT + lat(h, -h), LIFT + lat(h, h), LIFT + lat(-h, h)])

static func gantry_poly(inset := 0.0) -> PackedVector2Array:
	var a := GANTRY_A - inset
	var b0: float = GANTRY_B[0] + inset
	var b1: float = GANTRY_B[1]
	return PackedVector2Array([LIFT + lat(-a, b0), LIFT + lat(a, b0), LIFT + lat(a, b1), LIFT + lat(-a, b1)])

static func boiler_poly() -> PackedVector2Array:
	var h := HALF_BOILER + 0.05
	return PackedVector2Array([BOILER + lat(-h, -h), BOILER + lat(h, -h), BOILER + lat(h, h), BOILER + lat(-h, h)])

static func coil_poly() -> PackedVector2Array:
	var h := 0.75
	return PackedVector2Array([COIL + lat(-h, -h), COIL + lat(h, -h), COIL + lat(h, h), COIL + lat(-h, h)])

## A diamond footprint about a place, half sizes in lattice units.
static func diamond(at: Vector2, ha: float, hb: float) -> PackedVector2Array:
	return PackedVector2Array([at + lat(-ha, -hb), at + lat(ha, -hb), at + lat(ha, hb), at + lat(-ha, hb)])

static func inside(poly: PackedVector2Array, at: Vector2) -> bool:
	return Geometry2D.is_point_in_polygon(at, poly)
