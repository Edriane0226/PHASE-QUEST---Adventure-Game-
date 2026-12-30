class_name LabRooms
extends RefCounted
## The Laboratory's walled rooms: where each one stands and which openings its walls have. World ground units. A step
## along u is (1, 0.5), down right; along v it is (-1, 0.5), down left. "at" is the room's pivot, a place of its level's
## layout. The room is u0 to u1 and v0 to v1, measured to the middle of its walls. The near walls are the ones at v1
## (front) and u1 (right); the far ones are at u0 (left) and v0 (back). "gaps" are the openings, from and to along the
## wall. "open" names a wall that is not there: the cold store ends at the glass gallery's panes. The numbers must match ROOMS in tools/art/pixel_v1/build_zone3_rooms.lua. Read by lab_room.gd, the levels, and
## by the weather, the lamps, the footprints and the animals, which all stay out of the rooms.

const WALL_TALL := 56.0
const HALF := 4.0 ## Half a wall's thickness.

const ROOMS := {
	"Z3L1": {
		"name": "aster_room",
		"at": Vector2(14495, 3310),
		"height": 120.0,
		"u0": -90.0,
		"u1": 110.0,
		"v0": -170.0,
		"v1": 0.0,
		"split": 96,
		"gaps": {"front": [[-31.0, 31.0]], "back": [[-56.0, -4.0]]}
	},
	# Round the bench and the two shelves; an open doorway.
	"Z3L2": {
		"name": "ledger_room",
		"at": Vector2(15800, 2310),
		"height": 120.0,
		"u0": -110.0,
		"u1": 110.0,
		"v0": -70.0,
		"v1": 90.0,
		"split": 20,
		"gaps": {"front": [[24.0, 88.0]]}
	},
	# Behind the light door; the way on is the door in its right wall.
	"Z3L3": {
		"name": "cold_passage",
		"at": Vector2(18055, 3755),
		"height": 140.0,
		"u0": -80.0,
		"u1": 84.0,
		"v0": -110.0,
		"v1": 0.0,
		"split": 60,
		"gaps": {"front": [[-31.0, 31.0]], "right": [[-89.0, -31.0]]}
	},
	# On the glass gallery's far side, 120 up left of its middle.
	"Z3L4": {
		"name": "cold_store",
		"at": Vector2(18130, 5740),
		"height": 140.0,
		"u0": -50.0,
		"u1": 54.0,
		"v0": -52.0,
		"v1": 52.0,
		"split": 20,
		"gaps": {},
		"open": "right"
	},
}

## The baked ground has a worktop and a cabinet at each of its old stations. They stood out in the yard with no reason;
## the rooms have their own furniture, so the levels take these away.
static func yard_leftover(station: String) -> bool:
	return station.get_slice(".", 1) in ["C0", "C1", "C2"]

static func uv(u: float, v: float) -> Vector2:
	return Vector2(u - v, (u + v) * 0.5)

## A ground place as (u, v) from the room's pivot.
static func local(room: Dictionary, place: Vector2) -> Vector2:
	var d: Vector2 = place - room.at
	return Vector2(d.x * 0.5 + d.y, d.y - d.x * 0.5)

static func box(room: Dictionary, u0: float, u1: float, v0: float, v1: float) -> PackedVector2Array:
	var at: Vector2 = room.at
	return PackedVector2Array([at + uv(u0, v0), at + uv(u1, v0), at + uv(u1, v1), at + uv(u0, v1)])

## Whether a ground place lies inside a level's room. slack widens the room, for keeping things away from its walls.
static func inside(id: String, place: Vector2, slack := 0.0) -> bool:
	return ROOMS.has(id) and holds(ROOMS[id], place, slack)

static func holds(room: Dictionary, place: Vector2, slack := 0.0) -> bool:
	var p := local(room, place)
	return p.x > room.u0 - slack and p.x < room.u1 + slack and p.y > room.v0 - slack and p.y < room.v1 + slack

## The four walls as ground polygons by name, with their openings left out.
static func walls(room: Dictionary) -> Dictionary:
	var result := {}
	var gaps: Dictionary = room.gaps
	var sides := {
		"front": [room.u0 - HALF, room.u1 + HALF],
		"back": [room.u0 - HALF, room.u1 + HALF],
		"left": [room.v0 - HALF, room.v1 + HALF],
		"right": [room.v0 - HALF, room.v1 + HALF]
	}
	for side: String in sides:
		if side == room.get("open", ""):
			continue
		var from: float = sides[side][0]
		var pieces: Array = []
		for gap: Array in gaps.get(side, []):
			pieces.append([from, gap[0]])
			from = gap[1]
		pieces.append([from, sides[side][1]])
		for k in pieces.size():
			var a: float = pieces[k][0]
			var b: float = pieces[k][1]
			var name := "%s_%d" % [side, k]
			match side:
				"front":
					result[name] = box(room, a, b, room.v1 - HALF, room.v1 + HALF)
				"back":
					result[name] = box(room, a, b, room.v0 - HALF, room.v0 + HALF)
				"left":
					result[name] = box(room, room.u0 - HALF, room.u0 + HALF, a, b)
				"right":
					result[name] = box(room, room.u1 - HALF, room.u1 + HALF, a, b)
	return result

## What each room covers on the screen, walls and floor, in the world's drawn units. The weather leaves it out.
static func silhouettes() -> Array[PackedVector2Array]:
	var result: Array[PackedVector2Array] = []
	for room: Dictionary in ROOMS.values():
		var low: Vector2 = room.at - Vector2(0, room.height)
		var high := low - Vector2(0, WALL_TALL)
		var left := uv(room.u0 - HALF, room.v1 + HALF)
		var back := uv(room.u0 - HALF, room.v0 - HALF)
		var right := uv(room.u1 + HALF, room.v0 - HALF)
		var near := uv(room.u1 + HALF, room.v1 + HALF)
		result.append(
			PackedVector2Array([low + left, high + left, high + back, high + right, low + right, low + near])
		)
	return result
