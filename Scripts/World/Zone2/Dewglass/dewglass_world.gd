class_name DewglassWorld
extends "res://Scripts/World/Learning/subregion_adapter.gd"
## Z2L3 Dewglass Greenhouse. Reed's plants sit in warm, damp air over a steaming pond, and never get a drop. Cool the
## greenhouse window with Cryo until its thermometer reaches the blue band: a mist forms (Finn's handprint shows in it),
## then drops, which run down into the gutter and fill the watering can under its spout. Carry the full can to the plant
## bed and pour: the plants open. The drops on the glass run together and the biggest one blinks: Pip is back. The wrong
## try is next door: the drying shed's window, in the stove fan's hot dry air, goes cold and grows no drops. Saved:
## greenhouse/pane (warm, cool, drops), greenhouse/can (empty, half, full, and the item can: where it is),
## greenhouse/bed (dry, watered), predicted, misted, dewed, solved, deaths. Record dewglass_version 2. The ground and
## its pictures are greenhouse_works.gd's.

const PARTS = preload("res://Scripts/World/Zone2/Dewglass/greenhouse_assembly.gd")
const WORKS = preload("res://Scripts/World/Zone2/Dewglass/greenhouse_works.gd")
const LAYOUT = preload("res://Scripts/World/Zone2/Dewglass/greenhouse_layout.gd")

const REGION := "Z2L3"
const ZONE := "vaporization_and_condensation"
const RECORD := "dewglass_version"
const VERSION := 2
const CHECKPOINTS := ["C0", "C1", "C2"]
const ITEM := PARTS.ITEM
const NOTE_SECONDS := 4.0

## The shed's window stays cold this long after the beam leaves it.
const SHED_COLD := 8.0

## After the solve the window shows the drop that blinks for this long.
const PIP_SECONDS := 4.0
const FILL_OF := {"empty": 0.0, "half": LAYOUT.HALF, "full": 1.0}

## The explorer's thought at each stage: the next question, never the answer.
const THOUGHTS := {
	"cool": "Warm, damp air, but the plants are dry. The window has a thermometer.",
	"wait": "The window is cool. Watch the glass.",
	"lift": "The can is full.",
	"pour": "Pour it on the plants.",
	"through": "The plants are watered. The way on is round the pond.",
}

## Free help in three steps: a nudge, then the principle, then the lesson's full steps.
const NUDGES := {
	"cool": "The air holds water vapor, a gas you can't see. Something cold might turn it back into drops. Try Cryo on the window.",
	"wait": "Keep the window cool, and watch where the drops go.",
	"lift": "The can under the spout is full. Carry it to the plant bed.",
	"pour": "Stand by the plant bed and pour.",
	"through": "Walk on to the exit, round the pond.",
}
const PRINCIPLE := "When water vapor in the air touches something cold, it gives up heat and turns back into liquid drops."
const COLD_ALONE := "Reed: \"Cold glass alone makes nothing. Where did the drops come from?\""
const COLD_ENOUGH := "Reed: \"That's cold enough. Any colder and the drops would freeze.\""
const WARM_BACK := "Reed: \"Warm glass makes the drops evaporate back into the air.\""
const ALREADY_WARM := "The window is warm already."
const JUST_WATER := "Reed: \"The plants just need the water.\""
const STILL_FILLING := "It's still filling."
const THERMOMETER := {
	"warm": "The thermometer reads warm, up in the red.",
	"cool": "The thermometer is down in the blue band: cool, but above freezing.",
	"drops": "The thermometer is down in the blue band: cool, but above freezing."
}
const FULL := "The can is full."

## Reed says it when the explorer first comes near the fence of the dried-out corn field and the plants are still dry: why nothing grows outside, and where the last seedlings went. Two lines, in turn.
const FIELD := [
	"Reed: \"This was my corn field. It dried out, because we've had no rain and the river is salt water.\"",
	"Reed: \"I dug up the last live seedlings and moved them into the greenhouse.\"",
]
const FIELD_REACH := 70.0
const FIELD_SECONDS := 6.0
const PREDICTION := "Where will the drops on the cold glass come from: from inside the glass, from the air, or from the Cryo beam?"
const PREDICTIONS := {
	"dew_predict_glass": "From inside the glass. Keep the beam on the window, and watch.",
	"dew_predict_air": "From the air. Keep the beam on the window, and watch.",
	"dew_predict_beam": "From the Cryo beam. Keep the beam on the window, and watch.",
}
const OWNER_SPOT := {PARTS.UNDER_SPOUT: "spout", PARTS.AT_BED: "bed", "player": "player"}
var points: Dictionary = {}
var markers: Dictionary = {}
var works: Node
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

## How many of the FIELD lines are said.
var _field_said := 0

## Live effects, never saved.
var _live_attempt := ""
var _cooling := 0.0
var _chill := 0.0
var _drip := 0.0
var _fill := 0.0
var _shed_cold := 0.0
var _pip := 0.0
var _beam_on_pane := false
var _held_cold := 0.0

func bind_dewglass(host: Node2D) -> bool:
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
	bind_professor_help(points.professor, "condensation")
	works = WORKS.new()
	works.name = "GreenhouseWorks"
	add_child(works)
	works.install(host, owner)
	chunk.checkpoint_provider = self
	for key in ["greenhouse/pane", "greenhouse/spout", "greenhouse/can", "greenhouse/bed", "shed/pane"]:
		var artwork = component(key).visuals.get_node_or_null("Artwork")
		if artwork:
			artwork.visible = false
	for id in LAYOUT.STANDS:
		points[id] = LAYOUT.STANDS[id]
		_marker(id, points[id])
	# The old dewglass's three courts are hidden reservations now: their art and their footprints go.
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
		{"predicted": false, "misted": false, "dewed": false, "solved": false, "deaths": 0, "death_pending": false}
	)
	return state

static func _spot(state: Dictionary) -> String:
	return OWNER_SPOT.get(state.get("items", {}).get(ITEM, PARTS.UNDER_SPOUT), "spout")

static func _phase(state: Dictionary, id: String) -> String:
	return str(state.components["greenhouse/" + id].phase)

func _supported_state(raw: Variant) -> bool:
	# The record version is settled by _migrate before a saved state is read: an old record has other parts.
	if not super._supported_state(raw):
		return false
	for key in ["predicted", "misted", "dewed", "solved", "death_pending"]:
		if not raw.get(key) is bool:
			return false
	if not raw.get("deaths") is int or raw.deaths < 0:
		return false
	if not raw.items.get(ITEM) in PARTS.OWNERS:
		return false
	var spot := _spot(raw)
	var can := _phase(raw, "can")
	var solved: bool = raw.solved
	# The plants are watered, the can stands empty by the bed, and the level is solved: all together or none.
	if solved != (_phase(raw, "bed") == "watered") or solved != (spot == "bed"):
		return false
	if solved and can != "empty":
		return false
	# Only a full can is lifted.
	if spot == "player" and can != "full":
		return false
	var pane := _phase(raw, "pane")
	if pane != "warm" and not raw.misted:
		return false
	if pane == "drops" and not raw.dewed:
		return false
	# Water in the can came from the drops.
	if can != "empty" and not raw.dewed:
		return false
	return true

## A save from the old dewglass (feed, gutter, elbow, tank, cartridge, jacket) starts this level again at its entry,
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
	# A finished level loads solved: the plants watered, the can by the bed.
	if store.is_level_complete(ZONE, 3):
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
	state.items[ITEM] = PARTS.AT_BED
	state.components["greenhouse/bed"].phase = "watered"
	state.predicted = true
	state.misted = true
	state.dewed = true
	state.solved = true
	return state

## The run's saved state with this level's part replaced by next (or by the current one). It is a copy.
func snapshot(next: Dictionary = {}) -> Dictionary:
	var value: Dictionary = _state if next.is_empty() else next
	var result := super.snapshot(value)
	result[RECORD] = VERSION
	var earned: Array = ["C0"]
	if value.dewed or value.solved:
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
	if _state.solved:
		return "through"
	var spot := _spot(_state)
	if spot == "player":
		return "pour"
	if _phase(_state, "can") == "full":
		return "lift"
	if _phase(_state, "pane") != "warm":
		return "wait"
	return "cool"

# ---------------------------------------------------------------- the window, the can and the plants

func _change_to(phases: Dictionary, flags := {}) -> bool:
	var next := _state.duplicate(true)
	for id in phases:
		next.components["greenhouse/" + id].phase = phases[id]
	next.merge(flags, true)
	return _commit(next)

## The full can poured on the bed: the plants open. The can stays by the bed, empty.
func _solve(next: Dictionary) -> bool:
	next.items[ITEM] = PARTS.AT_BED
	next.components["greenhouse/can"].phase = "empty"
	next.components["greenhouse/bed"].phase = "watered"
	next.solved = true
	var events: Array = _events([{"id": "four_changes", "event": "observe-condensation", "members": ["condensation"]},
		{"id": "dew_detective", "members": []}], "bed")
	var successes: Array = [
		{
			"puzzle": "greenhouse_window",
			"type": "condense_collect",
			"topic": "condensation",
			"object": "greenhouse_pane"
		}
	]
	# Set first: the commit draws the new state, and the scene that follows may hold the level still.
	_pip = PIP_SECONDS
	if _commit(next, successes, events):
		return true
	_pip = 0.0
	return false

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

func _carrying() -> bool:
	return not _state.is_empty() and _state.items[ITEM] == "player"

## Whether the explorer can do this action now: in reach, hands free, and the level's own conditions met.
func action_allowed(id: String) -> bool:
	# _near first (it tests the distance early); both only read and both must pass, so the answer is the same.
	if not _near(id) or not _can_write():
		return false
	var carrying := _carrying()
	if not carrying and world.player.carrying:
		return false
	match id:
		"pane":
			return not _state.solved and not carrying
		"can":
			return not _state.solved and (carrying or _spot(_state) == "spout")
		"bed":
			return not _state.solved and carrying
		"exit":
			return _state.solved and not carrying
	return false

func _caption(id: String) -> String:
	match id:
		"pane":
			return "Read the thermometer"
		"can":
			return "Put the can back" if _carrying() else "Lift the watering can"
		"bed":
			return "Pour the water on the plants"
		"exit":
			return "Go on to the stream"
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
	if markers.has(chosen):
		markers[chosen].set_meta("glow_on", _object_of(chosen))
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

## What glows: the thing itself, or the slab under the spout while its can is in the explorer's hands.
func _object_of(id: String) -> Node2D:
	if not is_instance_valid(works):
		return null
	return works.anchors.get("gutter" if id == "can" and _carrying() else id)

## Does the action and saves it. The permission is checked again first. False when nothing happened.
func commit_action(id: String) -> bool:
	if not action_allowed(id):
		return false
	if id == "exit":
		return finish()
	world.input_adapter.stop_all("greenhouse_action", true)
	var attempt: String = _attempt
	var contact := func():
		_at_contact = true
		if attempt == _attempt and action_allowed(id):
			_use(id)
		_at_contact = false
	return world.player.perform_action("operate", contact, .5)

## The can up when full, back under the spout, or poured on the bed.
func _use(id: String) -> bool:
	var next := _state.duplicate(true)
	if id == "pane":
		_think(THERMOMETER[_phase(_state, "pane")])
		return true
	if id == "bed":
		return _solve(next)
	if _carrying():
		next.items[ITEM] = PARTS.UNDER_SPOUT
		return _commit(next)
	if _phase(_state, "can") != "full":
		_think(STILL_FILLING)
		return false
	next.items[ITEM] = "player"
	return _commit(next)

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
	if topic != "condensation" or _state.is_empty() or content.get("paragraphs", []).size() < 2 or _help_opened <= 1:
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
	var pane := _phase(state, "pane")
	var live := source == null
	if live and pane == "drops" and _chill > 0:
		pane = "running"
	if live and _pip > 0:
		pane = "pip"
	return {
		"pane": pane,
		"can": _phase(state, "can"),
		"can_at": _spot(state),
		"bed": _phase(state, "bed"),
		"shed": "cold" if live and _shed_cold > 0 else "warm",
		"in_shed": live and _in_shed(),
		"fill": _fill if live else FILL_OF.get(_phase(state, "can"), 0.0)
	}

## The explorer is in the shed (the old workroom): its roof is cut away.
func _in_shed() -> bool:
	var cutaway: Variant = world.get("room_cutaway")
	return cutaway != null and str(cutaway.get("occupied_id")) == LAYOUT.SHED_ROOM

## Called when levels open or close: binds the save if the explorer is here, else shows the level from afar.
func sync_world_permissions() -> void:
	if world.active_chunk() == chunk:
		refresh_binding()
		if active() and not _state.is_empty():
			return
	# Seen from elsewhere: a finished greenhouse has its plants watered; any other shows its saved state or the start.
	if not is_instance_valid(works):
		return
	var view: Dictionary
	if store.is_level_complete(ZONE, 3):
		view = _view(solved_state())
	else:
		var saved: Variant = store.world_record().get("attempts", {}).get(REGION, {}).get("attempt", {}).get("state", {}).get(STATE_KEY, {})
		view = _view(saved if saved is Dictionary and _supported_state(saved) else default_state())
	view.pane = "warm"
	view.instant = true
	works.present(view)

## Draws the level as its saved state says: things, ground and words. It changes no progress.
func present() -> void:
	if _state.is_empty():
		return
	_sound_changes(_state)
	super.present()
	_pixel_hands()
	if is_instance_valid(works):
		works.still = _reduced()
		works.present(_view())
	var can := _phase(_state, "can")
	chunk.quests = [
		{"at": points.pane, "text": "Cool the window", "state": "done" if _state.dewed or _state.solved else "active"},
		{
			"at": points.can,
			"area": true,
			"text": "Fill the watering can",
			"state": "done" if can == "full" or _carrying() or _state.solved else "active"
		},
		{
			"at": points.bed if _carrying() else points.can,
			"text": "Water the plants",
			"state": "done" if _state.solved else "active"
		},
		{"at": points.exit, "text": "Find Pip", "state": "done" if _state.solved else "active"},
	]
	chunk.tutorial = THOUGHTS[_stage()]

## The can in the explorer's hands is its own pixel picture, not the kit sprite.
func _pixel_hands() -> void:
	if not is_instance_valid(_held):
		return
	var fill := _phase(_state, "can")
	if _held.get_meta("pixel", "") == fill:
		return
	var texture: Texture2D = WORKS.carried_texture(fill)
	if texture == null:
		return
	_held.texture = texture
	_held.scale = Vector2.ONE
	_held.set_meta("pixel", fill)
	# Held overhead at its world size, by its foot.
	_held.set_meta("carry_grip", WORKS.CAN_PIVOT - WORKS.HELD.get_center())
	world.player._fit_carried_objects()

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
	_tell_field()
	auto_finish(_completion_ready(_state), delta)
	present()

## Why the field stands there, dead. Never over another line.
func _tell_field() -> void:
	if _field_said >= FIELD.size() or _state.solved or _note > 0 or not _later.is_empty() \
			or not world.input_adapter.feedback.is_empty():
		return
	var near := false
	var fence: PackedVector2Array = LAYOUT.field_solid()
	for k in fence.size():
		var side := Geometry2D.get_closest_point_to_segment(world.player.position, fence[k], fence[(k + 1) % fence.size()])
		near = near or world.player.position.distance_to(side) < FIELD_REACH
	# The second line follows the first, also if the explorer walks on.
	if near or _field_said > 0:
		_think(FIELD[_field_said])
		_note = FIELD_SECONDS
		_field_said += 1

## The things that happen by themselves: the window cooling and warming again, the mist turning to drops, the drops
## filling the can, the shed's window warming, the drop that blinks.
func _tick(delta: float) -> void:
	if _live_attempt != _attempt:
		_live_attempt = _attempt
		_cooling = 0.0
		_chill = 0.0
		_drip = 0.0
		_shed_cold = 0.0
		_pip = 0.0
		_fill = FILL_OF.get(_phase(_state, "can"), 0.0)
	_fill = maxf(_fill, FILL_OF.get(_phase(_state, "can"), 0.0))
	if _phase(_state, "can") == "empty" and _spot(_state) != "spout":
		_fill = 0.0
	_shed_cold = maxf(0.0, _shed_cold - delta)
	_pip = maxf(0.0, _pip - delta)
	if _state.solved:
		return
	var pane := _phase(_state, "pane")
	if _beam_on_pane:
		if pane == "warm":
			_cooling += delta
			if _cooling >= LAYOUT.COOL_SECONDS and _change_to({"pane": "cool"}, {"misted": true}):
				_chill = LAYOUT.STAY_COOL
				_drip = 0.0
			return
		_chill = LAYOUT.STAY_COOL
	else:
		_cooling = maxf(0.0, _cooling - delta * 0.5)
	if pane == "warm":
		return
	if pane == "cool":
		_drip += delta
		if _drip >= LAYOUT.DROPS_AFTER:
			_change_to({"pane": "drops"}, {"dewed": true})
	elif pane == "drops" and _spot(_state) == "spout" and _phase(_state, "can") != "full" and _chill > 0:
		_fill = minf(1.0, _fill + delta / LAYOUT.FILL_SECONDS)
		var can := _phase(_state, "can")
		if _fill >= 1.0 and _change_to({"can": "full"}):
			_think(FULL)
		elif _fill >= LAYOUT.HALF and can == "empty":
			_change_to({"can": "half"})
	if not _beam_on_pane:
		_chill -= delta
		if _chill <= 0:
			_chill = 0.0
			_change_to({"pane": "warm"})

## Is the beam, from where the explorer stands, on this place?
func _aimed_at(at: Vector2, reach: float, width: float) -> bool:
	var emitter: Node = world.input_adapter.emitter
	var here: Vector2 = world.player.position
	if here.distance_to(at) > reach + width or emitter.facing.dot(at - here) <= 0:
		return false
	var end: Vector2 = here + emitter.facing.normalized() * reach
	return Geometry2D.get_closest_point_to_segment(at, here, end).distance_to(at) <= width

## Cryo on the window cools it; on the shed's window it only makes cold glass. Thermal on the cool window warms the
## drops back off it. Either beam on the can or the plants does nothing.
func _watch_device(delta: float) -> void:
	_beam_on_pane = false
	var emitter: Node = world.input_adapter.emitter
	if not is_instance_valid(emitter) or not emitter.held or not emitter.available():
		_device_said = ""
		_held_cold = 0.0
		return
	if _state.solved:
		return
	var mode: String = store.selected_device_mode()
	var at: Dictionary = LAYOUT.PLACES
	var line := ""
	if _aimed_at(at.pane, 105.0, 32.0):
		var pane := _phase(_state, "pane")
		if mode == "cryo":
			_beam_on_pane = true
			if not _state.predicted and pane == "warm" and _question_attempt != _attempt:
				_open_prediction_later()
			if pane != "warm":
				_held_cold += delta
				if _held_cold > 1.5:
					line = COLD_ENOUGH
		elif mode == "thermal":
			if pane == "warm":
				line = ALREADY_WARM
			elif _change_to({"pane": "warm"}):
				_chill = 0.0
				_cooling = 0.0
				line = WARM_BACK
	elif _aimed_at(at.shed_pane, 105.0, 18.0):
		if mode == "cryo":
			_shed_cold = SHED_COLD
			line = COLD_ALONE
		elif mode == "thermal":
			_shed_cold = 0.0
	elif _aimed_at(at.can, 90.0, 14.0) or _aimed_at(at.bed, 90.0, 24.0) \
			or (_carrying() and mode in ["cryo", "thermal"]):
		if mode in ["cryo", "thermal"]:
			line = JUST_WATER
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
	if was.items.get(ITEM) != state.items.get(ITEM):
		_sound("interact")
	if _phase(was, "can") != _phase(state, "can") and _phase(state, "can") == "full":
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
	world.input_adapter.stop_all("greenhouse_fall", true)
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

## Asked once, by Reed, when the Cryo beam first touches the warm window.
func _open_prediction_later() -> void:
	_question_attempt = _attempt
	(func():
		if active() and not _state.predicted and world.input_adapter.modal.is_empty(): open_prediction()).call_deferred()

## Asks the level's "what will happen?" question before the puzzle starts.
func open_prediction() -> bool:
	_question_attempt = _attempt
	world.input_adapter.stop_all("greenhouse_prediction", true)
	world.input_adapter._begin_modal("dewglass_prediction")
	world.panels.open_panel(
		"guides.library",
		{
			"title": "Predict",
			"body": PREDICTION,
			"speaker": "professor_z2",
			"search": false,
			"rows": [],
			"actions": [
				{"id": "dew_predict_glass", "label": "From inside the glass", "enabled": true},
				{"id": "dew_predict_air", "label": "From the air", "enabled": true},
				{"id": "dew_predict_beam", "label": "From the Cryo beam", "enabled": true}
			]
		}
	)
	return true

func _question_intent(_panel: String, id: String, payload: Dictionary) -> void:
	if payload.get("view_revision") != world.panels.revision or not active() \
			or _question_attempt != _attempt or not world._focused or world._suspended or world.dead:
		return
	if world.input_adapter.modal != "dewglass_prediction" or not PREDICTIONS.has(id):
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
