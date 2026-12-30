class_name CircuitWorks
extends Node
## Z3L4 The Reversible Circuit: the glass gallery's ground and its things. Blockers (layer 8): both end walls, the
## doors' posts, the glass panes, the jar's stand and its rack, Finn, and each door while it is shut. Nothing is raised.
## The cold store on the gallery's far side has walls and shelves of its own; two panes are left out as the way in.
## Drawn here: the cold store (Rooms/lab_room.gd), the end walls with windows A and B, the doors, the glass sides, the jar of ice, the glass pipe as far as
## the finished rooms have laid it, Finn's three notes, Finn himself and the windows' words. It shows what
## reversible_frost_world.gd gives it and decides nothing. 

const ANCHOR = preload("res://Scripts/World/Runtime/grounded_visual.gd")
const PROP = preload("res://Scripts/World/Art/sheet_prop.gd")
const CAST = preload("res://Actors/Characters/CastActor.tscn")
const LAYOUT = preload("res://Scripts/World/Zone3/ReversibleCircuit/circuit_layout.gd")
const GLOW = preload("res://Scripts/World/Runtime/interaction_glow.gd")
const ROOMS = preload("res://Scripts/World/Zone3/Rooms/lab_rooms.gd")
const ROOM = preload("res://Scripts/World/Zone3/Rooms/lab_room.gd")

const ART := "res://assets/pixel_v1/zone_3/"
const PATH := "Circuit:"

## "back" sorts the gate in front of the door's halves.
const BACK := {"gate": -1.0, "door": 0.0}

## What the explorer works on and what it changes: labels and prompts keep off these (interaction_glow.gd). From the
## pivot.
const JAR_BOX := Rect2(-28, -56, 56, 72)
const WINDOW_BOX := Rect2(-24, -68, 54, 88)
const DOOR_BOX := Rect2(-34, -86, 68, 104)

## The grating in the gallery's floor that Finn's melted ice ran into, u and v of the layout.
const DRAIN := Vector2(42, -9)

## The jar after each finished room: less ice, then none.
const JARS := ["start", "one", "two", "loop"]
const WINDOW_WORDS := {"clear": "", "ice": "Ice"}

## What stands in the cold store: its sheet and its place, u and v.
const FURNITURE := {
	"shelf_l": ["store_shelf_l", -40.0, -6.0],
	"shelf_b": ["store_shelf_b", 14.0, -42.0],
	"stand": ["store_stand", 8.0, 2.0],
}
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
var finn: Node2D
var door_records: Dictionary = {}
var room: Node
var _door_bodies: Dictionary = {}
var _added_blockers: Array = []
var _anchors: Array[Node2D] = []
var _bodies: Array[StaticBody2D] = []

func install(host: Node2D, owner_chunk: Node2D) -> bool:
	world = host
	chunk = owner_chunk
	region = chunk.subregion_id
	model = world.geometry.region_models[region]
	var at: Dictionary = LAYOUT.PLACES
	ground = float(model.height_record(LAYOUT.GALLERY).get("height", 140.0))
	var things := _body("things")
	for side in ["a", "b"]:
		var wall: Vector2 = LAYOUT.WALL_A if side == "a" else LAYOUT.WALL_B
		for v in LAYOUT.PIECES:
			_wall_shape(things, LAYOUT.piece_poly(wall, v), "wall_%s_%d" % [side, int(v)])
		_wall_shape(things, LAYOUT.window_poly(wall), "window_" + side)
		for end in [-1, 1]:
			_wall_shape(things, LAYOUT.post_poly(wall, end), "post_%s_%d" % [side, end])
		_door_bodies[side] = _body("door_" + side)
		door_records[side] = _wall_shape(_door_bodies[side], LAYOUT.door_poly(wall), "door_" + side)
		_door_bodies[side].collision_layer = 8
	for side in [-LAYOUT.GLASS_V, LAYOUT.GLASS_V]:
		for u in LAYOUT.PANES.filter(func(place): return LAYOUT.has_pane(side, place)):
			_wall_shape(things, LAYOUT.pane_poly(side, u), "glass_%d_%d" % [int(side), int(u)])
	_wall_shape(things, LAYOUT.box(at.jar, -13, 13, -13, 13), "jar")
	_wall_shape(things, LAYOUT.rack_poly(), "rack")
	_wall_shape(things, LAYOUT.box(at.finn, -4, 4, -4, 4), "finn")
	var plan: Dictionary = ROOMS.ROOMS[LAYOUT.ROOM]
	var walls: Dictionary = ROOMS.walls(plan)
	for id: String in walls:
		_wall_shape(things, walls[id], "room_" + id)
	for id: String in LAYOUT.FURNITURE:
		var foot: Array = LAYOUT.FURNITURE[id]
		_wall_shape(things, ROOMS.box(plan, foot[0], foot[1], foot[2], foot[3]), id)
	things.collision_layer = 8
	room = ROOM.new()
	add_child(room)
	room.install(self, plan)
	for id: String in FURNITURE:
		art[id] = room.stand(id, FURNITURE[id][0], FURNITURE[id][1], FURNITURE[id][2])
	art.drain = PROP.attach(
		world.prop_art,
		_anchor("drain", LAYOUT.g(DRAIN.x, DRAIN.y), ground, -1),
		ART + "lab_drain",
		"dry"
	)
	for side in ["a", "b"]:
		var wall: Vector2 = LAYOUT.WALL_A if side == "a" else LAYOUT.WALL_B
		for v in LAYOUT.PIECES:
			var id := "wall_%s_%d" % [side, int(v)]
			art[id] = PROP.attach(
				world.prop_art,
				_anchor(id, wall + LAYOUT.iso(0, v), ground),
				ART + "light_wall",
				"wall"
			)
		art["window_" + side] = PROP.attach(
			world.prop_art,
			_anchor("window_" + side, wall + LAYOUT.iso(0, LAYOUT.WINDOW_V), ground),
			ART + "circuit_eye",
			side + "_clear"
		)
		art["door_" + side] = PROP.attach(
			world.prop_art,
			_anchor("door_" + side, wall, ground, 0, BACK.door),
			ART + "circuit_leaves",
			"shut"
		)
		art["gate_" + side] = PROP.attach(
			world.prop_art,
			_anchor("gate_" + side, wall, ground, 0, BACK.gate),
			ART + "circuit_gate",
			side + "_shut"
		)
		_keep_clear("window_" + side, WINDOW_BOX)
		_keep_clear("door_" + side, DOOR_BOX)
		var words := _anchor("window_words_" + side, wall + LAYOUT.iso(-16, LAYOUT.WINDOW_V), ground, 3)
		labels["window_" + side] = _label(words.visuals, Vector2(46, 26) if side == "a" else Vector2(36, 24))
	for side in [-LAYOUT.GLASS_V, LAYOUT.GLASS_V]:
		for u in LAYOUT.PANES.filter(func(place): return LAYOUT.has_pane(side, place)):
			var id := "glass_%d_%d" % [int(side), int(u)]
			art[id] = PROP.attach(
				world.prop_art,
				_anchor(id, LAYOUT.GALLERY + LAYOUT.iso(u, side), ground),
				ART + "circuit_pane",
				"glass" if side > 0 else "rack"
			)
	art.jar = PROP.attach(world.prop_art, _anchor("jar", at.jar, ground), ART + "circuit_jar", "start")
	_keep_clear("jar", JAR_BOX)
	for k in 3:
		var id := "note%d" % (k + 1)
		var height := float(model.height_record(at[id]).get("height", ground))
		art[id] = PROP.attach(world.prop_art, _anchor(id, at[id], height), ART + "circuit_notes", "note%d" % (k + 1))
	var place := _anchor("finn", at.finn, ground)
	finn = CAST.instantiate()
	finn.cast_id = "finn"
	finn.facing = "south_west"
	place.visuals.add_child(finn)
	labels.jar = _label(anchors.jar.visuals, Vector2(0, 18))
	return true

func _keep_clear(id: String, box: Rect2) -> void:
	anchors[id].set_meta(GLOW.BOX, box)
	anchors[id].add_to_group(GLOW.KEEP_CLEAR)

# ---------------------------------------------------------------- ground

func _body(id: String) -> StaticBody2D:
	var body := StaticBody2D.new()
	body.name = "Circuit_" + id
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

## A door is solid while it is shut and opens a way through its wall once it is open.
func _door_solid(side: String, solid: bool) -> void:
	var layer := 8 if solid else 0
	if door_records[side].get("layer") != layer:
		door_records[side].layer = layer
	var body: StaticBody2D = _door_bodies[side]
	if is_instance_valid(body) and body.collision_layer != layer:
		body.set_deferred("collision_layer", layer)

# ---------------------------------------------------------------- art

## An anchor at a place and height. "back" moves it up the screen and lowers its elevation as much: the picture stays,
## and it sorts behind whatever stands in front of it.
func _anchor(id: String, at: Vector2, height: float, layer := 0, back := 0.0) -> Node2D:
	var anchor: Node2D = ANCHOR.new()
	anchor.name = "Circuit_" + id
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

## view: door_a, door_b ("shut", "opening", "open"); window_a, window_b ("clear", "ice"); jar ("ice", "empty"); rooms (0
## to 3 finished: how much ice is left and how far the pipe is laid); flow_out, flow_in (bool: the water runs, before and
## after window A); finn ("waiting", "gone"); instant (no motion).
func present(view: Dictionary) -> void:
	shown = view.duplicate()
	var instant: bool = view.get("instant", false) or still
	var rooms: int = view.get("rooms", 0)
	# Under Reduced Effects the pipe is full and the water stands still.
	var out := "_flow" if view.get("flow_out", false) and not still else ""
	var along := "_flow" if view.get("flow_in", false) and not still else ""
	for side in ["a", "b"]:
		var door: String = view.get("door_" + side, "shut")
		_door_solid(side, door == "shut")
		_show(art["door_" + side], door, instant)
		_show(art["gate_" + side], side + ("_open" if door == "open" else "_shut"), instant)
		var window := str(view.get("window_" + side, "clear"))
		var look := window
		if window == "ice":
			look = "ice" + along if side == "b" else ("on" + along if rooms >= 2 else "ice")
		_show(art["window_" + side], side + "_" + look, instant)
		var name := "Window A" if side == "a" else "Window B"
		var words: String = WINDOW_WORDS.get(window, "")
		labels["window_" + side].text = name + ": " + ("no ice" if words.is_empty() else words.to_lower())
	for k in LAYOUT.PANES.size():
		var laid := "rack"
		if rooms >= 3 or rooms == 2 and k < 2:
			laid = "pipe" + along
		elif rooms == 2 and k == 2:
			laid = "end" + along
		_show(art["glass_%d_%d" % [int(-LAYOUT.GLASS_V), int(LAYOUT.PANES[k])]], laid, instant)
	_show(art.jar, JARS[rooms] + (out if rooms > 0 else ""), instant)
	labels.jar.text = "Jar: ice" if str(view.get("jar", "ice")) == "ice" else "Jar: empty"
	for k in 3:
		_show(art["note%d" % (k + 1)], "note%d" % (k + 1), instant)
	if is_instance_valid(finn):
		finn.visible = view.get("finn", "waiting") != "gone"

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
