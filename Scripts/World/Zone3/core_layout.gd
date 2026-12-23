extends RefCounted
## Z3L6 Phaseworks Core (ADV-06, 11 December 2026, docs/plans/pixel-art/adv-06/z3l6/layout-plan.md; ADV-14, 21 December
## 2026, adv-14/z3l6/report.md: the water wheel, no carrying, no timings but the start): where the Core
## stands, on the raised dais at the north end of the level (height 180), beside Finn's post, about 900 north of the
## arrival. World ground units.
## The art's iso units: u runs up-right, v up-left; a step of u or v is one unit across and half a unit up the screen.
## g(u, v) is a place on the dais, from D, its middle. c(u, v) is a place from CORE, the Core's middle (D's (40, 40)).
##   the Core      a brass drum of radius 36 on a stone plinth of radius 44 (phaseworks_core), the sun lamp on its cap
##                 (core_sun_lamp), the cradle on its front, toward the viewer (core_cradle).
##   the cartridge on its cold stand at the front left of the dais (frost_cartridge, cartridge_stand).
##   the cable     from C0 straight up the screen to the plinth's front (core_cable, a piece every 64).
## Read by core_assembly.gd, core_works.gd, phaseworks_core_world.gd, the tools and the art (as numbers).

const D := Vector2(16700, 4000)
const R := 36.0
const PLINTH := 44.0
## The cradle's middle, out from the Core's middle toward the viewer, and the cartridge's height in it.
const CRADLE_OUT := 41.0
const STAND_TALL := 12.0

static func iso(u: float, v: float) -> Vector2:
	return Vector2(u - v, -(u + v) * 0.5)

static func g(u: float, v: float) -> Vector2:
	return D + iso(u, v)

static var CORE := g(40, 40)

static func c(u: float, v: float) -> Vector2:
	return CORE + iso(u, v)

## Out from the Core's middle toward the viewer (angle 5/4 pi): u and v both fall.
static func front(out: float) -> Vector2:
	return c(-out * 0.7071, -out * 0.7071)

## Places of the things, the checkpoints and the story, in world units.
static var PLACES := {
	"core": CORE,
	"cradle": front(CRADLE_OUT),
	"stand": g(-40, 30),
	"finn": g(30, -5),
	"aster": g(10, -60),
	"foot": Vector2(16700, 4180),
	"C0": Vector2(16699.45, 4951.38),
	"C1": Vector2(17105, 4775),
	"C2": Vector2(17168.24, 4571.05),
	"C3": Vector2(17275, 4845),
}

## Where the explorer stands for an action: in front of a thing, never inside it.
static var STANDS := {
	"cartridge": g(-60, 10),
	"cradle": front(78),
	"finn": g(10, -25),
}

## Where the Lens and the beams aim: the cartridge on its stand, and the lamp on the Core (its ground point is the Core's
## middle).
static var AIMS := {
	"cartridge": PLACES.stand,
	"lamp": CORE,
}

## The cable's pieces, 64 long, from C0 up to the plinth's front.
static func cable_pieces() -> Array:
	var result: Array = []
	var y := 4950.0
	var end: float = front(PLINTH + 4).y
	while y - 32 > end:
		result.append(Vector2(16700, y - 32))
		y -= 64
	return result

## The Core starting, in seconds: the tour holds on it this long, and the cable lights in its first half.
const START := 2.0
## The air dims this much at most (core_works.gd). Nothing in the level dims it now (ADV-14).
const DIM_ALPHA := 0.22

## The Core's foot, as a ground polygon (the plinth), and the other blockers.
static func plinth_poly() -> PackedVector2Array:
	var points := PackedVector2Array()
	for k in 24:
		var t := k * TAU / 24
		points.append(c(cos(t) * PLINTH, sin(t) * PLINTH))
	return points

static func box(at: Vector2, u0: float, u1: float, v0: float, v1: float) -> PackedVector2Array:
	return PackedVector2Array([at + iso(u0, v0), at + iso(u1, v0), at + iso(u1, v1), at + iso(u0, v1)])

static func cradle_poly() -> PackedVector2Array:
	var out := front(CRADLE_OUT + 4)
	return box(out, -5, 5, -5, 5)

static func stand_poly() -> PackedVector2Array:
	return box(PLACES.stand, -6, 6, -6, 6)

## The tour of set piece 8: each land's water moving again, one of the four changes at each stop, with its heat (the
## caption's arrow, core_works.gd). Ground places in the other levels.
static var TOUR := [
	{"id":"gardens", "at":Vector2(3300, 2018), "heat":"in", "caption":"Melting. Heat in: snow melts into streams."},
	{"id":"landing", "at":Vector2(8520, 6086), "heat":"in", "caption":"Evaporation. Heat in: the streams rise as vapor in the sun."},
	{"id":"skybridge", "at":Vector2(13578, 5334), "heat":"out", "caption":"Condensation. Heat out: vapor gathers into clouds, and it rains."},
	{"id":"observatory", "at":Vector2(16445, 6953), "heat":"out", "caption":"Freezing. Heat out: on the cold knoll, the rain sets into ice."},
]
