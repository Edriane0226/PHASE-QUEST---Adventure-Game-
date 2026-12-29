extends RefCounted
## Z3L5 The Four-Change Observatory (ADV-06, 11 December 2026, docs/plans/pixel-art/adv-06/z3l5/layout-plan.md; ADV-14,
## 21 December 2026, docs/plans/pixel-art/adv-14/z3l5/report.md, without the pump and the cover): where Finn's
## observatory stands, on the knoll's flat top (height 220), about 1,100 south of the arrival. World ground units.
## The art's iso units: u runs up-right, v up-left; a step of u or v is one unit across and half a unit up the screen.
## g(u, v) is a place on the knoll, from K, the middle of its top. d(u, v) is a place in the observatory, from DOME, the
## middle of its round floor. PX-31 (28 December 2026) made the room and everything in it larger.
##   the dome      a round room of radius 60, drawn cut away (dome_room, dome_front): its back half stands to 27 under the
##                 shell, the front half is a low wall (9). The doorway is at the front, toward the viewer, 41 degrees
##                 wide. The wall is solid all round except there.
##   the pier      the telescope's pier, at d(0, 14). The mirror is at the parked tube's lower end, 27 down-left of it.
##   the crank     the wheel that slides the slit's shutters, on the floor at d(14, -44).
##   Finn's corner on the knoll's south-east end, in the open: his desk, Finn behind it, the wall chart.
## Read by dome_assembly.gd, dome_works.gd, observatory_world.gd, the tools and the art (as numbers).

const K := Vector2(16500, 6980)
const R := 60.0
const WALL := 27.0
const LOW := 9.0
const DOOR := 5.0 * PI / 4.0
## The doorway's half width round the wall, in radians: 40 degrees in all, about 43 units, as the art draws it.
const DOOR_HALF := 0.36
const MIRROR_U := -27.0
const MIRROR_H := 40.0

static func iso(u: float, v: float) -> Vector2:
	return Vector2(u - v, -(u + v) * 0.5)

static func g(u: float, v: float) -> Vector2:
	return K + iso(u, v)

static var DOME := g(17, 75)

static func d(u: float, v: float) -> Vector2:
	return DOME + iso(u, v)

## Places of the things, the checkpoints and the story, in world units.
static var PLACES := {
	"dome": DOME,
	"pier": d(0, 14),
	"mirror": d(MIRROR_U, 14),
	"crank": d(14, -44),
	"doorway": d(-42, -42),
	"desk": g(-10, -50),
	"chart": g(48, -72),
	"finn": g(34, -42),
	"aster": g(-13, -15),
	"page1": Vector2(16620, 6170),
	"page2": Vector2(16560, 6400),
	"page3": Vector2(16500, 6630),
	"C1": Vector2(16320, 6490),
	"C2": Vector2(15810.85, 6314.63),
	"exit": Vector2(16400, 5698),
}

## Where the explorer stands for Hand: in front of a thing, never inside it.
static var STANDS := {
	"mirror": d(-20, -20),
	"desk": g(-46, -48),
	"chart": g(22, -76),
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
	return box(PLACES.pier, -30, 12, -14, 14)

static func crank_poly() -> PackedVector2Array:
	return box(PLACES.crank, -7, 7, -9, 9)

static func desk_poly() -> PackedVector2Array:
	return box(PLACES.desk, -19, 19, -11, 11)

static func chart_poly() -> PackedVector2Array:
	return box(PLACES.chart, -3, 9, -20, 20)

## Inside the round wall.
static func in_dome(at: Vector2) -> bool:
	var local := at - DOME
	# Back from screen to iso units: u - v = x, u + v = -2y.
	var u := (local.x - 2.0 * local.y) * 0.5
	var v := (-local.x - 2.0 * local.y) * 0.5
	return u * u + v * v < (R - 1) * (R - 1)
