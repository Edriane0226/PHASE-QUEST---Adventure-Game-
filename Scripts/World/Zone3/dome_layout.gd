extends RefCounted
## Z3L5 The Four-Change Observatory (ADV-06, 11 December 2026, docs/plans/pixel-art/adv-06/z3l5/layout-plan.md; ADV-14,
## 21 December 2026, docs/plans/pixel-art/adv-14/z3l5/report.md, without the pump and the cover): where Finn's
## observatory stands, on the knoll's flat top (height 220), about 1,100 south of the arrival. World ground units.
## The art's iso units: u runs up-right, v up-left; a step of u or v is one unit across and half a unit up the screen.
## g(u, v) is a place on the knoll, from K, the middle of its top. d(u, v) is a place in the observatory, from DOME, the
## middle of its round floor (K's (0, 55)).
##   the dome      a round room of radius 45, drawn cut away (observatory_dome): its back half stands to 22 under the
##                 shell, the front half is a low wall (8). The doorway is at the front, toward the viewer, 40 degrees
##                 wide. The wall is solid all round except there.
##   the pier      the telescope's pier, at d(-6, 12). The mirror is at the parked tube's lower end, at the pier's u -7.
##   the crank     on the floor by the front wall, at d(12, -34).
##   the gutter    round the dome's foot, to the downpipe on the left (angle 3/4 pi) and the drain at d(-45, 45).
##   Finn's corner on the knoll's south-east end, in the open: his desk, Finn behind it, the wall chart.
## Read by dome_assembly.gd, dome_works.gd, observatory_world.gd, the tools and the art (as numbers).

const K := Vector2(16500, 6980)
const R := 45.0
const WALL := 22.0
const LOW := 8.0
const DOOR := 5.0 * PI / 4.0
## The doorway's half width round the wall, in radians: 40 degrees in all, about 32 units, as the art draws it.
const DOOR_HALF := 0.36
const MIRROR_U := -7.0
const MIRROR_H := 21.0

static func iso(u: float, v: float) -> Vector2:
	return Vector2(u - v, -(u + v) * 0.5)

static func g(u: float, v: float) -> Vector2:
	return K + iso(u, v)

static var DOME := g(0, 55)

static func d(u: float, v: float) -> Vector2:
	return DOME + iso(u, v)

## Places of the things, the checkpoints and the story, in world units.
static var PLACES := {
	"dome": DOME,
	"pier": d(-6, 12),
	"mirror": d(-6 + MIRROR_U, 12),
	"crank": d(12, -34),
	"drain": d(-45, 45),
	"doorway": d(-32, -32),
	"desk": g(-10, -50),
	"chart": g(35, -60),
	"finn": g(10, -35),
	"aster": g(-5, -5),
	"page1": Vector2(16620, 6170),
	"page2": Vector2(16560, 6400),
	"page3": Vector2(16500, 6630),
	"C1": Vector2(16320, 6490),
	"C2": Vector2(15810.85, 6314.63),
	"exit": Vector2(16400, 5698),
}

## Where the explorer stands for Hand: in front of a thing, never inside it. "mirror" is the cover's stand.
static var STANDS := {
	"mirror": d(-18, -10),
	"crank": d(4, -22),
	"desk": g(-38, -45),
	"chart": g(20, -78),
	"page1": PLACES.page1,
	"page2": PLACES.page2,
	"page3": PLACES.page3,
}

## Seconds: the slit sliding open after the snow is gone, and the telescope rising after the Solve.
const CRANK := 2.0
const RISE := 1.0

## A box footprint about a place, in iso units.
static func box(at: Vector2, u0: float, u1: float, v0: float, v1: float) -> PackedVector2Array:
	return PackedVector2Array([at + iso(u0, v0), at + iso(u1, v0), at + iso(u1, v1), at + iso(u0, v1)])

static func _angle_off(a: float, b: float) -> float:
	return absf(wrapf(a - b, -PI, PI))

## The round wall in pieces of 5 degrees, 44 to 47 from the middle, leaving the doorway open.
static func wall_pieces() -> Array:
	var pieces: Array = []
	var step := deg_to_rad(5.0)
	for k in 72:
		var a0 := k * step
		var a1 := a0 + step
		if _angle_off((a0 + a1) * 0.5, DOOR) < DOOR_HALF: continue
		pieces.append(PackedVector2Array([
			d(cos(a0) * (R - 1), sin(a0) * (R - 1)), d(cos(a0) * (R + 2), sin(a0) * (R + 2)),
			d(cos(a1) * (R + 2), sin(a1) * (R + 2)), d(cos(a1) * (R - 1), sin(a1) * (R - 1))]))
	return pieces

static func pier_poly() -> PackedVector2Array:
	return box(PLACES.pier, -10, 5, -4, 4)

static func crank_poly() -> PackedVector2Array:
	return box(PLACES.crank, -3, 3, -3, 3)

static func desk_poly() -> PackedVector2Array:
	return box(PLACES.desk, -14, 14, -8, 8)

static func chart_poly() -> PackedVector2Array:
	return box(PLACES.chart, -6, 6, -3, 3)

## Inside the round wall.
static func in_dome(at: Vector2) -> bool:
	var local := at - DOME
	# Back from screen to iso units: u - v = x, u + v = -2y.
	var u := (local.x - 2.0 * local.y) * 0.5
	var v := (-local.x - 2.0 * local.y) * 0.5
	return u * u + v * v < (R - 1) * (R - 1)
