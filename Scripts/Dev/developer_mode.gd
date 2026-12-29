class_name DeveloperMode
extends Node
## Developer mode: opens any level at any of its steps (developer_steps.gd), or its ending, to test a change. Settings shows no sign of it: five
## taps on the word "Settings" ask for the password (developer_panel.gd). It stays open until it is turned off or the
## game is closed.
##
## A test never touches the player's adventure: it runs on its own save file (SLOT), built from the level list. The
## player's own save is read again when developer mode is turned off, and always when the game starts.

const STEPS := preload("res://Scripts/Dev/developer_steps.gd")
const CONTENT := preload("res://Scripts/Content/Campaign/level_handoff.gd")
const REGIONS := preload("res://Scripts/Content/Campaign/world_subregions.gd")
const STORY := preload("res://Scripts/Content/Campaign/story.gd")
const DEMOS := preload("res://Scripts/Content/Learning/demonstrations.gd")
const DEVICE := preload("res://Scripts/Content/Save/phase_device_progress.gd")
const WAYPOINTS := preload("res://Scripts/Content/Campaign/world_waypoints.gd")

const WORLD := "res://World/CampaignWorld.tscn"
const TITLE := "res://UI/Menus/MainMenuPanel.tscn"
const SLOT := "user://phasequest_developer.save"
const REDUCED_EFFECTS := "level1_reduced_effects"

## SHA-256 of the password, so that the password is not readable in the project.
const PASSWORD := "ad95c108b18cd90e0abaafcf4cfa08817aabf82923f07c71f8746c7da58b1ca9"

## Zone 3's puzzles have their own screens: what opens each one.
const SCREENS := {
	"Z3L1": "open_board",
	"Z3L2": "open_sorter",
	"Z3L3": "open_maze",
	"Z3L4": "open_pipes",
	"Z3L5": "open_wipe",
	"Z3L6": "open_wheel"
}

## How a level is opened. START: as a player first meets it. "step1", "step2"...: beacon awake, scenes and lessons seen,
## the steps before it done, the explorer at its task. FINISH: the level is done, and what follows it plays (the card, a
## boat or lift ride, the ending).
const START := "start"
const STEP := "step"
const FINISH := "finish"
const WAIT_FRAMES := 900

## A level names its first task a moment after it opens.
const SETTLE_FRAMES := 30
var unlocked := false
var busy := false

## What went wrong with the last jump, or "".
var problem := ""
var _own_save := ""

## The one node of its kind, beside the autoloads, so it lives through a change of scene.
static func service(tree: SceneTree) -> Node:
	var found := tree.root.get_node_or_null("DeveloperMode")
	if found != null:
		return found
	var made: Node = (load("res://Scripts/Dev/developer_mode.gd") as GDScript).new()
	made.name = "DeveloperMode"
	made.process_mode = Node.PROCESS_MODE_ALWAYS
	tree.root.add_child(made)
	return made

func unlock(word: String) -> bool:
	if word.strip_edges().sha256_text() == PASSWORD:
		unlocked = true
	return unlocked

func _profile() -> Node:
	return get_node("/root/PlayerSave")

## True while the test save is in use.
func testing() -> bool:
	return not _own_save.is_empty()

## The step that how names ("step3" is the third), or {} for Start and Finish.
static func step_of(id: String, how: String) -> Dictionary:
	var steps: Array = STEPS.of(id)
	var place := how.trim_prefix(STEP).to_int() - 1 if how.begins_with(STEP) else -1
	return steps[place] if place >= 0 and place < steps.size() else {}

# ---------------------------------------------------------------- the test save

## A save in which every level before id is done. Zone, device and story follow from that, as they do for a player.
func build(id: String, how: String, from: Dictionary) -> Dictionary:
	var place := CONTENT.ORDER.find(id)
	var row: Dictionary = REGIONS.definition(id)
	var ready := how != START
	var scenes: Array = ["waypoint", "start", "clue"] + step_of(id, how).get("story", [])
	if how == FINISH and id != "Z3L6":
		scenes.append("solve")
	var completed := {}
	for i in place:
		completed[REGIONS.definition(CONTENT.ORDER[i]).completion_key] = true
	var awake: Array = CONTENT.ORDER.slice(0, place + int(ready))
	var extras := {DEVICE.SAVE_KEY: DEVICE.defaults(), WAYPOINTS.KEY: {"version": WAYPOINTS.VERSION, "awake": awake}}
	if from.get("extras", {}).has(REDUCED_EFFECTS):
		extras[REDUCED_EFFECTS] = from.extras[REDUCED_EFFECTS]
	# The very first level keeps no record at Start, so the game opens with its film.
	if place > 0 or ready:
		var record: Dictionary = STORY.record({})
		for scene: String in STORY.SCENES:
			var level := CONTENT.ORDER.find(scene.get_slice(".", 0))
			var past := scene == "prologue" or (level >= 0 and level < place)
			if ready and level == place:
				past = scene.get_slice(".", 1) in scenes
			if past:
				record.seen[scene] = true
				record.order.append(scene)
		extras[STORY.SAVE_KEY] = record
	if ready:
		# The first lesson of all, about the heat beam.
		if place == 0:
			extras.thermal_introduction_version = 1
		var seen := {}
		for demo: String in DEMOS.CATALOG:
			seen[demo] = true
		extras[DEMOS.SAVE_KEY] = {"version": DEMOS.VERSION, "seen": seen}
		var lessons := {}
		for milestone: Dictionary in DEVICE.MILESTONES.values():
			if milestone.zone == row.zone_id and milestone.level == int(row.level):
				lessons["%s:%d:%s" % [milestone.zone, milestone.level, milestone.lesson]] = true
		extras.lessons_seen = lessons
	var player := str(from.get("player_name", "")).strip_edges()
	return {
		"version": 1,
		"player_name": player if not player.is_empty() else "Tester",
		"completed": completed,
		"extras": extras,
		"active_run": {
			"zone": row.zone_id,
			"level": int(row.level),
			"state": {},
			"attempt_id": Crypto.new().generate_random_bytes(16).hex_encode(),
			"achievement_history_known": true
		}
	}

# ---------------------------------------------------------------- jumping

func jump(id: String, how: String) -> bool:
	var transition := get_node("/root/SceneTransition")
	if not unlocked or busy or transition.busy or not CONTENT.ORDER.has(id):
		return false
	if how not in [START, FINISH] and step_of(id, how).is_empty():
		return false
	busy = true
	problem = ""
	# Leaving the player's own adventure from inside the game: keep where the explorer stands.
	var scene := get_tree().current_scene
	if not testing() and scene != null and scene.scene_file_path == WORLD:
		_profile().save_world_location(scene)
	await transition.run(_enter.bind(id, how), true, WORLD)
	var world := get_tree().current_scene
	if problem.is_empty() \
			and (world == null or world.get("entry_authorized") != true or world.active_subregion_id != id):
		problem = "The level could not be opened."
	if problem.is_empty() and how != START:
		problem = await _arrive(world, id, how)
	busy = false
	if not problem.is_empty():
		push_warning("Developer mode: " + problem)
	return problem.is_empty()

## Behind the loading screen. The old scene goes first, so nothing in it hears about the new save.
func _enter(id: String, how: String) -> void:
	await _leave_scene()
	var profile := _profile()
	var from: Dictionary = profile.data
	if not testing():
		_own_save = profile.save_path
	profile.save_path = SLOT
	profile.read_only = false
	profile.recovered_backup = false
	profile.resume_requested = false
	profile.data = build(id, how, from)
	if not profile.save_profile():
		problem = "The test save could not be written."
		_restore()
		await get_node("/root/SceneTransition").change_scene(TITLE)
		return
	profile.session_active = true
	profile.world_entry_request = {"context": profile.menu_context(), "subregion": id}
	if await get_node("/root/SceneTransition").change_scene(WORLD) != OK:
		problem = "The world could not be opened."

func _leave_scene() -> void:
	get_tree().paused = false
	get_tree().unload_current_scene()
	await get_tree().process_frame
	await get_tree().process_frame

## The player's own save again.
func _restore() -> void:
	if not testing():
		return
	var profile := _profile()
	profile.save_path = _own_save
	_own_save = ""
	profile.session_active = false
	profile.resume_requested = false
	profile.world_entry_request = {}
	profile.load_profile()

## Hides developer mode again and, after a test, goes back to the title menu with the player's own save.
func turn_off() -> void:
	if busy:
		return
	unlocked = false
	if not testing():
		return
	busy = true
	await get_node("/root/SceneTransition").run(func():
		await _leave_scene()
		_restore()
		await get_node("/root/SceneTransition").change_scene(TITLE))
	busy = false

# ---------------------------------------------------------------- in the world

func _arrive(world: Node, id: String, how: String) -> String:
	for i in WAIT_FRAMES:
		if not is_instance_valid(world):
			return "The world was closed."
		if world.input_adapter.allowed() and world.input_adapter.modal.is_empty():
			break
		await get_tree().process_frame
	if how == FINISH:
		return _finish(world, id)
	var step := step_of(id, how)
	var provider: Node = world.active_chunk().runtime_provider
	var after: bool = step.get("scene", false) or step.get("walk", false)
	if after:
		# The scene plays as soon as the puzzle is solved, so the explorer goes to the last task before that.
		await STEPS.put(provider, STEPS.of(id)[STEPS.of(id).find(step) - 1], _profile(), world)
		if not to_task(world):
			return "No free place was found beside the task."
		await get_tree().process_frame
	if how != STEP + "1" and not await STEPS.put(provider, step, _profile(), world):
		return "The level refused this step."
	if after:
		return ""
	for i in SETTLE_FRAMES:
		STEPS.warm(provider, step) # Held until the explorer is there: a lift with nobody by it goes down again.
		await get_tree().process_frame
		if not is_instance_valid(world):
			return "The world was closed."
	if not to_task(world, STEPS.place(provider, step)):
		return "No free place was found beside the task."
	STEPS.warm(provider, step)
	if not SCREENS.has(id):
		return ""
	for i in WAIT_FRAMES:
		if not is_instance_valid(provider):
			return "The world was closed."
		if provider.call(SCREENS[id]):
			return ""
		await get_tree().process_frame
	return "The puzzle did not open."

## Puts the explorer beside the place of the current task (guide_service.gd), or at a given place.
func to_task(world: Node, place := Vector2.INF) -> bool:
	var next: Dictionary = world.guide.find() if is_instance_valid(world.get("guide")) else {}
	if next.is_empty() or world.player.carrying:
		return false
	var spot := place if place.is_finite() and world.valid_landing(place) else _beside(world, next.at)
	if not spot.is_finite():
		return false
	var id: String = world.access.region_at(spot)
	return world.activate(id, spot) and _profile().enter_world_subregion(world, id)

func _beside(world: Node, at: Vector2) -> Vector2:
	var provider: Node = world.active_chunk().runtime_provider
	# First where the object can be reached with nothing in between, then any free ground near it. A landing may be in
	# water, which is a fall, so the spot must be ground to walk on too.
	for clear in [true, false]:
		for far in [22.0, 28.0, 40.0, 56.0, 80.0, 110.0, 150.0]:
			for k in 16:
				var spot: Vector2 = at + Vector2.from_angle(PI * 0.5 + k * TAU / 16) * far
				if world.access.allowed(world.access.region_at(spot)) and world.valid_landing(spot) \
						and world.geometry.standable(spot, false, false) and not STEPS.cut_off(provider, spot) \
						and (not clear or world.world_contact_allowed(spot, at)):
					return spot
	return Vector2.INF

## Marks the level done as player_save.gd finish_level does, without asking whether its puzzle was solved. Only ever on
## the test save.
func _finish(world: Node, id: String) -> String:
	var profile := _profile()
	if not testing() or profile.save_path != SLOT:
		return "Only a test can be finished."
	if id == "Z3L6":
		# The Core plays its own ending once its state is solved.
		var core: Node = world.active_chunk().runtime_provider
		return "" if core._commit(core.solved_state()) else "The Core could not be solved."
	var row: Dictionary = REGIONS.definition(id)
	profile.data.completed[row.completion_key] = true
	profile._stage_completion_badge()
	profile._stage_device_evidence()
	profile.data = profile.WORLD_SAVE.migrate(profile.data)
	profile.data.active_run = {}
	if not profile.save_profile():
		return "The test save could not be written."
	profile.session_active = false
	profile.level_finished.emit(row.zone_id, int(row.level))
	return ""
