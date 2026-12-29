class_name DiagramWorks
extends Node
## Z3L3 The Diagram Door: the light door's ground and its things. Blockers (layer 8): the wall's four pieces, the gate's
## posts, the ice lamp's stand, and the door while it is shut. Nothing is raised. Drawn here: the wall in four pieces
## and the gate, the door with its three bolts, the diagram over it, the ice lamp and its beam, and Finn's diagrams
## (three on the ground and three pinned on the wall). It shows what frostprint_world.gd gives it and decides nothing.

const ANCHOR = preload("res://Scripts/World/Runtime/grounded_visual.gd")
const PROP = preload("res://Scripts/World/Art/sheet_prop.gd")
const LAYOUT = preload("res://Scripts/World/Zone3/DiagramDoor/diagram_layout.gd")
const GLOW = preload("res://Scripts/World/Runtime/interaction_glow.gd")

const ART := "res://assets/pixel_v1/zone_3/"
const PATH := "Diagram:"

## "back" sorts the things that share the door's place: the gate in front of the door's halves, the board in front of
## both, and the pinned diagrams on the left pieces' face (whose middles are 20 and 28 up the screen from the door).
const BACK := {"gate": -1.0, "door": 0.0, "board": -1.5, "diagrams": -6.0}

## What the explorer works on and what it changes: labels and prompts keep off these (interaction_glow.gd). From the pivot.
## The door's box holds the board too, so the door's prompt stands above the diagram.
const DOOR_BOX := Rect2(-46, -124, 92, 144)
const LAMP_BOX := Rect2(-46, -52, 66, 60)

## The door's and the diagram's clips after each finished room.
const LIT := ["start", "one", "two", "loop"]
var world: Node2D
var chunk: Node2D
var model: RefCounted
var region := ""

## What is shown now, read by the checks.
var shown: Dictionary = {}
var art: Dictionary = {}
var labels: Dictionary = {}
var anchors: Dictionary = {}
var still := false
var ground := 140.0
var door_record: Dictionary = {}
var _door_body: StaticBody2D
var _added_blockers: Array = []
var _anchors: Array[Node2D] = []
var _bodies: Array[StaticBody2D] = []

func install(host: Node2D, owner_chunk: Node2D) -> bool:
	world = host
	chunk = owner_chunk
	region = chunk.subregion_id
	model = world.geometry.region_models[region]
	var at: Dictionary = LAYOUT.PLACES
	ground = float(model.height_record(LAYOUT.DOOR).get("height", 140.0))
	var things := _body("things")
	for v in LAYOUT.PIECES:
		_wall_shape(things, LAYOUT.piece_poly(v), "wall_%d" % int(v))
	for side in [-1, 1]:
		_wall_shape(things, LAYOUT.post_poly(side), "post_%d" % side)
	_wall_shape(things, LAYOUT.lamp_poly(), "lamp")
	things.collision_layer = 8
	_door_body = _body("door")
	door_record = _wall_shape(_door_body, LAYOUT.door_poly(), "door")
	_door_body.collision_layer = 8
	for v in LAYOUT.PIECES:
		var id := "wall_%d" % int(v)
		art[id] = PROP.attach(
			world.prop_art,
			_anchor(id, LAYOUT.DOOR + LAYOUT.iso(0, v), ground),
			ART + "light_wall",
			"wall"
		)
	art.door = PROP.attach(
		world.prop_art,
		_anchor("door", LAYOUT.DOOR, ground, 0, BACK.door),
		ART + "light_leaves",
		"start"
	)
	art.gate = PROP.attach(
		world.prop_art,
		_anchor("gate", LAYOUT.DOOR, ground, 0, BACK.gate),
		ART + "light_gate",
		"shut"
	)
	art.board = PROP.attach(
		world.prop_art,
		_anchor("board", LAYOUT.DOOR, ground, 0, BACK.board),
		ART + "light_diagram",
		"start"
	)
	art.diagrams = PROP.attach(
		world.prop_art,
		_anchor("diagrams", at.diagrams, ground, 0, BACK.diagrams),
		ART + "finn_papers",
		"pinned"
	)
	art.lamp = PROP.attach(world.prop_art, _anchor("lamp", at.lamp, ground), ART + "light_lamp", "on")
	for piece in [["door", DOOR_BOX], ["lamp", LAMP_BOX]]:
		anchors[piece[0]].set_meta(GLOW.BOX, piece[1])
		anchors[piece[0]].add_to_group(GLOW.KEEP_CLEAR)
	for k in 3:
		var id := "trail%d" % (k + 1)
		var height := float(model.height_record(at[id]).get("height", ground))
		art[id] = PROP.attach(world.prop_art, _anchor(id, at[id], height), ART + "finn_papers", "ground%d" % (k + 1))
	# Over the board.
	var door_words := _anchor("door_words", LAYOUT.DOOR, ground, 3)
	labels.door = _label(door_words.visuals, Vector2(0, -LAYOUT.TALL - 18))
	return true

# ---------------------------------------------------------------- ground

func _body(id: String) -> StaticBody2D:
	var body := StaticBody2D.new()
	body.name = "Diagram_" + id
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

## The door is solid while it is shut and opens a way through the wall once it is open.
func _door_solid(solid: bool) -> void:
	var layer := 8 if solid else 0
	if door_record.get("layer") != layer:
		door_record.layer = layer
	if is_instance_valid(_door_body) and _door_body.collision_layer != layer:
		_door_body.set_deferred("collision_layer", layer)

# ---------------------------------------------------------------- art

## An anchor at a place and height. "back" moves it up the screen and lowers its elevation as much: the picture stays,
## and it sorts behind whatever stands in front of it.
func _anchor(id: String, at: Vector2, height: float, layer := 0, back := 0.0) -> Node2D:
	var anchor: Node2D = ANCHOR.new()
	anchor.name = "Diagram_" + id
	anchor.position = at - Vector2(0, back)
	anchor.elevation = height - back
	anchor.z_index = layer
	anchor.set_meta("back", back)
	world.district_art_parent(chunk).add_child(anchor)
	_anchors.append(anchor)
	anchors[id] = anchor
	return anchor

func _label(parent: Node2D, offset: Vector2) -> Label:
	var label := preload("res://Scripts/World/Runtime/state_label.gd").new()
	label.world = world
	label.position = Vector2(-80, -4) + offset
	label.size = Vector2(160, 16)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 10)
	label.add_theme_color_override("font_color", Color("f2f5e4"))
	label.add_theme_color_override("font_outline_color", Color("223c43"))
	label.add_theme_constant_override("outline_size", 3)
	label.z_index = 3
	parent.add_child(label)
	return label

# ---------------------------------------------------------------- states

## view: door ("shut", "opening", "open"), rooms (0 to 3 finished), instant (no motion).
func present(view: Dictionary) -> void:
	shown = view.duplicate()
	var instant: bool = view.get("instant", false) or still
	var door: String = view.get("door", "shut")
	_door_solid(door == "shut")
	# Each finished room draws back a bolt and lights the next part of the diagram, which stays lit over the open door.
	_show(art.door, LIT[view.get("rooms", 0)] if door == "shut" else door, instant)
	_show(art.board, LIT[view.get("rooms", 0)] if door == "shut" else "loop", instant)
	_show(art.gate, "open" if door == "open" else "shut", instant)
	labels.door.text = "Door: shut" if door == "shut" else ""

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
