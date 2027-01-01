class_name FrozenMillWorld
extends "res://Scripts/World/Learning/subregion_adapter.gd"
## Z1L2 The Frozen Mill: the rules of the level. Water has to reach the wheel. Part 1 rings the bells (vibration
## breaks the ford ice). Part 2 melts the three lumps of ice in the lower race, nearest the wheel first: a lump melted
## while the one below it is still ice has nowhere to drain, so its water freezes again. Part 3 thaws the sluice's two
## hinges (the iron stays solid) and turns the crank: the river runs down the race, the wheel turns, and the mill
## lowers the bridge and raises the lift. Two camera moves show what each part changed.

const PROGRESS = preload("res://Scripts/World/Zone1/FrozenMill/frozen_mill_progress.gd")
const ANCHOR = preload("res://Scripts/World/Runtime/grounded_visual.gd")
const SHEET_PROP = preload("res://Scripts/World/Art/sheet_prop.gd")
const TOUR = preload("res://Scripts/World/Runtime/camera_tour.gd")
const GLOW = preload("res://Scripts/World/Runtime/interaction_glow.gd")

const BELLS = ["MillDock", "HeatRouteStation", "HeaterCartridge"]

## The three lumps of race ice, nearest the wheel first. The station IDs are kept from the old parts.
const RACE = ["runtime_gear", "runtime_crank", "runtime_brake_shoe"]

## The sluice's two hinges. The station IDs are kept from the old winches.
const HINGES = ["ReflectorA", "ReflectorB"]
const CRANK := "CrankSocket"
const RECORD := "mill_thermal_world"
const ART := "res://assets/pixel_v1/world/mill_"

## Scaldwell says it when the explorer first comes near the wheat stacks (the level's landmark) and the mill still
## stands: two lines in turn, since the feedback line holds only one row of text.
const WHEAT := [
	"Scaldwell: \"That's the valley's whole harvest, waiting to be ground.\"",
	"Scaldwell: \"There's no bread until the mill runs.\"",
]
const WHEAT_REACH := 170.0

## Seconds a refreezing lump shows its pool before it sets again, then the length of its freezing clip.
const POOL_TIME := 0.8
const SET_TIME := 1.2

## How far the device reaches a lump from the yard bank, and a hinge from the walkway.
const RACE_RANGE := 140.0

## Where the device aims on a race lump, over the water: its top. The explorer holds the device high, and with the
## lump's middle (18) the third lump was out of the device's reach (100) from every place on the bank.
const RACE_RISE := 28.0
const HINGE_RANGE := 110.0

## The terrace (5,870-6,220 by 1,560-2,380): closed until the mill runs and its bridge comes down.
const TERRACE := Rect2(5870, 1560, 350, 820)

## The middle of the lower race, where its ice lies; and the bridge deck's height.
const RACE_Y := 2520.0
const BRIDGE_HEIGHT := 60.0

## The parts of the crank (without its rope) and of the sluice that no words or bubble may cover, from their feet.
const CRANK_BOX := Rect2(-17, -60, 34, 62)
const SLUICE_BOX := Rect2(-51, -68, 102, 70)
var pieces: Dictionary = {}
var markers: Dictionary = {}
var points: Dictionary = {}
var _owned_art: Array = []
var _conditional: Array = []
var _gate_bindings: Dictionary = {}
var _bell_time := 0.0
var _retry := 0.0

## The mill wheel on the race where it meets the river. Art only: still until the sluice opens, then turning.
var _wheel: Node2D
var _race_art: Array = []
var _sluice_art: Node2D
var _crank_art: Node2D
var _house_art: Node2D

## The drawbridge over the race: raised until the mill runs, then lowered. Its gate art is not drawn.
var _bridge_art: Node2D

## The door through the race wall: fills the cut while shut, folds up against the wall when open.
var _door_art: Node2D

## Line shaft and race water pieces: {"actor", "at"}; water pieces also carry "lump" (index of the lump they lie on, or
## -1).
var _shaft: Array = []
var _flow_ns: Array = []
var _flow_ew: Array = []

## Lump index to seconds left in its refreeze. Art and timing only; never saved.
var _refreeze: Dictionary = {}

## While a camera move plays, what it shows so far: "wheel", "race" (lower race water) and "upper" (race water).
var _tour: Node
var _tour_view: Dictionary = {}
var _crank_feedback := ""
var _at_contact := false
var _death_seen := false
var _fall_recovery := false
var _note := 0.0

## How many of the WHEAT lines are said.
var _wheat_said := 0

func bind_mill(host: Node2D) -> bool:
	var owner = host.chunks.get("Z1L2.shell")
	if owner == null:
		return false
	for piece in host.props:
		var station: String = piece.get_meta("station_id", "")
		if station.begins_with("Z1L2."):
			pieces[station.trim_prefix("Z1L2.")] = piece
		if str(piece.get_meta("asset_id", "")).begins_with("bell_sequence_"):
			pieces.bell_sequence = piece
	for station in host.models[0].data.stations:
		if station.subregion != "Z1L2":
			continue
		var id: String = station.id.trim_prefix("Z1L2.")
		var at := Vector2(station.ground_xy[0], station.ground_xy[1])
		points[id] = at
		var marker := Marker2D.new()
		marker.position = at - owner.ground_origin - Vector2(0, float(host.raised_surface(at).get("height", 0)))
		marker.set_meta("ground_xy", at)
		owner.add_child(marker)
		markers[id] = marker
	for floor_record in host.models[0].floors:
		if floor_record.region != "Z1L2" or (not floor_record.conditional and not floor_record.has("mill_kind")):
			continue
		for source in host.models[0].data.sources:
			if source.subregion != "Z1L2":
				continue
			for original in source.conditional_floors:
				var poly: PackedVector2Array = host.models[0].polygon(original.polygon, owner.ground_origin)
				if host.models[0].box_of(poly).get_center().distance_to(floor_record.bounds.get_center()) < 1:
					floor_record["mill_kind"] = original.source_path
		_conditional.append(floor_record)
	for name_hint in [
		"CartridgeReturnGate",
		"SluiceGate",
		"MaintenanceGate",
		"FarLandingIce",
		"WalkbackGate",
		"ExitBridgeGate"
	]:
		var path: String = "SolidBarriers/" + name_hint + "/Body"
		var records: Array = []
		var artwork: Array = []
		for b in host.models[0].blockers:
			if b.region == "Z1L2" and b.source_path == path:
				records.append(b)
		for art in host.props:
			# The scene names it maintenance_gate_closed.
			if not str(art.get_meta("asset_id", "")).begins_with("maintenance_gate"):
				continue
			for b in records:
				if art.position.distance_to(b.bounds.get_center()) < 2:
					artwork.append(art)
					break
		_gate_bindings[path] = {"body": host.source_bodies.get("Z1L2:" + path), "records": records, "art": artwork}
	var okay := bind(
		host,
		owner,
		{
			"subregion": "Z1L2",
			"assemblies": [],
			"actions": {},
			"targets": {},
			"items": {},
			"guide_topics": ["melting", "resonance", "balance"]
		}
	)
	if not okay:
		return false
	chunk.checkpoint_provider = self
	# On open yard east of C1, clear of the wheelhouse and the trail.
	_add_marker("help", points.professor_area)
	var authored_exit := owner.get_node_or_null("Layout/Exit") as Marker2D
	var exit_xy: Array = REGISTRY.definition("Z1L2").get("exit", [5810, 1523])
	points.exit = authored_exit.global_position if authored_exit else Vector2(exit_xy[0], exit_xy[1])
	_add_marker("exit", points.exit)
	_build_art(owner)
	return true

## Art for the race, the sluice, the crank, the wheel, the wheelhouse, the line shaft and the race water.
## Places come from the station points and from markers and lines under the district's Layout.
func _place(at: Vector2, base: String, state: String, height := NAN) -> Node2D:
	var anchor = ANCHOR.new()
	anchor.position = at
	anchor.elevation = height if is_finite(height) else float(world.raised_surface(at).get("height", 0))
	world.district_art_parent(chunk).add_child(anchor)
	_owned_art.append(anchor)
	return SHEET_PROP.attach(world.prop_art, anchor, base, state)

func _keep_clear(anchor: Node2D, box: Rect2) -> void:
	anchor.set_meta(GLOW.BOX, box)
	anchor.add_to_group(GLOW.KEEP_CLEAR)

func _layout_point(owner: Node, name: String, fallback: Vector2) -> Vector2:
	var node := owner.get_node_or_null("Layout/" + name) as Node2D
	return node.global_position if node else fallback

func _layout_line(owner: Node, name: String) -> PackedVector2Array:
	var line := owner.get_node_or_null("Layout/" + name) as Line2D
	var result := PackedVector2Array()
	if line:
		for p in line.points:
			result.append(line.to_global(p))
	return result

## Points every step units along a line, starting half a step in.
static func along(line: PackedVector2Array, step: float) -> Array:
	var result: Array = []
	var carry := step * .5
	for i in range(1, line.size()):
		var a := line[i - 1]
		var b := line[i]
		var length := a.distance_to(b)
		var t := carry
		while t <= length:
			result.append({"at": a.lerp(b, t / length), "ns": absf(b.y - a.y) > absf(b.x - a.x)})
			t += step
		carry = t - length
	return result

func _build_art(owner: Node) -> void:
	points.wheel = _layout_point(owner, "Wheel", Vector2(5000, 2520))
	points.sluice = _layout_point(owner, "Sluice", (points.ReflectorA + points.ReflectorB) * .5)
	points.wheelhouse = _layout_point(owner, "Wheelhouse", Vector2(5060, 2385))
	points.bridge = _layout_point(owner, "Bridge", Vector2(5790, 2255))
	_wheel = _place(points.wheel, ART + "wheel", "stopped")
	# Anchored on the deck's north edge (its pivot is 37 above the middle), so anyone on the deck draws in front of it.
	# The deck is not ground until lowered, so its height is given.
	_bridge_art = _place(points.bridge - Vector2(0, 37), ART + "drawbridge", "raised", BRIDGE_HEIGHT)
	_door_art = _place(_layout_point(owner, "Door", Vector2(5610, 2030)), ART + "door", "closed")
	_house_art = _place(points.wheelhouse, ART + "wheelhouse", "cold")
	# A lump's station stands on the near half of the race, in reach from the yard bank; its ice fills the channel.
	for id in RACE:
		_race_art.append(_place(Vector2(points[id].x, RACE_Y), ART + "race_ice", "frozen"))
	_sluice_art = _place(points.sluice, ART + "sluice", "frozen")
	_keep_clear(_owned_art.back(), SLUICE_BOX)
	_crank_art = _place(points[CRANK], ART + "crank", "locked")
	_keep_clear(_owned_art.back(), CRANK_BOX)
	markers[CRANK].set_meta("glow_on", _owned_art.back())
	for piece in along(_layout_line(owner, "MillShaft"), 40.0):
		_shaft.append(
			{"actor": _place(piece.at, ART + ("shaft_ns" if piece.ns else "shaft_ew"), "still"), "at": piece.at}
		)
	var upper := _layout_line(owner, "RaceFlowNS")
	var lower := _layout_line(owner, "RaceFlowEW")
	if upper.size() > 1:
		points.race_head = upper[0]
		points.race_corner = upper[upper.size() - 1]
	for piece in along(upper, 48.0):
		_flow_ns.append({"actor": _place(piece.at, ART + "flow_ns", "still"), "at": piece.at, "lump": -1})
	for piece in along(lower, 48.0):
		var lump := -1
		for i in RACE.size():
			if absf(piece.at.x - points[RACE[i]].x) <= 64:
				lump = i
		_flow_ew.append({"actor": _place(piece.at, ART + "flow_ew", "still"), "at": piece.at, "lump": lump})

func _add_marker(id: String, at: Vector2) -> void:
	var marker := Marker2D.new()
	marker.position = at - chunk.ground_origin - Vector2(0, float(world.raised_surface(at).get("height", 0)))
	marker.set_meta("ground_xy", at)
	chunk.add_child(marker)
	markers[id] = marker
	points[id] = at

func _add_sign(id: String, at: Vector2, size: float) -> void:
	if not markers.has(id):
		_add_marker(id, at)
	var anchor = ANCHOR.new()
	anchor.position = at
	anchor.elevation = float(world.raised_surface(at).get("height", 0))
	world.district_art_parent(chunk).add_child(anchor)
	var sprite := Sprite2D.new()
	sprite.texture = load("res://assets/zones/zone_1/flat_v1/props/sign.tres")
	sprite.offset = Vector2(0, -194)
	sprite.scale = Vector2.ONE * size
	anchor.visuals.add_child(sprite)
	_owned_art.append(anchor)
	SHEET_PROP.cover(world.prop_art, sprite, "res://assets/pixel_v1/world/sign", "idle")

## The view position of a ground point: where the camera should look.
func _view(at: Vector2) -> Vector2:
	return chunk.to_global(at - chunk.ground_origin - Vector2(0, float(world.raised_surface(at).get("height", 0))))

## The state of a level nobody has touched yet: every part and item at its start.
func default_state() -> Dictionary:
	var run: Dictionary = store.data.active_run
	var saved: Dictionary = run.get("state", {}) if store.WORLD_SAVE.region_for_run(run) == "Z1L2" else {}
	return PROGRESS.migrate(saved, store.is_level_complete("melting_and_freezing", 2))

func _supported_state(raw: Variant) -> bool:
	return store.data.active_run.get("state", {}).get(RECORD, 1) == 1 and PROGRESS.supported(raw)

## An old save holds the Mill's state at workshop version 1. Upgrade it before the adapter reads it; the next commit
## saves it.
func refresh_binding() -> void:
	if store != null:
		var saved: Variant = store.data.active_run.get("state")
		if saved is Dictionary and saved.get(STATE_KEY) is Dictionary:
			saved[STATE_KEY] = PROGRESS.upgrade(saved[STATE_KEY])
	super.refresh_binding()

## The run's saved state with this level's part replaced by next (or by the current one). It is a copy.
func snapshot(next: Dictionary = {}) -> Dictionary:
	var value: Dictionary = _state if next.is_empty() else next
	var result: Dictionary = store.data.active_run.get("state", {}).duplicate(true)
	result.merge(value.legacy, true)
	result[STATE_KEY] = value.duplicate(true)
	result[RECORD] = 1
	var earned: Array = ["C0"]
	if value.legacy.clear:
		earned.append("C1")
	if value.legacy.latch_thawed:
		earned.append("C2")
	result.checkpoint_progress = store.normalize_checkpoint_progress(
		result.get("checkpoint_progress", {}),
		["C0", "C1", "C2"],
		earned
	)
	for id in earned:
		result.checkpoint_progress = store.unlock_checkpoint(result.checkpoint_progress, id, ["C0", "C1", "C2"])
	result.checkpoint = result.checkpoint_progress.latest_unlocked_checkpoint_id
	result.position = world.player.safe_save_position() - chunk.ground_origin
	return result

## Thermal targets: each lump still frozen, and each hinge still iced. A lump in its refreeze has none until it sets.
func _bind_targets() -> void:
	for target in targets.values():
		if is_instance_valid(target):
			target.queue_free()
	targets.clear()
	_bell_time = 0
	_retry = 0
	for index in range(3):
		if _state.legacy.race[index] == 0 and not _refreeze.has(index):
			_make_target("mill_race_%d" % index, points[RACE[index]], RACE_RISE, RACE_RANGE, "bell_bridge_clear")
	for index in range(2):
		if not _state.legacy.hinges[index]:
			_make_target("mill_hinge_%d" % index, points[HINGES[index]], 30.0, HINGE_RANGE, "race_clear")

func _make_target(id: String, at: Vector2, rise: float, reach: float, flag: String) -> void:
	if targets.has(id) and is_instance_valid(targets[id]):
		targets[id].queue_free()
	var target = TARGET.new()
	chunk.add_child(target)
	target.global_position = at - Vector2(0, float(world.raised_surface(at).get("height", 0)) + rise)
	target.set_meta("ground_xy", at)
	targets[id] = target
	var spec := {
		"id": id,
		"zone": "melting_and_freezing",
		"level": 2,
		"material": "water",
		"process": "melting",
		"allowed_modes": ["thermal"],
		"required_exposure": 4.0,
		"max_range": reach,
		"required_flags": [flag]
	}
	if not target.configure(spec, world, store):
		targets.erase(id)
		target.queue_free()
		return
	target.bind_live_context(
		func(): return {
			"material": "water",
			"state": "solid",
			"amount": 1.0,
			"phase_region": "melting",
			"heat_flow": "in"
		},
		func(): return {
			"bell_bridge_clear": not _state.is_empty() and _state.legacy.clear,
			"race_clear": not _state.is_empty() and _state.legacy.latch_thawed
		}
	)
	target.outcome_ready.connect(func(_outcome): commit_target(target))

## Saves what the Phase Device did to a target of this level. False when the outcome is not this level's.
func commit_target(target: Node) -> bool:
	if not _can_write() or not owns_target(target) or target.verified_outcome(store, world).is_empty():
		return false
	var id: String = target.definition().id
	var next := _state.duplicate(true)
	var s: Dictionary = next.legacy
	var successes: Array = []
	var finished_race := false
	if id.begins_with("mill_race_"):
		var index := int(id.trim_prefix("mill_race_"))
		if index < 0 or index > 2 or s.race[index] != 0 or not s.clear or _refreeze.has(index):
			return false
		if index > 0 and s.race[index - 1] == 0:
			# The lump below is still ice: this water has nowhere to go and freezes again. Nothing is saved.
			_refreeze[index] = POOL_TIME + SET_TIME
			targets.erase(id)
			target.queue_free()
			_think("The water had nowhere to go, so it froze again. Melt the lump by the wheel first.")
			world.get_node("/root/GameAudio").play("freeze_complete")
			present()
			return false
		s.race[index] = 1
		if s.race == [1, 1, 1]:
			s.latch_thawed = true
			s.gear_thawed = true
			finished_race = true
			successes = [{"puzzle": "thaw_sort", "type": "melt_direct", "topic": "melting", "object": "race"}]
	elif id.begins_with("mill_hinge_"):
		var index := int(id.trim_prefix("mill_hinge_"))
		if index < 0 or index > 1 or s.hinges[index] or not s.latch_thawed:
			return false
		s.hinges[index] = true
	else:
		return false
	var events := _events([{"id": "first_thaw", "members": []}, {"id": "four_changes", "members": ["melting"]}], id)
	var okay: bool = store.commit_device_outcome(target, snapshot(next), world, successes, events)
	if not okay:
		_failure("The game couldn't save the melted ice. It will try again.")
		_retry = 1.0
	else:
		world.get_node("/root/GameAudio").play("melt")
		if finished_race:
			_tour_race()
	return okay

func _failure(message: String) -> void:
	last_error = store.last_error
	world.input_adapter.feedback = message + " " + last_error

func _commit(next: Dictionary, successes: Array = [], events: Array = []) -> bool:
	var okay: bool = store.update_run_with_events(snapshot(next), successes, events, world)
	if not okay:
		_failure("The game couldn't save. What you did is kept. Try again.")
	else:
		world.input_adapter.feedback = ""
	return okay

## A short line from the explorer, shown for a few seconds.
func _think(line: String) -> void:
	world.input_adapter.feedback = line
	_note = 4.0
	# Right and wrong tries sound and look different (puzzle_feedback.gd).
	if world.get("puzzle_feedback"):
		world.puzzle_feedback.said(line)

## Called when levels open or close: binds the save if the explorer is here, else shows the level from afar.
func sync_world_permissions() -> void:
	if world.active_chunk() == chunk:
		refresh_binding()
		if active() and not _state.is_empty():
			return
	var saved: Dictionary = store.world_record().get("attempts", {}).get("Z1L2", {}).get("attempt", {}).get("state", {})
	var state: Variant = saved.get(STATE_KEY)
	state = PROGRESS.migrate(
		saved,
		store.is_level_complete("melting_and_freezing", 2)
	) if state == null else PROGRESS.upgrade(state)
	if PROGRESS.supported(state):
		_geometry(state.legacy)

func _gate(path: String, opened: bool) -> void:
	var binding: Dictionary = _gate_bindings[path]
	var body = binding.body
	if is_instance_valid(body):
		body.collision_layer = 0 if opened else 1
	for b in binding.records:
		b.layer = 0 if opened else b.get("original_layer", 1)
	for art in binding.art:
		art.visible = not opened

func _geometry(s: Dictionary) -> void:
	# The old loft gap (FarLandingIce) stays closed: there is no jump to the terrace any more.
	for pair in [
		["CartridgeReturnGate", true],
		["SluiceGate", s.clear],
		["MaintenanceGate", s.latch_thawed],
		["FarLandingIce", false],
		["WalkbackGate", s.walkback_open],
		["ExitBridgeGate", s.sluice_open]
	]:
		_gate("SolidBarriers/" + pair[0] + "/Body", pair[1])
	# The drawbridge is the bridge's picture now; its old gate art would stand on top of it.
	for art in _gate_bindings.get("SolidBarriers/WalkbackGate/Body", {}).get("art", []):
		art.visible = false
	# The ford's ice dam is its picture; its gate art is not drawn either.
	for art in _gate_bindings.get("SolidBarriers/SluiceGate/Body", {}).get("art", []):
		art.visible = false
	# The door and the lift shaft have their own pictures: the door sheet, and the gap with its deck.
	for path in ["SolidBarriers/MaintenanceGate/Body", "SolidBarriers/ExitBridgeGate/Body"]:
		for art in _gate_bindings.get(path, {}).get("art", []):
			art.visible = false
	for floor_record in _conditional:
		# Conditional source floors retain their original polygons. No new support
		# crosses a gap: earned stage toggles only its authored deck.
		var path: String = floor_record.get("mill_kind", "")
		var earned: bool = false if path == "Ground/MaintenanceLanding" else (
			s.walkback_open if path == "Ground/WalkbackBridge" else (
				s.sluice_open and path == "Generated counterweight exit deck"
			)
		)
		floor_record.conditional = not earned

func _art(id: String, asset: String) -> void:
	if not pieces.has(id):
		return
	var texture = world.kits[0].get_meta("tiles", {}).get(asset)
	if texture != null:
		pieces[id].visuals.get_node("Artwork").texture = texture

## The look of each lump: by save state, by heat while it is being warmed, and by its refreeze.
func _race_state(index: int) -> String:
	var s: Dictionary = _state.legacy
	if _refreeze.has(index):
		return "refreezing" if _refreeze[index] > SET_TIME else "frozen"
	if s.race[index] == 1:
		return "clear"
	var target = targets.get("mill_race_%d" % index)
	var heat := 0.0
	if is_instance_valid(target):
		heat = target.exposure() / 4.0
	return "melting_late" if heat >= .5 else ("melting_early" if heat > 0.05 else "frozen")

## Draws the level as its saved state says: things, ground and words. It changes no progress.
func present() -> void:
	if _state.is_empty():
		return
	var s: Dictionary = _state.legacy
	_geometry(s)
	for i in range(3):
		_art(
			BELLS[i],
			[
				"bell_low",
				"bell_mid",
				"bell_high"
			][i] + ("_solved" if s.clear else ("_played" if i < s.bell_count else "_idle"))
		)
	# The bell card ticks each bell rung in order; a wrong bell clears it as the count resets.
	_art("bell_sequence", "bell_sequence_%d" % (3 if s.clear else clampi(int(s.bell_count), 0, 3)))
	_art(
		"ChannelIce",
		"bell_bridge_clear" if s.clear else ("bell_bridge_fractured" if s.furnace_on else "bell_bridge_intact")
	)
	_art("ExitBridge", "freight_lift_secured" if s.sluice_open else "freight_lift_lowered")
	var running: bool = _tour_view.get("running", s.sluice_open)
	for i in _race_art.size():
		if is_instance_valid(_race_art[i]):
			_race_art[i].set_state(_race_state(i))
	if is_instance_valid(_sluice_art):
		var hinge_state := "thawed" if s.hinges == [true, true] else (
			"thawed_a" if s.hinges[0] else ("thawed_b" if s.hinges[1] else "frozen")
		)
		_sluice_art.set_state("raised" if _tour_view.get("raised", s.sluice_open) else hinge_state)
	if is_instance_valid(_crank_art):
		_crank_art.set_state(
			_crank_feedback if not _crank_feedback.is_empty() else ("turned" if s.sluice_open else "locked")
		)
	if is_instance_valid(_wheel):
		_wheel.set_state(_tour_view.get("wheel", "turn" if s.sluice_open else "stopped"))
	if is_instance_valid(_house_art):
		_house_art.set_state("working" if _tour_view.get("running", s.sluice_open) else "cold")
	if is_instance_valid(_bridge_art):
		_bridge_art.set_state("lowered" if _tour_view.get("bridge", s.walkback_open) else "raised")
	if is_instance_valid(_door_art):
		_door_art.set_state("open" if s.latch_thawed else "closed")
	for piece in _shaft:
		piece.actor.set_state("turning" if running else "still")
	for piece in _flow_ns:
		piece.actor.set_state("running" if _tour_view.get("upper", running) else "still")
	for piece in _flow_ew:
		var shown: bool = piece.lump < 0 or (s.race[piece.lump] == 1 and not _refreeze.has(piece.lump))
		piece.actor.get_parent().visible = shown
		piece.actor.set_state("running" if _tour_view.get("race", running) else "still")
	if active():
		_carry()
	chunk.quests = [
		{
			"at": (points[BELLS[0]] + points[BELLS[1]] + points[BELLS[2]]) / 3.0,
			"area": true,
			"text": "Ring the bells: low, middle, high",
			"state": "done" if s.clear else "active"
		},
		{
			"at": points[RACE[maxi(0, s.race.find(0))]],
			"text": "Clear the frozen race to the wheel",
			"state": "done" if s.latch_thawed else "active"
		},
		{
			"at": points[CRANK] if s.hinges == [true, true] else points[HINGES[0 if not s.hinges[0] else 1]],
			"text": "Open the sluice",
			"state": "done" if s.sluice_open else "active"
		}
	]
	# The HUD tracker: the current part, one icon per step, glowing as each is done. A wrong bell lowers the count.
	# Low, middle, high: big to small.
	if not s.clear:
		chunk.set_meta(
			"tracker",
			{
				"title": "Ringing the Bells",
				"steps": ["bell", "bell", "bell"],
				"scales": [1.0, .8, .62],
				"lit": int(s.bell_count)
			}
		)
	elif not s.latch_thawed:
		chunk.set_meta(
			"tracker",
			{"title": "Clearing the Race", "steps": ["ice", "ice", "ice"], "lit": int(s.race.count(1))}
		)
	elif not s.sluice_open:
		chunk.set_meta(
			"tracker",
			{"title": "Opening the Sluice", "steps": ["hinge", "hinge", "crank"], "lit": int(s.hinges.count(true))}
		)
	else:
		chunk.set_meta("tracker", {"title": "The Mill is Running", "steps": ["bell", "ice", "crank"], "lit": 3})
	if not s.clear:
		chunk.tutorial = "Three bells: low, middle, high. Their sound might shake the ice off the crossing."
	elif not s.latch_thawed:
		chunk.tutorial = "Ice fills the race, the channel to the wheel. If I melt some, where will the water go?"
	elif s.hinges != [true, true]:
		chunk.tutorial = "The race is clear, but the river can't get in. What's holding the sluice gate shut?"
	elif not s.sluice_open:
		chunk.tutorial = "The hinges are free of ice. Now turn the crank."
	else:
		chunk.tutorial = "The mill is running. The bridge is down and the lift is up."
	if store.is_level_complete("melting_and_freezing", 2):
		chunk.tutorial = "Follow the trail to Stillwater Crossing."

## Nothing is carried in the Mill any more. An old held part or pin is dropped when the save is upgraded.
func _carry() -> void:
	if is_instance_valid(_held):
		world.player._grip_offsets.erase(_held.get_instance_id())
		_held.get_parent().remove_child(_held)
		_held.queue_free()
		_held = null
	if world.player.carrying:
		world.player.carrying = false
		world.player._sync_carry_socket()

func _reachable(id: String) -> bool:
	# The distance first. Every test here only reads, and all must pass, so the order does not change the answer; the
	# HUD asks for every marker several times a second, and most are far away.
	if not points.has(id) or world.player.position.distance_to(points[id]) > 42:
		return false
	if not _can_write() or world.player.jump_elapsed >= 0 or (world.player.action_elapsed >= 0 and not _at_contact):
		return false
	var at: Vector2 = points[id]
	if not world.world_contact_allowed(world.player.position, at):
		return false
	var query := PhysicsRayQueryParameters2D.create(world.player.position, at, 1 | 2 | 8, [world.player.get_rid()])
	query.hit_from_inside = true
	var hit := world.get_world_2d().direct_space_state.intersect_ray(query)
	return hit.is_empty() or str(hit.collider.get_meta("source_path", "")).begins_with("Scenery/" + id + "Art/")

## Whether the explorer can do this action now: in reach, hands free, and the level's own conditions met.
func action_allowed(id: String) -> bool:
	if not _reachable(id) or is_instance_valid(_tour):
		return false
	var s: Dictionary = _state.legacy
	if id == "help":
		return not world.player.carrying
	if id in BELLS:
		return not s.clear and not s.furnace_on and not world.player.carrying
	if id == CRANK:
		return s.latch_thawed and not s.sluice_open and _crank_feedback.is_empty()
	if id == "exit":
		return PROGRESS.complete(s) and not world.player.carrying
	return false

## What the explorer can use here now, as a record for the HUD: key, caption, target, invoke. {} for nothing.
func world_context() -> Dictionary:
	var id := ""
	var distance := INF
	for key in markers:
		if action_allowed(key) and world.player.position.distance_to(points[key]) < distance:
			id = key
			distance = world.player.position.distance_to(points[key])
	if id.is_empty():
		return {}
	var caption: String = {
		"MillDock": "Ring low bell",
		"HeatRouteStation": "Ring middle bell",
		"HeaterCartridge": "Ring high bell",
		CRANK: "Turn sluice crank",
		"exit": "Leave Frozen Mill",
		"help": "Free Mill help"
	}.get(id, "")
	return {
		"key": "Z1L2:" + id,
		"caption": caption,
		"target": markers[id],
		"enabled": true,
		"allowed": Callable(self, "action_allowed").bind(id),
		"invoke": Callable(self, "commit_action").bind(id)
	}

## Does the action and saves it. The permission is checked again first. False when nothing happened.
func commit_action(id: String) -> bool:
	if not action_allowed(id):
		return false
	if id == "help":
		return world.input_adapter.open_lesson(
			"resonance" if not _state.legacy.clear else ("melting" if not _state.legacy.latch_thawed else "balance")
		)
	if id == "exit":
		return finish()
	world.input_adapter.stop_all("mill_context", true)
	if not action_allowed(id):
		return false
	# Authority and reach are checked again at hand contact, so pause/restore/movement cannot commit a stale tap.
	var attempt: String = _attempt
	var contact := func():
		_at_contact = true
		if attempt == _attempt and action_allowed(id):
			_apply_action(id)
		_at_contact = false
	world.player._facing = world.player._direction_from_vector(points[id] - world.player.position)
	return world.player.perform_action("operate", contact, .5)

func _apply_action(id: String) -> bool:
	var next := _state.duplicate(true)
	var s: Dictionary = next.legacy
	var successes: Array = []
	var events: Array = []
	var audio := world.get_node("/root/GameAudio")
	if id in BELLS:
		var step: int = s.bell_count
		var index := BELLS.find(id)
		s.bell_count = step + 1 if index == step else int(index == 0)
		s.furnace_on = s.bell_count == 3
	elif id == CRANK:
		if s.hinges != [true, true]:
			# The ice on the hinges holds the flap. Nothing changes; the crank rattles.
			_crank_feedback = "wrong"
			_think("It won't budge. Ice on the hinges is holding the gate.")
			# Puzzle_feedback.gd plays the wrong-try sound for this line; the old warning only without it.
			if not world.get("puzzle_feedback"):
				audio.play("warning")
			get_tree().create_timer(.5).timeout.connect(func(): _crank_feedback = ""; present())
			present()
			return true
		s.sluice_open = true
		s.walkback_open = true
		successes = [
			{"puzzle": "counterweight_lift", "type": "mill_counterweight", "topic": "balance", "object": "sluice"}
		]
	var okay := _commit(next, successes, events)
	if okay:
		audio.play("bell_" + ["low", "middle", "high"][BELLS.find(id)] if id in BELLS else "valve")
		if id == CRANK:
			_crank_feedback = "use"
			_tour_sluice()
	return okay

## Camera move 1, after the last lump melts: the meltwater runs to the wheel, which rocks and stops; then up the race
## to the sluice, frozen shut against the river. The state is already saved.
func _tour_race() -> void:
	if is_instance_valid(_tour):
		return
	var head: Vector2 = points.get("race_head", points.sluice)
	var corner: Vector2 = points.get("race_corner", Vector2(points.sluice.x, points.wheel.y))
	_tour_view = {}
	var stops: Array = [
		{"at": _view(points[RACE[2]]), "hold": .4, "call": func(): _tour_view.race = true; present()},
		{"at": _view(points.wheel), "hold": 1.1, "call": func(): _tour_view.wheel = "turn"; present()},
		{
			"at": _view(corner),
			"hold": .1,
			"call": func(): _tour_view.wheel = "stopped"; _tour_view.race = false; present()
		},
		{"at": _view(head.lerp(points.sluice, .5)), "hold": 1.4, "call": func(): present()},
	]
	_tour = TOUR.play(world, stops, "mill_tour")
	if _tour:
		_tour.finished.connect(_tour_done.bind("The wheel needs the river. The sluice is frozen shut."))
	else:
		_tour_done("The wheel needs the river. The sluice is frozen shut.")

## Camera move 2, after the crank: the gate lifts, the river runs down the race to the wheel, the wheel turns, and the
## mill lowers the bridge and raises the lift.
func _tour_sluice() -> void:
	if is_instance_valid(_tour):
		return
	var corner: Vector2 = points.get("race_corner", Vector2(points.sluice.x, points.wheel.y))
	_tour_view = {"raised": false, "running": false, "upper": false, "race": false, "wheel": "stopped", "bridge": false}
	var stops: Array = [
		{"at": _view(points.sluice), "hold": .9, "call": func(): _tour_view.raised = true; _tour_view.upper = true; present()},
		{"at": _view(corner), "hold": .2, "call": func(): _tour_view.race = true; present()},
		{"at": _view(points.wheel), "hold": 1.2, "call": func(): _tour_view.wheel = "turn"; _tour_view.running = true; present()},
		{"at": _view(points.bridge), "hold": 1.4, "call": func(): _tour_view.bridge = true; present()},
		# The hoist stands over the shaft now, east of its station; look at its platform.
		{"at": _view(pieces.ExitBridge.position + Vector2(0, 45) if pieces.has("ExitBridge") else points.ExitBridge), "hold": 1.2, "call": func(): present()},
	]
	_tour = TOUR.play(world, stops, "mill_tour")
	if _tour:
		_tour.finished.connect(_tour_done.bind("Hear that? The mill's running. The bridge is down."))
	else:
		_tour_done("Hear that? The mill's running. The bridge is down.")

func _tour_done(line: String) -> void:
	_tour = null
	_tour_view.clear()
	_crank_feedback = ""
	if not _state.is_empty():
		present()
	_think(line)

func _process(delta: float) -> void:
	if not _refreeze.is_empty():
		for index in _refreeze.keys():
			var before: float = _refreeze[index]
			_refreeze[index] = before - delta
			if before > SET_TIME and _refreeze[index] <= SET_TIME and not _state.is_empty():
				present()
			if _refreeze[index] > 0:
				continue
			_refreeze.erase(index)
			if not _state.is_empty() and active() and _state.legacy.race[index] == 0:
				_make_target("mill_race_%d" % index, points[RACE[index]], RACE_RISE, RACE_RANGE, "bell_bridge_clear")
			if not _state.is_empty():
				present()
	if _note > 0:
		_note -= delta
		if _note <= 0 and active():
			world.input_adapter.feedback = ""
	if active() and not _state.is_empty() and world.dead:
		_retry = maxf(0, _retry - delta)
		if _retry == 0:
			_save_death()
		return
	if not _can_write():
		return
	_death_seen = false
	if _state.legacy.death_pending:
		var next := _state.duplicate(true)
		next.legacy.death_pending = false
		var events := []
		var checkpoint: String = snapshot().checkpoint_progress.latest_unlocked_checkpoint_id
		if checkpoint != "C0" and world.safe_ground.is_equal_approx(world.checkpoint_anchor(subregion_id, checkpoint)):
			events = _events([{"id": "safe_return", "event": str(next.legacy.deaths), "members": []}], "respawn")
		if not _commit(next, [], events):
			return
	if store.data.active_run.state.get(RECORD) != 1 and not _commit(_state):
		return
	discover_each(
		[
			["resonance", "mill_reference_resonance"],
			["melting", "mill_reference_melting"],
			["balance", "mill_reference_balance"]
		]
	) # One check, not three
	_retry = maxf(0, _retry - delta)
	var s: Dictionary = _state.legacy
	if s.furnace_on and not s.clear:
		_bell_time += delta
		if _bell_time >= 3:
			var next := _state.duplicate(true)
			next.legacy.clear = true
			next.legacy.part = "docked"
			if _commit(
				next,
				[{"puzzle": "resonance_bells", "type": "ice_resonance", "topic": "resonance", "object": "bells"}]
			):
				_bell_time = 0
	_tell_wheat()
	for target in targets.values():
		if is_instance_valid(target) and not target.is_committed() and _retry == 0 \
				and not target.verified_outcome(store, world).is_empty():
			commit_target(target)
	auto_finish(not _state.is_empty() and PROGRESS.complete(_state.legacy) and not world.player.carrying, delta)
	present()
	# An old save may stand on the terrace before the mill runs. Its bridge is up, so the player would be shut in.
	if not s.sluice_open and world.player.jump_elapsed < 0 and TERRACE.has_point(world.player.position) \
			and world.recover_world_checkpoint(world.access):
		_think("The terrace is closed until the mill runs.")

## Why the wheat stands there. Never over another line.
func _tell_wheat() -> void:
	if _wheat_said >= WHEAT.size() or _state.legacy.sluice_open or _note > 0 \
			or not world.input_adapter.feedback.is_empty() or not world.landmarks.sites.has(subregion_id):
		return
	var near: bool = world.player.position.distance_to(world.landmarks.sites[subregion_id].ground) < WHEAT_REACH
	# The second line follows the first, also if the explorer walks on.
	if near or _wheat_said > 0:
		_think(WHEAT[_wheat_said])
		_wheat_said += 1

## Starts the return to a checkpoint after a fall in this level. False when the level is not active.
func recover_world_fall() -> bool:
	if not active() or _state.is_empty():
		return false
	world.input_adapter.stop_all("mill_fall", true)
	world.dead = true
	_fall_recovery = true
	_death_seen = false
	_retry = 0
	_save_death()
	return true # Failed writes stay blocked here; generic fallback must not bypass them.

func _save_death() -> void:
	if not _death_seen:
		var next := _state.duplicate(true)
		next.legacy.deaths += 1
		next.legacy.death_pending = true
		_death_seen = _commit(next)
		if not _death_seen:
			_retry = 1.0
			return
	if _fall_recovery:
		_fall_recovery = false
		if not world.recover_world_checkpoint(world.access):
			_fall_recovery = true
			world.dead = true
			_retry = 1.0

## The checkpoints of this level, for the map: id, place, whether it is found and whether travel is allowed.
func world_checkpoints() -> Array:
	var result: Array = []
	if _state.is_empty():
		return result
	for id in ["C0", "C1", "C2"]:
		result.append(
			{
				"id": id,
				"name": id,
				"position": world.checkpoint_anchor("Z1L2", id),
				"attuned": _travel_allowed(id),
				"allowed": Callable(self, "_travel_allowed").bind(id)
			}
		)
	return result

func _travel_allowed(id: String) -> bool:
	return active() and not _state.is_empty() and not world.player.carrying \
			and id in snapshot().checkpoint_progress.unlock_sequence

## Moves the explorer to a found checkpoint of this level.
func world_travel_checkpoint(id: String) -> bool:
	return _travel_allowed(id) and world.activate("Z1L2", world.checkpoint_anchor("Z1L2", id))

## True only while finish() is saving a level whose final state has been verified.
func completion_authorized() -> bool:
	return _pending_finish and active() and not _state.is_empty() and PROGRESS.complete(_state.legacy) \
			and world.valid_landing(world.player.position)

func finish() -> bool:
	if not _can_write() or not PROGRESS.complete(_state.legacy) or not world.valid_landing(world.player.position):
		return false
	var original: Dictionary = store.data.active_run.state
	store.data.active_run.state = snapshot()
	_pending_finish = true
	var events: Array = []
	if _state.legacy.deaths == 0 and store.data.active_run.get("achievement_history_known", false) \
			and not _state.legacy.get("completion_only_recovery", false):
		events = _events([{"id": "steady_explorer", "event": "deathless", "members": []}], "completion")
	var okay: bool = store.finish_level("melting_and_freezing", 2, events, world)
	_pending_finish = false
	if not okay:
		store.data.active_run.state = original
	else:
		chunk.tutorial = "Follow the trail to Stillwater Crossing."
	return okay

func explanation() -> Dictionary:
	return super.explanation() if not _state.is_empty() else {}

## Puts a lesson the professor has explained among the found Guides.
func acknowledge_help(topic: String) -> bool:
	if not _can_write():
		return false
	var s: Dictionary = _state.legacy
	var puzzle: String = "resonance_bells" if not s.clear else (
		"thaw_sort" if not s.latch_thawed else ("counterweight_lift" if not s.sluice_open else "")
	)
	if puzzle.is_empty():
		return super.acknowledge_help(topic)
	return _commit(
		_state,
		[],
		_events(
			[
				{
					"id": "good_question",
					"event": "help:" + puzzle,
					"members": [],
					"guide": {"topic": topic, "object": "professor"}
				}
			],
			"help:" + puzzle
		)
	)

func _exit_tree() -> void:
	if is_instance_valid(_tour):
		_tour.queue_free()
	for art in _owned_art:
		if is_instance_valid(art):
			art.queue_free()
	for record in _conditional:
		record.conditional = true
	super._exit_tree()
