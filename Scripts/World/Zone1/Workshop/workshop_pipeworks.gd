class_name WorkshopPipeworks
extends Node
## Z1L5 Snowbound Workshop: the pictures of the frozen-pipe puzzle and the words on them. The snowmelt tank outside the
## north-east wall (solid: nobody walks through it), the pipe along the wall inside, what is on its end, the barrel, the
## floor grate and its puddle, the two loose taps, Finn's stove and the windows' glow. It shows the view
## workshop_world.gd gives it and decides nothing.

const ANCHOR = preload("res://Scripts/World/Runtime/grounded_visual.gd")
const PROP = preload("res://Scripts/World/Art/sheet_prop.gd")
const SHEET = preload("res://Scripts/World/Art/prop_sheet.gd")
const GLOW = preload("res://Scripts/World/Runtime/interaction_glow.gd")
const BUILDING = preload("res://Scripts/World/Runtime/building_art.gd")
const LAYOUT = preload("res://Scripts/World/Zone1/Workshop/workshop_layout.gd")

const ART := "res://assets/pixel_v1/zone_1/"
const PATH := "Workshop:"
const WATER_WORDS := {"flowing": "Pipe: water flowing", "frozen": "Pipe: frozen"}
const TAP_WORDS := {"broken": "Tap: broken", "removed": "Tap: taken off", "fitted": "Tap: new"}
const BARREL_WORDS := {"empty": "Barrel: empty", "full": "Barrel: full"}
var world: Node2D
var chunk: Node2D
var model: RefCounted
var art: Dictionary = {}
var labels: Dictionary = {}

## What glows when the tap can be used.
var tap_anchor: Node2D
var _anchors: Array[Node2D] = []
var _bodies: Array[StaticBody2D] = []
var _added_blockers: Array = []
var _glow: Array[Node2D] = []

func install(host: Node2D, owner_chunk: Node2D) -> void:
	world = host
	chunk = owner_chunk
	model = world.models[0]
	var at: Dictionary = LAYOUT.PLACES
	var floor := LAYOUT.FLOOR
	art.tank = PROP.attach(world.prop_art, _anchor(at.tank, _height(at.tank)), ART + "snowmelt_tank", "idle")
	# The pictures are drawn as one set. The tap sorts just in front of the barrel, so its water falls into it.
	art.pipe = PROP.attach(world.prop_art, _anchor(at.tap, floor), ART + "plumb_pipe", "flowing")
	art.barrel = PROP.attach(world.prop_art, _anchor(at.barrel, floor), ART + "plumb_barrel", "empty")
	tap_anchor = _anchor(at.barrel + Vector2(0, 1), floor + 1)
	art.tap = PROP.attach(world.prop_art, tap_anchor, ART + "plumb_tap", "broken")
	for picture: Node2D in [art.pipe, art.barrel, art.tap]:
		picture.get_parent().get_parent().get_parent().add_to_group(GLOW.KEEP_CLEAR)
	# The grate lies flat on the floor: it draws under anyone standing on it.
	art.grate = PROP.attach(world.prop_art, _anchor(at.grate, floor, -1), ART + "floor_grate", "dry")
	art.old_tap = PROP.attach(world.prop_art, _anchor(at.old_tap, floor), ART + "plumb_loose", "old")
	art.new_tap = PROP.attach(world.prop_art, _anchor(at.new_tap, floor + 17, 1), ART + "plumb_loose", "new")
	art.stove = PROP.attach(world.prop_art, _anchor(at.stove, floor), ART + "stove", "cold")
	# The words stand beside the things, never over them.
	labels.water = _label(LAYOUT.room(6.2, 0.9), floor)
	labels.tap = _label(LAYOUT.room(3.5, 0.3), floor + 74)
	labels.barrel = _label(LAYOUT.room(3.7, 1.5), floor - 10)
	_tank_wall(at.tank)
	_windows()

func _height(at: Vector2) -> float:
	return float(world.raised_surface(at).get("height", LAYOUT.FLOOR))

func _anchor(at: Vector2, height: float, layer := 0) -> Node2D:
	var anchor: Node2D = ANCHOR.new()
	anchor.position = at
	anchor.elevation = height
	anchor.z_index = layer
	world.district_art_parent(chunk).add_child(anchor)
	_anchors.append(anchor)
	return anchor

func _label(point: Vector2, height: float) -> Label:
	var label := preload("res://Scripts/World/Runtime/state_label.gd").new()
	label.world = world
	label.position = Vector2(-60, -4)
	label.size = Vector2(120, 16)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 10)
	label.add_theme_color_override("font_color", Color("f2f5e4"))
	label.add_theme_color_override("font_outline_color", Color("223c43"))
	label.add_theme_constant_override("outline_size", 3)
	_anchor(point, height, 3).visuals.add_child(label)
	return label

## The tank stands on the ground: a small wall round its foot, as the canal's low wall is made.
func _tank_wall(at: Vector2) -> void:
	var polygon := PackedVector2Array()
	for k in 8:
		var a := k * TAU / 8.0
		polygon.append(at + Vector2(cos(a) * 18.0, sin(a) * 9.0))
	model.add_blocker(polygon, chunk.subregion_id, 8, false, PATH + "tank")
	_added_blockers.append(model.blockers[-1])
	var body := StaticBody2D.new()
	body.name = "Workshop_tank"
	body.collision_layer = 8
	body.collision_mask = 4
	var shape := CollisionPolygon2D.new()
	var local := PackedVector2Array()
	for p in polygon:
		local.append(p - chunk.ground_origin)
	shape.polygon = local
	body.add_child(shape)
	chunk.add_child(body)
	_bodies.append(body)

## The windows glow once the stove is lit: warm light in hard bands, an engine layer.
func _windows() -> void:
	for at: Vector2 in LAYOUT.WINDOWS:
		var anchor := _anchor(at, _height(at + Vector2(-6, 6)))
		for band in [[Rect2(-7, -30, 14, 16), Color("ffd77e")], [Rect2(-5, -28, 10, 12), Color("fff1c4")]]:
			var shape := Polygon2D.new()
			var box: Rect2 = band[0]
			shape.polygon = PackedVector2Array(
				[box.position, Vector2(box.end.x, box.position.y), box.end, Vector2(box.position.x, box.end.y)]
			)
			shape.color = band[1]
			shape.antialiased = false
			anchor.visuals.add_child(shape)
		anchor.visible = false
		_glow.append(anchor)

## view: water ("flowing", "frozen"), tap ("broken", "removed", "fitted"), barrel ("empty", "full"), new_tap ("bench",
## "carried", "fitted"), lit (the stove and the windows).
func present(view: Dictionary) -> void:
	if art.is_empty():
		return
	var water: String = view.get("water", "flowing")
	var tap: String = view.get("tap", "broken")
	var frozen := water == "frozen"
	art.pipe.set_state(water)
	var look := "broken_dry" if frozen else "broken"
	if tap == "removed":
		look = "plug" if frozen else "spray"
	elif tap == "fitted":
		look = "new" if frozen else "running"
	art.tap.set_state(look)
	art.barrel.set_state(view.get("barrel", "empty"))
	art.grate.set_state("puddle" if look == "spray" else "dry")
	art.old_tap.get_parent().get_parent().get_parent().visible = tap != "broken"
	art.new_tap.get_parent().get_parent().get_parent().visible = view.get("new_tap", "bench") == "bench"
	var lit: bool = view.get("lit", false)
	art.stove.set_state("lit" if lit else "cold")
	for anchor in _glow:
		anchor.visible = lit
	BUILDING.stoves["snow-workshop"] = lit
	labels.water.text = WATER_WORDS.get(water, "")
	labels.tap.text = TAP_WORDS.get(tap, "")
	labels.barrel.text = BARREL_WORDS.get(view.get("barrel", "empty"), "")

## The words are read inside the room; from outside they would float over the roof.
func _process(_delta: float) -> void:
	if labels.is_empty() or not is_instance_valid(world) or not is_instance_valid(world.player):
		return
	var inside := LAYOUT.inside_room(world.player.position)
	for label: Label in labels.values():
		label.visible = inside

## The frame of the new tap, for the explorer's hands.
static func carried_texture() -> Texture2D:
	var sheet: RefCounted = SHEET.read(ART + "plumb_loose")
	if sheet == null or not sheet.clips.has("idle_new"):
		return null
	var rect: Rect2 = sheet.rects[sheet.clips.idle_new.frames[0]]
	var image: Image = sheet.texture.get_image().get_region(Rect2i(rect))
	return ImageTexture.create_from_image(image)

func _exit_tree() -> void:
	if model != null and not _added_blockers.is_empty():
		var kept: Array = model.blockers.filter(func(record): return not _added_blockers.has(record))
		model.blockers = []
		model.blocker_bins = {}
		for record in kept:
			model.index_record(record, model.blockers, model.blocker_bins)
	for node in _anchors:
		if is_instance_valid(node):
			node.queue_free()
	for node in _bodies:
		if is_instance_valid(node):
			node.queue_free()
