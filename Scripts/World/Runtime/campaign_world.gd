class_name CampaignWorld
extends "res://Scripts/World/Navigation/connected_world.gd"
## The world the player plays in: the main scene's script. It connects the levels to the shared services such as
## guide, weather, light and story.

const DISTRICT = preload("res://Scripts/World/Runtime/authored_district.gd")
const RIVERS = preload("res://Scripts/World/Terrain/river_course.gd")
const GROUND = preload("res://Scripts/World/Terrain/cube_ground_art.gd")
const WEATHER = preload("res://Scripts/World/Weather/weather_layer.gd")
const WILDLIFE = preload("res://Scripts/World/Wildlife/wildlife_layer.gd")
const LIGHTS = preload("res://Scripts/World/Lighting/light_service.gd")
const GUIDE = preload("res://Scripts/World/Navigation/guide_service.gd")
const LIGHT_PASS = preload("res://Scripts/World/Lighting/light_pass.gd")
const TRAIL_DRESSING = preload("res://Scripts/World/Art/trail_dressing.gd")
const PUZZLE_FEEDBACK = preload("res://Scripts/World/Effects/puzzle_feedback.gd")

const GEOMETRY_MODELS := [
	preload("res://Scripts/World/Zone1/zone1_geometry.gd"),
	preload("res://Scripts/World/Zone2/zone2_geometry.gd"),
	preload("res://Scripts/World/Zone3/zone3_geometry.gd")
]
var lights: Node
var guide: Node2D
var light_pass: Node2D
var trail_dressing: Node
var puzzle_feedback: Node
const PROVIDERS := {
	"Z1L1": ["MeltingGarden/melting_garden_world", "bind_garden"],
	"Z1L2": ["FrozenMill/frozen_mill_world", "bind_mill"],
	"Z1L3": ["Stillwater/stillwater_world", "bind_crossing"],
	"Z1L4": ["Canal/canal_world", "bind_canal"],
	"Z1L5": ["Workshop/workshop_world", "bind_workshop"],
	"Z1L6": ["FrozenDock/frozen_dock_world", "bind_dock"],
	"Z2L1": ["SunlitLanding/sunlit_landing_world", "bind_sunlit"],
	"Z2L2": ["DryingOrchard/drying_orchard_world", "bind_orchard"],
	"Z2L3": ["Dewglass/dewglass_world", "bind_dewglass"],
	"Z2L4": ["ReturningStream/returning_stream_world", "bind_stream"],
	"Z2L5": ["Steamworks/steamworks_garden_world", "bind_steamworks"],
	"Z2L6": ["SkybridgeEngine/skybridge_engine_world", "bind_skybridge"],
	"Z3L1": ["ParticleLab/vanishing_ice_lab_world", "bind_vanishing_lab"],
	"Z3L2": ["HeatLedger/sample_sorting_world", "bind_sorting_room"],
	"Z3L3": ["DiagramDoor/frostprint_world", "bind_frostprint"],
	"Z3L4": ["ReversibleCircuit/reversible_frost_world", "bind_reversible_frost"],
	"Z3L5": ["Observatory/observatory_world", "bind_observatory"],
	"Z3L6": ["PhaseworksCore/phaseworks_core_world", "bind_core"]
}
const REGION_MARGIN := 1200.0
var entry_authorized := false
var district_bounds: Dictionary = {}
var nearby_districts: Dictionary = {}
var last_activation_position := Vector2(INF, INF)
var draw_terrain := true

## Neighbouring levels share their border corners, but the scene stores some of them a hundredth of a unit apart. That
## hairline belongs to no level, so world_access.gd stopped the explorer along the whole border (Z3L1 to Z3L6 and Z3L5).
## Corners this close become one corner.
const SEAM := 0.5

func _ready() -> void:
	draw_terrain = DisplayServer.get_name() != "headless"
	initialize_common_world()
	if get_node("/root/PlayerSave").world_entry_request.is_empty():
		_entry_unavailable.call_deferred()

func _apply_menu_entry() -> void:
	var profile := get_node("/root/PlayerSave")
	var resume := take_menu_entry()
	var id := str(resume.get("subregion", ""))
	if demonstration_mode or development_preview or not REGISTRY.can_enter_campaign(profile, id):
		_entry_unavailable()
		return
	restoration_pending = true
	_composing = true
	var continuing: bool = resume.continue_campaign
	if continuing:
		profile.begin_campaign_continue(resume)
	if not _bind_authored_map(profile):
		if continuing:
			profile.finish_campaign_continue(false)
		_entry_unavailable()
		return
	waypoints = WAYPOINTS.new()
	waypoints.name = "Waypoints"
	add_child(waypoints)
	waypoints.bind(self)
	landmarks = LANDMARKS.new()
	landmarks.name = "Landmarks"
	add_child(landmarks)
	landmarks.bind(self)
	# Lamps on the way to each level's goals (light_service.gd).
	lights = LIGHTS.new()
	lights.name = "Lights"
	add_child(lights)
	lights.bind(self)
	# The world's light, ambient per district and the nearest lights, one pass over the picture (light_pass.gd).
	light_pass = LIGHT_PASS.new()
	add_child(light_pass)
	light_pass.bind(self)
	# The Vale's foliage bends in the wind; the explorer leaves footprints that fade.
	var wind: Node = preload("res://Scripts/World/Effects/foliage_wind.gd").new()
	add_child(wind)
	wind.bind(self)
	var footprints: Node2D = preload("res://Scripts/World/Effects/footprints.gd").new()
	add_child(footprints)
	footprints.bind(self)
	# Small groups of the level's own dressing beside long plain stretches of trail (trail_dressing.gd).
	trail_dressing = TRAIL_DRESSING.new()
	trail_dressing.name = "TrailDressing"
	add_child(trail_dressing)
	trail_dressing.bind(self)
	# A right step and a wrong try sound and look different (puzzle_feedback.gd). Levels call said(line).
	puzzle_feedback = PUZZLE_FEEDBACK.new()
	puzzle_feedback.name = "PuzzleFeedback"
	add_child(puzzle_feedback)
	puzzle_feedback.bind(self)
	sync_permissions()
	# Location authority is available only once the real title request has been consumed.
	entry_authorized = true
	var restored := restore_saved_world(access, not continuing, id if continuing else "")
	if continuing:
		profile.finish_campaign_continue(restored)
	if not restored:
		entry_authorized = false
		_entry_unavailable()
		return
	waypoints.remember()
	map_provider = MAP.new()
	map_provider.name = "AtmosphericFog"
	add_child(map_provider)
	map_provider.bind(self)
	# The way to the current task, in the world and on both maps (guide_service.gd).
	guide = GUIDE.new()
	guide.name = "Guide"
	add_child(guide)
	guide.bind(self)
	profile.changed.connect(sync_permissions)
	profile.restored.connect(sync_permissions)
	profile.restored.connect(map_provider.settle)
	_composing = false
	input_adapter.refresh()

func _bind_authored_map(profile: Node) -> bool:
	var polygons := {}
	for index in GEOMETRY_MODELS.size():
		var model: RefCounted = GEOMETRY_MODELS[index].new()
		model.data = {"regions": [], "stations": [], "equipment": [], "exploration_stops": [],
			"sources": [], "trails": [], "local_branches": [], "review_routes": [], "chambers": []}
		models.append(model)
		var zone := get_node("GroundSort/Zone%d" % (index + 1))
		professors.append(zone.get_node("SharedProfessorZ%d" % (index + 1)))
	for id in REGISTRY.CAMPAIGN_DISTRICTS:
		var district := get_node_or_null(REGISTRY.CAMPAIGN_DISTRICTS[id])
		if not district is DISTRICT or district.owner != self or district.subregion_id != id \
				or not district.frame_valid():
			last_error = "Missing authored district " + id
			return false
		var model: RefCounted = models[int(id.substr(1, 1)) - 1]
		district.append_geometry(model)
		var polygon: PackedVector2Array = district.permission_polygon()
		polygons[id] = polygon
		district_bounds[id] = model.box_of(polygon)
		chunks[district.chunk_id] = district
		var live_art := Node2D.new()
		live_art.name = "LiveArt"
		live_art.y_sort_enabled = true
		live_art.position = -district.ground_origin
		district.add_child(live_art)
		source_bodies.merge(district.source_bodies)
		gate_bodies.append_array(district.gate_bodies)
		permissions[id] = district.permission_bodies
		for prop in district.get_node("Scenery").get_children():
			# Trees and plants where the river runs now.
			if RIVERS.drowned(prop.global_position):
				prop.free()
				continue
			props.append(prop)
			var art := prop.get_node_or_null("Visuals/Artwork") as Sprite2D
			if art != null:
				prop_art.attach_known(art)
	_close_seams(polygons)
	access = ACCESS.new()
	access.bind(profile, false, polygons)
	geometry = GEOMETRY.new()
	geometry.bind(models, access)
	for index in models.size():
		DISTRICT.prepare_terrain(models[index])
		_load_zone_kit(index)
	_bind_ground()
	_bind_weather()
	_bind_wildlife()
	_read_connections()
	for district in chunks.values():
		for room in district.get_children().filter(func(child): return child.has_meta("room")):
			room.bind_authored()
			room_cutaway.add_room(room)
			for polygon in room.walls:
				geometry.room_solids.append({"owner": room, "polygon": polygon})
		for prop in district.get_node("Scenery").get_children():
			if prop.has_meta("solid_half"):
				add_solid(prop, prop.global_position, prop.get_meta("solid_half"))
		_bind_chunk_travel(district)
		_mount_learning_provider(district)
		if not is_instance_valid(district.runtime_provider):
			last_error = "Cannot bind authored provider " + district.subregion_id
			return false
	return true

static func _close_seams(polygons: Dictionary) -> void:
	var corners: Array[Vector2] = []
	for id in polygons:
		var polygon: PackedVector2Array = polygons[id]
		for i in polygon.size():
			var shared := false
			for corner in corners:
				if corner.distance_to(polygon[i]) < SEAM:
					polygon[i] = corner
					shared = true
					break
			if not shared:
				corners.append(polygon[i])
		polygons[id] = polygon

## Makes a house solid: nobody walks through its footprint, a diamond this far from the middle to each corner.
func add_solid(house: Node2D, at: Vector2, half: Vector2) -> void:
	var footprint := PackedVector2Array(
		[at - Vector2(half.x, 0), at - Vector2(0, half.y), at + Vector2(half.x, 0), at + Vector2(0, half.y)]
	)
	add_solid_shape(house, footprint)

## Makes an outline solid, both for the ground rules and for the explorer's body. One without the other lets a walker in.
func add_solid_shape(thing: Node2D, outline: PackedVector2Array) -> void:
	geometry.room_solids.append({"owner": thing, "polygon": outline})
	_body(outline, 1, "Solid_" + thing.name)

## The node of a level that holds its live artwork.
func district_art_parent(district: Node) -> Node2D:
	return district.get_node("LiveArt")

func _load_zone_kit(index: int) -> void:
	var number := index + 1
	var base := "res://assets/zones/zone_%d/world_v1/" % number
	kits.append(load(base + "kit_atlas.tres"))
	var catalog: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(base + "kit_catalog.json"))
	var entries := {}
	for entry in catalog.entries:
		if not entries.has(entry.group):
			entries[entry.group] = entry
		entries[entry.id] = entry
	catalogs.append(entries)

## One painter draws all three zones, so their borders blend and nearer ground covers farther ground.
func _bind_ground() -> void:
	var ground: Node2D = GROUND.new()
	ground.name = "Terrain"
	add_child(ground)
	if draw_terrain:
		ground.configure_all(models, GROUND.BIOMES, models.map(func(model): return model.data.review_routes))
		ground.follow_effects(get_node("/root/PlayerSave"))
		var cover: Node2D = preload("res://Scripts/World/Runtime/cover_fade.gd").new()
		cover.name = "CoverFade"
		add_child(cover)
		cover.bind(self, ground.surface)
	art_layers.append(ground)

## The weather of the level the explorer is in (weather_layer.gd).
func _bind_weather() -> void:
	var weather: Node2D = WEATHER.new()
	add_child(weather)
	weather.bind(self)

## Small animals near the explorer, sorted with the people and props (wildlife_layer.gd).
func _bind_wildlife() -> void:
	var wildlife: Node2D = WILDLIFE.new()
	get_node("GroundSort").add_child(wildlife)
	wildlife.bind(self)

func _read_connections() -> void:
	for line in $Connections.get_children():
		var record: Dictionary = line.get_meta("connection").duplicate()
		var path: PackedVector2Array = line.global_transform * line.points
		var start: Vector2 = line.get_node("Source").global_position
		var destination: Vector2 = line.get_node("Destination").global_position
		path[0] = start
		path[-1] = destination
		record.source_anchor = DISTRICT.coordinates(start)
		record.destination_anchor = DISTRICT.coordinates(destination)
		record.polyline = RIVERS.trail(record.id, DISTRICT.points(path))
		connections.append(record)

func _learning_provider_spec(id: String) -> Array:
	var spec: Array = PROVIDERS.get(id, [])
	return [] if spec.is_empty() else ["res://Scripts/World/Zone%s/%s.gd" % [id.substr(1, 1), spec[0]], spec[1]]

func _zone1_provider_spec(id: String) -> Array:
	return PROVIDERS.get(id, []) if id.begins_with("Z1") else []

func _skybridge_enabled() -> bool:
	return entry_authorized

## Whether moving about is saved. Previews and tests do not write.
func writes_navigation() -> bool:
	return entry_authorized and not development_preview and not demonstration_mode

## Whether the save allows entering this level.
func registered_district(id: String) -> bool:
	return REGISTRY.can_enter_campaign(get_node("/root/PlayerSave"), id)

## Adds a level's land and things to the world.
func mount_chunk(_chunk: Node2D) -> bool:
	return false

## Takes a level out of the world. The active one stays.
func unmount_chunk(_id: String) -> bool:
	return false

## The world position of a level's checkpoint.
func checkpoint_anchor(id: String, checkpoint: String) -> Vector2:
	var path: NodePath = REGISTRY.CAMPAIGN_DISTRICTS.get(id, NodePath())
	if path.is_empty():
		return super.checkpoint_anchor(id, checkpoint)
	var marker := get_node_or_null(str(path) + "/Layout/Checkpoints/" + checkpoint) as Marker2D
	return marker.global_position if marker else Vector2(INF, INF)

func _physics_process(delta: float) -> void:
	if entry_authorized and not restoration_pending:
		if player.position.distance_to(last_activation_position) >= 80.0:
			_update_nearby(player.position)
		super._physics_process(delta)

## Makes a level the active one, with the explorer at the given place. False when it is locked.
func activate(id: String, at: Vector2) -> bool:
	if not access.allowed(id):
		return false
	_update_nearby(at)
	if super.activate(id, at):
		return true
	_update_nearby(player.position)
	return false

func _update_nearby(at: Vector2) -> void:
	last_activation_position = at
	for id in district_bounds:
		var nearby: bool = district_bounds[id].grow(REGION_MARGIN).has_point(at)
		if nearby_districts.get(id) == nearby:
			continue
		nearby_districts[id] = nearby
		chunks[id + ".shell"].set_nearby(nearby)
	for index in art_layers.size():
		art_layers[index].visible = draw_terrain

## Saves the explorer's place and goes to the title menu. False when saving failed.
func save_and_menu() -> bool:
	if not get_node("/root/PlayerSave").world_navigation_source(self, active_subregion_id):
		return false
	return super.save_and_menu()
