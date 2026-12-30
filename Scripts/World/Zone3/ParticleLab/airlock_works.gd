class_name AirlockWorks
extends Node
## Z3L1 The Particle Lab: the lab door's ground and its things. Blockers (layer 8): the walls of Aster's room and
## what stands in it, the doorway's posts, the speaker, the lectern with Aster's log, the doorway while ice is in it and
## the room's back door until the ice is gone. Nothing is raised. Drawn here: the room (Rooms/lab_room.gd), its
## furniture and its back door, the doorway, the block of ice with Pip in it in three sizes, the drain in the floor, the speaker and the
## log. It shows what vanishing_ice_lab_world.gd gives it and decides nothing.

const ANCHOR = preload("res://Scripts/World/Runtime/grounded_visual.gd")
const PROP = preload("res://Scripts/World/Art/sheet_prop.gd")
const LAYOUT = preload("res://Scripts/World/Zone3/ParticleLab/airlock_layout.gd")
const GLOW = preload("res://Scripts/World/Runtime/interaction_glow.gd")
const ROOMS = preload("res://Scripts/World/Zone3/Rooms/lab_rooms.gd")
const ROOM = preload("res://Scripts/World/Zone3/Rooms/lab_room.gd")

## What stands in Aster's room: its sheet and its place, u and v. All but the board on the wall are walked round.
const FURNITURE := {
	"desk": ["aster_desk", 41.0, -146.0],
	"shelf": ["aster_shelf", 91.0, -160.0],
	"bed": ["aster_bed", -72.0, -108.0],
	"tins": ["aster_tins", -75.0, -65.0],
	"bench_l": ["aster_bench_l", -59.0, -18.0],
	"bench_r": ["aster_bench_r", 63.0, -18.0],
	"board": ["aster_board", 42.0, -164.0],
}

const ART := "res://assets/pixel_v1/zone_3/"
const PATH := "Airlock:"

## "back" sorts the things that share the door's place: the drain in the floor, the block, then the doorway round it.
const BACK := {"drain": 3.0, "ice": 0.0, "gate": -1.0}

## What the explorer works on: labels and prompts keep off it (interaction_glow.gd). From the pivot, sign and all.
const DOOR_BOX := Rect2(-38, -80, 76, 100)

## The ice block's picture after none, one and two finished boards. After the third it is gone.
const ICE := ["solid", "smaller", "smallest"]
var world: Node2D
var chunk: Node2D
var model: RefCounted
var region := ""

## What is shown now, read by the checks.
var shown: Dictionary = {}
var art: Dictionary = {}
var anchors: Dictionary = {}
var still := false
var ground := 120.0
var door_record: Dictionary = {}
var way_record: Dictionary = {}
var room: Node
var _door_body: StaticBody2D
var _way_body: StaticBody2D
var _added_blockers: Array = []
var _anchors: Array[Node2D] = []
var _bodies: Array[StaticBody2D] = []

func install(host: Node2D, owner_chunk: Node2D) -> bool:
	world = host
	chunk = owner_chunk
	region = chunk.subregion_id
	model = world.geometry.region_models[region]
	var at: Dictionary = LAYOUT.PLACES
	ground = float(model.height_record(LAYOUT.AIRLOCK).get("height", 120.0))
	var things := _body("things")
	var plan: Dictionary = ROOMS.ROOMS[LAYOUT.ROOM]
	var walls: Dictionary = ROOMS.walls(plan)
	for id: String in walls:
		_wall_shape(things, walls[id], "room_" + id)
	for id: String in LAYOUT.FURNITURE:
		_wall_shape(things, LAYOUT.furniture_poly(id), id)
	for side in 2:
		_wall_shape(things, LAYOUT.way_post_poly(side), "way_post_%d" % side)
	for side in [-1, 1]:
		_wall_shape(things, LAYOUT.post_poly(side), "post_%d" % side)
	_wall_shape(things, LAYOUT.box(at.speaker, -12, 12, -7, 7), "speaker")
	_wall_shape(things, LAYOUT.box(at.log, -14, 14, -9, 9), "log")
	things.collision_layer = 8
	_door_body = _body("ice")
	door_record = _wall_shape(_door_body, LAYOUT.ice_poly(), "ice")
	_door_body.collision_layer = 8
	_way_body = _body("way")
	way_record = _wall_shape(_way_body, LAYOUT.way_poly(), "way")
	_way_body.collision_layer = 8
	room = ROOM.new()
	add_child(room)
	room.install(self, plan)
	for id: String in FURNITURE:
		art[id] = room.stand(id, FURNITURE[id][0], FURNITURE[id][1], FURNITURE[id][2])
	art.way = room.stand("way", "aster_way", -30.0, -168.0, "shut")
	art.tray = PROP.attach(
		world.prop_art,
		_anchor("drain", LAYOUT.AIRLOCK, ground, 0, BACK.drain),
		ART + "lab_drain",
		"dry"
	)
	art.ice = PROP.attach(world.prop_art, _anchor("ice", LAYOUT.AIRLOCK, ground, 0, BACK.ice), ART + "lab_ice", "solid")
	art.gate = PROP.attach(
		world.prop_art,
		_anchor("gate", LAYOUT.AIRLOCK, ground, 0, BACK.gate),
		ART + "lab_doorway",
		"iced"
	)
	anchors.ice.set_meta(GLOW.BOX, DOOR_BOX)
	anchors.ice.add_to_group(GLOW.KEEP_CLEAR)
	var speaker_height := float(model.height_record(at.speaker).get("height", ground))
	art.speaker = PROP.attach(world.prop_art, _anchor("speaker", at.speaker, speaker_height), ART + "lab_voice", "idle")
	var log_height := float(model.height_record(at.log).get("height", 80.0))
	art.log = PROP.attach(world.prop_art, _anchor("log", at.log, log_height), ART + "lab_log", "idle")
	return true

# ---------------------------------------------------------------- ground

func _body(id: String) -> StaticBody2D:
	var body := StaticBody2D.new()
	body.name = "Airlock_" + id
	body.collision_layer = 0
	body.collision_mask = 4
	chunk.add_child(body)
	_bodies.append(body)
	return body

## Each blocker is a shape of its own: its record in the shared ground, its polygon in physics.
func _wall_shape(body: StaticBody2D, polygon: PackedVector2Array, id: String, layer := 8) -> Dictionary:
	model.add_blocker(polygon, region, layer, false, PATH + id)
	var record: Dictionary = model.blockers[-1]
	_added_blockers.append(record)
	var shape := CollisionPolygon2D.new()
	var local := PackedVector2Array()
	for p in polygon:
		local.append(p - chunk.ground_origin)
	shape.polygon = local
	body.add_child(shape)
	return record

## A doorway is solid while ice is in it or its door is shut, and can be walked through after that.
func _set_solid(record: Dictionary, body: StaticBody2D, solid: bool) -> void:
	var layer := 8 if solid else 0
	if record.get("layer") != layer:
		record.layer = layer
	if is_instance_valid(body) and body.collision_layer != layer:
		body.set_deferred("collision_layer", layer)

# ---------------------------------------------------------------- art

## An anchor at a place and height. "back" moves it up the screen and lowers its elevation as much: the picture stays,
## and it sorts behind whatever stands in front of it.
func _anchor(id: String, at: Vector2, height: float, layer := 0, back := 0.0) -> Node2D:
	var anchor: Node2D = ANCHOR.new()
	anchor.name = "Airlock_" + id
	anchor.position = at - Vector2(0, back)
	anchor.elevation = height - back
	anchor.z_index = layer
	anchor.set_meta("back", back)
	world.district_art_parent(chunk).add_child(anchor)
	_anchors.append(anchor)
	anchors[id] = anchor
	return anchor

# ---------------------------------------------------------------- states

## view: boards (finished, 0 to 3: the ice block's size), speaker ("idle", "talking"), instant (no motion).
## The drain runs while the block is melting away, dry before and after (it has taken all the water).
func present(view: Dictionary) -> void:
	shown = view.duplicate()
	var instant: bool = view.get("instant", false) or still
	var boards: int = view.get("boards", 0)
	art.ice.visible = boards < ICE.size()
	_set_solid(door_record, _door_body, art.ice.visible)
	_set_solid(way_record, _way_body, art.ice.visible)
	_show(art.way, "shut" if art.ice.visible else "open", instant)
	_show(art.gate, "iced" if boards == 0 else ("thaw" if art.ice.visible else "clear"), instant)
	if art.ice.visible:
		_show(art.ice, ICE[boards], instant)
	_show(art.tray, "wet" if boards in [1, 2] else "dry", instant)
	_show(art.speaker, view.get("speaker", "idle"), instant)

func _show(prop: Node2D, state: String, instant: bool) -> void:
	prop.set_state(state)
	if instant and prop.is_inside_tree():
		prop.follow(true)

## Nothing here is painted ground, so the terrain bake has nothing of this level's to draw in more than one way.
func bake_views() -> Array:
	return [{"instant": true}]

func _exit_tree() -> void:
	if model != null:
		var blockers: Array = model.blockers.filter(func(record): return not _added_blockers.has(record))
		model.blockers = []
		model.blocker_bins = {}
		for record in blockers:
			model.index_record(record, model.blockers, model.blocker_bins)
	for node in _anchors:
		if is_instance_valid(node):
			node.queue_free()
	for node in _bodies:
		if is_instance_valid(node):
			node.queue_free()
