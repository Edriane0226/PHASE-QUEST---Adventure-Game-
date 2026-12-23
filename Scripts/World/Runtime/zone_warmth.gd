extends Node2D
## Zone 1 only: the cold drains the warmth meter. Heat refills it: an awake beacon, a lit heater a level names
## through warm_points(), or the inside of a shelter. At 0% the player goes back to the newest checkpoint,
## the same way as a fall. Zones 2 and 3 keep the meter full.
const ZONE := "melting_and_freezing"
## Full to empty in this many seconds of cold.
const DRAIN_SECONDS := 180.0
## Warmth gained per second near heat.
const REFILL := 20.0
## Ground distance at which a beacon warms.
const BEACON_REACH := 80.0
## Warning shown once when the meter falls to this.
const LOW := 25.0
const HEAT_FX = preload("res://Scripts/World/Art/heat_effects.gd")
var world: Node2D
var near_heat := false
var _warned := false
var _freezing := false
var _effects: Node2D

func bind(host: Node2D) -> void:
	world = host
	_effects = HEAT_FX.new()
	_effects.name = "WarmthSources"
	host.add_child(_effects)

func applies() -> bool:
	return world.SAVE_ZONE == ZONE

## Every place that gives warmth now: {at (ground), radius}.
func sources() -> Array:
	var result: Array = []
	var waypoints: Node = world.get("waypoints")
	if is_instance_valid(waypoints):
		for id: String in waypoints.sites:
			if waypoints.awake.has(id):
				result.append({"at":waypoints.sites[id].ground,"lift":float(waypoints.sites[id].height),"radius":BEACON_REACH,"draw":true})
	var provider: Node = world.learning_provider()
	if provider != null and provider.has_method("warm_points"):
		for point: Dictionary in provider.warm_points(): result.append(point)
	return result

func _sheltered() -> bool:
	var cutaway: Node = world.get("room_cutaway")
	return is_instance_valid(cutaway) and not str(cutaway.get("occupied_id")).is_empty()

func _process(delta: float) -> void:
	_effects.clear()
	if not is_instance_valid(world) or not is_instance_valid(world.player): return
	if not applies():
		_warned = false
		return
	var here: Vector2 = world.player.position
	near_heat = _sheltered()
	for source: Dictionary in sources():
		var at: Vector2 = source.at
		# Reach is a circle on the ground, so it is twice as wide as tall on screen, like the drawn ring.
		if _ground_distance(here,at) <= float(source.radius): near_heat = true
		# Beacons get a heat halo whenever they are on screen, so the player learns where warmth is.
		if source.get("draw",false) and here.distance_to(at) < 600.0:
			var lifted := at-Vector2(0,float(source.get("lift",0.0)))
			_effects.heats.append({"at":lifted+Vector2(0,-30),"ground":lifted,"strength":0.8,"radius":24.0,"range":float(source.radius)})
	_effects.still = is_instance_valid(world.prop_art) and world.prop_art.reduced
	if not world.player_controls_allowed() or world.dead or _freezing: return
	var before: float = world.warmth
	if near_heat:
		world.warmth = minf(100.0,world.warmth+REFILL*delta)
		if world.warmth > LOW+10.0: _warned = false
	else:
		world.warmth = maxf(0.0,world.warmth-100.0/DRAIN_SECONDS*delta)
	if before > LOW and world.warmth <= LOW and not _warned:
		_warned = true
		world.input_adapter.feedback = "You are getting cold. Find heat: an awake beacon, a lit heater or a shelter."
		world.input_adapter.refresh()
	if world.warmth <= 0.0: _freeze()
	elif ceili(before) != ceili(world.warmth) and world.hud.has_method("show_warmth"): world.hud.show_warmth(world.warmth)

## Too cold: back to the newest checkpoint, as after a fall. The checkpoint restores full warmth.
func _freeze() -> void:
	_freezing = true
	world.input_adapter.feedback = "Too cold. Back to the last checkpoint to warm up."
	world.traversal_fall()
	world.warmth = 100.0
	_warned = false
	_freezing = false
	world.input_adapter.refresh()

static func _ground_distance(a: Vector2, b: Vector2) -> float:
	return Vector2(a.x-b.x,(a.y-b.y)*2.0).length()
