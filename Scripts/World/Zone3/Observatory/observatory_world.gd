class_name ObservatoryWorld
extends "res://Scripts/World/Learning/subregion_adapter.gd"
## Z3L5 The Four-Change Observatory: choosing the right change, and the answer to "Ice is broken water". Finn's
## observatory stands on the knoll. Its dome is snowed shut and the telescope's mirror is fogged. Finn's three torn log
## pages lead down to it from the arrival; Aster stands on the knoll's front and gives the lesson. At the telescope the
## player clears the glass (the action button, or the Lens on the mirror) and the wipe and reveal opens on its own
## screen (Scripts/UI/Puzzles/wipe_reveal.gd): the dome, the mirror, four jobs, then Aster's question about the old
## page. Finished rooms are kept, and the player may leave at any time. In the world, room 1 clears the snow and the
## slit slides open; room 2 clears the mirror and shows the last page of Finn's log (log_read: the story's clue); room 3
## lights Finn's desk. Once the question is answered the story's Solve plays, the telescope rises to the slit and the
## level completes by itself. Wrong tries in the world: Thermal and Cryo on the mirror do nothing, and the game says
## why. The screen has its own. Saved: opened (C1), rooms (0 to 3; C2 from 2), log_read, solved, wrong (a hand that
## changed nothing, a wrong change, a wrong answer), deaths. Record observatory_version 3. The room being played, the
## slit sliding and the telescope rising are never saved. The ground and its pictures are dome_works.gd's. Aster is the
## Zone 3 professor figure, on the knoll.

const PARTS = preload("res://Scripts/World/Zone3/Observatory/dome_assembly.gd")
const WORKS = preload("res://Scripts/World/Zone3/Observatory/dome_works.gd")
const LAYOUT = preload("res://Scripts/World/Zone3/Observatory/dome_layout.gd")
const BOARD = preload("res://Scripts/UI/Puzzles/wipe_reveal.gd")

const REGION := "Z3L5"
const ZONE := "heat_and_particles"
const LEVEL := 5
const TOPIC := "observatory"
const RECORD := "observatory_version"
const VERSION := 3
const ROOMS := 3
const CHECKPOINTS := ["C0", "C1", "C2"]
const NOTE_SECONDS := 4.0
const ACTIONS := ["mirror", "desk", "chart", "page1", "page2", "page3"]

## How far the Lens sees the mirror, and how near its line must pass.
const LOOK_REACH := 110.0
const LOOK_WIDTH := 24.0

## The explorer's thought at each stage: the next question, never the answer.
const THOUGHTS := {
	"start": "The dome is snowed shut, and the telescope's mirror is fogged. I can look at it with the Lens.",
	"mirror": "The slit is open. The mirror is still fogged, so I need the Lens again.",
	"jobs": "There is writing on the mirror's last page. And more jobs to do.",
	"question": "The old page says ice is broken water. Is it?",
	"solved": "The telescope looks out through the slit.",
}

## Free help in three steps: a nudge, then the principle, then the lesson's full steps.
const NUDGES := {
	"start": "Choose the Lens, stand at the telescope and push the Fire stick toward it.",
	"mirror": "Aim the Lens at the telescope again. Fog is tiny drops of water. What must they become?",
	"jobs": "Aim the Lens at the telescope again. Which hand does each job need: heat in, or heat out?",
	"question": "Aim the Lens at the telescope again. Aster has one more question.",
	"solved": "Follow the cable on to the Core.",
}
const PRINCIPLE := "Heat in: melting and evaporation. Heat out: freezing and condensation. Choose the change the job needs. Ice and water are the same particles, arranged differently."
const MIRROR_HOT := "Aster: \"Not the beam! It is too strong for the mirror. Look with the Lens, then use the warm hand on the glass.\""
const MIRROR_COLD := "The mirror is cold already. Cold will not clear fog."
const PAGES := {
	"page1": "A torn page of Finn's log: \"The Core's ice looked cracked. Broken.\"",
	"page2": "Another torn page: \"Took the cartridge to fix it. Kept it cold.\"",
	"page3": "The last torn page: \"It's water now. I made it worse.\"",
}
const LOG := "Finn's log. The last page is in older handwriting: \"Ice is broken water.\""
const LOG_MISSING := "Finn's log. Its last page is missing. Finn says he wrote on the mirror's glass."
const CHART_TITLE := "Finn's chart: four changes"
const CHART_ROWS := [
	["Melting", "Ice to water. Heat in.", ["melting"]],
	["Freezing", "Water to ice. Heat out.", ["freezing"]],
	["Evaporation", "Water to vapor. Heat in.", ["evaporation", "boiling"]],
	["Condensation", "Vapor to water. Heat out.", ["condensation"]],
]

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

## Seconds left of the slit sliding open and of the telescope rising.
var _crank := 0.0
var _rise := 0.0

## The wipe and reveal screen. Made when it is first opened.
var board: Control

func bind_observatory(host: Node2D) -> bool:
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
	works.name = "ObservatoryWorks"
	add_child(works)
	works.install(host, owner)
	chunk.checkpoint_provider = self
	for id in ACTIONS:
		points[id] = LAYOUT.STANDS[id]
		_marker(id, LAYOUT.PLACES[id])
	# The old observatory's three courts are hidden reservations: their machines and their footprints go.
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
	return station.begins_with(REGION + ".court")

func _marker(id: String, at: Vector2) -> void:
	var marker := Marker2D.new()
	marker.position = at - chunk.ground_origin - Vector2(0, float(world.raised_surface(at).get("height", 0)) + 10)
	chunk.add_child(marker)
	markers[id] = marker

func _reduced() -> bool:
	return store != null and store.data.get("extras", {}).get("level1_reduced_effects", false)

## Z3L6's frost cartridge needs this level done. The old observatory recorded a blueprint in its own module; now the
## completed level is the proof.
static func cartridge_blueprint_unlocked(profile: Dictionary) -> bool:
	var completed: Variant = profile.get("completed")
	return completed is Dictionary and completed.get("%s:%d" % [ZONE, LEVEL], false) == true

# ---------------------------------------------------------------- saved state

## The state of a level nobody has touched yet: every part and item at its start.
func default_state() -> Dictionary:
	var state := super.default_state()
	state.merge(
		{
			"opened": false,
			"rooms": 0,
			"log_read": false,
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
	for key in ["opened", "log_read", "solved", "wrong", "death_pending"]:
		if not raw.get(key) is bool:
			return false
	if not raw.get("deaths") is int or raw.deaths < 0:
		return false
	if not raw.get("rooms") is int or raw.rooms < 0 or raw.rooms > ROOMS:
		return false
	return (raw.rooms == ROOMS or not raw.solved) and (raw.opened or raw.rooms == 0) \
			and raw.log_read == (raw.rooms >= 2)

## A save from an earlier build of this level (the old observatory) starts it again at its entry. Modes, lessons, stars
## and completed levels are kept: they live outside this record.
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
	# A finished level loads solved: the slit open, the telescope raised.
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
	state.log_read = true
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
	if value.rooms >= 2:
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
	return ["start", "mirror", "jobs", "question"][int(_state.rooms)]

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

# ---------------------------------------------------------------- the wipe and reveal

## Opens the screen at the first room not finished, or at the question once all three are. The first time lights C1.
func open_wipe() -> bool:
	if not _can_write() or _state.solved:
		return false
	if not _state.opened:
		var next := _state.duplicate(true)
		next.opened = true
		if not _commit(next):
			return false
	if not is_instance_valid(board):
		board = BOARD.new()
		board.name = "WipeReveal"
		board.room_finished.connect(_room_done)
		board.predicted.connect(_answered)
		board.solved.connect(_gone_through)
	var start: int = _state.rooms
	return world.input_adapter.open_puzzle(board, func(): board.present(start, _reduced()), _wipe_left)

## A finished room is saved at once, while the screen is still open, and the world shows it: room 1 opens the slit,
## room 2 clears the mirror and finds the log's last page.
func _room_done(index: int) -> void:
	var next := _state.duplicate(true)
	var before: int = next.rooms
	next.rooms = maxi(before, index + 1)
	next.log_read = next.rooms >= 2
	if board.wrong > 0:
		next.wrong = true
	if not _commit(next):
		return
	if before == 0 and not _reduced():
		_crank = LAYOUT.CRANK
	present()

## Aster's question about the old page is answered (either way: a wrong answer is explained on the screen). The Solve,
## saved at once. The telescope starts to rise.
func _answered(_right: bool) -> void:
	if _state.solved or _state.rooms < ROOMS:
		return
	var next := _state.duplicate(true)
	next.solved = true
	if board.wrong > 0:
		next.wrong = true
	var entries: Array = []
	if next.wrong:
		entries.append({"id": "try_another_way", "members": []})
	if not _commit(next, [], _events(entries, "observatory")):
		return
	# The slit has had its time: it stands open for the Solve.
	_crank = 0.0
	_rise = 0.0 if _reduced() else LAYOUT.RISE
	present()

## Out of the screen: the world again, where the story's Solve waits.
func _gone_through() -> void:
	world.input_adapter.close_panel()

## Left early: a wrong try still counts as a first try.
func _wipe_left() -> void:
	if not active() or _state.is_empty() or _state.wrong or _state.solved or not is_instance_valid(board) \
			or board.wrong == 0:
		return
	var next := _state.duplicate(true)
	next.wrong = true
	_commit(next)

func _facing_mirror() -> bool:
	return _off_beam(LAYOUT.PLACES.mirror, LOOK_REACH) < LOOK_WIDTH

## The Lens on the mirror opens the wipe and reveal (world_input.gd look()).
func lens_look() -> bool:
	return not _state.is_empty() and not _state.solved and _facing_mirror() and open_wipe()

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
	# The mirror is opened with the Lens alone (lens_look), so it is never offered and never glows.
	return id in ACTIONS and id != "mirror"

func _caption(id: String) -> String:
	match id:
		"page1", "page2", "page3":
			return "Read the torn page"
		"desk":
			return "Read Finn's log"
		"chart":
			return "Look at Finn's chart"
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
	match id:
		"chart":
			return _open_chart()
		"desk":
			_think(LOG if _state.log_read else LOG_MISSING)
		_:
			_think(PAGES[id])
	return true

## Finn's wall chart: the four changes, each ticked from the Field Log.
func _open_chart() -> bool:
	var values: Dictionary = store.achievement_state().progress.get("four_changes", {}).get("values", {})
	var rows: Array = []
	for row in CHART_ROWS:
		var ticked: bool = row[2].any(func(member): return values.has(member))
		rows.append(
			{
				"title": ("✓ " if ticked else "") + str(row[0]),
				"text": str(row[1]) + (" Ticked in your Field Log." if ticked else "")
			}
		)
	return world.input_adapter.open_provider_panel(
		self,
		func(_id, _payload): world.input_adapter.close_panel(),
		"guides.library",
		{
			"title": CHART_TITLE,
			"body": "Heat in or heat out decides which way water changes.",
			"rows": rows,
			"search": false,
			"actions": []
		}
	)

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
	var live: bool = source == null
	var rooms := int(state.get("rooms", 0))
	var solved: bool = state.get("solved", false)
	var view := {"dome": "open" if rooms >= 1 else "snowed", "dome_words": "clear" if rooms >= 1 else "snowed",
		"telescope": "raised" if solved else ("ready" if rooms >= ROOMS else "parked"),
		"mirror": "" if solved else ("clear" if rooms >= 2 else "fogged"), "crank": "open" if rooms >= 1 else "closed",
		"desk": "lit" if rooms >= ROOMS else "quiet", "finn": "waiting"}
	if not live:
		return view
	if rooms >= 1 and _crank > 0:
		view.dome = "opening"
		view.crank = "turning"
	if solved and _rise > 0:
		view.telescope = "rising"
		view.mirror = ""
	return view

## Called when levels open or close: binds the save if the explorer is here, else shows the level from afar.
func sync_world_permissions() -> void:
	if world.active_chunk() == chunk:
		refresh_binding()
		if active() and not _state.is_empty():
			return
	# Seen from elsewhere: a finished level is open, with the telescope raised; any other shows its saved state or the
	# start.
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

## The Zone 3 professor figure stands on the knoll's front, between the dome and Finn's desk.
func _place_aster() -> void:
	var cast: Variant = world.get("professors")
	if not cast is Array or cast.size() < 3 or not is_instance_valid(cast[2]):
		return
	if world.get("active_subregion_id") != REGION:
		return
	cast[2].visible = true
	cast[2].global_position = LAYOUT.PLACES.aster
	cast[2].elevation = float(world.raised_surface(LAYOUT.PLACES.aster).get("height", 220))

## Draws the level as its saved state says: things, ground and words. It changes no progress.
func present() -> void:
	if _state.is_empty():
		return
	super.present()
	if is_instance_valid(works):
		works.still = _reduced()
		works.present(_view())
	_place_aster()
	var task := "Aim the Lens at the telescope (%d of %d)" % [_state.rooms + 1, ROOMS]
	if _state.rooms == ROOMS:
		task = "Aim the Lens at the telescope and answer Aster"
	if _state.solved:
		task = "The telescope looks at the stars"
	chunk.quests = [{"at": points.mirror, "text": task, "state": "done" if _state.solved else "active"}]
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
	# The slit and the telescope go on moving after the level is complete.
	var moving := _crank > 0 or _rise > 0
	_crank = maxf(0, _crank - delta)
	_rise = maxf(0, _rise - delta)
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
	auto_finish(_state.solved and _rise == 0, delta)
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

## Thermal and Cryo on the mirror: nothing changes, and the game says why, once for each press.
func _watch_device() -> void:
	var emitter: Node = world.input_adapter.emitter
	if not is_instance_valid(emitter) or not emitter.held or not emitter.available():
		_device_said = ""
		return
	if _state.solved or not _facing_mirror():
		return
	var line: String = {"thermal": MIRROR_HOT, "cryo": MIRROR_COLD}.get(store.selected_device_mode(), "")
	if line.is_empty() or line == _device_said:
		return
	_device_said = line
	_think(line)

# ---------------------------------------------------------------- falls and checkpoints

## Starts the return to a checkpoint after a fall in this level. False when the level is not active.
func recover_world_fall() -> bool:
	if not active() or _state.is_empty():
		return world.recover_world_checkpoint(world.access)
	world.input_adapter.stop_all("observatory_fall", true)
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
