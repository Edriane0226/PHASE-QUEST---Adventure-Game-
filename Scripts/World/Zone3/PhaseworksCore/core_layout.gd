class_name CoreLayout
extends RefCounted
## Z3L6 Phaseworks Core: where the Core stands, on the raised dais at the north end of the level (height 180), beside
## Finn's post, about 900 north of the arrival. World ground units. The art's iso units: u runs up-right, v up-left; a
## step of u or v is one unit across and half a unit up the screen. g(u, v) is a place on the dais, from D, its
## middle. c(u, v) is a place from CORE, the Core's middle (D's (40, 40)). the Core      a brass drum of radius 36 on
## a stone plinth of radius 44 (core_drum), the sun lamp on its cap (core_lamp), and on its front, toward the viewer,
## the water wheel with the cradle in its middle (core_wheel). the cartridge on its cold stand at the plinth's front
## left (ice_cartridge, cold_stand), a pipe joining the two. the cable     from the white cabinet by C0, round
## its side (core_cord_plug, core_cord_lead) and straight up the screen to the plinth's front (core_cord). Read by core_assembly.gd, core_works.gd, phaseworks_core_world.gd,
## the tools and the art (as numbers).

const D := Vector2(16700, 4000)
const R := 36.0
const PLINTH := 44.0

## The cradle's middle, out from the Core's middle toward the viewer, and the cartridge's height in it.
const CRADLE_OUT := 41.0
const STAND_TALL := 14.0

static var CORE := g(40, 40)

## The hall round the Core (core_hall.gd; the art's numbers in build_zone3_corehall.lua must match), in units from D: a
## diamond with its front corner cut straight across, facing the viewer, where the door is. The cable runs in through
## the doorway.
##   side   half its width          back, west, front   how far down the screen the back corner, the side corners and
##   face   half the straight front                     the front stand
##   door   half the doorway
const HALL := {"side": 220.0, "face": 80.0, "back": -100.0, "west": 10.0, "front": 80.0, "door": 26.0}

## The hall floor's height, and the middles of the pools of daylight from its windows (light_pass.gd), on the floor.
const HALL_FLOOR := 180.0
const HALL_LIGHTS := [Vector2(16590, 3985), Vector2(16810, 3985)]

## Places of the things, the checkpoints and the story, in world units.
static var PLACES := {
	"core": CORE,
	"cradle": front(CRADLE_OUT),
	"stand": g(-32, 28),
	"finn": g(47, -31),
	"aster": g(16, -88),
	"foot": Vector2(16700, 4180),
	"C0": Vector2(16699.45, 4951.38),
	"C1": Vector2(17105, 4775),
	"C2": Vector2(17168.24, 4571.05),
	"C3": Vector2(17275, 4845),
}

## Where the explorer stands for an action: beside or in front of a thing, never inside it or over what it shows.
static var STANDS := {
	"cartridge": g(-52, 40),
	"cradle": front(88),
	"finn": g(19, -47),
}

## Where the Lens and the beams aim: the cartridge on its stand, and the lamp on the Core (its ground point is the Core's
## middle).
static var AIMS := {
	"cartridge": PLACES.stand,
	"lamp": CORE,
}

## The Core starting, in seconds: the tour holds on it this long, and the cable lights in its first half.
const START := 2.0

## The air dims this much at most (core_works.gd). Nothing in the level dims it.
const DIM_ALPHA := 0.22

## The tour of set piece 8: each land's water moving again, one of the four changes at each stop, with its heat (the
## caption's arrow, core_works.gd). Ground places in the other levels.
static var TOUR := [
	{"id": "gardens", "at": Vector2(3300, 2018), "heat": "in", "caption": "Melting. Heat in: snow melts into streams."},
	{
		"id": "landing",
		"at": Vector2(8520, 6086),
		"heat": "in",
		"caption": "Evaporation. Heat in: the streams rise as vapor in the sun."
	},
	{
		"id": "skybridge",
		"at": Vector2(13578, 5334),
		"heat": "out",
		"caption": "Condensation. Heat out: vapor gathers into clouds, and it rains."
	},
	{
		"id": "observatory",
		"at": Vector2(16445, 6953),
		"heat": "out",
		"caption": "Freezing. Heat out: on the cold knoll, the rain sets into ice."
	},
]

static func iso(u: float, v: float) -> Vector2:
	return Vector2(u - v, -(u + v) * 0.5)

static func g(u: float, v: float) -> Vector2:
	return D + iso(u, v)

static func c(u: float, v: float) -> Vector2:
	return CORE + iso(u, v)

## Out from the Core's middle toward the viewer (angle 5/4 pi): u and v both fall.
static func front(out: float) -> Vector2:
	return c(-out * 0.7071, -out * 0.7071)

## The front walls' foot at x from the middle, down the screen from D.
static func hall_front_y(x: float) -> float:
	return HALL.front - maxf(0.0, absf(x) - HALL.face) * 0.5

## Inside the walls. slack widens the hall a little, for someone already in it.
static func inside_hall(at: Vector2, slack := 0.0) -> bool:
	var d := at - D
	return absf(d.x) < HALL.side and d.y > HALL.back + absf(d.x) * 0.5 - slack and d.y < hall_front_y(d.x) + slack

## The walls as ground polygons, 6 thick, with the doorway open.
static func hall_walls() -> Array:
	var back := Vector2(0, HALL.back)
	var west := Vector2(-HALL.side, HALL.west)
	var east := Vector2(HALL.side, HALL.west)
	var left := Vector2(-HALL.face, HALL.front)
	var right := Vector2(HALL.face, HALL.front)
	var result: Array = []
	for pair: Array in [
		[west, back],
		[back, east],
		[west, left],
		[right, east],
		[left, Vector2(-HALL.door, HALL.front)],
		[Vector2(HALL.door, HALL.front), right]
	]:
		var across: Vector2 = ((pair[1] - pair[0]) as Vector2).normalized().orthogonal() * 3.0
		result.append(
			PackedVector2Array(
				[D + pair[0] + across, D + pair[1] + across, D + pair[1] - across, D + pair[0] - across]
			)
		)
	return result

## The front corner of the white cabinet that feeds the cable, and how far up the screen the piece round it reaches.
const CABINET := Vector2(16700, 4827)
const LEAD := 133.0

## The cable's straight pieces, 64 long, from the piece round the cabinet up to the plinth's front. They are laid end to
## end as they are drawn: where the ground steps up a terrace, the cable hangs down the step and no gap opens.
## height gives the ground's height at a place.
static func cable_pieces(height: Callable) -> Array:
	var result: Array = []
	var end: float = front(PLINTH + 4).y - height.call(front(PLINTH + 4))
	var drawn: float = CABINET.y - height.call(CABINET + Vector2(0, 30)) - LEAD
	while drawn > end:
		var middle := drawn - 32
		# The ground place whose drawn height is the middle of the piece.
		var place := Vector2(16700, middle)
		for k in 4:
			place.y = middle + height.call(place)
		result.append({"at": Vector2(16700, place.y), "height": place.y - middle})
		drawn -= 64
	return result

## The Core's foot, as a ground polygon (the plinth), and the other blockers.
static func plinth_poly() -> PackedVector2Array:
	var points := PackedVector2Array()
	for k in 24:
		var t := k * TAU / 24
		points.append(c(cos(t) * PLINTH, sin(t) * PLINTH))
	return points

static func box(at: Vector2, u0: float, u1: float, v0: float, v1: float) -> PackedVector2Array:
	return PackedVector2Array([at + iso(u0, v0), at + iso(u1, v0), at + iso(u1, v1), at + iso(u0, v1)])

## The foot of the wheel, a little in front of the plinth.
static func cradle_poly() -> PackedVector2Array:
	return PackedVector2Array(
		[CORE + Vector2(-14, 24), CORE + Vector2(14, 24), CORE + Vector2(14, 36), CORE + Vector2(-14, 36)]
	)

static func stand_poly() -> PackedVector2Array:
	return box(PLACES.stand, -10, 10, -10, 10)
