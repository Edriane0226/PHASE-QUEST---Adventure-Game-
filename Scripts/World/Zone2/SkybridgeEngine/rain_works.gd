class_name RainWorks
extends Node
## Z2L6 Skybridge Engine: the rain tower's ground and its things. Blockers (layer 8): the tower, the ice house and its door, the
## engine plan's board, and Finn. Nothing is raised: the cap is reached by the rope hoist, never by the explorer, and
## the pools are flat and stay walkable. Drawn here: the tower with its fire and pan, the cold cap, the hoist and its
## rope, the snow basket (on the straw, or in the cap; hidden while carried or riding the hoist, which draws it), the
## ice house, the cloud, the three pools, the board, Finn, the rain while it falls, and the words on the
## fire and the cap. It shows what skybridge_engine_world.gd gives it and decides nothing.

const ANCHOR = preload("res://Scripts/World/Runtime/grounded_visual.gd")
const PROP = preload("res://Scripts/World/Art/sheet_prop.gd")
const GLOW = preload("res://Scripts/World/Runtime/interaction_glow.gd")
const LAYOUT = preload("res://Scripts/World/Zone2/SkybridgeEngine/rain_layout.gd")
const CAST = preload("res://Actors/Characters/CastActor.tscn")
const PROP_SHEET = preload("res://Scripts/World/Art/prop_sheet.gd")

const ART := "res://assets/pixel_v1/zone_2/"
const PATH := "Rain:"

## Flat things sort behind whoever stands on them: the anchor moves back (up the screen) and its elevation down by as
## much, and the picture stays where it is.
const POOL_BACK := 26.0

## What the explorer works on and what it changes: labels and prompts keep off these (interaction_glow.gd). From the
## pivot.
const HEARTH_BOX := Rect2(-46, -56, 42, 82)
const CAP_BOX := Rect2(-42, -44, 84, 60)
const HOOK_BOX := Rect2(4, -56, 34, 70)
const BASKET_BOX := Rect2(-14, -34, 28, 42)
const FIRE_WORDS := {"cold": "Fire: cold", "burning": "Fire: burning"}
const CAP_WORDS := {"warm": "Top: warm", "cold": "Top: cold", "basket": "Top: cold, snow in it"}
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
var finn: Node2D
var ground := 60.0
var rain: CPUParticles2D
var _added_blockers: Array = []
var _anchors: Array[Node2D] = []
var _bodies: Array[StaticBody2D] = []

## Where the basket sits on its picture: the middle of its base (snow_basket.meta.json).
const CARRIER_PIVOT := Vector2(28, 42)
const HELD := Rect2(0, 0, 56, 56)

func install(host: Node2D, owner_chunk: Node2D) -> bool:
	world = host
	chunk = owner_chunk
	region = chunk.subregion_id
	model = world.geometry.region_models[region]
	var at: Dictionary = LAYOUT.PLACES
	ground = float(model.height_record(LAYOUT.TOWER).get("height", 60.0))
	var things := _body("things")
	_wall_shape(things, LAYOUT.tower_poly(), "tower")
	_wall_shape(things, LAYOUT.house_poly(), "house")
	_wall_shape(things, LAYOUT.door_poly(), "house_door")
	_wall_shape(things, LAYOUT.diamond(at.hoist, 0.25, 0.25), "hoist")
	_wall_shape(things, LAYOUT.diamond(at.board, 1.3, 0.25), "board")
	things.collision_layer = 8
	var finn_body := _body("finn")
	_wall_shape(finn_body, LAYOUT.diamond(at.finn, 0.3, 0.3), "finn")
	finn_body.collision_layer = 8
	for id in ["pool1", "pool2", "pool3"]:
		var height := float(model.height_record(at[id]).get("height", ground))
		art[id] = PROP.attach(world.prop_art, _anchor(id, at[id], height, 0, POOL_BACK), ART + "dry_pool", "dry")
	art.house = PROP.attach(world.prop_art, _anchor("house", at.house, ground), ART + "ice_house", "idle")
	art.basket = PROP.attach(world.prop_art, _anchor("basket", at.snow, ground), ART + "snow_basket", "full")
	art.tower = PROP.attach(world.prop_art, _anchor("tower", at.tower, ground), ART + "rain_tower", "cold")
	art.cap = PROP.attach(
		world.prop_art,
		_anchor("cap", at.tower + Vector2(0, 1), ground + LAYOUT.TALL),
		ART + "cold_cap",
		"warm"
	)
	art.hoist = PROP.attach(world.prop_art, _anchor("hoist", at.hoist, ground), ART + "rope_hoist", "empty")
	art.cloud = PROP.attach(
		world.prop_art,
		_anchor("cloud", at.tower + Vector2(0, 2), ground + LAYOUT.TALL + LAYOUT.CAP, 2),
		ART + "rain_cloud",
		"wisp"
	)
	art.board = PROP.attach(world.prop_art, _anchor("board", at.board, ground), ART + "engine_plan_board", "idle")
	for piece in [["tower", HEARTH_BOX], ["cap", CAP_BOX], ["hoist", HOOK_BOX], ["basket", BASKET_BOX]]:
		anchors[piece[0]].set_meta(GLOW.BOX, piece[1])
		anchors[piece[0]].add_to_group(GLOW.KEEP_CLEAR)
	# Finn, at the tower's foot, facing it: the hooded figure of the Frozen Dock, the Returning Stream and the
	# Steamworks.
	var place := _anchor("finn", at.finn, ground)
	finn = CAST.instantiate()
	finn.cast_id = "finn"
	finn.facing = "north_west"
	place.visuals.add_child(finn)
	labels.fire = _label(_anchor("fire_words", at.mouth + Vector2(0, 1), ground, 3).visuals, Vector2(-30, 38))
	labels.cap = _label(
		_anchor("cap_words", at.tower + Vector2(0, 3), ground + LAYOUT.TALL, 3).visuals,
		Vector2(-88, -28)
	)
	rain = _rain()
	return true

# ---------------------------------------------------------------- ground

func _body(id: String) -> StaticBody2D:
	var body := StaticBody2D.new()
	body.name = "Rain_" + id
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
## and it sorts behind whatever stands on it.
func _anchor(id: String, at: Vector2, height: float, layer := 0, back := 0.0) -> Node2D:
	var anchor: Node2D = ANCHOR.new()
	anchor.name = "Rain_" + id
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

## Rain: short slanted streaks over the whole view. It follows the camera, so it falls wherever the camera looks while
## it rains (the set piece looks out over the Vale).
func _rain() -> CPUParticles2D:
	var drops := CPUParticles2D.new()
	drops.name = "Rain_drops"
	drops.emitting = false
	drops.amount = 260
	drops.lifetime = 0.7
	drops.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	drops.emission_rect_extents = Vector2(420, 20)
	drops.direction = Vector2(-0.25, 1)
	drops.spread = 3.0
	drops.gravity = Vector2.ZERO
	drops.initial_velocity_min = 520.0
	drops.initial_velocity_max = 600.0
	drops.scale_amount_min = 1.0
	drops.scale_amount_max = 1.0
	var image := Image.create(1, 5, false, Image.FORMAT_RGBA8)
	for y in 5:
		image.set_pixel(0, y, Color("6cc6cf") if y < 4 else Color("98b9d7"))
	drops.texture = ImageTexture.create_from_image(image)
	drops.local_coords = false
	drops.z_index = 4
	world.add_child(drops)
	return drops

func _process(_delta: float) -> void:
	if not is_instance_valid(rain) or not rain.emitting:
		return
	var camera: Camera2D = world.get_viewport().get_camera_2d()
	if camera:
		rain.global_position = camera.get_screen_center_position() + Vector2(60, -260)

# ---------------------------------------------------------------- states

## view: fire ("cold", "burning"), steaming (bool), cap ("warm", "cold", "basket"), hoist ("empty", "rising"),
## basket ("snow", "held", "hoist", "cap"), cloud ("none", "wisp", "forming", "grown", "dark", "raining", "light"),
## pools ("dry", "filling", "full", "rain"), rain (bool), instant (no motion).
func present(view: Dictionary) -> void:
	shown = view.duplicate()
	var instant: bool = view.get("instant", false) or still
	var fire: String = view.get("fire", "cold")
	var tower := "cold" if fire != "burning" else ("steaming" if view.get("steaming", false) else "burning")
	_show(art.tower, tower, instant)
	var cap: String = view.get("cap", "warm")
	_show(art.cap, cap, instant)
	_show(art.hoist, view.get("hoist", "empty"), instant)
	art.basket.visible = view.get("basket", "snow") == "snow"
	var cloud: String = view.get("cloud", "none")
	art.cloud.visible = cloud != "none"
	if cloud != "none":
		_show(art.cloud, cloud, instant)
	for id in ["pool1", "pool2", "pool3"]:
		_show(art[id], view.get("pools", "dry"), instant)
	labels.fire.text = FIRE_WORDS.get(fire, "")
	labels.cap.text = CAP_WORDS.get(cap, "")
	var raining: bool = view.get("rain", false) and not still
	if is_instance_valid(rain) and rain.emitting != raining:
		rain.emitting = raining

func _show(prop: Node2D, state: String, instant: bool) -> void:
	prop.set_state(state)
	if instant and prop.is_inside_tree():
		prop.follow(true)

## Nothing here is painted ground, so the terrain bake has nothing of this level's to draw in more than one way.
func bake_views() -> Array:
	return [{"instant": true}]

## The basket in the explorer's hands: its own pixel picture.
static func carried_texture() -> Texture2D:
	var sheet: RefCounted = PROP_SHEET.read(ART + "snow_basket")
	if sheet == null or not sheet.clips.has("idle_held"):
		return null
	var rect: Rect2 = sheet.rects[sheet.clips.idle_held.frames[0]]
	return ImageTexture.create_from_image(sheet.texture.get_image().get_region(Rect2i(rect)))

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
	if is_instance_valid(rain):
		rain.queue_free()
