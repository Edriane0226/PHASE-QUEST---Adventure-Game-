class_name SteamworksGardenWorld
extends "res://Scripts/World/Learning/subregion_adapter.gd"
## Z2L5 Steamworks Garden. Finn has been at his boiler all night with no water in it. Beside it an old steam lift is the
## only way up to the gantry, where his engine plan lies on a desk. Fill the boiler at the garden tap; Thermal on the
## firebox lights the fire, and 2 s later the water boils. Step onto the lift: steam pushes it up, but with the valve
## shut the used steam blows out of the vent, the boiler runs low, and the lift stops half way and sinks back. Open the
## valve (Reed's question comes with its first touch): the used steam goes through the cold coil, turns back into water
## and runs back to the boiler, which keeps boiling, low or not. Then the lift rides to the top. Take the engine plan:
## Solve. After it the lift carries whoever stands on it up or down, and the exit is on the ground, where it was. Wrong
## tries: Thermal on the firebox with the boiler empty ("No water, no steam."); the lift before the water boils (the
## gauge reads zero); Cryo on the firebox (the fire goes out); Cryo on the coil's tub ("It's cold already"); Thermal on
## the tub (warm for 8 s: no drops, and a ride stops half way); Thermal on the boiler, not the firebox. Saved:
## steam/boiler (empty, full, low), steam/fire (cold, lit), steam/valve (closed, open), predicted, lifted, vented,
## solved, deaths. Record steam_version 2. The boiling, the drops and the lift's ride follow from these and are never
## saved; a load finds the lift down (at the top under an explorer saved on the gantry after the solve; before it, they
## start at the lift's foot). The ground and its pictures are steam_works.gd's.

const PARTS = preload("res://Scripts/World/Zone2/Steamworks/steam_assembly.gd")
const WORKS = preload("res://Scripts/World/Zone2/Steamworks/steam_works.gd")
const LAYOUT = preload("res://Scripts/World/Zone2/Steamworks/steam_layout.gd")

const REGION := "Z2L5"
const ZONE := "vaporization_and_condensation"
const RECORD := "steam_version"
const VERSION := 2
const CHECKPOINTS := ["C0", "C1", "C2"]

## The Skybridge Engine (Z2L6) builds Finn's engine from this plan. The old steamworks recorded it as its own receipt;
## this level's solve records the steam lift, and either opens the Skybridge.
const BLUEPRINT_ID := "vaporization_and_condensation:5:engine_blueprint"
const BLUEPRINT_TYPE := "boiler_reservoir_return"
const SOLVED_ID := "vaporization_and_condensation:5:steam_lift"
const NOTE_SECONDS := 4.0

## How long the tap shows running when it fills the boiler.
const TAP_SECONDS := 1.5

## A rider who stays on the platform at the top this long rides down again.
const TOP_STAY := 4.0

## The explorer's thought at each stage: the next question, never the answer.
const THOUGHTS := {
	"start": "Finn's boiler is empty. A garden tap stands beside it.",
	"dry_fire": "The fire is burning, but the water glass shows empty.",
	"full": "The boiler is full of water. The firebox is cold.",
	"heating": "The fire burns under the full boiler. Watch the water glass.",
	"boiling": "The water is boiling. Steam goes up the pipe to the lift.",
	"lost": "The boiler is low. The steam blew out of the vent.",
	"loop": "The valve is open. Steam goes to the cold coil, and water comes back.",
	"through": "The engine plan is yours. Ride the lift down. The way on is to the north-east.",
}

## Free help in three steps: a nudge, then the principle, then the lesson's full steps.
const NUDGES := {
	"start": "Steam is made from water. What does the boiler need first?",
	"dry_fire": "Heat alone makes no steam. What does the boiler need?",
	"full": "Water boils when enough heat goes in. Where does the heat go in?",
	"heating": "Wait, and watch the water glass.",
	"boiling": "The steam pushes the lift. Stand on its platform.",
	"lost": "The used steam blows away out of the vent. What would turn it back into water?",
	"loop": "Ride the lift again, and watch the cold coil.",
	"through": "Ride the lift down and walk to the exit.",
}
const PRINCIPLE := "Heat goes in at the firebox and the water boils into steam. Steam that gives its heat to something cold turns back into water, and the same water can boil again."
const NO_WATER := "No water, no steam."
const AT_FIREBOX := "The heat goes in at the firebox."
const COLD_ALREADY := "It's cold already. Cold spring water."
const WARM_COIL := "Reed: \"A warm coil can't take heat from the steam. No drops.\""
const BLEW_AWAY := "Reed: \"The steam just blew away. Could you catch it?\""
const NO_PRESSURE := "Nothing moves. The steam gauge reads zero: there is no steam yet."
## Reed says it once, when the explorer first comes near the lift and the plan is still up there.
const PLANS_KEPT := "Reed: \"The plans were kept up on that platform, where floods and steam couldn't reach them.\""
const PLANS_SECONDS := 6.0
const PLANS_REACH := 120.0
const FIRE_CATCHES := "The fire catches under the boiler."
const FIRE_OUT := "The fire goes out."
const FINN_LINES := {
	"before": "Finn: \"I've been at this all night. It won't make steam.\"",
	"vented": "Finn: \"Where does all the steam go?\"",
	"after": "Finn: \"Help me finish the rain tower on the hill. Then I'll tell you everything.\"",
}
const PREDICTION := "The valve sends the used steam into a coil in cold water. What will come out of the coil?"
const PREDICTIONS := {
	"steam_predict_water": "Water. Turn the valve, and watch the coil.",
	"steam_predict_steam": "Steam. Turn the valve, and watch the coil.",
	"steam_predict_nothing": "Nothing. Turn the valve, and watch the coil.",
}
var points: Dictionary = {}
var markers: Dictionary = {}
var works: Node
var travel: Node
var _reservation_art: Array = []
var _reservation_footprints: Array = []
var _note := 0.0
var _later := ""
var _plans_said := false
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

## Live effects, never saved.
var _live_attempt := ""
var _boil := 0.0
var _drip := 0.0
var _tub_warm := 0.0
var _tap := 0.0

## The fire as the beam left it, saved when the beam is let go: "" (as saved), "lit" or "cold".
var _fire_live := ""

## The lift: its rise, its move ("" at rest, "up", "half", "stop", "sink", "down"), the stop's timer.
var lift := 0.0
var lift_move := ""
var _stop := 0.0
var _board := 0.0
var _stay := 0.0
var _ridden := false
var _venting := false

## Saves that wait for the beam to be let go and the hands to be free.
var _lifted_due := false
var _low_due := false

## The engine plan is found: the steam lift's solve, or the old steamworks' blueprint receipt.
static func engine_blueprint_unlocked(profile: Dictionary) -> bool:
	var extras: Variant = profile.get("extras")
	if not extras is Dictionary:
		return false
	var receipts: Variant = extras.get("independent_puzzle_ids")
	if receipts is Dictionary and receipts.get(BLUEPRINT_ID) == BLUEPRINT_TYPE:
		return true
	var solved: Variant = extras.get("solved_puzzle_ids")
	return solved is Dictionary and solved.has(SOLVED_ID)

func bind_steamworks(host: Node2D) -> bool:
	var owner: Node = get_parent()
	travel = owner.context_provider
	var model: RefCounted = host.geometry.region_models[REGION]
	for station in model.data.stations:
		if station.subregion == REGION:
			points[station.id.get_slice(".", 1)] = model.v(station.ground_xy)
	var layout := points.duplicate()
	layout.origin = owner.ground_origin
	if not bind(host, owner, PARTS.definition(layout), _completion_ready):
		return false
	bind_professor_help(points.professor, "steamworks")
	works = WORKS.new()
	works.name = "SteamWorks"
	add_child(works)
	works.install(host, owner)
	chunk.checkpoint_provider = self
	for key in ["steam/boiler", "steam/fire", "steam/valve"]:
		var artwork = component(key).visuals.get_node_or_null("Artwork")
		if artwork:
			artwork.visible = false
	for id in LAYOUT.STANDS:
		points[id] = LAYOUT.STANDS[id]
		_marker(id, points[id])
		if works.anchors.has(id):
			markers[id].set_meta("glow_on", works.anchors[id])
	# The old steamworks' three courts are hidden reservations now: their machines and their footprints go.
	for record in model.blockers:
		if str(record.get("station", "")).begins_with(REGION + ".court"):
			_reservation_footprints.append(record)
			record.layer = 0
			if is_instance_valid(record.get("body")):
				record.body.collision_layer = 0
	for art in world.props:
		if str(art.get_meta("station_id", "")).begins_with(REGION + ".court"):
			_reservation_art.append(art)
			art.hide()
	world.panels.intent_requested.connect(_question_intent)
	sync_world_permissions()
	return true

func _marker(id: String, at: Vector2) -> void:
	var marker := Marker2D.new()
	marker.position = at - chunk.ground_origin - Vector2(0, float(world.raised_surface(at).get("height", 0)))
	chunk.add_child(marker)
	markers[id] = marker

func _reduced() -> bool:
	return store != null and store.data.get("extras", {}).get("level1_reduced_effects", false)

# ---------------------------------------------------------------- saved state

## The state of a level nobody has touched yet: every part and item at its start.
func default_state() -> Dictionary:
	var state := super.default_state()
	state.merge(
		{"predicted": false, "lifted": false, "vented": false, "solved": false, "deaths": 0, "death_pending": false}
	)
	return state

static func _phase(state: Dictionary, key: String) -> String:
	return str(state.components[key].phase)

func _supported_state(raw: Variant) -> bool:
	# The record version is settled by _migrate before a saved state is read: an old record has other parts.
	if not super._supported_state(raw):
		return false
	for key in ["predicted", "lifted", "vented", "solved", "death_pending"]:
		if not raw.get(key) is bool:
			return false
	if not raw.get("deaths") is int or raw.deaths < 0:
		return false
	# Solved: the fire lit, the valve open, the lift ridden, water in the boiler.
	if raw.solved and (_phase(raw, "steam/fire") != "lit" or _phase(raw, "steam/valve") != "open" or not raw.lifted
			or _phase(raw, "steam/boiler") == "empty"):
		return false
	# Only a ride makes the boiler low or the steam vent.
	if raw.vented and not raw.lifted:
		return false
	return true

## A save from the old steamworks (inlet, rack, belt, boiler, turbine, condenser, reservoir) starts this level again at
## its entry, with the new parts. Modes, lessons, stars and completed levels are kept: they live outside this record.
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
	# A finished level loads solved: the boiler boiling, the valve open, the lift working, the plan taken.
	if store.is_level_complete(ZONE, 5):
		run.state[STATE_KEY] = solved_state()
		run.state.checkpoint_progress = store.normalize_checkpoint_progress({}, CHECKPOINTS, CHECKPOINTS)
		for id in CHECKPOINTS:
			run.state.checkpoint_progress = store.unlock_checkpoint(run.state.checkpoint_progress, id, CHECKPOINTS)
		run.state.checkpoint = "C2"
		return
	run.state[STATE_KEY] = default_state()
	run.state.checkpoint_progress = store.normalize_checkpoint_progress({}, CHECKPOINTS, ["C0"])
	run.state.checkpoint = "C0"
	run.state.erase("position")
	# An old record starts again at the entry. On a first visit the explorer has just walked in, and stays there.
	_migrated = not first_visit

## The level's state after its puzzle is solved, for showing a finished level.
func solved_state() -> Dictionary:
	var state := default_state()
	state.components["steam/boiler"].phase = "full"
	state.components["steam/fire"].phase = "lit"
	state.components["steam/valve"].phase = "open"
	state.predicted = true
	state.lifted = true
	state.solved = true
	return state

## The run's saved state with this level's part replaced by next (or by the current one). It is a copy.
func snapshot(next: Dictionary = {}) -> Dictionary:
	var value: Dictionary = _state if next.is_empty() else next
	var result := super.snapshot(value)
	result[RECORD] = VERSION
	var earned: Array = ["C0"]
	if value.lifted or value.solved:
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

func _water() -> String:
	return "low" if _low_due else _phase(_state, "steam/boiler")

func _valve_open() -> bool:
	return _phase(_state, "steam/valve") == "open"

func _fire_lit() -> bool:
	if _state.solved:
		return true
	return _fire_live == "lit" if not _fire_live.is_empty() else _phase(_state, "steam/fire") == "lit"

func boiling() -> bool:
	return _state.solved or _boil >= LAYOUT.BOIL_AFTER

## The lift rises all the way: the water boils and its used steam comes back as water.
func working() -> bool:
	return _state.solved or (boiling() and _valve_open() and _tub_warm <= 0)

## Where the player is in the chain of ideas. Read from the state and the live boiler, never saved.
func _stage() -> String:
	if _state.solved:
		return "through"
	if _water() == "empty":
		return "dry_fire" if _fire_lit() else "start"
	if not _fire_lit():
		return "full"
	if _valve_open() and (boiling() or _water() == "low"):
		return "loop"
	if not boiling():
		return "lost" if _water() == "low" else "heating"
	return "boiling"

# ---------------------------------------------------------------- saving

func _change_to(phases: Dictionary, flags := {}) -> bool:
	var next := _state.duplicate(true)
	for key in phases:
		next.components[key].phase = phases[key]
	next.merge(flags, true)
	return _commit(next)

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

## A beam held or an action in progress: a save now would stop it.
func _busy() -> bool:
	var emitter: Node = world.input_adapter.emitter
	return (is_instance_valid(emitter) and emitter.held) or world.player.action_elapsed >= 0

## The saves that wait: the fire as the beam left it, the first rise (C1), the boiler run low by a ride.
func _save_due() -> void:
	if _busy():
		return
	if not _fire_live.is_empty():
		if _fire_live == _phase(_state, "steam/fire") or _state.solved:
			_fire_live = ""
		elif _change_to({"steam/fire": _fire_live}):
			_fire_live = ""
		return
	if _low_due or (_lifted_due and not _state.lifted):
		var phases := {"steam/boiler": "low"} if _low_due else {}
		var flags := {"lifted": true}
		if _low_due:
			flags.vented = true
		if _change_to(phases, flags):
			_low_due = false
			_lifted_due = false
		return
	_lifted_due = false

## The engine plan taken on the gantry.
func _solve() -> bool:
	var next := _state.duplicate(true)
	next.components["steam/boiler"].phase = "full" if _water() == "empty" else _water()
	next.components["steam/fire"].phase = "lit"
	next.components["steam/valve"].phase = "open"
	next.lifted = true
	next.solved = true
	var events: Array = _events([
		{"id": "four_changes", "event": "observe-boiling-condensation", "members": ["boiling", "condensation"]},
		{"id": "bubble_business", "members": []},
		{"id": "round_trip", "members": []}], "plan")
	var successes: Array = [
		{"puzzle": "steam_lift", "type": "boil_condense_lift", "topic": "steamworks", "object": "cold_coil"}
	]
	if not _commit(next, successes, events):
		return false
	_low_due = false
	_lifted_due = false
	_fire_live = ""
	_sound("win")
	return true

# ---------------------------------------------------------------- actions, the exit and help

func _height() -> float:
	return float(world.raised_surface(world.player.position).get("height", 0.0))

func _on_ground() -> bool:
	return _height() <= works.ground + 2.0

## Near enough to reach: the explorer stands by it, on its level, and nothing is in between.
func _near(id: String) -> bool:
	if _state.is_empty() or not markers.has(id) or world.player.jump_elapsed >= 0 \
			or (world.player.action_elapsed >= 0 and not _at_contact):
		return false
	var at: Vector2 = points[id]
	if world.player.position.distance_to(at) >= 30 or not world.world_contact_allowed(world.player.position, at):
		return false
	if id == "desk":
		if not works.on_gantry(world.player.position, _height()):
			return false
	elif not _on_ground():
		return false
	var query := PhysicsRayQueryParameters2D.create(world.player.position, at, 1 | 2 | 8, [world.player.get_rid()])
	query.hit_from_inside = true
	return world.get_world_2d().direct_space_state.intersect_ray(query).is_empty()

## Whether the explorer can do this action now: in reach, hands free, and the level's own conditions met.
func action_allowed(id: String) -> bool:
	# _near first (it tests the distance early); both only read and both must pass, so the answer is the same.
	if not _near(id) or not _can_write() or world.player.carrying:
		return false
	match id:
		"tap":
			return not _state.solved and _water() != "full"
		"valve":
			return not _state.solved
		"desk":
			return not _state.solved
		"finn":
			return true
		"exit":
			return _state.solved
	return false

func _caption(id: String) -> String:
	match id:
		"tap":
			return "Fill the boiler"
		"valve":
			return "Shut the valve" if _valve_open() else "Open the valve"
		"desk":
			return "Take the engine plan"
		"finn":
			return "Speak to Finn"
		"exit":
			return "Go on to the Skybridge"
	return ""

## What the explorer can use here now, as a record for the HUD: key, caption, target, invoke. {} for nothing.
func world_context() -> Dictionary:
	if not active() or _state.is_empty():
		return travel.world_context() if is_instance_valid(travel) else {}
	var chosen := ""
	var distance := INF
	for id in markers:
		if action_allowed(id) and world.player.position.distance_to(points[id]) < distance:
			chosen = id
			distance = world.player.position.distance_to(points[id])
	if chosen.is_empty():
		var help := _professor_context()
		if not help.is_empty():
			return help
		return travel.world_context() if is_instance_valid(travel) else {}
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
	if id == "finn":
		_think(FINN_LINES.after if _state.solved else (FINN_LINES.vented if _state.vented else FINN_LINES.before))
		return true
	world.input_adapter.stop_all("steam_action", true)
	var attempt: String = _attempt
	var contact := func():
		_at_contact = true
		if attempt == _attempt and action_allowed(id):
			_use(id)
		_at_contact = false
	return world.player.perform_action("operate", contact, .5)

## The tap fills the boiler; the valve turns (Reed's question comes with its first touch); the plan is taken.
func _use(id: String) -> bool:
	var done := false
	match id:
		"tap":
			# A low boiler waiting to be saved is filled too: the tap's save carries the ride's flags with it.
			var flags := {"lifted": true, "vented": true} if _low_due else {}
			done = _change_to({"steam/boiler": "full"}, flags)
			if done:
				_tap = TAP_SECONDS
				_low_due = false
		"valve":
			done = _change_to({"steam/valve": "closed" if _valve_open() else "open"})
			if done and not _state.predicted and _question_attempt != _attempt:
				_open_prediction_later()
		"desk":
			done = _solve()
	return done

func _complete() -> bool:
	return not _state.is_empty() and _state.solved

func _completion_ready(state: Dictionary) -> bool:
	return not state.is_empty() and state.get("solved", false) and not world.player.carrying

## True only while finish() is saving a level whose final state has been verified.
func completion_authorized() -> bool:
	return _pending_finish and active() and _complete()

func _professor_context() -> Dictionary:
	var context := super._professor_context()
	if context.is_empty():
		return context
	context.caption = "Ask Professor Reed"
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
	if topic != "steamworks" or _state.is_empty() or content.get("paragraphs", []).size() < 2 or _help_opened <= 1:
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
	var live := source == null
	var solved: bool = state.get("solved", false)
	var view := {
		"water": _phase(state, "steam/boiler"),
		"fire": _phase(state, "steam/fire"),
		"desk": "taken" if solved else "plan"
	}
	if solved:
		view.merge(
			{
				"fire": "lit",
				"boiling": true,
				"valve": "open",
				"coil": "dripping",
				"pipes": "returning",
				"pressure": true
			},
			true
		)
	elif live:
		view.water = _water()
		view.fire = "lit" if _fire_lit() else "cold"
		view.boiling = boiling()
		view.valve = "venting" if _venting else ("open" if _valve_open() else "closed")
		view.coil = "warm" if _tub_warm > 0 else ("dripping" if _drip >= LAYOUT.DRIP_AFTER else "idle")
		view.pipes = "venting" if _venting else ("returning" if view.coil == "dripping" else "cold")
		view.pressure = boiling()
	else:
		view.boiling = false
		view.valve = _phase(state, "steam/valve")
	view.tap = "running" if live and _tap > 0 else "off"
	view.lift = lift if live else 0.0
	return view

## Called when levels open or close: binds the save if the explorer is here, else shows the level from afar.
func sync_world_permissions() -> void:
	if world.active_chunk() == chunk:
		refresh_binding()
		if active() and not _state.is_empty():
			return
	# Seen from elsewhere: a finished level has its engine running; any other shows its saved state or the start.
	if not is_instance_valid(works):
		return
	var view: Dictionary
	if store.is_level_complete(ZONE, 5):
		view = _view(solved_state())
	else:
		var saved: Variant = store.world_record().get("attempts", {}).get(REGION, {}).get("attempt", {}).get("state", {}).get(STATE_KEY, {})
		view = _view(
			saved if saved is Dictionary and saved.has("components") and saved.components.has("steam/boiler") and _supported_state(saved) else default_state()
		)
	view.instant = true
	works.present(view)

## Draws the level as its saved state says: things, ground and words. It changes no progress.
func present() -> void:
	if _state.is_empty():
		return
	_sound_changes(_state)
	super.present()
	if is_instance_valid(works):
		works.still = _reduced()
		works.present(_view())
	chunk.quests = [
		{
			"at": points.tap,
			"text": "Fill the boiler",
			"state": "done" if _water() != "empty" or _state.solved else "active"
		},
		{"at": LAYOUT.STANDS.firebox, "text": "Make steam", "state": "done" if boiling() else "active"},
		{
			"at": LAYOUT.PLACES.lift,
			"text": "Ride the lift to the gantry",
			"state": "done" if _state.solved or lift >= LAYOUT.RISE else "active"
		},
		{"at": points.desk, "text": "Take the engine plan", "state": "done" if _state.solved else "active"},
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
	if _note > 0:
		_note -= delta
		if is_instance_valid(world) and world.input_adapter.feedback.is_empty() and _note > 0:
			world.input_adapter.feedback = _said
		if _note <= 0 and is_instance_valid(world):
			world.input_adapter.feedback = ""
	if not _later.is_empty() and is_instance_valid(world) and world.input_adapter.modal.is_empty() and _can_write():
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
	_watch_device(delta)
	_tick(delta)
	_tell_plans()
	_save_due()
	auto_finish(_completion_ready(_state), delta)
	present()

## Why the plan lies so high. Never over another line.
func _tell_plans() -> void:
	if _plans_said or _state.solved or _note > 0 or not _later.is_empty():
		return
	if world.player.position.distance_to(LAYOUT.LIFT) < PLANS_REACH:
		_plans_said = true
		_think(PLANS_KEPT)
		_note = PLANS_SECONDS

## The things that happen by themselves: the water boiling, the drops in the coil, the tub cooling, and the lift.
func _tick(delta: float) -> void:
	if _live_attempt != _attempt:
		_live_attempt = _attempt
		_boil = 0.0
		_drip = 0.0
		_tub_warm = 0.0
		_tap = 0.0
		_fire_live = ""
		_lifted_due = false
		_low_due = false
		_venting = false
		lift_move = ""
		_ridden = true
		_board = 0.0
		_stay = 0.0
		# A load finds the lift down. Saved on the gantry: the lift waits at the top once the level is solved; before
		# that the explorer starts again at the lift's foot.
		lift = 0.0
		if works.on_gantry(world.player.position, _height()):
			if _state.solved:
				lift = LAYOUT.RISE
			else:
				world.player.position = LAYOUT.PLACES.C2
				world.player.cancel_motion()
				world.player.reset_physics_interpolation()
		works.set_lift(lift)
	_tap = maxf(0.0, _tap - delta)
	_tub_warm = maxf(0.0, _tub_warm - delta)
	var heat := _fire_lit() and (_water() == "full" or (_water() == "low" and _valve_open()))
	if heat:
		_boil += delta
	else:
		_boil = 0.0
	if boiling() and _valve_open() and _tub_warm <= 0:
		_drip += delta
	else:
		_drip = 0.0
	_ride(delta)

## The steam lift. It starts when someone steps onto its platform and stands there a moment, and carries them to the
## other end: all the way if the steam comes back as water, half way and back down if it blows out of the vent. With
## nobody on it, a working lift goes to where the explorer is.
func _ride(delta: float) -> void:
	var here: Vector2 = world.player.position
	var height := _height()
	var jumping: bool = world.player.jump_elapsed >= 0
	# A jump on a deck is still on it: only the start of a ride waits for the feet to be down.
	var aboard: bool = works.on_platform(here, height, 0.0)
	var ready: bool = not jumping and works.on_platform(here, height, 0.25)
	var up_there: bool = works.on_gantry(here, height) and not aboard
	if not aboard:
		_ridden = false
		_board = 0.0
		_stay = 0.0
	elif ready:
		_board += delta
		_stay += delta
	match lift_move:
		"":
			if ready and not _ridden and _board >= LAYOUT.STOP_WAIT:
				_start(true)
			elif ready and lift >= LAYOUT.RISE and _stay >= TOP_STAY:
				_start(true)
			elif not aboard and lift > 0 and not up_there:
				_start(false)
			elif not aboard and lift <= 0 and up_there and working():
				_start(false)
		"up":
			if not working():
				lift_move = "sink"
			else:
				lift = minf(LAYOUT.RISE, lift + LAYOUT.RISE / LAYOUT.TOP_SECONDS * delta)
				if lift >= LAYOUT.RISE:
					_arrive()
		"half":
			_venting = not _valve_open()
			lift = minf(LAYOUT.HALF_RISE, lift + LAYOUT.HALF_RISE / LAYOUT.HALF_SECONDS * delta)
			if lift >= LAYOUT.HALF_RISE:
				lift_move = "stop"
				_stop = LAYOUT.HALF_STOP
				# The steam has blown away: the boiler is low, and with the valve shut it stops boiling.
				if not _valve_open():
					_low_due = _water() != "empty"
		"stop":
			_stop -= delta
			if _stop <= 0:
				lift_move = "sink"
				_venting = false
		"sink":
			_venting = false
			lift = maxf(0.0, lift - LAYOUT.HALF_RISE / LAYOUT.SINK_SECONDS * delta)
			if lift <= 0:
				_arrive()
				if not _valve_open() and not _state.solved:
					_say_once(BLEW_AWAY)
		"down":
			lift = maxf(0.0, lift - LAYOUT.RISE / LAYOUT.TOP_SECONDS * delta)
			if lift <= 0:
				_arrive()

## A ride begins: with a rider, they are first set well inside the platform's rails.
func _start(rider: bool) -> void:
	if rider:
		_ridden = true
		_stay = 0.0
		_settle()
	if lift > 0:
		lift_move = "down" if working() else "sink"
		return
	if not boiling():
		if rider:
			_say_once(NO_PRESSURE)
		return
	lift_move = "up" if working() else "half"
	if rider and not _state.lifted:
		_lifted_due = true

func _arrive() -> void:
	lift_move = ""
	_venting = false
	_stay = 0.0

## The rider stands well inside the platform, clear of its rails, before they shut.
func _settle() -> void:
	var safe: PackedVector2Array = LAYOUT.platform_poly(0.62)
	var here: Vector2 = world.player.position
	if LAYOUT.inside(safe, here):
		return
	var to := here
	for k in range(10, -1, -1):
		to = LAYOUT.LIFT.lerp(here, k / 10.0)
		if LAYOUT.inside(safe, to):
			break
	world.player.position = to
	world.player.cancel_motion()
	world.player.reset_physics_interpolation()

func _say_once(line: String) -> void:
	if line == _device_said:
		return
	_device_said = line
	_think(line)

## The beam's ray from where the explorer stands: how far from it the place lies, or INF if it is behind or too far.
func _off_beam(at: Vector2, reach: float) -> float:
	var emitter: Node = world.input_adapter.emitter
	var here: Vector2 = world.player.position
	if here.distance_to(at) > reach:
		return INF
	# Behind the explorer, or beside them, is not aimed at, however near.
	if emitter.facing.normalized().dot(at - here) <= 0:
		return INF
	var end: Vector2 = here + emitter.facing.normalized() * reach
	var closest := Geometry2D.get_closest_point_to_segment(at, here, end)
	return closest.distance_to(at)

## Thermal on the firebox lights the fire, Cryo puts it out; Thermal on the boiler's drum is the wrong place; Thermal on
## the coil's tub warms it for a while, Cryo on it does nothing more than the spring water.
func _watch_device(_delta: float) -> void:
	var emitter: Node = world.input_adapter.emitter
	if not is_instance_valid(emitter) or not emitter.held or not emitter.available():
		_device_said = "" if _device_said != BLEW_AWAY else _device_said
		return
	if _state.solved:
		return
	var mode: String = store.selected_device_mode()
	var firebox := _off_beam(LAYOUT.PLACES.firebox, 110.0)
	var drum := _off_beam(LAYOUT.BOILER + LAYOUT.lat(-0.4, -0.4), 120.0)
	var tub := _off_beam(LAYOUT.COIL, 120.0)
	var nearest := minf(firebox, minf(drum, tub))
	if nearest > 16.0:
		return
	var line := ""
	if firebox <= drum + 4.0 and firebox <= tub:
		if mode == "thermal":
			if not _fire_lit():
				_fire_live = "lit"
			line = NO_WATER if _water() == "empty" else FIRE_CATCHES
		elif mode == "cryo" and _fire_lit() and _on_ground():
			_fire_live = "cold"
			line = FIRE_OUT
	elif drum <= tub:
		if mode == "thermal":
			line = AT_FIREBOX
	else:
		if mode == "cryo":
			line = COLD_ALREADY
		elif mode == "thermal":
			_tub_warm = LAYOUT.TUB_WARM
			line = WARM_COIL
	if line.is_empty() or line == _device_said:
		return
	_device_said = line
	_think(line)

## One sound for each change of the saved state, heard once when it happens. A load only remembers the state.
func _sound_changes(state: Dictionary) -> void:
	var was: Dictionary = _heard
	_heard = state.duplicate(true)
	if was.is_empty() or _attempt != _heard_attempt:
		_heard_attempt = _attempt
		return
	for key in ["steam/boiler", "steam/fire", "steam/valve"]:
		if _phase(was, key) != _phase(state, key):
			_sound("interact")
			break
	if not was.lifted and state.lifted:
		_sound("collect")

func _sound(cue: String) -> void:
	var audio: Node = world.get_node_or_null("/root/GameAudio") if is_instance_valid(world) else null
	if audio:
		audio.play(cue)

# ---------------------------------------------------------------- falls and checkpoints

## Starts the return to a checkpoint after a fall in this level. False when the level is not active.
func recover_world_fall() -> bool:
	if not active() or _state.is_empty():
		return world.recover_world_checkpoint(world.access)
	world.input_adapter.stop_all("steam_fall", true)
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

## Asked once, by Reed, with the first touch of the valve.
func _open_prediction_later() -> void:
	_question_attempt = _attempt
	(func():
		if active() and not _state.predicted and world.input_adapter.modal.is_empty(): open_prediction()).call_deferred()

## Asks the level's "what will happen?" question before the puzzle starts.
func open_prediction() -> bool:
	_question_attempt = _attempt
	world.input_adapter.stop_all("steam_prediction", true)
	world.input_adapter._begin_modal("steam_prediction")
	world.panels.open_panel(
		"guides.library",
		{
			"title": "Predict",
			"body": PREDICTION,
			"speaker": "professor_z2",
			"search": false,
			"rows": [],
			"actions": [
				{"id": "steam_predict_water", "label": "Water", "enabled": true},
				{"id": "steam_predict_steam", "label": "Steam", "enabled": true},
				{"id": "steam_predict_nothing", "label": "Nothing", "enabled": true}
			]
		}
	)
	return true

func _question_intent(_panel: String, id: String, payload: Dictionary) -> void:
	if payload.get("view_revision") != world.panels.revision or not active() \
			or _question_attempt != _attempt or not world._focused or world._suspended or world.dead:
		return
	if world.input_adapter.modal != "steam_prediction" or not PREDICTIONS.has(id):
		return
	world.panels.open_panel(
		"guides.library",
		{
			"title": "Predict",
			"body": PREDICTION + "\n\n" + PREDICTIONS[id],
			"speaker": "professor_z2",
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

func suspend() -> void:
	_boil = 0.0
	_drip = 0.0
	super.suspend()

func _exit_tree() -> void:
	for record in _reservation_footprints:
		record.layer = record.get("original_layer", 8)
		if is_instance_valid(record.get("body")):
			record.body.collision_layer = record.layer
	for art in _reservation_art:
		if is_instance_valid(art):
			art.show()
	for marker in markers.values():
		if is_instance_valid(marker):
			marker.queue_free()
	super._exit_tree()
