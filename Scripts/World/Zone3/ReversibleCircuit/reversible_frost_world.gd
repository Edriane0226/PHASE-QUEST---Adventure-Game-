class_name ReversibleFrostWorld
extends "res://Scripts/World/Learning/subregion_adapter.gd"
## Z3L4 The Reversible Circuit: the same water changes and changes back. Finn is shut in the glass gallery behind door
## B. Each door opens when its window holds ice, and there is one jar of ice, outside door A. Finn's three notes lead
## from the beacon to the gallery; Aster stands outside door A and gives the lesson. At the jar the player lays the pipe
## (the action button, or the Lens on the jar) and the pipe builder opens on its own screen
## (Scripts/UI/Puzzles/pipe_builder.gd): three rooms, then Aster's question, "Is it the same water?". Finished rooms are
## kept, and the player may leave at any time. In the world, room 1 puts ice in window A and door A opens; room 2 lights
## the pipe into the gallery; room 3 puts ice in window B. Once the question is answered the Journal keeps the
## flowchart, the story's Solve plays, door B slides open, Finn is out and the level completes by itself. Wrong tries in
## the world: Thermal and Cryo on the jar do nothing, and the game says why. The pipe builder has its own. Saved: opened
## (C1), rooms (0 to 3; door A, C2), solved, wrong (a ride that stopped short, or a wrong answer), deaths. Record
## circuit_version 3. The room being played and the doors' slides are never saved. The ground and its pictures are
## circuit_works.gd's. Aster is the Zone 3 professor figure, outside door A.

const PARTS = preload("res://Scripts/World/Zone3/ReversibleCircuit/circuit_assembly.gd")
const WORKS = preload("res://Scripts/World/Zone3/ReversibleCircuit/circuit_works.gd")
const LAYOUT = preload("res://Scripts/World/Zone3/ReversibleCircuit/circuit_layout.gd")
const STORE = preload("res://Scripts/World/Zone3/Rooms/lab_rooms.gd")
const BOARD = preload("res://Scripts/UI/Puzzles/pipe_builder.gd")

const REGION := "Z3L4"
const ZONE := "heat_and_particles"
const LEVEL := 4
const TOPIC := "circuit"
const RECORD := "circuit_version"
const VERSION := 3
const ROOMS := 3
const FLOWCHART := "water_circle"
const CHECKPOINTS := ["C0", "C1", "C2"]
const NOTE_SECONDS := 4.0
const ACTIONS := ["jar", "note1", "note2", "note3"]

## How far the Lens sees the jar, and how near its line must pass.
const LOOK_REACH := 110.0
const LOOK_WIDTH := 24.0

## The explorer's thought at each stage: the next question, never the answer.
const THOUGHTS := {
	"start": "Two doors, and one jar of ice. Finn is stuck behind them. I can look into the jar with the Lens.",
	"rooms": "Door A is open. The pipe does not reach window B yet, so I need the Lens again.",
	"question": "Window B holds ice. Is it the same water that left the jar?",
	"solved": "Both doors are open.",
}

## Free help in three steps: a nudge, then the principle, then the lesson's full steps.
const NUDGES := {
	"start": "Choose the Lens, stand near the jar of ice and push the Fire stick toward it.",
	"rooms": "Aim the Lens at the jar again. Where must heat go in, and where must it go out?",
	"question": "Aim the Lens at the jar again. Aster has one more question.",
	"solved": "Go on through door B.",
}
const PRINCIPLE := "Heat in melts ice and evaporates water. Heat out condenses vapor and freezes water. The same water can change, and change back: these changes are reversible."
const JAR_HOT := "Aster: \"Not the jar! The heaters on the pipe will do that.\""
const JAR_COLD := "The ice is frozen already. Look into it with the Lens."
const NOTES := {
	"note1": "A page of Finn's notes, crossed out: \"Door A: needs ice in its window.\" F.",
	"note2": "Another page, crossed out: \"Only one jar.\" F.",
	"note3": "The last page: \"Melt it and move it?\" F.",
}

var points: Dictionary = {}
var markers: Dictionary = {}
var works: Node
var travel: Node
var _reservation_art: Array = []
var _reservation_footprints: Array = []
var _note := 0.0
var _said := ""
var _help_stage := ""
var _help_step := 0
var _help_opened := 0
var _retry := 0.0
var _fall_recovery := false
var _death_saved := false
var _device_said := ""
var _migrated := false
var _offered := ""

## Seconds left of each door's slide.
var _slide := {"a": 0.0, "b": 0.0}

## The pipe builder's screen. Made when it is first opened.
var board: Control

func bind_reversible_frost(host: Node2D) -> bool:
	var owner: Node = get_parent()
	travel = owner.context_provider
	var model: RefCounted = host.geometry.region_models[REGION]
	for station in model.data.stations:
		if station.subregion == REGION:
			points[station.id.get_slice(".", 1)] = model.v(station.ground_xy)
	if not bind(host, owner, PARTS.definition(), _completion_ready):
		return false
	bind_professor_help(LAYOUT.PLACES.aster, TOPIC)
	works = WORKS.new()
	works.name = "CircuitWorks"
	add_child(works)
	works.install(host, owner)
	chunk.checkpoint_provider = self
	for id in ACTIONS:
		points[id] = LAYOUT.STANDS[id]
		_marker(id, LAYOUT.PLACES[id])
	# The old circuit's three courts (the source, collectors A and B) are hidden reservations: their machines and their
	# footprints go.
	for record in model.blockers:
		if _retired(str(record.get("station", ""))):
			_reservation_footprints.append(record)
			record.layer = 0
			if is_instance_valid(record.get("body")):
				record.body.collision_layer = 0
	for art in world.props:
		if _retired(str(art.get_meta("station_id", ""))):
			_reservation_art.append(art)
			art.hide()
	sync_world_permissions()
	return true

func _retired(station: String) -> bool:
	return station.begins_with(REGION + ".court") or station.begins_with(REGION) and STORE.yard_leftover(station)

func _marker(id: String, at: Vector2) -> void:
	var marker := Marker2D.new()
	marker.position = at - chunk.ground_origin - Vector2(0, float(world.raised_surface(at).get("height", 0)) + 10)
	chunk.add_child(marker)
	markers[id] = marker

func _reduced() -> bool:
	return store != null and store.data.get("extras", {}).get("level1_reduced_effects", false)

# ---------------------------------------------------------------- saved state

## The state of a level nobody has touched yet: every part and item at its start.
func default_state() -> Dictionary:
	var state := super.default_state()
	state.merge({"opened": false, "rooms": 0, "solved": false, "wrong": false, "deaths": 0, "death_pending": false})
	return state

func _supported_state(raw: Variant) -> bool:
	# The record version is settled by _migrate before a saved state is read: an old record has other fields.
	if not super._supported_state(raw):
		return false
	for key in ["opened", "solved", "wrong", "death_pending"]:
		if not raw.get(key) is bool:
			return false
	if not raw.get("deaths") is int or raw.deaths < 0:
		return false
	if not raw.get("rooms") is int or raw.rooms < 0 or raw.rooms > ROOMS:
		return false
	return (raw.rooms == ROOMS or not raw.solved) and (raw.opened or raw.rooms == 0)

## A save from an earlier build of this level (the old circuit) starts it again at its entry. Modes, lessons, stars and
## completed levels are kept: they live outside this record.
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
	var first_visit: bool = run.state.is_empty()
	run.state[RECORD] = VERSION
	# A finished level loads solved: both doors open, Finn gone.
	if store.is_level_complete(ZONE, LEVEL):
		run.state[STATE_KEY] = solved_state()
		run.state.checkpoint_progress = store.normalize_checkpoint_progress({}, CHECKPOINTS, CHECKPOINTS)
		for id in CHECKPOINTS:
			run.state.checkpoint_progress = store.unlock_checkpoint(run.state.checkpoint_progress, id, CHECKPOINTS)
		run.state.checkpoint = "C2"
		run.state.erase("position")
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
	state.opened = true
	state.rooms = ROOMS
	state.solved = true
	return state

## The run's saved state with this level's part replaced by next (or by the current one). It is a copy.
func snapshot(next: Dictionary = {}) -> Dictionary:
	var value: Dictionary = _state if next.is_empty() else next
	var result := super.snapshot(value)
	result[RECORD] = VERSION
	var earned: Array = ["C0"]
	if value.opened:
		earned.append("C1")
	if value.rooms >= 1:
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

## Where the player is in the level. Read from the state, never saved.
func _stage() -> String:
	if _state.solved:
		return "solved"
	if _state.rooms == ROOMS:
		return "question"
	return "rooms" if _state.rooms > 0 else "start"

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

# ---------------------------------------------------------------- the pipe builder

## Opens the pipe builder at the first room not finished, or at the question once all three are. The first time
## lights C1.
func open_pipes() -> bool:
	if not _can_write() or _state.solved:
		return false
	if not _state.opened:
		var next := _state.duplicate(true)
		next.opened = true
		if not _commit(next):
			return false
	if not is_instance_valid(board):
		board = BOARD.new()
		board.name = "PipeBuilder"
		board.room_finished.connect(_room_done)
		board.predicted.connect(_answered)
		board.solved.connect(_gone_through)
	var start: int = _state.rooms
	return world.input_adapter.open_puzzle(board, func(): board.present(start, _reduced()), _pipes_left)

## A finished room is saved at once, while the screen is still open, and the world shows it: room 1 opens door A.
func _room_done(index: int) -> void:
	var next := _state.duplicate(true)
	var before: int = next.rooms
	next.rooms = maxi(before, index + 1)
	if board.wrong > 0:
		next.wrong = true
	if not _commit(next):
		return
	if before == 0 and next.rooms >= 1 and not _reduced():
		_slide.a = LAYOUT.SLIDE
	present()

## Aster's question is answered (either way: a wrong answer is explained on the screen). The Solve, saved at once, with
## the flowchart for the Journal. Door B starts to open.
func _answered(_right: bool) -> void:
	if _state.solved or _state.rooms < ROOMS:
		return
	var next := _state.duplicate(true)
	next.solved = true
	if board.wrong > 0:
		next.wrong = true
	BOARD.CONTENT.remember_flowchart(store.data.extras, FLOWCHART, BOARD.CONTENT.FLOWCHARTS[FLOWCHART].boxes)
	var entries: Array = []
	if next.wrong:
		entries.append({"id": "try_another_way", "members": []})
	if not _commit(next, [], _events(entries, "circuit")):
		return
	# Door A has had its time: it stands open for the Solve.
	_slide.a = 0.0
	_slide.b = 0.0 if _reduced() else LAYOUT.SLIDE
	present()

## Out of the screen: the world again, where the story's Solve waits.
func _gone_through() -> void:
	world.input_adapter.close_panel()

## Left early: a wrong try still counts as a first try.
func _pipes_left() -> void:
	if not active() or _state.is_empty() or _state.wrong or _state.solved or not is_instance_valid(board) \
			or board.wrong == 0:
		return
	var next := _state.duplicate(true)
	next.wrong = true
	_commit(next)

func _facing_jar() -> bool:
	return _off_beam(LAYOUT.PLACES.jar, LOOK_REACH) < LOOK_WIDTH

## The Lens on the jar opens the pipe builder (world_input.gd look()).
func lens_look() -> bool:
	return not _state.is_empty() and not _state.solved and _facing_jar() and open_pipes()

# ---------------------------------------------------------------- actions and help

## Near enough to reach: the explorer stands by it and nothing is in between.
func _near(id: String) -> bool:
	if _state.is_empty() or not markers.has(id) or world.player.jump_elapsed >= 0 or world.player.action_elapsed >= 0:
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
	if not _near(id) or not _can_write() or world.player.carrying:
		return false
	# The jar is opened with the Lens alone (lens_look), so it is never offered and never glows.
	return NOTES.has(id)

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
		"caption": "Read Finn's note",
		"target": markers[chosen],
		"enabled": true,
		"allowed": Callable(self, "action_allowed").bind(chosen),
		"invoke": Callable(self, "commit_action").bind(chosen)
	}

## Does the action and saves it. The permission is checked again first. False when nothing happened.
func commit_action(id: String) -> bool:
	if not action_allowed(id):
		return false
	_think(NOTES[id])
	return true

func _completion_ready(state: Dictionary) -> bool:
	return not state.is_empty() and state.get("solved", false)

func _professor_context() -> Dictionary:
	var context := super._professor_context()
	if context.is_empty():
		return context
	context.caption = "Ask Professor Aster"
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
	if topic != TOPIC or _state.is_empty() or content.get("paragraphs", []).size() < 2 or _help_opened < 1:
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

func _door(open: bool, sliding: float, seen_live: bool) -> String:
	if not open:
		return "shut"
	return "opening" if seen_live and sliding > 0 else "open"

func _view(source: Variant = null) -> Dictionary:
	var state: Dictionary = _state if source == null else source
	var live: bool = source == null
	var rooms := int(state.get("rooms", 0))
	var solved: bool = state.get("solved", false)
	return {
		"door_a": _door(rooms >= 1, _slide.a, live),
		"door_b": _door(solved, _slide.b, live),
		"window_a": "ice" if rooms >= 1 else "clear",
		"window_b": "ice" if rooms >= ROOMS else "clear",
		"jar": "empty" if rooms >= ROOMS else "ice",
		"rooms": rooms,
		"flow_out": rooms >= 1 and not solved,
		"flow_in": rooms >= 2 and not solved,
		"finn": "gone" if solved and not (live and _slide.b > 0) else "waiting"
	}

## Called when levels open or close: binds the save if the explorer is here, else shows the level from afar.
func sync_world_permissions() -> void:
	if world.active_chunk() == chunk:
		refresh_binding()
		if active() and not _state.is_empty():
			return
	# Seen from elsewhere: a finished level has both doors open; any other shows its saved state or the start.
	if not is_instance_valid(works):
		return
	var view: Dictionary
	if store.is_level_complete(ZONE, LEVEL):
		view = _view(solved_state())
	else:
		var saved: Variant = store.world_record().get("attempts", {}).get(REGION, {}).get("attempt", {}).get("state", {}).get(STATE_KEY, {})
		view = _view(saved if saved is Dictionary and _supported_state(saved) else default_state())
	view.instant = true
	works.present(view)
	_place_aster()

## The Zone 3 professor figure stands outside door A, to its left.
func _place_aster() -> void:
	var cast: Variant = world.get("professors")
	if not cast is Array or cast.size() < 3 or not is_instance_valid(cast[2]):
		return
	if world.get("active_subregion_id") != REGION:
		return
	cast[2].visible = true
	cast[2].global_position = LAYOUT.PLACES.aster
	cast[2].elevation = float(world.raised_surface(LAYOUT.PLACES.aster).get("height", 140))

## A save made inside the gallery or the cold store can come back with door A shut (an older save, or a record started again at C0).
## The explorer is not left shut in: they wait at the newest checkpoint outside, C1 if it is lit, else C0.
func restore_world_attempt(record: Dictionary) -> void:
	super.restore_world_attempt(record)
	if not active() or _state.is_empty() or _state.rooms >= 1:
		return
	if not LAYOUT.in_gallery(world.player.position) and not STORE.inside(REGION, world.player.position):
		return
	var outside := "C1" if "C1" in snapshot().checkpoint_progress.unlock_sequence else "C0"
	world.player.position = world.checkpoint_anchor(REGION, outside)
	world.player.cancel_motion()
	world.player.reset_physics_interpolation()

## Draws the level as its saved state says: things, ground and words. It changes no progress.
func present() -> void:
	if _state.is_empty():
		return
	super.present()
	if is_instance_valid(works):
		works.still = _reduced()
		works.present(_view())
	_place_aster()
	var task := "Aim the Lens at the jar (room %d of %d)" % [_state.rooms + 1, ROOMS]
	if _state.rooms == ROOMS:
		task = "Aim the Lens at the jar and answer Aster"
	if _state.solved:
		task = "Door B is open"
	chunk.quests = [{"at": points.jar, "text": task, "state": "done" if _state.solved else "active"}]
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
	if _fall_recovery:
		_retry = maxf(0, _retry - delta)
		if _retry == 0:
			_save_death()
		return
	# The doors go on sliding after the level is complete.
	var moving: bool = _slide.a > 0 or _slide.b > 0
	for side in _slide:
		_slide[side] = maxf(0, _slide[side] - delta)
	if not _can_write():
		if moving and active() and not _state.is_empty():
			present()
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
	_watch_device()
	_offer_lesson()
	auto_finish(_state.solved and _slide.b == 0, delta)
	present()

## Aster's lesson is offered once a visit, the first time the explorer comes near, after the story's scenes.
func _offer_lesson() -> void:
	if _offered == _attempt or _state.solved or _state.rooms > 0:
		return
	if world.player.position.distance_to(LAYOUT.PLACES.aster) >= 50:
		return
	var input: Node = world.input_adapter
	if not input.work_allowed() or (world.has_method("fog_rolling") and world.fog_rolling()):
		return
	var story: Node = input.get("story")
	if is_instance_valid(story) and story.holds_lessons():
		return
	if input.open_lesson(TOPIC):
		_offered = _attempt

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

## Thermal and Cryo on the jar: nothing changes, and the game says why, once for each press.
func _watch_device() -> void:
	var emitter: Node = world.input_adapter.emitter
	if not is_instance_valid(emitter) or not emitter.held or not emitter.available():
		_device_said = ""
		return
	if _state.solved or not _facing_jar():
		return
	var line: String = {"thermal": JAR_HOT, "cryo": JAR_COLD}.get(store.selected_device_mode(), "")
	if line.is_empty() or line == _device_said:
		return
	_device_said = line
	_think(line)

# ---------------------------------------------------------------- falls and checkpoints

## Starts the return to a checkpoint after a fall in this level. False when the level is not active.
func recover_world_fall() -> bool:
	if not active() or _state.is_empty():
		return world.recover_world_checkpoint(world.access)
	world.input_adapter.stop_all("circuit_fall", true)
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
	if is_instance_valid(board):
		board.queue_free()
	super._exit_tree()
