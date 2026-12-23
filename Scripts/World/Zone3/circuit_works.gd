extends Node
## Z3L4 The Reversible Circuit (ADV-06, 11 December 2026; ADV-14, 21 December 2026): the glass gallery's ground and its
## things. Blockers (layer 8): both end walls in four pieces each, the sixteen glass panes, the jar's stand, Finn, and
## each door while it is shut. Nothing is raised.
## Drawn here: the end walls (the Frostprint wall pieces and doorway frames, with circuit_window pieces holding windows A
## and B), the door panels, the thermometers (frost_window's), the drains, the glass sides, the jar of ice, the glass
## pipe in two parts, Finn's three notes, Finn himself and the windows' words. It shows what reversible_frost_world.gd
## gives it and decides nothing. The pumps, the lamps and the cold store of ADV-06 are gone (adv-14/z3l4/before-build/).
const ANCHOR = preload("res://Scripts/World/Runtime/grounded_visual.gd")
const PROP = preload("res://Scripts/World/Art/sheet_prop.gd")
const CAST = preload("res://Actors/Characters/CastActor.tscn")
const LAYOUT = preload("res://Scripts/World/Zone3/circuit_layout.gd")
const ART := "res://assets/pixel_v1/zone_3/"
const PATH := "Circuit:"
## "back" sorts things drawn in a wall's frame against its pieces and the explorer: the frame in front of the panel, the
## thermometer on its piece's face, the drain in front of the wall. The pipe's outer part sorts with the jar, its inner
## part with the near glass, so the gallery's inside is behind it.
const BACK := {"frame":-1.0, "door":0.0, "thermo":-12.0, "drain":-6.0}
const PIPE_OUT_BACK := -62.0
const PIPE_IN_BACK := -21.0
const WINDOW_WORDS := {"clear":"", "ice":"Ice"}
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
		for v in LAYOUT.PIECES: _wall_shape(things, LAYOUT.piece_poly(wall, v), "wall_%s_%d" % [side, int(v)])
		_door_bodies[side] = _body("door_" + side)
		door_records[side] = _wall_shape(_door_bodies[side], LAYOUT.door_poly(wall), "door_" + side)
		_door_bodies[side].collision_layer = 8
	for side in [-LAYOUT.HALF_V, LAYOUT.HALF_V]:
		for u in LAYOUT.PANES: _wall_shape(things, LAYOUT.pane_poly(side, u), "glass_%d_%d" % [int(side), int(u)])
	_wall_shape(things, LAYOUT.box(at.jar, -8.5, 8.5, -8.5, 8.5), "jar")
	_wall_shape(things, LAYOUT.box(at.finn, -4, 4, -4, 4), "finn")
	things.collision_layer = 8
	# The end walls: Frostprint pieces, and in each the piece with its window.
	for side in ["a", "b"]:
		var wall: Vector2 = LAYOUT.WALL_A if side == "a" else LAYOUT.WALL_B
		for v in LAYOUT.PIECES:
			var id := "wall_%s_%d" % [side, int(v)]
			if is_equal_approx(v, LAYOUT.WINDOW_V):
				art["window_" + side] = PROP.attach(world.prop_art, _anchor("window_" + side, wall + LAYOUT.iso(0, v), ground), ART + "circuit_window", "clear")
			else:
				art[id] = PROP.attach(world.prop_art, _anchor(id, wall + LAYOUT.iso(0, v), ground), ART + "frost_door", "wall")
		art["door_" + side] = PROP.attach(world.prop_art, _anchor("door_" + side, wall, ground, 0, BACK.door), ART + "circuit_door", "shut")
		art["frame_" + side] = PROP.attach(world.prop_art, _anchor("frame_" + side, wall, ground, 0, BACK.frame), ART + "frost_door", "frame")
		# frost_window draws its thermometer at v -15 from its anchor: anchored so that it hangs on the piece at THERMO_V.
		art["thermo_" + side] = PROP.attach(world.prop_art, _anchor("thermo_" + side, wall + LAYOUT.iso(0, LAYOUT.THERMO_V + 15), ground, 0, BACK.thermo), ART + "frost_window", "thermo_warm")
		art["drain_" + side] = PROP.attach(world.prop_art, _anchor("drain_" + side, wall + LAYOUT.iso(-7, LAYOUT.WINDOW_V), ground, 0, BACK.drain), ART + "circuit_drain", "dry")
		labels["thermo_" + side] = _label(anchors["thermo_" + side].visuals, Vector2(-16, -48))
		var words := _anchor("window_words_" + side, wall + LAYOUT.iso(-10, LAYOUT.WINDOW_V), ground, 3)
		labels["window_" + side] = _label(words.visuals, Vector2(0, 6))
	for side in [-LAYOUT.HALF_V, LAYOUT.HALF_V]:
		for u in LAYOUT.PANES:
			var id := "glass_%d_%d" % [int(side), int(u)]
			art[id] = PROP.attach(world.prop_art, _anchor(id, LAYOUT.GALLERY + LAYOUT.iso(u, side), ground), ART + "circuit_glass", "idle")
	art.jar = PROP.attach(world.prop_art, _anchor("jar", at.jar, ground), ART + "ice_jar", "ice")
	art.pipe_out = PROP.attach(world.prop_art, _anchor("pipe_out", LAYOUT.GALLERY, ground, 0, PIPE_OUT_BACK), ART + "glass_pipe", "out")
	art.pipe_in = PROP.attach(world.prop_art, _anchor("pipe_in", LAYOUT.GALLERY, ground, 0, PIPE_IN_BACK), ART + "glass_pipe", "in")
	for k in 3:
		var id := "note%d" % (k + 1)
		var height := float(model.height_record(at[id]).get("height", ground))
		art[id] = PROP.attach(world.prop_art, _anchor(id, at[id], height), ART + "finn_note", "note%d" % (k + 1))
	var place := _anchor("finn", at.finn, ground)
	finn = CAST.instantiate()
	finn.cast_id = "finn"
	finn.facing = "south_west"
	place.visuals.add_child(finn)
	labels.jar = _label(anchors.jar.visuals, Vector2(0, 8))
	var pipe_words := _anchor("pipe_words", LAYOUT.g(0, -41), ground + LAYOUT.PIPE_H, 3)
	labels.pipe = _label(pipe_words.visuals, Vector2(0, -12))
	return true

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
	for p in polygon: local.append(p - chunk.ground_origin)
	shape.polygon = local
	body.add_child(shape)
	return record

## A door is solid while it is shut and opens a way through its wall once it is open.
func _door_solid(side: String, solid: bool) -> void:
	var layer := 8 if solid else 0
	if door_records[side].get("layer") != layer: door_records[side].layer = layer
	var body: StaticBody2D = _door_bodies[side]
	if is_instance_valid(body) and body.collision_layer != layer: body.set_deferred("collision_layer", layer)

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
	var label := Label.new()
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

## view: door_a, door_b ("shut", "opening", "open"); window_a, window_b ("clear", "ice"); thermo_a, thermo_b ("warm",
## "cold"); jar ("ice", "empty"); flow_out, flow_in (bool: the pipe is lit, as far as the rooms have reached); finn
## ("waiting", "gone"); instant (no motion).
func present(view: Dictionary) -> void:
	shown = view.duplicate()
	var instant: bool = view.get("instant", false) or still
	for side in ["a", "b"]:
		var door: String = view.get("door_" + side, "shut")
		_door_solid(side, door == "shut")
		_show(art["door_" + side], door, instant)
		_show(art["frame_" + side], "frame_lit" if door == "open" else "frame", instant)
		var window := str(view.get("window_" + side, "clear"))
		_show(art["window_" + side], window, instant)
		_show(art["thermo_" + side], "thermo_" + str(view.get("thermo_" + side, "warm")), instant)
		_show(art["drain_" + side], "dry", instant)
		labels["thermo_" + side].text = "0 °C"
		var name := "Window A" if side == "a" else "Window B"
		var words: String = WINDOW_WORDS.get(window, "")
		labels["window_" + side].text = name if words.is_empty() else name + ": " + words
		for v in LAYOUT.PIECES:
			var id := "wall_%s_%d" % [side, int(v)]
			if art.has(id): _show(art[id], "wall", instant)
	for id in art:
		if str(id).begins_with("glass_"): _show(art[id], "idle", instant)
	var jar := str(view.get("jar", "ice"))
	_show(art.jar, jar, instant)
	labels.jar.text = "Jar of ice" if jar == "ice" else "Jar: empty"
	# The pipe's flow is a lit pipe here, not a journey: still under Reduced Effects.
	var flow_out: bool = view.get("flow_out", false) and not still
	var flow_in: bool = view.get("flow_in", false) and not still
	_show(art.pipe_out, "out_flow" if flow_out else "out", instant)
	_show(art.pipe_in, "in_flow" if flow_in else "in", instant)
	labels.pipe.text = ""
	for k in 3: _show(art["note%d" % (k + 1)], "note%d" % (k + 1), instant)
	if is_instance_valid(finn): finn.visible = view.get("finn", "waiting") != "gone"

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
