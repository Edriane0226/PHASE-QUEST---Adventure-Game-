class_name WaypointService
extends Node
## One beacon for each level. Waking it lifts that level's fog for good and allows travel between awake beacons.
## Entry stays with world_access.gd. Writes the save first, and changes nothing when the write fails.

const RECORD := preload("res://Scripts/Content/Campaign/world_waypoints.gd")
const BEACON := preload("res://Scripts/World/Art/sheet_prop.gd")
const ANCHOR := preload("res://Scripts/World/Runtime/grounded_visual.gd")

signal awoken(id: String)
signal changed
const BEACON_SHEET := "res://assets/pixel_v1/world/waypoint"
const REACH := 46.0
const LANDING := 34.0
const REFUSED := "The beacon could not be saved. Nothing changed. Try again."
enum {NONE, ZONE_LOCKED, LOCKED, OPEN, REVEALED}
var world: Node
var profile: Node
var awake: Dictionary = {}
var sites: Dictionary = {}
var writable := true
var _pending: Array = []

## Connects this object to the parts of the game it works with. Call it once, before use.
func bind(host: Node) -> void:
	world = host
	profile = host.get_node("/root/PlayerSave")
	for chunk: Node2D in world.chunks.values():
		var marker := chunk.get_node_or_null("Layout/Waypoint") as Marker2D
		if marker != null:
			_build(chunk, marker)
	_read()
	profile.restored.connect(_restored)

func _build(chunk: Node2D, marker: Marker2D) -> void:
	var ground: Vector2 = marker.global_position
	var height := float(world.geometry.height_record(ground).get("height", 0.0))
	var lane := PackedVector2Array()
	var line := marker.get_node_or_null("Lane") as Line2D
	if line != null:
		lane = line.global_transform * line.points
	var anchor: Node2D = ANCHOR.new()
	anchor.name = "Waypoint"
	anchor.position = ground
	anchor.elevation = height
	world.district_art_parent(chunk).add_child(anchor)
	var touch := Marker2D.new()
	touch.name = "WaypointTouch"
	touch.position = ground - chunk.ground_origin - Vector2(0, height)
	touch.set_meta("ground_xy", ground)
	chunk.add_child(touch)
	sites[chunk.subregion_id] = {
		"ground": ground,
		"height": height,
		"lane": lane,
		"touch": touch,
		"anchor": anchor,
		"beacon": BEACON.attach(world.prop_art, anchor, BEACON_SHEET, "asleep")
	}

# ---------------------------------------------------------------- state

func _read() -> void:
	writable = RECORD.supported(profile.data.extras.get(RECORD.KEY))
	awake.clear()
	_pending.clear()
	var stored: Array = RECORD.stored(profile.data)
	for id: String in stored:
		awake[id] = true
	for id: String in RECORD.earned(profile.data, profile.WORLD_SAVE):
		if not awake.has(id):
			_pending.append(id)
		awake[id] = true
	_present()

func _restored() -> void:
	_read()
	changed.emit()

## Keeps what an older save already proves. A failed write leaves it for the next visit.
func remember() -> void:
	if not writable or profile.read_only or (_pending.is_empty() and profile.data.extras.has(RECORD.KEY)):
		return
	if _write(_pending):
		_pending.clear()

func _write(ids: Array) -> bool:
	if not writable or profile.read_only:
		return false
	var had: bool = profile.data.extras.has(RECORD.KEY)
	var previous: Variant = profile.data.extras.get(RECORD.KEY)
	profile.data.extras[RECORD.KEY] = RECORD.with(profile.data, ids)
	if profile.save_profile():
		return true
	if had:
		profile.data.extras[RECORD.KEY] = previous
	else:
		profile.data.extras.erase(RECORD.KEY)
	return false

## Whether a level's beacon is awake. A level without one counts as awake.
func is_awake(id: String) -> bool:
	return not sites.has(id) or awake.has(id)

## What the fog and the maps show. Never asked for permission.
func level_state(id: String) -> int:
	if not world.access.allowed(id):
		return LOCKED if world.access.rows.any(
			func(row: Dictionary) -> bool: return row.id.left(2) == id.left(2) and world.access.allowed(row.id)
		) else ZONE_LOCKED
	return REVEALED if is_awake(id) else OPEN

func _present() -> void:
	for id: String in sites:
		sites[id].beacon.set_state("awake" if awake.has(id) else "asleep")

# ---------------------------------------------------------------- waking

func _free_hands() -> bool:
	var player: Node2D = world.player
	return not player.carrying and player.jump_elapsed < 0 and player.action_elapsed < 0

## Whether the explorer stands at the level's beacon.
func at_beacon(id: String) -> bool:
	return sites.has(id) and world.player.position.distance_to(sites[id].ground) <= REACH

## Whether the explorer can wake this beacon now.
func can_wake(id: String) -> bool:
	return (id == world.active_subregion_id and world.access.allowed(id) and at_beacon(id) and not awake.has(id)
		and _free_hands() and world.player_controls_allowed() and world.writes_navigation())

func wake(id: String) -> bool:
	if not can_wake(id):
		return false
	if not _write(_pending + [id]):
		world.input_adapter.feedback = REFUSED
		return false
	_pending.clear()
	awake[id] = true
	world.input_adapter.feedback = ""
	sites[id].beacon.set_state("awake")
	awoken.emit(id)
	changed.emit()
	return true

## The game's ending: the Hush lifts everywhere, so every beacon wakes at once. Writes the save first; a failed write
## changes nothing.
func wake_all() -> bool:
	var asleep: Array = sites.keys().filter(func(id: String) -> bool: return not awake.has(id))
	if asleep.is_empty():
		return true
	if not _write(_pending + asleep):
		return false
	_pending.clear()
	for id: String in asleep:
		awake[id] = true
		sites[id].beacon.set_state("awake")
		awoken.emit(id)
	changed.emit()
	return true

## The beacon as the thing to use, for the HUD. {} when out of reach.
func context() -> Dictionary:
	var id: String = world.active_subregion_id
	if not at_beacon(id) or not _free_hands():
		return {}
	if not awake.has(id):
		return {"key": id + ":waypoint", "caption": "Wake the beacon", "target": sites[id].touch, "enabled": true,
			"allowed": can_wake.bind(id), "invoke": wake.bind(id)}
	if not _destinations(id).is_empty():
		return {"key": id + ":waypoint", "caption": "Travel", "target": sites[id].touch, "enabled": true,
			"allowed": func() -> bool: return at_beacon(id) and _free_hands(),
			"invoke": func() -> bool: return world.input_adapter.open_map()}
	return {}

# ---------------------------------------------------------------- travel

func _destinations(from: String) -> Array:
	return sites.keys().filter(
		func(id: String) -> bool: return id != from and awake.has(id) and world.access.allowed(id)
	)

## Why travel is not possible now, in words for the player. Empty when it is.
func travel_reason() -> String:
	var id: String = world.active_subregion_id
	var chunk: Node = world.active_chunk()
	if world.dead or world.hp <= 0 or chunk == null or not world._transit.is_empty():
		return "Travel is not possible now."
	if world.player.carrying:
		return "Put down what you carry before you travel."
	if world.player.jump_elapsed >= 0 or world.player.action_elapsed >= 0:
		return "Stand still before you travel."
	if not awake.has(id) or not at_beacon(id):
		return "Stand at an awake beacon to travel."
	return ""

## Whether there is another awake beacon to travel to.
func can_go() -> bool:
	return not _destinations(world.active_subregion_id).is_empty()

## Whether travel to this beacon is possible now.
func can_travel(id: String) -> bool:
	return travel_reason().is_empty() and id in _destinations(world.active_subregion_id)

## A free place beside a beacon to arrive at.
func landing(id: String) -> Vector2:
	var at: Vector2 = sites[id].ground
	var spots: Array = []
	for k in 16:
		spots.append(at + Vector2.from_angle(PI * 0.5 + k * TAU / 16) * LANDING)
	for spot: Vector2 in spots:
		if world.access.region_at(spot) == id and world.valid_landing(spot):
			return spot
	return Vector2.INF

## Travels to an awake beacon.
func travel(id: String) -> bool:
	if not can_travel(id):
		return false
	var from: String = world.active_subregion_id
	var back: Vector2 = world.player.position
	var spot := landing(id)
	if not spot.is_finite() or not world.activate(id, spot):
		return false
	if profile.enter_world_subregion(world, id):
		return true
	world.activate(from, back)
	world.input_adapter.feedback = "The journey could not be saved. You are back at the beacon."
	return false
