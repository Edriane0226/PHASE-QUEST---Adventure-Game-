class_name SunlitLandingWorld
extends "res://Scripts/World/Learning/subregion_adapter.gd"
## Z2L1 Sunlit Landing. Pools vanish here by noon. The keeper of the landing is asleep, and only her whistle kettle
## wakes her. Pump the kettle full, carry it to the fire pit and light the fire with Thermal: the water heats, boils all
## through, and the steam blows the whistle. The keeper wakes and lowers her ramp; her door is the way on. The sunny
## basin by the arrival loses its water the slow way meanwhile (evaporation), and a full kettle on the sunny rock only
## shimmers. Saved: landing/kettle, landing/fire, landing/basin, landing/ramp (and the item kettle), predicted, solved,
## deaths. Record landing_version 2. The ground and its pictures are landing_works.gd's.

const PARTS = preload("res://Scripts/World/Zone2/SunlitLanding/landing_assembly.gd")
const WORKS = preload("res://Scripts/World/Zone2/SunlitLanding/landing_works.gd")
const LAYOUT = preload("res://Scripts/World/Zone2/SunlitLanding/landing_layout.gd")

const REGION := "Z2L1"
const ZONE := "vaporization_and_condensation"
const RECORD := "landing_version"
const VERSION := 2
const CHECKPOINTS := ["C0", "C1", "C2"]
const ITEM := PARTS.ITEM
const NOTE_SECONDS := 4.0

## Seconds of pumping before the water comes; seconds the splash lasts.
const PUMP_SECONDS := 2.0
const SPLASH_SECONDS := 1.0

## A full kettle on a burning fire: hot, then boiling, then the whistle. The level is solved when it whistles.
const WARM_SECONDS := 1.5
const BOIL_SECONDS := 3.0
const WHISTLE_SECONDS := 4.5

## The whistle keeps screaming this long after the solve; then the kettle only steams.
const SCREAM_SECONDS := 3.0

## Thermal held on the fire's wood this long lights it, from up to this far away.
const LIGHT_SECONDS := 1.0
const REACH := 105.0

## The sunny basin goes down by itself while the explorer is in the level.
const BASIN_TIMES := {"full": 0.0, "lower": 40.0, "low": 80.0}

## A full kettle on the sunny rock: this long before Reed says why nothing more happens.
const SUN_SECONDS := 3.0

## The explorer's thought at each stage: the next question, never the answer.
const THOUGHTS := {
	"fill": "The whistle needs steam. The kettle is empty.",
	"carry": "A full kettle. Where is the most heat here?",
	"sun": "The sun is warming it, slowly. Is that fast enough?",
	"light": "The kettle sits on cold wood. What would light it?",
	"heat": "Listen. Something is happening in the kettle.",
	"up": "The ramp is down. The keeper's door is open.",
}

## Free help in three steps: a nudge, then the principle, then the lesson's full steps.
const NUDGES := {
	"fill": "The kettle is empty. Set it under the pump's spout and pump it full.",
	"carry": "The whistle needs a lot of steam, fast. Where is the most heat here?",
	"sun": "The sun evaporates water slowly. The whistle needs steam fast.",
	"light": "Fire puts heat into what sits on it. Light the fire.",
	"heat": "Wait by the fire and watch the water.",
	"up": "Walk up the ramp to the keeper's door.",
}
const PRINCIPLE := "In the sun, water evaporates slowly, from the top. Boiling is fast: bubbles of vapor form all through the water."
const SUN := "Reed: \"The sun evaporates water slowly. The whistle needs steam fast.\""
const EMPTY := "The kettle is empty, so there is nothing in it to boil. Fill it at the pump first."
const EMPTY_ROCK := "The kettle is empty, so there is no water for the sun to warm. Fill it at the pump first."
const COLD_WOOD := "The wood isn't burning, so the water stays cold. It needs a fire under it."
const FULL_ALREADY := "The kettle is full already. The extra water runs over."
const BEAM := "Reed: \"Your beam stops when you let go. A fire keeps the heat going in.\""
const WIDE := "Reed: \"It's wide and shallow. The heat spreads out.\""
const NO_STEAM := "Reed: \"Freezing it won't make steam.\""
const BURNING := "The fire is already burning."
const SPLASHED := "The water splashes on the ground and soaks in."

## Reed, once the whistle has blown: the fog beacons make sense now.
const REED_FOG := "Reed: \"Fog is tiny drops of liquid water. A beacon warms the air, the drops evaporate into vapor you cannot see, and the view clears.\""
const PREDICTION := "Sun or fire: which one makes steam fast enough to blow the whistle?"
const PREDICTIONS := {
	"landing_predict_sun": "The sun is gentle. Try it, and watch how fast the water goes.",
	"landing_predict_fire": "Let's see. Set it on the fire and watch.",
	"landing_predict_same": "Heat is heat? Try both, and watch the water.",
}
const OWNER_SPOT := {PARTS.AT_PUMP: "pump", PARTS.ON_FIRE: "fire", PARTS.ON_ROCK: "rock", "player": "player"}
const SPOT_OWNER := {"pump": PARTS.AT_PUMP, "fire": PARTS.ON_FIRE, "rock": PARTS.ON_ROCK}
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
var _water_voice: AudioStreamPlayer2D

## Live effects, never saved.
var _pump := 0.0
var _splash := 0.0
var _heat := 0.0
var _scream := 0.0
var _light := 0.0
var _sun := 0.0
var _sun_said := false
var _empty_said := false
var _beam_on_kettle := false
var _basin_clock := 0.0
var _clock_attempt := ""

func bind_sunlit(host: Node2D) -> bool:
	var owner: Node = get_parent()
	travel = owner.context_provider
	var model: RefCounted = host.models[1]
	for station in model.data.stations:
		if station.subregion == REGION:
			points[station.id.get_slice(".", 1)] = model.v(station.ground_xy)
	var layout := points.duplicate()
	layout.origin = owner.ground_origin
	if not bind(host, owner, PARTS.definition(layout), _completion_ready):
		return false
	bind_professor_help(points.professor, "vaporization")
	works = WORKS.new()
	works.name = "LandingWorks"
	add_child(works)
	works.install(host, owner)
	chunk.checkpoint_provider = self
	for key in ["landing/pump", "landing/kettle", "landing/fire", "landing/basin", "landing/rock", "landing/ramp"]:
		var artwork = component(key).visuals.get_node_or_null("Artwork")
		if artwork:
			artwork.visible = false
	# Where the explorer stands to use each thing: beside it, never inside its stones. To the side of the big pictures
	# too, so the explorer does not hide them.
	points.pump = LAYOUT.PLACES.pump + Vector2(-34, 8)
	points.spout = LAYOUT.PLACES.spout + Vector2(38, 4)
	points.fire = LAYOUT.PLACES.fire + Vector2(-44, 4)
	points.rock = LAYOUT.PLACES.rock + Vector2(38, 2)
	points.exit = LAYOUT.PLACES.exit
	for id in ["pump", "spout", "fire", "rock", "exit"]:
		_marker(id, points[id])
	# The old puzzle's three courts are hidden reservations now: their art and their footprints go.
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
	voice.name = "Landing_" + kind
	if audio and audio.has_method("loop_stream"):
		voice.stream = audio.loop_stream(kind)
	voice.volume_db = -17.0
	voice.max_distance = 420.0
	voice.attenuation = 1.6
	add_child(voice)
	return voice

func _reduced() -> bool:
	return store != null and store.data.get("extras", {}).get("level1_reduced_effects", false)

# ---------------------------------------------------------------- saved state

## The state of a level nobody has touched yet: every part and item at its start.
func default_state() -> Dictionary:
	var state := super.default_state()
	state.merge({"predicted": false, "solved": false, "deaths": 0, "death_pending": false})
	return state

static func _spot(state: Dictionary) -> String:
	return OWNER_SPOT.get(state.get("items", {}).get(ITEM, PARTS.AT_PUMP), "pump")

static func _phase(state: Dictionary, id: String) -> String:
	return str(state.components["landing/" + id].phase)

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
	var kettle := _phase(raw, "kettle")
	# Boiling, the ramp down and the keeper awake belong to the solve, and only there: kettle full on a burning fire.
	if raw.solved != (kettle == "boiling"):
		return false
	if raw.solved != (_phase(raw, "ramp") == "down"):
		return false
	if raw.solved and (_spot(raw) != "fire" or _phase(raw, "fire") != "burning"):
		return false
	return true

## A save from the first landing (tray, chamber, crate, support, plank) starts this level again at its entry, with the
## new parts. Modes, lessons, stars and completed levels are kept: they live outside this record.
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
	# A finished level loads solved: the kettle on the burning fire, the ramp down, the keeper awake, the basin low.
	if store.is_level_complete(ZONE, 1):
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
	state.items[ITEM] = PARTS.ON_FIRE
	var c: Dictionary = state.components
	c["landing/kettle"].phase = "boiling"
	c["landing/fire"].phase = "burning"
	c["landing/ramp"].phase = "down"
	c["landing/basin"].phase = "low"
	state.predicted = true
	state.solved = true
	return state

## The run's saved state with this level's part replaced by next (or by the current one). It is a copy.
func snapshot(next: Dictionary = {}) -> Dictionary:
	var value: Dictionary = _state if next.is_empty() else next
	var result := super.snapshot(value)
	result[RECORD] = VERSION
	var earned: Array = ["C0"]
	if _phase(value, "kettle") != "empty" or value.solved:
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
		return "up"
	if _phase(_state, "kettle") == "empty":
		return "fill"
	match _spot(_state):
		"rock":
			return "sun"
		"fire":
			return "heat" if _phase(_state, "fire") == "burning" else "light"
	return "carry"

func _boiling_ready(state: Dictionary) -> bool:
	return not state.solved and _spot(state) == "fire" and _phase(state, "fire") == "burning" \
			and _phase(state, "kettle") == "full"

# ---------------------------------------------------------------- the whistle

## The first time the full kettle boils on the fire, the level is solved: the whistle screams, the keeper wakes and
## lowers her ramp.
func _solve() -> bool:
	var next := _state.duplicate(true)
	next.components["landing/kettle"].phase = "boiling"
	next.components["landing/ramp"].phase = "down"
	next.solved = true
	var events: Array = _events([{"id": "four_changes", "event": "observe-boiling", "members": ["boiling"]},
		{"id": "bubble_business", "members": []}], "whistle")
	var successes: Array = [
		{"puzzle": "landing_whistle", "type": "landing_boil", "topic": "vaporization", "object": "whistle_kettle"}
	]
	if not _commit(next, successes, events):
		return false
	_scream = SCREAM_SECONDS
	_later = REED_FOG
	return true

## A full kettle in the sun on the rock: the water goes down a little and shimmers, the slow way. Seen once per visit.
func _sunned() -> void:
	_think(SUN)
	_commit(
		_state.duplicate(true),
		[],
		_events(
			[
				{"id": "four_changes", "event": "observe-evaporation", "members": ["evaporation"]},
				{"id": "surface_escape", "members": []}
			],
			"sunny_rock"
		)
	)

func _lit() -> bool:
	var next := _state.duplicate(true)
	next.components["landing/fire"].phase = "burning"
	if not _commit(next):
		return false
	return true

func _basin_to(phase: String) -> bool:
	var next := _state.duplicate(true)
	next.components["landing/basin"].phase = phase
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

# ---------------------------------------------------------------- the pump, the kettle, the exit and help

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
		"pump":
			return not carrying and _pump <= 0
		"spout":
			return not _state.solved and (carrying or _spot(_state) == "pump") and _pump <= 0
		"fire", "rock":
			return not _state.solved and (carrying or _spot(_state) == id)
		"exit":
			return _state.solved and not carrying
	return false

func _caption(id: String) -> String:
	var carrying := _carrying()
	match id:
		"pump":
			return "Pump water into the kettle" if _spot(_state) == "pump" \
					and _phase(_state, "kettle") == "empty" else "Pump the lever"
		"spout":
			return "Set the kettle under the spout" if carrying else "Pick up the kettle"
		"fire":
			return "Set the kettle on the fire" if carrying else "Pick up the kettle"
		"rock":
			return "Set the kettle on the sunny rock" if carrying else "Pick up the kettle"
		"exit":
			return "Knock at the keeper's door"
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

## What glows: the kettle where it stands, or the place that waits for it while it is in the explorer's hands.
func _object_of(id: String) -> Node2D:
	if not is_instance_valid(works):
		return null
	if id in ["spout", "fire", "rock"] and not _carrying():
		return works.anchors.get("kettle")
	return works.anchors.get("pump" if id == "spout" else id)

## Does the action and saves it. The permission is checked again first. False when nothing happened.
func commit_action(id: String) -> bool:
	if not action_allowed(id):
		return false
	if id == "exit":
		return finish()
	world.input_adapter.stop_all("landing_action", true)
	var attempt: String = _attempt
	var contact := func():
		_at_contact = true
		if attempt == _attempt and action_allowed(id):
			_use(id)
		_at_contact = false
	return world.player.perform_action("operate", contact, .5)

## The pump: a few strokes, then water from the spout. The spots: the kettle up, or down where the explorer stands.
func _use(id: String) -> bool:
	if id == "pump":
		_pump = PUMP_SECONDS
		_sound("interact")
		present()
		return true
	var next := _state.duplicate(true)
	var lifting: bool = next.items[ITEM] != "player"
	next.items[ITEM] = "player" if lifting else SPOT_OWNER[{"spout": "pump"}.get(id, id)]
	if not lifting:
		_heat = 0.0
	if not _commit(next):
		return false
	if lifting and not _state.predicted and _phase(_state, "kettle") == "full":
		_open_prediction_later()
	if not lifting:
		_set_down(id)
	return true

## The pump's strokes are over: the kettle under the spout fills; with no kettle there the water soaks away.
func _pumped() -> void:
	if _spot(_state) == "pump" and _phase(_state, "kettle") == "empty":
		var next := _state.duplicate(true)
		next.components["landing/kettle"].phase = "full"
		_commit(next)
		return
	_splash = SPLASH_SECONDS
	_think(SPLASHED if _spot(_state) != "pump" else FULL_ALREADY)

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

# ---------------------------------------------------------------- the story

func _story() -> Node:
	var story: Variant = world.input_adapter.get("story") if is_instance_valid(world) and is_instance_valid(world.input_adapter) else null
	return story if story is Node and is_instance_valid(story) else null

## Pip has gone (set piece 3): then Reed says what Pip would have said.
func _pip_gone() -> bool:
	var story := _story()
	return story == null or story.seen("Z2L1.vanish") or not story.pip_present()

func _voice_of(words: String) -> String:
	return ("Reed: \"%s\"" if _pip_gone() else "Pip: \"%s\"") % words

## The kettle is set down where it can't do anything yet: say what is missing.
func _set_down(id: String) -> void:
	var empty := _phase(_state, "kettle") == "empty"
	if id == "rock" and empty:
		_think(_voice_of(EMPTY_ROCK))
	elif id == "fire" and empty:
		_empty_said = true
		_think(_voice_of(EMPTY))
	elif id == "fire" and _phase(_state, "fire") != "burning":
		_think(_voice_of(COLD_WOOD))

## Water in the kettle is really heating on a burning fire: now Pip, out in the sun, turns to vapor too. An empty
## kettle, a cold fire or time alone never starts this scene.
func _steam_starts() -> void:
	var story := _story()
	if story != null:
		story.request("Z2L1.vanish")

# ---------------------------------------------------------------- presenting

func _view(source: Variant = null) -> Dictionary:
	var state: Dictionary = _state if source == null else (source if source is Dictionary else default_state())
	if state.is_empty() or not state.has("components"):
		state = default_state()
	var kettle := _phase(state, "kettle")
	var spot := _spot(state)
	var fire := _phase(state, "fire")
	var shown := kettle
	if state.get("solved", false):
		shown = "whistling" if _scream > 0 else "steaming"
	elif spot == "fire" and fire == "burning":
		if kettle == "empty":
			shown = "dry"
		elif _heat >= BOIL_SECONDS:
			shown = "whistling"
		elif _heat >= WARM_SECONDS:
			shown = "boiling"
		else:
			shown = "warm"
	elif spot == "rock" and kettle == "full":
		shown = "sun"
	elif _beam_on_kettle:
		shown = "warm" if kettle == "full" else "dry"
	var pump := "pumping" if _pump > 0 else ("splash" if _splash > 0 else "idle")
	return {
		"kettle": shown,
		"kettle_at": spot,
		"fire": fire,
		"basin": _phase(state, "basin"),
		"ramp": _phase(state, "ramp"),
		"keeper": "awake" if state.get("solved", false) else "asleep",
		"pump": pump
	}

## Called when levels open or close: binds the save if the explorer is here, else shows the level from afar.
func sync_world_permissions() -> void:
	if world.active_chunk() == chunk:
		refresh_binding()
		if active() and not _state.is_empty():
			return
	# Seen from elsewhere: a finished landing has its kettle steaming on the fire and its ramp down; any other shows its
	# saved state or the start.
	if not is_instance_valid(works):
		return
	var view: Dictionary
	if store.is_level_complete(ZONE, 1):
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
	var kettle := _phase(_state, "kettle")
	chunk.quests = [
		{
			"at": points.pump,
			"text": "Fill the whistle kettle",
			"state": "done" if kettle != "empty" or _state.solved else "active"
		},
		{
			"at": (points.fire + points.rock) / 2.0,
			"area": true,
			"text": "Blow the keeper's whistle",
			"state": "done" if _state.solved else "active"
		},
		{"at": points.exit, "text": "Go up to the keeper's door", "state": "active" if _state.solved else "blocked"},
	]
	if _story() != null and _story().seen("Z2L1.vanish"):
		chunk.quests.append({"text": "Find Pip", "state": "active"})
	chunk.tutorial = THOUGHTS[_stage()]

## The kettle in the explorer's hands is its own pixel picture, not the kit sprite that holds its place.
func _pixel_hands() -> void:
	if not is_instance_valid(_held) or _held.has_meta("pixel"):
		return
	var texture: Texture2D = WORKS.carried_texture(_phase(_state, "kettle") != "empty")
	if texture == null:
		return
	_held.texture = texture
	_held.scale = Vector2.ONE
	_held.set_meta("pixel", true)
	# Held overhead at its world size, by its foot.
	_held.set_meta("carry_grip", WORKS.CARRIER_PIVOT - WORKS.HELD.get_center())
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
	# Nobody stands on the stage before the ramp is down (a save from elsewhere could put them there): the newest
	# lit checkpoint instead, or the explorer would be shut in by its walls. The same goes for the valley behind the bank,
	# as long as the ramp has never been down.
	if not _state.solved and (LAYOUT.on_stage(world.player.position) or (
		not store.is_level_complete(ZONE, 1) and LAYOUT.inland(world.player.position)
	)):
		world.activate(REGION, world.checkpoint_anchor(REGION, snapshot().checkpoint))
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
	_tick(delta)
	auto_finish(_completion_ready(_state), delta)
	present()
	_watch_device(delta)

## The things that happen by themselves: the pump's strokes, the basin in the sun, the kettle on the fire.
func _tick(delta: float) -> void:
	if _clock_attempt != _attempt:
		_clock_attempt = _attempt
		_basin_clock = 0.0
		_heat = 0.0
		_sun = 0.0
		_sun_said = false
	_scream = maxf(0, _scream - delta)
	_splash = maxf(0, _splash - delta)
	if _pump > 0:
		_pump -= delta
		if _pump <= 0:
			_pumped()
	var basin := _phase(_state, "basin")
	_basin_clock = maxf(_basin_clock + delta, BASIN_TIMES[basin])
	if basin == "full" and _basin_clock >= BASIN_TIMES.lower:
		_basin_to("lower")
	elif basin == "lower" and _basin_clock >= BASIN_TIMES.low:
		_basin_to("low")
	if _spot(_state) == "rock" and _phase(_state, "kettle") == "full" and not _state.solved:
		_sun += delta
		if _sun >= SUN_SECONDS and not _sun_said:
			_sun_said = true
			_sunned()
	else:
		_sun = 0.0
		_sun_said = false
	if _boiling_ready(_state):
		_heat += delta
		if _heat >= WARM_SECONDS:
			_steam_starts()
		if _heat >= WHISTLE_SECONDS:
			_solve()
	else:
		_heat = 0.0
	if _spot(_state) == "fire" and _phase(_state, "fire") == "burning" \
			and _phase(_state, "kettle") == "empty" and not _empty_said:
		_empty_said = true
		_think(_voice_of(EMPTY))
	elif _phase(_state, "kettle") != "empty" or _spot(_state) != "fire":
		_empty_said = false

## Is the beam, from where the explorer stands, on this place?
func _aimed_at(at: Vector2, reach: float, width: float) -> bool:
	var emitter: Node = world.input_adapter.emitter
	var here: Vector2 = world.player.position
	if here.distance_to(at) > reach + width or emitter.facing.dot(at - here) <= 0:
		return false
	var end: Vector2 = here + emitter.facing.normalized() * reach
	return Geometry2D.get_closest_point_to_segment(at, here, end).distance_to(at) <= width

## Thermal held on the fire's wood lights it. Aimed where it does nothing, the device says why, once per press.
func _watch_device(delta: float) -> void:
	var emitter: Node = world.input_adapter.emitter
	var was_on_kettle := _beam_on_kettle
	_beam_on_kettle = false
	if not is_instance_valid(emitter) or not emitter.held or not emitter.available():
		_device_said = ""
		_light = 0.0
		if was_on_kettle:
			present()
		return
	var mode: String = store.selected_device_mode()
	var c: Dictionary = _state.components
	var line := ""
	var kettle_at: Vector2 = LAYOUT.PLACES[LAYOUT.SPOTS.get(_spot(_state), "spout")]
	var on_fire := _aimed_at(LAYOUT.PLACES.fire, REACH, 20.0)
	if mode == "thermal" and on_fire:
		if c["landing/fire"].phase == "cold":
			_light += delta
			if _light >= LIGHT_SECONDS:
				_light = 0.0
				_lit()
			return
		line = BURNING if _spot(_state) != "fire" else ""
	else:
		_light = 0.0
	if _spot(_state) != "player" and _spot(_state) != "fire" and _aimed_at(kettle_at, REACH, 16.0):
		if mode == "thermal":
			_beam_on_kettle = true
			line = BEAM
		elif mode == "cryo" and c["landing/kettle"].phase == "full":
			line = NO_STEAM
	elif mode == "thermal" and _aimed_at(LAYOUT.PLACES.basin, REACH, 30.0):
		line = WIDE
	if _beam_on_kettle != was_on_kettle:
		present()
	if line.is_empty() or line == _device_said:
		return
	_device_said = line
	_think(line)

func _sound_loops() -> void:
	var audio: Node = world.get_node_or_null("/root/GameAudio") if is_instance_valid(world) else null
	var allowed: bool = audio != null and audio.has_method("loops_allowed") and audio.loops_allowed() and active() and not _state.is_empty()
	var on: bool = allowed and (_pump > 0 or _splash > 0)
	if is_instance_valid(_water_voice):
		_water_voice.global_position = chunk.to_global(LAYOUT.PLACES.spout - chunk.ground_origin)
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
	if _phase(was, "fire") != _phase(state, "fire"):
		_sound("heater")
	if was.items.get(ITEM) != state.items.get(ITEM):
		_sound("interact")
	if not was.solved and state.solved:
		_sound("whistle")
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
	world.input_adapter.stop_all("landing_fall", true)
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

## Asked once, by Reed, on first lifting the full kettle.
func _open_prediction_later() -> void:
	(func():
		if active() and not _state.predicted and world.input_adapter.modal.is_empty(): open_prediction()).call_deferred()

## Asks the level's "what will happen?" question before the puzzle starts.
func open_prediction() -> bool:
	_question_attempt = _attempt
	world.input_adapter._begin_modal("landing_prediction")
	world.panels.open_panel(
		"guides.library",
		{
			"title": "Predict",
			"body": PREDICTION,
			"speaker": "professor_z2",
			"search": false,
			"rows": [],
			"actions": [
				{"id": "landing_predict_sun", "label": "The sun", "enabled": true},
				{"id": "landing_predict_fire", "label": "The fire", "enabled": true},
				{"id": "landing_predict_same", "label": "Both the same", "enabled": true}
			]
		}
	)
	return true

func _question_intent(_panel: String, id: String, payload: Dictionary) -> void:
	if payload.get("view_revision") != world.panels.revision or not active() \
			or _question_attempt != _attempt or not world._focused or world._suspended or world.dead:
		return
	if world.input_adapter.modal != "landing_prediction" or not PREDICTIONS.has(id):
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
