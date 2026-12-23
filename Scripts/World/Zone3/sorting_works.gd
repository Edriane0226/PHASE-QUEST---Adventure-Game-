extends Node
## Z3L2 The Heat Ledger (ADV-14, 20 December 2026): the sorting room's ground and its things.
## Blockers (layer 8): the bench, the two shelves and the two low glass dividers. Nothing is raised.
## Drawn here: the bench, Aster's ledger with the sample cards still loose on it, the two sample boxes, the two shelves
## with their signs, cards and lamps, and the dividers. It shows what sample_sorting_world.gd gives it and decides
## nothing.
const ANCHOR = preload("res://Scripts/World/Runtime/grounded_visual.gd")
const PROP = preload("res://Scripts/World/Art/sheet_prop.gd")
const LAYOUT = preload("res://Scripts/World/Zone3/sorting_layout.gd")
const ART := "res://assets/pixel_v1/zone_3/"
const PATH := "Sorting:"
## The bench and the ledger share one frame, drawn at the bench's middle. "back" sorts them: the bench's anchor goes back
## to the top tip of its footprint, so an explorer anywhere in front of its long face draws over it; the ledger comes
## after it.
const BACK := {"bench":25.0, "ledger":1.0}
const SHELF_WORDS := {"in":"Heat in", "out":"Heat out"}
## The sample_shelf and heat_ledger clips after each finished round.
const FILLED := ["empty", "some", "more", "lit"]
const CARDS := ["mixed", "some", "few", "done"]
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
	_wall_shape(things, LAYOUT.divider_poly(at.divider_west), "divider_west")
	_wall_shape(things, LAYOUT.divider_poly(at.divider_east), "divider_east")
	things.collision_layer = 8
	art.bench = PROP.attach(world.prop_art, _anchor("bench", LAYOUT.BENCH, ground, 0, BACK.bench), ART + "sorting_bench", "idle")
	art.ledger = PROP.attach(world.prop_art, _anchor("ledger", LAYOUT.BENCH, ground, 0, BACK.ledger), ART + "heat_ledger", "mixed")
	for id in ["divider_west", "divider_east"]:
		art[id] = PROP.attach(world.prop_art, _anchor(id, at[id], ground), ART + "sorting_bench", "divider")
	for id: String in SHELF_WORDS:
		art["shelf_" + id] = PROP.attach(world.prop_art, _anchor("shelf_" + id, at[id], ground), ART + "sample_shelf", id + "_empty")
		labels["shelf_" + id] = _label(anchors["shelf_" + id].visuals, Vector2(0, -LAYOUT.SHELF_TALL - 34))
		labels["shelf_" + id].text = SHELF_WORDS[id]
	for id in ["a", "b"]:
		art["box_" + id] = PROP.attach(world.prop_art, _anchor("box_" + id, at["box_" + id], ground + LAYOUT.TOP, 0, -0.5), ART + "sample_box", id + "_shut")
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
	for p in polygon: local.append(p - chunk.ground_origin)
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

## view: rounds (0 to 3 finished), instant (no motion).
func present(view: Dictionary) -> void:
	shown = view.duplicate()
	var instant: bool = view.get("instant", false) or still
	var rounds: int = view.get("rounds", 0)
	_show(art.ledger, CARDS[rounds], instant)
	for id: String in SHELF_WORDS: _show(art["shelf_" + id], id + "_" + FILLED[rounds], instant)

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
