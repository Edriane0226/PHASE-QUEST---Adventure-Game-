class_name StillwaterAssembly
extends RefCounted
## Stillwater Crossing: the dam gate and the still pool. Two saved parts:
##   dam/gate  up, down          the wooden gate in the stone dam, worked by the hand wheel on the pier
##   dam/pool  flowing, still, frozen   the water between the pier and the islet
## Their pictures are pixel sheets drawn by stillwater_crossing.gd; the kit sprites here only hold the places.
const ROOT = "res://assets/zones/zone_1/world_v1/"
const HOLDER := "canal_diverter_main"
static var catalog: Dictionary = {}

static func visual(id: String, scale_factor := 1.0) -> Dictionary:
	if catalog.is_empty():
		for entry in JSON.parse_string(FileAccess.get_file_as_string(ROOT + "kit_catalog.json")).entries:
			catalog[entry.id] = entry
	var entry: Dictionary = catalog[id]
	return {"path": entry.path, "pivot_px": entry.pivot_px, "scale": entry.world_scale * scale_factor}

## The shared kit helpers. The later levels' assemblies extend this script and build with them.
static func part(
	id: String,
	offset: Array,
	size: float,
	initial: Dictionary,
	variants: Dictionary,
	field: String = "phase"
) -> Dictionary:
	return {
		"id": id,
		"offset_cubes": offset,
		"footprint_cubes": [size, size],
		"ground_pivot_cubes": [size / 2, size / 2],
		"height_layers": 1,
		"initial": initial,
		"variants": variants,
		"visual_field": field,
		"collision_bounds": [],
		"support_bounds": [],
		"interaction_bounds": [[-42, -38], [42, -38], [42, 38], [-42, 38]]
	}

static func tray(id: String, offset: Array, amount: int) -> Dictionary:
	var variants: Dictionary = {}
	for phase in ["empty", "liquid", "freezing", "solid", "latched"]:
		variants[phase] = visual("cooling_tray_" + phase, .78)
	return part(id, offset, 2.4, {"phase": "liquid" if amount else "empty", "amount": amount}, variants)

static func site(id: String, at: Vector2, parts: Array) -> Dictionary:
	return {"id": id, "origin_ground": [at.x, at.y - 60], "footprint_cubes": [6, 6], "components": parts}

## A Stillwater part: its kit sprite only holds the place.
static func held(id: String, size: float, initial: Dictionary, states: Array) -> Dictionary:
	var variants: Dictionary = {}
	for state in states:
		variants[state] = visual(HOLDER, .5)
	return part(id, [size / 2, size / 2, 0], size, initial, variants)

## Stands a part on its own place. One assembly may then spread over a landscape with the same saved IDs.
static func placed(component: Dictionary, at: Vector2, chunk_origin: Vector2) -> Dictionary:
	var half: float = float(component.footprint_cubes[0]) / 2
	component.offset_cubes = [half, half, 0]
	component.legacy_local_xy = [at.x - chunk_origin.x, at.y - chunk_origin.y]
	return component

static func spread(id: String, at: Vector2, parts: Array) -> Dictionary:
	var result := site(id, at + Vector2(0, 60), parts)
	result.stepped_floor = true
	return result

## The hand wheel stands on the pier at the dam's north end. The pool's target is in the pool, but its saved
## part is held on the pier beside it: a part needs ground under it, and the pool is water.
static func wheel_at(points: Dictionary) -> Vector2:
	return points.court3 + Vector2(-88, -74)

## The beam starts above the explorer's head, so the target sits in the pool's north half, in easy reach from the pier.
static func pool_at(points: Dictionary) -> Vector2:
	return points.court3 + Vector2(7, -24)

static func pool_holder_at(points: Dictionary) -> Vector2:
	return points.court3 + Vector2(-30, -90)

## The level's parts as data, for puzzle_assembly.gd: where each one stands, its states and its pictures.
static func definition(points: Dictionary) -> Dictionary:
	var origin: Vector2 = points.origin
	var dam := {
		"id": "dam",
		"origin_ground": [points.court3.x, points.court3.y],
		"footprint_cubes": [6, 6],
		"stepped_floor": true,
		"components": [
			placed(held("gate", 0.4, {"phase": "up"}, ["up", "down"]), wheel_at(points), origin),
			placed(
				held("pool", 0.4, {"phase": "flowing", "amount": 1}, ["flowing", "still", "frozen"]),
				pool_holder_at(points),
				origin
			)
		]
	}
	return {
		"subregion": "Z1L3",
		"assemblies": [dam],
		"items": {},
		"actions": {},
		"targets": {},
		"introductions": ["z1l3_freezing"],
		"guide_topics": ["freezing", "melting"]
	}
