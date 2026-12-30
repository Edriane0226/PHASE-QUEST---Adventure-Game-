class_name DryingOrchardWorld
extends "res://Scripts/World/Learning/subregion_adapter.gd"
## Z2L2 Drying Orchard. The harvest gate is stuck: the windmill turns, but its belt lies soaking in the trough, and a
## wet belt slips. Finn tried to dry the spare belt on a fire and burned it ("Faster is better?"). Hang the wet belt on
## a clothes line: on the sunny, windy crest it dries in 6 s, in the still, sunny hollow in 20 s, in the windy shade in
## 30 s. It has 10 s on the lines (orchard_layout.gd TIME_LIMIT). A belt still damp after that goes stiff: it must be
## soaked soft in the trough, which starts the time again. Moving it to another line does not. Fit the dry belt to the
## windmill's pulley: it grips, the gate opens, the exit is just past it.
## Saved: orchard/belt (wet, damp, dry, and the item belt: where it is), orchard/windmill, orchard/gate, predicted,
## solved, hung (seconds on the lines since the last soak), stiff, deaths. Record orchard_version 2. The ground and its pictures are orchard_works.gd's.

const PARTS = preload("res://Scripts/World/Zone2/DryingOrchard/orchard_assembly.gd")
const WORKS = preload("res://Scripts/World/Zone2/DryingOrchard/orchard_works.gd")
const LAYOUT = preload("res://Scripts/World/Zone2/DryingOrchard/orchard_layout.gd")

const REGION := "Z2L2"
const ZONE := "vaporization_and_condensation"
const RECORD := "orchard_version"
const VERSION := 2
const CHECKPOINTS := ["C0", "C1", "C2"]
const ITEM := PARTS.ITEM
const NOTE_SECONDS := 4.0

## Cryo on the wet belt: it stays frozen this long, then thaws back to wet.
const FROST_SECONDS := 3.0

## The explorer's thought at each stage: the next question, never the answer.
const THOUGHTS := {
	"take": "The windmill turns, but its belt is soaking in the trough.",
	"hang": "A wet belt slips. Where will it dry fastest?",
	"drying": "Watch the belt. Is it drying quickly here?",
	"fit": "The belt is dry. Fit it to the windmill's pulley.",
	"slipping": "It slips. It is still wet.",
	"stiff": "The belt went stiff. It needs to soak in the trough again.",
	"through": "The gate is open. Is Pip among the apple trees?",
}

## Free help in three steps: a nudge, then the principle, then the lesson's full steps.
const NUDGES := {
	"take": "Wet things dry when their water evaporates. Take the belt out of the trough.",
	"hang": "Wet things dry when their water evaporates. What makes that happen faster?",
	"drying": "It is drying. Wait and watch, or try a place with both sun and wind.",
	"fit": "A dry belt grips. Take it to the pulley at the windmill's foot.",
	"slipping": "It's still wet. A wet belt slips. Hang it up to dry first.",
	"stiff": "The belt dried too slowly and went stiff. Soak it in the trough until it's soft, then try a different line.",
	"through": "Go through the harvest gate and look for Pip among the apple trees.",
}
const PRINCIPLE := "Warmth gives the water in the belt enough heat to evaporate. Moving air carries the vapor away, so more water can follow. Look for a place with both sun and wind."
const WET := "Reed: \"It's still wet. A wet belt slips.\""
const JUST := "Reed: \"Just in time! The sun and wind together did most of the drying.\""

## Time is up: why this line was too slow.
const TOO_SLOW := {
	"line_shade": "Reed: \"Time's up! Without sun, the water gets too little heat. The belt is stiff now, so soak it again.\"",
	"line_still": "Reed: \"Time's up! Without wind, the vapor stays around the belt. The belt is stiff now, so soak it again.\"",
	"line_crest": "Reed: \"Time's up! The slower line used most of the time. The belt is stiff now, so soak it again.\"",
}
const STIFF := "Reed: \"The belt is too stiff to bend. Soak it in the trough first.\""
const FAST := "Reed: \"Dry already. Sun to warm it, wind to carry the vapor away.\""
const SCORCH := "Reed: \"Too much heat burns cloth, like Finn's belt. Sun and wind are enough.\""
const FROZEN := "Reed: \"Now the water in it is ice. A frozen belt won't grip either.\""
const NOTHING_TO_FREEZE := "The belt is dry. There is no water in it to freeze."
const PREDICTION := "Where will the belt dry fastest: in the shade with wind, in the sun with no wind, or in the sun with wind? It has 10 seconds on the lines before it goes stiff."
const PREDICTIONS := {
	"orchard_predict_shade": "Shade and wind. Hang it there, and watch how fast it dries.",
	"orchard_predict_still": "Sun and no wind. Hang it there, and watch how fast it dries.",
	"orchard_predict_crest": "Sun and wind. Hang it there, and watch how fast it dries.",
}
const OWNER_SPOT := {PARTS.IN_TROUGH: "trough", PARTS.ON_PULLEY: "pulley", "installed:orchard/line_crest": "line_crest",
	"installed:orchard/line_still": "line_still", "installed:orchard/line_shade": "line_shade", "player": "player"}
const SPOT_OWNER := {"trough": PARTS.IN_TROUGH, "pulley": PARTS.ON_PULLEY, "line_crest": "installed:orchard/line_crest",
	"line_still": "installed:orchard/line_still", "line_shade": "installed:orchard/line_shade"}
const STAGE_DRY := {"wet": 0.0, "damp": LAYOUT.DAMP, "dry": 1.0}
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
var _wind_voice: AudioStreamPlayer2D

## Live effects, never saved.
var _dry := 0.0

## Seconds on the lines since the last soak. Saved with every change of the belt.
var _hung := 0.0
var _dry_attempt := ""
var _frost := 0.0
var _hung_on := ""

func bind_orchard(host: Node2D) -> bool:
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
	bind_professor_help(points.professor, "vaporization")
	works = WORKS.new()
	works.name = "OrchardWorks"
	add_child(works)
	works.install(host, owner)
	chunk.checkpoint_provider = self
	for key in [
		"orchard/trough", "orchard/belt", "orchard/line_crest", "orchard/line_still", "orchard/line_shade",
		"orchard/windmill", "orchard/gate"
	]:
		var artwork = component(key).visuals.get_node_or_null("Artwork")
		if artwork:
			artwork.visible = false
	for id in LAYOUT.STANDS:
		points[id] = LAYOUT.STANDS[id]
		_marker(id, points[id])
	# The old orchard's three courts are hidden reservations now: their art and their footprints go.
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
	_wind_voice = _voice("wind")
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
	voice.name = "Orchard_" + kind
	if audio and audio.has_method("loop_stream"):
		voice.stream = audio.loop_stream(kind)
	voice.volume_db = -20.0
	voice.max_distance = 300.0
	voice.attenuation = 1.6
	add_child(voice)
	return voice

func _reduced() -> bool:
	return store != null and store.data.get("extras", {}).get("level1_reduced_effects", false)

# ---------------------------------------------------------------- saved state

## The state of a level nobody has touched yet: every part and item at its start.
func default_state() -> Dictionary:
	var state := super.default_state()
	state.merge({"predicted": false, "solved": false, "hung": 0.0, "stiff": false, "deaths": 0, "death_pending": false})
	return state

static func _spot(state: Dictionary) -> String:
	return OWNER_SPOT.get(state.get("items", {}).get(ITEM, PARTS.IN_TROUGH), "trough")

static func _phase(state: Dictionary, id: String) -> String:
	return str(state.components["orchard/" + id].phase)

func _supported_state(raw: Variant) -> bool:
	# The record version is settled by _migrate before a saved state is read: an old record has other parts.
	if not super._supported_state(raw):
		return false
	for key in ["predicted", "solved", "death_pending"]:
		if not raw.get(key) is bool:
			return false
	if not raw.get("deaths") is int or raw.deaths < 0:
		return false
	if not raw.items.get(ITEM) in PARTS.OWNERS:
		return false
	var belt := _phase(raw, "belt")
	# Records from before the time limit have neither of these.
	var hung: Variant = raw.get("hung", 0.0)
	if not (hung is float or hung is int) or hung < 0 or not raw.get("stiff", false) is bool:
		return false
	# A stiff belt is still damp, and hangs on its line or is carried back to the trough.
	if raw.get("stiff", false) and (belt == "dry" or not (_spot(raw) in LAYOUT.LINES or _spot(raw) == "player")):
		return false
	# A belt in the trough is soaking wet.
	if _spot(raw) == "trough" and belt != "wet":
		return false
	# The gate open, the windmill driving and the solve belong together, and only to a dry belt on the pulley.
	var solved: bool = raw.solved
	if solved != (_phase(raw, "gate") == "open") or solved != (_phase(raw, "windmill") == "driving"):
		return false
	if solved and (_spot(raw) != "pulley" or belt != "dry"):
		return false
	if not solved and _spot(raw) == "pulley" and belt == "dry":
		return false
	return true

## A save from the old orchard (rack, shutter, fan, boiler, turbine, cloth, wheel) starts this level again at its entry,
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
	# A finished level loads solved: the dry belt on the pulley, the windmill driving, the gate open.
	if store.is_level_complete(ZONE, 2):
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
	state.items[ITEM] = PARTS.ON_PULLEY
	var c: Dictionary = state.components
	c["orchard/belt"].phase = "dry"
	c["orchard/windmill"].phase = "driving"
	c["orchard/gate"].phase = "open"
	state.predicted = true
	state.solved = true
	return state

## The run's saved state with this level's part replaced by next (or by the current one). It is a copy.
func snapshot(next: Dictionary = {}) -> Dictionary:
	var value: Dictionary = _state if next.is_empty() else next
	var result := super.snapshot(value)
	result[RECORD] = VERSION
	var earned: Array = ["C0"]
	if _spot(value) in LAYOUT.LINES or _phase(value, "belt") != "wet" or value.solved:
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
	var belt := _phase(_state, "belt")
	if _stiff():
		return "stiff"
	if spot == "trough":
		return "take"
	if spot == "pulley":
		return "slipping"
	if belt == "dry":
		return "fit"
	if spot in LAYOUT.LINES:
		return "drying"
	return "hang"

# ---------------------------------------------------------------- the belt and the gate

## A dry belt on the pulley: it grips, the windmill drives the winch, the gate opens.
func _solve(next: Dictionary) -> bool:
	next.components["orchard/windmill"].phase = "driving"
	next.components["orchard/gate"].phase = "open"
	next.solved = true
	var events: Array = _events([{"id": "four_changes", "event": "observe-evaporation", "members": ["evaporation"]},
		{"id": "surface_escape", "members": []}], "belt")
	var successes: Array = [
		{
			"puzzle": "orchard_belt_drying",
			"type": "evaporate_drying",
			"topic": "vaporization",
			"object": "orchard_belt"
		}
	]
	return _commit(next, successes, events)

func _dry_to(phase: String) -> bool:
	var next := _state.duplicate(true)
	next.components["orchard/belt"].phase = phase
	next.hung = _hung
	return _commit(next)

## Whether the belt dried too slowly and must be soaked again.
func _stiff() -> bool:
	return _state.get("stiff", false)

## Time is up on this line: the belt goes stiff and the try has failed.
func _fail(spot: String) -> void:
	var next := _state.duplicate(true)
	next.stiff = true
	next.hung = _hung
	if _commit(next):
		_think(TOO_SLOW[spot])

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
		"trough", "line_crest", "line_still", "line_shade":
			return not _state.solved and _frost <= 0 and (carrying or _spot(_state) == id)
		"pulley":
			return not _state.solved and (carrying or _spot(_state) == "pulley")
		"exit":
			return _state.solved and not carrying
	return false

func _caption(id: String) -> String:
	var carrying := _carrying()
	match id:
		"trough":
			if _stiff():
				return "Soak the belt again"
			return "Drop the belt in the trough" if carrying else "Take the wet belt"
		"line_crest", "line_still", "line_shade":
			return "Hang the belt on the line" if carrying else "Take the belt down"
		"pulley":
			return "Fit the belt to the pulley" if carrying else "Take the belt off"
		"exit":
			return "Go through the harvest gate"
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

## The thing that glows for an action: its picture, not the place where the explorer stands.
func _object_of(id: String) -> Node2D:
	if not is_instance_valid(works):
		return null
	return works.anchors.get({"pulley": "wheels", "exit": "gate"}.get(id, id))

## Does the action and saves it. The permission is checked again first. False when nothing happened.
func commit_action(id: String) -> bool:
	if not action_allowed(id):
		return false
	if id == "exit":
		return finish()
	world.input_adapter.stop_all("orchard_action", true)
	var attempt: String = _attempt
	var contact := func():
		_at_contact = true
		if attempt == _attempt and action_allowed(id):
			_use(id)
		_at_contact = false
	return world.player.perform_action("operate", contact, .5)

## The belt up, or down where the explorer stands. In the trough it soaks again; on the pulley it grips only if dry.
func _use(id: String) -> bool:
	var next := _state.duplicate(true)
	next.hung = _hung
	var lifting: bool = next.items[ITEM] != "player"
	if not lifting and _stiff() and id != "trough":
		_think(STIFF)
		return false
	if lifting:
		next.items[ITEM] = "player"
		var was := _spot(_state)
		if not _commit(next):
			return false
		if was == "trough" and not _state.predicted:
			_open_prediction_later()
		return true
	next.items[ITEM] = SPOT_OWNER[id]
	if id == "trough":
		next.components["orchard/belt"].phase = "wet"
		next.stiff = false
		next.hung = 0.0
		if not _commit(next):
			return false
		_dry = 0.0
		_hung = 0.0
		return true
	if id == "pulley":
		if _phase(next, "belt") == "dry":
			return _solve(next)
		if not _commit(next):
			return false
		_think(WET)
		_sound("warning")
		return true
	if not _commit(next):
		return false
	_hung_on = id
	_dry = maxf(_dry, STAGE_DRY[_phase(_state, "belt")])
	return true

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
	if topic != "vaporization" or _state.is_empty() or content.get("paragraphs", []).size() < 2 or _help_opened <= 1:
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
	var belt := _phase(state, "belt")
	var spot := _spot(state)
	var mill := _phase(state, "windmill")
	if spot == "pulley" and not state.get("solved", false):
		mill = "slipping"
	var drying: float = _dry if source == null else STAGE_DRY.get(belt, 0.0)
	return {
		"belt": "frost" if _frost > 0 and source == null else belt,
		"belt_at": spot,
		"drying": drying,
		"stiff": state.get("stiff", false),
		"left": LAYOUT.TIME_LIMIT - _hung if source == null and spot in LAYOUT.LINES and belt != "dry" and not _stiff() else -1.0,
		"windmill": mill,
		"gate": _phase(state, "gate")
	}

## Called when levels open or close: binds the save if the explorer is here, else shows the level from afar.
func sync_world_permissions() -> void:
	if world.active_chunk() == chunk:
		refresh_binding()
		if active() and not _state.is_empty():
			return
	# Seen from elsewhere: a finished orchard has its belt on the pulley and its gate open; any other shows its saved
	# state or the start.
	if not is_instance_valid(works):
		return
	var view: Dictionary
	if store.is_level_complete(ZONE, 2):
		view = _view(solved_state())
	else:
		var saved: Variant = store.world_record().get("attempts", {}).get(REGION, {}).get("attempt", {}).get("state", {}).get(STATE_KEY, {})
		view = _view(saved if saved is Dictionary and _supported_state(saved) else default_state())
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
	var spot := _spot(_state)
	if _stiff():
		var down := spot == "player"
		chunk.quests = [
			{"at": points.get(spot, points.trough), "text": "Take the belt down", "state": "done" if down else "active"},
			{"at": points.trough, "text": "Soak the belt again", "state": "active"},
		]
		chunk.tutorial = THOUGHTS.stiff
		return
	chunk.quests = [
		{
			"at": points.trough,
			"text": "Take the wet belt",
			"state": "done" if spot != "trough" or _state.solved else "active"
		},
		{
			"at": (points.line_crest + points.line_still + points.line_shade) / 3.0,
			"area": true,
			"text": "Dry the belt",
			"state": "done" if _phase(_state, "belt") == "dry" or _state.solved else "active"
		},
		{
			"at": points.get(spot, points.pulley),
			"text": "Fit it to the windmill",
			"state": "done" if _state.solved else "active"
		},
		{"at": points.exit, "text": "Find Pip", "state": "active"},
	]
	chunk.tutorial = THOUGHTS[_stage()]

## The belt in the explorer's hands is its own pixel picture (wet, damp or dry), not the kit sprite.
func _pixel_hands() -> void:
	if not is_instance_valid(_held):
		return
	var stage := _phase(_state, "belt")
	if _held.get_meta("pixel", "") == stage:
		return
	var texture: Texture2D = WORKS.carried_texture(stage)
	if texture == null:
		return
	_held.texture = texture
	_held.scale = Vector2.ONE
	_held.set_meta("pixel", stage)
	# Held at its world size, by its foot.
	_held.set_meta("carry_grip", WORKS.BELT_PIVOT - WORKS.HELD.get_center())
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
	_sound_loops()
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
	# Nobody can be left behind the shut gate, for example by a save from before the fence stood there.
	if works.gate_shut() and LAYOUT.in_field(world.player.position):
		world.activate(REGION, world.checkpoint_anchor(REGION, "C2"))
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
	_tick(delta)
	auto_finish(_completion_ready(_state), delta)
	present()
	_watch_device(delta)

## The things that happen by themselves: the belt drying on its line, the frost thawing.
func _tick(delta: float) -> void:
	var belt := _phase(_state, "belt")
	if _dry_attempt != _attempt:
		_dry_attempt = _attempt
		_dry = STAGE_DRY.get(belt, 0.0)
		_hung = float(_state.get("hung", 0.0))
		_frost = 0.0
		_hung_on = ""
	_dry = maxf(_dry, STAGE_DRY.get(belt, 0.0))
	if _frost > 0:
		_frost -= delta
		if _frost <= 0:
			_frost = 0.0
			# All its water is back, so the time starts again. A stiff belt stays stiff.
			_hung = 0.0
			if belt != "wet":
				_dry_to("wet")
			_dry = 0.0
			present()
		return
	var spot := _spot(_state)
	if _state.solved or not spot in LAYOUT.LINES or belt == "dry" or _stiff():
		return
	_hung += delta
	_dry = minf(1.0, _dry + delta / float(LAYOUT.DRY_SECONDS[spot]))
	if belt == "wet" and _dry >= LAYOUT.DAMP:
		_dry_to("damp")
	elif _dry >= 1.0 and _dry_to("dry"):
		# Dry: on the crest Reed says why it was so quick. Elsewhere the crest had already done most of it.
		_think(FAST if spot == "line_crest" else JUST)
	elif _hung >= LAYOUT.TIME_LIMIT and _phase(_state, "belt") != "dry":
		_fail(spot)

## Is the beam, from where the explorer stands, on this place?
func _aimed_at(at: Vector2, reach: float, width: float) -> bool:
	var emitter: Node = world.input_adapter.emitter
	var here: Vector2 = world.player.position
	if here.distance_to(at) > reach + width or emitter.facing.dot(at - here) <= 0:
		return false
	var end: Vector2 = here + emitter.facing.normalized() * reach
	return Geometry2D.get_closest_point_to_segment(at, here, end).distance_to(at) <= width

## Thermal on the belt is refused (Finn's scorched belt says why). Cryo on a hanging wet belt frosts it, and it
## thaws back to wet. Once per press.
func _watch_device(_delta: float) -> void:
	var emitter: Node = world.input_adapter.emitter
	if not is_instance_valid(emitter) or not emitter.held or not emitter.available():
		_device_said = ""
		return
	var mode: String = store.selected_device_mode()
	var spot := _spot(_state)
	if spot == "player" or _state.solved:
		return
	var at: Vector2 = LAYOUT.PLACES.wheels if spot == "pulley" else LAYOUT.PLACES[spot]
	if not _aimed_at(at, 105.0, 26.0):
		return
	var line := ""
	if mode == "thermal":
		line = SCORCH
	elif mode == "cryo":
		if _phase(_state, "belt") == "dry":
			line = NOTHING_TO_FREEZE
		elif spot in LAYOUT.LINES:
			if _frost <= 0:
				_sound("warning")
			_frost = FROST_SECONDS
			line = FROZEN
		else:
			line = FROZEN
	if line.is_empty() or line == _device_said:
		return
	_device_said = line
	_think(line)

func _sound_loops() -> void:
	var audio: Node = world.get_node_or_null("/root/GameAudio") if is_instance_valid(world) else null
	var allowed: bool = audio != null and audio.has_method("loops_allowed") and audio.loops_allowed() and active() and not _state.is_empty()
	if is_instance_valid(_wind_voice):
		_wind_voice.global_position = chunk.to_global(LAYOUT.PLACES.line_crest - chunk.ground_origin)
		if _wind_voice.stream != null:
			if allowed and not _wind_voice.playing:
				_wind_voice.play()
			elif not allowed and _wind_voice.playing:
				_wind_voice.stop()

## One sound for each change of the saved state, heard once when it happens. A load only remembers the state.
func _sound_changes(state: Dictionary) -> void:
	var was: Dictionary = _heard
	_heard = state.duplicate(true)
	if was.is_empty() or _attempt != _heard_attempt:
		_heard_attempt = _attempt
		return
	if was.items.get(ITEM) != state.items.get(ITEM):
		_sound("interact")
	if _phase(was, "belt") != _phase(state, "belt") and _phase(state, "belt") == "dry":
		_sound("collect")
	if not was.solved and state.solved:
		_sound("rotate")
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
	world.input_adapter.stop_all("orchard_fall", true)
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

## Asked once, by Reed, on first lifting the wet belt out of the trough.
func _open_prediction_later() -> void:
	(func():
		if active() and not _state.predicted and world.input_adapter.modal.is_empty(): open_prediction()).call_deferred()

## Asks the level's "what will happen?" question before the puzzle starts.
func open_prediction() -> bool:
	_question_attempt = _attempt
	world.input_adapter._begin_modal("orchard_prediction")
	world.panels.open_panel(
		"guides.library",
		{
			"title": "Predict",
			"body": PREDICTION,
			"speaker": "professor_z2",
			"search": false,
			"rows": [],
			"actions": [
				{"id": "orchard_predict_shade", "label": "Shade with wind", "enabled": true},
				{"id": "orchard_predict_still", "label": "Sun, no wind", "enabled": true},
				{"id": "orchard_predict_crest", "label": "Sun with wind", "enabled": true}
			]
		}
	)
	return true

func _question_intent(_panel: String, id: String, payload: Dictionary) -> void:
	if payload.get("view_revision") != world.panels.revision or not active() \
			or _question_attempt != _attempt or not world._focused or world._suspended or world.dead:
		return
	if world.input_adapter.modal != "orchard_prediction" or not PREDICTIONS.has(id):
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
