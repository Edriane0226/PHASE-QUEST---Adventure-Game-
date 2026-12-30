class_name CanalWorld
extends "res://Scripts/World/Learning/subregion_adapter.gd"
## Z1L4 Two-State Canal. Melt the ice plug so water runs down both dry channels, slide the sluice board into the road
## channel so its water stands still, then freeze the road channel into an ice road to the island. The village channel
## keeps the wheel turning. Every mistake is undone the same way: move the board, or melt the ice. Melting undoes
## freezing. Saved: intake/plug, fork/board, village/water, village/wheel, road/water, and predicted, crossed, solved,
## deaths. Record canal_version 2. The ground and its pictures are canal_waterworks.gd's.

const PARTS = preload("res://Scripts/World/Zone1/Canal/canal_assembly.gd")
const CROSSINGS = preload("res://Scripts/World/Zone1/Canal/canal_waterworks.gd")
const LAYOUT = preload("res://Scripts/World/Zone1/Canal/canal_layout.gd")
const TOUR = preload("res://Scripts/World/Runtime/camera_tour.gd")

const REGION := "Z1L4"
const RECORD := "canal_version"
const VERSION := 2
const CHECKPOINTS := ["C0", "C1", "C2"]
const NOTE_SECONDS := 4.0
const SKIN_EVERY := 0.35
const BOARD_NEXT := {"out": "road", "road": "village", "village": "out"}
const BOARD_CAPTIONS := {
	"out": "Slide the board into the road channel",
	"road": "Move the board to the village channel",
	"village": "Lift the board out"
}

## The explorer's thought at each stage: the next question, never the answer.
const THOUGHTS := {
	"plug": "The canal is dry. What is blocking the water?",
	"board": "Both channels are moving. Which one must stand still?",
	"freeze": "Still water in the road channel. Take the heat out of it.",
	"wheel": "The road is ice, but the wheel has stopped. Where is its water?",
	"cross": "The road is frozen. Walk over it to the island.",
	"done": "The village has water and a road. The exit is on the island.",
}

## Free help in three steps: a nudge, then the principle, then the lesson's full steps.
const NUDGES := {
	"plug": "Look at the basin. Something is stopping the water.",
	"board": "Look where the water goes. Which channel can hold still?",
	"freeze": "The road channel is still now. What must leave the water?",
	"wheel": "The wheel turns only while its channel flows. What is holding that water still?",
	"cross": "The ice holds. Walk across to the island.",
	"done": "You gave the village both. The exit is on the island.",
}
const PRINCIPLE := "Water that keeps coming in keeps moving. Stop new water coming in, and it stands still. Still water can freeze. Heat melts ice back into water."
const STUCK := "If the road melts while you are on the island, use a beacon to travel back to C1."
const MOVING := "Thin ice forms, and the moving water carries it away."
const MOVING_PROFESSOR := "Scaldwell: \"The water keeps moving. Can you stop new water coming in?\""
const DRY := "No water here. The channel is dry."
const ALREADY_ICE := "It's already ice."
const OFF_ICE := "Step off the ice first."
const SKATING := "Pip: \"They wanted water, not a skating rink.\""
const PREDICTION := "Which channel must stay still if you want to freeze it?"
const PREDICTIONS := {
	"canal_predict_road": "Let's see. Stop new water going into the road channel, and watch its water.",
	"canal_predict_village": "The wheel needs that water moving. Which channel can the village spare?",
	"canal_predict_both": "If both stand still, the wheel stops. Which one can the village spare?",
}
var points: Dictionary = {}
var markers: Dictionary = {}
var crossings: Node
var _reservation_art: Array = []
var _note := 0.0
var _help_stage := ""
var _help_step := 0
var _retry := 0.0
var _question_attempt := ""
var _fall_recovery := false
var _death_saved := false
var _at_contact := false
var _skin_clock := 0.0
var _warned := false
var _heard: Dictionary = {}
var _heard_attempt := ""
var _migrated := false
var _tour: Node
var _bound: Dictionary = {}
var _water_voice: AudioStreamPlayer2D
var _wheel_voice: AudioStreamPlayer2D

## How often the Professor has been asked here this session. The first time gives the whole lesson.
var _help_opened := 0
var _sweep_pending := false

func bind_canal(host: Node2D) -> bool:
	var owner = host.chunks.get(REGION + ".shell")
	if owner == null or get_parent() != owner:
		return false
	for station in host.models[0].data.stations:
		if station.subregion == REGION:
			points[station.id.get_slice(".", 1)] = host.models[0].v(station.ground_xy)
	var layout := points.duplicate()
	layout.origin = owner.ground_origin
	# The walkway is laid first, so the plug's holder stands on it. Then the parts, then the canal is cut around them.
	crossings = CROSSINGS.new()
	crossings.name = "CanalWater"
	add_child(crossings)
	if not crossings.lay_walkway(host, owner):
		last_error = "The canal walkway needs ground at both ends."
		return false
	if not bind(host, owner, PARTS.definition(layout), _completion_ready):
		return false
	bind_professor_help(points.professor, "canal")
	crossings.install()
	crossings.still = _reduced()
	chunk.checkpoint_provider = self
	for key in ["intake/plug", "fork/board", "village/water", "village/wheel", "road/water"]:
		var artwork = component(key).visuals.get_node_or_null("Artwork")
		if artwork:
			artwork.visible = false
	points.exit = LAYOUT.PLACES.exit
	points.handle = LAYOUT.PLACES.handle
	for id in ["exit", "handle"]:
		_marker(id, points[id])
	markers.handle.set_meta("glow_on", crossings.handle_anchor)
	for art in world.props:
		if str(art.get_meta("station_id", "")).begins_with(REGION + ".court"):
			_reservation_art.append(art)
			art.hide()
	_water_voice = _voice("water_run")
	_wheel_voice = _voice("wheel_turn")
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
	voice.name = "Canal_" + kind
	if audio and audio.has_method("loop_stream"):
		voice.stream = audio.loop_stream(kind)
	voice.volume_db = -19.0 if kind == "water_run" else -15.0
	voice.max_distance = 520.0
	voice.attenuation = 1.6
	add_child(voice)
	return voice

func _reduced() -> bool:
	return store != null and store.data.get("extras", {}).get("level1_reduced_effects", false)

# ---------------------------------------------------------------- saved state

## The state of a level nobody has touched yet: every part and item at its start.
func default_state() -> Dictionary:
	var state := super.default_state()
	state.merge({"predicted": false, "crossed": false, "solved": false, "deaths": 0, "death_pending": false})
	return state

## The water follows the plug and the board, unless it is ice: ice stays where it is. The wheel turns while its
## channel flows.
static func settle(state: Dictionary) -> void:
	var c: Dictionary = state.components
	var open: bool = c["intake/plug"].phase == "liquid"
	var board: String = c["fork/board"].phase
	for id in ["village", "road"]:
		var water: Dictionary = c[id + "/water"]
		if not open:
			water.phase = "dry"
		elif water.phase != "frozen":
			water.phase = "still" if board == id else "flowing"
	c["village/wheel"].phase = "turning" if c["village/water"].phase == "flowing" else "stopped"

func _supported_state(raw: Variant) -> bool:
	# The record version is settled by _migrate before a saved state is read: an old record has other parts.
	if not super._supported_state(raw):
		return false
	for key in ["predicted", "crossed", "solved", "death_pending"]:
		if not raw.get(key) is bool:
			return false
	if not raw.get("deaths") is int or raw.deaths < 0:
		return false
	var expected: Dictionary = raw.duplicate(true)
	settle(expected)
	for key in expected.components:
		if expected.components[key].phase != raw.components[key].phase:
			return false
	return true

## A save from the old bridge-lock puzzle (record 1) starts this level again at its entry, with the new parts.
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
	run.state.erase("canal_step")
	# A finished level loads made: the plug gone, the board in the road channel, the wheel turning, the road ice.
	if store.is_level_complete("melting_and_freezing", 4):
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
	var c: Dictionary = state.components
	c["intake/plug"].phase = "liquid"
	c["fork/board"].phase = "road"
	c["road/water"].phase = "frozen"
	settle(state)
	state.predicted = true
	state.crossed = true
	state.solved = true
	return state

## The run's saved state with this level's part replaced by next (or by the current one). It is a copy.
func snapshot(next: Dictionary = {}) -> Dictionary:
	var value: Dictionary = _state if next.is_empty() else next
	var result := super.snapshot(value)
	result[RECORD] = VERSION
	result.erase("canal_step")
	var earned: Array = ["C0"]
	var c: Dictionary = value.components
	if c["fork/board"].phase == "road" or c["road/water"].phase == "frozen" or value.solved:
		earned.append("C1")
	if value.crossed:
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

func _done(state: Dictionary) -> bool:
	var c: Dictionary = state.components
	return c["village/wheel"].phase == "turning" and c["road/water"].phase == "frozen"

## Where the player is in the chain of ideas. Read from the state, never saved.
func _stage() -> String:
	var c: Dictionary = _state.components
	if c["intake/plug"].phase == "solid":
		return "plug"
	if _state.solved and _state.crossed:
		return "done"
	# The road may be melted again after the solve: then it is not there to cross.
	if c["road/water"].phase == "frozen":
		return "cross" if _state.solved else "wheel"
	if c["road/water"].phase == "still":
		return "freeze"
	return "board"

# ---------------------------------------------------------------- the device on the plug and the channels

## One target per place at a time, by what it holds: the plug while it is ice, each channel while it is water or ice. A
## saved outcome belongs to one target id for good, so each freeze or melt after the first gets the next number:
## road_ice, road_ice2...
func _kinds() -> Dictionary:
	if _state.is_empty():
		return {}
	var c: Dictionary = _state.components
	var kinds := {}
	if c["intake/plug"].phase == "solid":
		kinds.plug = "plug_melt"
	for id in ["road", "village"]:
		var phase: String = c[id + "/water"].phase
		if phase != "dry":
			kinds[id] = id + ("_melt" if phase == "frozen" else "_ice")
	return kinds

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
		var flag := "solid" if place == "plug" else ("off_ice" if melt else "still")
		var spec := {
			"id": id,
			"zone": "melting_and_freezing",
			"level": 4,
			"material": "water",
			"process": "melting" if melt else "freezing",
			"allowed_modes": ["thermal" if melt else "cryo"],
			"required_exposure": 3.0,
			"max_range": 105.0,
			"required_flags": [flag]
		}
		var key: String = {"plug": "intake/plug", "road": "road/water", "village": "village/water"}[place]
		contract.targets[id] = {"component": key, "spec": spec, "place": place}
		var target = TARGET.new()
		target.name = id
		# The plug's own wall stops the beam at the ice; a hit on it is a hit on the plug.
		var holder: Node = crossings.plug_body() if place == "plug" and is_instance_valid(crossings) and is_instance_valid(crossings.plug_body()) else chunk
		holder.add_child(target)
		if holder != chunk:
			target.hit_collider = holder
		var at: Vector2 = LAYOUT.PLACES[place]
		target.global_position = chunk.to_global(at - chunk.ground_origin - Vector2(0, 8))
		target.set_meta("ground_xy", at)
		targets[id] = target
		target.cue_radius = 40.0
		if not target.configure(spec, world, store):
			targets.erase(id)
			target.queue_free()
			continue
		target.bind_live_context(Callable(self, "sample_for").bind(id), Callable(self, "flags_for").bind(id))
		target.outcome_ready.connect(func(_outcome): commit_target(target))

func _place_of(id: String) -> String:
	return str(contract.targets.get(id, {}).get("place", ""))

## What the target is made of now, for the device's rules: its fixed values and those read from the level's state.
func sample_for(id: String) -> Dictionary:
	if _state.is_empty() or not contract.targets.has(id):
		return {}
	var melt := id.contains("_melt")
	var phase: String = _state.components[contract.targets[id].component].phase
	var solid := phase in ["solid", "frozen"]
	return {"material": "water", "state": "solid" if solid else "liquid", "amount": 0 if phase == "dry" else 1,
		"phase_region": "melting" if melt else "freezing", "heat_flow": "in" if melt else "out"}

## The conditions of a target (true or false each), read from the level's saved state.
func flags_for(id: String) -> Dictionary:
	if _state.is_empty() or not contract.targets.has(id):
		return {"solid": false, "still": false, "off_ice": false}
	var phase: String = _state.components[contract.targets[id].component].phase
	var place := _place_of(id)
	return {"solid": phase == "solid", "still": phase == "still", "off_ice": not _on_ice(place, world.player.position)}

func _on_ice(place: String, at: Vector2) -> bool:
	if _state.is_empty() or not place in ["road", "village"]:
		return false
	return _state.components[place + "/water"].phase == "frozen" and LAYOUT.in_channel(place, at)

## Saves what the Phase Device did to a target of this level. False when the outcome is not this level's.
func commit_target(target: Node) -> bool:
	if not _can_write() or not owns_target(target):
		return false
	var outcome: Dictionary = target.verified_outcome(store, world)
	if outcome.is_empty() or not contract.targets.has(outcome.id):
		return false
	var place := _place_of(outcome.id)
	var next := _state.duplicate(true)
	var c: Dictionary = next.components
	var first_flow := false
	if place == "plug":
		if c["intake/plug"].phase != "solid":
			return false
		c["intake/plug"].phase = "liquid"
		first_flow = true
	elif outcome.process == "freezing":
		if c[place + "/water"].phase != "still":
			return false
		c[place + "/water"].phase = "frozen"
	else:
		if c[place + "/water"].phase != "frozen" or _on_ice(place, world.player.position):
			return false
		c[place + "/water"].phase = "flowing"
	settle(next)
	var events: Array = _events(
		[{"id": "four_changes", "event": "observe-" + outcome.process, "members": [outcome.process]}],
		outcome.id
	)
	var prior: Variant = store.data.active_run.state.get("device_outcomes", {})
	if outcome.process == "freezing" and prior is Dictionary:
		for key in prior:
			if str(key).begins_with(place + "_melt"):
				events.append_array(_events([{"id": "back_and_forth", "members": []}], outcome.id))
				break
	var successes: Array = _solve(next)
	var okay: bool = store.commit_device_outcome(target, snapshot(next), world, successes, events)
	if not okay:
		_failed()
		_retry = 1
		return false
	if first_flow:
		_look_down_canal()
	if place == "village" and outcome.process == "freezing":
		_think(SKATING)
	return true

## The first time the wheel turns while the road is ice, the level is solved. The star waits at the exit.
func _solve(next: Dictionary) -> Array:
	if next.solved or not _done(next):
		return []
	next.solved = true
	return [{"puzzle": "canal_village", "type": "canal_two_states", "topic": "freezing", "object": "canal"}]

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

# ---------------------------------------------------------------- the board, the exit and help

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
	if _state.is_empty() or world.player.carrying or not _near(id):
		return false
	match id:
		"handle":
			return true
		"exit":
			return _complete()
	return false

## What the explorer can use here now, as a record for the HUD: key, caption, target, invoke. {} for nothing.
func world_context() -> Dictionary:
	if not active() or _state.is_empty():
		return {}
	var board: String = _state.components["fork/board"].phase
	var captions := {"handle": BOARD_CAPTIONS[board], "exit": "Leave Two-State Canal"}
	var chosen := ""
	var distance := INF
	for id in markers:
		if action_allowed(id) and world.player.position.distance_to(points[id]) < distance:
			chosen = id
			distance = world.player.position.distance_to(points[id])
	if chosen.is_empty():
		return _professor_context()
	# The board's demonstration starts from the key "Z1L4:board" (demonstrations.gd).
	var key: String = REGION + (":board" if chosen == "handle" else ":" + chosen)
	return {
		"key": key,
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
	if id == "exit":
		return finish()
	world.input_adapter.stop_all("canal_action", true)
	var attempt: String = _attempt
	var contact := func():
		_at_contact = true
		if attempt == _attempt and action_allowed(id):
			_move_board()
		_at_contact = false
	return world.player.perform_action("operate", contact, .5)

## The board goes to its next place: out, road channel, village channel, out. The water follows.
func _move_board() -> bool:
	var next := _state.duplicate(true)
	var board: Dictionary = next.components["fork/board"]
	board.phase = BOARD_NEXT[board.phase]
	settle(next)
	var successes: Array = []
	if board.phase == "road":
		successes.append(
			{"puzzle": "sluice_board", "type": "canal_board", "topic": "freezing", "object": "sluice_board"}
		)
	successes.append_array(_solve(next))
	return _commit(next, successes)

func _complete() -> bool:
	return not _state.is_empty() and _state.solved

func _completion_ready(state: Dictionary) -> bool:
	return state.get("solved", false)

## True only while finish() is saving a level whose final state has been verified.
func completion_authorized() -> bool:
	return _pending_finish and active() and _complete()

func _professor_context() -> Dictionary:
	var context := super._professor_context()
	if context.is_empty():
		return context
	context.caption = "Professor: canal lesson and free help"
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
	if topic != "canal" or _state.is_empty() or content.get("paragraphs", []).size() < 2 or _help_opened <= 1:
		return content
	var all: Array = content.paragraphs
	var said: Array = [NUDGES[_stage()]]
	if _help_step >= 2:
		said.append(PRINCIPLE)
	if _help_step >= 3:
		said.append_array(all.slice(1))
	if _stranded():
		said.append(STUCK)
	content.paragraphs = said
	return content

## On the island with no ice to walk back over.
func _stranded() -> bool:
	return not _state.is_empty() and LAYOUT.on_island(world.player.position) \
			and _state.components["road/water"].phase != "frozen"

# ---------------------------------------------------------------- presenting

func _view(source: Variant = null) -> Dictionary:
	var state: Dictionary = _state if source == null else (source if source is Dictionary else default_state())
	if state.is_empty() or not state.has("components"):
		state = default_state()
	var c: Dictionary = state.components
	return {"plug": "solid" if c["intake/plug"].phase == "solid" else "gone", "board": c["fork/board"].phase,
		"village": c["village/water"].phase, "road": c["road/water"].phase, "wheel": c["village/wheel"].phase}

## Called when levels open or close: binds the save if the explorer is here, else shows the level from afar.
func sync_world_permissions() -> void:
	if world.active_chunk() == chunk:
		refresh_binding()
		if active() and not _state.is_empty():
			return
	# Seen from elsewhere: a finished canal is full, turning and frozen; any other shows its saved state or the start.
	var view: Dictionary
	if store.is_level_complete("melting_and_freezing", 4):
		view = _view(solved_state())
	else:
		var saved: Variant = store.world_record().get("attempts", {}).get(REGION, {}).get("attempt", {}).get("state", {}).get(STATE_KEY, {})
		view = _view(saved if saved is Dictionary and _supported_state(saved) else default_state())
	view.instant = true
	if is_instance_valid(crossings):
		crossings.present(view)

## Draws the level as its saved state says: things, ground and words. It changes no progress.
func present() -> void:
	if _state.is_empty():
		return
	_sound_changes(_state)
	super.present()
	if is_instance_valid(crossings):
		crossings.still = _reduced()
		var view := _view()
		view.sweep = _sweep_pending
		_sweep_pending = false
		crossings.present(view)
	var c: Dictionary = _state.components
	chunk.quests = [
		{
			"at": LAYOUT.PLACES.plug,
			"text": "Melt the ice plug",
			"state": "done" if c["intake/plug"].phase == "liquid" else "active"
		},
		{
			"at": LAYOUT.PLACES.handle,
			"area": true,
			"text": "Keep the wheel turning",
			"state": "done" if _state.solved or c["village/wheel"].phase == "turning" else "active"
		},
		{
			"at": LAYOUT.PLACES.road,
			"text": "Freeze a road to the island",
			"state": "done" if _state.crossed or c["road/water"].phase == "frozen" else "active"
		},
	]
	chunk.tutorial = THOUGHTS[_stage()]

## When the plug lets go in play: the water runs down both channels, and the camera looks down the village channel
## to the wheel for about two seconds. Never after a load; never with Reduced Effects.
func _look_down_canal() -> void:
	_sweep_pending = true
	if _reduced() or is_instance_valid(_tour):
		return
	var stops: Array = [
		{"at": _screen(LAYOUT.PLACES.plug), "hold": .3},
		{"at": _screen(LAYOUT.at(388.5, 50)), "hold": .2},
		{"at": _screen(LAYOUT.PLACES.wheel), "hold": .9},
	]
	_tour = TOUR.play(world, stops, "canal_tour")
	if _tour:
		_tour.finished.connect(func(): _tour = null)

func _screen(at: Vector2) -> Vector2:
	return chunk.to_global(at - chunk.ground_origin - Vector2(0, float(world.raised_surface(at).get("height", 0))))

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
	_watch_device(delta)
	var here: Vector2 = world.player.position
	var c: Dictionary = _state.components
	if not _state.crossed and world.player.jump_elapsed < 0 and LAYOUT.on_island(here):
		if c["road/water"].phase == "frozen" or c["village/water"].phase == "frozen":
			var next := _state.duplicate(true)
			next.crossed = true
			_commit(next)
		elif world.recover_world_checkpoint(world.access):
			# An old save may stand on the island before the crossing. Nothing would let the player off.
			_think("The island is cut off until the road is frozen.")
	if c["intake/plug"].phase == "liquid" and not _state.predicted and here.distance_to(points.handle) < 70 \
			and world.input_adapter.modal.is_empty() and world.input_adapter.demonstration_ready():
		open_prediction()

## The device aimed where it does nothing says why. Cold on moving water makes thin ice that drifts off.
func _watch_device(delta: float) -> void:
	var emitter: Node = world.input_adapter.emitter
	var firing: bool = is_instance_valid(emitter) and emitter.held and emitter.available()
	_skin_clock = maxf(0, _skin_clock - delta)
	if not firing:
		return
	var mode: String = store.selected_device_mode()
	var here: Vector2 = world.player.position
	if mode == "thermal":
		if _on_ice("road", here) or _on_ice("village", here):
			_think(OFF_ICE)
		return
	if mode != "cryo":
		return
	var point: Vector2 = here + emitter.facing.normalized() * 70.0
	var c: Dictionary = _state.components
	if point.distance_to(LAYOUT.PLACES.plug) < 40 and c["intake/plug"].phase == "solid":
		_think(ALREADY_ICE)
		return
	var place := ""
	for id in ["road", "village", "fork"]:
		if LAYOUT.in_channel(id, point):
			place = id
	if place.is_empty():
		return
	var phase: String
	if place == "fork":
		phase = "dry" if c["intake/plug"].phase == "solid" else "flowing"
	else:
		phase = c[place + "/water"].phase
	if phase == "dry":
		_think(DRY)
		return
	if phase != "flowing":
		return
	if _skin_clock == 0:
		var way: Vector2 = crossings.downstream(point)
		crossings.skin(point, way if way != Vector2.ZERO else Vector2(-20, 10).normalized())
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

func _sound_loops() -> void:
	var audio: Node = world.get_node_or_null("/root/GameAudio") if is_instance_valid(world) else null
	var allowed: bool = audio != null and audio.has_method("loops_allowed") and audio.loops_allowed() and active() and not _state.is_empty()
	var c: Dictionary = _state.get("components", {})
	var running: bool = allowed and (
		c.get("village/water", {}).get("phase") == "flowing" or c.get("road/water", {}).get("phase") == "flowing"
	)
	if running:
		_water_voice.global_position = _screen(LAYOUT.PLACES.plug.lerp(world.player.position, 0.5))
	_play(_water_voice, running)
	_wheel_voice.global_position = _screen(LAYOUT.PLACES.wheel)
	_play(_wheel_voice, allowed and c.get("village/wheel", {}).get("phase") == "turning")

static func _play(voice: AudioStreamPlayer2D, on: bool) -> void:
	if not is_instance_valid(voice) or voice.stream == null:
		return
	if on and not voice.playing:
		voice.play()
	elif not on and voice.playing:
		voice.stop()

## One sound for each change of the saved state, heard once when it happens. A load only remembers the state.
func _sound_changes(state: Dictionary) -> void:
	var was: Dictionary = _heard
	_heard = state.duplicate(true)
	if was.is_empty() or _attempt != _heard_attempt:
		_heard_attempt = _attempt
		return
	var a: Dictionary = was.components
	var b: Dictionary = state.components
	if a["intake/plug"].phase != b["intake/plug"].phase:
		_sound("melt")
	if a["fork/board"].phase != b["fork/board"].phase:
		_sound("valve")
	for id in ["road/water", "village/water"]:
		if a[id].phase != "frozen" and b[id].phase == "frozen":
			_sound("freeze_complete")
		if a[id].phase == "frozen" and b[id].phase != "frozen":
			_sound("melt")
	if a["village/wheel"].phase != b["village/wheel"].phase:
		_sound("rotate")
	if not was.crossed and state.crossed:
		_sound("land")

func _sound(cue: String) -> void:
	var audio: Node = world.get_node_or_null("/root/GameAudio") if is_instance_valid(world) else null
	if audio:
		audio.play(cue)

# ---------------------------------------------------------------- falls and checkpoints

## Starts the return to a checkpoint after a fall in this level. False when the level is not active.
func recover_world_fall() -> bool:
	if not active() or _state.is_empty():
		return false
	world.input_adapter.stop_all("canal_fall", true)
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

## Asked once, by the board, before the player first moves it.
func open_prediction() -> bool:
	_question_attempt = _attempt
	world.input_adapter._begin_modal("canal_prediction")
	world.panels.open_panel(
		"guides.library",
		{
			"title": "Predict",
			"body": PREDICTION,
			"speaker": "professor_z1",
			"search": false,
			"rows": [],
			"actions": [
				{"id": "canal_predict_village", "label": "The village channel", "enabled": true},
				{"id": "canal_predict_road", "label": "The road channel", "enabled": true},
				{"id": "canal_predict_both", "label": "Both channels", "enabled": true}
			]
		}
	)
	return true

func _question_intent(_panel: String, id: String, payload: Dictionary) -> void:
	if payload.get("view_revision") != world.panels.revision or not active() \
			or _question_attempt != _attempt or not world._focused or world._suspended or world.dead:
		return
	if world.input_adapter.modal != "canal_prediction" or not PREDICTIONS.has(id):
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
