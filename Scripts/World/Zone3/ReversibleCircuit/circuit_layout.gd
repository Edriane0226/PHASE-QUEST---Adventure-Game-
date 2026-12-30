class_name CircuitLayout
extends RefCounted
## Z3L4 The Reversible Circuit: where the glass gallery stands, on the plateau (height 140) on the way from C0 to the
## exit. World ground units. The art's iso units: u runs up-right, v up-left; a step of u or v is one unit across and
## half a unit up the screen. iso(u, v) turns them into a world offset from GALLERY, the gallery's middle on the
## ground. Every edge runs along u or v. It is short and wide, with large windows, so that both windows are seen from
## the jar. gallery   u -51.5 to 51.5, v -66 to 66. Both end walls face down-left, toward the arriving player. wall A 
##   the gallery's down-left end. From v 66: two plain pieces of 18, door A between its posts (v -31 to 31), and 36 of
## wall with window A (its middle at v -48). wall B    the up-right end, the same. Door B leads out to the exit. glass
##     the two long sides, five panes of 19 each, at v 63 (far) and v -63 (near, low, the pipe along its foot). jar   
##    outside, straight before window A, with a rack for the pipe between them: the pipe builder is opened there. pipe
##      jar to window A (room 1); from its foot round the wall's end and half way along the glass (room 2); up wall
## B's end and into window B's top (room 3). Read by circuit_assembly.gd, circuit_works.gd, reversible_frost_world.gd,
## the tools and the art (as numbers).

const GALLERY := Vector2(18250, 5800)
const HALF_U := 51.5
const HALF_V := 66.0
const TALL := 56.0
const PIECE := 9.0
const POST := 31.0

## The middles along v: an end wall's plain pieces, and its piece with the window.
const PIECES := [57.0, 39.0]
const WINDOW_V := -48.0

## Glass panes along each long side: middles along u, from wall A.
const PANE := 9.5
const PANES := [-38.0, -19.0, 0.0, 19.0, 38.0]
const GLASS_V := 63.0

## The cold store is joined to the far glass (Rooms/lab_rooms.gd). Two far panes are left out: the way into it.
const ROOM := "Z3L4"
const DOORWAY := [-19.0, 0.0]

## What stands in the cold store and is walked round, as u0, u1, v0, v1 in the room's own steps: u down right, v down
## left. The two ice shelves and the empty stand of the cartridge.
const FURNITURE := {
	"shelf_l": [-46.0, -34.0, -30.0, 18.0],
	"shelf_b": [-12.0, 40.0, -48.0, -36.0],
	"stand": [1.0, 15.0, -5.0, 9.0],
}

## The two end walls' middles on the ground.
static var WALL_A := g(-HALF_U, 0)
static var WALL_B := g(HALF_U, 0)

## Places of the things, the checkpoints and the story, in world units.
static var PLACES := {
	"door_a": g(-HALF_U, 0),
	"door_b": g(HALF_U, 0),
	"window_a": g(-HALF_U - 4, WINDOW_V),
	"window_b": g(HALF_U - 4, WINDOW_V),
	"jar": g(-100, -48),
	"finn": g(28, 44),
	"aster": g(-189, -9),
	"note1": Vector2(18380, 4830),
	"note2": Vector2(18420, 5100),
	"note3": Vector2(18270, 5480),
	"C1": g(-150, -20),
	"C2": g(0, 0),
	"exit": Vector2(18503, 6134),
}

## Where the explorer stands for the action: in front of a thing, never inside it.
static var STANDS := {
	"jar": g(-138, -48),
	"note1": Vector2(18380, 4850),
	"note2": Vector2(18420, 5120),
	"note3": Vector2(18270, 5500),
}

## The doors' slide (circuit_leaves idle_opening: three frames of 200 ms).
const SLIDE := 0.6

static func iso(u: float, v: float) -> Vector2:
	return Vector2(u - v, -(u + v) * 0.5)

static func g(u: float, v: float) -> Vector2:
	return GALLERY + iso(u, v)

## A box footprint about a place, in iso units.
static func box(at: Vector2, u0: float, u1: float, v0: float, v1: float) -> PackedVector2Array:
	return PackedVector2Array([at + iso(u0, v0), at + iso(u1, v0), at + iso(u1, v1), at + iso(u0, v1)])

static func piece_poly(wall: Vector2, v: float) -> PackedVector2Array:
	return box(wall, -4.0, 4.0, v - PIECE, v + PIECE)

## The piece with the window, with the pipe before it and round its end.
static func window_poly(wall: Vector2) -> PackedVector2Array:
	return box(wall, -10.0, 4.0, -73.0, -POST)

static func door_poly(wall: Vector2) -> PackedVector2Array:
	return box(wall, -4.0, 4.0, -26.0, 26.0)

## A door's two posts, side -1 (right) and 1 (left).
static func post_poly(wall: Vector2, side: float) -> PackedVector2Array:
	return box(wall, -5.0, 5.0, minf(26.0 * side, POST * side), maxf(26.0 * side, POST * side))

## A pane; the near ones with the pipe's rack along their foot.
static func pane_poly(side: float, u: float) -> PackedVector2Array:
	return box(GALLERY + iso(u, side), -PANE, PANE, -2.0 if side > 0 else -10.0, 2.0)

## The rack that carries the pipe from the jar to window A.
static func rack_poly() -> PackedVector2Array:
	return box(PLACES.jar, 13.0, 40.0, -5.0, 5.0)

static func inside(poly: PackedVector2Array, at: Vector2) -> bool:
	return Geometry2D.is_point_in_polygon(at, poly)

## Inside the gallery's glass and walls.
static func in_gallery(at: Vector2) -> bool:
	return inside(box(GALLERY, -47.0, 47.0, -61.0, 61.0), at)

## Whether a far or near pane is there: side is GLASS_V (far) or -GLASS_V (near).
static func has_pane(side: float, u: float) -> bool:
	return side < 0 or not DOORWAY.has(u)
