class_name StillwaterWorld
extends "res://Scripts/World/Learning/subregion_adapter.gd"
## Z1L3 Stillwater Crossing. Lower the dam gate so the pool stands still, then freeze the still pool to walk across.
## Moving water carries thin ice away; the ice melts back. Saved: dam/gate (up, down), dam/pool (flowing, still,
## frozen), crossed, predicted. Record stillwater_version 2.

const PARTS = preload("res://Scripts/World/Zone1/Stillwater/stillwater_assembly.gd")
const CROSSING = preload("res://Scripts/World/Zone1/Stillwater/stillwater_crossing.gd")

const RECORD = "stillwater_version"
const VERSION := 2
const NOTE_SECONDS := 4.0
const SKIN_EVERY := 0.35

## Free help in three steps. The full steps stay in the lesson text.
const NUDGES := {
	"gate": "Look at the pool. Where does its water go?",
	"freeze": "The pool is still now. What must leave the water?",
	"cross": "The ice holds. Walk across to the islet.",
	"done": "You made the crossing. The gates are open."}
const PRINCIPLE := "Moving water keeps carrying thin ice away. Water that stands still can freeze. Cryo takes heat out of the water."
const MOVING := "Thin ice forms, and the moving water carries it away."
const MOVING_PROFESSOR := "Scaldwell: \"Moving water carries the thin ice away. Can you make it hold still?\""
const PREDICTION := "If the still water loses its heat, what will it become?"
const PREDICTIONS := {
	"stillwater_predict_ice": "Let's see. Take the heat out of the still water and watch.",
	"stillwater_predict_steam": "Steam comes when water gains heat. Here the water loses heat. Let's see what that does.",
	"stillwater_predict_nothing": "Let's see whether losing heat changes it. Take the heat out of the still water and watch."
}
var points: Dictionary = {}
var markers: Dictionary = {}
var crossing: Node
var _reservation_art: Array = []
var _note := 0.0
var _help_stage := ""
var _help_step := 0
var _retry := 0.0
var _prediction_attempt := ""
var _fall_recovery := false
var _death_saved := false
var _at_contact := false
var _skin_clock := 0.0
var _warned := false
var _heard: Dictionary = {}
var _heard_attempt := ""
var _migrated := false

# ---------------------------------------------------------------- the device on the pool

## One target on the pool at a time: the ice target while it is water, the melt target while it is ice. Two at one place
## would take turns under the beam. A saved outcome belongs to one target id for good, so each freeze or melt after the
## first gets the next number: pool_ice, pool_ice2, pool_ice3...
var _bound_kind := ""

func bind_crossing(host: Node2D) -> bool:
	var owner = host.chunks.get("Z1L3.shell")
	if owner == null or get_parent() != owner:
		return false
	for station in host.models[0].data.stations:
		if station.subregion == "Z1L3":
			points[station.id.get_slice(".", 1)] = host.models[0].v(station.ground_xy)
	var layout := points.duplicate()
	layout.origin = owner.ground_origin
	points.wheel = PARTS.wheel_at(points)
	points.pool = PARTS.pool_at(points)
	var okay := bind(host, owner, PARTS.definition(layout))
	if not okay:
		return false
	chunk.checkpoint_provider = self
	# The kit sprites only hold the places. The pictures are the crossing's pixel sheets.
	for key in ["dam/gate", "dam/pool"]:
		var artwork = component(key).visuals.get_node_or_null("Artwork")
		if artwork:
			artwork.visible = false
	for id in ["professor", "exit", "wheel"]:
		_marker(id, points[id])
	for art in host.props:
		if str(art.name).begins_with("Z1L3.court") or str(art.name).begins_with("Z1L3_court"):
			_reservation_art.append(art)
			art.hide()
	crossing = CROSSING.new()
	crossing.name = "StillPool"
	add_child(crossing)
	crossing.install(host, owner, points)
	# What glows for a place whose picture stands elsewhere (interaction_glow.gd): the wheel is drawn with the dam.
	markers.wheel.set_meta("glow_on", crossing.art.dam.get_parent().get_parent().get_parent())
	world.panels.intent_requested.connect(_prediction_intent)
	present()
	return true

func _marker(id: String, at: Vector2) -> void:
	var marker := Marker2D.new()
	marker.position = at - chunk.ground_origin - Vector2(0, float(world.raised_surface(at).get("height", 0)))
	chunk.add_child(marker)
	markers[id] = marker
	points[id] = at

# ---------------------------------------------------------------- saved state

## The state of a level nobody has touched yet: every part and item at its start.
func default_state() -> Dictionary:
	var state := super.default_state()
	state.merge({"crossed": false, "predicted": false, "deaths": 0, "death_pending": false})
	return state

func _supported_state(raw: Variant) -> bool:
	# The record version is settled by _migrate before a saved state is read: an old record has other parts.
	if not super._supported_state(raw):
		return false
	if not raw.get("crossed") is bool or not raw.get("predicted") is bool or not raw.get("deaths") is int \
			or raw.deaths < 0 or not raw.get("death_pending") is bool:
		return false
	var gate: String = raw.components["dam/gate"].phase
	var pool: String = raw.components["dam/pool"].phase
	# Water flows while the gate is up and stands while it is down. Ice stays whatever the gate does.
	if pool == "flowing" and gate != "up":
		return false
	if pool == "still" and gate != "down":
		return false
	return true

## A save from the old tray puzzle (record 1) starts this level again at its entry, with the new parts.
## Modes, lessons, stars and completed levels are kept: they live outside this record.
func refresh_binding() -> void:
	if world != null and is_instance_valid(chunk):
		_migrate()
	super.refresh_binding()

func _migrate() -> void:
	var run: Dictionary = store.data.active_run
	if REGISTRY.definition(subregion_id).completion_key != "%s:%d" % [run.get("zone", ""), int(run.get("level", 0))]:
		return
	if str(run.get("attempt_id", "")).is_empty() or not run.get("state") is Dictionary:
		return
	if int(run.state.get(RECORD, 1)) == VERSION and run.state.has(STATE_KEY):
		return
	if assemblies.is_empty():
		return
	var first_visit: bool = run.state.is_empty()
	run.state[RECORD] = VERSION
	# A finished level loads made: the gate down, the pool ice, the islet open. The player stays where they are.
	if store.is_level_complete("melting_and_freezing", 3):
		var solved := default_state()
		solved.components["dam/gate"].phase = "down"
		solved.components["dam/pool"].phase = "frozen"
		solved.crossed = true
		solved.predicted = true
		run.state[STATE_KEY] = solved
		run.state.checkpoint_progress = store.normalize_checkpoint_progress({}, ["C0", "C1", "C2"], ["C0", "C1", "C2"])
		for id in ["C0", "C1", "C2"]:
			run.state.checkpoint_progress = store.unlock_checkpoint(
				run.state.checkpoint_progress,
				id,
				["C0", "C1", "C2"]
			)
		run.state.checkpoint = "C2"
		return
	run.state[STATE_KEY] = default_state()
	run.state.checkpoint_progress = store.normalize_checkpoint_progress({}, ["C0", "C1", "C2"], ["C0"])
	run.state.checkpoint = "C0"
	# An old record starts again at the entry. On a first visit the explorer has just walked in, and stays there.
	_migrated = not first_visit

## The run's saved state with this level's part replaced by next (or by the current one). It is a copy.
func snapshot(next: Dictionary = {}) -> Dictionary:
	var value: Dictionary = _state if next.is_empty() else next
	var result := super.snapshot(value)
	result[RECORD] = VERSION
	result.death_pending = value.death_pending
	result.deaths = value.deaths
	var earned: Array = ["C0"]
	var c: Dictionary = value.components
	if c["dam/gate"].phase == "down" or c["dam/pool"].phase == "frozen" or value.crossed:
		earned.append("C1")
	if value.crossed:
		earned.append("C2")
	result.checkpoint_progress = store.normalize_checkpoint_progress(
		result.get("checkpoint_progress", {}),
		["C0", "C1", "C2"],
		earned
	)
	for id in earned:
		result.checkpoint_progress = store.unlock_checkpoint(result.checkpoint_progress, id, ["C0", "C1", "C2"])
	result.checkpoint = result.checkpoint_progress.latest_unlocked_checkpoint_id
	return result

func _target_kind() -> String:
	return "pool_melt" if not _state.is_empty() and _state.components["dam/pool"].phase == "frozen" else "pool_ice"

func _next_id(kind: String) -> String:
	var outcomes: Variant = store.data.active_run.get("state", {}).get("device_outcomes", {})
	var used := 0
	if outcomes is Dictionary:
		for key in outcomes:
			var rest := str(key).trim_prefix(kind)
			if str(key).begins_with(kind) and (rest.is_empty() or rest.is_valid_int()):
				used += 1
	return kind if used == 0 else "%s%d" % [kind, used + 1]

func _bind_targets() -> void:
	for target in targets.values():
		if is_instance_valid(target):
			target.queue_free()
	for id in targets:
		contract.targets.erase(id)
	targets.clear()
	_retry = 0
	var kind := _target_kind()
	_bound_kind = kind
	var melt := kind == "pool_melt"
	var id := _next_id(kind)
	var spec := {
		"id": id,
		"zone": "melting_and_freezing",
		"level": 3,
		"material": "water",
		"process": "melting" if melt else "freezing",
		"allowed_modes": ["thermal" if melt else "cryo"],
		"required_exposure": 3.0,
		"max_range": 100.0,
		"required_flags": ["off_ice" if melt else "still"]
	}
	# Only the first ice target introduces Cryo, and only if no freeze here has done so: a save from the old tray
	# puzzle already holds that receipt. Later freezes are plain observations.
	var receipts: Variant = store.data.extras.get(DEVICE.WORLD_INTRO.KEY, {})
	var milestones: Variant = receipts.get("milestones", {}) if receipts is Dictionary else {}
	var freezing: Variant = milestones.get("z1l3_freezing", {}) if milestones is Dictionary else {}
	var staged: bool = freezing is Dictionary and freezing.has("freezing")
	var introduces := id == "pool_ice" and not staged
	if introduces:
		spec.introductory_milestone = "z1l3_freezing"
	contract.targets[id] = {"component": "dam/pool", "spec": spec, "milestone": "z1l3_freezing" if introduces else ""}
	var target = TARGET.new()
	target.name = id
	chunk.add_child(target)
	target.global_position = points.pool - Vector2(0, 8)
	target.set_meta("ground_xy", points.pool)
	targets[id] = target
	target.cue_radius = 40.0
	if not target.configure(spec, world, store):
		targets.erase(id)
		target.queue_free()
		return
	target.bind_live_context(Callable(self, "sample_for").bind(id), Callable(self, "flags_for").bind(id))
	target.outcome_ready.connect(func(_outcome): commit_target(target))

## The pool's one target, whatever its number.
func pool_target() -> Node:
	for target in targets.values():
		if is_instance_valid(target):
			return target
	return null

## What the target is made of now, for the device's rules: its fixed values and those read from the level's state.
func sample_for(id: String) -> Dictionary:
	if _state.is_empty():
		return {}
	var frozen: bool = _state.components["dam/pool"].phase == "frozen"
	var melt: bool = id.begins_with("pool_melt")
	return {
		"material": "water",
		"state": "solid" if frozen else "liquid",
		"amount": 1,
		"phase_region": "melting" if melt else "freezing",
		"heat_flow": "in" if melt else "out"
	}

## The conditions of a target (true or false each), read from the level's saved state.
func flags_for(id: String) -> Dictionary:
	if _state.is_empty():
		return {"still": false, "off_ice": false}
	return {
		"still": _state.components["dam/pool"].phase == "still",
		"off_ice": not crossing.on_ice(world.player.position)
	}

## Saves what the Phase Device did to a target of this level. False when the outcome is not this level's.
func commit_target(target: Node) -> bool:
	if not _can_write() or not owns_target(target):
		return false
	var outcome: Dictionary = target.verified_outcome(store, world)
	if outcome.is_empty():
		return false
	var next := _state.duplicate(true)
	var pool: Dictionary = next.components["dam/pool"]
	if outcome.process == "freezing":
		if pool.phase != "still":
			return false
		pool.phase = "frozen"
	else:
		if pool.phase != "frozen" or crossing.on_ice(world.player.position):
			return false
		pool.phase = "still" if next.components["dam/gate"].phase == "down" else "flowing"
	var events: Array = _events(
		[{"id": "four_changes", "event": "observe-" + outcome.process, "members": [outcome.process]}],
		outcome.id
	)
	if outcome.process == "freezing":
		events.append_array(_events([{"id": "ice_builder", "members": []}], outcome.id))
	var okay: bool = store.commit_device_outcome(target, snapshot(next), world, [], events)
	if not okay:
		_failed()
		_retry = 1
	return okay

func _failed() -> void:
	last_error = store.last_error
	world.input_adapter.feedback = "The game couldn't save. Your progress is kept. Try again. " + last_error

func _commit(next: Dictionary, successes: Array = [], events: Array = []) -> bool:
	if not _supported_state(next):
		return false
	if not store.update_run_with_events(snapshot(next), successes, events, world):
		_failed()
		return false
	world.input_adapter.feedback = ""
	return true

# ---------------------------------------------------------------- the hand wheel, the exit and help

func _near(id: String) -> bool:
	# The distance first. Every test here only reads and all must pass, so the answer is the same; the HUD asks for
	# every marker several times a second, and most are far away.
	if markers.has(id) and world.player.position.distance_to(points[id]) >= 42:
		return false
	if not _can_write() or not markers.has(id) or world.player.jump_elapsed >= 0 \
			or (world.player.action_elapsed >= 0 and not _at_contact) \
			or world.player.position.distance_to(points[id]) >= 42 \
			or not world.world_contact_allowed(world.player.position, points[id]):
		return false
	var query := PhysicsRayQueryParameters2D.create(
		world.player.position,
		points[id],
		1 | 2 | 8,
		[world.player.get_rid()]
	)
	query.hit_from_inside = true
	return world.get_world_2d().direct_space_state.intersect_ray(query).is_empty()

## Whether the explorer can do this action now: in reach, hands free, and the level's own conditions met.
func action_allowed(id: String) -> bool:
	if not _near(id) or world.player.carrying:
		return false
	match id:
		"professor", "wheel":
			return true
		"exit":
			return _complete()
	return false

## What the explorer can use here now, as a record for the HUD: key, caption, target, invoke. {} for nothing.
func world_context() -> Dictionary:
	var gate: String = _state.components["dam/gate"].phase if not _state.is_empty() else "up"
	var captions := {
		"professor": "Professor: freezing lesson and free help",
		"wheel": "Turn the hand wheel: gate down" if gate == "up" else "Turn the hand wheel: gate up",
		"exit": "Leave Stillwater Crossing"
	}
	var chosen := ""
	var distance := INF
	for id in markers:
		if action_allowed(id) and world.player.position.distance_to(points[id]) < distance:
			chosen = id
			distance = world.player.position.distance_to(points[id])
	if chosen.is_empty():
		return {}
	return {
		"key": "Z1L3:" + chosen,
		"caption": captions[chosen],
		"target": markers[chosen],
		"enabled": true,
		"allowed": Callable(self, "action_allowed").bind(chosen),
		"invoke": Callable(self, "commit_action").bind(chosen)
	}

## Does the action and saves it. The permission is checked again first. False when nothing happened.
func commit_action(id: String) -> bool:
	if not action_allowed(id):
		return false
	if id == "professor":
		_next_help()
		return world.input_adapter.open_lesson("freezing", "z1l3_freezing")
	if id == "exit":
		return finish()
	world.input_adapter.stop_all("stillwater_action", true)
	var attempt: String = _attempt
	var contact := func():
		_at_contact = true
		if attempt == _attempt and action_allowed(id):
			_turn_wheel()
		_at_contact = false
	return world.player.perform_action("operate", contact, .5)

## The gate drops into its slot, or rises. The pool follows the gate unless it is ice: ice does not flow.
func _turn_wheel() -> bool:
	var next := _state.duplicate(true)
	var c: Dictionary = next.components
	if c["dam/gate"].phase == "up":
		c["dam/gate"].phase = "down"
		if c["dam/pool"].phase == "flowing":
			c["dam/pool"].phase = "still"
	else:
		c["dam/gate"].phase = "up"
		if c["dam/pool"].phase == "still":
			c["dam/pool"].phase = "flowing"
	var successes: Array = []
	if c["dam/gate"].phase == "down":
		successes = [{"puzzle": "dam_gate", "type": "stillwater_gate", "topic": "freezing", "object": "dam_gate"}]
	return _commit(next, successes)

## Where the player is in the chain of ideas. Read from the state, never saved.
func _stage() -> String:
	var c: Dictionary = _state.components
	if not DEVICE.has_lesson(store.data, DEVICE.MILESTONES.z1l3_freezing):
		return "guided"
	if _state.crossed:
		return "done"
	if c["dam/pool"].phase == "frozen":
		return "cross"
	return "freeze" if c["dam/pool"].phase == "still" else "gate"

func _next_help() -> void:
	var stage := _stage()
	if stage != _help_stage:
		_help_stage = stage
		_help_step = 0
	_help_step = mini(3, _help_step + 1)

## The first visit keeps the lesson's first two paragraphs. After it: nudge, principle, full steps.
func lesson(topic: String) -> Dictionary:
	var content := super.lesson(topic)
	if topic != "freezing" or _state.is_empty() or content.get("paragraphs", []).size() < 3:
		return content
	var all: Array = content.paragraphs
	var stage := _stage()
	if stage == "guided":
		content.paragraphs = all.slice(0, 2)
	else:
		var said: Array = [NUDGES[stage]]
		if _help_step >= 2:
			said.append(PRINCIPLE)
		if _help_step >= 3:
			said.append(all[2])
		content.paragraphs = said
	return content

# ---------------------------------------------------------------- presenting

## Called when levels open or close: binds the save if the explorer is here, else shows the level from afar.
func sync_world_permissions() -> void:
	if world.active_chunk() == chunk:
		refresh_binding()
		if active() and not _state.is_empty():
			return
	_geometry({})

func _geometry(state: Dictionary) -> void:
	if not is_instance_valid(crossing):
		return
	# A finished level shows its crossing: the gate down, the pool ice and the islet open.
	if state.is_empty() or store.is_level_complete("melting_and_freezing", 3):
		if store.is_level_complete("melting_and_freezing", 3) and (state.is_empty() or not active()):
			crossing.present("down", "frozen", true)
			return
		if state.is_empty():
			crossing.present("up", "flowing", false)
			return
	crossing.present(state.components["dam/gate"].phase, state.components["dam/pool"].phase, state.crossed)

## Draws the level as its saved state says: things, ground and words. It changes no progress.
func present() -> void:
	if _state.is_empty():
		return
	_sound_changes(_state)
	super.present()
	_geometry(_state)
	var c: Dictionary = _state.components
	chunk.quests = [
		{
			"at": points.wheel,
			"text": "Make the pool hold still",
			"state": "done" if c["dam/gate"].phase == "down" or c["dam/pool"].phase == "frozen" or _state.crossed else "active"
		},
		{
			"at": points.pool,
			"text": "Freeze the still pool",
			"state": "done" if c["dam/pool"].phase == "frozen" or _state.crossed else "active"
		},
		{"at": points.exit, "text": "Cross to the islet", "state": "done" if _state.crossed else "active"}
	]
	var stage := _stage()
	if stage == "guided":
		chunk.tutorial = "Talk to the Professor about freezing."
	else:
		chunk.tutorial = {
			"gate": "Moving water. Can you make the pool hold still?",
			"freeze": "Still water. Take the heat out of it.",
			"cross": "Ice. Walk across to the islet.",
			"done": "The gates are open. The exit is on the islet."
		}[stage]

func _on_islet(at: Vector2) -> bool:
	return crossing.on_islet(at)

func _complete() -> bool:
	return not _state.is_empty() and _state.crossed

## True only while finish() is saving a level whose final state has been verified.
func completion_authorized() -> bool:
	return _pending_finish and active() and _complete()

func finish() -> bool:
	if not _complete():
		return false
	_pending_finish = true
	var okay: bool = store.finish_level("melting_and_freezing", 3, [], world)
	_pending_finish = false
	if not okay:
		_failed()
	return okay

func _process(delta: float) -> void:
	if _note > 0:
		_note -= delta
		if _note <= 0 and is_instance_valid(world):
			world.input_adapter.feedback = ""
	if _fall_recovery:
		_retry = maxf(0, _retry - delta)
		if _retry == 0:
			_save_death()
		return
	if not _can_write():
		return
	if store.data.active_run.state.get(RECORD) != VERSION and not _commit(_state):
		return
	if _migrated:
		_migrated = false
		if world.player.position.distance_to(world.checkpoint_anchor("Z1L3", "C0")) > 48:
			world.activate("Z1L3", world.checkpoint_anchor("Z1L3", "C0"))
	if DEVICE.has_lesson(store.data, DEVICE.MILESTONES.z1l3_freezing):
		discover("freezing", "cooling_tool")
	if _state.death_pending:
		var next := _state.duplicate(true)
		next.death_pending = false
		var events := []
		var checkpoint: String = snapshot().checkpoint_progress.latest_unlocked_checkpoint_id
		if checkpoint != "C0" and world.safe_ground.is_equal_approx(world.checkpoint_anchor(subregion_id, checkpoint)):
			events = _events([{"id": "safe_return", "event": str(next.deaths), "members": []}], "respawn")
		if not _commit(next, [], events):
			return
	_retry = maxf(0, _retry - delta)
	for target in targets.values():
		if is_instance_valid(target) and not target.is_committed() and _retry == 0 \
				and not target.verified_outcome(store, world).is_empty():
			commit_target(target)
	if _bound_kind != _target_kind() or (pool_target() != null and pool_target().is_committed()):
		_bind_targets()
	auto_finish(_complete(), delta)
	present()
	_watch_device(delta)
	var c: Dictionary = _state.components
	var here: Vector2 = world.player.position
	if not _state.crossed and world.player.jump_elapsed < 0 and _on_islet(here):
		if c["dam/pool"].phase == "frozen":
			var next := _state.duplicate(true)
			next.crossed = true
			_commit(next)
		elif world.recover_world_checkpoint(world.access):
			# An old save may stand on the islet before the crossing. The gates would lock the player in.
			world.input_adapter.feedback = "The islet is closed until you cross."
			_note = NOTE_SECONDS
	if c["dam/pool"].phase == "still" and not _state.predicted and world.input_adapter.modal.is_empty() \
			and world.input_adapter.demonstration_ready():
		open_prediction()

## The cold beam on moving water makes thin ice that drifts off. Thermal on the ice under the explorer's feet waits.
func _watch_device(delta: float) -> void:
	var emitter: Node = world.input_adapter.emitter
	var firing: bool = is_instance_valid(emitter) and emitter.held and emitter.available()
	_skin_clock = maxf(0, _skin_clock - delta)
	if not firing:
		return
	var mode: String = store.selected_device_mode()
	var here: Vector2 = world.player.position
	if mode == "thermal" and crossing.on_ice(here) and _state.components["dam/pool"].phase == "frozen":
		world.input_adapter.feedback = "Step off the ice first."
		_note = NOTE_SECONDS
		return
	if mode != "cryo":
		return
	var point: Vector2 = here + emitter.facing.normalized() * 70.0
	var on_pool: bool = crossing.pool_rect().has_point(point) and _state.components["dam/pool"].phase == "flowing"
	var on_river: bool = crossing.on_river(point)
	if not on_pool and not on_river:
		return
	if _skin_clock == 0:
		crossing.skin(point, Vector2.RIGHT if on_pool else Vector2.DOWN)
		_skin_clock = SKIN_EVERY
	# Scaldwell says it the first time, and his line stays while the beam is held. After that, the short line.
	if world.input_adapter.feedback != MOVING_PROFESSOR or _note <= 0:
		var said: String = MOVING if _warned else MOVING_PROFESSOR
		# The wrong-try mark and sound once, when the line appears, not every frame the beam is held.
		if world.input_adapter.feedback != said and world.get("puzzle_feedback"):
			world.puzzle_feedback.said(said)
		world.input_adapter.feedback = said
	_note = NOTE_SECONDS
	_warned = true

# ---------------------------------------------------------------- falls and checkpoints

## Starts the return to a checkpoint after a fall in this level. False when the level is not active.
func recover_world_fall() -> bool:
	if not active() or _state.is_empty():
		return false
	world.input_adapter.stop_all("stillwater_fall", true)
	world.dead = true
	_fall_recovery = true
	_death_saved = false
	_retry = 0
	_save_death()
	return true

func _save_death() -> void:
	if not _death_saved:
		var next := _state.duplicate(true)
		next.deaths += 1
		next.death_pending = true
		_death_saved = _commit(next)
		if not _death_saved:
			_retry = 1
			return
	_fall_recovery = false
	if not world.recover_world_checkpoint(world.access):
		_fall_recovery = true
		world.dead = true
		_retry = 1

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
				"position": world.checkpoint_anchor("Z1L3", id),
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
	return _travel_allowed(id) and world.activate("Z1L3", world.checkpoint_anchor("Z1L3", id))

# ---------------------------------------------------------------- the prediction

## Asked once, before the first freeze: what will still water become if it loses its heat?
func open_prediction() -> bool:
	_prediction_attempt = _attempt
	world.input_adapter._begin_modal("stillwater_prediction")
	world.panels.open_panel(
		"guides.library",
		{
			"title": "Predict",
			"body": PREDICTION,
			"speaker": "professor_z1",
			"search": false,
			"rows": [],
			"actions": [
				{"id": "stillwater_predict_ice", "label": "Ice", "enabled": true},
				{"id": "stillwater_predict_steam", "label": "Steam", "enabled": true},
				{"id": "stillwater_predict_nothing", "label": "Nothing", "enabled": true}
			]
		}
	)
	return true

func _prediction_intent(_panel: String, id: String, payload: Dictionary) -> void:
	if payload.get("view_revision") != world.panels.revision or not active() \
			or _prediction_attempt != _attempt or not world._focused or world._suspended or world.dead:
		return
	var modal: String = world.input_adapter.modal
	if modal == "stillwater_prediction" and PREDICTIONS.has(id):
		world.panels.open_panel(
			"guides.library",
			{
				"title": "Predict",
				"body": PREDICTION + "\n\n" + PREDICTIONS[id],
				"speaker": "professor_z1",
				"search": false,
				"rows": [],
				"actions": [{"id": "close", "label": "Try it", "enabled": true}]
			}
		)
		var next := _state.duplicate(true)
		next.predicted = true
		# Writes wait for the panel; the answer is kept in memory until the world runs again.
		_state = next
		store.data.active_run.state[STATE_KEY] = next.duplicate(true)
		return

func _exit_tree() -> void:
	for art in _reservation_art:
		if is_instance_valid(art):
			art.show()
	super._exit_tree()

## One sound for each change of the saved state, heard once when it happens. A load only remembers the state.
func _sound_changes(state: Dictionary) -> void:
	var was: Dictionary = _heard
	_heard = state.duplicate(true)
	if was.is_empty() or _attempt != _heard_attempt:
		_heard_attempt = _attempt
		return
	var a: Dictionary = was.components
	var b: Dictionary = state.components
	if a["dam/gate"].phase != b["dam/gate"].phase:
		_sound("valve")
	if a["dam/pool"].phase != "frozen" and b["dam/pool"].phase == "frozen":
		_sound("freeze_complete")
	if a["dam/pool"].phase == "frozen" and b["dam/pool"].phase != "frozen":
		_sound("melt")
	if not was.crossed and state.crossed:
		_sound("land")

func _sound(cue: String) -> void:
	var audio: Node = world.get_node_or_null("/root/GameAudio") if is_instance_valid(world) else null
	if audio:
		audio.play(cue)
