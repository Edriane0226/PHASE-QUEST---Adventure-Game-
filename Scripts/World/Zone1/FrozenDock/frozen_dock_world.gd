class_name FrozenDockWorld
extends "res://Scripts/World/Learning/subregion_adapter.gd"
## Z1L6 Frozen Dock. Finn's finished boat sits on keel blocks in a dry dock on the harbour edge; the harbour in front of
## the dock gate is frozen. Melt that ice with Thermal, then open the gate with the hand wheel: the water pours in, the
## dock fills and the boat floats (the gate may also be opened first: then nothing comes in until the ice is water).
## Finn asks his three questions, and the explorer boards. Freezing the full dock holds the boat fast; melting it lets
## the boat go again. Saved: harbour/ice, dock/gate, dock/basin, dock/boat, and predicted, predicted_float, solved,
## deaths, finn. Record dock_version 2. The ground and its pictures are dock_works.gd's.

const PARTS = preload("res://Scripts/World/Zone1/FrozenDock/dock_assembly.gd")
const CROSSINGS = preload("res://Scripts/World/Zone1/FrozenDock/dock_works.gd")
const LAYOUT = preload("res://Scripts/World/Zone1/FrozenDock/dock_layout.gd")
const FINN = preload("res://Scripts/World/Learning/finn_challenge.gd")
const TOUR = preload("res://Scripts/World/Runtime/camera_tour.gd")

const REGION := "Z1L6"
const CONNECTION := "Z1L6--Z2L1"
const RECORD := "dock_version"
const VERSION := 2
const CHECKPOINTS := ["C0", "C1", "C2"]
const NOTE_SECONDS := 4.0

## The explorer's thought at each stage: the next question, never the answer.
const THOUGHTS := {
	"melt": "The gate opens onto ice. Can ice come through a gate?",
	"gate_ice": "The gate is open, but nothing comes in. What is in the way?",
	"gate": "Open water by the gate now. What if I open it?",
	"frozen": "The boat is stuck in ice. How do I free it?",
	"finn": "The boat floats. The hooded figure is waiting on the dock.",
	"board": "Time to go. Board the boat by the gate.",
	"shut": "The gate is shut, and the boat has to go out through it. The wheel opens it.",
}

## Free help in three steps: a nudge, then the principle, then the lesson's full steps.
const NUDGES := {
	"melt": "The gate is shut against ice. What can get through a gate?",
	"gate_ice": "Ice keeps its shape. It cannot pour through a gate. Change it first.",
	"gate": "The water by the gate is liquid now. Let it in.",
	"frozen": "Ice holds the boat. What turns ice back into water?",
	"finn": "Talk to the figure on the dock.",
	"board": "Board the boat at the dock by the gate.",
	"shut": "The boat leaves through the gate. Turn the wheel to open it.",
}
const PRINCIPLE := "Ice keeps its shape, so it cannot flow. Water flows and fills the space it is in. Wood floats on water."
const NO_FLOW := "Pip: \"Ice doesn't pour. It has to be water first.\""
const HELD_FAST := "The boat is stuck in the ice, so it can't sail. Melt the ice in the dock before you board."
const GATE_SHUT := "The gate is shut, so the boat can't get out. Turn the wheel to open it before you board."
const STUCK := "Scaldwell: \"Now it's stuck in ice.\""
const ALREADY_ICE := "It's already ice."
const ALREADY_WATER := "The water is already liquid."
const WOOD := "It's wood. Heat won't change it."
const OFF_ICE := "Step off the ice first."
const PREDICTION := "If you open the gate now, will the ice flow in?"
const PREDICTIONS := {
	"dock_predict_yes": "Ice keeps its shape. Try the gate, and see what comes in.",
	"dock_predict_no": "Let's see. Try the gate, then think about what could come in.",
	"dock_predict_little": "Ice keeps its shape. Try the gate and watch.",
}
const FLOAT_PREDICTION := "When the water comes in, will the boat sink or float?"
const FLOAT_PREDICTIONS := {
	"dock_float_sink": "Wood is light. Let the water in and watch the boat.",
	"dock_float_float": "Let's see. Open the gate and watch the boat.",
	"dock_float_stay": "Watch the blocks when the water comes. Open the gate.",
}

## Finn's three questions. Their IDs and right answers never change, so a saved record of his answers stays valid.
const QUESTIONS := [
	{
		"id": "plank_ice",
		"prompt": "You used Thermal on the harbor ice. What happened to it?",
		"choices": [
			"It froze harder.",
			"It took in heat and melted into liquid water.",
			"It turned into a new substance."
		],
		"correct": 1,
		"feedback": [
			"Freezing takes heat out. Thermal put heat in, so the ice melted.",
			"Yes. Heat in changed solid ice into liquid water. It is still water.",
			"It is still water. Only its state changed, from solid to liquid."
		]
	},
	{
		"id": "walkway",
		"prompt": "While the harbor was frozen, why could nothing come in through the gate?",
		"choices": [
			"Ice is solid. It keeps its shape, so it cannot flow.",
			"The gate was too small.",
			"Ice is heavier than water."
		],
		"correct": 0,
		"feedback": [
			"Yes. A solid keeps its shape. Only once it was liquid could the water flow in.",
			"The water came through the same gate once the ice had melted.",
			"Ice is lighter than water: the pieces float. It could not flow because it is solid."
		]
	},
	{
		"id": "jig",
		"prompt": "Why did the boat come off its blocks?",
		"choices": [
			"The meltwater made the boat lighter.",
			"The ice pushed it up.",
			"Water filled the dock, and the boat floats on liquid water."
		],
		"correct": 2,
		"feedback": [
			"The boat did not change. The water around it rose, and the boat floated on it.",
			"There was no ice in the dock. Liquid water came in.",
			"Yes. The water filled the dock, and the wooden boat floated on it."
		]
	},
]
var finn = FINN.new(QUESTIONS)
var points: Dictionary = {}
var markers: Dictionary = {}
var crossings: Node
var travel: Node
var _reservation_art: Array = []
var _finn_art: Node2D
var _note := 0.0

## A line to say once the panels after a change (its explanation) are closed.
var _later := ""
var _said := ""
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
var _migrated := false
var _bound: Dictionary = {}
var _pour_pending := false
var _returning_from_help := false
var _tour: Node
var _water_voice: AudioStreamPlayer2D

var _was_here := false

func bind_dock(host: Node2D) -> bool:
	var owner = host.chunks.get(REGION + ".shell")
	if owner == null or get_parent() != owner:
		return false
	travel = owner.context_provider
	for station in host.models[0].data.stations:
		if station.subregion == REGION:
			points[station.id.get_slice(".", 1)] = host.models[0].v(station.ground_xy)
	var layout := points.duplicate()
	layout.origin = owner.ground_origin
	if not bind(host, owner, PARTS.definition(layout), _completion_ready):
		return false
	bind_professor_help(points.professor, "dock")
	crossings = CROSSINGS.new()
	crossings.name = "DockWorks"
	add_child(crossings)
	crossings.install(host, owner)
	crossings.still = _reduced()
	chunk.checkpoint_provider = self
	for key in ["harbour/ice", "dock/gate", "dock/basin", "dock/boat"]:
		var artwork = component(key).visuals.get_node_or_null("Artwork")
		if artwork:
			artwork.visible = false
	for id in ["wheel", "exit", "finn"]:
		points[id] = LAYOUT.PLACES[id]
		_marker(id, points[id])
	for art in world.props:
		if str(art.get_meta("station_id", "")).begins_with(REGION + ".court"):
			_reservation_art.append(art)
			art.hide()
	# Finn himself is the scene's cast actor at his station on the quay; he leaves with the boat.
	_finn_art = world.get_node_or_null("GroundSort/Zone1/FrozenDock/Scenery/FinnCapstone") as Node2D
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
	voice.name = "Dock_" + kind
	if audio and audio.has_method("loop_stream"):
		voice.stream = audio.loop_stream(kind)
	voice.volume_db = -17.0
	voice.max_distance = 480.0
	voice.attenuation = 1.6
	add_child(voice)
	return voice

func _reduced() -> bool:
	return store != null and store.data.get("extras", {}).get("level1_reduced_effects", false)

# ---------------------------------------------------------------- saved state

## The state of a level nobody has touched yet: every part and item at its start.
func default_state() -> Dictionary:
	var state := super.default_state()
	state.merge(
		{
			"predicted": false,
			"predicted_float": false,
			"solved": false,
			"deaths": 0,
			"death_pending": false,
			"finn": finn.initial_state()
		}
	)
	return state

## Water comes into the dry dock once the gate is open and the ice in front of it is water. A full dock stays full;
## frozen water stays frozen. The boat follows the dock.
static func settle(state: Dictionary) -> void:
	var c: Dictionary = state.components
	if c["dock/basin"].phase == "dry" and c["dock/gate"].phase == "open" and c["harbour/ice"].phase == "liquid":
		c["dock/basin"].phase = "full"
	c["dock/boat"].phase = {"dry": "blocks", "full": "floating", "frozen": "held"}[c["dock/basin"].phase]

func _supported_state(raw: Variant) -> bool:
	# The record version is settled by _migrate before a saved state is read: an old record has other parts.
	if not super._supported_state(raw):
		return false
	for key in ["predicted", "predicted_float", "solved", "death_pending"]:
		if not raw.get(key) is bool:
			return false
	if not raw.get("deaths") is int or raw.deaths < 0:
		return false
	if not finn.valid(raw.get("finn")):
		return false
	if raw.solved and raw.components["dock/basin"].phase == "dry":
		return false
	var expected: Dictionary = raw.duplicate(true)
	settle(expected)
	for key in expected.components:
		if expected.components[key].phase != raw.components[key].phase:
			return false
	return true

## A save from the first dock (planks, walkway, rigging, jig) starts this level again at its entry, with the new parts.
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
	var old: Variant = run.state.get(STATE_KEY, {})
	var first_visit: bool = run.state.is_empty()
	run.state[RECORD] = VERSION
	# A finished level loads launched: the ice melted, the gate open, the dock full, Finn's questions answered.
	if store.is_level_complete("melting_and_freezing", 6):
		var state := solved_state()
		if old is Dictionary and finn.valid(old.get("finn")) and finn.passed(old.finn):
			state.finn = old.finn.duplicate(true)
		run.state[STATE_KEY] = state
		run.state.checkpoint_progress = store.normalize_checkpoint_progress({}, CHECKPOINTS, CHECKPOINTS)
		for id in CHECKPOINTS:
			run.state.checkpoint_progress = store.unlock_checkpoint(run.state.checkpoint_progress, id, CHECKPOINTS)
		run.state.checkpoint = "C2"
		return
	var fresh := default_state()
	# Finn's answers, if any, are kept.
	if old is Dictionary and finn.valid(old.get("finn")):
		fresh.finn = old.finn.duplicate(true)
	run.state[STATE_KEY] = fresh
	run.state.checkpoint_progress = store.normalize_checkpoint_progress({}, CHECKPOINTS, ["C0"])
	run.state.checkpoint = "C0"
	# An old record starts again at the entry. On a first visit the explorer has just walked in, and stays there.
	_migrated = not first_visit

## Finn's record with all three answered right the first time.
func passed_finn() -> Dictionary:
	var record: Dictionary = finn.initial_state()
	record.started = true
	for question in QUESTIONS:
		record.answers[question.id] = {"first": question.correct, "last": question.correct}
	return record

## The level's state after its puzzle is solved, for showing a finished level.
func solved_state() -> Dictionary:
	var state := default_state()
	var c: Dictionary = state.components
	c["harbour/ice"].phase = "liquid"
	c["dock/gate"].phase = "open"
	settle(state)
	state.predicted = true
	state.predicted_float = true
	state.solved = true
	state.finn = passed_finn()
	return state

## The run's saved state with this level's part replaced by next (or by the current one). It is a copy.
func snapshot(next: Dictionary = {}) -> Dictionary:
	var value: Dictionary = _state if next.is_empty() else next
	var result := super.snapshot(value)
	result[RECORD] = VERSION
	var earned: Array = ["C0"]
	if value.components["harbour/ice"].phase == "liquid" or value.solved:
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

## Where the player is in the chain of ideas. Read from the state, never saved.
func _stage() -> String:
	var c: Dictionary = _state.components
	if c["dock/basin"].phase == "frozen":
		return "frozen"
	if _state.solved:
		if not finn.passed(_state.finn):
			return "finn"
		return "board" if c["dock/gate"].phase == "open" else "shut"
	if c["harbour/ice"].phase == "solid":
		return "gate_ice" if c["dock/gate"].phase == "open" else "melt"
	return "gate"

# ---------------------------------------------------------------- the device on the harbour ice and the dock

## One target per place at a time, by what it holds. A saved outcome belongs to one target id for good, so each freeze
## or melt after the first gets the next number: harbour_melt, harbour_melt2...
func _kinds() -> Dictionary:
	if _state.is_empty():
		return {}
	var c: Dictionary = _state.components
	var kinds := {}
	if c["harbour/ice"].phase == "solid":
		kinds.harbour = "harbour_melt"
	elif c["dock/basin"].phase == "dry":
		kinds.harbour = "harbour_ice"
	if c["dock/basin"].phase == "full":
		kinds.basin = "dock_ice"
	elif c["dock/basin"].phase == "frozen":
		kinds.basin = "dock_melt"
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
		var spec := {
			"id": id,
			"zone": "melting_and_freezing",
			"level": 6,
			"material": "water",
			"process": "melting" if melt else "freezing",
			"allowed_modes": ["thermal" if melt else "cryo"],
			"required_exposure": 3.0,
			"max_range": 105.0,
			"required_flags": ["ready"]
		}
		var key: String = {"harbour": "harbour/ice", "basin": "dock/basin"}[place]
		contract.targets[id] = {"component": key, "spec": spec, "place": place}
		var target = TARGET.new()
		target.name = id
		# The rails round the dock stop the beam at its edge; a hit on them is a hit on the water inside (as at the
		# canal plug).
		var holder: Node = crossings.rails_body() if place == "basin" and is_instance_valid(crossings) and is_instance_valid(crossings.rails_body()) else chunk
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
	return {"material": "water", "state": "solid" if phase in ["solid", "frozen"] else "liquid", "amount": 1,
		"phase_region": "melting" if melt else "freezing", "heat_flow": "in" if melt else "out"}

## The conditions of a target (true or false each), read from the level's saved state.
func flags_for(id: String) -> Dictionary:
	if _state.is_empty() or not contract.targets.has(id):
		return {"ready": false}
	var c: Dictionary = _state.components
	var ready := false
	match _bound.get(_place_of(id), ""):
		"harbour_melt":
			ready = c["harbour/ice"].phase == "solid"
		"harbour_ice":
			ready = c["harbour/ice"].phase == "liquid" and c["dock/basin"].phase == "dry"
		"dock_ice":
			ready = c["dock/basin"].phase == "full"
		"dock_melt":
			ready = c["dock/basin"].phase == "frozen" and not _on_ice(world.player.position)
	return {"ready": ready}

func _on_ice(at: Vector2) -> bool:
	return not _state.is_empty() and _state.components["dock/basin"].phase == "frozen" and LAYOUT.in_basin(at)

## Saves what the Phase Device did to a target of this level. False when the outcome is not this level's.
func commit_target(target: Node) -> bool:
	if not _can_write() or not owns_target(target):
		return false
	var outcome: Dictionary = target.verified_outcome(store, world)
	if outcome.is_empty() or not contract.targets.has(outcome.id) or not flags_for(outcome.id).ready:
		return false
	var place := _place_of(outcome.id)
	var next := _state.duplicate(true)
	var c: Dictionary = next.components
	var was: String = c["dock/basin"].phase
	if place == "harbour":
		c["harbour/ice"].phase = "liquid" if outcome.process == "melting" else "solid"
	else:
		c["dock/basin"].phase = "full" if outcome.process == "melting" else "frozen"
	settle(next)
	var events: Array = _events(
		[{"id": "four_changes", "event": "observe-" + outcome.process, "members": [outcome.process]}],
		outcome.id
	)
	var prior: Variant = store.data.active_run.state.get("device_outcomes", {})
	# Back and forth: water here was frozen by the explorer before, and is now melted again.
	if outcome.process == "melting" and prior is Dictionary:
		for key in prior:
			if str(key).begins_with("harbour_ice" if place == "harbour" else "dock_ice"):
				events.append_array(_events([{"id": "back_and_forth", "members": []}], outcome.id))
				break
	var successes: Array = _solve(next, events)
	if not store.commit_device_outcome(target, snapshot(next), world, successes, events):
		_failed()
		_retry = 1
		return false
	if was == "dry" and c["dock/basin"].phase == "full":
		_filled()
	if place == "basin" and outcome.process == "freezing":
		_later = STUCK
	return true

## The first time the boat floats, the level is solved: the launch (set piece 2), then the Solve scene.
func _solve(next: Dictionary, events: Array) -> Array:
	if next.solved or next.components["dock/boat"].phase != "floating":
		return []
	next.solved = true
	events.append_array(_events([{"id": "boatwright", "event": "float_test", "members": []}], "launch"))
	return [{"puzzle": "boat_launch", "type": "dock_launch", "topic": "melting", "object": "dry_dock"}]

## Water pours in through the gate, and the camera holds on the dock while it fills. Never with Reduced Effects.
func _filled() -> void:
	_pour_pending = true
	if _reduced() or is_instance_valid(_tour):
		return
	_tour = TOUR.play(world, [{"at": _screen(LAYOUT.PLACES.centre), "hold": 2.4}], "dock_tour")
	if _tour:
		_tour.finished.connect(func(): _tour = null)

func _screen(at: Vector2) -> Vector2:
	return chunk.to_global(at - chunk.ground_origin - Vector2(0, float(world.raised_surface(at).get("height", 0))))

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

# ---------------------------------------------------------------- the wheel, Finn, boarding and help

## Near enough to reach: the explorer stands by it and nothing is in between. Finn's panel asks this while it is open.
func _near(id: String) -> bool:
	if _state.is_empty() or not markers.has(id) or world.player.jump_elapsed >= 0 \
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
	if not _can_write() or world.player.carrying or not _near(id):
		return false
	match id:
		# Once the boat has sailed, Finn is gone and the gate has done its work: neither is offered any more.
		"wheel", "finn":
			return not boat_earned()
		"exit":
			return _state.solved and finn.passed(_state.finn)
	return false

func _caption(id: String) -> String:
	match id:
		"wheel":
			return "Turn the wheel: open the gate" if _state.components["dock/gate"].phase == "closed" else "Turn the wheel: shut the gate"
		"finn":
			return "Talk to Finn" if _state.solved else "Talk to the hooded figure"
		"exit":
			return "Board the boat"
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
	match id:
		"exit":
			return _board()
		"finn":
			return _open_finn()
	world.input_adapter.stop_all("dock_action", true)
	var attempt: String = _attempt
	var contact := func():
		_at_contact = true
		if attempt == _attempt and action_allowed(id):
			_turn_wheel()
		_at_contact = false
	return world.player.perform_action("operate", contact, .5)

## The wheel opens or shuts the gate. Opened onto ice, nothing comes in.
func _turn_wheel() -> bool:
	var next := _state.duplicate(true)
	var c: Dictionary = next.components
	var was: String = c["dock/basin"].phase
	c["dock/gate"].phase = "open" if c["dock/gate"].phase == "closed" else "closed"
	settle(next)
	var events: Array = []
	var successes: Array = _solve(next, events)
	if not _commit(next, successes, events):
		return false
	if c["dock/gate"].phase == "open" and c["harbour/ice"].phase == "solid":
		_think(NO_FLOW)
	if was == "dry" and c["dock/basin"].phase == "full":
		_filled()
	return true

func _complete() -> bool:
	return not _state.is_empty() and _state.solved and finn.passed(_state.finn)

func _completion_ready(state: Dictionary) -> bool:
	return not state.is_empty() and state.get("solved", false) and finn.passed(state.finn) \
			and not world.player.carrying and _near("exit") and _held_back(state).is_empty()

## True only while finish() is saving a level whose final state has been verified.
func completion_authorized() -> bool:
	return _pending_finish and active() and _complete() and _near("exit")

func _board() -> bool:
	var why := _held_back(_state)
	if not why.is_empty():
		_think(why)
		return false
	if store.is_level_complete(world.SAVE_ZONE, world.SAVE_LEVEL):
		return world.start_transit(CONNECTION)
	contract.completion_events = [{"id": "snow_scholar", "event": "board_boat", "members": []}]
	if not finish():
		_failed()
		return false
	return world.start_transit(CONNECTION)

## Why the boat cannot sail now, or "": it must float, and the gate it leaves by must be open.
func _held_back(state: Dictionary) -> String:
	if state.components["dock/boat"].phase != "floating":
		return HELD_FAST
	return "" if state.components["dock/gate"].phase == "open" else GATE_SHUT

## The boat may cross to the Sunlit Landing, and back, once the level is complete (Finn passed it).
func boat_earned() -> bool:
	return store.is_level_complete(store.ZONES[0], 6)

func _open_finn() -> bool:
	_returning_from_help = false
	if not _state.solved:
		return world.input_adapter.open_provider_panel(self, _finn_intent, "finn.wait", {
			"body": "The hooded figure watches the boat and says nothing.", "actions": [], "status": "",
		})
	if not _state.finn.started:
		var next := _state.duplicate(true)
		next.finn.started = true
		if not _commit(next):
			return false
	return _show_question(finn.review_index(_state.finn), true)

func _show_question(index: int, feedback: bool, status := "") -> bool:
	if index == QUESTIONS.size():
		return world.input_adapter.open_provider_panel(
			self,
			_finn_intent,
			"finn.z1_passed",
			{
				"body": "All three answers are right. Board the boat by the gate.",
				"status": "3 / 3 correct",
				"actions": [],
			}
		)
	var model: Dictionary = finn.question_view(_state.finn, index, feedback)
	model.context_key = str(index)
	if not status.is_empty():
		model.status = status
	return world.input_adapter.open_provider_panel(self, _finn_intent, "finn.z1_question", model)

func _finn_intent(id: String, payload: Dictionary) -> void:
	if not _state.solved or not _near("finn"):
		return
	var raw := str(payload.get("context_key", ""))
	var index := raw.to_int() if raw.is_valid_int() else -1
	match id:
		"next_question":
			var next := _state.duplicate(true)
			if not finn.acknowledge_review(next.finn, index):
				return
			if _commit(next):
				_show_question(finn.review_index(_state.finn), true)
			else:
				_show_question(index, true, "Feedback could not be acknowledged. Try again.")
		"retry_question":
			if index == finn.passed_count(_state.finn):
				_show_question(index, false)
		"help":
			if index < 0 or index >= QUESTIONS.size() or index != finn.passed_count(_state.finn):
				return
			var next := _state.duplicate(true)
			next.finn.help_used = true
			if not _commit(next):
				_show_question(index, false, "Help is free. The save failed. Try again.")
				return
			_returning_from_help = true
			var question: Dictionary = QUESTIONS[index]
			world.input_adapter.open_provider_panel(
				self,
				_finn_intent,
				"guides.library",
				{
					"title": "Finn · free help",
					"speaker": "finn",
					"body": question.feedback[question.correct],
					"search": false,
					"rows": [],
					"actions": [{"id": "back_to_finn", "label": "Back to Finn", "enabled": true}],
				}
			)
		"back_to_finn":
			if _returning_from_help:
				_returning_from_help = false
				_show_question(finn.review_index(_state.finn), true)
		"submit":
			var next := _state.duplicate(true)
			if not finn.record(next.finn, index, str(payload.get("selected_choice", ""))):
				return
			var events := _events(
				[{"id": "clear_explanation", "event": "first_attempts", "members": []}],
				"finn"
			) if finn.perfect(next.finn) else []
			if _commit(next, [], events):
				_show_question(index, true)
			else:
				_show_question(index, false, "Answer could not be saved. Try again.")

func _professor_context() -> Dictionary:
	var context := super._professor_context()
	if context.is_empty():
		return context
	context.caption = "Professor: dock lesson and free help"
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
	if topic != "dock" or _state.is_empty() or content.get("paragraphs", []).size() < 2 or _help_opened <= 1:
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
	var gone: bool = store != null and store.is_level_complete("melting_and_freezing", 6)
	# After the crossing the boat lies here only while the explorer is here to sail it back.
	return {
		"harbour": c["harbour/ice"].phase,
		"gate": c["dock/gate"].phase,
		"basin": c["dock/basin"].phase,
		"boat": "away" if gone and not active() else c["dock/boat"].phase,
		"away": gone or (state.get("solved", false) and finn.passed(state.get("finn", {})))
	}

## Called when levels open or close: binds the save if the explorer is here, else shows the level from afar.
func sync_world_permissions() -> void:
	if world.active_chunk() == chunk:
		refresh_binding()
		if active() and not _state.is_empty():
			return
	# Seen from elsewhere: a finished dock is open and full, the boat gone; any other shows its saved state or the
	# start.
	var view: Dictionary
	if store.is_level_complete("melting_and_freezing", 6):
		view = _view(solved_state())
	else:
		var saved: Variant = store.world_record().get("attempts", {}).get(REGION, {}).get("attempt", {}).get("state", {}).get(STATE_KEY, {})
		view = _view(saved if saved is Dictionary and _supported_state(saved) else default_state())
	view.instant = true
	if is_instance_valid(crossings):
		crossings.present(view)
	_show_finn()

func _show_finn() -> void:
	if is_instance_valid(_finn_art):
		_finn_art.visible = not store.is_level_complete("melting_and_freezing", 6)

## Draws the level as its saved state says: things, ground and words. It changes no progress.
func present() -> void:
	if _state.is_empty():
		return
	_sound_changes(_state)
	super.present()
	if is_instance_valid(crossings):
		crossings.still = _reduced()
		var view := _view()
		view.pour = _pour_pending
		_pour_pending = false
		crossings.present(view)
	_show_finn()
	var c: Dictionary = _state.components
	chunk.quests = [
		{
			"at": LAYOUT.PLACES.gate,
			"text": "Melt the ice by the gate",
			"state": "done" if _state.solved or c["harbour/ice"].phase == "liquid" else "active"
		},
		{"at": LAYOUT.PLACES.wheel, "text": "Let the water in", "state": "done" if _state.solved else "active"},
		{
			"at": LAYOUT.PLACES.exit if finn.passed(_state.finn) else LAYOUT.PLACES.finn,
			"text": "Answer Finn and board the boat",
			"state": "done" if boat_earned() else ("active" if _state.solved else "blocked")
		},
	]
	chunk.tutorial = THOUGHTS[_stage()]

func _think(line: String) -> void:
	world.input_adapter.feedback = line
	# Right and wrong tries sound and look different (puzzle_feedback.gd).
	if world.get("puzzle_feedback"):
		world.puzzle_feedback.said(line)
	_said = line
	_note = NOTE_SECONDS

func _process(delta: float) -> void:
	# The boat leaves with the explorer: from the far shore the dock lies empty.
	var here := active()
	if here != _was_here:
		_was_here = here
		if not here and boat_earned():
			sync_world_permissions()
	if _note > 0:
		_note -= delta
		# A refresh of the world's permissions after a save clears the line; it stays for its time.
		if is_instance_valid(world) and world.input_adapter.feedback.is_empty() and _note > 0:
			world.input_adapter.feedback = _said
		if _note <= 0 and is_instance_valid(world):
			world.input_adapter.feedback = ""
	_sound_loops()
	if not _later.is_empty() and is_instance_valid(world) and world.input_adapter.modal.is_empty():
		_think(_later)
		_later = ""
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
	present()
	_watch_device()
	var c: Dictionary = _state.components
	var near_wheel: bool = world.player.position.distance_to(points.wheel) < 70
	if near_wheel and world.input_adapter.modal.is_empty() and world.input_adapter.demonstration_ready():
		if not _state.predicted and c["harbour/ice"].phase == "solid":
			open_prediction("dock_prediction")
		elif not _state.predicted_float and c["harbour/ice"].phase == "liquid" \
				and c["dock/basin"].phase == "dry" and c["dock/gate"].phase == "closed":
			open_prediction("dock_prediction_float")

## The device aimed where it does nothing says why. Once per press.
func _watch_device() -> void:
	var emitter: Node = world.input_adapter.emitter
	if not is_instance_valid(emitter) or not emitter.held or not emitter.available():
		_device_said = ""
		return
	var mode: String = store.selected_device_mode()
	var here: Vector2 = world.player.position
	var point: Vector2 = here + emitter.facing.normalized() * 60.0
	var c: Dictionary = _state.components
	var line := ""
	if mode == "thermal" and _on_ice(here):
		line = OFF_ICE
	elif point.distance_to(LAYOUT.PLACES.centre) < 34 and mode == "thermal" and c["dock/basin"].phase != "frozen":
		line = WOOD
	elif point.distance_to(LAYOUT.PLACES.harbour) < 40:
		if mode == "thermal" and c["harbour/ice"].phase == "liquid":
			line = ALREADY_WATER
		elif mode == "cryo" and c["harbour/ice"].phase == "solid":
			line = ALREADY_ICE
	elif LAYOUT.in_basin(point):
		if mode == "thermal" and c["dock/basin"].phase == "full":
			line = ALREADY_WATER
		elif mode == "cryo" and c["dock/basin"].phase == "frozen":
			line = ALREADY_ICE
	if line.is_empty() or line == _device_said:
		return
	_device_said = line
	_think(line)

func _sound_loops() -> void:
	var audio: Node = world.get_node_or_null("/root/GameAudio") if is_instance_valid(world) else null
	var allowed: bool = audio != null and audio.has_method("loops_allowed") and audio.loops_allowed() and active() and not _state.is_empty()
	var on: bool = allowed and is_instance_valid(crossings) and crossings._pour > 0
	if is_instance_valid(_water_voice) and _water_voice.stream != null:
		_water_voice.global_position = _screen(LAYOUT.PLACES.gate)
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
	if a["harbour/ice"].phase != b["harbour/ice"].phase:
		_sound("melt" if b["harbour/ice"].phase == "liquid" else "freeze_complete")
	if a["dock/gate"].phase != b["dock/gate"].phase:
		_sound("valve")
	if a["dock/basin"].phase != b["dock/basin"].phase:
		if b["dock/basin"].phase == "frozen":
			_sound("freeze_complete")
		elif a["dock/basin"].phase == "frozen":
			_sound("melt")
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
	world.input_adapter.stop_all("dock_fall", true)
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

# ---------------------------------------------------------------- the predictions

## Asked once each by the wheel: before the ice by the gate first melts, and before the gate first opens onto water.
func open_prediction(kind: String) -> bool:
	_question_attempt = _attempt
	world.input_adapter._begin_modal(kind)
	var floating := kind == "dock_prediction_float"
	var actions: Array = [{"id": "dock_float_sink", "label": "It sinks", "enabled": true}, {"id": "dock_float_float", "label": "It floats", "enabled": true},
		{"id": "dock_float_stay", "label": "It stays on its blocks", "enabled": true}] if floating else \
			[{"id": "dock_predict_yes", "label": "Yes, it flows in", "enabled": true}, {"id": "dock_predict_no", "label": "No, it stays put", "enabled": true},
		{"id": "dock_predict_little", "label": "Only a little", "enabled": true}]
	world.panels.open_panel(
		"guides.library",
		{
			"title": "Predict",
			"body": FLOAT_PREDICTION if floating else PREDICTION,
			"speaker": "professor_z1",
			"search": false,
			"rows": [],
			"actions": actions
		}
	)
	return true

func _question_intent(_panel: String, id: String, payload: Dictionary) -> void:
	if payload.get("view_revision") != world.panels.revision or not active() \
			or _question_attempt != _attempt or not world._focused or world._suspended or world.dead:
		return
	var floating: bool = world.input_adapter.modal == "dock_prediction_float"
	if not floating and world.input_adapter.modal != "dock_prediction":
		return
	var replies: Dictionary = FLOAT_PREDICTIONS if floating else PREDICTIONS
	if not replies.has(id):
		return
	var question: String = FLOAT_PREDICTION if floating else PREDICTION
	world.panels.open_panel(
		"guides.library",
		{
			"title": "Predict",
			"body": question + "\n\n" + replies[id],
			"speaker": "professor_z1",
			"search": false,
			"rows": [],
			"actions": [{"id": "close", "label": "Try it", "enabled": true}]
		}
	)
	var next := _state.duplicate(true)
	if floating:
		next.predicted_float = true
	else:
		next.predicted = true
	# Writes wait for the panel; the answer is kept in memory until the world runs again.
	_state = next
	store.data.active_run.state[STATE_KEY] = next.duplicate(true)

func _exit_tree() -> void:
	for art in _reservation_art:
		if is_instance_valid(art):
			art.show()
	super._exit_tree()
