class_name ReturningStreamWorld
extends "res://Scripts/World/Learning/subregion_adapter.gd"
## Z2L4 Returning Stream. Finn has dammed the stream "to keep the water from leaving", and the bed below his dam is dry.
## On the west bank stands a solar still: a salty pond under a sloping glass roof, with a sun shade over it and a cold
## spring piped along the roof's top. Open the shade: the sun warms the pond and water leaves it as vapour (it
## shimmers). Turn on the spring tap: cold water runs over the glass, and under it the vapour turns back into fresh
## drops, which run down into the trough and the dry bed. Either order; the drops come only with both. The stream comes
## back down its bed; Finn watches, opens his dam himself and walks away east without a word. Wrong tries: the shade
## open with the tap off, or the tap on with the shade shut (Reed asks which part must be warm and which cool); Cryo on
## the pond (it goes cold and stops); Thermal on the glass (the drops stop); Cryo on the glass makes drops only while it
## is held. Saved: still/shade (closed, open), still/spring (off, on), stream/bed (dry, running), stream/dam (shut,
## open), predicted, dropped, solved, deaths. Record stream_version 2. The pond's shimmer and the drops follow from the
## shade and the tap and are never saved. The ground and its pictures are still_works.gd's.

const PARTS = preload("res://Scripts/World/Zone2/ReturningStream/still_assembly.gd")
const WORKS = preload("res://Scripts/World/Zone2/ReturningStream/still_works.gd")
const LAYOUT = preload("res://Scripts/World/Zone2/ReturningStream/still_layout.gd")
const TOUR = preload("res://Scripts/World/Runtime/camera_tour.gd")

const REGION := "Z2L4"
const ZONE := "vaporization_and_condensation"
const RECORD := "stream_version"
const VERSION := 2
const CHECKPOINTS := ["C0", "C1", "C2"]
const NOTE_SECONDS := 4.0

## After the stream has filled: Finn opens his dam, then walks away over this long.
const FINN_WAIT := 1.0
const FINN_WALK := 3.0

## Cryo on the glass alone: after this long running, Reed asks what could keep it cool all the time.
const HELD_SAY := 2.0

## The explorer's thought at each stage: the next question, never the answer.
const THOUGHTS := {
	"start": "The stream bed is dry. The still's pond is in the shade, and its spring tap is off.",
	"sun": "The pond is warm in the sun. The glass over it is warm too.",
	"cold": "Cold water runs over the glass. The pond lies in the shade.",
	"both": "Warm pond, cool glass. Watch under the glass.",
	"running": "Fresh water runs down the trough into the bed.",
	"through": "The stream is back. The way on is past the stream's head, to the east.",
}

## Free help in three steps: a nudge, then the principle, then the lesson's full steps.
const NUDGES := {
	"start": "Water can leave a pond and come back as drops somewhere else. What would make it leave, and what would bring it back?",
	"sun": "The pond is giving off vapor. What would turn it back into water on the glass?",
	"cold": "The glass is cool, but is anything leaving the pond? What would warm it?",
	"both": "Keep the shade open and the spring running, and watch the glass.",
	"running": "Wait, and watch the stream bed.",
	"through": "Walk on to the exit, past the stream's head.",
}
const PRINCIPLE := "Water leaves a warm pond as vapor, and turns back into drops on cool glass. The salt stays behind in the pond, so the drops are fresh water."
const ONE_PART := "Reed: \"One part must be warm and one part cool. Which is which?\""
const POND_SUN := "Reed: \"Don't cool the pond. The sun has to warm it so the water can rise as vapor.\""
const WARM_GLASS := "Reed: \"Warm glass can't turn vapor back into water.\""
const WHILE_HELD := "Reed: \"That works while you hold it. What could keep the glass cool all the time?\""
## Reed says it once, when the explorer comes near the spring and its tap is still off.
const LITTLE_SPRING := "Reed: \"That little spring is ice cold, but it only drips. It can't fill a stream.\""
const SPRING_REACH := 60.0
const SUN_ALREADY := "The sun is doing that already."
const FINN_SILENT := "Finn turns away and says nothing."
const PREDICTION := "Which should be warm, the pond or the glass roof? Which should be cool?"
const PREDICTIONS := {
	"stream_predict_pond": "A warm pond and a cool roof. Try it, and watch the glass.",
	"stream_predict_roof": "A warm roof and a cool pond. Try it, and watch the glass.",
	"stream_predict_both": "Both warm. Try it, and watch the glass.",
}

## Where the beam must point to reach the pond (the water at the still's front) or the glass (the roof's back half).
const AIM := {"pond": Vector2(6, 9), "roof": Vector2(-30, -25)}
var points: Dictionary = {}
var markers: Dictionary = {}
var works: Node

## The terrain bake looks for the level's ground works under this name.
var crossings: Node
var travel: Node
var _reservation_art: Array = []
var _reservation_footprints: Array = []
var _note := 0.0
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
var _tour: Node

## Live effects, never saved.
var _live_attempt := ""
var _sun := 0.0
var _pond_cold := 0.0
var _drip := 0.0
var _run := 0.0
var _held_cryo := 0.0
var _wrong := 0.0
var _wrong_said := ""
var _spring_said := false
var _beam_cryo_roof := false
var _beam_heat_roof := false
var _after := INF

## Drops have run, and the save that lights C1 waits for the beam to be let go.
var _drop_due := false

func bind_stream(host: Node2D) -> bool:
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
	bind_professor_help(points.professor, "return_circuit")
	works = WORKS.new()
	works.name = "StillWorks"
	add_child(works)
	works.install(host, owner)
	crossings = works
	chunk.checkpoint_provider = self
	for key in ["still/shade", "still/spring", "stream/bed", "stream/dam"]:
		var artwork = component(key).visuals.get_node_or_null("Artwork")
		if artwork:
			artwork.visible = false
	for id in LAYOUT.STANDS:
		points[id] = LAYOUT.STANDS[id]
		_marker(id, points[id])
		if id != "exit":
			markers[id].set_meta("glow_on", works.anchors[{"shade": "shade", "tap": "spring"}[id]])
	points.finn = LAYOUT.PLACES.finn + Vector2(22, 16)
	_marker("finn", points.finn)
	# The old stream circuit's three courts are hidden reservations now: their art and their footprints go.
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
	state.merge({"predicted": false, "dropped": false, "solved": false, "deaths": 0, "death_pending": false})
	return state

static func _phase(state: Dictionary, key: String) -> String:
	return str(state.components[key].phase)

func _supported_state(raw: Variant) -> bool:
	# The record version is settled by _migrate before a saved state is read: an old record has other parts.
	if not super._supported_state(raw):
		return false
	for key in ["predicted", "dropped", "solved", "death_pending"]:
		if not raw.get(key) is bool:
			return false
	if not raw.get("deaths") is int or raw.deaths < 0:
		return false
	var solved: bool = raw.solved
	# The stream back, Finn's dam open and the level solved: all together or none.
	if solved != (_phase(raw, "stream/bed") == "running") or solved != (_phase(raw, "stream/dam") == "open"):
		return false
	if solved and (_phase(raw, "still/shade") != "open" or _phase(raw, "still/spring") != "on" or not raw.dropped):
		return false
	return true

## A save from the old stream circuit (inlet, basin, cover, plate, tank, lift) starts this level again at its entry,
## with the new parts. Modes, lessons, stars and completed levels are kept: they live outside this record.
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
	# A finished level loads solved: the stream running, the dam open, Finn gone.
	if store.is_level_complete(ZONE, 4):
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
	state.components["still/shade"].phase = "open"
	state.components["still/spring"].phase = "on"
	state.components["stream/bed"].phase = "running"
	state.components["stream/dam"].phase = "open"
	state.predicted = true
	state.dropped = true
	state.solved = true
	return state

## The run's saved state with this level's part replaced by next (or by the current one). It is a copy.
func snapshot(next: Dictionary = {}) -> Dictionary:
	var value: Dictionary = _state if next.is_empty() else next
	var result := super.snapshot(value)
	result[RECORD] = VERSION
	var earned: Array = ["C0"]
	if value.dropped or value.solved:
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

func _shade_open() -> bool:
	return _phase(_state, "still/shade") == "open"

func _spring_on() -> bool:
	return _phase(_state, "still/spring") == "on"

## Where the player is in the chain of ideas. Read from the state and the still's live look, never saved.
func _stage() -> String:
	if _state.solved:
		return "through"
	if _drip >= LAYOUT.RUN_AFTER:
		return "running"
	if _shade_open() and _spring_on():
		return "both"
	if _shade_open():
		return "sun"
	if _spring_on():
		return "cold"
	return "start"

# ---------------------------------------------------------------- the still

func _change_to(phases: Dictionary, flags := {}) -> bool:
	var next := _state.duplicate(true)
	for key in phases:
		next.components[key].phase = phases[key]
	next.merge(flags, true)
	return _commit(next)

## The trough has run long enough: the stream comes back down its bed, and Finn opens his dam.
func _solve() -> bool:
	var next := _state.duplicate(true)
	next.components["stream/bed"].phase = "running"
	next.components["stream/dam"].phase = "open"
	next.dropped = true
	next.solved = true
	var events: Array = _events(
		[
			{
				"id": "four_changes",
				"event": "observe-evaporation-condensation",
				"members": ["evaporation", "condensation"]
			}
		],
		"still"
	)
	var successes: Array = [
		{
			"puzzle": "solar_still",
			"type": "evaporate_condense_route",
			"topic": "return_circuit",
			"object": "solar_still"
		}
	]
	if not _commit(next, successes, events):
		return false
	_after = 0.0
	_look_down_stream()
	return true

## When the stream comes back in play the camera follows it down the bed for a moment, then looks at the dam. Never
## after a load; never with Reduced Effects.
func _look_down_stream() -> void:
	if _reduced() or is_instance_valid(_tour):
		return
	var stops: Array = [
		{"at": _screen(LAYOUT.PLACES.trough_end), "hold": .4},
		{"at": _screen(Vector2(10420, 8250)), "hold": .6},
		{"at": _screen(LAYOUT.PLACES.dam), "hold": .8},
	]
	_tour = TOUR.play(world, stops, "stream_tour")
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

# ---------------------------------------------------------------- actions, the exit and help

## Near enough to reach: the explorer stands by it and nothing is in between.
func _near(id: String) -> bool:
	if _state.is_empty() or not markers.has(id) or world.player.jump_elapsed >= 0 \
			or (world.player.action_elapsed >= 0 and not _at_contact):
		return false
	var at: Vector2 = points[id]
	if world.player.position.distance_to(at) >= 30 or not world.world_contact_allowed(world.player.position, at):
		return false
	var query := PhysicsRayQueryParameters2D.create(world.player.position, at, 1 | 2 | 8, [world.player.get_rid()])
	query.hit_from_inside = true
	return world.get_world_2d().direct_space_state.intersect_ray(query).is_empty()

func _finn_there() -> bool:
	return not _state.is_empty() \
			and (not _state.solved or (_after < LAYOUT.FILL_SECONDS + FINN_WAIT and not store.is_level_complete(ZONE, 4)))

## Whether the explorer can do this action now: in reach, hands free, and the level's own conditions met.
func action_allowed(id: String) -> bool:
	# _near first (it tests the distance early); both only read and both must pass, so the answer is the same.
	if not _near(id) or not _can_write() or world.player.carrying:
		return false
	match id:
		"shade", "tap":
			return not _state.solved
		"finn":
			return _finn_there()
		"exit":
			return _state.solved
	return false

func _caption(id: String) -> String:
	match id:
		"shade":
			return "Close the sun shade" if _shade_open() else "Open the sun shade"
		"tap":
			return "Turn the spring tap off" if _spring_on() else "Turn the spring tap on"
		"finn":
			return "Speak to the hooded figure"
		"exit":
			return "Go on to the Steamworks"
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
		_think(FINN_SILENT)
		return true
	world.input_adapter.stop_all("still_action", true)
	var attempt: String = _attempt
	var contact := func():
		_at_contact = true
		if attempt == _attempt and action_allowed(id):
			_use(id)
		_at_contact = false
	return world.player.perform_action("operate", contact, .5)

## The shade open or shut, the tap on or off. Reed's question comes with the first of either.
func _use(id: String) -> bool:
	var done := false
	if id == "shade":
		done = _change_to({"still/shade": "closed" if _shade_open() else "open"})
	elif id == "tap":
		done = _change_to({"still/spring": "off" if _spring_on() else "on"})
	if done and not _state.predicted and _question_attempt != _attempt:
		_open_prediction_later()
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
	if topic != "return_circuit" or _state.is_empty() or content.get("paragraphs", []).size() < 2 or _help_opened <= 1:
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
	var view := {"shade": _phase(state, "still/shade"), "spring": _phase(state, "still/spring")}
	# Once solved the sun and the spring keep the still working: the pond steams and fresh water runs, after a load
	# too.
	if solved:
		view.pond = "steaming"
		view.glass = "running"
	elif live:
		view.pond = "cold" if _pond_cold > 0 else ("steaming" if _sun >= LAYOUT.SUN_SECONDS else "still")
		view.glass = "running" if _drip >= LAYOUT.RUN_AFTER else ("drops" if _drip >= LAYOUT.DROPS_AFTER else "clear")
	else:
		view.pond = "steaming" if _phase(state, "still/shade") == "open" else "still"
		view.glass = "clear"
	# Only until the level is saved as complete. The world is paused under the Solve scene and the completion card, so
	# the clock stood still from the solve; the finished level (its attempt opened again at once) drew the bed empty,
	# the dam shut and Finn back. Once complete it shows the end.
	if solved and live and _after < INF and not store.is_level_complete(ZONE, 4):
		view.filled = clampi(int(floor(_after / LAYOUT.FILL_SECONDS * LAYOUT.SLICES)) + 1, 1, LAYOUT.SLICES)
		var opened := _after >= LAYOUT.FILL_SECONDS
		view.dam = "open" if opened else "shut"
		var walk := (_after - LAYOUT.FILL_SECONDS - FINN_WAIT) / FINN_WALK
		view.finn = "there" if walk <= 0 else ("leaving" if walk < 1 else "gone")
		view.finn_t = clampf(walk, 0.0, 1.0)
	else:
		view.filled = LAYOUT.SLICES if solved else 0
		view.dam = "open" if solved else "shut"
		view.finn = "gone" if solved else "there"
	return view

## The clip of the level's landmark now (landmark_service.gd).
func landmark_state() -> String:
	return works.landmark_state() if is_instance_valid(works) else "dry"

## Called when levels open or close: binds the save if the explorer is here, else shows the level from afar.
func sync_world_permissions() -> void:
	if world.active_chunk() == chunk:
		refresh_binding()
		if active() and not _state.is_empty():
			return
	# Seen from elsewhere: a finished level has its stream back; any other shows its saved state or the start.
	if not is_instance_valid(works):
		return
	var view: Dictionary
	if store.is_level_complete(ZONE, 4):
		view = _view(solved_state())
	else:
		var saved: Variant = store.world_record().get("attempts", {}).get(REGION, {}).get("attempt", {}).get("state", {}).get(STATE_KEY, {})
		view = _view(
			saved if saved is Dictionary and saved.has("components") and saved.components.has("still/shade") and _supported_state(saved) else default_state()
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
		if works.ground_changed:
			works.ground_changed = false
			_keep_footing()
	chunk.quests = [
		{
			"at": points.shade,
			"text": "Open the sun shade",
			"state": "done" if _shade_open() or _state.solved else "active"
		},
		{
			"at": points.tap,
			"text": "Turn on the spring tap",
			"state": "done" if _spring_on() or _state.solved else "active"
		},
		{
			"at": LAYOUT.PLACES.still,
			"area": true,
			"text": "Bring the stream back",
			"state": "done" if _state.solved else "active"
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
	auto_finish(_completion_ready(_state), delta)
	present()

## The things that happen by themselves: the pond warming in the sun or cold from Cryo, the drops forming under cool
## glass over a steaming pond and running into the trough, the stream coming back, Finn leaving.
func _tick(delta: float) -> void:
	if _live_attempt != _attempt:
		_live_attempt = _attempt
		_sun = 0.0
		_pond_cold = 0.0
		_drip = 0.0
		_run = 0.0
		_held_cryo = 0.0
		_wrong = 0.0
		_wrong_said = ""
		_spring_said = false
		_after = INF
		_drop_due = false
	if _state.solved:
		if _after < INF:
			_after += delta
		return
	if not _spring_said and not _spring_on() and _note <= 0 \
			and world.player.position.distance_to(points.tap) < SPRING_REACH:
		_spring_said = true
		_think(LITTLE_SPRING)
	_pond_cold = maxf(0.0, _pond_cold - delta)
	if _shade_open() and _pond_cold <= 0:
		_sun += delta
	else:
		_sun = 0.0
	var steaming := _sun >= LAYOUT.SUN_SECONDS
	var cool := (_spring_on() or _beam_cryo_roof) and not _beam_heat_roof
	if steaming and cool:
		_drip += delta
	else:
		_drip = 0.0
	var running := _drip >= LAYOUT.RUN_AFTER
	# Drops have run: C1 is earned. Every save stops the beam and any action in progress (the world re-checks what
	# may be done), so the save waits until no beam is held and no action runs.
	if running and not _state.dropped:
		_drop_due = true
	if _drop_due and not _state.dropped and not _busy():
		_change_to({}, {"dropped": true})
	if _state.dropped:
		_drop_due = false
	# Only the spring keeps the glass cool for long enough: Cryo alone makes drops while it is held.
	if running and _spring_on():
		_run += delta
	else:
		_run = 0.0
	if running and not _spring_on():
		_held_cryo += delta
		if _held_cryo >= HELD_SAY:
			_say_once(WHILE_HELD)
	else:
		_held_cryo = 0.0
	# A setting with one part missing: after a while Reed asks which part must be warm and which cool.
	var wrong := ""
	if steaming and not cool:
		wrong = "sun"
	elif _spring_on() and not _shade_open():
		wrong = "cold"
	if wrong.is_empty():
		_wrong = 0.0
	else:
		_wrong += delta
		if _wrong >= LAYOUT.WRONG_AFTER and _wrong_said != wrong:
			_wrong_said = wrong
			_think(ONE_PART)
	if _run >= LAYOUT.RETURN_AFTER:
		_solve()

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

## Cryo on the pond makes it cold; Cryo on the glass cools it while held; Thermal on the glass warms it (the drops stop);
## Thermal on the pond does nothing more than the sun.
func _watch_device(_delta: float) -> void:
	_beam_cryo_roof = false
	_beam_heat_roof = false
	var emitter: Node = world.input_adapter.emitter
	if not is_instance_valid(emitter) or not emitter.held or not emitter.available():
		if _device_said != WHILE_HELD:
			_device_said = ""
		return
	if _state.solved:
		return
	var mode: String = store.selected_device_mode()
	var pond := _off_beam(LAYOUT.STILL + AIM.pond, 120.0)
	var roof := _off_beam(LAYOUT.STILL + AIM.roof, 130.0)
	var line := ""
	if minf(pond, roof) > 16.0:
		return
	if pond <= roof:
		if mode == "cryo":
			_pond_cold = LAYOUT.POND_COLD
			line = POND_SUN
		elif mode == "thermal":
			line = SUN_ALREADY
	else:
		if mode == "cryo":
			_beam_cryo_roof = true
		elif mode == "thermal":
			_beam_heat_roof = true
			line = WARM_GLASS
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
	if _phase(was, "still/shade") != _phase(state, "still/shade") \
			or _phase(was, "still/spring") != _phase(state, "still/spring"):
		_sound("interact")
	if not was.dropped and state.dropped:
		_sound("collect")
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
		return world.recover_world_checkpoint(world.access)
	world.input_adapter.stop_all("still_fall", true)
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

## Asked once, by Reed, with the first touch of the shade or the tap.
func _open_prediction_later() -> void:
	_question_attempt = _attempt
	(func():
		if active() and not _state.predicted and world.input_adapter.modal.is_empty(): open_prediction()).call_deferred()

## Asks the level's "what will happen?" question before the puzzle starts.
func open_prediction() -> bool:
	_question_attempt = _attempt
	world.input_adapter.stop_all("still_prediction", true)
	world.input_adapter._begin_modal("stream_prediction")
	world.panels.open_panel(
		"guides.library",
		{
			"title": "Predict",
			"body": PREDICTION,
			"speaker": "professor_z2",
			"search": false,
			"rows": [],
			"actions": [
				{"id": "stream_predict_pond", "label": "Warm pond, cool roof", "enabled": true},
				{"id": "stream_predict_roof", "label": "Warm roof, cool pond", "enabled": true},
				{"id": "stream_predict_both", "label": "Both warm", "enabled": true}
			]
		}
	)
	return true

func _question_intent(_panel: String, id: String, payload: Dictionary) -> void:
	if payload.get("view_revision") != world.panels.revision or not active() \
			or _question_attempt != _attempt or not world._focused or world._suspended or world.dead:
		return
	if world.input_adapter.modal != "stream_prediction" or not PREDICTIONS.has(id):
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
	_sun = 0.0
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

## A beam held or an action in progress: a save now would stop it.
func _busy() -> bool:
	var emitter: Node = world.input_adapter.emitter
	return (is_instance_valid(emitter) and emitter.held) or world.player.action_elapsed >= 0

## The bed's ground has changed under the explorer. Nobody can walk into the dry bed (its rails stop them), but at the
## bank's edge part of their footing may have been the dry bed: as the water comes back they step to the nearest open
## ground on the bank, or out at C1. No fall, no death: the water came to them.
func _keep_footing() -> void:
	var here: Vector2 = world.player.position
	if world.player.jump_elapsed >= 0 or world.dead:
		return
	if world.geometry.standable(here, false, false) and not works.in_wet_bed(here):
		return
	for reach in [6.0, 12.0, 18.0, 24.0, 32.0]:
		for k in 16:
			var at: Vector2 = here + Vector2.from_angle(TAU * k / 16.0) * reach
			if world.geometry.standable(at, false, false) and not works.in_wet_bed(at):
				world.player.position = at
				world.player.cancel_motion()
				world.player.reset_physics_interpolation()
				return
	world.activate(REGION, world.checkpoint_anchor(REGION, "C1"))
