class_name WorkshopWorld
extends "res://Scripts/World/Learning/subregion_adapter.gd"
## Z1L5 Snowbound Workshop. Finn's workshop tap is broken and will not close. Freeze the water in the pipe with Cryo so
## it plugs the pipe, take the broken tap off, fit the new tap from Finn's bench, then melt the pipe with Thermal so
## water runs into the barrel. Taking the tap off while the water flows makes a spray; putting a tap back on stops it.
## Moving water will not freeze. Saved: pipe/water, pipe/tap, pipe/barrel, bench/new_tap (and the item new_tap),
## predicted, solved, deaths. Record pipe_version 2. The pictures are workshop_pipeworks.gd's.

const PARTS = preload("res://Scripts/World/Zone1/Workshop/workshop_assembly.gd")
const PIPEWORKS = preload("res://Scripts/World/Zone1/Workshop/workshop_pipeworks.gd")
const LAYOUT = preload("res://Scripts/World/Zone1/Workshop/workshop_layout.gd")

const REGION := "Z1L5"
const RECORD := "pipe_version"
const VERSION := 2
const CHECKPOINTS := ["C0", "C1", "C2"]
const BLUEPRINT_ID := "melting_and_freezing:5:boat_blueprint"
const ITEM := "new_tap"
const NOTE_SECONDS := 4.0

## The explorer's thought at each stage: the next question, never the answer.
const THOUGHTS := {
	"freeze": "The tap won't close. How do I stop the water before it gets there?",
	"swap": "The pipe is frozen. Is the water still coming?",
	"fetch": "No tap, and no water. Finn's bench had a new one.",
	"fit": "Now the new tap goes on the pipe.",
	"melt": "The new tap is on. Now let the water through.",
	"spray": "Water everywhere! I have to put the old tap back on.",
	"done": "Water again. The way out is through the door.",
}

## Free help in three steps: a nudge, then the principle, then the lesson's full steps.
const NUDGES := {
	"freeze": "The tap won't close. Can you stop the water before it reaches the tap?",
	"swap": "Ice does not flow. With the pipe frozen, what can you change?",
	"fetch": "Finn left a new tap on his bench.",
	"fit": "Fit the new tap on the end of the pipe.",
	"melt": "The ice is still in the pipe. What turns ice back into water?",
	"spray": "Moving water won't freeze. Put the old tap back on first, then freeze the pipe.",
	"done": "The workshop has water. The way out is through the door.",
}
const PRINCIPLE := "Water flows. Ice does not. Freeze the water in the pipe and it plugs the pipe. Melt it, and it flows again."
const SPRAY := "Pip: \"That's a lot of me! With no tap, the water just pours out.\""
const MOVING := "Scaldwell: \"The water keeps moving. Put the old tap back on first.\""
const ALREADY_ICE := "It's already ice."
const ALREADY_WATER := "The water is already liquid."

## The new tap on running water: it will not go on, so the level cannot be finished without freezing the pipe.
const PUSHED_OFF := "The rushing water pushes the new tap off. Put it back on the bench, put the old tap back on, and freeze the pipe first."
const HANDS_FULL := "The water is too strong for the new tap. Put it on the bench, then put the old tap back on."
const OLD_FIRST := "The old tap is still on. Take it off first."
const PREDICTION := "If the water in the pipe freezes, can it still flow?"
const PREDICTIONS := {
	"workshop_predict_yes": "Ice keeps its shape. Can it run along a pipe? Freeze it and watch the drip.",
	"workshop_predict_no": "Let's see. Freeze the pipe and watch the drip.",
	"workshop_predict_little": "Ice keeps its shape. Freeze it and watch whether the drip stops.",
}
var points: Dictionary = {}
var markers: Dictionary = {}
var pipeworks: Node
var _reservation_art: Array = []
var _note := 0.0
var _help_stage := ""
var _help_step := 0
var _help_opened := 0
var _retry := 0.0
var _question_attempt := ""
var _fall_recovery := false
var _death_saved := false
var _at_contact := false
var _device_said := ""
var _heard: Dictionary = {}
var _heard_attempt := ""
var _loaded_attempt := ""
var _migrated := false
var _bound: Dictionary = {}
var _water_voice: AudioStreamPlayer2D

static func boat_blueprint_unlocked(profile: Dictionary) -> bool:
	var extras: Variant = profile.get("extras")
	if not extras is Dictionary:
		return false
	var receipts: Variant = extras.get("independent_puzzle_ids")
	return receipts is Dictionary and receipts.get(BLUEPRINT_ID) == "freeze_jig_release"

func bind_workshop(host: Node2D) -> bool:
	var owner = host.chunks.get(REGION + ".shell")
	if owner == null or get_parent() != owner:
		return false
	for station in host.models[0].data.stations:
		if station.subregion == REGION:
			points[station.id.get_slice(".", 1)] = host.models[0].v(station.ground_xy)
	var layout := points.duplicate()
	layout.origin = owner.ground_origin
	if not bind(host, owner, PARTS.definition(layout), _completion_ready):
		return false
	bind_professor_help(points.professor, "workshop")
	pipeworks = PIPEWORKS.new()
	pipeworks.name = "WorkshopPipe"
	add_child(pipeworks)
	pipeworks.install(host, owner)
	chunk.checkpoint_provider = self
	for key in ["pipe/water", "pipe/tap", "pipe/barrel", "bench/new_tap"]:
		var artwork = component(key).visuals.get_node_or_null("Artwork")
		if artwork:
			artwork.visible = false
	points.tap = LAYOUT.PLACES.tap_stand
	points.bench = LAYOUT.PLACES.bench_stand
	for id in ["exit", "tap", "bench"]:
		_marker(id, points[id])
	if is_instance_valid(pipeworks):
		markers.tap.set_meta("glow_on", pipeworks.tap_anchor)
	for art in world.props:
		if str(art.get_meta("station_id", "")).begins_with(REGION + ".court"):
			_reservation_art.append(art)
			art.hide()
	_water_voice = _voice("water_run")
	world.panels.intent_requested.connect(_question_intent)
	sync_world_permissions()
	return true

func _marker(id: String, at: Vector2) -> void:
	var marker := Marker2D.new()
	marker.position = at - chunk.ground_origin - Vector2(0, float(world.raised_surface(at).get("height", 0)))
	chunk.add_child(marker)
	markers[id] = marker

func _voice(kind: String) -> AudioStreamPlayer2D:
	var audio: Node = world.get_node_or_null("/root/GameAudio")
	var voice := AudioStreamPlayer2D.new()
	voice.name = "Workshop_" + kind
	if audio and audio.has_method("loop_stream"):
		voice.stream = audio.loop_stream(kind)
	voice.volume_db = -17.0
	voice.max_distance = 420.0
	voice.attenuation = 1.6
	add_child(voice)
	return voice

# ---------------------------------------------------------------- saved state

## The state of a level nobody has touched yet: every part and item at its start.
func default_state() -> Dictionary:
	var state := super.default_state()
	state.merge({"predicted": false, "solved": false, "deaths": 0, "death_pending": false})
	return state

## The new tap's part follows the item's one owner; the barrel is full once the level is solved.
static func settle(state: Dictionary) -> void:
	var c: Dictionary = state.components
	var owner: String = state.items.get(ITEM, PARTS.BENCH_OWNER)
	c["bench/new_tap"].phase = {"player": "carried", PARTS.FITTED_OWNER: "fitted"}.get(owner, "bench")
	c["pipe/barrel"].phase = "full" if state.get("solved", false) else "empty"

func _supported_state(raw: Variant) -> bool:
	# The record version is settled by _migrate before a saved state is read: an old record has other parts.
	if not super._supported_state(raw):
		return false
	for key in ["predicted", "solved", "death_pending"]:
		if not raw.get(key) is bool:
			return false
	if not raw.get("deaths") is int or raw.deaths < 0:
		return false
	var owner: Variant = raw.items.get(ITEM)
	if not owner in [PARTS.BENCH_OWNER, "player", PARTS.FITTED_OWNER]:
		return false
	var tap: String = raw.components["pipe/tap"].phase
	if (tap == "fitted") != (owner == PARTS.FITTED_OWNER):
		return false
	if raw.solved and tap != "fitted":
		return false
	var expected: Dictionary = raw.duplicate(true)
	settle(expected)
	for key in expected.components:
		if expected.components[key].phase != raw.components[key].phase:
			return false
	return true

## A save from the old workshop (mirrors, jig and plank) starts this level again at its entry, with the new parts.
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
	# A finished level loads made: the new tap on, the water running, the barrel full.
	if store.is_level_complete("melting_and_freezing", 5):
		run.state[STATE_KEY] = solved_state()
		run.state.checkpoint_progress = store.normalize_checkpoint_progress({}, CHECKPOINTS, CHECKPOINTS)
		for id in CHECKPOINTS:
			run.state.checkpoint_progress = store.unlock_checkpoint(run.state.checkpoint_progress, id, CHECKPOINTS)
		run.state.checkpoint = "C2"
		return
	run.state[STATE_KEY] = default_state()
	run.state.checkpoint_progress = store.normalize_checkpoint_progress({}, CHECKPOINTS, ["C0"])
	run.state.checkpoint = "C0"
	# An old record starts again at the entry. On a first visit the explorer has just walked in, and stays there.
	_migrated = not first_visit

## The level's state after its puzzle is solved, for showing a finished level.
func solved_state() -> Dictionary:
	var state := default_state()
	state.items[ITEM] = PARTS.FITTED_OWNER
	state.components["pipe/tap"].phase = "fitted"
	state.predicted = true
	state.solved = true
	settle(state)
	return state

## The run's saved state with this level's part replaced by next (or by the current one). It is a copy.
func snapshot(next: Dictionary = {}) -> Dictionary:
	var value: Dictionary = _state if next.is_empty() else next
	var result := super.snapshot(value)
	result[RECORD] = VERSION
	var earned: Array = ["C0"]
	var c: Dictionary = value.components
	if c["pipe/water"].phase == "frozen" or c["pipe/tap"].phase == "fitted" or value.solved:
		earned.append("C1")
	if value.solved:
		earned.append("C2")
	result.checkpoint_progress = store.normalize_checkpoint_progress(
		result.get("checkpoint_progress", {}),
		CHECKPOINTS,
		earned
	)
	for id in earned:
		result.checkpoint_progress = store.unlock_checkpoint(result.checkpoint_progress, id, CHECKPOINTS)
	result.checkpoint = result.checkpoint_progress.latest_unlocked_checkpoint_id
	return result

static func spraying(state: Dictionary) -> bool:
	var c: Dictionary = state.get("components", {})
	return c.get("pipe/tap", {}).get("phase") == "removed" and c.get("pipe/water", {}).get("phase") == "flowing"

## Where the player is in the chain of ideas. Read from the state, never saved.
func _stage() -> String:
	var c: Dictionary = _state.components
	if _state.solved:
		return "done"
	var tap: String = c["pipe/tap"].phase
	var frozen: bool = c["pipe/water"].phase == "frozen"
	if tap == "removed" and not frozen:
		return "spray"
	if tap == "broken":
		return "swap" if frozen else "freeze"
	if tap == "removed":
		return "fit" if _state.items[ITEM] == "player" else "fetch"
	return "melt"

# ---------------------------------------------------------------- the device on the pipe

## One target at a time, by what the pipe holds: melt while it is ice, freeze while its water is held by a tap. A saved
## outcome belongs to one target id for good, so each freeze or melt after the first gets the next number.
func _kinds() -> Dictionary:
	if _state.is_empty():
		return {}
	if _state.components["pipe/water"].phase == "frozen":
		return {"pipe": "pipe_melt"}
	if not spraying(_state):
		return {"pipe": "pipe_ice"}
	return {}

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
	_bound = _kinds()
	for place in _bound:
		var kind: String = _bound[place]
		var melt := kind.ends_with("_melt")
		var id := _next_id(kind)
		var spec := {
			"id": id,
			"zone": "melting_and_freezing",
			"level": 5,
			"material": "water",
			"process": "melting" if melt else "freezing",
			"allowed_modes": ["thermal" if melt else "cryo"],
			"required_exposure": 3.0,
			"max_range": 105.0,
			"required_flags": ["ready"]
		}
		contract.targets[id] = {"component": "pipe/water", "spec": spec, "place": place}
		var target = TARGET.new()
		target.name = id
		chunk.add_child(target)
		var at: Vector2 = LAYOUT.PLACES.pipe_target
		target.global_position = chunk.to_global(
			at - chunk.ground_origin - Vector2(0, LAYOUT.FLOOR + LAYOUT.PIPE_HEIGHT - 6)
		)
		target.set_meta("ground_xy", at)
		targets[id] = target
		target.cue_radius = 40.0
		if not target.configure(spec, world, store):
			targets.erase(id)
			target.queue_free()
			continue
		target.bind_live_context(Callable(self, "sample_for").bind(id), Callable(self, "flags_for").bind(id))
		target.outcome_ready.connect(func(_outcome): commit_target(target))

## What the target is made of now, for the device's rules: its fixed values and those read from the level's state.
func sample_for(id: String) -> Dictionary:
	if _state.is_empty() or not contract.targets.has(id):
		return {}
	var melt := id.contains("_melt")
	var frozen: bool = _state.components["pipe/water"].phase == "frozen"
	return {"material": "water", "state": "solid" if frozen else "liquid", "amount": 1,
		"phase_region": "melting" if melt else "freezing", "heat_flow": "in" if melt else "out"}

## The conditions of a target (true or false each), read from the level's saved state.
func flags_for(id: String) -> Dictionary:
	if _state.is_empty() or not contract.targets.has(id):
		return {"ready": false}
	var frozen: bool = _state.components["pipe/water"].phase == "frozen"
	return {"ready": frozen if id.contains("_melt") else (not frozen and not spraying(_state))}

## Saves what the Phase Device did to a target of this level. False when the outcome is not this level's.
func commit_target(target: Node) -> bool:
	if not _can_write() or not owns_target(target):
		return false
	var outcome: Dictionary = target.verified_outcome(store, world)
	if outcome.is_empty() or not contract.targets.has(outcome.id):
		return false
	var next := _state.duplicate(true)
	var water: Dictionary = next.components["pipe/water"]
	if outcome.process == "freezing":
		if water.phase != "flowing" or spraying(next):
			return false
		water.phase = "frozen"
	else:
		if water.phase != "frozen":
			return false
		water.phase = "flowing"
	var successes := _solve(next)
	settle(next)
	var events: Array = _events(
		[{"id": "four_changes", "event": "observe-" + outcome.process, "members": [outcome.process]}],
		outcome.id
	)
	var prior: Variant = store.data.active_run.state.get("device_outcomes", {})
	if outcome.process == "melting" and prior is Dictionary:
		for key in prior:
			if str(key).begins_with("pipe_ice"):
				events.append_array(_events([{"id": "back_and_forth", "members": []}], outcome.id))
				break
	if not store.commit_device_outcome(target, snapshot(next), world, successes, events):
		_failed()
		_retry = 1
		return false
	if spraying(next):
		_think(SPRAY)
	return true

## The first time water runs through the new tap, the level is solved: the barrel fills, the stove is lit and the boat
## plan is found. Its receipt keeps the old workshop's ID and type, which the Dock reads.
func _solve(next: Dictionary) -> Array:
	# Only a melt calls this: the water runs through the new tap because the ice behind it has melted.
	if next.solved or next.components["pipe/tap"].phase != "fitted" or next.components["pipe/water"].phase != "flowing":
		return []
	next.solved = true
	return [{"puzzle": "boat_blueprint", "type": "freeze_jig_release", "topic": "melting", "object": "workshop_pipe"}]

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

# ---------------------------------------------------------------- the tap, the bench, the exit and help

func _near(id: String) -> bool:
	# The distance first. Every test here only reads and all must pass, so the answer is the same; the HUD asks for
	# every marker several times a second, and most are far away.
	if markers.has(id) and world.player.position.distance_to(points[id]) >= 42:
		return false
	if not _can_write() or not markers.has(id) or world.player.jump_elapsed >= 0 \
			or (world.player.action_elapsed >= 0 and not _at_contact):
		return false
	var at: Vector2 = points[id]
	if world.player.position.distance_to(at) >= 42 or not world.world_contact_allowed(world.player.position, at):
		return false
	var query := PhysicsRayQueryParameters2D.create(world.player.position, at, 1 | 2 | 8, [world.player.get_rid()])
	query.hit_from_inside = true
	return world.get_world_2d().direct_space_state.intersect_ray(query).is_empty()

## Whether the explorer can do this action now: in reach, hands free, and the level's own conditions met.
func action_allowed(id: String) -> bool:
	if _state.is_empty() or not _near(id):
		return false
	var carrying: bool = _state.items[ITEM] == "player"
	match id:
		"tap":
			return _state.components["pipe/tap"].phase != "fitted" and (carrying or not world.player.carrying)
		"bench":
			return _state.items[ITEM] in [PARTS.BENCH_OWNER, "player"]
		"exit":
			return _complete() and not world.player.carrying
	return false

func _caption(id: String) -> String:
	var carrying: bool = _state.items[ITEM] == "player"
	match id:
		"tap":
			if _state.components["pipe/tap"].phase == "broken":
				return "Take off the broken tap"
			return "Fit the new tap" if carrying else "Put the old tap back on"
		"bench":
			return "Put the new tap back" if carrying else "Pick up the new tap"
		"exit":
			return "Leave Snowbound Workshop"
	return ""

## What the explorer can use here now, as a record for the HUD: key, caption, target, invoke. {} for nothing.
func world_context() -> Dictionary:
	if not active() or _state.is_empty():
		return {}
	var chosen := ""
	var distance := INF
	for id in markers:
		if action_allowed(id) and world.player.position.distance_to(points[id]) < distance:
			chosen = id
			distance = world.player.position.distance_to(points[id])
	if chosen.is_empty():
		return _professor_context()
	return {
		"key": REGION + ":" + chosen,
		"caption": _caption(chosen),
		"target": markers[chosen],
		"enabled": true,
		"allowed": Callable(self, "action_allowed").bind(chosen),
		"invoke": Callable(self, "commit_action").bind(chosen)
	}

## Does the action and saves it. The permission is checked again first. False when nothing happened.
func commit_action(id: String) -> bool:
	if not action_allowed(id):
		return false
	if id == "exit":
		return finish()
	world.input_adapter.stop_all("workshop_action", true)
	var attempt: String = _attempt
	var contact := func():
		_at_contact = true
		if attempt == _attempt and action_allowed(id):
			_use(id)
		_at_contact = false
	return world.player.perform_action("operate", contact, .5)

## The tap: off, back on, or the new one on. The bench: the new tap up, or back down.
func _use(id: String) -> bool:
	var next := _state.duplicate(true)
	var tap: Dictionary = next.components["pipe/tap"]
	var carrying: bool = next.items[ITEM] == "player"
	if id == "bench":
		next.items[ITEM] = PARTS.BENCH_OWNER if carrying else "player"
	elif tap.phase == "broken":
		tap.phase = "removed"
	elif carrying:
		# Only ice holds the water back long enough to fit it.
		if next.components["pipe/water"].phase != "frozen":
			_think(PUSHED_OFF)
			return false
		tap.phase = "fitted"
		next.items[ITEM] = PARTS.FITTED_OWNER
	else:
		tap.phase = "broken"
	settle(next)
	if not _commit(next):
		return false
	if spraying(next):
		_think(SPRAY)
	return true

func _complete() -> bool:
	return not _state.is_empty() and _state.solved and boat_blueprint_unlocked(store.data)

func _completion_ready(state: Dictionary) -> bool:
	return state.get("solved", false) and boat_blueprint_unlocked(store.data) and not world.player.carrying

## True only while finish() is saving a level whose final state has been verified.
func completion_authorized() -> bool:
	return _pending_finish and active() and _complete()

func _professor_context() -> Dictionary:
	var context := super._professor_context()
	if context.is_empty():
		return context
	context.caption = "Professor: workshop lesson and free help"
	context.invoke = func():
		if not _professor_reachable():
			return false
		_next_help()
		return world.input_adapter.open_lesson(_professor_topic)
	return context

func _next_help() -> void:
	_help_opened += 1
	var stage := _stage()
	if stage != _help_stage:
		_help_stage = stage
		_help_step = 0
	_help_step = mini(3, _help_step + 1)

## The first visit keeps the whole lesson. After it: nudge, principle, full steps.
func lesson(topic: String) -> Dictionary:
	var content := super.lesson(topic)
	if topic != "workshop" or _state.is_empty() or content.get("paragraphs", []).size() < 2 or _help_opened <= 1:
		return content
	var all: Array = content.paragraphs
	var said: Array = [NUDGES[_stage()]]
	if _help_step >= 2:
		said.append(PRINCIPLE)
	if _help_step >= 3:
		said.append_array(all.slice(1))
	content.paragraphs = said
	return content

# ---------------------------------------------------------------- presenting

func _view(source: Variant = null) -> Dictionary:
	var state: Dictionary = _state if source == null else (source if source is Dictionary else default_state())
	if state.is_empty() or not state.has("components"):
		state = default_state()
	var c: Dictionary = state.components
	return {"water": c["pipe/water"].phase, "tap": c["pipe/tap"].phase, "barrel": c["pipe/barrel"].phase,
		"new_tap": c["bench/new_tap"].phase, "lit": state.get("solved", false)}

## Called when levels open or close: binds the save if the explorer is here, else shows the level from afar.
func sync_world_permissions() -> void:
	if world.active_chunk() == chunk:
		refresh_binding()
		if active() and not _state.is_empty():
			return
	# Seen from elsewhere: a finished workshop has water and a lit stove; any other shows its saved state or the start.
	if not is_instance_valid(pipeworks):
		return
	if store.is_level_complete("melting_and_freezing", 5):
		pipeworks.present(_view(solved_state()))
	else:
		var saved: Variant = store.world_record().get("attempts", {}).get(REGION, {}).get("attempt", {}).get("state", {}).get(STATE_KEY, {})
		pipeworks.present(_view(saved if saved is Dictionary and _supported_state(saved) else default_state()))

## Draws the level as its saved state says: things, ground and words. It changes no progress.
func present() -> void:
	if _state.is_empty():
		return
	_sound_changes(_state)
	super.present()
	_pixel_hands()
	component("desk/blueprint").visible = _state.solved or boat_blueprint_unlocked(store.data)
	if is_instance_valid(pipeworks):
		pipeworks.present(_view())
	var c: Dictionary = _state.components
	chunk.quests = [
		{
			"at": LAYOUT.PLACES.pipe_target,
			"text": "Stop the water in the pipe",
			"state": "done" if _state.solved or c["pipe/water"].phase == "frozen" or c["pipe/tap"].phase == "fitted" else "active"
		},
		{
			"at": points.bench if c["pipe/tap"].phase != "broken" and _state.items[ITEM] != "player" else points.tap,
			"text": "Fit the new tap",
			"state": "done" if c["pipe/tap"].phase == "fitted" else "active"
		},
		{
			"at": LAYOUT.PLACES.pipe_target,
			"text": "Get the water running",
			"state": "done" if _state.solved else "active"
		},
	]
	var stage := _stage()
	chunk.tutorial = THOUGHTS[stage]
	if _state.items[ITEM] == "player":
		if stage in ["freeze", "swap"]:
			chunk.tutorial = OLD_FIRST
		elif stage == "spray":
			chunk.tutorial = HANDS_FULL

## The new tap in the explorer's hands is its own pixel picture, not the kit sprite that holds its place.
func _pixel_hands() -> void:
	if not is_instance_valid(_held) or _held.has_meta("pixel"):
		return
	var texture: Texture2D = PIPEWORKS.carried_texture()
	if texture == null:
		return
	_held.texture = texture
	_held.scale = Vector2.ONE
	_held.set_meta("pixel", true)
	# Held overhead at its world size, by its underside.
	_held.set_meta("carry_grip", Vector2(0, 13))
	world.player._fit_carried_objects()

func _think(line: String) -> void:
	world.input_adapter.feedback = line
	# Right and wrong tries sound and look different (puzzle_feedback.gd).
	if world.get("puzzle_feedback"):
		world.puzzle_feedback.said(line)
	_note = NOTE_SECONDS

func _process(delta: float) -> void:
	if _note > 0:
		_note -= delta
		if _note <= 0 and is_instance_valid(world):
			world.input_adapter.feedback = ""
	_sound_loops()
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
		if world.player.position.distance_to(world.checkpoint_anchor(REGION, "C0")) > 48:
			world.activate(REGION, world.checkpoint_anchor(REGION, "C0"))
	# A save made while the water sprayed loads with the broken tap back on.
	if _loaded_attempt != _attempt:
		_loaded_attempt = _attempt
		if spraying(_state):
			var fixed := _state.duplicate(true)
			fixed.components["pipe/tap"].phase = "broken"
			if not _commit(fixed):
				return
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
	var stale := _bound != _kinds()
	for target in targets.values():
		if is_instance_valid(target) and target.is_committed():
			stale = true
	if stale:
		_bind_targets()
	auto_finish(_completion_ready(_state), delta)
	present()
	_watch_device()
	if not _state.predicted and LAYOUT.inside_room(world.player.position) and world.input_adapter.modal.is_empty() \
			and world.input_adapter.demonstration_ready():
		open_prediction()

## The device aimed at the pipe where it does nothing says why. Once per press.
func _watch_device() -> void:
	var emitter: Node = world.input_adapter.emitter
	if not is_instance_valid(emitter) or not emitter.held or not emitter.available():
		_device_said = ""
		return
	var point: Vector2 = world.player.position + emitter.facing.normalized() * 50.0
	if LAYOUT.pipe_distance(point) > 40 or not LAYOUT.inside_room(world.player.position):
		return
	var mode: String = store.selected_device_mode()
	var frozen: bool = _state.components["pipe/water"].phase == "frozen"
	var line := ""
	if mode == "cryo" and frozen:
		line = ALREADY_ICE
	elif mode == "cryo" and spraying(_state):
		line = MOVING
	elif mode == "thermal" and not frozen:
		line = ALREADY_WATER
	if line.is_empty() or line == _device_said:
		return
	_device_said = line
	_think(line)

func _sound_loops() -> void:
	var audio: Node = world.get_node_or_null("/root/GameAudio") if is_instance_valid(world) else null
	var allowed: bool = audio != null and audio.has_method("loops_allowed") and audio.loops_allowed() and active() and not _state.is_empty()
	var on: bool = allowed and spraying(_state)
	if is_instance_valid(_water_voice):
		_water_voice.global_position = chunk.to_global(
			LAYOUT.PLACES.tap - chunk.ground_origin - Vector2(0, LAYOUT.FLOOR)
		)
		if _water_voice.stream != null:
			if on and not _water_voice.playing:
				_water_voice.play()
			elif not on and _water_voice.playing:
				_water_voice.stop()

## One sound for each change of the saved state, heard once when it happens. A load only remembers the state.
func _sound_changes(state: Dictionary) -> void:
	var was: Dictionary = _heard
	_heard = state.duplicate(true)
	if was.is_empty() or _attempt != _heard_attempt:
		_heard_attempt = _attempt
		return
	var a: Dictionary = was.components
	var b: Dictionary = state.components
	if a["pipe/water"].phase != b["pipe/water"].phase:
		_sound("freeze_complete" if b["pipe/water"].phase == "frozen" else "melt")
	if a["pipe/tap"].phase != b["pipe/tap"].phase:
		_sound("interact")
	if was.items.get(ITEM) != state.items.get(ITEM) and b["pipe/tap"].phase == a["pipe/tap"].phase:
		_sound("interact")
	if not was.solved and state.solved:
		_sound("win")

func _sound(cue: String) -> void:
	var audio: Node = world.get_node_or_null("/root/GameAudio") if is_instance_valid(world) else null
	if audio:
		audio.play(cue)

# ---------------------------------------------------------------- falls and checkpoints

## Starts the return to a checkpoint after a fall in this level. False when the level is not active.
func recover_world_fall() -> bool:
	if not active() or _state.is_empty():
		return false
	world.input_adapter.stop_all("workshop_fall", true)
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
	for id in CHECKPOINTS:
		result.append(
			{
				"id": id,
				"name": id,
				"position": world.checkpoint_anchor(REGION, id),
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
	return _travel_allowed(id) and world.activate(REGION, world.checkpoint_anchor(REGION, id))

# ---------------------------------------------------------------- the prediction

## Asked once, on first entering the room, before the pipe is first frozen.
func open_prediction() -> bool:
	_question_attempt = _attempt
	world.input_adapter._begin_modal("workshop_prediction")
	world.panels.open_panel(
		"guides.library",
		{
			"title": "Predict",
			"body": PREDICTION,
			"speaker": "professor_z1",
			"search": false,
			"rows": [],
			"actions": [
				{"id": "workshop_predict_yes", "label": "Yes, it still flows", "enabled": true},
				{"id": "workshop_predict_no", "label": "No, ice stays put", "enabled": true},
				{"id": "workshop_predict_little", "label": "Only a little", "enabled": true}
			]
		}
	)
	return true

func _question_intent(_panel: String, id: String, payload: Dictionary) -> void:
	if payload.get("view_revision") != world.panels.revision or not active() \
			or _question_attempt != _attempt or not world._focused or world._suspended or world.dead:
		return
	if world.input_adapter.modal != "workshop_prediction" or not PREDICTIONS.has(id):
		return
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

func _exit_tree() -> void:
	for art in _reservation_art:
		if is_instance_valid(art):
			art.show()
	super._exit_tree()
