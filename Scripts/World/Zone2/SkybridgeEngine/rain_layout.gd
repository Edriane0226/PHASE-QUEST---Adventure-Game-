class_name RainLayout
extends RefCounted
## Z2L6 Skybridge Engine: where the rain tower stands, on the flat top of the hill (height 60) north of the beacon and
## Reed. World ground units. A lattice step along a is (20, 10), along b is (-20, 10).
##   tower   a stone chimney, centre TOWER, a and b -HALF to HALF, TALL high (low and wide, so the
##           fire at its foot and the cap on its top are in one view). Its fire mouth, with the copper pan of
##           water over the wood, is on the front face along a (b = +HALF), facing south-west. The cold cap, a metal
##           dish on four legs, stands on its open top.
##   hoist   a pulley at the top of the tower's other front face (a = +HALF), a rope and a hook down to the ground.
##   house   the ice house at the hill's north end: a small stone store with a straw roof, where the Vale keeps the
##           winter's snow. Its doorway is on its left front face, and its plank door stands open to the left.
##   snow    the straw in front of the ice house, the basket of snow standing on it.
##   board   the engine plan, pinned on a board beside the tower (the clue).
##   pools   three dry pools with cracked mud on the way to the exit. They fill in the rain and stay walkable.
## Read by rain_assembly.gd, rain_works.gd, skybridge_engine_world.gd, the art builder (as numbers) and the tools.

const TOWER := Vector2(13650, 5330)
const HALF := 1.25

## The tower's height in art pixels (world units) above its ground, and the cap's dish on top of it.
const TALL := 92.0
const CAP := 12.0
const HOUSE := Vector2(13485, 5100)
const SNOW := Vector2(13480, 5150)

## Places of the things, the checkpoints and the story, in world units.
static var PLACES := {
	"tower": TOWER,
	"mouth": TOWER + lat(0.0, HALF + 0.05),
	"hoist": TOWER + lat(HALF + 0.35, -0.6),
	"finn": TOWER + lat(2.4, 2.4),
	"board": TOWER + lat(-2.9, 1.2),
	"snow": SNOW,
	"house": HOUSE,
	"pool1": Vector2(13450, 5550),
	"pool2": Vector2(13900, 5600),
	"pool3": Vector2(14300, 5750),
	"C1": Vector2(13620, 5430),
	"C2": Vector2(13480, 5195),
	"exit": Vector2(14640, 5570),
}

## Where the explorer stands to use each thing: beside it, so that the explorer never hides it.
static var STANDS := {
	"fire": TOWER + lat(-0.45, 2.65),
	"hoist": TOWER + lat(2.7, 0.3),
	"snow": SNOW + Vector2(36, 8),
	"finn": TOWER + lat(3.5, 2.3),
}

## Seconds: the pan steams this long after the fire catches; the vapour then takes this long to reach the top; the
## basket rides up the hoist; the cloud grows and darkens before it rains; the pools fill; the rain falls before it
## stops and only a light cloud stays.
const STEAM_AFTER := 1.0
const RISE_SECONDS := 2.0
const HOIST_SECONDS := 3.0
const CLOUD_SECONDS := 4.0
const FILL_SECONDS := 6.0
const RAIN_SECONDS := 14.0

## Cryo held on the cap keeps it cold this long after the beam leaves it.
const CRYO_LINGER := 0.4

static func lat(a: float, b: float) -> Vector2:
	return Vector2((a - b) * 20.0, (a + b) * 10.0)

static func tower_poly() -> PackedVector2Array:
	return diamond(TOWER, HALF + 0.05, HALF + 0.05)

static func house_poly() -> PackedVector2Array:
	return diamond(HOUSE, 1.4, 1.3)

## The ice house's open door, standing out from the wall.
static func door_poly() -> PackedVector2Array:
	return PackedVector2Array([
		HOUSE + lat(-0.8, 1.35), HOUSE + lat(-0.75, 1.5), HOUSE + lat(-1.65, 2.15), HOUSE + lat(-1.75, 2.0)
	])

## A diamond footprint about a place, half sizes in lattice units.
static func diamond(at: Vector2, ha: float, hb: float) -> PackedVector2Array:
	return PackedVector2Array([at + lat(-ha, -hb), at + lat(ha, -hb), at + lat(ha, hb), at + lat(-ha, hb)])

static func inside(poly: PackedVector2Array, at: Vector2) -> bool:
	return Geometry2D.is_point_in_polygon(at, poly)
