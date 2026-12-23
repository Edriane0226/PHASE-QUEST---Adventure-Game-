extends Node
## Z3L1 The Particle Lab (ADV-06; rebuilt for ADV-14, 20 December 2026): the glass airlock's ground and its things.
## Blockers (layer 8): the airlock, the speaker's post and the lectern with Aster's log.
## Nothing is raised, and the airlock stays solid though its door is open: the way on to the Sample Sorting Room goes
## round it, past the exit.
## Drawn here: the airlock in two halves (its floor and far walls behind the block, its near walls, open door and roof
## in front), the ice block with Pip in it in three sizes, the drip tray, the speaker and the log. It shows what
## vanishing_ice_lab_world.gd gives it and decides nothing.
const ANCHOR = preload("res://Scripts/World/Runtime/grounded_visual.gd")
const PROP = preload("res://Scripts/World/Art/sheet_prop.gd")
const LAYOUT = preload("res://Scripts/World/Zone3/airlock_layout.gd")
const ART := "res://assets/pixel_v1/zone_3/"
const PATH := "Airlock:"
## The airlock sheets share one frame, drawn at the airlock's middle. "back" sorts them: the far walls behind the
## block, the block, the tray, then the near walls in front (and behind an explorer at the door).
const BACK := {"back":26.0, "ice":10.0, "tray":4.0, "front":-4.0}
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
	_wall_shape(things, LAYOUT.airlock_poly(), "airlock")
	_wall_shape(things, LAYOUT.diamond(at.speaker, 0.15, 0.15), "speaker")
	_wall_shape(things, LAYOUT.diamond(at.log, 0.3, 0.25), "log")
	things.collision_layer = 8
	for id in ["back", "ice", "tray", "front"]:
		var sheet: String = {"back":"airlock", "front":"airlock", "ice":"ice_block", "tray":"drip_tray"}[id]
		var first: String = {"back":"back", "front":"open", "ice":"solid", "tray":"dry"}[id]
		art[id] = PROP.attach(world.prop_art, _anchor(id, LAYOUT.AIRLOCK, ground, 0, BACK[id]), ART + sheet, first)
	var speaker_height := float(model.height_record(at.speaker).get("height", ground))
	art.speaker = PROP.attach(world.prop_art, _anchor("speaker", at.speaker, speaker_height), ART + "lab_speaker", "idle")
	var log_height := float(model.height_record(at.log).get("height", 80.0))
	art.log = PROP.attach(world.prop_art, _anchor("log", at.log, log_height), ART + "aster_log", "idle")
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
	for p in polygon: local.append(p - chunk.ground_origin)
	shape.polygon = local
	body.add_child(shape)
	return record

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
## The tray is wet while the block is melting away, dry before and after (the drain has taken the water).
func present(view: Dictionary) -> void:
	shown = view.duplicate()
	var instant: bool = view.get("instant", false) or still
	var boards: int = view.get("boards", 0)
	art.ice.visible = boards < ICE.size()
	if art.ice.visible: _show(art.ice, ICE[boards], instant)
	_show(art.tray, "wet" if boards in [1, 2] else "dry", instant)
	_show(art.speaker, view.get("speaker", "idle"), instant)

func _show(prop: Node2D, state: String, instant: bool) -> void:
	prop.set_state(state)
	if instant and prop.is_inside_tree(): prop.follow(true)

## Nothing here is painted ground, so the terrain bake has nothing of this level's to draw in more than one way.
func bake_views() -> Array:
	return [{"instant":true}]

func _exit_tree() -> void:
	if model != null:
		var blockers: Array = model.blockers.filter(func(record): return not _added_blockers.has(record))
		model.blockers = []
		model.blocker_bins = {}
		for record in blockers: model.index_record(record, model.blockers, model.blocker_bins)
	for node in _anchors:
		if is_instance_valid(node): node.queue_free()
	for node in _bodies:
		if is_instance_valid(node): node.queue_free()
