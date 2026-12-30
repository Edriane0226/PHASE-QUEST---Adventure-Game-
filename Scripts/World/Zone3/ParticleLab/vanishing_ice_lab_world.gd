class_name VanishingIceLabWorld
extends "res://Scripts/World/Learning/subregion_adapter.gd"
## Z3L1 The Particle Lab: melting, seen as particles. Ice fills the door of Aster's room, and its water must not
## reach the instruments beside it. Pip went ahead to look and is frozen in the block. Aster's lesson on the speaker gives the Lens.
## At the airlock's open door the player looks into the ice (the Lens, or the action button) and the particle board
## opens on its own screen (Scripts/UI/Puzzles/ particle_board.gd): three boards, finished boards are kept, the player
## may leave at any time. The block in the door shrinks after each board. After the third the doorway is clear: a card
## shows the whole change, the story's Solve plays, and the level completes by itself. Wrong tries in the world: Thermal
## and Cryo on the block do nothing, and Aster says why. The board has its own. Saved: opened (C1), boards (0 to 3),
## predicted, solved, wrong (a burst was refused), deaths. Record vanishing_version 3. The board being played is never
## saved: after a load it starts again. The ground and its pictures are airlock_works.gd's. Aster talks from the speaker
## by the door and is seen inside the room, shut in until the ice is gone.

const PARTS = preload("res://Scripts/World/Zone3/ParticleLab/airlock_assembly.gd")
const WORKS = preload("res://Scripts/World/Zone3/ParticleLab/airlock_works.gd")
const LAYOUT = preload("res://Scripts/World/Zone3/ParticleLab/airlock_layout.gd")
const BOARD = preload("res://Scripts/UI/Puzzles/particle_board.gd")
const ROOMS = preload("res://Scripts/World/Zone3/Rooms/lab_rooms.gd")

const REGION := "Z3L1"
const ZONE := "heat_and_particles"
const MILESTONE := "z3l1_particles"
const TOPIC := "particles"
const RECORD := "vanishing_version"
const VERSION := 3
const BOARDS := 3
const CHECKPOINTS := ["C0", "C1"]
const NOTE_SECONDS := 4.0

## How far the Lens sees into the ice, and how near its line must pass.
const LOOK_REACH := 110.0
const LOOK_WIDTH := 24.0

## The explorer's thought at each stage: the next question, never the answer.
const THOUGHTS := {
	"lesson": "A speaker crackles by the airlock door. Someone is talking.",
	"start": "Ice fills the lab door, with Pip frozen in it. No water may reach the floor. I can look into it with the Lens.",
	"melting": "The ice is smaller, and the floor is dry. There is more to melt, so I need the Lens again.",
	"through": "The lab door is clear.",
}

## Free help in three steps: a nudge, then the principle, then the lesson's full steps.
const NUDGES := {
	"lesson": "Speak to Aster at the speaker by the door.",
	"start": "What is the ice made of? Choose the Lens, stand at the open door and push the Fire stick toward the ice.",
	"melting": "Look into the ice with the Lens again. Where should the heat go?",
	"through": "Go on through to the Laboratory.",
}
const PRINCIPLE := "Heat makes particles move faster. When they move fast enough, they break out of their places: solid becomes liquid. That is melting."
const TOO_MUCH := "Aster: \"Not like that! It would all melt at once. Look into the ice with the Lens first.\""
const ICE_COLD := "It is frozen already. Which way should the heat go?"
const PIP_SEEN := "Pip is in the ice!"
const UNDERSTAND := {
	"title": "What happened?",
	"change": "melting",
	"line": "Solid → Melting (heat in) → Liquid\nHeat went in. The particles moved faster and broke out of their places. Solid became liquid."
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
var _talk := 0.0
var _said_once: Dictionary = {}
var _said_attempt := ""

## The particle board's screen. Made when it is first opened.
var board: Control

func bind_vanishing_lab(host: Node2D) -> bool:
	var owner: Node = get_parent()
	travel = owner.context_provider
	var model: RefCounted = host.geometry.region_models[REGION]
	for station in model.data.stations:
		if station.subregion == REGION:
			points[station.id.get_slice(".", 1)] = model.v(station.ground_xy)
	if not bind(host, owner, PARTS.definition(), _completion_ready):
		return false
	bind_professor_help(LAYOUT.STANDS.speaker, TOPIC)
	works = WORKS.new()
	works.name = "AirlockWorks"
	add_child(works)
	works.install(host, owner)
	chunk.checkpoint_provider = self
	points.ice = LAYOUT.STANDS.door
	_marker("ice", points.ice)
	# The old lab's three courts (the chamber, the boiler, the condenser) are hidden reservations now: their machines
	# and their footprints go.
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
	return station.begins_with(REGION + ".court") or station.begins_with(REGION) and ROOMS.yard_leftover(station)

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
		{
			"opened": false,
			"boards": 0,
			"predicted": false,
			"solved": false,
			"wrong": false,
			"deaths": 0,
			"death_pending": false
		}
	)
	return state

func _supported_state(raw: Variant) -> bool:
	# The record version is settled by _migrate before a saved state is read: an old record has other fields.
	if not super._supported_state(raw):
		return false
	for key in ["opened", "predicted", "solved", "wrong", "death_pending"]:
		if not raw.get(key) is bool:
			return false
	if not raw.get("deaths") is int or raw.deaths < 0:
		return false
	if not raw.get("boards") is int or raw.boards < 0 or raw.boards > BOARDS:
		return false
	return raw.solved == (raw.boards == BOARDS) and (raw.opened or raw.boards == 0)

## A save from an earlier build of this level (the old lab) starts it again at its entry. Modes, lessons, stars and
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
	run.state.erase("utility_return")
	# A finished level loads solved: the doorway clear.
	if store.is_level_complete(ZONE, 1):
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

## The level's state after its puzzle is solved, for showing a finished level.
func solved_state() -> Dictionary:
	var state := default_state()
	state.opened = true
	state.boards = BOARDS
	state.predicted = true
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
	result.checkpoint_progress = store.normalize_checkpoint_progress(
		result.get("checkpoint_progress", {}),
		CHECKPOINTS,
		earned
	)
	for id in earned:
		result.checkpoint_progress = store.unlock_checkpoint(result.checkpoint_progress, id, CHECKPOINTS)
	result.checkpoint = result.checkpoint_progress.latest_unlocked_checkpoint_id
	return result

func _lesson_seen() -> bool:
	return DEVICE.has_lesson(store.data, DEVICE.MILESTONES[MILESTONE])

## Where the player is in the level. Read from the state, never saved.
func _stage() -> String:
	if _state.solved:
		return "through"
	if not _lesson_seen():
		return "lesson"
	return "melting" if _state.boards > 0 else "start"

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

# ---------------------------------------------------------------- the particle board

## Opens the board on the first one not finished. The first time lights C1 and earns A Closer Look.
func open_board() -> bool:
	if not _can_write() or not _lesson_seen() or _state.solved:
		return false
	if not _state.opened:
		var next := _state.duplicate(true)
		next.opened = true
		if not _commit(next, [], _events([{"id": "closer_look", "event": "lens", "members": []}], "board")):
			return false
	if not is_instance_valid(board):
		board = BOARD.new()
		board.name = "ParticleBoard"
		board.board_finished.connect(_board_done)
		board.predicted.connect(_answered)
		board.solved.connect(_all_melted)
	var start: int = _state.boards
	return world.input_adapter.open_puzzle(
		board,
		func(): board.present(start, _reduced(), start == 1 and not _state.predicted),
		_board_left
	)

## A finished board is saved at once, while the screen is still open; the block in the door shrinks with it. The third
## one is the Solve.
func _board_done(index: int) -> void:
	var next := _state.duplicate(true)
	next.boards = maxi(int(next.boards), index + 1)
	next.solved = next.boards == BOARDS
	if board.rules.refused > 0:
		next.wrong = true
	var entries: Array = []
	if next.solved:
		entries.append({"id": "four_changes", "event": "observe-melting", "members": ["melting"]})
		if next.wrong:
			entries.append({"id": "try_another_way", "members": []})
	if _commit(next, [], _events(entries, "ice")):
		present()

func _answered(_right: bool) -> void:
	var next := _state.duplicate(true)
	next.predicted = true
	_commit(next)

## The last board: the card with the whole change, then the world again, where the story's Solve waits.
func _all_melted() -> void:
	world.input_adapter.close_panel()
	# Not saved: the message says so, and the board can be played again.
	if not _state.solved:
		return
	world.input_adapter.open_lens(UNDERSTAND)

## Left early: a burst that was refused still counts as a first try.
func _board_left() -> void:
	if not active() or _state.is_empty() or _state.wrong or board.rules.refused == 0:
		return
	var next := _state.duplicate(true)
	next.wrong = true
	_commit(next)

func _facing_ice() -> bool:
	return _off_beam(LAYOUT.PLACES.ice, LOOK_REACH) < LOOK_WIDTH

## The Lens on the ice opens the board (world_input.gd look()).
func lens_look() -> bool:
	return not _state.is_empty() and not _state.solved and _facing_ice() and open_board()

# ---------------------------------------------------------------- actions and help

## The ice is opened with the Lens alone (lens_look): there is nothing here to tap, so nothing glows.
func action_allowed(_id: String) -> bool:
	return false

## What the explorer can use here now, as a record for the HUD: key, caption, target, invoke. {} for nothing.
func world_context() -> Dictionary:
	if active() and not _state.is_empty():
		var help := _professor_context()
		if not help.is_empty():
			return help
	return travel.world_context() if is_instance_valid(travel) else {}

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
		_talk = 3.0
		if not _lesson_seen():
			return world.input_adapter.open_lesson(TOPIC, MILESTONE)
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

func _view(source: Variant = null) -> Dictionary:
	var state: Dictionary = _state if source == null else source
	return {"boards": int(state.get("boards", 0)), "speaker": "talking" if source == null and _talk > 0 else "idle"}

## Called when levels open or close: binds the save if the explorer is here, else shows the level from afar.
func sync_world_permissions() -> void:
	if world.active_chunk() == chunk:
		refresh_binding()
		if active() and not _state.is_empty():
			return
	# Seen from elsewhere: a finished level has its doorway clear; any other shows its saved state or the start.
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
	_place_aster()

## The Zone 3 professor figure stands in Aster's room, before the ice is gone and after.
func _place_aster() -> void:
	var cast: Variant = world.get("professors")
	if not cast is Array or cast.size() < 3 or not is_instance_valid(cast[2]):
		return
	if world.get("active_subregion_id") != REGION:
		return
	cast[2].visible = true
	cast[2].global_position = LAYOUT.PLACES.aster
	cast[2].elevation = float(world.raised_surface(LAYOUT.PLACES.aster).get("height", 120))

## Draws the level as its saved state says: things, ground and words. It changes no progress.
func present() -> void:
	if _state.is_empty():
		return
	super.present()
	if is_instance_valid(works):
		works.still = _reduced()
		works.present(_view())
	_place_aster()
	chunk.quests = [
		{"at": points.professor, "text": "Ask Professor Aster", "state": "done" if _lesson_seen() else "active"},
		{"at": points.ice, "text": "Aim the Lens at the ice", "state": "done" if _state.opened else "active"},
		{
			"at": points.ice,
			"text": "Aim the Lens at the ice (%d of %d melted)" % [_state.boards, BOARDS],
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
	_talk = maxf(0.0, _talk - delta)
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
	# Saved inside the shut room, from before it had walls: the explorer starts again in front of the ice.
	if not _state.solved and ROOMS.inside(REGION, world.player.position):
		world.activate(REGION, world.checkpoint_anchor(REGION, "C1" if _state.opened else "C0"))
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
	auto_finish(_state.solved, delta)
	present()

## Aster's lesson is offered once, the first time the explorer reaches the speaker or the door.
func _tick(_delta: float) -> void:
	if _said_attempt != _attempt:
		_said_attempt = _attempt
		_said_once = {}
	if _state.solved:
		return
	var here: Vector2 = world.player.position
	if not _lesson_seen() and minf(here.distance_to(LAYOUT.STANDS.speaker), here.distance_to(LAYOUT.STANDS.door)) < 60:
		world.input_adapter.offer_intro(TOPIC, MILESTONE)
	if here.distance_to(LAYOUT.STANDS.door) < 90:
		_say_once("pip", PIP_SEEN)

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

## Thermal and Cryo on the block from outside: nothing changes, and Aster says why, once for each press.
func _watch_device(_delta: float) -> void:
	var emitter: Node = world.input_adapter.emitter
	if not is_instance_valid(emitter) or not emitter.held or not emitter.available():
		_device_said = ""
		return
	if _state.solved or not _facing_ice():
		return
	var line: String = {"thermal": TOO_MUCH, "cryo": ICE_COLD}.get(store.selected_device_mode(), "")
	if line.is_empty() or line == _device_said:
		return
	_device_said = line
	_think(line)

# ---------------------------------------------------------------- falls and checkpoints

## Starts the return to a checkpoint after a fall in this level. False when the level is not active.
func recover_world_fall() -> bool:
	if not active() or _state.is_empty():
		return world.recover_world_checkpoint(world.access)
	world.input_adapter.stop_all("airlock_fall", true)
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
	var cast: Variant = world.get("professors") if is_instance_valid(world) else null
	if cast is Array and cast.size() >= 3 and is_instance_valid(cast[2]):
		cast[2].visible = true
	if is_instance_valid(board):
		board.queue_free()
	super._exit_tree()
