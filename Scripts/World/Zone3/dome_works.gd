extends Node
## Z3L5 The Four-Change Observatory (ADV-06, 11 December 2026; ADV-14, 21 December 2026): the observatory's ground and
## its things. Blockers (layer 8): the round wall in pieces of 5 degrees with the doorway open, the telescope's pier, the
## crank, Finn's desk, the wall chart and Finn. Nothing is raised.
## Drawn here: the dome in two parts (its back half over the floor, and the low front wall with the doorway, sorted in
## front of the room), the telescope and its mirror, the wheel of the slit's shutters, Finn's desk, the wall chart (four
## changes), Finn's three log pages, Finn himself and the words. It shows what observatory_world.gd gives it and decides
## nothing. PX-31 (28 December 2026) drew the set larger.
const ANCHOR = preload("res://Scripts/World/Runtime/grounded_visual.gd")
const PROP = preload("res://Scripts/World/Art/sheet_prop.gd")
const CAST = preload("res://Actors/Characters/CastActor.tscn")
const LAYOUT = preload("res://Scripts/World/Zone3/dome_layout.gd")
const GLOW = preload("res://Scripts/World/Runtime/interaction_glow.gd")
const ART := "res://assets/pixel_v1/zone_3/"
const PATH := "Observatory:"
## "back" sorts a picture against the explorer without moving it. The dome's back half sorts behind everything in the
## room (its farthest wall is 42 up the screen from the middle); the low front wall in front of everything in it; the
## mirror just in front of the telescope it belongs to.
const DOME_BACK := 45.0
const FRONT_BACK := -40.0
const MIRROR_BACK := -0.5
## What the explorer works on and what it changes: labels and prompts keep off these (interaction_glow.gd). From the
## pivots: the mirror, the slit in the crown and the telescope.
const MIRROR_BOX := Rect2(-48, -57, 44, 60)
const SLIT_BOX := Rect2(-6, -114, 40, 46)
const SCOPE_BOX := Rect2(-24, -76, 66, 84)
const SNOW_WORDS := {"snowed":"Dome: snow", "clear":"Dome: clear"}
const GLASS_WORDS := {"fogged":"Mirror: fog", "clear":"Mirror: clear"}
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
var ground := 220.0
var finn: Node2D
var _added_blockers: Array = []
var _anchors: Array[Node2D] = []
var _bodies: Array[StaticBody2D] = []

func install(host: Node2D, owner_chunk: Node2D) -> bool:
	world = host
	chunk = owner_chunk
	region = chunk.subregion_id
	model = world.geometry.region_models[region]
	var at: Dictionary = LAYOUT.PLACES
	ground = float(model.height_record(LAYOUT.DOME).get("height", 220.0))
	var things := _body("things")
	var k := 0
	for piece in LAYOUT.wall_pieces():
		_wall_shape(things, piece, "wall_%d" % k)
		k += 1
	_wall_shape(things, LAYOUT.pier_poly(), "pier")
	_wall_shape(things, LAYOUT.crank_poly(), "crank")
	_wall_shape(things, LAYOUT.desk_poly(), "desk")
	_wall_shape(things, LAYOUT.chart_poly(), "chart")
	_wall_shape(things, LAYOUT.box(at.finn, -4, 4, -4, 4), "finn")
	things.collision_layer = 8
	art.dome = PROP.attach(world.prop_art, _anchor("dome", at.dome, ground, 0, DOME_BACK), ART + "dome_room", "snowed")
	art.front = PROP.attach(world.prop_art, _anchor("front", at.dome, ground, 0, FRONT_BACK), ART + "dome_front", "snowed")
	art.telescope = PROP.attach(world.prop_art, _anchor("telescope", at.pier, ground), ART + "big_scope", "parked")
	art.mirror = PROP.attach(world.prop_art, _anchor("mirror", at.pier, ground, 0, MIRROR_BACK), ART + "big_mirror", "fogged")
	for piece in [["mirror", MIRROR_BOX], ["dome", SLIT_BOX], ["telescope", SCOPE_BOX]]:
		anchors[piece[0]].set_meta(GLOW.BOX, piece[1])
		anchors[piece[0]].add_to_group(GLOW.KEEP_CLEAR)
	art.crank = PROP.attach(world.prop_art, _anchor("crank", at.crank, ground), ART + "dome_wheel", "closed")
	art.desk = PROP.attach(world.prop_art, _anchor("desk", at.desk, _height(at.desk)), ART + "finn_table", "quiet")
	art.chart = PROP.attach(world.prop_art, _anchor("chart", at.chart, _height(at.chart)), ART + "change_chart", "idle")
	for n in 3:
		var id := "page%d" % (n + 1)
		art[id] = PROP.attach(world.prop_art, _anchor(id, at[id], _height(at[id])), ART + "torn_pages", id)
	var place := _anchor("finn", at.finn, _height(at.finn))
	finn = CAST.instantiate()
	finn.cast_id = "finn"
	finn.facing = "south_west"
	place.visuals.add_child(finn)
	# Words: over the dome's crown, and on the floor under the mirror.
	var crown := _anchor("dome_words", at.dome, ground + 102, 3)
	labels.dome = _label(crown.visuals, Vector2(0, -16))
	var mirror_words := _anchor("mirror_words", at.mirror, ground, 3)
	labels.mirror = _label(mirror_words.visuals, Vector2(-9, -8))
	return true

func _height(at: Vector2) -> float:
	return float(model.height_record(at).get("height", ground))

# ---------------------------------------------------------------- ground

func _body(id: String) -> StaticBody2D:
	var body := StaticBody2D.new()
	body.name = "Observatory_" + id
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
	anchor.name = "Observatory_" + id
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

## view: dome ("snowed", "clear", "opening", "open"); dome_words ("snowed", "clear"); telescope ("parked",
## "ready" once the four jobs are done, "rising", "raised"); mirror ("fogged", "clear", or "" when the raised telescope hides it); crank
## ("closed", "turning", "open"); desk ("quiet", "lit"); finn ("waiting", "gone"); instant (no motion).
func present(view: Dictionary) -> void:
	shown = view.duplicate()
	var instant: bool = view.get("instant", false) or still
	_show(art.dome, str(view.get("dome", "snowed")), instant)
	_show(art.front, "snowed" if view.get("dome", "snowed") == "snowed" else "clear", instant)
	_show(art.telescope, str(view.get("telescope", "parked")), instant)
	var mirror: String = str(view.get("mirror", "fogged"))
	art.mirror.visible = not mirror.is_empty()
	if not mirror.is_empty(): _show(art.mirror, mirror, instant)
	_show(art.crank, str(view.get("crank", "closed")), instant)
	_show(art.desk, str(view.get("desk", "quiet")), instant)
	_show(art.chart, "idle", instant)
	for n in 3: _show(art["page%d" % (n + 1)], "page%d" % (n + 1), instant)
	labels.dome.text = SNOW_WORDS.get(str(view.get("dome_words", "snowed")), "")
	labels.mirror.text = "" if mirror.is_empty() else GLASS_WORDS.get(mirror, "")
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
