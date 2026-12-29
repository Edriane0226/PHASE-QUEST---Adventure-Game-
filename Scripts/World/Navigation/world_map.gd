class_name WorldMap
extends Node2D
## Fog, minimap and full map from one set of level states. It shows permission; it cannot give it.
## The pictures come from tools/world/fog/bake_fog.gd, which never reads stations or props.

const SHEET := preload("res://Scripts/World/Art/prop_sheet.gd")
const FOG_SHADER := preload("res://assets/shaders/world/navigation_fog.gdshader")

const TOP := -260.0
const EXTENT := Vector2(21120, 10340)
const OWNER_STEP := 13
const CLASS_STEP := 32
const MAP_UNIT := 20.0
const CLEAR_SECONDS := 2.5
const CLEAR_REACH := 4200.0
const LANDMARK_CLEAR := 260.0
const BAKE := "res://assets/world/fog_v1/"
const MARKS := "res://assets/pixel_v1/world/landmarks"
const MARK_TONES := {1: Color("8593ab"), 2: Color("a3b1c4"), 3: Color("afbccd")}
enum {NONE, ZONE_LOCKED, LOCKED, OPEN, REVEALED}
var world: Node
var ids: Array = []
var levels := PackedInt32Array()
var field: Texture2D
var map_texture: Texture2D
var clock := 0.0
var reduced := false
var clearing := ""
var clear_time := 0.0
var _marks: Dictionary = {}

## Connects this object to the parts of the game it works with. Call it once, before use.
func bind(host: Node) -> void:
	world = host
	z_index = 1000
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	# Missing only while the first bake is made.
	if not ResourceLoader.exists(BAKE + "field.res"):
		world = null
		return
	field = load(BAKE + "field.res")
	map_texture = load(BAKE + "map.res")
	ids = world.access.rows.map(func(row: Dictionary) -> String: return row.id)
	var shader := ShaderMaterial.new()
	shader.shader = FOG_SHADER
	shader.set_shader_parameter("owners", field)
	shader.set_shader_parameter("field", field)
	shader.set_shader_parameter("noise", noise_texture())
	shader.set_shader_parameter("extent", EXTENT)
	shader.set_shader_parameter("top", TOP)
	shader.set_shader_parameter("owner_step", float(OWNER_STEP))
	var lamps := PackedVector2Array()
	lamps.append(Vector2.ZERO)
	for id: String in ids:
		lamps.append(lamp(id))
	shader.set_shader_parameter("beacons", lamps)
	material = shader
	_build_marks()
	if _service() != null:
		_service().awoken.connect(_awoken)
		_service().changed.connect(refresh_masks)
	refresh_masks()
	queue_redraw()

func _service() -> Node:
	return world.get("waypoints")

## Where the beacon is drawn. The fog works on the drawn picture, so height is already taken off.
func lamp(id: String) -> Vector2:
	var service := _service()
	if service == null or not service.sites.has(id):
		return Vector2(-99999, -99999)
	return service.sites[id].ground - Vector2(0, service.sites[id].height + 24.0)

## Repeatable and small: 128 cells, made once.
static func noise_texture() -> ImageTexture:
	var random := RandomNumberGenerator.new()
	random.seed = 20261125
	var image := Image.create(128, 128, false, Image.FORMAT_R8)
	for octave: Array in [[8, 0.5], [16, 0.3], [32, 0.2]]:
		var points := PackedFloat32Array()
		for i in octave[0] * octave[0]:
			points.append(random.randf())
		for y in 128:
			for x in 128:
				var spot: Vector2 = Vector2(x, y) * float(octave[0]) / 128.0
				var a := Vector2i(spot)
				var t: Vector2 = spot - Vector2(a)
				t = t * t * (Vector2(3, 3) - 2.0 * t)
				var get := func(dx: int, dy: int) -> float: return points[((a.y + dy) % octave[0]) * octave[0] + (a.x + dx) % octave[0]]
				var value: float = lerpf(
					lerpf(get.call(0, 0), get.call(1, 0), t.x),
					lerpf(get.call(0, 1), get.call(1, 1), t.x),
					t.y
				)
				image.set_pixel(x, y, Color(image.get_pixel(x, y).r + value * octave[1], 0, 0))
	return ImageTexture.create_from_image(image)

# ---------------------------------------------------------------- landmarks

## One flat shape for each level, standing in the fog. A locked land shows only its tallest.
func _build_marks() -> void:
	var art: RefCounted = SHEET.read(MARKS)
	var places: Dictionary = field.get_meta("landmarks", {}) if field != null else {}
	if art == null or places.is_empty():
		return
	for id: String in ids:
		if not places.has(id) or not art.clips.has("variant_" + id.to_lower()):
			continue
		var mark := Sprite2D.new()
		mark.texture = art.texture
		mark.region_enabled = true
		mark.region_rect = art.rects[art.clips["variant_" + id.to_lower()].frames[0]]
		mark.centered = false
		mark.position = (Vector2(places[id][0], places[id][1] - places[id][2]) - art.pivot).round()
		add_child(mark)
		_marks[id] = {"node": mark, "at": mark.position + art.pivot, "height": places[id][2]}

func _present_marks() -> void:
	for id: String in _marks:
		var state: int = levels[ids.find(id) + 1]
		var shown := state in [ZONE_LOCKED, LOCKED, OPEN]
		if state == ZONE_LOCKED:
			shown = id == _tallest(id.left(2))
		if state == OPEN:
			# Never over ground that the player can see.
			shown = _drawn_player().distance_to(_marks[id].at) > LANDMARK_CLEAR
			if id == clearing:
				shown = shown and lamp(id).distance_to(_marks[id].at) > clear_radius() + 80.0
		_marks[id].node.visible = shown
		if shown:
			_marks[id].node.modulate = MARK_TONES[state]

func _tallest(zone: String) -> String:
	var best := ""
	for id: String in _marks:
		if id.left(2) == zone and (best.is_empty() or _marks[id].height > _marks[best].height):
			best = id
	return best

# ---------------------------------------------------------------- state

## Reads each level's state again and updates the fog.
func refresh_masks() -> void:
	if world == null:
		return
	var next := PackedInt32Array([NONE])
	for id: String in ids:
		var service := _service()
		var state: int = service.level_state(id) if service != null else (
			REVEALED if world.access.allowed(id) else LOCKED
		)
		if id == clearing and state == REVEALED:
			state = OPEN
		next.append(state)
	if next == levels:
		return
	levels = next
	material.set_shader_parameter("levels", levels)
	_present_marks()

## The fog state of a level.
func state_of(id: String) -> int:
	return levels[ids.find(id) + 1] if id in ids else NONE

func _awoken(id: String) -> void:
	if _wants_reduced():
		refresh_masks()
		return
	clearing = id
	clear_time = 0.0
	refresh_masks()

## A reload shows the final picture at once.
func settle() -> void:
	clearing = ""
	clear_time = 0.0
	refresh_masks()

## How far the lifting fog has cleared, in world units.
func clear_radius() -> float:
	if clearing.is_empty():
		return 0.0
	var t := clampf(clear_time / CLEAR_SECONDS, 0.0, 1.0)
	return 96.0 + CLEAR_REACH * t * t * t

func _wants_reduced() -> bool:
	return bool(world.get_node("/root/PlayerSave").data.extras.get("level1_reduced_effects", false))

func _drawn_player() -> Vector2:
	return world.player.global_position - Vector2(0, world.player._display_floor + 16.0)

func _draw() -> void:
	if world != null:
		draw_rect(Rect2(Vector2(0, TOP), EXTENT), Color.WHITE)

func _process(delta: float) -> void:
	if world == null:
		return
	reduced = _wants_reduced()
	if reduced and not clearing.is_empty():
		settle()
	if not reduced and not get_tree().paused:
		clock += delta
	if not clearing.is_empty() and not get_tree().paused:
		clear_time += delta
		if clear_time >= CLEAR_SECONDS:
			settle()
	material.set_shader_parameter("player", _drawn_player())
	material.set_shader_parameter("clearing", ids.find(clearing) + 1 if not clearing.is_empty() else 0)
	material.set_shader_parameter("clear_radius", clear_radius())
	_present_marks()

# ---------------------------------------------------------------- maps

## Ground position on the map picture, 0 to 1.
static func on_map(ground: Vector2) -> Vector2:
	return (ground - Vector2(0, TOP)) / EXTENT

## Whether the map shows this place (its fog is gone).
func shows(ground: Vector2) -> bool:
	return state_of(world.access.region_at(ground)) == REVEALED

## Marks for both maps. Nothing in a closed level but its beacon, once the level is open.
func marks() -> Array:
	var result: Array = []
	for model in world.geometry.models:
		for station: Dictionary in model.data.stations:
			if station.kind not in ["professor", "checkpoint", "exit"] or state_of(station.subregion) != REVEALED:
				continue
			result.append(
				{
					"id": station.id,
					"kind": station.kind,
					"ground": model.v(station.ground_xy),
					"level": station.subregion
				}
			)
	var service := _service()
	if service != null:
		for id: String in service.sites:
			var state := state_of(id)
			if state == REVEALED or (id == clearing and state == OPEN):
				result.append({"id": id, "kind": "waypoint", "ground": service.sites[id].ground, "level": id})
			elif state == OPEN:
				result.append({"id": id, "kind": "asleep", "ground": service.sites[id].ground, "level": id})
	return result

## Everything the minimap draws, in one record.
func minimap_state() -> Dictionary:
	var heading: Vector2 = world.input_adapter.emitter.FACINGS.get(world.player._facing, Vector2.DOWN)
	var value := {"map": map_texture, "levels": levels, "center": world.player.position, "marks": marks(),
		"heading": heading.angle(), "pulse": 0.0 if reduced else clock}
	# The place of the current task, and the way to it.
	var guide: Node = world.get("guide")
	if guide != null and not guide.target.is_empty():
		value.target = guide.target
		value.way = guide.way()
	return value

## Everything the full map draws, as plain data.
func map_state() -> Dictionary:
	var value := minimap_state()
	value.player = world.player.position
	var lands: Dictionary = map_texture.get_meta("lands", {}) if map_texture != null else {}
	value.places = world.access.rows.map(func(row: Dictionary) -> Dictionary:
		var polygon: PackedVector2Array = world.access.polygons[row.id]
		var middle := Vector2.ZERO
		for point in polygon: middle += point / polygon.size()
		# The middle of the land itself, and its box: a level's border runs far out over the sea.
		var land: Array = lands.get(row.id, [])
		var box := Rect2()
		if land.size() == 6: middle = Vector2(land[0], land[1]); box = Rect2(land[2], land[3], land[4], land[5])
		return {"id": row.id, "name": row.name, "at": middle, "box": box, "polygon": polygon, "state": state_of(row.id), "done": world.access.completed(row.id)})
	return value
