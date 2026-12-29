class_name LandmarkService
extends Node
## One landmark in each level, standing where its fog shape stands on the map, so the shape seen in the fog is met while
## walking. The places come from the fog bake (tools/world/fog/bake_fog.gd): high, quiet, at least 420 from the waypoint
## lane and 160 from the level edge, on a cell centre. The art is world/landmark_<id>
## (tools/art/pixel_v1/build_landmarks.lua), drawn in the 2:1 dimetric view on 3 by 3 cells. Those cells are solid, like
## a room wall; the anchor stands on the centre of the middle cell and sorts there.

const SHEET_PROP := preload("res://Scripts/World/Art/sheet_prop.gd")
const ANCHOR := preload("res://Scripts/World/Runtime/grounded_visual.gd")
const GRID := preload("res://Scripts/World/Terrain/terrain_relief.gd")

const FIELD := "res://assets/world/fog_v1/field.res"
const SHEETS := "res://assets/pixel_v1/world/landmark_%s"
var world: Node

## id -> {"ground", "height", "anchor", "solid"}
var sites: Dictionary = {}

## Connects this object to the parts of the game it works with. Call it once, before use.
func bind(host: Node) -> void:
	world = host
	var field := load(FIELD) as Texture2D
	var places: Dictionary = field.get_meta("landmarks", {}) if field != null else {}
	for chunk: Node2D in world.chunks.values():
		var id: String = chunk.subregion_id
		if places.has(id):
			_build(chunk, id, places[id])

func _build(chunk: Node2D, id: String, place: Array) -> void:
	var base := SHEETS % id.to_lower()
	if not FileAccess.file_exists(base + ".meta.json"):
		return
	var meta: Variant = JSON.parse_string(FileAccess.get_file_as_string(base + ".meta.json"))
	if not meta is Dictionary:
		return
	# The footprint is a diamond: its width across and its height down, around the pivot.
	var foot: Array = meta.get("footprint", [0, 0, 0, 0])
	var ground := GRID.center(GRID.cell_at(Vector2(place[0], place[1])))
	var height := float(world.geometry.height_record(ground).get("height", 0.0))
	var anchor: Node2D = ANCHOR.new()
	anchor.name = "Landmark"
	anchor.position = ground
	anchor.elevation = height
	world.district_art_parent(chunk).add_child(anchor)
	SHEET_PROP.attach(world.prop_art, anchor, base, "standing")
	var half := Vector2(foot[2], foot[3]) * 0.5
	var solid := PackedVector2Array(
		[
			ground + Vector2(-half.x, 0),
			ground + Vector2(0, -half.y),
			ground + Vector2(half.x, 0),
			ground + Vector2(0, half.y)
		]
	)
	world.geometry.room_solids.append({"owner": anchor, "polygon": solid})
	sites[id] = {"ground": ground, "height": height, "anchor": anchor, "solid": solid}
