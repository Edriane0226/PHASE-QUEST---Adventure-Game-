class_name SkybridgeEngineWorld
extends "res://Scripts/World/Learning/subregion_adapter.gd"
## Z2L6 Skybridge Engine: the rain tower, the water circle. Finn built a rain tower from the engine plan, and it will
## not rain. Thermal on the fire under its copper pan: the water evaporates and the vapour rises inside the tower. With
## the top warm it only leaves as a wisp. Carry the snow basket from the ice house and hang it on the
## rope hoist: it goes up and tips into the cold cap. The vapour that reaches the cold top condenses into a cloud, which
## grows, darkens and rains (the Solve, set piece 5). Then Finn asks four questions; the last right answer completes the
## level, and the hand-off takes the explorer on to the Laboratory (the gorge lift at the exit stays open for later
## trips). Wrong tries: the fire with the top warm (the wisp; "More fire?"), the basket in with the fire cold (nothing
## rises), Cryo on the fire (it goes out), Cryo on the cap (a small cloud only while it is held), Thermal on the tower
## or cap. Saved: tower/fire (cold, burning), the item basket (at the ice house, carried, in the cap), predicted, solved,
## finn, deaths. Record skybridge_version 2. The steaming, the vapour, the cloud, the rain and the pools follow from
## these and are never saved; a basket saved in the explorer's hands is back at the ice house after a load. The ground and
## its pictures are rain_works.gd's.

const PARTS = preload("res://Scripts/World/Zone2/SkybridgeEngine/rain_assembly.gd")
const WORKS = preload("res://Scripts/World/Zone2/SkybridgeEngine/rain_works.gd")
const LAYOUT = preload("res://Scripts/World/Zone2/SkybridgeEngine/rain_layout.gd")
const FINN = preload("res://Scripts/World/Learning/finn_challenge.gd")
const TOUR = preload("res://Scripts/World/Runtime/camera_tour.gd")

const REGION := "Z2L6"
const CONNECTION := "Z2L6--Z3L1"
const ZONE := "vaporization_and_condensation"
const RECORD := "skybridge_version"
const VERSION := 2
const CHECKPOINTS := ["C0", "C1", "C2"]
const ITEM := PARTS.ITEM
const NOTE_SECONDS := 4.0

## The explorer's thought at each stage: the next question, never the answer.
const THOUGHTS := {
	"start": "Finn's rain tower. A copper pan of water sits on unlit wood at the bottom.",
	"heating": "The fire is burning under the pan. Watch the slot in the tower.",
	"wisp": "The vapor reaches the top and drifts away. Nothing comes of it.",
	"cold_only": "The top is cold, but nothing is rising inside the tower.",
	"carry": "Snow in a basket. The rope hoist goes to the top of the tower.",
	"cloud": "A cloud is growing over the tower.",
	"questions": "It's raining. Finn wants to talk.",
	"through": "The rain has come. The lift across the gorge goes on to the Laboratory.",
}

## Free help in three steps: a nudge, then the principle, then the lesson's full steps.
const NUDGES := {
	"start": "Rain starts as water vapor. What makes water leave the pan as vapor?",
	"heating": "Wait, and watch the slot in the tower's side.",
	"wisp": "The vapor rises and leaves. What has to happen to it at the top?",
	"cold_only": "Cold at the top needs vapor to meet it. Where does the vapor come from?",
	"carry": "Hang the basket on the rope hoist by the tower.",
	"cloud": "Wait, and watch the cloud.",
	"questions": "Speak to Finn.",
	"through": "Walk to the lift at the east edge, or go on from the card.",
}
const PRINCIPLE := "Heat goes into the water and it evaporates into vapor. Warm, wet air rises. At a cold top the vapor gives its heat away and condenses into tiny drops: a cloud. The drops grow and fall as rain."
const MORE_FIRE := "Finn: \"More fire?\" Reed: \"That just sends it further. It has to cool up there.\""
const COLD_NOTHING := "Reed: \"Cold up top. But nothing's rising to meet it.\""
const STAY_COLD := "Pip: \"It needs to stay cold.\""
const BURNING := "The fire is burning well already."
const NOT_HOT := "The top has to be cold, not hot."
const FIRE_CATCHES := "The wood catches under the pan."
const FIRE_OUT := "The fire goes out."
## Reed says it when the explorer first comes near the ice house: two lines in turn, since the feedback line holds only
## one row of text.
const ICE_HOUSE := [
	"Reed: \"That's our ice house. Every winter we bring snow down from the gorge and keep it under straw.\"",
	"Reed: \"There isn't much left.\"",
]
const ICE_HOUSE_SECONDS := 6.0
const ICE_HOUSE_REACH := 130.0
const SNOW_LIFTED := "The snow basket. It is cold to hold."
const FINN_LINES := {
	"before": "Finn: \"I built it just as the plan shows, but it won't rain.\"",
	"wisp": "Finn: \"More fire?\"",
	"cloud": "Finn: \"Look up! That's a cloud!\"",
	"after": "Finn: \"The cartridge is in the Laboratory, and it's melting. We have to hurry.\"",
}
const PREDICTION := "The vapor is rising. What has to happen at the top to make rain?"
const PREDICTION_EARLY := "The fire will send vapor up. What has to happen at the top to make rain?"
const PREDICTIONS := {
	"rain_predict_cool": "Cool down. Let's see what the cold does.",
	"rain_predict_hot": "Hotter? Watch what the vapor does now.",
	"rain_predict_high": "Higher? Watch where it goes.",
}
const QUESTIONS := [
	{
		"id": "pan",
		"prompt": "The fire heated the water in the pan. What did the water turn into?",
		"choices": ["Smoke.", "Water vapor.", "Nothing. It just got hot."],
		"correct": 1,
		"feedback": [
			"Smoke comes from the burning wood. The water stayed water: it changed from liquid to gas.",
			"Yes. Heat went in, and the water evaporated into water vapor, a gas.",
			"Watch the pan: its water goes down. Heat turned some of it into vapor."
		]
	},
	{
		"id": "rise",
		"prompt": "Why did the vapor go up the tower?",
		"choices": ["The rope pulled it.", "The fire pushed it.", "Warm, wet air rises."],
		"correct": 2,
		"feedback": [
			"The rope only lifts the basket.",
			"The fire heats the water. The warm, wet air then rises on its own.",
			"Yes. Warm, wet air is lighter than the cold air round it, so it rises."
		]
	},
	{
		"id": "cap",
		"prompt": "What happened to the vapor at the cold cap?",
		"choices": ["It lost heat and turned into tiny drops: a cloud.", "It froze into snow.", "It got hotter."],
		"correct": 0,
		"feedback": [
			"Yes. The vapor gave its heat to the cold cap and condensed into tiny drops of water.",
			"The cloud is tiny drops of liquid water. It condensed; it did not freeze.",
			"The cap is cold. The vapor gave its heat away to it."
		]
	},
	{
		"id": "next",
		"prompt": "The rain lands in the pools. What will the sun do to it next?",
		"choices": ["Freeze it.", "Nothing.", "Evaporate it, so it rises again."],
		"correct": 2,
		"feedback": [
			"The sun warms. Warmth makes water evaporate, not freeze.",
			"Something does happen. The sun's warmth goes into the water slowly, and the water evaporates.",
			"Yes. Round and round: evaporation, condensation, rain, and again. The water circle."
		]
	},
]
const REED_CIRCLE := "Reed: \"Evaporation, condensation, rain, and round again. The water circle.\""

var finn = FINN.new(QUESTIONS)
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
var _question_body := PREDICTION
var _fall_recovery := false
var _death_saved := false
var _at_contact := false
var _device_said := ""
var _heard: Dictionary = {}
var _heard_attempt := ""
var _migrated := false
var _returning_from_help := false
var _tour: Node

## Live effects, never saved.
var _live_attempt := ""
var _heat := 0.0
var _hoist := 0.0
var _cloud := 0.0
var _cryo := 0.0
var _wisp := 0.0
var _rain := 0.0
var _fill := 0.0
var _cold_wait := 0.0
var _said_once: Dictionary = {}

## The fire as the beam left it, saved when the beam is let go: "" (as saved), "burning" or "cold".
var _fire_live := ""

func bind_skybridge(host: Node2D) -> bool:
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
	contract.completion_events = [{"id": "sun_scholar", "event": "first_rain", "members": []}]
	bind_professor_help(points.professor, "skybridge")
	works = WORKS.new()
	works.name = "RainWorks"
	add_child(works)
	works.install(host, owner)
	chunk.checkpoint_provider = self
	for key in ["tower/fire", "tower/snow", "tower/cap", "tower/basket"]:
		var artwork = component(key).visuals.get_node_or_null("Artwork")
		if artwork:
			artwork.visible = false
	for id in LAYOUT.STANDS:
		points[id] = LAYOUT.STANDS[id]
		_marker(id, points[id])
	markers.snow.set_meta("glow_on", works.anchors.basket)
	markers.hoist.set_meta("glow_on", works.anchors.hoist)
	# The old engine's five courts (the parts, the supplies, the engine, Finn's post) are hidden reservations now:
	# their machines and their footprints go.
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
		{"predicted": false, "solved": false, "deaths": 0, "death_pending": false, "finn": finn.initial_state()}
	)
	return state

static func _phase(state: Dictionary, key: String) -> String:
	return str(state.components[key].phase)

static func _basket(state: Dictionary) -> String:
	return str(state.get("items", {}).get(ITEM, PARTS.ON_SNOW))

func _supported_state(raw: Variant) -> bool:
	# The record version is settled by _migrate before a saved state is read: an old record has other parts.
	if not super._supported_state(raw):
		return false
	for key in ["predicted", "solved", "death_pending"]:
		if not raw.get(key) is bool:
			return false
	if not raw.get("deaths") is int or raw.deaths < 0:
		return false
	if not finn.valid(raw.get("finn")):
		return false
	if not _basket(raw) in PARTS.OWNERS:
		return false
	# Solved: the fire burning and the basket in the cap. Finn asks only after the rain.
	if raw.solved and (_phase(raw, "tower/fire") != "burning" or _basket(raw) != PARTS.IN_CAP):
		return false
	if not raw.solved and raw.finn != finn.initial_state():
		return false
	return true

## A save from the old engine (parts, racks, feedwater, pack, boiler, turbine, condenser, tank, departure) starts this
## level again at its entry, with the new parts. Modes, lessons, stars and completed levels are kept: they live outside
## this record.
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
	# A finished level loads solved: the fire burning, the basket in the cap, the questions answered.
	if store.is_level_complete(ZONE, 6):
		run.state[STATE_KEY] = solved_state()
		run.state.checkpoint_progress = store.normalize_checkpoint_progress({}, CHECKPOINTS, CHECKPOINTS)
		for id in CHECKPOINTS:
			run.state.checkpoint_progress = store.unlock_checkpoint(run.state.checkpoint_progress, id, CHECKPOINTS)
		run.state.checkpoint = "C1"
		run.state.erase("position")
		return
	run.state[STATE_KEY] = default_state()
	run.state.checkpoint_progress = store.normalize_checkpoint_progress({}, CHECKPOINTS, ["C0"])
	run.state.checkpoint = "C0"
	run.state.erase("position")
	# An old record starts again at the entry. On a first visit the explorer has just walked in, and stays there.
	_migrated = not first_visit

func passed_finn() -> Dictionary:
	var record: Dictionary = finn.initial_state()
	record.started = true
	for question in QUESTIONS:
		record.answers[question.id] = {"first": question.correct, "last": question.correct}
	return record

## The level's state after its puzzle is solved, for showing a finished level.
func solved_state() -> Dictionary:
	var state := default_state()
	state.components["tower/fire"].phase = "burning"
	state.items[ITEM] = PARTS.IN_CAP
	state.predicted = true
	state.solved = true
	state.finn = passed_finn()
	return state

## The run's saved state with this level's part replaced by next (or by the current one). It is a copy.
func snapshot(next: Dictionary = {}) -> Dictionary:
	var value: Dictionary = _state if next.is_empty() else next
	var result := super.snapshot(value)
	result[RECORD] = VERSION
	var earned: Array = ["C0"]
	if _phase(value, "tower/fire") == "burning" or value.solved:
		earned.append("C1")
	if _basket(value) == PARTS.IN_CAP or value.solved:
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

func _carrying() -> bool:
	return not _state.is_empty() and _basket(_state) == "player"

func _in_cap() -> bool:
	return _basket(_state) == PARTS.IN_CAP

func _fire_lit() -> bool:
	if _state.solved:
		return true
	return _fire_live == "burning" if not _fire_live.is_empty() else _phase(_state, "tower/fire") == "burning"

func steaming() -> bool:
	return _state.solved or _heat >= LAYOUT.STEAM_AFTER

## The vapour has risen to the top of the tower.
func rising() -> bool:
	return _state.solved or _heat >= LAYOUT.STEAM_AFTER + LAYOUT.RISE_SECONDS

## The cap is cold: the basket is in it (and the hoist has finished), or Cryo is on it.
func cap_cold() -> bool:
	return _state.solved or (_in_cap() and _hoist <= 0) or _cryo > 0

func _cap_look() -> String:
	if _state.solved or (_in_cap() and _hoist <= 0):
		return "basket"
	return "cold" if _cryo > 0 else "warm"

## Where the player is in the chain of ideas. Read from the state and the live tower, never saved.
func _stage() -> String:
	if _state.solved:
		return "through" if finn.passed(_state.finn) else "questions"
	if _cloud > 0:
		return "cloud"
	if _carrying():
		return "carry"
	if _in_cap() and not _fire_lit():
		return "cold_only"
	if not _fire_lit():
		return "start"
	if not rising():
		return "heating"
	return "wisp"

# ---------------------------------------------------------------- saving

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

## The fire as the beam left it is saved when the beam is let go.
func _save_due() -> void:
	if _busy() or _fire_live.is_empty():
		return
	if _fire_live == _phase(_state, "tower/fire") or _state.solved:
		_fire_live = ""
		return
	var next := _state.duplicate(true)
	next.components["tower/fire"].phase = _fire_live
	if _commit(next):
		_fire_live = ""

## The cloud has grown and darkened over a tower with snow in its cap: it rains.
func _solve() -> bool:
	if _busy():
		return false
	var next := _state.duplicate(true)
	next.components["tower/fire"].phase = "burning"
	next.items[ITEM] = PARTS.IN_CAP
	next.solved = true
	var events: Array = _events([
		{"id": "four_changes", "event": "observe-evaporation-condensation", "members": ["evaporation", "condensation"]},
		{"id": "round_trip", "members": []},
		{"id": "steam_engineer", "members": []}], "rain")
	var successes: Array = [
		{"puzzle": "rain_tower", "type": "rain_circle", "topic": "skybridge", "object": "rain_tower"}
	]
	if not _commit(next, successes, events):
		return false
	_fire_live = ""
	_rain = LAYOUT.RAIN_SECONDS
	_fill = 0.0
	_sound("win")
	_first_rain()
	return true

## Set piece 5: the camera rises to the cloud, looks out west over the Vale in the rain, and comes back to the pools.
## Never after a load; never with Reduced Effects.
func _first_rain() -> void:
	if _reduced() or is_instance_valid(_tour):
		return
	var up := _screen(LAYOUT.TOWER) - Vector2(0, LAYOUT.TALL + 70)
	var stops: Array = [
		{"at": up, "hold": 1.2},
		{"at": _screen(Vector2(12500, 5900)), "hold": 1.0},
		{"at": _screen(LAYOUT.PLACES.pool1), "hold": 1.0},
	]
	_tour = TOUR.play(world, stops, "rain_tour")
	if _tour:
		_tour.finished.connect(func(): _tour = null)

func _screen(at: Vector2) -> Vector2:
	return chunk.to_global(at - chunk.ground_origin - Vector2(0, float(world.raised_surface(at).get("height", 0))))

# ---------------------------------------------------------------- actions and help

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

## Whether the explorer can do this action now: in reach, hands free, and the level's own conditions met.
func action_allowed(id: String) -> bool:
	# _near first (it tests the distance early); both only read and both must pass, so the answer is the same.
	if not _near(id) or not _can_write():
		return false
	var carrying := _carrying()
	if not carrying and world.player.carrying:
		return false
	match id:
		"snow":
			return not _state.solved and (carrying or _basket(_state) == PARTS.ON_SNOW)
		"hoist":
			return not _state.solved and carrying and _hoist <= 0
		"finn":
			return not carrying
	return false

func _caption(id: String) -> String:
	match id:
		"snow":
			return "Set the basket back on the straw" if _carrying() else "Pick up the snow basket"
		"hoist":
			return "Hang the basket on the hoist"
		"finn":
			return "Speak to Finn"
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
	if id == "finn":
		return _open_finn()
	world.input_adapter.stop_all("rain_action", true)
	var attempt: String = _attempt
	var contact := func():
		_at_contact = true
		if attempt == _attempt and action_allowed(id):
			_use(id)
		_at_contact = false
	return world.player.perform_action("operate", contact, .5)

## The basket up from the straw or back down on it; hung on the hoist, it rides up and tips into the cap.
func _use(id: String) -> bool:
	var next := _state.duplicate(true)
	match id:
		"snow":
			var lifting := not _carrying()
			next.items[ITEM] = "player" if lifting else PARTS.ON_SNOW
			if not _commit(next):
				return false
			if lifting:
				# Reed's lines about the ice house are not cut short.
				if not _said in ICE_HOUSE or _note <= 0:
					_think(SNOW_LIFTED)
				# Asked at the first lifting if the vapour has not yet reached the top.
				if not _state.predicted and not rising() and _question_attempt != _attempt:
					_open_prediction_later(PREDICTION_EARLY)
			return true
		"hoist":
			next.items[ITEM] = PARTS.IN_CAP
			if not _commit(next):
				return false
			_hoist = LAYOUT.HOIST_SECONDS
			_sound("interact")
			return true
	return false

func _complete() -> bool:
	return not _state.is_empty() and _state.solved and finn.passed(_state.finn)

func _completion_ready(state: Dictionary) -> bool:
	return not state.is_empty() and state.get("solved", false) and finn.passed(state.get("finn", {})) \
			and not world.player.carrying

## True only while finish() is saving a level whose final state has been verified.
func completion_authorized() -> bool:
	return _pending_finish and active() and _complete()

## The lift across the gorge runs once the level is complete (the fixture sessions of the old route tools ask this).
func lift_earned() -> bool:
	return store.is_level_complete(ZONE, 6)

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
	if topic != "skybridge" or _state.is_empty() or content.get("paragraphs", []).size() < 2 or _help_opened <= 1:
		return content
	var all: Array = content.paragraphs
	var said: Array = [NUDGES[_stage()]]
	if _help_step >= 2:
		said.append(PRINCIPLE)
	if _help_step >= 3:
		said.append_array(all.slice(1))
	content.paragraphs = said
	return content

# ---------------------------------------------------------------- Finn's four questions

func _open_finn() -> bool:
	_returning_from_help = false
	if not _state.solved:
		var line: String = FINN_LINES.before
		if _cloud > 0:
			line = FINN_LINES.cloud
		elif rising() and not cap_cold():
			line = FINN_LINES.wisp
		_think(line)
		return true
	if finn.passed(_state.finn):
		_think(FINN_LINES.after)
		return true
	if not _state.finn.started:
		var next := _state.duplicate(true)
		next.finn.started = true
		if not _commit(next):
			return false
	return _show_question(finn.review_index(_state.finn), true)

func _show_question(index: int, feedback: bool, status := "") -> bool:
	if index == QUESTIONS.size():
		return world.input_adapter.open_provider_panel(self, _finn_intent, "finn.z2_passed", {
			"body": "All four answers are right. " + REED_CIRCLE, "status": "4 / 4 correct", "actions": [],
		})
	var model: Dictionary = finn.question_view(_state.finn, index, feedback)
	model.context_key = str(index)
	if not status.is_empty():
		model.status = status
	return world.input_adapter.open_provider_panel(self, _finn_intent, "finn.z2_question", model)

func _finn_intent(id: String, payload: Dictionary) -> void:
	if _state.is_empty() or not _state.solved or not _near("finn"):
		return
	var raw := str(payload.get("context_key", ""))
	var index := raw.to_int() if raw.is_valid_int() else -1
	match id:
		"next_question":
			var next := _state.duplicate(true)
			if not finn.acknowledge_review(next.finn, index):
				return
			if not _commit(next):
				_show_question(index, true, "Feedback could not be acknowledged. Try again.")
				return
			if finn.passed(_state.finn):
				# The last right answer: the level is complete, and the hand-off takes over once the panel closes.
				world.input_adapter.close_panel()
				if not finish():
					_failed()
					return
				_think(REED_CIRCLE)
				return
			_show_question(finn.review_index(_state.finn), true)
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

# ---------------------------------------------------------------- presenting

func _view(source: Variant = null) -> Dictionary:
	var state: Dictionary = _state if source == null else (source if source is Dictionary else default_state())
	if state.is_empty() or not state.has("components"):
		state = default_state()
	var live := source == null
	var solved: bool = state.get("solved", false)
	var basket := _basket(state)
	var view := {"fire": _phase(state, "tower/fire"), "steaming": false, "hoist": "empty", "rain": false,
		"basket": {PARTS.ON_SNOW: "snow", PARTS.IN_CAP: "cap", "player": "held"}.get(basket, "snow"),
		"cap": "basket" if basket == PARTS.IN_CAP else "warm", "cloud": "none", "pools": "dry"}
	if solved:
		view.merge({"fire": "burning", "steaming": true, "cap": "basket", "cloud": "light", "pools": "full"}, true)
		if live and _rain > 0:
			view.cloud = "raining"
			view.rain = true
			view.pools = "filling" if _fill < LAYOUT.FILL_SECONDS else "rain"
	elif live:
		view.fire = "burning" if _fire_lit() else "cold"
		view.steaming = steaming()
		view.cap = _cap_look()
		if _hoist > 0:
			view.hoist = "rising"
			view.basket = "hoist"
			view.cap = "warm"
		if _cloud > 0:
			# Cryo alone on the cap makes only a small cloud while it is held; the snow grows it to rain.
			view.cloud = "forming" if _cloud < 1.5 or not _in_cap() else ("grown" if _cloud < 3.0 else "dark")
		elif rising() and not cap_cold():
			view.cloud = "wisp"
	return view

## Called when levels open or close: binds the save if the explorer is here, else shows the level from afar.
func sync_world_permissions() -> void:
	if world.active_chunk() == chunk:
		refresh_binding()
		if active() and not _state.is_empty():
			return
	# Seen from elsewhere: a finished level has its cloud and full pools; any other shows its saved state or the start.
	if not is_instance_valid(works):
		return
	var view: Dictionary
	if store.is_level_complete(ZONE, 6):
		view = _view(solved_state())
	else:
		var saved: Variant = store.world_record().get("attempts", {}).get(REGION, {}).get("attempt", {}).get("state", {}).get(STATE_KEY, {})
		view = _view(
			saved if saved is Dictionary and saved.has("components") and saved.components.has("tower/fire") and _supported_state(saved) else default_state()
		)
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
	chunk.quests = [
		{
			"at": LAYOUT.STANDS.fire,
			"text": "Heat the water in the pan",
			"state": "done" if _fire_lit() or _state.solved else "active"
		},
		{
			"at": points.snow if _basket(_state) == PARTS.ON_SNOW else points.hoist,
			"text": "Cool the top of the tower",
			"state": "done" if _in_cap() or _state.solved else "active"
		},
		{
			"at": LAYOUT.PLACES.tower,
			"area": true,
			"text": "Make it rain",
			"state": "done" if _state.solved else "active"
		},
		{
			"at": points.finn,
			"text": "Answer Finn's questions",
			"state": "done" if finn.passed(_state.finn) else "active"
		},
	]
	chunk.tutorial = THOUGHTS[_stage()]

## The basket in the explorer's hands: its own pixel picture in place of the kit's place holder.
func _pixel_hands() -> void:
	if not is_instance_valid(_held) or _held.has_meta("pixel"):
		return
	var texture: Texture2D = WORKS.carried_texture()
	if texture == null:
		return
	_held.texture = texture
	_held.scale = Vector2.ONE
	_held.set_meta("pixel", true)
	# Held at its world size, by its foot, as the kettle of the Sunlit Landing is.
	_held.set_meta("carry_grip", WORKS.CARRIER_PIVOT - WORKS.HELD.get_center())
	world.player._fit_carried_objects()

func _think(line: String) -> void:
	world.input_adapter.feedback = line
	# Right and wrong tries sound and look different (puzzle_feedback.gd).
	if world.get("puzzle_feedback"):
		world.puzzle_feedback.said(line)
	_said = line
	_note = NOTE_SECONDS

func _say_once(key: String, line: String) -> void:
	if _said_once.get(key, false):
		return
	_said_once[key] = true
	_think(line)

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
	_save_due()
	present()

## The things that happen by themselves: the pan steaming, the vapour rising, the hoist, the cloud, the rain.
func _tick(delta: float) -> void:
	if _live_attempt != _attempt:
		_live_attempt = _attempt
		_heat = 0.0
		_hoist = 0.0
		_cloud = 0.0
		_cryo = 0.0
		_wisp = 0.0
		_rain = 0.0
		_fill = LAYOUT.FILL_SECONDS
		_cold_wait = 0.0
		_fire_live = ""
		_said_once = {}
		# A load never starts with the basket in the explorer's hands: it is back at the ice house.
		if _carrying():
			var next := _state.duplicate(true)
			next.items[ITEM] = PARTS.ON_SNOW
			_commit(next)
	if _fire_lit():
		_heat += delta
	else:
		_heat = 0.0
	_hoist = maxf(0.0, _hoist - delta)
	_cryo = maxf(0.0, _cryo - delta)
	if _state.solved:
		_cloud = 0.0
		_rain = maxf(0.0, _rain - delta)
		_fill += delta
		return
	# The ice house is explained as the explorer comes up to it, never over another line.
	if _note <= 0 and _basket(_state) == PARTS.ON_SNOW and world.player.position.distance_to(points.snow) < ICE_HOUSE_REACH \
			and not _said_once.get("ice_house", false):
		_say_once("ice_house", ICE_HOUSE[0])
		_note = ICE_HOUSE_SECONDS
	elif _note <= 0 and _said == ICE_HOUSE[0]:
		_say_once("ice_house_left", ICE_HOUSE[1])
	# Heat and no cold: the vapour leaves the top. Once, a little after it does, Finn and Reed speak.
	if rising() and not cap_cold():
		_wisp += delta
		if not _state.predicted and _question_attempt != _attempt:
			_open_prediction_later(PREDICTION)
		elif _wisp >= 4.0:
			_say_once("wisp", MORE_FIRE)
	else:
		_wisp = 0.0
	# Cold and no heat: nothing rises.
	if _in_cap() and _hoist <= 0 and not _fire_lit():
		_cold_wait += delta
		if _cold_wait >= 1.5:
			_say_once("cold", COLD_NOTHING)
	else:
		_cold_wait = 0.0
	# Heat below and cold above: the cloud grows. Cryo alone keeps it small; it fades when the cold goes.
	if rising() and cap_cold():
		var top: float = LAYOUT.CLOUD_SECONDS if _in_cap() else LAYOUT.CLOUD_SECONDS * 0.6
		_cloud = minf(top, _cloud + delta)
		if _in_cap() and _cloud >= LAYOUT.CLOUD_SECONDS:
			_solve()
	else:
		_cloud = maxf(0.0, _cloud - delta * 1.5)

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

## Thermal on the fire mouth lights the fire, Cryo puts it out. Elsewhere on the tower the beam reaches the cap: Cryo
## cools it while it is held, Thermal is the wrong way round.
func _watch_device(_delta: float) -> void:
	var emitter: Node = world.input_adapter.emitter
	if not is_instance_valid(emitter) or not emitter.held or not emitter.available():
		_device_said = ""
		return
	if _state.solved:
		return
	var mode: String = store.selected_device_mode()
	var mouth := _off_beam(LAYOUT.PLACES.mouth, 110.0)
	var body := _off_beam(LAYOUT.TOWER + LAYOUT.lat(0.4, -0.2), 140.0)
	if minf(mouth, body) > 18.0:
		return
	var line := ""
	if mouth <= body + 6.0:
		if mode == "thermal":
			if not _fire_lit():
				_fire_live = "burning"
				line = FIRE_CATCHES
			else:
				line = MORE_FIRE if rising() and not cap_cold() else BURNING
		elif mode == "cryo" and _fire_lit():
			_fire_live = "cold"
			line = FIRE_OUT
	else:
		if mode == "cryo":
			_cryo = LAYOUT.CRYO_LINGER
			if not _in_cap():
				line = STAY_COLD
		elif mode == "thermal":
			line = NOT_HOT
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
	if _phase(was, "tower/fire") != _phase(state, "tower/fire") or _basket(was) != _basket(state):
		_sound("interact")

func _sound(cue: String) -> void:
	var audio: Node = world.get_node_or_null("/root/GameAudio") if is_instance_valid(world) else null
	if audio:
		audio.play(cue)

# ---------------------------------------------------------------- falls and checkpoints

## Starts the return to a checkpoint after a fall in this level. False when the level is not active.
func recover_world_fall() -> bool:
	if not active() or _state.is_empty():
		return world.recover_world_checkpoint(world.access)
	world.input_adapter.stop_all("rain_fall", true)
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
		# A fall drops the basket: it is back at the ice house.
		if _basket(next) == "player":
			next.items[ITEM] = PARTS.ON_SNOW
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

## Asked once, by Reed: when the vapour first reaches a warm top, or at the first lifting of the basket before that.
func _open_prediction_later(body: String) -> void:
	_question_attempt = _attempt
	_question_body = body
	(func():
		if active() and not _state.predicted and world.input_adapter.modal.is_empty(): open_prediction()).call_deferred()

## Asks the level's "what will happen?" question before the puzzle starts.
func open_prediction() -> bool:
	_question_attempt = _attempt
	world.input_adapter.stop_all("rain_prediction", true)
	world.input_adapter._begin_modal("rain_prediction")
	world.panels.open_panel(
		"guides.library",
		{
			"title": "Predict",
			"body": _question_body,
			"speaker": "professor_z2",
			"search": false,
			"rows": [],
			"actions": [
				{"id": "rain_predict_cool", "label": "It has to cool down", "enabled": true},
				{"id": "rain_predict_hot", "label": "It has to get hotter", "enabled": true},
				{"id": "rain_predict_high", "label": "It has to go higher", "enabled": true}
			]
		}
	)
	return true

func _question_intent(_panel: String, id: String, payload: Dictionary) -> void:
	if payload.get("view_revision") != world.panels.revision or not active() \
			or _question_attempt != _attempt or not world._focused or world._suspended or world.dead:
		return
	if world.input_adapter.modal != "rain_prediction" or not PREDICTIONS.has(id):
		return
	world.panels.open_panel(
		"guides.library",
		{
			"title": "Predict",
			"body": _question_body + "\n\n" + PREDICTIONS[id],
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
	_heat = 0.0
	_cloud = 0.0
	if is_instance_valid(works) and is_instance_valid(works.rain):
		works.rain.emitting = false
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
