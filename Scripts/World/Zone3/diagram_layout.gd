extends RefCounted
## Z3L3 The Diagram Door (ADV-14, 21 December 2026, docs/plans/pixel-art/adv-14/z3l3/report.md): where the light door
## stands, on the plateau (height 140) in front of the exit. World ground units. The wall, the door and the places are
## those of ADV-06; the frost window, the kettle, the cloth and the thermometer are gone.
## The art's iso units: u runs up-right, v up-left; a step of u or v is one unit across and half a unit up the screen.
## iso(u, v) turns them into a world offset. Every long edge here runs along u or v (D25).
##   wall      the lab wall, middle DOOR, u -3 to 3, v -45 to 45, TALL high; its lit face (u = -3) faces down-left,
##             toward the player, and the exit lies behind it. Four pieces of 16.5 (v 12 to 45 and -45 to -12), each
##             drawn and sorted on its own, and the doorway between them (v -12 to 12) with the door panel in it.
##   door      the panel, with the change-of-state diagram in lamps on its dark glass, middle GLASS_H up.
##   lamp      the ice lamp on its stand, right of the door, iso(-14, -36) from DOOR; its beam goes to the glass.
##   diagrams  Finn's crossed-out diagrams: three pinned on the wall left of the door (v +21 to +43), and three on the
##             ground on the way from the beacon.
## The wall's pieces, the door and the pinned diagrams share one frame whose pivot is DOOR on the ground
## (build_zone3_frost.lua, build_zone3_diagram.lua); the lamp has its own.
## Read by diagram_works.gd, frostprint_world.gd, the tools and the art (as numbers).

const DOOR := Vector2(18055, 3755)
const TALL := 40.0
const GLASS_H := 20.0
const PIECE := 8.25

static func iso(u: float, v: float) -> Vector2:
	return Vector2(u - v, -(u + v) * 0.5)

## The middles of the wall's four pieces, along v.
const PIECES := [36.75, 20.25, -20.25, -36.75]

## Places of the things, the checkpoint and the story, in world units.
static var PLACES := {
	"door": DOOR,
	"lamp": DOOR + iso(-14, -36),
	"diagrams": DOOR + iso(-3, 32),
	"trail1": Vector2(17640, 3300),
	"trail2": Vector2(17760, 3440),
	"trail3": Vector2(17880, 3580),
	"aster": Vector2(17970, 3772),
	"C1": Vector2(17990, 3850),
	"exit": Vector2(18045, 3720),
}

## Where the explorer stands: in front of the door's lit face.
static var STANDS := {"door": DOOR + iso(-30, 0)}

static func piece_poly(v: float) -> PackedVector2Array:
	return box(DOOR, -3.0, 3.0, v - PIECE, v + PIECE)

static func door_poly() -> PackedVector2Array:
	return box(DOOR, -3.0, 3.0, -12.0, 12.0)

static func lamp_poly() -> PackedVector2Array:
	return box(PLACES.lamp, -4.5, 4.5, -4.5, 4.5)

## A box footprint about a place, in iso units.
static func box(at: Vector2, u0: float, u1: float, v0: float, v1: float) -> PackedVector2Array:
	return PackedVector2Array([at + iso(u0, v0), at + iso(u1, v0), at + iso(u1, v1), at + iso(u0, v1)])

static func inside(poly: PackedVector2Array, at: Vector2) -> bool:
	return Geometry2D.is_point_in_polygon(at, poly)
