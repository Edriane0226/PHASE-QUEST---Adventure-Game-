class_name FrostprintWorld
extends "res://Scripts/World/Learning/subregion_adapter.gd"
## Z3L3 The Diagram Door: the change-of-state diagram. A light door shuts the way on. It opens when the light from the
## ice lamp goes round the whole diagram: solid, liquid, gas and back. Finn tried before; his crossed-out diagrams lead
## from the beacon to the door, and three are pinned beside it (the clue: "ice" to "broken water"). Aster stands by the
## door and gives the lesson. At the door the player guides the light (the action button, or the Lens on the door) and
## the light maze opens on its own screen (Scripts/UI/Puzzles/light_maze.gd): three rooms, then the heat on each arrow.
## Finished rooms are kept, and the player may leave at any time. Each finished room lights more of the diagram on the
## door. With the heat right the Journal keeps the diagram, the story's Solve plays, the door slides open and the level
## completes by itself. Wrong tries in the world: Thermal and Cryo on the door do nothing, and the game says why. The
## maze has its own. Saved: opened (C1), rooms (0 to 3), solved, wrong (a tile or a heat tag in the wrong place),
## deaths. Record frostprint_version 3. The room being played and the door's slide are never saved. The ground and its
## pictures are diagram_works.gd's. Aster is the Zone 3 professor figure, by the door.

const PARTS = preload("res://Scripts/World/Zone3/DiagramDoor/diagram_assembly.gd")
const WORKS = preload("res://Scripts/World/Zone3/DiagramDoor/diagram_works.gd")
const LAYOUT = preload("res://Scripts/World/Zone3/DiagramDoor/diagram_layout.gd")
const PASSAGE = preload("res://Scripts/World/Zone3/Rooms/lab_rooms.gd")
const BOARD = preload("res://Scripts/UI/Puzzles/light_maze.gd")

const REGION := "Z3L3"
const ZONE := "heat_and_particles"
const LEVEL := 3
const TOPIC := "diagram"
const RECORD := "frostprint_version"
const VERSION := 3
const ROOMS := 3
const CHECKPOINTS := ["C0", "C1"]
const NOTE_SECONDS := 4.0

## The door's slide (light_leaves idle_opening: three frames of 200 ms).
const SLIDE := 0.6

## How far the Lens sees the door, and how near its line must pass.
const LOOK_REACH := 110.0
const LOOK_WIDTH := 24.0

## The explorer's thought at each stage: the next question, never the answer.
const THOUGHTS := {
	"start": "Someone dropped drawings of boxes and arrows. They lead up to the light door. I can look into it with the Lens.",
	"rooms": "More of the diagram is lit. The light has not gone all the way round yet, so I need the Lens again.",
	"tags": "The light goes all the way round. Where does the heat go, at each arrow?",
	"solved": "The light door is open.",
}

## Free help in three steps: a nudge, then the principle, then the lesson's full steps.
const NUDGES := {
	"start": "Choose the Lens, stand in front of the door and push the Fire stick toward it.",
	"rooms": "Aim the Lens at the door again. Which change starts from the state the light carries?",
	"tags": "Aim the Lens at the door again. Does heat go in or out at each arrow?",
	"solved": "Go on through the light door.",
}
const PRINCIPLE := "A diagram shows the starting state, the change and the ending state. Melting: solid to liquid. Evaporation: liquid to gas. Condensation: gas to liquid. Freezing: liquid to solid."
const DOOR_HOT := "Aster: \"Please don't heat my door! It only reads light.\""
const DOOR_COLD := "The door stays shut. It reads light, not cold. Look into it with the Lens."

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

## Seconds left of the door's slide.
var _slide := 0.0

## The light maze's screen. Made when it is first opened.
var board: Control

func bind_frostprint(host: Node2D) -> bool:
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
	works.name = "DiagramWorks"
	add_child(works)
	works.install(host, owner)
	chunk.checkpoint_provider = self
	points.door = LAYOUT.STANDS.door
	_marker("door", LAYOUT.DOOR)
	# The baked ground still holds three courts and yard furniture this level does not use. Their machines and footprints are removed, and
	# their gate does not block.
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
	return station.begins_with(REGION + ".court") or station.begins_with(REGION) and PASSAGE.yard_leftover(station)

func _marker(id: String, at: Vector2) -> void:
	var marker := Marker2D.new()
	marker.position = at - chunk.ground_origin - Vector2(
		0,
		float(world.raised_surface(at).get("height", 0)) + LAYOUT.GLASS_H
	)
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

## A save from an earlier build of this level (the old chamber) starts it again at its entry. Modes, lessons, stars and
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
	# A finished level loads solved: the whole diagram lit, the door open.
	if store.is_level_complete(ZONE, LEVEL):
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
		return "tags"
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

# ---------------------------------------------------------------- the light maze

## Opens the maze at the first room not finished, or at the diagram once all three are. The first time lights C1.
func open_maze() -> bool:
	if not _can_write() or _state.solved:
		return false
	if not _state.opened:
		var next := _state.duplicate(true)
		next.opened = true
		if not _commit(next):
			return false
	if not is_instance_valid(board):
		board = BOARD.new()
		board.name = "LightMaze"
		board.room_finished.connect(_room_done)
		board.diagram_right.connect(_diagram_done)
		board.solved.connect(_gone_through)
	var start: int = _state.rooms
	return world.input_adapter.open_puzzle(board, func(): board.present(start, _reduced()), _maze_left)

## A finished room is saved at once, while the screen is still open, and the door in the world shows more of the
## diagram.
func _room_done(index: int) -> void:
	var next := _state.duplicate(true)
	next.rooms = maxi(int(next.rooms), index + 1)
	if board.wrong > 0:
		next.wrong = true
	if _commit(next):
		present()

## The diagram is right: the Solve, saved at once, with the diagram for the Journal. The door in the puzzle is opening.
func _diagram_done(placed: Dictionary) -> void:
	var next := _state.duplicate(true)
	next.solved = true
	if board.wrong > 0:
		next.wrong = true
	BOARD.CONTENT.remember_diagram(store.data.extras, placed)
	var entries: Array = []
	if next.wrong:
		entries.append({"id": "try_another_way", "members": []})
	if not _commit(next, [], _events(entries, "diagram")):
		return
	_slide = 0.0 if _reduced() else SLIDE
	present()

## Through the door on the screen: the world again, where the story's Solve waits. If the save failed, the message says
## so and the diagram can be done again.
func _gone_through() -> void:
	world.input_adapter.close_panel()

## Left early: a wrong try still counts as a first try.
func _maze_left() -> void:
	if not active() or _state.is_empty() or _state.wrong or _state.solved or board.wrong == 0:
		return
	var next := _state.duplicate(true)
	next.wrong = true
	_commit(next)

func _facing_door() -> bool:
	return _off_beam(LAYOUT.DOOR, LOOK_REACH) < LOOK_WIDTH

## The Lens on the door opens the maze (world_input.gd look()).
func lens_look() -> bool:
	return not _state.is_empty() and not _state.solved and _facing_door() and open_maze()

# ---------------------------------------------------------------- actions and help

## The door is opened with the Lens alone (lens_look): there is nothing here to tap, so nothing glows.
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
	var door := "shut"
	if state.get("solved", false):
		door = "opening" if source == null and _slide > 0 else "open"
	return {"rooms": int(state.get("rooms", 0)), "door": door}

## Called when levels open or close: binds the save if the explorer is here, else shows the level from afar.
func sync_world_permissions() -> void:
	if world.active_chunk() == chunk:
		refresh_binding()
		if active() and not _state.is_empty():
			return
	# Seen from elsewhere: a finished level has its diagram lit and its door open; any other shows its saved state or
	# the start.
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

## The scripted walk to the next level: through the light door and the passage, and out at its second door. Places from
## where the explorer stands, or none when they are past it already.
func way_out(here: Vector2) -> PackedVector2Array:
	var plan: Dictionary = PASSAGE.ROOMS[REGION]
	var from: Vector2 = PASSAGE.local(plan, here)
	var way := PackedVector2Array()
	if from.x > plan.u1 or from.y < plan.v0:
		return way
	if from.y > plan.v1 - 6.0:
		way.append(plan.at + PASSAGE.uv(0, 24))
	if from.x < 40.0:
		way.append(plan.at + PASSAGE.uv(0, -58))
	way.append(plan.at + PASSAGE.uv(118, -60))
	return way

## The Zone 3 professor figure stands in front of the light door.
func _place_aster() -> void:
	var cast: Variant = world.get("professors")
	if not cast is Array or cast.size() < 3 or not is_instance_valid(cast[2]):
		return
	if world.get("active_subregion_id") != REGION:
		return
	cast[2].visible = true
	cast[2].global_position = LAYOUT.PLACES.aster
	cast[2].elevation = float(world.raised_surface(LAYOUT.PLACES.aster).get("height", 140))

## Draws the level as its saved state says: things, ground and words. It changes no progress.
func present() -> void:
	if _state.is_empty():
		return
	super.present()
	if is_instance_valid(works):
		works.still = _reduced()
		works.present(_view())
	_place_aster()
	var task := "Aim the Lens at the door and add the heat" if _state.rooms == ROOMS else "Aim the Lens at the light door (room %d of %d)" % [_state.rooms + 1, ROOMS]
	if _state.solved:
		task = "The light door is open"
	chunk.quests = [{"at": points.door, "text": task, "state": "done" if _state.solved else "active"}]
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
	if not _can_write():
		return
	if store.data.active_run.state.get(RECORD) != VERSION and not _commit(_state):
		return
	if _migrated:
		_migrated = false
		if world.player.position.distance_to(world.checkpoint_anchor(REGION, "C0")) > 48:
			world.activate(REGION, world.checkpoint_anchor(REGION, "C0"))
	# Saved inside the shut room, from before it had walls: the explorer starts again outside.
	if not _state.solved and PASSAGE.inside(REGION, world.player.position):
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
	_watch_device()
	_offer_lesson()
	_slide = maxf(0, _slide - delta)
	auto_finish(_state.solved and _slide == 0, delta)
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

## Thermal and Cryo on the door: nothing changes, and the game says why, once for each press.
func _watch_device() -> void:
	var emitter: Node = world.input_adapter.emitter
	if not is_instance_valid(emitter) or not emitter.held or not emitter.available():
		_device_said = ""
		return
	if _state.solved or not _facing_door():
		return
	var line: String = {"thermal": DOOR_HOT, "cryo": DOOR_COLD}.get(store.selected_device_mode(), "")
	if line.is_empty() or line == _device_said:
		return
	_device_said = line
	_think(line)

# ---------------------------------------------------------------- falls and checkpoints

## Starts the return to a checkpoint after a fall in this level. False when the level is not active.
func recover_world_fall() -> bool:
	if not active() or _state.is_empty():
		return world.recover_world_checkpoint(world.access)
	world.input_adapter.stop_all("door_fall", true)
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
