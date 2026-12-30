class_name SortingWorks
extends Node
## Z3L2 The Heat Ledger: the sorting desk's ground and its things. Blockers (layer 8): the bench, the two shelves at
## its ends, the room's walls and its furniture. Nothing is raised. Drawn here: the room (Rooms/lab_room.gd) with what
## fell on its floor, its three wall lamps, dark until every card is sorted, the bench with Aster's ledger and the
## sample cards still loose on it, and the two shelves with their signs, cards and lamps. It shows what sample_sorting_world.gd gives it and decides
## nothing.

const ANCHOR = preload("res://Scripts/World/Runtime/grounded_visual.gd")
const PROP = preload("res://Scripts/World/Art/sheet_prop.gd")
const LAYOUT = preload("res://Scripts/World/Zone3/HeatLedger/sorting_layout.gd")
const GLOW = preload("res://Scripts/World/Runtime/interaction_glow.gd")
const ROOMS = preload("res://Scripts/World/Zone3/Rooms/lab_rooms.gd")
const ROOM = preload("res://Scripts/World/Zone3/Rooms/lab_room.gd")

const ART := "res://assets/pixel_v1/zone_3/"
const PATH := "Sorting:"

## The bench sorts a little farther back than its middle, so an explorer at its near left end draws over it.
const BACK := {"bench": 10.0}

## What the explorer works on: labels and bubbles keep off it (interaction_glow.gd). From the pivot.
const BENCH_BOX := Rect2(-52, -58, 104, 84)
const SHELF_BOX := Rect2(-30, -98, 60, 112)
const SHELF_WORDS := {"in": "Heat in", "out": "Heat out"}

## The sort_shelf and sort_bench clips after each finished round.
const FILLED := ["empty", "some", "more", "lit"]
const CARDS := ["mixed", "some", "few", "done"]

## What stands in the room: its sheet, its place, u and v, and its layer (-1 lies on the floor).
const FURNITURE := {
	"frame": ["ledger_frame", 56.0, 90.0, 0],
	"case": ["ledger_case", -98.0, -35.0, 0],
	"console": ["ledger_console", 92.0, -56.0, 0],
	"fallen_l": ["ledger_fallen_l", -82.0, 46.0, -1],
	"fallen_r": ["ledger_fallen_r", 92.0, 28.0, -1],
}

## The wall lamps in the order they come on, and the seconds between them.
const LAMPS := {"lamp_side": [-104.0, 24.0], "lamp_l": [-34.0, -64.0], "lamp_r": [40.0, -64.0]}
const LAMP_STEP := 0.5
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
var ground := 120.0
var room: Node
var _lamp_clock := -1.0 # counts up while the lamps come on; -1 when they are all dark or all lit
var _added_blockers: Array = []
var _anchors: Array[Node2D] = []
var _bodies: Array[StaticBody2D] = []

func install(host: Node2D, owner_chunk: Node2D) -> bool:
	world = host
	chunk = owner_chunk
	region = chunk.subregion_id
	model = world.geometry.region_models[region]
	var at: Dictionary = LAYOUT.PLACES
	ground = float(model.height_record(LAYOUT.BENCH).get("height", 120.0))
	var things := _body("things")
	_wall_shape(things, LAYOUT.bench_poly(), "bench")
	_wall_shape(things, LAYOUT.shelf_poly(at.out), "shelf_out")
	_wall_shape(things, LAYOUT.shelf_poly(at["in"]), "shelf_in")
	var plan: Dictionary = ROOMS.ROOMS[LAYOUT.ROOM]
	var walls: Dictionary = ROOMS.walls(plan)
	for id: String in walls:
		_wall_shape(things, walls[id], "room_" + id)
	for id: String in LAYOUT.FURNITURE:
		var foot: Array = LAYOUT.FURNITURE[id]
		_wall_shape(things, ROOMS.box(plan, foot[0], foot[1], foot[2], foot[3]), id)
	things.collision_layer = 8
	process_mode = Node.PROCESS_MODE_ALWAYS # the lamps come on while the story's Solve holds the game
	room = ROOM.new()
	add_child(room)
	room.install(self, plan)
	for id: String in FURNITURE:
		var piece: Array = FURNITURE[id]
		art[id] = room.stand(id, piece[0], piece[1], piece[2], "idle", piece[3])
	for id: String in LAMPS:
		art[id] = room.stand(id, "ledger_" + id, LAMPS[id][0], LAMPS[id][1], "dark")
	art.bench = PROP.attach(
		world.prop_art,
		_anchor("bench", LAYOUT.BENCH, ground, 0, BACK.bench),
		ART + "sort_bench",
		"mixed"
	)
	anchors.bench.set_meta(GLOW.BOX, BENCH_BOX)
	anchors.bench.add_to_group(GLOW.KEEP_CLEAR)
	for id: String in SHELF_WORDS:
		var anchor := _anchor("shelf_" + id, at[id], ground)
		art["shelf_" + id] = PROP.attach(world.prop_art, anchor, ART + "sort_shelf", id + "_empty")
		anchor.set_meta(GLOW.BOX, SHELF_BOX)
		anchor.add_to_group(GLOW.KEEP_CLEAR)
		labels["shelf_" + id] = _label(anchor.visuals, Vector2(0, -LAYOUT.SHELF_TALL - 18))
		labels["shelf_" + id].text = SHELF_WORDS[id]
	return true

# ---------------------------------------------------------------- ground

func _body(id: String) -> StaticBody2D:
	var body := StaticBody2D.new()
	body.name = "Sorting_" + id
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

# ---------------------------------------------------------------- art

## An anchor at a place and height. "back" moves it up the screen and lowers its elevation as much: the picture stays,
## and it sorts behind whatever stands in front of it.
func _anchor(id: String, at: Vector2, height: float, layer := 0, back := 0.0) -> Node2D:
	var anchor: Node2D = ANCHOR.new()
	anchor.name = "Sorting_" + id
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

## view: rounds (0 to 3 finished), instant (no motion).
func present(view: Dictionary) -> void:
	shown = view.duplicate()
	var instant: bool = view.get("instant", false) or still
	var rounds: int = view.get("rounds", 0)
	_show(art.bench, CARDS[rounds], instant)
	for id: String in SHELF_WORDS:
		_show(art["shelf_" + id], id + "_" + FILLED[rounds], instant)
	_light_lamps(rounds == FILLED.size() - 1, instant)

## The room's lamps come on one after another once every card is sorted. All at once when the level is only shown.
func _light_lamps(lit: bool, instant: bool) -> void:
	if not lit or instant:
		_lamp_clock = -1.0
		for id: String in LAMPS:
			_show(art[id], "lit" if lit else "dark", instant)
	elif _lamp_clock < 0 and art[LAMPS.keys()[-1]].prop_state == "dark":
		_lamp_clock = 0.0

func _process(delta: float) -> void:
	# Not behind the sorter's screen, where nobody would see it.
	if _lamp_clock < 0 or world.input_adapter.modal == "puzzle":
		return
	_lamp_clock += delta
	var order: Array = LAMPS.keys()
	for k in order.size():
		if _lamp_clock >= LAMP_STEP * (k + 1):
			_show(art[order[k]], "lit", true)
	if _lamp_clock >= LAMP_STEP * order.size():
		_lamp_clock = -1.0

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
