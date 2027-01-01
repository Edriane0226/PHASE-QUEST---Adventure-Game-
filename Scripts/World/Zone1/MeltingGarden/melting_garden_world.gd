class_name MeltingGardenWorld
extends "res://Scripts/World/Learning/subregion_adapter.gd"
## Z1L1 Melting Garden: the rules of the first level. It uses the pieces placed in the Garden's scene.

const GATE_CLOSED = preload("res://assets/zones/zone_1/flat_v1/props/gate_closed.tres")
const GATE_OPEN = preload("res://assets/zones/zone_1/flat_v1/props/gate_open.tres")
const SHEET = preload("res://Scripts/World/Art/prop_sheet.gd")
const ANCHOR = preload("res://Scripts/World/Runtime/grounded_visual.gd")
const HEAT_FX = preload("res://Scripts/World/Effects/heat_effects.gd")

const FIRST_ID := "garden_first_barrier"
const RETROFIT := "garden_thermal_world"
const TYPES := ["melt_direct", "melt_fueled_airflow", "melt_solar_relay"]
var pieces: Dictionary = {}
var bodies: Array = []
var _retry := 0.0
var _machine_heat := [0.0, 0.0, 0.0]
var _receiver_charge := 0.0
var _warming := -1
var _warm_charge := 0.0
var _context_markers: Dictionary = {}
var _jumps: Array = []
var _recovering := false

## Pixel art of the things that are not in the zone catalog.
const SHEET_PROP = preload("res://Scripts/World/Art/sheet_prop.gd")
const PIXEL := "res://assets/pixel_v1/world/"
const DETAILS := {
	"waypoint": ["checkpoint_stone", "dark"],
	"Lamp": ["lantern", "on"],
	"note": ["sign", "idle"],
	"ObservationSign": ["sign", "idle"]
}
var _gate_art: Node2D

## The gate's six lamp holders, along the rail over it: each one's distance from the middle, and the rail's height.
## The crystals go into them when the explorer brings them within GATE_REACH, one after another.
const LAMP_SLOTS := [-40, -24, -8, 8, 24, 40]
const RAIL_HEIGHT := 86.0
const GATE_REACH := 96.0
const LAMP_PAUSE := 0.3
var _gate_lamps: Array = []
var _lamps_lit := -1
var _lamp_wait := 0.0
const LAMP_OFFSET := Vector2(-55, -65)

## The Professor's tent: its place, and the outline nobody walks through (the tent, its box and its firewood).
const TENT := Vector2(1295, 1425)
const TENT_SHEET := "res://assets/pixel_v1/zone_1/camp_tent"
const TENT_OUTLINE := [Vector2(0, -33), Vector2(66, 0), Vector2(-17, 42), Vector2(-83, 9)]
var _effects: Node2D
var _heard: Dictionary = {}
var _heard_attempt := ""
var _lamp: Node2D
var _stones: Array = []
var _details: Array = []

## The idle glint and bob on things that can be taken, by piece ID.
const PICKUP_IDLE = preload("res://Scripts/World/Art/pickup_idle.gd")
var _idle: Dictionary = {}

func bind_garden(host: Node2D) -> bool:
	var owned = host.chunks.get("Z1L1.shell")
	if owned == null:
		return false
	for piece in host.props:
		var station: String = piece.get_meta("station_id", "")
		if station.begins_with("Z1L1.legacy_"):
			pieces[station.trim_prefix("Z1L1.legacy_")] = piece
	pieces.professor = host.professors[0]
	for i in range(3):
		var body = host.source_bodies.get("Z1L1:Actors/ice%d/CollisionBody" % i)
		if body == null:
			return false
		bodies.append(body)
	var okay := bind(
		host,
		owned,
		{
			"subregion": "Z1L1",
			"assemblies": [],
			"actions": {},
			"targets": {},
			"items": {},
			"introductions": ["z1l1_melting"],
			"guide_topics": ["melting", "fuel_air", "reflection"]
		},
		func(_candidate): return not _state.is_empty() and _solved(_state.legacy) and not world.player.carrying
	)
	if okay:
		chunk.checkpoint_provider = self
		_bind_sanctuary()
		_bind_details()
		_pitch_tent()
		_bind_heat_lamp()
		_bind_rotor()
		_bind_idle()
		for id in pieces:
			var ground: Vector2 = pieces[id].global_position
			# Lifted to the height the piece is drawn at, as in every other level, or the glow and words miss a piece
			# on a ledge.
			var marker := Marker2D.new()
			marker.position = chunk.to_local(ground) - Vector2(0, float(host.raised_surface(ground).get("height", 0)))
			marker.set_meta("ground_xy", ground)
			chunk.add_child(marker)
			_context_markers[id] = marker
		for source in host.models[0].data.sources:
			if source.subregion == "Z1L1":
				_jumps = source.get("jumps", [])
		world.player.landed.connect(_landed)
	return okay

func _bind_sanctuary() -> void:
	var row := REGISTRY.definition("Z1L1")
	var anchor = preload("res://Scripts/World/Runtime/grounded_visual.gd").new()
	anchor.name = "SanctuaryGate"
	var authored_exit := chunk.get_node_or_null("Layout/Exit") as Marker2D
	anchor.position = authored_exit.global_position if authored_exit else Vector2(row.exit[0], row.exit[1])
	anchor.elevation = world.raised_surface(anchor.position).get("height", 0)
	var sprite := Sprite2D.new()
	sprite.name = "Artwork"
	anchor.visuals.add_child(sprite)
	world.district_art_parent(chunk).add_child(anchor)
	pieces.exit = anchor
	_gate_art = SHEET_PROP.cover(world.prop_art, sprite, PIXEL + "sanctuary_gate", "closed")
	for x: int in LAMP_SLOTS:
		var spot := Node2D.new()
		spot.position = Vector2(x, -x * 0.5 - RAIL_HEIGHT)
		anchor.visuals.add_child(spot)
		var holder := Sprite2D.new()
		spot.add_child(holder)
		_gate_lamps.append(SHEET_PROP.cover(world.prop_art, holder, PIXEL + "gate_lamp", "empty"))
	_present_sanctuary_gate()

## Draws the Garden's lanterns, notes and checkpoint stones from pixel sheets on the same spots. The old pictures stay
## in the scene, hidden.
func _bind_details() -> void:
	var group: Node = world.get_node_or_null("GroundSort/Zone1/Garden/Details")
	if group == null:
		return
	for old: Node2D in group.get_children():
		var kind: String = str(old.name).get_slice("_", 0).rstrip("0123456789")
		if not DETAILS.has(kind):
			continue
		var base: String = PIXEL + DETAILS[kind][0]
		if SHEET.read(base) == null:
			continue
		var anchor: Node2D = ANCHOR.new()
		anchor.name = "Pixel_" + str(old.name)
		anchor.position = old.global_position
		anchor.elevation = float(world.raised_surface(old.global_position).get("height", 0))
		world.district_art_parent(chunk).add_child(anchor)
		_details.append(anchor)
		var art: Node2D = SHEET_PROP.attach(world.prop_art, anchor, base, DETAILS[kind][1])
		if kind == "waypoint":
			_stones.append(art)
		for child in old.get_children():
			if child is Sprite2D:
				child.hide()

func _pitch_tent() -> void:
	var tent: Node2D = ANCHOR.new()
	tent.name = "ScaldwellTent"
	tent.position = TENT
	tent.elevation = float(world.raised_surface(TENT).get("height", 0))
	world.district_art_parent(chunk).add_child(tent)
	_details.append(tent)
	SHEET_PROP.attach(world.prop_art, tent, TENT_SHEET, "idle")
	var outline := PackedVector2Array()
	for corner: Vector2 in TENT_OUTLINE:
		outline.append(TENT + corner)
	world.add_solid_shape(tent, outline)

## The fan blades lie on a crate as a rotor. Their old picture was the fan itself, so they looked like a second fan.
func _bind_rotor() -> void:
	if not is_instance_valid(pieces.get("blades")) or SHEET.read(PIXEL + "fan_rotor") == null:
		return
	var art: Sprite2D = pieces.blades.visuals.get_node_or_null("Artwork")
	if art == null:
		return
	var old: Node = art.get_node_or_null("PixelArt")
	if old:
		old.queue_free()
	SHEET_PROP.cover(world.prop_art, art, PIXEL + "fan_rotor", "idle")

## Things to take catch the eye: the fuel bundle hops, the rotor stirs in its own sheet, crystals glint in their
## frost and float once freed. The heights are where each one's top is drawn.
func _bind_idle() -> void:
	for id in ["wood", "blades"]:
		if is_instance_valid(pieces.get(id)):
			_idle[id] = PICKUP_IDLE.attach(
				pieces[id],
				{"wood": 10.0, "blades": 36.0}[id],
				"hop" if id == "wood" else "still"
			)
	for index in range(6):
		var id := "crystal%d" % index
		if is_instance_valid(pieces.get(id)):
			_idle[id] = PICKUP_IDLE.attach(pieces[id], 24.0, "still")

## The rotor alone, without its crate, for the hands.
func _rotor_texture() -> Texture2D:
	var sheet: RefCounted = SHEET.read(PIXEL + "fan_rotor")
	if sheet == null or sheet.rects.is_empty():
		return null
	var frame: Rect2 = sheet.rects[0]
	var crop := AtlasTexture.new()
	crop.atlas = sheet.texture
	crop.region = Rect2(frame.position + Vector2(49, 67), Vector2(30, 30))
	return crop

## The source of the first beam: a heat lamp a little behind the first mirror, on open ground. Decoration only:
## it neither blocks nor counts. The puzzle state lit[2] is the lamp burning, which it does from the start.
func _bind_heat_lamp() -> void:
	if not is_instance_valid(pieces.get("mirror")) or SHEET.read(PIXEL + "heat_lamp") == null:
		return
	var mirror: Vector2 = pieces.mirror.global_position
	var at := mirror + LAMP_OFFSET
	for offset in [LAMP_OFFSET, Vector2(-60, -50), Vector2(-80, -30), Vector2(-40, -70)]:
		if world.geometry.standable(mirror + offset, false, false, false):
			at = mirror + offset
			break
	_lamp = ANCHOR.new()
	_lamp.name = "HeatLamp"
	_lamp.position = at
	_lamp.elevation = float(world.raised_surface(at).get("height", 0))
	world.district_art_parent(chunk).add_child(_lamp)
	_details.append(_lamp)
	SHEET_PROP.attach(world.prop_art, _lamp, PIXEL + "heat_lamp", "on")

func _present_sanctuary_gate() -> void:
	if not pieces.has("exit"):
		return
	var opened: bool = store.is_level_complete("melting_and_freezing", 1)
	var sprite: Sprite2D = pieces.exit.visuals.get_node("Artwork")
	sprite.texture = GATE_OPEN if opened else GATE_CLOSED
	if is_instance_valid(_gate_art):
		_gate_art.set_state("open" if opened else "closed")
	sprite.position.y = -197.77576 if opened else -184.76196
	sprite.scale = Vector2.ONE * (1.0194625 if opened else .95238096)

## How many crystals are in the gate's lamp holders. A finished level has them all.
func _placed(s: Dictionary) -> int:
	if store.is_level_complete("melting_and_freezing", 1):
		return LAMP_SLOTS.size()
	return (s.get("placed", {}) as Dictionary).size()

func _near_gate() -> bool:
	return world.player.position.distance_to(pieces.exit.global_position) <= GATE_REACH

## Shows the lamps of a state. Those that are lit in front of the explorer wait for _light_lamps.
func _present_gate_lamps(s: Dictionary) -> void:
	var count := _placed(s)
	if _lamps_lit < 0 or count < _lamps_lit or not active() or not _near_gate():
		_lamps_lit = count
	for i in _gate_lamps.size():
		_gate_lamps[i].set_state("lit" if i < _lamps_lit else "empty")

## Puts the crystals the explorer has brought into the holders, saves that, and lights them one by one.
func _light_lamps(delta: float) -> void:
	var s: Dictionary = _state.legacy
	if s.collected.size() > _placed(s) and _near_gate() and not world.player.carrying:
		var next := _state.duplicate(true)
		next.legacy.placed = s.collected.duplicate()
		if not store.update_run_with_events(snapshot(next), [], [], world):
			return
	_lamp_wait = maxf(0.0, _lamp_wait - delta)
	if _lamp_wait > 0.0 or _lamps_lit >= _placed(_state.legacy):
		return
	_lamps_lit += 1
	_lamp_wait = LAMP_PAUSE
	_gate_lamps[_lamps_lit - 1].set_state("lit")
	_sound("ignite")

## The state of a level nobody has touched yet: every part and item at its start.
func default_state() -> Dictionary:
	var run: Dictionary = store.data.active_run
	return _legacy_state(run.get("state", {}) if store.WORLD_SAVE.region_for_run(run) == "Z1L1" else {})

func _legacy_state(saved: Dictionary) -> Dictionary:
	var original: Variant = saved.get("current", saved.get("checkpoint", {}))
	if not original is Dictionary:
		return {"version": 99, "legacy_record": original}
	var raw: Dictionary = original.duplicate(true)
	if raw.is_empty():
		raw = {
			"position": Vector2.ZERO,
			"melted": [0.0, 0.0, 0.0],
			"lit": [false, false, true],
			"collected": {},
			"wood": false,
			"blades": false,
			"fan_installed": false,
			"vent": 0,
			"mirror": 3,
			"relays": [0, 6],
			"receiver_lit": false,
			"ignition": 0.0,
			"crystals": [0.0, 0.0, 0.0, 0.0, 0.0, 0.0],
			"waypoints": [true, false, false],
			"module_state": "ground",
			"carry_item": ""
		}
		# Finishing an old level 1 cleared active_run. On world backtracking, its actual completion predicate proves
		# all three gates and six crystals; do not turn that archived completion into an unsolicited fresh replay.
		if store.is_level_complete("melting_and_freezing", 1):
			raw.merge(
				{
					"melted": [1.0, 1.0, 1.0],
					"lit": [false, true, true],
					"collected": {0: true, 1: true, 2: true, 3: true, 4: true, 5: true},
					"wood": true,
					"blades": true,
					"fan_installed": true,
					"vent": 1,
					"receiver_lit": true,
					"ignition": 1.0,
					"crystals": [1.0, 1.0, 1.0, 1.0, 1.0, 1.0],
					"waypoints": [true, true, true],
					"completion_only_recovery": true
				},
				true
			)
	# Refuse malformed/unknown contracts before normalizing any obsolete field.
	for pair in [["melted", 3], ["lit", 3], ["crystals", 6], ["waypoints", 3]]:
		if not raw.get(pair[0]) is Array or raw[pair[0]].size() != pair[1]:
			return {"version": 99, "legacy": raw}
	if raw.get("device_retrofit_version", 1) != 1 or raw.get("expedition_version", 2) not in [1, 2] \
			or raw.get("module_state", "ground") not in ["ground", "carried", "docked"]:
		return {"version": 99, "legacy": raw}
	# Preserve the entire original record, including future/dormant fields.
	var first: Variant = raw.melted[0]
	if not (first is int or first is float):
		return {"version": 99, "legacy": raw}
	var credit: Variant = raw.get("legacy_first_heat", first if first < 1 else 0.0)
	var carry: String = str(raw.get("carry_item", ""))
	if not raw.has("carry_item"):
		carry = "wood" if raw.get("wood", false) and not raw.lit[1] else (
			"blades" if raw.get("blades", false) and not raw.get("fan_installed", false) else ""
		)
	# Pre-carry saves could hold both supplies. Same recovery rule as the legacy
	# expedition: carry one, recover the other at its original pickup, never hide it.
	if int(raw.get("expedition_version", 0)) < 2:
		if raw.get("wood", false) and not raw.lit[1] and carry != "wood":
			raw.wood = false
		if raw.get("blades", false) and not raw.get("fan_installed", false) and carry != "blades":
			raw.blades = false
	raw.module_state = "docked"
	raw.carry_item = "" if carry == "module" else carry
	if raw.get("lit") is Array and raw.lit.size() == 3:
		raw.lit[0] = false
	raw.device_retrofit_version = 1
	raw.legacy_first_heat = credit
	return {
		"version": 1,
		"subregion": "Z1L1",
		"components": {},
		"items": {},
		"legacy": raw,
		"legacy_original": original.duplicate(true)
	}

func _supported_state(raw: Variant) -> bool:
	if not raw is Dictionary or raw.get("version") != 1 or raw.get("subregion") != "Z1L1" \
			or not raw.get("legacy") is Dictionary:
		return false
	if store.data.active_run.get("state", {}).get(RETROFIT, 1) != 1:
		return false
	var s: Dictionary = raw.legacy
	for pair in [["melted", 3], ["lit", 3], ["crystals", 6], ["waypoints", 3], ["relays", 2]]:
		if not s.get(pair[0]) is Array or s[pair[0]].size() != pair[1]:
			return false
	for field in ["melted", "crystals"]:
		for value in s[field]:
			if not (value is float or value is int) or not is_finite(float(value)) or value < 0 or value > 1:
				return false
	for field in ["lit", "waypoints"]:
		for value in s[field]:
			if not value is bool:
				return false
	for field in ["wood", "blades", "fan_installed", "receiver_lit"]:
		if not s.get(field) is bool:
			return false
	for value in [s.get("mirror")] + s.relays:
		if not value is int or value < 0 or value > 7:
			return false
	var credit: Variant = s.get("legacy_first_heat")
	return (credit is float or credit is int) and is_finite(float(credit)) and credit >= 0 and credit < 1 \
			and s.get("carry_item") in ["", "wood", "blades"] and s.get("collected") is Dictionary

## The run's saved state with this level's part replaced by next (or by the current one). It is a copy.
func snapshot(next: Dictionary = {}) -> Dictionary:
	var result: Dictionary = store.data.active_run.get("state", {}).duplicate(true)
	var value: Dictionary = _state if next.is_empty() else next
	result[STATE_KEY] = value.duplicate(true)
	result[RETROFIT] = 1
	result.current = value.legacy.duplicate(true)
	result.current.position = world.player.safe_save_position() - chunk.ground_origin
	result.current.circular_route_version = 2
	result.checkpoint_progress = store.WORLD_SAVE.checkpoint_progress("Z1L1", result)
	for i in range(3):
		if value.legacy.melted[i] >= 1:
			result.checkpoint_progress = store.unlock_checkpoint(
				result.checkpoint_progress,
				"C%d" % (i + 1),
				["C0", "C1", "C2", "C3"]
			)
	var prior: Variant = result.get("checkpoint", {})
	result.checkpoint = prior.duplicate(true) if prior is Dictionary else {}
	result.checkpoint.merge(result.current, true)
	result.checkpoint.position = world.checkpoint_anchor(
		"Z1L1",
		result.get("checkpoint_progress", {}).get("latest_unlocked_checkpoint_id", "C0")
	) - chunk.ground_origin
	return result

## Saves the introductory lesson that opens a device mode.
func introduce(id: String) -> bool:
	if id != "z1l1_melting" or not _can_write():
		return false
	return store.introduce_thermal_melting(world, "lesson_melting")

## Whether this target may teach the given milestone: the level, the target and the lesson must all match.
func introduction_authorized(target: Node, id: String) -> bool:
	return id == "z1l1_melting" and owns_target(target) and store.data.extras.get("thermal_introduction_version") == 1

## The milestone id a first success on this target earns, or "" when it earns none.
func intro_receipt(_target: Node) -> String:
	return ""

func _bind_targets() -> void:
	_machine_heat = _state.legacy.melted.duplicate()
	_receiver_charge = float(_state.legacy.get("ignition", 0))
	for target in targets.values():
		if is_instance_valid(target):
			target.free()
	targets.clear()
	if _state.legacy.melted[0] >= 1:
		return
	var target = TARGET.new()
	bodies[0].add_child(target)
	var at: Vector2 = pieces.ice0.global_position
	target.global_position = at - Vector2(0, pieces.ice0.elevation + 25)
	target.set_meta("ground_xy", at)
	target.hit_collider = bodies[0]
	targets[FIRST_ID] = target
	var spec := {
		"id": FIRST_ID,
		"zone": "melting_and_freezing",
		"level": 1,
		"material": "water",
		"process": "melting",
		"allowed_modes": ["thermal"],
		"required_exposure": 3.0 * (1.0 - _state.legacy.legacy_first_heat),
		"max_range": 100.0,
		"required_flags": ["introduced"],
		"introductory_milestone": "z1l1_melting"
	}
	if not target.configure(spec, world, store):
		targets.erase(FIRST_ID)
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
		func(): return {"introduced": store.data.extras.get("thermal_introduction_version") == 1}
	)
	target.outcome_ready.connect(func(_outcome): commit_target(target))

func suspend() -> void:
	_warming = -1
	_warm_charge = 0
	if not _state.is_empty():
		_present_crystals(_state.legacy)
	super.suspend()

## Saves what the Phase Device did to a target of this level. False when the outcome is not this level's.
func commit_target(target: Node) -> bool:
	if not _can_write() or not owns_target(target) or target.verified_outcome(store, world).is_empty() \
			or _state.legacy.melted[0] >= 1:
		return false
	var next := _state.duplicate(true)
	next.legacy.melted[0] = 1.0
	var candidate := snapshot(next)
	candidate.checkpoint_progress = store.unlock_checkpoint(
		candidate.get("checkpoint_progress", {}),
		"C1",
		["C0", "C1", "C2", "C3"]
	)
	candidate.checkpoint.position = world.checkpoint_anchor("Z1L1", "C1") - chunk.ground_origin
	var okay: bool = store.commit_device_outcome(
		target,
		candidate,
		world,
		[{"puzzle": "puzzle0", "type": "melt_direct", "topic": "melting", "object": FIRST_ID}],
		_puzzle_events(0)
	)
	if not okay:
		last_error = store.last_error
		_retry = 1.0
		world.input_adapter.feedback = "The game couldn't save the melted ice. The barrier stays shut, and it will try again. " + last_error
	else:
		world.input_adapter.feedback = ""
	return okay

func _puzzle_events(index: int) -> Array:
	var waypoint := "melting_and_freezing:1:waypoint%d" % (index + 1)
	return _events(
		[
			{"id": ["first_thaw", "helping_breeze", "follow_light"][index], "event": "puzzle%d" % index, "members": []},
			{"id": "four_changes", "event": "observe-melting", "members": ["melting"]},
			{
				"id": "field_notes",
				"event": "lesson-melting",
				"members": ["melting"],
				"guide": {"topic": "melting", "object": "lesson_melting"}
			},
			{"id": "trail_mapper", "event": "attune", "members": [waypoint]}
		],
		"puzzle%d" % index
	)

## Where the guide points for each task (guide_service.gd): the next thing to carry or use, never how to use it.
func _task_place(index: int) -> Vector2:
	var s: Dictionary = _state.legacy
	var id := "ice%d" % index
	match index:
		1:
			if not s.lit[1]:
				id = "brazier1" if s.carry_item == "wood" else "wood"
			elif not s.fan_installed:
				id = "vent" if s.carry_item == "blades" else "blades"
		2:
			if not s.receiver_lit:
				id = "mirror2"
		3:
			var best := INF
			for k in 6:
				if s.collected.has(k):
					continue
				var far: float = world.player.position.distance_to(pieces["crystal%d" % k].global_position)
				if far < best:
					best = far
					id = "crystal%d" % k
			if best == INF:
				id = "exit"
	return pieces[id].global_position

## Draws the level as its saved state says: things, ground and words. It changes no progress.
func present() -> void:
	if _state.is_empty():
		return
	var s: Dictionary = _state.legacy
	_sound_changes(s)
	_present_apparatus(s)
	_update_carry()
	chunk.quests = [
		{
			"at": _task_place(0),
			"text": "First thaw · select Thermal, push the Fire stick",
			"state": "done" if s.melted[0] >= 1 else "active"
		},
		{"at": _task_place(1), "text": "Fuel heater and repair fan", "state": "done" if s.melted[1] >= 1 else "active"},
		{
			"at": _task_place(2),
			"area": true,
			"text": "Align three mirrors",
			"state": "done" if s.melted[2] >= 1 else "active"
		},
		{
			"at": _task_place(3),
			"text": "Carry the crystals to the garden gate" if s.collected.size() == 6 else (
				"Crystals %d/6" % s.collected.size()
			),
			"state": "done" if _placed(s) == 6 else "active"
		}
	]
	# The explorer's thoughts, one per step: a nudge, never the full steps (those are in Guides).
	if s.melted[0] < 1:
		chunk.tutorial = "That ice is blocking the path. Maybe Thermal can melt it."
	elif s.melted[1] < 1:
		chunk.tutorial = "That heater is cold and its fan is broken. Maybe I should find fuel and the fan blades."
	elif s.melted[2] < 1:
		chunk.tutorial = "Those mirrors could pass the lamp's light along, if they all faced the right way."
	elif s.collected.size() < 6:
		chunk.tutorial = "The paths are clear. What else is frozen here?"
	else:
		chunk.tutorial = "I have all six crystals. They belong in the lamp holders on the garden gate."
	if store.is_level_complete("melting_and_freezing", 1):
		chunk.tutorial = "The trail goes on to the Mill. I can hear the brook again."
	elif _solved(s):
		chunk.tutorial = "All six lamps are lit. The gate can open now."

## Called when levels open or close: binds the save if the explorer is here, else shows the level from afar.
func sync_world_permissions() -> void:
	if world.active_chunk() == chunk:
		refresh_binding()
		if active() and not _state.is_empty():
			return
	var saved: Dictionary = store.world_record().get("attempts", {}).get("Z1L1", {}).get("attempt", {}).get("state", {})
	var state: Variant = saved.get(STATE_KEY)
	if state == null:
		state = _legacy_state(saved)
	if _supported_state(state):
		_present_apparatus(state.legacy)

func _present_apparatus(s: Dictionary) -> void:
	_present_sanctuary_gate()
	_present_gate_lamps(s)
	for i in range(3):
		var open: bool = s.melted[i] >= 1
		bodies[i].collision_layer = 0 if open else 1
		pieces["ice%d" % i].show()
		for record in world.models[0].blockers:
			if record.source_path == "Actors/ice%d/CollisionBody" % i:
				record.layer = 0 if open else record.get("original_layer", 1)
	# Only obsolete first-heater/module/dock pieces retire. Other machines stay.
	if pieces.has("brazier0"):
		pieces.brazier0.hide()
	for key in ["Actors/brazier0/CollisionBody", "Actors/HeaterModule/Body", "Actors/HeaterDock/Body"]:
		var body = world.source_bodies.get("Z1L1:" + key)
		if is_instance_valid(body):
			body.collision_layer = 0
		for record in world.models[0].blockers:
			if record.source_path == key:
				record.layer = 0
	for id in ["wood", "blades"]:
		pieces[id].visible = not s[id]
		if _idle.has(id):
			_idle[id].active = not s[id]
		var path: String = "Actors/" + id + "/CollisionBody"
		var body = world.source_bodies.get("Z1L1:" + path)
		if is_instance_valid(body):
			body.collision_layer = 0 if s[id] else 1
		for record in world.models[0].blockers:
			if record.source_path == path:
				record.layer = 0 if s[id] else record.get("original_layer", 1)
	_present_crystals(s)
	_present_barriers(s)
	# A stone burns when its checkpoint is unlocked: C0 from the start, C1 and C2 after the first and second thaw.
	for i in _stones.size():
		_stones[i].set_state("lit" if i == 0 or s.melted[i - 1] >= 1 else "dark")
	_set_art("vent", "fan_turn_a" if s.fan_installed else "fan_off")
	_set_art(
		"brazier1",
		"heater_active" if s.lit[1] and s.fan_installed else ("heater_fueled" if s.lit[1] else "heater_empty")
	)
	_set_art("receiver", "receiver_on" if s.receiver_lit else "receiver_off")
	for i in range(3):
		_set_art(["mirror", "mirror2", "mirror3"][i], "mirror_%d" % ([s.mirror] + s.relays)[i])

## Shows warmth that already exists. Solid, early and late melting, then cleared; the liquid is the change between.
func _present_barriers(s: Dictionary) -> void:
	for i in range(3):
		var stage := 4
		if s.melted[i] < 1:
			var warmth := _barrier_warmth(i, s)
			stage = 0 if warmth <= 0 else (1 if warmth < .5 else 2)
		_set_art("ice%d" % i, ["barrier_direct", "barrier_fan", "barrier_relay"][i] + "_%d" % stage)

## Shows the crystal's recorded state. An empty nest stays after collecting, if it is drawn.
func _present_crystals(s: Dictionary) -> void:
	for index in range(6):
		var id := "crystal%d" % index
		var look := "locked"
		if s.collected.has(index):
			look = "collected"
		elif s.crystals[index] >= 1:
			look = "ready"
		elif _warming == index:
			look = "warming"
		var art: Sprite2D = pieces[id].visuals.get_node("Artwork")
		var before := art.texture
		_set_art(id, id + "_" + look)
		if art.texture != before:
			pieces[id].visible = look != "collected" or SHEET.for_texture(art.texture) != null
		if _idle.has(id):
			_idle[id].mode = "float" if look == "ready" else "still"
			_idle[id].active = look != "collected"

func _barrier_warmth(i: int, s: Dictionary) -> float:
	if not active():
		return float(s.melted[i])
	if i > 0:
		return float(_machine_heat[i])
	var target: Variant = targets.get(FIRST_ID)
	if not is_instance_valid(target):
		return float(s.legacy_first_heat)
	return lerpf(
		float(s.legacy_first_heat),
		1.0,
		clampf(target.exposure() / float(target.definition().required_exposure), 0, 1)
	)

func _set_art(id: String, asset: String) -> void:
	var texture = world.kits[0].get_meta("tiles", {}).get(asset)
	if texture != null:
		pieces[id].visuals.get_node("Artwork").texture = texture

func _reachable(id: String) -> bool:
	if not pieces.has(id):
		return false
	var at: Vector2 = pieces[id].global_position
	var reach := 66.0 if id == "exit" else 38.0
	# The distance first. Every test here only reads, and all must pass, so the order does not change the answer; the
	# HUD asks for every piece several times a second, and most are far away.
	if world.player.position.distance_to(at) > reach:
		return false
	if not _can_write() or world.player.jump_elapsed >= 0 or world.player.action_elapsed >= 0:
		return false
	if not world.world_contact_allowed(world.player.position, at):
		return false
	var exclusions: Array[RID] = [world.player.get_rid()]
	var support: Dictionary = world.raised_surface(world.player.position)
	if is_instance_valid(support.get("body")):
		exclusions.append(support.body.get_rid())
	var query := PhysicsRayQueryParameters2D.create(world.player.position, at, 1 | 2 | 8, exclusions)
	query.hit_from_inside = true
	var hit := world.get_world_2d().direct_space_state.intersect_ray(query)
	return hit.is_empty() or str(hit.collider.get_meta("source_path", "")).begins_with("Actors/" + id + "/")

## Whether the explorer can do this action now: in reach, hands free, and the level's own conditions met.
func action_allowed(id: String) -> bool:
	if not _reachable(id):
		return false
	var s: Dictionary = _state.legacy
	if id == "professor":
		return not world.player.carrying
	if id in ["wood", "blades"]:
		return not world.player.carrying and not s[id]
	if id == "brazier1":
		return s.carry_item == "wood" and not s.lit[1]
	if id == "vent":
		return s.carry_item == "blades" and not s.fan_installed
	if world.player.carrying:
		return false
	if id == "exit":
		return _solved(s) and _lamps_lit == LAMP_SLOTS.size() \
				and not store.is_level_complete(world.SAVE_ZONE, world.SAVE_LEVEL)
	if id in ["mirror", "mirror2", "mirror3"]:
		return not s.receiver_lit
	if id.begins_with("crystal"):
		return not s.collected.has(int(id.trim_prefix("crystal"))) and _warming < 0
	return false

## What the explorer can use here now, as a record for the HUD: key, caption, target, invoke. {} for nothing.
func world_context() -> Dictionary:
	if not active():
		return {}
	var chosen := ""
	var distance := INF
	for id in pieces:
		if action_allowed(id) and world.player.position.distance_to(pieces[id].global_position) < distance:
			chosen = id
			distance = world.player.position.distance_to(pieces[id].global_position)
	if chosen.is_empty():
		return {}
	var caption: String = {
		"professor": "Free lesson / help",
		"wood": "Carry dry wood",
		"blades": "Carry fan blades",
		"brazier1": "Place fuel",
		"vent": "Install fan blades",
		"exit": "Open garden gate"
	}.get(chosen, "Rotate mirror")
	if chosen.begins_with("crystal"):
		caption = "Collect crystal" if _state.legacy.crystals[
			int(chosen.trim_prefix("crystal"))
		] >= 1 else "Warm crystal frost"
	return {
		"key": "Z1L1:" + chosen,
		"caption": caption,
		"target": _context_markers[chosen],
		"enabled": true,
		"allowed": Callable(self, "action_allowed").bind(chosen),
		"invoke": Callable(self, "commit_action").bind(chosen)
	}

## Does the action and saves it. The permission is checked again first. False when nothing happened.
func commit_action(id: String) -> bool:
	if not action_allowed(id):
		return false
	if id == "professor":
		if _needs_intro():
			return world.input_adapter.open_lesson("melting", "z1l1_melting")
		return world.input_adapter.open_lesson(
			"melting" if _state.legacy.melted[0] < 1 else ("fuel_air" if _state.legacy.melted[1] < 1 else "reflection")
		)
	if id == "exit":
		return finish()
	var next := _state.duplicate(true)
	var s: Dictionary = next.legacy
	var events: Array = []
	if id in ["wood", "blades"]:
		s[id] = true
		s.carry_item = id
	elif id == "brazier1" or id == "vent":
		var part: String = s.carry_item
		s.carry_item = ""
		if id == "brazier1":
			s.lit[1] = true
		else:
			s.fan_installed = true
			s.vent = 1
		events = _events([{"id": "hands_on", "event": "delivery:" + part, "members": []}], "delivery:" + part)
	elif id in ["mirror", "mirror2", "mirror3"]:
		if id == "mirror":
			s.mirror = (s.mirror + 1) % 8
		else:
			var index := int(id.right(1)) - 2
			s.relays[index] = (s.relays[index] + 1) % 8
	elif id.begins_with("crystal"):
		var index := int(id.trim_prefix("crystal"))
		if s.crystals[index] < 1:
			_warming = index
			_warm_charge = 0
			_sound("thaw_once")
			return true
		s.collected[index] = true
		events = _events([{"id": "pocket_scientist", "event": id, "members": ["melting_and_freezing:1:" + id]}], id)
	var okay: bool = store.update_run_with_events(snapshot(next), [], events, world)
	if not okay:
		last_error = store.last_error
		world.input_adapter.feedback = last_error
	else:
		world.input_adapter.feedback = ""
	return okay

## One sound for each change of the saved state, heard once when it happens. A load only remembers the state.
func _sound_changes(s: Dictionary) -> void:
	var was: Dictionary = _heard
	_heard = s.duplicate(true)
	if was.is_empty() or _attempt != _heard_attempt:
		_heard_attempt = _attempt
		return
	if was.mirror != s.mirror or was.relays != s.relays:
		_sound("rotate")
	if not was.wood and s.wood or not was.blades and s.blades:
		_sound("interact")
	if not was.lit[1] and s.lit[1]:
		_sound("ignite")
	if not was.fan_installed and s.fan_installed:
		_sound("vent")
	if not was.receiver_lit and s.receiver_lit:
		_sound("ignite")
	for i in range(3):
		if float(was.melted[i]) < 1.0 and float(s.melted[i]) >= 1.0:
			_sound("melt")
	for i in range(6):
		if float(was.crystals[i]) < 1.0 and float(s.crystals[i]) >= 1.0:
			_sound("melt")
	if s.collected.size() > was.collected.size():
		_sound("collect")

func _sound(cue: String) -> void:
	var audio: Node = world.get_node_or_null("/root/GameAudio") if is_instance_valid(world) else null
	if audio:
		audio.play(cue)

## Where the energy goes: the lamp's light into the first mirror, each lit mirror's beam, the fan's airflow and heater heat.
## Read from the same state and the same aim test as the puzzle, so the picture never disagrees with the rules.
func _present_effects() -> void:
	if not is_instance_valid(_effects):
		_effects = HEAT_FX.new()
		_effects.name = "GardenEffects"
		world.add_child(_effects)
	_effects.clear()
	_effects.still = is_instance_valid(world.prop_art) and world.prop_art.reduced
	var s: Dictionary = _state.legacy
	var names: Array = ["mirror", "mirror2", "mirror3", "receiver"]
	var directions: Array = [s.mirror] + s.relays
	var lit: bool = s.lit[2]
	if lit and is_instance_valid(pieces.get("mirror")):
		var head: Vector2 = _art_point("mirror", -42)
		if is_instance_valid(_lamp):
			# The lamp's flame sends the first beam; its warmth reaches a small ring around it.
			var flame: Vector2 = _lamp.visuals.global_position + Vector2(0, -50)
			_effects.beams.append({"from": flame, "to": head, "ends": true})
			_effects.heats.append(
				{
					"at": flame + Vector2(0, -6),
					"ground": _lamp.visuals.global_position,
					"strength": 0.8,
					"radius": 16.0,
					"range": 60.0
				}
			)
		else:
			_effects.beams.append({"from": head + Vector2(-70, -150), "to": head, "sun": true})
	for i in range(3):
		if not lit or not is_instance_valid(pieces.get(names[i])):
			break
		var origin: Vector2 = pieces[names[i]].global_position + Vector2(0, -42)
		var end: Vector2 = pieces[names[i + 1]].global_position + Vector2(0, -26 if i == 2 else -42)
		var angle: float = directions[i] * PI / 4
		var aim := Vector2(sin(angle), cos(angle) * .5).normalized()
		var reaches := aim.dot(origin.direction_to(end)) > .999
		var head: Vector2 = _art_point(names[i], -42)
		var target: Vector2 = _art_point(names[i + 1], -26 if i == 2 else -42) if reaches else head + aim * 150.0
		_effects.beams.append({"from": head, "to": target, "ends": reaches})
		lit = reaches
	if s.receiver_lit or _receiver_charge > 0.0:
		_effects.heats.append(
			{
				"at": _art_point("receiver", -20),
				"ground": _art_point("receiver", 0),
				"strength": 1.0 if s.receiver_lit else _receiver_charge,
				"radius": 20.0
			}
		)
	if s.receiver_lit and is_instance_valid(pieces.get("brazier2")):
		_effects.heats.append(
			{"at": _art_point("brazier2", -40), "ground": _art_point("brazier2", 0), "strength": 1.0, "range": 80.0}
		)
	if s.lit[1] and is_instance_valid(pieces.get("brazier1")):
		_effects.heats.append(
			{
				"at": _art_point("brazier1", -40),
				"ground": _art_point("brazier1", 0),
				"strength": 1.0 if s.fan_installed else 0.6,
				"range": 80.0
			}
		)
	if s.fan_installed and is_instance_valid(pieces.get("vent")) and is_instance_valid(pieces.get("ice1")):
		_effects.flows.append(
			{"from": _art_point("vent", -20), "to": _art_point("ice1", -20), "warm": s.lit[1], "width": 16.0}
		)

## A point on a piece's drawn artwork: its ground place, lifted by its elevation and then by rise.
func _art_point(id: String, rise: float) -> Vector2:
	var piece: Node2D = pieces[id]
	var art: Node2D = piece.get("visuals") if piece.get("visuals") is Node2D else piece
	return art.global_position + Vector2(0, rise)

func _mirror_aligned() -> bool:
	var directions: Array = [_state.legacy.mirror] + _state.legacy.relays
	var names: Array = ["mirror", "mirror2", "mirror3", "receiver"]
	for i in range(3):
		var origin: Vector2 = pieces[names[i]].global_position + Vector2(0, -42)
		var end: Vector2 = pieces[names[i + 1]].global_position + Vector2(0, -26 if i == 2 else -42)
		var angle: float = directions[i] * PI / 4
		if Vector2(sin(angle), cos(angle) * .5).normalized().dot(origin.direction_to(end)) <= .999:
			return false
	return true

func _environmental(delta: float) -> void:
	var s: Dictionary = _state.legacy
	if _warming >= 0:
		if not _reachable("crystal%d" % _warming):
			_warming = -1
			_warm_charge = 0
		else:
			_warm_charge += delta / 2.5
			if _warm_charge >= 1:
				var next := _state.duplicate(true)
				next.legacy.crystals[_warming] = 1.0
				if store.update_run_with_events(snapshot(next), [], [], world):
					_warming = -1
					_warm_charge = 0
	if not s.receiver_lit:
		_receiver_charge = clampf(
			_receiver_charge + delta / 3.0 if s.lit[2] and _mirror_aligned() else _receiver_charge - delta / 2.0,
			0,
			1
		)
		if _receiver_charge >= 1:
			var next := _state.duplicate(true)
			next.legacy.receiver_lit = true
			next.legacy.ignition = 1.0
			store.update_run_with_events(snapshot(next), [], [], world)
	for i in [1, 2]:
		var ready: bool = s.lit[i] and (s.fan_installed if i == 1 else s.receiver_lit)
		if not ready or s.melted[i] >= 1:
			continue
		_machine_heat[i] = minf(1, _machine_heat[i] + delta / (4.0 if i == 1 else 8.0))
		if _machine_heat[i] < 1:
			continue
		var next := _state.duplicate(true)
		next.legacy.melted[i] = 1.0
		var candidate := snapshot(next)
		candidate.checkpoint_progress = store.unlock_checkpoint(
			candidate.get("checkpoint_progress", {}),
			"C%d" % (i + 1),
			["C0", "C1", "C2", "C3"]
		)
		candidate.checkpoint.position = world.checkpoint_anchor("Z1L1", "C%d" % (i + 1)) - chunk.ground_origin
		store.update_run_with_events(
			candidate,
			[
				{
					"puzzle": "puzzle%d" % i,
					"type": TYPES[i],
					"topic": "fuel_air" if i == 1 else "reflection",
					"object": "vent" if i == 1 else "mirror"
				}
			],
			_puzzle_events(i),
			world
		)

func _update_carry() -> void:
	var carry: String = _state.legacy.carry_item if not _state.is_empty() else ""
	if is_instance_valid(_held) and _held.get_meta("unique_item_id", "") == carry:
		return
	if is_instance_valid(_held):
		world.player._grip_offsets.erase(_held.get_instance_id())
		_held.get_parent().remove_child(_held)
		_held.queue_free()
		_held = null
	world.player.carrying = not carry.is_empty()
	if carry.is_empty():
		world.player._sync_carry_socket()
		return
	var original: Sprite2D = pieces[carry].visuals.get_node("Artwork")
	_held = Sprite2D.new()
	_held.texture = original.texture
	_held.scale = original.scale
	_held.set_meta("unique_item_id", carry)
	var rotor: Texture2D = _rotor_texture() if carry == "blades" else null
	if rotor:
		_held.texture = rotor
		_held.scale = Vector2.ONE
	world.player.get_node("CarriedModule").add_child(_held)
	world.player._fit_carried_objects()
	world.player._play("carry_idle")
	world.player._sync_carry_socket()

## The checkpoints of this level, for the map: id, place, whether it is found and whether travel is allowed.
func world_checkpoints() -> Array:
	var result: Array = []
	var progress: Dictionary = store.data.active_run.get("state", {}).get("checkpoint_progress", {})
	for id in REGISTRY.definition("Z1L1").checkpoint_anchors:
		result.append(
			{
				"id": id,
				"name": id,
				"position": world.checkpoint_anchor("Z1L1", id),
				"attuned": id in progress.get("unlock_sequence", ["C0"]),
				"allowed": Callable(self, "_travel_allowed").bind(id)
			}
		)
	return result

func _travel_allowed(id: String) -> bool:
	return active() and not world.player.carrying \
			and id in store.data.active_run.get("state", {}).get("checkpoint_progress", {}).get("unlock_sequence", ["C0"])

## Moves the explorer to a found checkpoint of this level.
func world_travel_checkpoint(id: String) -> bool:
	if not _travel_allowed(id):
		return false
	for entry in world_checkpoints():
		if entry.id == id and entry.attuned:
			return world.activate("Z1L1", entry.position)
	return false

func _needs_intro() -> bool:
	return _state.legacy.melted[0] < 1 and store.data.extras.get("thermal_introduction_version") != 1

## Puts a lesson the professor has explained among the found Guides.
func acknowledge_help(topic: String) -> bool:
	var index: int = ["melting", "fuel_air", "reflection"].find(topic)
	if index < 0 or _state.legacy.melted[index] >= 1:
		return super.acknowledge_help(topic)
	return _can_write() \
			and store.update_run_with_events(snapshot(), [], _events([{"id": "good_question", "event": "help", "members": [], "guide": {"topic": topic, "object": "professor"}}], "puzzle%d" % index), world)

func _process(delta: float) -> void:
	if not active() or _state.is_empty():
		if is_instance_valid(_effects):
			_effects.clear()
		return
	_present_effects()
	_retry = maxf(0, _retry - delta)
	if _recovering:
		if _retry == 0:
			_recover()
		return
	if not _can_write():
		return
	if store.data.active_run.get("state", {}).get(RETROFIT) != 1:
		if not store.update_run_with_events(snapshot(), [], [], world):
			return
	if _needs_intro():
		world.input_adapter.offer_intro("melting", "z1l1_melting")
		return
	if store.data.extras.get("thermal_introduction_version") == 1:
		discover("melting", "lesson_melting")
	_present_barriers(_state.legacy)
	_present_crystals(_state.legacy)
	if targets.has(FIRST_ID) and _retry == 0 and not targets[FIRST_ID].verified_outcome(store, world).is_empty():
		commit_target(targets[FIRST_ID])
	_environmental(delta)
	_light_lamps(delta)
	auto_finish(not _state.is_empty() and _solved(_state.legacy) and _lamps_lit == LAMP_SLOTS.size(), delta)

func _solved(state: Dictionary) -> bool:
	if not state.melted.all(func(amount): return amount >= 1) or not state.wood or not state.fan_installed:
		return false
	for index in range(6):
		if state.collected.get(index) != true:
			return false
	return _placed(state) == LAMP_SLOTS.size()

func finish() -> bool:
	var okay := super.finish()
	if not okay:
		world.input_adapter.feedback = store.last_error
	else:
		chunk.tutorial = "Follow the trail to Frozen Mill."
	return okay

func _landed(origin: Vector2, destination: Vector2) -> void:
	if not _can_write() or world.player.carrying:
		return
	var model: RefCounted = world.models[0]
	var records: Dictionary = _state.legacy.get("traversal_completed", {})
	for route in _jumps:
		if records.has(route.id) or (route.id == "z1_l1_j2" and _state.legacy.melted[2] < 1):
			continue
		if not Geometry2D.is_point_in_polygon(origin, model.polygon(route.takeoff, chunk.ground_origin)) \
				or not Geometry2D.is_point_in_polygon(destination, model.polygon(route.landing, chunk.ground_origin)):
			continue
		var next := _state.duplicate(true)
		next.legacy.traversal_completed = records.duplicate()
		next.legacy.traversal_completed[route.id] = true
		if route.id == "z1_l1_j1":
			next.legacy.jump_practiced = true
		if store.update_run_with_events(snapshot(next), [], [], world) and route.id == "z1_l1_j1":
			if store.mark_jump_tutorial_seen():
				world.input_adapter.feedback = "Nice jump!"
		break

## Starts the return to a checkpoint after a fall in this level. False when the level is not active.
func recover_world_fall() -> bool:
	if not active() or _state.is_empty():
		return false
	world.input_adapter.stop_all("garden_fall", true)
	world.dead = true
	_recovering = true
	_recover()
	return true

func _recover() -> void:
	_recovering = not world.recover_world_checkpoint(world.access)
	if _recovering:
		world.dead = true
		_retry = 1.0

func _exit_tree() -> void:
	if is_instance_valid(_effects):
		_effects.queue_free()
	if is_instance_valid(pieces.get("exit")):
		pieces.exit.queue_free()
	for anchor in _details:
		if is_instance_valid(anchor):
			anchor.queue_free()
	super._exit_tree()
