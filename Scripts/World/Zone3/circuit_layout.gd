extends RefCounted
## Z3L4 The Reversible Circuit (ADV-06, 11 December 2026, docs/plans/pixel-art/adv-06/z3l4/layout-plan.md; ADV-14, 21
## December 2026, docs/plans/pixel-art/adv-14/z3l4/report.md, without the pumps, lamps and cold store): where the
## glass gallery stands, on the plateau (height 140) on the way from C0 to the exit. World ground units.
## The art's iso units: u runs up-right, v up-left; a step of u or v is one unit across and half a unit up the screen.
## iso(u, v) turns them into a world offset from GALLERY, the gallery's middle on the ground. Every edge runs along u or v.
##   gallery   u -80 to 80, v -45 to 45. The plan's picture had the gallery the other way round; it is turned here so
##             that both end walls face down-left, as the Frostprint wall does, and the light door's art serves them.
##   wall A    the gallery's down-left end, u -83 to -77. Its lit face (u -83) faces out, toward the arriving player.
##             Four pieces of 16.5 (v 12 to 45 and -45 to -12) and door A between them (v -12 to 12). Window A is in the
##             piece at v -20.25, its thermometer on the piece at v -36.75. The ice jar stands in front of it, outside:
##             the pipe builder is opened there (ADV-14).
##   wall B    the up-right end, u 77 to 83, the same. Its lit face (u 77) faces into the gallery. Door B leads out to
##             the exit. Window B and its thermometer as A's.
##   glass     the two long sides, v -45 (near, toward the viewer) and v 45 (far), u -77 to 77, eight panes each.
##   pipe      from the jar's lid, up, along v to window A's top; inside, from A along the near glass (v -41) to B.
## Read by circuit_assembly.gd, circuit_works.gd, reversible_frost_world.gd, the tools and the art (as numbers).

const GALLERY := Vector2(18250, 5800)
const HALF_U := 80.0
const HALF_V := 45.0
const TALL := 40.0
const GLASS_TALL := 30.0
const WINDOW_H := 20.0
const PIPE_H := 34.0
const PIECE := 8.25
## The middles of an end wall's four pieces, along v; the window is in WINDOW_V, the thermometer on THERMO_V.
const PIECES := [36.75, 20.25, -20.25, -36.75]
const WINDOW_V := -20.25
const THERMO_V := -36.75
## Glass panes along each long side: eight of 19.25, middles along u.
const PANE := 9.625
const PANES := [-67.375, -48.125, -28.875, -9.625, 9.625, 28.875, 48.125, 67.375]

static func iso(u: float, v: float) -> Vector2:
	return Vector2(u - v, -(u + v) * 0.5)

static func g(u: float, v: float) -> Vector2:
	return GALLERY + iso(u, v)

## The two end walls' middles on the ground.
static var WALL_A := g(-HALF_U, 0)
static var WALL_B := g(HALF_U, 0)

## Places of the things, the checkpoints and the story, in world units.
static var PLACES := {
	"door_a": g(-HALF_U, 0),
	"door_b": g(HALF_U, 0),
	"window_a": g(-HALF_U - 3, WINDOW_V),
	"window_b": g(HALF_U - 3, WINDOW_V),
	"jar": g(-104, -66),
	"finn": g(62, 24),
	"aster": g(-132, 18),
	"note1": Vector2(18380, 4830),
	"note2": Vector2(18420, 5100),
	"note3": Vector2(18270, 5480),
	"C1": g(-150, -20),
	"C2": g(0, 0),
	"exit": Vector2(18503, 6134),
}

## The outer pipe, from the jar's lid to window A's top, and the inner pipe, from A along the near glass to B's top.
## Points in iso units (u, v, h) from GALLERY; the art draws the same lines.
const PIPE_OUT := [Vector3(-104, -66, 23), Vector3(-104, -66, PIPE_H), Vector3(-104, -20.25, PIPE_H), Vector3(-84, -20.25, PIPE_H), Vector3(-84, -20.25, 28)]
const PIPE_IN := [Vector3(-76, -20.25, 28), Vector3(-76, -20.25, PIPE_H), Vector3(-76, -41, PIPE_H), Vector3(76, -41, PIPE_H), Vector3(76, -20.25, PIPE_H), Vector3(76, -20.25, 28)]

## Where the explorer stands for the action: in front of a thing, never inside it.
static var STANDS := {
	"jar": g(-136, -66),
	"note1": Vector2(18380, 4850),
	"note2": Vector2(18420, 5120),
	"note3": Vector2(18270, 5500),
}

## The doors' slide (circuit_door idle_opening).
const SLIDE := 0.6

## A box footprint about a place, in iso units.
static func box(at: Vector2, u0: float, u1: float, v0: float, v1: float) -> PackedVector2Array:
	return PackedVector2Array([at + iso(u0, v0), at + iso(u1, v0), at + iso(u1, v1), at + iso(u0, v1)])

## The two pieces beside a door stop 7 short of their drawn edge on the door side: the explorer's foot box (20 by 22,
## square to the screen) reaches 16 either way in v as it passes a wall that runs on the diagonal, and the doorway is drawn 24 wide.
const DOOR_EASE := 7.0
static func piece_poly(wall: Vector2, v: float) -> PackedVector2Array:
	var v0 := v - PIECE
	var v1 := v + PIECE
	if absf(v0) < 13.0: v0 += DOOR_EASE
	if absf(v1) < 13.0: v1 -= DOOR_EASE
	return box(wall, -3.0, 3.0, v0, v1)

static func door_poly(wall: Vector2) -> PackedVector2Array:
	return box(wall, -3.0, 3.0, -12.0, 12.0)

static func pane_poly(side: float, u: float) -> PackedVector2Array:
	return box(GALLERY + iso(u, side), -PANE, PANE, -1.5, 1.5)

static func inside(poly: PackedVector2Array, at: Vector2) -> bool:
	return Geometry2D.is_point_in_polygon(at, poly)

## Inside the gallery's glass and walls.
static func in_gallery(at: Vector2) -> bool:
	return inside(box(GALLERY, -77.0, 77.0, -43.5, 43.5), at)
