extends RefCounted
## Z1L5 Snowbound Workshop (ADV-04, 6 December 2026, docs/plans/pixel-art/adv-04/z1l5/layout-plan.md): where the
## frozen-pipe puzzle stands, inside Finn's workshop. World ground units. Read by workshop_assembly.gd,
## workshop_pipeworks.gd, workshop_world.gd and the tools.
##
## The room is 8 by 8 cubes. Cube (u, v) counts from its top corner: u along the north-east wall, v along the
## north-west wall. One cube is (20, 10) on the ground along u and (-20, 10) along v. Its floor is 40 high.
const ROOM_TOP := Vector2(4240, 4980)
const ROOM_CUBES := 8.0
const FLOOR := 40.0
## The pipe runs along the inside of the north-east wall, 22 above the floor, from the wall hole by the tank (u 7.6)
## to its end at the tap (u 3.5).
const PIPE_HEIGHT := 22.0
const PIPE_FROM := 3.5
const PIPE_TO := 7.6
const WINDOWS := [Vector2(4290, 5005), Vector2(4350, 5035)]

static func room(u: float, v: float) -> Vector2:
	return ROOM_TOP + Vector2((u - v) * 20.0, (u + v) * 10.0)

## Each place: where its picture stands on the ground. "*_stand" is where the explorer stands to use it.
static var PLACES := {
	"pipe": room(5.55, 0.3),
	"pipe_target": room(5.5, 0.8),
	"tap": room(3.5, 0.3),
	# PX-31: the bigger barrel stands clear of the wall, with the old tap and the grate on either side of it.
	"barrel": room(3.5, 1.3),
	"grate": room(3.3, 2.6),
	"old_tap": room(4.9, 1.2),
	"bench": room(0.75, 4.0),
	"new_tap": room(0.8, 3.8),
	"stove": room(0.8, 6.2),
	"tank": room(7.5, -1.0),
	# To the left of the barrel, so the explorer does not hide the tap and what the water does.
	"tap_stand": room(2.15, 2.45),
	"bench_stand": room(1.5, 4.0),
	"door": room(8.0, 3.5),
	"C2": Vector2(4350, 5125),
	"explore1": Vector2(4060, 4900),
	"explore2": Vector2(4860, 5420),
	"explore3": Vector2(4560, 4460),
}

static func inside_room(at: Vector2) -> bool:
	var d := at - ROOM_TOP
	var u := (d.x / 20.0 + d.y / 10.0) * 0.5
	var v := (d.y / 10.0 - d.x / 20.0) * 0.5
	return u > 0 and v > 0 and u < ROOM_CUBES and v < ROOM_CUBES

## How far a ground point lies from the pipe's line, in ground units (used for the device's words).
static func pipe_distance(at: Vector2) -> float:
	var a := room(PIPE_FROM, 0.8)
	var b := room(PIPE_TO - 0.3, 0.8)
	return at.distance_to(Geometry2D.get_closest_point_to_segment(at, a, b))
