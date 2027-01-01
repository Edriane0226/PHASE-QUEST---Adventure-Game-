class_name PhaseworksCoreWorld
extends "res://Scripts/World/Learning/subregion_adapter.gd"
## Z3L6 The Phaseworks Core: restart the circle. Ice is not broken water, only cold. The Core stands dark on the dais at
## the top of the Laboratory. Its frost cartridge, a glass cylinder that should hold ice, has warmed and holds only
## water; it waits on its cold stand. A cable leads to the Core from the arrival. Aster stands on the dais's front and
## gives the lesson; Finn waits by the clamp. At the Core's cradle the player turns the wheel (the action button, or the
## Lens on the cartridge or the Core) and the water wheel opens on its own screen (Scripts/UI/Puzzles/water_wheel.gd):
## Pip rides round solid, liquid, gas and back, and the player taps the change at each gate. Three rounds, with two of
## Finn's questions after each; Finn answers the last one himself. A finished round and each answered question are kept,
## and the player may leave at any time. In the world, each round lights a third of the wheel and of the cable, from the
## Core outward. The sixth answer is the Solve, saved at once: the last gate was freezing, so the cartridge is ice,
## fitted and locked in the cradle, and the sun lamp is lit. Once the screen is closed, set piece 8 plays (the camera
## crosses the lands as the four changes run again), then the story's Solve, the ending film (ending_film.gd) and the
## completion panel. Every beacon wakes. Wrong tries in the world: Thermal and Cryo on the cartridge and on the lamp
## change nothing, and the game says why. The screen has its own (a wrong tap at a gate, a wrong answer). Saved: opened
## (C1), rounds (0 to 3), asked (0 to 6; C2 from 2, C3 from 4), missed (a wrong answer to Finn), solved, wrong, deaths,
## and the parts: core/cartridge (liquid, frozen), core/lamp (dark, lit), the item cartridge (on its stand or in the
## cradle). Record core_version 3. The round being played, the Core starting and the tour are never saved. The ground
## and its pictures are core_works.gd's. Aster is the Zone 3 professor figure, on the dais's front.

const PARTS = preload("res://Scripts/World/Zone3/PhaseworksCore/core_assembly.gd")
const WORKS = preload("res://Scripts/World/Zone3/PhaseworksCore/core_works.gd")
const LAYOUT = preload("res://Scripts/World/Zone3/PhaseworksCore/core_layout.gd")
const BOARD = preload("res://Scripts/UI/Puzzles/water_wheel.gd")
const WHEEL = preload("res://Scripts/Content/Puzzles/water_wheel_rules.gd")
const TOUR = preload("res://Scripts/World/Runtime/camera_tour.gd")

const REGION := "Z3L6"
const ZONE := "heat_and_particles"
const LEVEL := 6
const TOPIC := "core"
const RECORD := "core_version"
const VERSION := 3
const CHECKPOINTS := ["C0", "C1", "C2", "C3"]
const ITEM := PARTS.ITEM
const NOTE_SECONDS := 4.0

## The longest the ending film waits for toasts and messages to clear, in seconds.
const FILM_PATIENCE := 15.0
const ACTIONS := ["cradle", "cartridge", "finn"]

## How far the Lens sees the cartridge and the Core, and how near its line must pass.
const LOOK_REACH := 110.0
const LOOK_WIDTH := 24.0

## The explorer's thought at each stage: the next question, never the answer.
const THOUGHTS := {
	"start": "The Core is dark. Its cartridge holds only water. I can look into it with the Lens.",
	"wheel": "The cable is waking. The wheel has more rounds to turn, so I need the Lens again.",
	"questions": "Finn has a question about the wheel. I need to look at the Core with the Lens.",
	"running": "The Core is running. The circle turns again.",
}

## Free help in three steps: a nudge, then the principle, then the lesson's full steps.
const NUDGES := {
	"start": "Choose the Lens, stand in front of the Core and push the Fire stick toward it.",
	"wheel": "Aim the Lens at the Core again. At each gate: what is Pip now, and what comes next?",
	"questions": "Aim the Lens at the Core again. Finn is waiting for your answer.",
	"running": "Look around.",
}
const PRINCIPLE := "Heat in: melting and evaporation. Heat out: condensation and freezing. Ice is not broken water: it is the same water with less heat in it. The circle ends with freezing, and the Core keeps its cold as ice."
const CARTRIDGE_COLD := "Aster: \"Not the beam! The wheel freezes it, at its last gate. Look at the Core with the Lens and turn the wheel.\""
const CARTRIDGE_HOT := "It is water already. Heat in will not make ice."
const LAMP_HOT := "Finn: \"Heat with no cold. That's what I did.\""
const LAMP_COLD := "The lamp needs heat, not cold."
const STARTS := "The sun lamp lights. The Core hums."
const FINN_LINES := {
	"before": "Finn: \"It's only water now. I broke it.\"",
	"wheel": "Finn: \"Keep it turning. I'll ask you when a round is done.\"",
	"questions": "Finn: \"I still have a question. Look at the Core with the Lens.\"",
	"after": "Finn: \"It was never broken. It was only cold.\"",
}

## Aster says it when the explorer first comes near the radio mast (the level's landmark) and the Core is still dark:
## how Finn's radio and Scaldwell's call at the end reach each other. Two lines, in turn.
const MAST := [
	"Aster: \"That's our radio mast. It can reach all three lands.\"",
	"Aster: \"Professor Scaldwell is listening at the other end.\"",
]
const MAST_REACH := 170.0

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

## How many of the MAST lines are said.
var _mast_said := 0
var _offered := ""
var _tour: Node

## The Solve was saved on the screen: the tour plays once the world is back. Never after a load.
var _tour_due := false
var _ending := false
var _ending_wait := 0.0

## The ending film is still to play before the completion panel.
var _film_due := false

## Seconds since the Core started (the cable lights from the Core outward in its first half), or -1.
var _start := -1.0
var _live_attempt := ""

## The water wheel screen. Made when it is first opened.
var board: Control

func bind_core(host: Node2D) -> bool:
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
	bind_professor_help(LAYOUT.PLACES.aster, TOPIC)
	works = WORKS.new()
	works.name = "CoreWorks"
	add_child(works)
	works.install(host, owner)
	chunk.checkpoint_provider = self
	for key in ["core/cartridge", "core/stand", "core/cradle", "core/lamp"]:
		var artwork = component(key).visuals.get_node_or_null("Artwork")
		if artwork:
			artwork.visible = false
	for id in ACTIONS:
		points[id] = LAYOUT.STANDS[id]
		_marker(id, LAYOUT.PLACES[{"cartridge": "stand", "cradle": "cradle", "finn": "finn"}[id]])
	# The old Core's five courts (the wings, the jig, the scanner and its exit gate) are hidden reservations: their
	# machines and their footprints go.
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
	# The old shell's own Finn stood at the Core's assessor station; this level draws its own Finn by the clamp.
	for shell_finn in world.find_children("FinnCapstone", "", true, false):
		if shell_finn is Node2D and (shell_finn as Node2D).global_position.distance_to(LAYOUT.D) < 900.0:
			_reservation_art.append(shell_finn)
			shell_finn.hide()
	sync_world_permissions()
	return true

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
	state.merge(
		{
			"opened": false,
			"rounds": 0,
			"asked": 0,
			"missed": false,
			"solved": false,
			"wrong": false,
			"deaths": 0,
			"death_pending": false
		}
	)
	return state

static func _phase(state: Dictionary, key: String) -> String:
	return str(state.components["core/" + key].phase)

static func _put_part(state: Dictionary, key: String, value: String) -> void:
	state.components["core/" + key].phase = value

static func _where(state: Dictionary) -> String:
	return str(state.get("items", {}).get(ITEM, PARTS.ON_STAND))

func _supported_state(raw: Variant) -> bool:
	# The record version is settled by _migrate before a saved state is read: an old record has other fields.
	if not super._supported_state(raw):
		return false
	for key in ["opened", "missed", "solved", "wrong", "death_pending"]:
		if not raw.get(key) is bool:
			return false
	if not raw.get("deaths") is int or raw.deaths < 0:
		return false
	if not raw.get("rounds") is int or raw.rounds < 0 or raw.rounds > WHEEL.ROUNDS.size():
		return false
	# Two questions follow each round: the answered ones are those of the finished rounds, perhaps less the last two.
	if not raw.get("asked") is int or raw.asked < maxi(0, raw.rounds * 2 - 2) or raw.asked > raw.rounds * 2:
		return false
	if not raw.opened and raw.rounds > 0:
		return false
	# Solved is the sixth answer: the cartridge is ice in the cradle and the lamp lit. Before it, water on its stand.
	if raw.solved != (raw.asked == WHEEL.QUESTIONS.size()):
		return false
	if raw.solved:
		return _where(raw) == PARTS.IN_CRADLE and _phase(raw, "cartridge") == "frozen" and _phase(raw, "lamp") == "lit"
	return _where(raw) == PARTS.ON_STAND and _phase(raw, "cartridge") == "liquid" and _phase(raw, "lamp") == "dark"

## A save from an earlier build of this level (the old Core) starts it again at its entry, with the new parts. Modes,
## lessons, stars and completed levels are kept: they live outside this record.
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
	# A finished level loads solved: the cartridge locked in, the lamp lit, the Core running.
	if store.is_level_complete(ZONE, LEVEL):
		run.state[STATE_KEY] = solved_state()
		run.state.checkpoint_progress = store.normalize_checkpoint_progress({}, CHECKPOINTS, CHECKPOINTS)
		for id in CHECKPOINTS:
			run.state.checkpoint_progress = store.unlock_checkpoint(run.state.checkpoint_progress, id, CHECKPOINTS)
		run.state.checkpoint = "C0"
		run.state.erase("position")
		return
	run.state[STATE_KEY] = default_state()
	run.state.checkpoint_progress = store.normalize_checkpoint_progress({}, CHECKPOINTS, ["C0"])
	run.state.checkpoint = "C0"
	run.state.erase("position")
	# An old record starts again at the entry. On a first visit the explorer has just walked in, and stays there.
	_migrated = not first_visit

static func _locked_in(state: Dictionary) -> void:
	_put_part(state, "cartridge", "frozen")
	_put_part(state, "lamp", "lit")
	state.items[ITEM] = PARTS.IN_CRADLE

## The level's state after its puzzle is solved, for showing a finished level.
func solved_state() -> Dictionary:
	var state := default_state()
	state.opened = true
	state.rounds = WHEEL.ROUNDS.size()
	state.asked = WHEEL.QUESTIONS.size()
	state.solved = true
	_locked_in(state)
	return state

## The run's saved state with this level's part replaced by next (or by the current one). It is a copy.
func snapshot(next: Dictionary = {}) -> Dictionary:
	var value: Dictionary = _state if next.is_empty() else next
	var result := super.snapshot(value)
	result[RECORD] = VERSION
	var earned: Array = ["C0"]
	if value.opened:
		earned.append("C1")
	if value.asked >= 2:
		earned.append("C2")
	if value.asked >= 4:
		earned.append("C3")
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
		return "running"
	if _state.asked < _state.rounds * 2:
		return "questions"
	return "start" if _state.rounds == 0 else "wheel"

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

# ---------------------------------------------------------------- the water wheel

## Opens the screen at the first question not answered, or at the first round not finished. The first time lights C1.
func open_wheel() -> bool:
	if not _can_write() or _state.solved:
		return false
	if not _state.opened:
		var next := _state.duplicate(true)
		next.opened = true
		if not _commit(next):
			return false
	if not is_instance_valid(board):
		board = BOARD.new()
		board.name = "WaterWheel"
		board.round_finished.connect(_round_done)
		board.answered.connect(_answered)
		board.solved.connect(_gone_through)
	var rounds: int = _state.rounds
	var asked: int = _state.asked
	var question := asked if asked < rounds * 2 else -1
	return world.input_adapter.open_puzzle(board, func(): board.present(rounds, _reduced(), question), _wheel_left)

## A finished round is saved at once, while the screen is still open, and the world shows it: a third more of the cable
## is lit.
func _round_done(index: int) -> void:
	if _state.solved:
		return
	var next := _state.duplicate(true)
	next.rounds = maxi(next.rounds, index + 1)
	if board.wrong > 0:
		next.wrong = true
	if not _commit(next):
		return
	present()

## One of Finn's questions is answered (either way: a wrong answer is explained on the screen). The sixth is the Solve,
## saved at once with its outcome and events: the last gate was freezing, so the cartridge is ice, locked in the cradle,
## and the sun lamp is lit.
func _answered(id: String, right: bool) -> void:
	if _state.solved:
		return
	var index := -1
	for k in WHEEL.QUESTIONS.size():
		if WHEEL.QUESTIONS[k].id == id:
			index = k
	if index < 0:
		return
	var next := _state.duplicate(true)
	next.asked = maxi(next.asked, index + 1)
	if not right:
		next.missed = true
	if board.wrong > 0 or not right:
		next.wrong = true
	if next.asked < WHEEL.QUESTIONS.size():
		if _commit(next):
			present()
		return
	next.solved = true
	_locked_in(next)
	var entries: Array = [
		{"id": "four_changes", "event": "observe-freezing-circle", "members": ["freezing"]},
		{"id": "field_notes", "members": ["freezing"]},
		{"id": "frost_engineer", "event": "core_restart", "members": []}]
	if not next.missed:
		entries.append({"id": "lab_scholar", "event": "finn_six", "members": []})
	if next.wrong:
		entries.append({"id": "try_another_way", "members": []})
	var events: Array = _events(entries, "core")
	if not next.missed:
		events.append_array(_events([{"id": "clear_explanation", "event": "first_attempts", "members": []}], "finn"))
	var successes: Array = [
		{"puzzle": "restart_circle", "type": "freeze_the_cartridge", "topic": "freezing", "object": "frost_cartridge"}
	]
	if not _commit(next, successes, events):
		return
	_tour_due = true
	present()

## Out of the screen: the world again, where the tour and the story's Solve wait.
func _gone_through() -> void:
	world.input_adapter.close_panel()

## Left early: a wrong try still counts as a first try.
func _wheel_left() -> void:
	if not active() or _state.is_empty() or _state.wrong or _state.solved or not is_instance_valid(board) \
			or board.wrong == 0:
		return
	var next := _state.duplicate(true)
	next.wrong = true
	_commit(next)

## The Lens on the cartridge or on the Core: what it is looking at, or "".
func _looked_at() -> String:
	# not through the hall's walls
	if not LAYOUT.inside_hall(world.player.position):
		return ""
	for id in LAYOUT.AIMS:
		if _off_beam(LAYOUT.AIMS[id], LOOK_REACH) < LOOK_WIDTH:
			return id
	return ""

## The Lens on the cartridge or the Core opens the water wheel (world_input.gd look()).
func lens_look() -> bool:
	return not _state.is_empty() and not _state.solved and not _looked_at().is_empty() and open_wheel()

# ---------------------------------------------------------------- set piece 8 and the ending

## Set piece 8: the camera holds on the Core as it starts, then crosses the lands as the four changes run again, and
## comes back. Far stops are cut to, not glided to; Reduced Effects cuts every stop. Never after a load.
func _circle_tour() -> void:
	_tour_due = false
	if is_instance_valid(_tour):
		return
	_start = 0.0
	_think(STARTS)
	_sound("win")
	var stops: Array = [{"at": _screen(LAYOUT.CORE) - Vector2(0, 60), "hold": LAYOUT.START,
		"call": Callable(self, "_tour_stop").bind("The Core hums. The circle turns again.", "core", LAYOUT.CORE, "")}]
	for stop: Dictionary in LAYOUT.TOUR:
		stops.append(
			{
				"at": _screen(stop.at),
				"hold": 2.2,
				"cut": true,
				"call": Callable(self, "_tour_stop").bind(stop.caption, stop.id, stop.at, stop.heat)
			}
		)
	stops.append(
		{
			"at": _screen(LAYOUT.CORE) - Vector2(0, 40),
			"hold": 1.0,
			"cut": true,
			"call": Callable(self, "_tour_stop").bind("", "back", LAYOUT.CORE, "")
		}
	)
	_tour = TOUR.play(world, stops, "core_tour")
	if _tour:
		_tour.finished.connect(_tour_done)

## Shown on arriving at each stop of the tour (or all at once when it is skipped). heat: "in", "out" or "".
func _tour_stop(caption: String, id: String, at: Vector2, heat: String) -> void:
	_caption(caption)
	if not is_instance_valid(works):
		return
	works.show_land(at)
	works.show_caption(caption, heat)
	if id == "skybridge":
		works.show_rain(at)

func _tour_done() -> void:
	_tour = null
	_caption("")
	if is_instance_valid(works):
		works.show_caption("")
		works.hide_lands()

func _caption(line: String) -> void:
	world.input_adapter.feedback = line
	_said = line
	_note = NOTE_SECONDS if not line.is_empty() else 0.0

## A ground place as the camera sees it. Places in other levels are measured on their own ground.
func _screen(at: Vector2) -> Vector2:
	var height := float(world.raised_surface(at).get("height", 0)) if world.has_method("raised_surface") else 0.0
	return chunk.to_global(at - chunk.ground_origin - Vector2(0, height))

func _complete() -> bool:
	return not _state.is_empty() and _state.solved

func _completion_ready(state: Dictionary) -> bool:
	return not state.is_empty() and state.get("solved", false)

## True only while finish() is saving a level whose final state has been verified.
func completion_authorized() -> bool:
	return _pending_finish and active() and _complete()

## The level completes once the Core has started, the tour is over and the story's Solve (the ending) has been seen, or
## the story is off.
func _finish_due() -> bool:
	if not _complete() or store.is_level_complete(ZONE, LEVEL) or _tour_due or is_instance_valid(_tour) \
			or (_start >= 0 and _start < LAYOUT.START) or not world.input_adapter.modal.is_empty():
		return false
	var story: Node = world.input_adapter.get("story")
	return story == null or not story.enabled() or story.seen(REGION + ".solve")

## The game's ending: the level saved complete, the explorer back in it, every beacon awake, then the ending film and the
## completion panel.
func _finish_game() -> void:
	if not finish():
		_failed()
		return
	if store.enter_world_subregion(world, REGION):
		refresh_binding()
	var beacons: Variant = world.get("waypoints")
	if beacons != null and beacons.has_method("wake_all"):
		beacons.wake_all()
	_ending = true
	_ending_wait = 0.0
	var story: Node = world.input_adapter.get("story")
	_film_due = is_instance_valid(story) and story.enabled()

func _show_ending() -> bool:
	return world.input_adapter.open_provider_panel(
		self,
		_ending_intent,
		"completion.campaign_complete",
		{
			"title": "Phase Quest complete",
			"body": "The circle runs on its own now. Ice melts, water rises as vapor, clouds rain, the cold freezes it, and round again.\n\nAll three lands are awake. Walk anywhere you like.",
			"status": "%d / 18 stars" % store.total_stars(),
			"actions": [
				{"id": "return_world", "label": "Keep exploring", "enabled": true},
				{"id": "journal", "label": "Journal", "enabled": true}
			]
		}
	)

func _ending_intent(id: String, _payload: Dictionary) -> void:
	world.input_adapter.close_panel()
	if id == "journal":
		world.input_adapter.open_panel("journal")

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
	# The Core and its cartridge are opened with the Lens alone (lens_look), so only Finn is offered.
	return id == "finn"

func _caption_for(id: String) -> String:
	match id:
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
		"caption": _caption_for(chosen),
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
		"finn":
			_think(
				FINN_LINES[
					{"start": "before", "wheel": "wheel", "questions": "questions", "running": "after"}[_stage()]
				]
			)
	return true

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

## The picture of a state. Live: with the Core starting.
func _view(source: Variant = null) -> Dictionary:
	var state: Dictionary = _state if source == null else source
	var live: bool = source == null
	var solved: bool = state.get("solved", false)
	var view := {
		"core": "running" if solved else "dark",
		"lamp": "lit" if solved else "dark",
		"cradle": "locked" if solved else "empty",
		"cartridge": "" if solved else "liquid",
		"cartridge_words": "" if solved else "liquid",
		"cable": "lit" if solved else "dark",
		"cable_part": 1.0 if solved else float(state.get("rounds", 0)) / WHEEL.ROUNDS.size(),
		"finn": "waiting",
		"dim": 0.0
	}
	if not live:
		return view
	# The Core starting: the lamp lights at once, the arrows begin to turn, the cable lights from the Core outward.
	if solved and _start >= 0 and _start < LAYOUT.START * 0.5:
		view.cable = "dark"
		view.cable_part = clampf(_start / (LAYOUT.START * 0.5), 0.0, 1.0)
	return view

## Called when levels open or close: binds the save if the explorer is here, else shows the level from afar.
func sync_world_permissions() -> void:
	if world.active_chunk() == chunk:
		refresh_binding()
		if active() and not _state.is_empty():
			return
	# Seen from elsewhere: a finished level is running; any other shows its saved state or the start.
	if not is_instance_valid(works):
		return
	var view: Dictionary
	if store.is_level_complete(ZONE, LEVEL):
		view = _view(solved_state())
	else:
		var saved: Variant = store.world_record().get("attempts", {}).get(REGION, {}).get("attempt", {}).get("state", {}).get(STATE_KEY, {})
		view = _view(
			saved if saved is Dictionary and saved.has("components") and saved.components.has("core/cartridge") and _supported_state(saved) else default_state()
		)
	view.instant = true
	works.present(view)
	_place_aster()

## The Zone 3 professor figure stands on the dais's front, beside the Core.
func _place_aster() -> void:
	var cast: Variant = world.get("professors")
	if not cast is Array or cast.size() < 3 or not is_instance_valid(cast[2]):
		return
	if world.get("active_subregion_id") != REGION:
		return
	cast[2].visible = true
	cast[2].global_position = LAYOUT.PLACES.aster
	cast[2].elevation = float(world.raised_surface(LAYOUT.PLACES.aster).get("height", 180))

## Draws the level as its saved state says: things, ground and words. It changes no progress.
func present() -> void:
	if _state.is_empty():
		return
	super.present()
	if is_instance_valid(works):
		works.still = _reduced()
		works.present(_view())
	_place_aster()
	var task := "Aim the Lens at the Core (round %d of %d)" % [
		mini(_state.rounds + 1, WHEEL.ROUNDS.size()),
		WHEEL.ROUNDS.size()
	]
	if _stage() == "questions":
		task = "Aim the Lens at the Core and answer Finn (%d of %d)" % [_state.asked + 1, WHEEL.QUESTIONS.size()]
	if _state.solved:
		task = "The Core is running"
	chunk.quests = [{"at": points.cradle, "text": task, "state": "done" if _state.solved else "active"}]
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
	if _ending and is_instance_valid(world):
		if world.input_adapter.modal.is_empty() and world.input_adapter.allowed():
			_ending_wait += delta
			# The film waits for the achievement toasts, but not for ever.
			if _film_due:
				if active() and _ending_wait >= 0.5 \
						and (world.input_adapter.demonstration_ready() or _ending_wait >= FILM_PATIENCE):
					_film_due = false
					_ending_wait = 0.0
					world.input_adapter.open_story(REGION + ".ending")
			elif _ending_wait >= 0.5 and active() and _show_ending():
				_ending = false
		else:
			_ending_wait = 0.0
	if _fall_recovery:
		_retry = maxf(0, _retry - delta)
		if _retry == 0:
			_save_death()
		return
	if _live_attempt != _attempt:
		_live_attempt = _attempt
		_start = -1.0
		_tour_due = false
	# The Core goes on starting during the tour, and after the level is complete.
	var moving := _start >= 0 and _start < LAYOUT.START
	if _start >= 0 and _start < LAYOUT.START + 1.0:
		_start += delta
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
	if _tour_due and _state.solved and world.input_adapter.modal.is_empty():
		_circle_tour()
	_watch_device()
	_offer_lesson()
	_tell_mast()
	if _finish_due():
		_finish_game()
	present()

## Aster does not answer through the hall's walls.
func _professor_reachable() -> bool:
	return super._professor_reachable() and LAYOUT.inside_hall(world.player.position)

## Aster's lesson is offered once a visit, the first time the explorer comes near, after the story's scenes.
func _offer_lesson() -> void:
	if _offered == _attempt or _state.solved or _state.rounds > 0:
		return
	if world.player.position.distance_to(LAYOUT.PLACES.aster) >= 50 or not LAYOUT.inside_hall(world.player.position):
		return
	var input: Node = world.input_adapter
	if not input.work_allowed() or (world.has_method("fog_rolling") and world.fog_rolling()):
		return
	var story: Node = input.get("story")
	if is_instance_valid(story) and story.holds_lessons():
		return
	if input.open_lesson(TOPIC):
		_offered = _attempt

## What the mast is for. Never over another line.
func _tell_mast() -> void:
	if _mast_said >= MAST.size() or _state.solved or _note > 0 or not world.input_adapter.feedback.is_empty() \
			or not world.landmarks.sites.has(subregion_id):
		return
	var near: bool = world.player.position.distance_to(world.landmarks.sites[subregion_id].ground) < MAST_REACH
	# The second line follows the first, also if the explorer walks on.
	if near or _mast_said > 0:
		_think(MAST[_mast_said])
		_mast_said += 1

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

## Thermal and Cryo on the cartridge or the lamp: nothing changes, and the game says why, once for each press.
func _watch_device() -> void:
	var emitter: Node = world.input_adapter.emitter
	if not is_instance_valid(emitter) or not emitter.held or not emitter.available():
		_device_said = ""
		return
	if _state.solved:
		return
	var on := _looked_at()
	if on.is_empty():
		return
	var lines: Dictionary = {
		"cartridge": {"thermal": CARTRIDGE_HOT, "cryo": CARTRIDGE_COLD},
		"lamp": {"thermal": LAMP_HOT, "cryo": LAMP_COLD}
	}[on]
	var line: String = lines.get(store.selected_device_mode(), "")
	if line.is_empty() or line == _device_said:
		return
	_device_said = line
	_think(line)

func _sound(cue: String) -> void:
	var audio: Node = world.get_node_or_null("/root/GameAudio") if is_instance_valid(world) else null
	if audio:
		audio.play(cue)

# ---------------------------------------------------------------- falls and checkpoints

## Starts the return to a checkpoint after a fall in this level. False when the level is not active.
func recover_world_fall() -> bool:
	if not active() or _state.is_empty():
		return world.recover_world_checkpoint(world.access)
	world.input_adapter.stop_all("core_fall", true)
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
