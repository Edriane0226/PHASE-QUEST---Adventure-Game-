class_name SampleSortingWorld
extends "res://Scripts/World/Learning/subregion_adapter.gd"
## Z3L2 The Heat Ledger: where the heat goes in each of the four changes. Aster's sample cards were mixed up the night
## the Core stopped. Aster stands by the bench and gives the lesson. At the bench the player sorts the cards (the action
## button, or the Lens on them) and the swipe sorter opens on its own screen (Scripts/UI/Puzzles/heat_sorter.gd): three
## rounds, finished rounds are kept, the player may leave at any time. After each round there are fewer loose cards on
## the bench and more on the two shelves, "Heat in" and "Heat out". After the third both lamps and the room's own lamps
## light, the story's Solve
## plays, and the level completes by itself. Wrong tries in the world: Thermal and Cryo on the cards do nothing, and the
## game says why. The sorter has its own. Saved: opened (C1), rounds (0 to 3), predicted, solved, wrong (a card went to
## the wrong shelf), deaths. Record sorting_version 3. The round being played is never saved: after a load it starts
## again. The ground and its pictures are sorting_works.gd's. Aster is the Zone 3 professor figure, by the bench.

const PARTS = preload("res://Scripts/World/Zone3/HeatLedger/sorting_assembly.gd")
const WORKS = preload("res://Scripts/World/Zone3/HeatLedger/sorting_works.gd")
const LAYOUT = preload("res://Scripts/World/Zone3/HeatLedger/sorting_layout.gd")
const SORTING_ROOM = preload("res://Scripts/World/Zone3/Rooms/lab_rooms.gd")
const BOARD = preload("res://Scripts/UI/Puzzles/heat_sorter.gd")

const REGION := "Z3L2"
const ZONE := "heat_and_particles"
const LEVEL := 2
const TOPIC := "sorting"
const RECORD := "sorting_version"
const VERSION := 3
const ROUNDS := 3
const CHECKPOINTS := ["C0", "C1"]
const NOTE_SECONDS := 4.0

## How far the Lens sees the cards, and how near its line must pass.
const LOOK_REACH := 110.0
const LOOK_WIDTH := 24.0

## The explorer's thought at each stage: the next question, never the answer.
const THOUGHTS := {
	"start": "Sample cards, all mixed up. Each one shows water changing. Which shelf is each one for? I can look at them with the Lens.",
	"sorting": "Some cards are on their shelves. The Lens can show me the rest on the bench.",
	"solved": "Both lamps are lit.",
}

## Free help in three steps: a nudge, then the principle, then the lesson's full steps.
const NUDGES := {
	"start": "Choose the Lens, stand at the bench and push the Fire stick toward the cards.",
	"sorting": "Aim the Lens at the cards on the bench again. In each card, does heat go into the water, or out of it?",
	"solved": "Go on to the light door.",
}
const PRINCIPLE := "When heat goes in, the particles speed up: melting and evaporation. When heat goes out, they slow down: freezing and condensation."
const CARDS_HOT := "Aster: \"Not on the cards! They're paper!\""
const CARDS_COLD := "Cold won't sort the cards. Look at them with the Lens."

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

## The swipe sorter's screen. Made when it is first opened.
var board: Control

func bind_sorting_room(host: Node2D) -> bool:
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
	works.name = "SortingWorks"
	add_child(works)
	works.install(host, owner)
	chunk.checkpoint_provider = self
	points.cards = LAYOUT.STANDS.cards
	_marker("cards", LAYOUT.BENCH)
	# The baked ground still holds three courts and a practice pad this level does not use. Their machines and footprints
	# are removed.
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
	return station.begins_with(REGION + ".court") or station == REGION + ".optional" \
			or station.begins_with(REGION) and SORTING_ROOM.yard_leftover(station)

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
			"rounds": 0,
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
	if not raw.get("rounds") is int or raw.rounds < 0 or raw.rounds > ROUNDS:
		return false
	return raw.solved == (raw.rounds == ROUNDS) and (raw.opened or raw.rounds == 0)

## A save from an earlier build of this level (the old room) starts it again at its entry. Modes, lessons, stars and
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
	# A finished level loads solved: every card on its shelf, both lamps lit.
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
	state.rounds = ROUNDS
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

## Where the player is in the level. Read from the state, never saved.
func _stage() -> String:
	if _state.solved:
		return "solved"
	return "sorting" if _state.rounds > 0 else "start"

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

# ---------------------------------------------------------------- the swipe sorter

## Opens the sorter on the first round not finished. The first time lights C1.
func open_sorter() -> bool:
	if not _can_write() or _state.solved:
		return false
	if not _state.opened:
		var next := _state.duplicate(true)
		next.opened = true
		if not _commit(next):
			return false
	if not is_instance_valid(board):
		board = BOARD.new()
		board.name = "HeatSorter"
		board.round_finished.connect(_round_done)
		board.predicted.connect(_answered)
		board.solved.connect(_all_sorted)
	var start: int = _state.rounds
	return world.input_adapter.open_puzzle(
		board,
		func(): board.present(start, _reduced(), start == 2 and not _state.predicted),
		_sorter_left
	)

## A finished round is saved at once, while the screen is still open; its cards go to the shelves in the room. The third
## one is the Solve: the last page of the ledger is still open then.
func _round_done(index: int) -> void:
	var next := _state.duplicate(true)
	next.rounds = maxi(int(next.rounds), index + 1)
	next.solved = next.rounds == ROUNDS
	if board.rules.wrong > 0:
		next.wrong = true
	var entries: Array = []
	if next.solved:
		entries.append({"id": "heat_ledger", "members": []})
		entries.append(
			{
				"id": "four_changes",
				"event": "sort-four",
				"members": ["melting", "freezing", "evaporation", "condensation"]
			}
		)
		if next.wrong:
			entries.append({"id": "try_another_way", "members": []})
	if _commit(next, [], _events(entries, "cards")):
		present()

func _answered(_right: bool) -> void:
	var next := _state.duplicate(true)
	next.predicted = true
	_commit(next)

## The ledger is closed: the world again, where the story's Solve waits. If the save failed, the message says so and the
## last round can be played again.
func _all_sorted() -> void:
	world.input_adapter.close_panel()

## Left early: a card sent to the wrong shelf still counts as a first try.
func _sorter_left() -> void:
	if not active() or _state.is_empty() or _state.wrong or _state.solved or board.rules.wrong == 0:
		return
	var next := _state.duplicate(true)
	next.wrong = true
	_commit(next)

func _facing_cards() -> bool:
	return _off_beam(LAYOUT.BENCH, LOOK_REACH) < LOOK_WIDTH

## The Lens on the cards opens the sorter (world_input.gd look()).
func lens_look() -> bool:
	return not _state.is_empty() and not _state.solved and _facing_cards() and open_sorter()

# ---------------------------------------------------------------- actions and help

## The cards are opened with the Lens alone (lens_look): there is nothing here to tap, so nothing glows.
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
	return {"rounds": int(state.get("rounds", 0))}

## Called when levels open or close: binds the save if the explorer is here, else shows the level from afar.
func sync_world_permissions() -> void:
	if world.active_chunk() == chunk:
		refresh_binding()
		if active() and not _state.is_empty():
			return
	# Seen from elsewhere: a finished level has its cards shelved and its lamps lit; any other shows its saved state or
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

## The Zone 3 professor figure stands in the room, by the bench's left end.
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
	var sorted := 0
	var total := 0
	for k in ROUNDS:
		var cards: int = BOARD.RULES.ROUNDS[k].cards.size()
		total += cards
		if k < _state.rounds:
			sorted += cards
	chunk.quests = [
		{
			"at": points.cards,
			"text": "Aim the Lens at the cards (%d of %d sorted)" % [sorted, total],
			"state": "done" if _state.solved else "active"
		}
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
	_watch_device()
	_offer_lesson()
	auto_finish(_state.solved, delta)
	present()

## Aster's lesson is offered once a visit, the first time the explorer comes near, after the story's scenes.
func _offer_lesson() -> void:
	if _offered == _attempt or _state.solved or _state.rounds > 0:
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

## Thermal and Cryo on the cards: nothing changes, and the game says why, once for each press.
func _watch_device() -> void:
	var emitter: Node = world.input_adapter.emitter
	if not is_instance_valid(emitter) or not emitter.held or not emitter.available():
		_device_said = ""
		return
	if _state.solved or not _facing_cards():
		return
	var line: String = {"thermal": CARDS_HOT, "cryo": CARDS_COLD}.get(store.selected_device_mode(), "")
	if line.is_empty() or line == _device_said:
		return
	_device_said = line
	_think(line)

# ---------------------------------------------------------------- falls and checkpoints

## Starts the return to a checkpoint after a fall in this level. False when the level is not active.
func recover_world_fall() -> bool:
	if not active() or _state.is_empty():
		return world.recover_world_checkpoint(world.access)
	world.input_adapter.stop_all("sorting_fall", true)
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
