class_name WorldInput
extends Node
## Connects the player to the world: HUD buttons, keys, mouse and gamepad come in here, and lessons, story, puzzles
## and windows open from here. The HUD only shows, and the save, the device and the levels keep their own rules.

const EMITTER = preload("res://Scripts/World/Device/phase_device_emitter.gd")
const TEACHING = preload("res://Scripts/World/Learning/professor_content.gd")
const AIM_INPUT := preload("res://Scripts/World/Runtime/aim_input.gd")
const FILM_LIBRARY := preload("res://Scripts/UI/Films/film_library.gd")
const OVERLAYS = preload("res://Scripts/UI/WorldHUD/world_overlays.gd")
const REGIONS = preload("res://Scripts/Content/Campaign/world_subregions.gd")
const GLOW = preload("res://Scripts/World/Runtime/interaction_glow.gd")
const DEVELOPER_PANEL = preload("res://Scripts/Dev/developer_panel.gd")
const DEMO_PANEL = preload("res://Scripts/UI/Guides/demonstration_panel.gd")
const TARGET_2D = preload("res://Scripts/World/Device/phase_device_target_2d.gd")
const HEAT_PARTICLES = preload("res://Scripts/Content/Learning/heat_particles.gd")
const TEXT := preload("res://Scripts/UI/Theme/text_size.gd")
const DIAGRAM_BOARD = preload("res://Scripts/UI/Science/diagram_board.gd")
const FLOWCHART_BUILDER = preload("res://Scripts/UI/Science/flowchart_builder.gd")
const STORY_DIRECTOR = preload("res://Scripts/World/Runtime/story_director.gd")

const REDUCED_EFFECTS := "level1_reduced_effects"

## Pause, death screen and arrival title, drawn over the world under the shared panels.
var overlays: Control
var _falls_seen := 0
var _level_region := ""
var _level_name := ""
var world: Node
var profile: Node
var view: Control
var panels: Control
var emitter: Node
var modal := ""
var feedback := ""
var _context: Dictionary = {}
var glow: Node2D
var _stopping := false
var _fire_down := false
var _paused_before := false
var _clock := 0.0
var _focused := true
var _suspended := false
var _was_allowed := false
var guide_preview: Control
var map_screen: Control

## Settings, Edit controls: the player places and sizes the touch controls.
const CONTROL_EDITOR = preload("res://Scripts/UI/WorldHUD/control_editor.gd")
var control_editor: Control

## Hidden: five taps on the title of Settings, then a password (Scripts/Dev).
const DEVELOPER = preload("res://Scripts/Dev/developer_mode.gd")
var developer: Control
var _learning_provider: Node
var _learning_attempt := ""
var _learning_key := ""
var _learning_topic := ""
var _explanation: Dictionary = {}
var _deferred_explanations: Dictionary = {}
var _offered_intros: Dictionary = {}
var _panel_owner: Node
var _panel_handler: Callable

## First-use demonstrations. Waiting ids, the panel, and the interaction the first one held back.
const DEMOS = preload("res://Scripts/Content/Learning/demonstrations.gd")
var demo_panel: Control

## The film that played last (film_library.gd makes them).
var film: Control
var _films := FILM_LIBRARY.new()

## The Lens's particle view. Lens never fires: Fire with Lens selected opens this instead.
const PARTICLE_VIEW = preload("res://Scripts/UI/Science/particle_view.gd")
var particle_view: Control

## The diagram board and the flowchart builder, and the Journal record of both (5.4).
const JOURNAL = preload("res://Scripts/UI/Support/journal_book.gd")

## The page the Journal was left at to play something from it.
var _journal_at: Dictionary = {}
var diagram_board: Control
var flowchart_builder: Control

## The Zone 3 puzzle that is open (Scripts/UI/Puzzles), owned by its level, and what the level hears when it closes.
var puzzle: Control
var _puzzle_left: Callable

## What a level asked to hear about the open board: called with the result once it is checked correct.
var _tool_done: Callable
var _tool_replay := false
var _demo_queue: Array[String] = []
var _demo_resume := ""
var _demo_was_carrying := false
var _demo_falls := 0

## Leave on completion: the completion card and the move to the next level.
const HANDOFF = preload("res://Scripts/World/Runtime/level_handoff.gd")
var handoff: Node

## The story: the director picks scenes; this script opens them like any other panel.
const STORY = preload("res://Scripts/Content/Campaign/story.gd")
var story: Node
var _story_id := ""
var _story_lines: Array = []
var _story_page := 0

## Where the player aims and whether they fire: Fire stick, gamepad, mouse or key.
var aim_input := AIM_INPUT.new()

## A puzzle screen that has opened fully hides the whole view behind its opaque background (puzzle_screen.gd _draw fills
## its rect with BACK first, and close_screen hides it at once, with no fade). The world's pictures are not drawn then:
## they are hidden in the RenderingServer only, so every node keeps running, keeps its own visible flag and gets no
## visibility change, and the world looks the same when the screen closes. A phone drew the world under the puzzle at
## full cost (53 fps with Reduced Effects off).
var _world_covered := false

## Connects this object to the parts of the game it works with. Call it once, before use.
func bind(host: Node, store: Node, hud: Control, support: Control) -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	world = host
	profile = store
	view = hud
	panels = support
	emitter = EMITTER.new()
	emitter.name = "Emitter"
	add_child(emitter)
	emitter.bind(world.player, profile, device_allowed)
	view.preview_input = true # Exactly one raw touch acquisition surface, no old TouchControls/FireInput.
	view.movement_preview.connect(_move)
	view.hold_preview.connect(_hold)
	view.aim_preview.connect(_aim_stick)
	view.zoom_requested.connect(_zoom)
	view.mode_requested.connect(select_mode)
	view.selector_canceled.connect(cancel_selector)
	view.action_requested.connect(action)
	panels.intent_requested.connect(_panel_intent)
	panels.title_knocked.connect(open_developer)
	profile.changed.connect(_profile_changed)
	profile.restored.connect(_restored)
	world.subregion_changed.connect(_district_changed)
	overlays = OVERLAYS.new()
	overlays.name = "WorldOverlays"
	panels.get_parent().add_child(overlays)
	view.arrival = overlays.arrival
	panels.get_parent().move_child(overlays, panels.get_index())
	overlays.bind(world)
	overlays.pause_chosen.connect(_pause_choice)
	world.subregion_changed.connect(overlays.arrive)
	overlays.arrive.call_deferred(str(world.get("active_subregion_id")))
	_falls_seen = int(world.get("fall_count")) if world.get("fall_count") != null else 0
	_demo_falls = _falls_seen
	demo_panel = DEMO_PANEL.new()
	demo_panel.name = "DemonstrationPanel"
	panels.get_parent().add_child(demo_panel)
	demo_panel.finished.connect(_demo_finished)
	particle_view = PARTICLE_VIEW.new()
	particle_view.name = "ParticleView"
	panels.get_parent().add_child(particle_view)
	particle_view.closed.connect(_lens_closed)
	diagram_board = DIAGRAM_BOARD.new()
	diagram_board.name = "DiagramBoard"
	panels.get_parent().add_child(diagram_board)
	diagram_board.closed.connect(_tool_closed)
	diagram_board.checked.connect(_diagram_checked)
	flowchart_builder = FLOWCHART_BUILDER.new()
	flowchart_builder.name = "FlowchartBuilder"
	panels.get_parent().add_child(flowchart_builder)
	flowchart_builder.closed.connect(_tool_closed)
	flowchart_builder.checked.connect(_flowchart_checked)
	handoff = HANDOFF.new()
	handoff.name = "LevelHandoff"
	add_child(handoff)
	handoff.bind(self, world, profile, panels.get_parent())
	story = STORY_DIRECTOR.new()
	story.name = "StoryDirector"
	add_child(story)
	story.bind(self, world, profile)
	refresh()

## Whether the player's input reaches the world now: nothing open, not paused, app in front.
func allowed() -> bool:
	return is_instance_valid(world) and world.is_node_ready() and _focused and not _suspended \
			and world.player_controls_allowed()

## Work in a level starts when its beacon is awake. Moving, pausing, help and leaving never wait for it.
func work_allowed() -> bool:
	return not is_instance_valid(world) or not world.has_method("waypoint_ready") or world.waypoint_ready()

## Whether the Phase Device may be used now.
func device_allowed() -> bool:
	return allowed() and work_allowed()

## Whether a thing can be used before the level's beacon is awake (leaving, help, the beacon itself).
static func free_in_fog(record: Dictionary) -> bool:
	return record.get("leaving", false) \
			or str(record.get("key", "")).get_slice(":", 1) in ["professor", "help", "exit", "waypoint"]

func _move(value: Vector2) -> void:
	if is_instance_valid(world):
		world.player.set_touch_movement(value if allowed() else Vector2.ZERO)

## Looking nearer or wider needs no permission. It changes nothing in the world.
func _zoom(step: int) -> void:
	if modal.is_empty() and is_instance_valid(world.pixel_camera):
		world.pixel_camera.zoom(step)

func _hold(id: String, held: bool) -> void:
	if id == "run":
		world.player.set_touch_sprinting(held and allowed() and not world.player.carrying)
	elif id == "fire":
		aim_input.key_fire = held
		_steer()

func _aim_stick(value: Vector2) -> void:
	aim_input.stick = value
	_steer()

func _steer() -> void:
	if not is_instance_valid(emitter) or not is_instance_valid(world) or not is_instance_valid(view):
		return
	var wanted := aim_input.wanted(world.player, view.AIM_DEAD, view.FIRE_AT, _fire_down)
	var ok := allowed()
	emitter.fire_hint = wanted[2]
	emitter.set_aim(wanted[0] if ok else Vector2.ZERO)
	_fire(bool(wanted[1]) and ok)

func _fire(held: bool) -> void:
	if held:
		if _fire_down:
			return
		_fire_down = true
		# The first use of a mode shows what it does. Nothing fires; the next press does.
		if allowed() and emitter.available() \
				and request_demonstration(DEMOS.for_mode(str(profile.selected_device_mode()))):
			return
		if str(profile.selected_device_mode()) == "lens":
			if allowed() and emitter.available():
				look()
			return
		if allowed() and emitter.available() and not emitter.requires_release \
				and not world.player.device_rig.requires_release:
			emitter.press()
	elif _fire_down:
		_fire_down = false
		emitter.release()

## Lets go of every control and ends a shot. cancel_motion also ends a jump or an action.
func stop_all(cause: String, cancel_motion := false) -> void:
	if _stopping or not is_instance_valid(view):
		return
	_stopping = true
	view.reset_preview()
	_fire_down = false
	aim_input.clear()
	if is_instance_valid(emitter):
		emitter.set_aim(Vector2.ZERO)
	if is_instance_valid(emitter):
		emitter.interrupt(cause)
		emitter.release()
	world.player.set_touch_movement(Vector2.ZERO)
	world.player.set_touch_sprinting(false)
	if cancel_motion and world.player.is_node_ready():
		world.player.cancel_motion()
	_stopping = false

## Ends a shot, a jump or an action under way, and leaves the joystick and Run in the player's hand.
func stop_work(cause: String) -> void:
	if is_instance_valid(emitter):
		emitter.interrupt(cause)
	var actor: Node = world.player
	if actor.is_node_ready() \
			and (actor.jump_elapsed >= 0 or actor.action_elapsed >= 0 or actor.context_progress >= 0) \
			and world.get("_left_chunk") == null:
		actor.cancel_motion()

## Sets the device to a mode, if it is open.
func select_mode(mode: String) -> void:
	if not allowed() or not profile.is_device_mode_unlocked(mode):
		return
	emitter.interrupt("mode_change")
	if not profile.select_device_mode(mode):
		feedback = profile.last_error
	else:
		feedback = ""
	refresh()

## Drops a mode choice the player has not finished.
func cancel_selector() -> void:
	# Cancel other pending mode touches too; releasing one cannot commit after center cancel.
	for id in view.pointers.keys():
		if view.pointers[id] in ["thermal", "cryo", "lens"]:
			view.route_touch(id, Vector2.ZERO, false, true)
	view.preview_mode = ""
	feedback = ""
	view.labels.feedback.text = ""

func _profile_changed() -> void:
	if is_instance_valid(emitter):
		emitter.interrupt("profile_changed")
	refresh()

func _restored() -> void:
	close_panel()
	_deferred_explanations.clear()
	_offered_intros.clear()
	_demo_queue.clear()
	_demo_resume = ""
	stop_all("profile_restored", true)
	refresh()

func _district_changed(id: String) -> void:
	if is_instance_valid(_learning_provider) and _learning_provider.subregion_id != id:
		interrupt_learning()
	elif modal == "provider" and _panel_owner != world.learning_provider():
		interrupt_learning()

## Closes a lesson or question when the explorer leaves its level.
func interrupt_learning() -> void:
	if modal in ["lesson", "explanation", "provider", "stillwater_prediction", "canal_prediction"]:
		close_panel()

func _current_context() -> Dictionary:
	var chunk: Node = world.active_chunk()
	if chunk == null:
		return {}
	var record: Dictionary = world.waypoint_context() if world.has_method("waypoint_context") else {}
	if record.is_empty():
		record = chunk.context_record().duplicate()
	if not record.is_empty() and not work_allowed() and not free_in_fog(record):
		record.caption = "Wake the beacon first"
		record.enabled = false
		record.allowed = work_allowed
	var target = record.get("target")
	if not is_instance_valid(target) or not target is Node2D or not target.is_inside_tree() \
			or target.is_queued_for_deletion():
		return {}
	if not chunk.is_ancestor_of(target) or str(record.get("key", "")).is_empty():
		return {}
	record.identity = chunk.chunk_id + ":" + str(target.get_instance_id()) + ":" + str(record.key)
	return record

## Uses the object the HUD names. Everything is checked again first: the world may have changed since it was drawn.
func interact() -> bool:
	if not allowed():
		return false
	var current := _current_context()
	if current.is_empty() or current.get("key") != _context.get("key") \
			or current.target != _context.get("target") or not current.get("enabled", false):
		return false
	var invoke: Callable = current.get("invoke", Callable())
	if not invoke.is_valid():
		return false
	# Recheck domain predicate at release, not only the last rendered state.
	var gate: Callable = current.get("allowed", Callable())
	if not gate.is_valid() or not gate.call():
		return false
	# The first time with this kind of object, its demonstration plays first; the same action follows when it closes.
	if request_demonstration(DEMOS.for_context(str(current.key))):
		_demo_resume = str(current.identity)
		return false
	var result: bool = invoke.call()
	refresh()
	return result

## One HUD action by its id: jump, interact, guides, journal, pause or map.
func action(id: String) -> void:
	if not allowed():
		return
	match id:
		"jump":
			world.player.request_jump()
		"interact":
			interact()
		"guides":
			open_panel("guides")
		"journal":
			open_panel("journal")
		"pause":
			open_panel("pause")
		"map":
			open_map()

## Collects what the HUD shows now and hands it over in one record.
func refresh() -> void:
	if not is_instance_valid(view) or not view.is_node_ready() or not is_instance_valid(world.player):
		return
	var chunk: Node = world.active_chunk()
	_context = _current_context()
	var actor: Node2D = world.player
	var enabled := allowed()
	var quests: Array = chunk.quests if chunk else []
	if chunk and not work_allowed():
		quests = [{"text": "Wake the beacon", "state": "active"}] + quests.map(
			func(quest): return {"text": quest.text, "state": "blocked"}
		)
	# With every task done, the line names the way on. A finished level has no task of its own any more.
	var way_on: String = world.guide.extra_task() if world.get("guide") != null else ""
	var finished: bool = not way_on.is_empty() and world.guide.target.kind == "next"
	if finished:
		quests = [{"text": way_on, "state": "active"}]
	elif not way_on.is_empty():
		quests = quests + [{"text": way_on, "state": "active"}]
	var context_point: Vector2 = _context.target.get_global_transform_with_canvas().origin if not _context.is_empty() else view.size / 2
	var context_gate: Callable = _context.get("allowed", Callable())
	# The head: the drawn sprite's centre, less about 40% of its drawn height (frames have room around the figure).
	var head: Vector2 = actor.get_global_transform_with_canvas().origin
	var sprite = actor.get("animated_sprite")
	if sprite is AnimatedSprite2D and sprite.sprite_frames != null:
		var frame: Texture2D = sprite.sprite_frames.get_frame_texture(sprite.animation, sprite.frame)
		var drawn: Transform2D = sprite.get_global_transform_with_canvas()
		head = drawn.origin - Vector2(0, (frame.get_height() if frame else 160.0) * drawn.get_scale().y * 0.4)
	# The top of what the explorer holds overhead, or the head.
	var crown := head
	if actor.carrying:
		for held in actor.get_node("CarriedModule").get_children():
			if not held is Sprite2D or held.texture == null or not held.has_meta("carry_grip") \
					or not held.has_meta("pixel"):
				continue
			var extent: Vector2 = held.texture.get_size()
			crown.y = minf(
				crown.y,
				(held.get_global_transform_with_canvas() * Rect2(held.offset - extent / 2, extent)).position.y
			)
	var region: String = str(world.get("active_subregion_id"))
	if region != _level_region:
		_level_region = region
		_level_name = str(REGIONS.definition(region).get("name", ""))
	var level_name: String = _level_name
	var tracker: Dictionary = chunk.get_meta("tracker", {}) if chunk and work_allowed() and not finished else {}
	var usable: bool = enabled and _context.get("enabled", false) and context_gate.is_valid() and context_gate.call()
	var covered: bool = not modal.is_empty() or not _focused or _suspended or world.dead or world.hp <= 0
	view.present(
		{
			"device": profile.device_state(),
			"quests": quests,
			"quest_title": level_name if not level_name.is_empty() else "Current objective",
			"goal": STORY.goal(region),
			"tracker": tracker,
			"player_head": head,
			"player_crown": crown,
			"feedback": feedback,
			"feedback_kind": (world.puzzle_feedback.kind_on_line() if world.get("puzzle_feedback") else ""),
			"modal": covered,
			"run_enabled": enabled and not actor.carrying,
			"jump_enabled": enabled and not actor.carrying and actor.jump_elapsed < 0 and actor.action_elapsed < 0 and actor.context_progress < 0,
			"fire_enabled": enabled and emitter.available() and not emitter.requires_release and not actor.device_rig.requires_release,
			"context": _context.get("caption", ""),
			"context_key": str(_context.get("identity", "")),
			"context_enabled": usable,
			"context_at": context_point,
			"reduced_effects": profile.data.get("extras", {}).get("level1_reduced_effects", false),
			"minimap": {
				"heading": Vector2.DOWN.angle_to(Vector2.RIGHT.rotated(actor.DIRECTIONS.find(actor._facing) * PI / 4))
			}
		}
	)
	# The object itself glows, and the HUD writes the action above it.
	if not is_instance_valid(glow):
		glow = GLOW.new()
		glow.bind(world, view)
		world.add_child(glow)
	glow.offer("" if covered else str(_context.get("identity", "")), _context.get("target"), usable)

## A short scene (camera_tour.gd): controls and the HUD rest, but the world keeps running, so water moves and
## wheels turn. Nothing is paused. Panels and explanations wait until it ends.
func begin_cutscene(kind: String) -> bool:
	if not modal.is_empty() or not allowed():
		return false
	_paused_before = get_tree().paused
	stop_all("cutscene", true)
	modal = kind
	refresh()
	return true

## Gives control back after begin_cutscene() of the same kind.
func end_cutscene(kind: String) -> void:
	if modal != kind:
		return
	modal = ""
	stop_all("cutscene_end")
	refresh()

func _begin_modal(kind: String) -> void:
	if modal.is_empty():
		_paused_before = get_tree().paused
	stop_all("modal", true)
	modal = kind
	get_tree().paused = true
	refresh()

## Opens a lesson of the current level.
func open_lesson(topic: String, milestone_id: String = "") -> bool:
	var provider: Node = world.learning_provider()
	if not allowed() or provider == null or not provider.active():
		return false
	var content: Dictionary = provider.lesson(topic)
	if not content.get("available", false):
		return false
	_learning_provider = provider
	_learning_attempt = provider.achievement_events.attempt_id
	_learning_key = milestone_id
	_learning_topic = topic
	_begin_modal("lesson")
	panels.open_panel(
		"guides.library",
		{
			"title": content.title,
			"speaker": content.role,
			"expression": "explaining",
			"body": "\n\n".join(content.paragraphs),
			"search": false,
			"rows": [],
			"actions": [{"id": "lesson_ack", "label": "Continue", "enabled": true}]
		}
	)
	return true

## Opens a level's first lesson once the fog, the story and other panels are out of the way.
func offer_intro(topic: String, milestone_id: String) -> void:
	# The player sees the fog lift before a panel stops the world.
	if not work_allowed() or (world.has_method("fog_rolling") and world.fog_rolling()):
		return
	# The level's story Start, and any scene waiting, come before its first lesson.
	if is_instance_valid(story) and story.holds_lessons():
		return
	var attempt: String = profile.data.active_run.get("attempt_id", "")
	var key := attempt + ":" + milestone_id
	if not _offered_intros.has(key) and open_lesson(topic, milestone_id):
		_offered_intros[key] = true

func pending_feedback(include_deferred := false) -> Dictionary:
	# Retain provider overrides for existing adapters with injected teaching contracts.
	var provider: Node = world.learning_provider()
	for entry: Dictionary in profile.pending_explanations():
		if not include_deferred and _deferred_explanations.has(entry.type):
			continue
		var authored: Dictionary = {}
		if provider != null \
				and TEACHING.region_for(entry.instance_id.get_slice(":", 0), entry.instance_id.get_slice(":", 1).to_int()) == provider.subregion_id:
			authored = provider.contract.get("explanations", {})
		var content := TEACHING.explanation(entry, authored)
		if content.get("available", false):
			return content
	return {}

func _show_pending_explanation(include_deferred := false) -> void:
	if world.demonstration_mode or world.player.jump_elapsed >= 0 or world.player.action_elapsed >= 0 \
			or world.player.carrying:
		return
	if profile.WORLD_SAVE.truth(profile.data.active_run.get("state", {}).get("death_pending")):
		return
	var content := pending_feedback(include_deferred)
	if content.is_empty():
		return
	_explanation = content
	_begin_modal("explanation")
	panels.open_panel(
		"guides.library",
		{
			"title": "What changed?",
			"speaker": content.role,
			"expression": "explaining",
			"body": content.text,
			"dialogue": true,
			"search": false,
			"rows": [],
			"actions": [{"id": "explanation_ack", "label": "Understood", "enabled": true}]
		}
	)

func _dismiss_panel() -> void:
	if modal in ["lens", "lens_replay"]:
		_lens_closed()
		return
	if modal in ["diagram", "flowchart"]:
		_tool_closed()
		return
	if modal == "puzzle":
		_puzzle_closed()
		return
	if modal == "controls":
		open_panel("settings")
		return
	if modal == "developer":
		developer.go_back()
		return
	if modal in ["demonstration", "demonstration_replay"]:
		_demo_finished(demo_panel.demo_id, "back" if modal == "demonstration_replay" else "skip")
		return
	if modal == "completion":
		handoff._chosen("stay" if handoff.card.can_go else "close")
		return
	if modal in ["story", "story_replay"]:
		_end_story()
		return
	if modal == "explanation":
		_deferred_explanations[_explanation.type] = true
	close_panel()

## Closes whatever is open and gives control back to the world.
func close_panel() -> void:
	if modal.is_empty():
		return
	if is_instance_valid(demo_panel):
		demo_panel.close()
	if is_instance_valid(film):
		film.close()
	if is_instance_valid(particle_view):
		particle_view.close()
	if is_instance_valid(diagram_board):
		diagram_board.close()
	if is_instance_valid(flowchart_builder):
		flowchart_builder.close()
	if is_instance_valid(puzzle):
		puzzle.close_screen()
	puzzle = null
	_puzzle_left = Callable()
	if is_instance_valid(handoff) and modal == "completion":
		handoff.card.close()
	if is_instance_valid(story):
		story.scene_closed()
	_clear_preview()
	_drop_map()
	_drop_control_editor()
	_panel_owner = null
	_panel_handler = Callable()
	_learning_provider = null
	_learning_attempt = ""
	_learning_key = ""
	_learning_topic = ""
	_explanation = {}
	panels.hide()
	modal = ""
	get_tree().paused = _paused_before
	stop_all("modal_closed")
	refresh()
	if is_instance_valid(overlays):
		overlays.hide_pause()
		overlays.resume_arrival()

## Demonstrations play only in a window, like the fall scene, so headless route checks keep their timing. A check
## that tests demonstrations sets the world meta "force_demonstrations".
func demonstrations_enabled() -> bool:
	if not is_instance_valid(world) or world.demonstration_mode or world.get("development_preview") == true:
		return false
	return DisplayServer.get_name() != "headless" or world.get_meta("force_demonstrations", false)

## Queues a demonstration the save has not seen. True when it was queued, so the caller holds its action back.
func request_demonstration(id: String) -> bool:
	if id.is_empty() or not demonstrations_enabled() or DEMOS.definition(id).is_empty():
		return false
	if not DEMOS.supported(profile.data.get("extras", {})) or DEMOS.seen(profile.data, id):
		return false
	if not _demo_queue.has(id):
		_demo_queue.append(id)
	return true

## Nothing else on screen and nothing in motion: no panel, lesson, toast, arrival title, fall, jump, action or
## fog lifting.
func demonstration_ready() -> bool:
	if not modal.is_empty() or not allowed() or world.dead or world.hp <= 0 or world.get("_falling") == true:
		return false
	var actor: Node = world.player
	if actor.jump_elapsed >= 0 or actor.action_elapsed >= 0 or actor.context_progress >= 0:
		return false
	if world.has_method("fog_rolling") and world.fog_rolling():
		return false
	if is_instance_valid(overlays) and (overlays.arrival.visible or overlays.death_layer.visible):
		return false
	var toast: Node = profile.get_node_or_null("AchievementToast")
	if toast != null and toast.has_node("Banner") and toast.get_node("Banner").visible:
		return false
	return pending_feedback().is_empty()

## Records the demonstration as seen when it opens, so a reload in the middle never shows it twice.
func _open_demonstration(id: String) -> void:
	var extras: Dictionary = profile.data.extras
	var previous: Variant = extras.get(DEMOS.SAVE_KEY)
	var record: Dictionary = DEMOS.record(extras).duplicate(true)
	record.seen[id] = true
	extras[DEMOS.SAVE_KEY] = record
	if not profile.save_profile():
		# Not saved: it still plays now and may play once more later. Nothing else depends on it.
		if previous == null:
			extras.erase(DEMOS.SAVE_KEY)
		else:
			extras[DEMOS.SAVE_KEY] = previous
	_begin_modal("demonstration")
	demo_panel.present(id, profile.data.extras.get(REDUCED_EFFECTS, false))

## A story scene: one line at a time in the dialogue box, with the speaker's portrait. A click anywhere goes on
## (tap_prompt.gd). replay: from the Field Log in the Journal; it records nothing and returns to the Journal.
func open_story(id: String, replay := false) -> bool:
	var lines: Array = STORY.lines_for(id, profile.data, str(profile.data.get("player_name", "Explorer")))
	if lines.is_empty():
		return false
	_story_id = id
	_story_lines = lines
	_story_page = 0
	if replay:
		panels.hide()
		modal = "story_replay"
	else:
		if not FILM_LIBRARY.is_trip(id):
			story.mark_seen(id)
		_begin_modal("story")
		story.scene_opened(id)
	_story_show()
	return true

func _story_show() -> void:
	var line: Array = _story_lines[_story_page]
	var replay := modal == "story_replay"
	story.line_shown(line)
	if FILM_LIBRARY.has_film(_story_id):
		_film(_story_id).show_page(
			_story_page,
			str(line[1]),
			_story_lines.size(),
			profile.data.extras.get(REDUCED_EFFECTS, false),
			replay
		)
		return
	panels.open_panel(
		"guides.library",
		{
			"title": str(STORY.scene(_story_id, profile.data).get("title", "")),
			"speaker": str(line[0]),
			"expression": str(line[2]) if line.size() > 2 else "neutral",
			"body": str(line[1]),
			"dialogue": true,
			"search": false,
			"rows": [],
			"reduced": profile.data.extras.get(REDUCED_EFFECTS, false),
			"actions": [{"id": "story_next", "label": "Continue", "enabled": true, "tap": true}]
		}
	)

## The film of a scene, ready to show its first page.
func _film(id: String) -> Control:
	film = _films.film_for(id, panels.get_parent(), _story_next)
	if id != FILM_LIBRARY.PROLOGUE:
		# The first rides are part of the story, and Pip is on both.
		film.with_pip = not FILM_LIBRARY.is_trip(id) or story.pip_present()
	return film

## The boat or the lift as a film, in place of a ride drawn in the world. The first crossing tells the story; any later
## one is a single shot. False when no story plays here (headless checks): the carrier then glides over as before.
func open_crossing(connection: String, reverse: bool) -> bool:
	if not FILM_LIBRARY.RIDES.has(connection) or not modal.is_empty() or not is_instance_valid(story) or not story.enabled():
		return false
	var ride: Array = FILM_LIBRARY.RIDES[connection]
	return open_story(ride[2] if reverse else (ride[1] if STORY.seen(profile.data, ride[0]) else ride[0]))

func _story_next() -> void:
	if not modal in ["story", "story_replay"]:
		return
	_story_page += 1
	if _story_page >= _story_lines.size():
		_end_story()
	else:
		_story_show()

func _end_story() -> void:
	var replay := modal == "story_replay"
	# The boat or the lift has arrived: the explorer is put ashore behind the film, before it closes.
	if not replay and world.has_method("land_crossing"):
		world.land_crossing()
	if is_instance_valid(film):
		film.close()
	_story_id = ""
	_story_lines = []
	_story_page = 0
	if is_instance_valid(story):
		story.scene_closed()
	if replay:
		modal = "journal"
		open_panel("journal")
	else:
		close_panel()

## The completion card pauses the world like any panel (level_handoff.gd fills it).
func open_completion() -> void:
	_begin_modal("completion")

## From the Journal: the same clip with Watch again and Back. Back returns to the Journal.
func replay_demonstration(id: String) -> bool:
	if DEMOS.definition(id).is_empty() or not DEMOS.seen(profile.data, id):
		return false
	panels.hide()
	modal = "demonstration_replay"
	return demo_panel.present(id, profile.data.extras.get(REDUCED_EFFECTS, false), true)

## Lens: what the explorer looks at, as a particle view sample (particle_view.gd). A level may name its own samples with
## lens_sample(player) -> Dictionary on its provider; otherwise the nearest device target in front shows its change.
func lens_sample() -> Dictionary:
	var provider: Node = world.learning_provider()
	if provider != null and provider.has_method("lens_sample"):
		var named: Dictionary = provider.lens_sample(world.player)
		if not named.is_empty():
			return named
	var muzzle: Node2D = world.player.device_muzzle()
	var best: Node2D = null
	var best_distance := INF
	for target in get_tree().get_nodes_in_group(TARGET_2D.TARGET_GROUP):
		if not target is TARGET_2D or not target.belongs_to(world, profile):
			continue
		var offset: Vector2 = target.global_position - muzzle.global_position
		if offset.length() > emitter.RANGE or absf(emitter.facing.angle_to(offset)) > emitter.HALF_CONE:
			continue
		if offset.length() < best_distance:
			best = target
			best_distance = offset.length()
	if best == null:
		return {}
	var process := str(best.definition().get("process", ""))
	if process == "boiling":
		process = "evaporation"
	return {"title": "Lens", "change": process}

## Opens the particle view on what the explorer faces, or says there is nothing to look at. A level may open something
## of its own instead (Z3L1: the particle board) with lens_look() -> bool.
func look() -> bool:
	if not modal.is_empty():
		return false
	# A quick push looks at once, before the emitter's next tick turns the explorer.
	if emitter.aiming():
		emitter.facing = emitter.aim
	var provider: Node = world.learning_provider()
	if provider != null and provider.has_method("lens_look") and provider.lens_look():
		return true
	var sample := lens_sample()
	if sample.is_empty():
		feedback = "Nothing to look at here. Face a sample and look again."
		refresh()
		return false
	return open_lens(sample)

## The particle view on one sample, for the Lens and for a level's explanation card.
func open_lens(sample: Dictionary) -> bool:
	if not modal.is_empty():
		return false
	_begin_modal("lens")
	if not particle_view.present(sample, profile.data.extras.get(REDUCED_EFFECTS, false)):
		close_panel()
		return false
	feedback = ""
	# The Journal keeps what was looked at; the first look earns A Closer Look.
	var seen := str(sample.get("change", sample.get("state", "")))
	if not HEAT_PARTICLES.record(profile.data.extras).looked.has(seen):
		HEAT_PARTICLES.remember_look(profile.data.extras, seen)
		profile.save_profile()
	profile.record_achievement_progress("closer_look", "lens", [], world)
	return true

func _lens_closed() -> void:
	if modal == "lens":
		close_panel()
	elif modal == "lens_replay":
		particle_view.close()
		modal = "journal"
		open_panel("journal")

## Opens a Zone 3 puzzle on its own screen. The level owns the screen and listens to its signals; start() presents it,
## and left() is called when the player closes it. The world waits behind it like any panel.
func open_puzzle(screen: Control, start: Callable, left := Callable()) -> bool:
	if not modal.is_empty() or not allowed():
		return false
	if screen.get_parent() == null:
		panels.get_parent().add_child(screen)
		screen.closed.connect(_puzzle_closed)
	_begin_modal("puzzle")
	puzzle = screen
	_puzzle_left = left
	start.call()
	# The view closes in on the block: the screen grows out of its middle.
	if not screen.reduced:
		screen.pivot_offset = screen.size / 2
		screen.scale = Vector2.ONE * .7
		screen.modulate.a = 0.0
		var tween := screen.create_tween().set_parallel()
		tween.tween_property(screen, "scale", Vector2.ONE, .3).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tween.tween_property(screen, "modulate:a", 1.0, .18)
	return true

func _puzzle_closed() -> void:
	if modal != "puzzle":
		return
	var left := _puzzle_left
	close_panel()
	if left.is_valid():
		left.call()

## Opens the diagram board for a level (Z3L3, Z3L5). done(result, placed) is called once it is checked correct;
## the diagram is then kept for the Journal.
func open_diagram(done: Callable, start := {}, heading := "Change-of-state diagram") -> bool:
	if not modal.is_empty():
		return false
	_tool_done = done
	_tool_replay = false
	_begin_modal("diagram")
	diagram_board.present(start, false, heading)
	return true

## Opens a flowchart of heat_particles.gd for a level (Z3L4, Z3L6). done(result, placed) as for the diagram.
func open_flowchart(id: String, done: Callable) -> bool:
	if not modal.is_empty() or not HEAT_PARTICLES.FLOWCHARTS.has(id):
		return false
	_tool_done = done
	_tool_replay = false
	_begin_modal("flowchart")
	return flowchart_builder.present(id)

func _diagram_checked(result: Dictionary, placed: Dictionary) -> void:
	if not result.correct or _tool_replay:
		return
	HEAT_PARTICLES.remember_diagram(profile.data.extras, placed)
	profile.save_profile()
	if _tool_done.is_valid():
		_tool_done.call(result, placed)

func _flowchart_checked(result: Dictionary, placed: Array) -> void:
	if not result.correct or _tool_replay:
		return
	HEAT_PARTICLES.remember_flowchart(profile.data.extras, flowchart_builder.chart_id, placed)
	profile.save_profile()
	if _tool_done.is_valid():
		_tool_done.call(result, placed)

func _tool_closed() -> void:
	if _tool_replay:
		diagram_board.close()
		flowchart_builder.close()
		_tool_replay = false
		modal = "journal"
		open_panel("journal")
		return
	_tool_done = Callable()
	if modal in ["diagram", "flowchart"]:
		close_panel()

## Journal: the saved diagram, flowcharts and Lens views, opened again from the Heat and Particles page.
func replay_heat_particles(id: String) -> bool:
	if modal != "journal":
		return false
	var saved: Dictionary = HEAT_PARTICLES.record(profile.data.extras)
	panels.hide()
	if id == "diagram":
		modal = "diagram"
		_tool_replay = true
		diagram_board.present(saved.diagram, true, "Your diagram")
		return true
	if id.begins_with("flowchart_"):
		var chart := id.trim_prefix("flowchart_")
		modal = "flowchart"
		_tool_replay = true
		return flowchart_builder.present(chart, saved.flowcharts.get(chart, []), true)
	if id.begins_with("look_"):
		var key := id.trim_prefix("look_")
		modal = "lens_replay"
		var sample := {
			"title": "Lens",
			"change": key
		} if HEAT_PARTICLES.CHANGES.has(key) else {"title": "Lens", "state": key}
		return particle_view.present(sample, profile.data.extras.get(REDUCED_EFFECTS, false), true)
	return false

func _demo_finished(_id: String, action_id: String) -> void:
	if modal == "demonstration_replay":
		demo_panel.close()
		modal = "journal"
		open_panel("journal")
		return
	if modal != "demonstration" or action_id not in ["skip"]:
		return
	close_panel()
	# Several at once play one after another. The held-back action runs after the last, if it is still there.
	if not _demo_queue.is_empty() or _demo_resume.is_empty():
		return
	var identity := _demo_resume
	_demo_resume = ""
	refresh()
	if str(_context.get("identity", "")) == identity:
		interact()

## A fall (phase_world.traversal_fall): the explorer sinks out of sight, the world stops, and the death screen counts
## down. `done` then returns them to the checkpoint. The reason line is the current message, if any ("Too cold...").
func play_fall(done: Callable) -> void:
	stop_all("fall", true)
	if not modal.is_empty():
		close_panel()
	var reason := feedback
	modal = "death"
	_paused_before = false
	refresh()
	var sprite: Node2D = world.player.get("animated_sprite")
	var tween := create_tween()
	tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	if is_instance_valid(sprite):
		var reduced: bool = profile.data.extras.get(REDUCED_EFFECTS, false)
		tween.tween_property(sprite, "modulate:a", 0.0, 0.15 if reduced else 0.55)
		if not reduced:
			tween.parallel().tween_property(sprite, "offset:y", sprite.offset.y + 40.0, 0.55).set_ease(Tween.EASE_IN)
	else:
		tween.tween_interval(0.3)
	tween.tween_callback(func():
		get_tree().paused = true
		overlays.show_death(reason, func(): _end_fall(done, sprite)))

func _end_fall(done: Callable, sprite: Node2D) -> void:
	get_tree().paused = false
	if is_instance_valid(sprite):
		sprite.modulate.a = 1.0
		sprite.offset.y = 0.0
	if modal == "death":
		modal = ""
	done.call()
	refresh()

func _pause_choice(id: String) -> void:
	if modal != "pause" or not _focused or _suspended:
		return
	match id:
		"continue":
			close_panel()
		"settings":
			open_panel("settings")
		"save_exit":
			world.save_and_menu()

## Opens a panel that a level fills and answers itself (handler gets the player's choice).
func open_provider_panel(owner: Node, handler: Callable, layout: String, model: Dictionary) -> bool:
	if owner != world.learning_provider() or not is_instance_valid(owner) or not owner.active() \
			or not handler.is_valid():
		return false
	if not (allowed() or (modal == "provider" and _panel_owner == owner)):
		return false
	if not panels.open_panel(layout, model):
		return false
	_panel_owner = owner
	_panel_handler = handler
	_begin_modal("provider")
	return true

## Opens a shared panel: pause, settings, journal, guides and so on.
func open_panel(kind: String) -> void:
	if not world.is_node_ready():
		return
	_clear_preview()
	_drop_map()
	_drop_control_editor()
	_begin_modal(kind)
	var rows: Array = []
	# Settings opens from the pause menu, so it has a Back to it. Guides, the Journal and the rest open from the HUD:
	# Close is enough.
	if is_instance_valid(overlays):
		overlays.hide_pause()
	match kind:
		"pause":
			# The title menu's style: PAUSED over the scene, then Continue, Settings and Save & Exit. The map opens from
			# the minimap, Guides and the Journal from their HUD buttons (G, J; M for the map).
			panels.hide()
			if is_instance_valid(overlays):
				overlays.show_pause()
		"objectives":
			var chunk: Node = world.active_chunk()
			if chunk:
				for quest in chunk.quests:
					rows.append({"title": quest.get("text", ""), "text": quest.get("state", "active")})
			panels.open_panel(
				"journal.empty",
				{
					"title": "Current objectives",
					"body": "All tasks remain accessible here.",
					"rows": rows,
					"actions": []
				}
			)
		"guides":
			_guides_library("")
		"journal":
			# An open book, the same as on the title menu.
			panels.open_panel("journal.empty", JOURNAL.model(profile, _journal_at))
			_journal_at = {}
		"travel":
			var chunk: Node = world.active_chunk()
			if chunk:
				for checkpoint in chunk.checkpoint_records():
					rows.append(
						{
							"id": str(checkpoint.id),
							"title": str(checkpoint.get("name", checkpoint.id)),
							"text": "Attuned" if checkpoint.get("attuned", false) else "Not attuned",
							"action": "request_travel",
							"enabled": checkpoint.get("attuned", false)
						}
					)
			panels.open_panel(
				"travel.known",
				{
					"title": "Checkpoint map",
					"body": "Local attuned checkpoints only. Selecting a location never attunes or unlocks it.",
					"rows": rows,
					"status": "" if rows.size() > 0 else "No attuned destinations available.",
					"actions": []
				}
			)
			if chunk:
				var map = preload("res://Scripts/UI/WorldHUD/checkpoint_map.gd").new()
				panels.body.add_child(map)
				panels.body.move_child(map, 1)
				map.present(chunk.ground_polygons(), chunk.checkpoint_records(), world.player.position)
				var token: int = panels.revision
				map.checkpoint_requested.connect(func(id):
					if modal == "travel" and token == panels.revision: _travel(id))
		"settings":
			var audio := get_node("/root/GameAudio")
			panels.open_panel(
				"settings.default",
				{
					"body": "Change the sound, the effects, the text and the controls.",
					"back": "return",
					"settings": [
						{"id": "music", "icon": "music", "label": "Music", "value": audio.music_enabled},
						{"id": "sfx", "icon": "sfx", "label": "Sound effects", "value": audio.sfx_enabled},
						{
							"id": "reduced_effects",
							"icon": "effects",
							"label": "Reduced effects",
							"value": profile.data.extras.get(REDUCED_EFFECTS, false)
						},
						{"id": "large_text", "icon": "text", "label": "Large text", "value": TEXT.large},
						{
							"id": "edit_controls",
							"icon": "controls",
							"label": "Edit controls",
							"action": "edit_controls"
						}
					] + ([{"id": "developer", "icon": "controls", "label": "Developer mode", "action": "developer"}] if DEVELOPER.service(get_tree()).unlocked else []),
					"actions": []
				}
			)

## The window is made again, because every row needs another height.
func _set_large_text(value: bool) -> void:
	var kept: bool = get_node("/root/UITheme").set_large_text(value)
	open_panel("settings")
	panels.focus_setting("large_text")
	if not kept:
		panels.status.text = "Large text could not be saved. It lasts until you leave the game."
		panels.status.show()

func _set_reduced_effects(value: bool) -> void:
	var extras: Dictionary = profile.data.extras
	var had_setting := extras.has(REDUCED_EFFECTS)
	var previous: Variant = extras.get(REDUCED_EFFECTS)
	extras[REDUCED_EFFECTS] = value
	if profile.save_profile():
		return
	if had_setting:
		extras[REDUCED_EFFECTS] = previous
	else:
		extras.erase(REDUCED_EFFECTS)
	open_panel("settings")
	panels.status.text = "Reduced effects could not be saved. Try again."
	panels.status.show()

## Something is played from the Journal: it opens again at this page.
func _leave_journal(payload: Dictionary) -> void:
	_journal_at = {"tab": panels.shown_tab, "selected": str(payload.get("value", ""))}

func _open_guide(key: String) -> void:
	if profile.guide_records().has(key):
		_guides_library(key)

## Guides in two panes: every guide found on the left, the chosen one on the right with its demonstration.
func _guides_library(selected: String) -> void:
	_clear_preview()
	var book: Dictionary = JOURNAL.guides(profile, selected)
	var model: Dictionary = book.model
	if not pending_feedback(true).is_empty():
		model.entries.push_front(
			{
				"id": "feedback",
				"title": "First-success feedback",
				"subtitle": "Review pending explanations",
				"action": "review_feedback"
			}
		)
	panels.open_panel("guides.library", model)
	if not book.record.is_empty():
		guide_preview = TEACHING.preview(book.record, profile.data.extras.get(REDUCED_EFFECTS, false))
		panels.attach_guide_demo(guide_preview)

func _clear_preview() -> void:
	if is_instance_valid(guide_preview):
		guide_preview.queue_free()
	guide_preview = null

## Full screen, without the shared card. The same modal rules hold: the world pauses and one key or button closes it.
func open_map() -> bool:
	if not world.has_method("map_state"):
		return false
	var value: Dictionary = world.map_state()
	if value.is_empty() or (modal.is_empty() and not allowed()):
		return false
	var from_pause := modal == "pause"
	_clear_preview()
	_begin_modal("map")
	panels.hide()
	_drop_map()
	map_screen = preload("res://Scripts/UI/WorldHUD/world_map_screen.gd").new()
	map_screen.name = "WorldMapScreen"
	panels.get_parent().add_child(map_screen)
	map_screen.present(value, from_pause)
	map_screen.travel_requested.connect(_travel_waypoint)
	map_screen.close_requested.connect(close_panel)
	map_screen.pause_requested.connect(func(): open_panel("pause"))
	return true

## Opens from Settings and goes back to it. The world stays paused behind it.
func open_control_editor() -> void:
	if modal != "settings":
		return
	_begin_modal("controls")
	panels.hide()
	_drop_control_editor()
	control_editor = CONTROL_EDITOR.new()
	control_editor.name = "ControlEditor"
	control_editor.safe_override = view.safe_override
	panels.get_parent().add_child(control_editor)
	control_editor.closed.connect(func(saved: bool):
		if modal != "controls": return
		if saved: view.set_custom(control_editor.layout)
		open_panel("settings")
		if saved: panels.status.text = "Your controls are saved."; panels.status.show())

## Opens the hidden developer window from Settings.
func open_developer() -> void:
	if modal != "settings":
		return
	_begin_modal("developer")
	panels.hide()
	_drop_control_editor()
	developer = DEVELOPER_PANEL.new()
	developer.name = "DeveloperPanel"
	panels.get_parent().add_child(developer)
	developer.back.connect(open_panel.bind("settings"))
	developer.closed.connect(close_panel)
	developer.open(world, func(): return panels.safe)

func _drop_control_editor() -> void:
	if is_instance_valid(developer):
		developer.hide()
		developer.queue_free()
	developer = null
	if is_instance_valid(control_editor):
		control_editor.hide()
		control_editor.queue_free()
	control_editor = null

func _drop_map() -> void:
	if is_instance_valid(map_screen):
		map_screen.hide()
		map_screen.queue_free()
	map_screen = null

func _travel_waypoint(id: String) -> bool:
	if modal != "map" or not _focused or _suspended:
		return false
	if world.waypoints.travel(id):
		close_panel()
		return true
	map_screen.say(feedback if not feedback.is_empty() else "This journey is not possible now.")
	return false

func _travel(id: String) -> bool:
	if modal != "travel" or not _focused or _suspended or world.dead or world.hp <= 0:
		return false
	var chunk: Node = world.active_chunk()
	if chunk == null or not is_instance_valid(chunk.checkpoint_provider):
		return false
	for checkpoint in chunk.checkpoint_records():
		if str(checkpoint.id) == id and checkpoint.get("attuned", false) \
				and chunk.checkpoint_provider.has_method("world_travel_checkpoint"):
			var gate: Callable = checkpoint.get("allowed", Callable())
			if gate.is_valid() and gate.call() and chunk.checkpoint_provider.world_travel_checkpoint(id):
				close_panel()
				return true
	return false

func _panel_intent(_panel: String, id: String, payload: Dictionary) -> void:
	if modal.is_empty() or payload.get("view_revision") != panels.revision or not _focused or _suspended \
			or world.dead or world.hp <= 0:
		return
	if modal == "provider" and id != "close":
		if _focused and not _suspended and is_instance_valid(_panel_owner) \
				and _panel_owner == world.learning_provider() and _panel_owner.active() \
				and _panel_handler.is_valid():
			_panel_handler.call(id, payload)
		return
	if id == "explanation_ack" and modal == "explanation":
		if profile.acknowledge_explanation(_explanation.type):
			close_panel()
		else:
			panels.status.text = "Acknowledgement could not be saved. Try again."
			panels.status.show()
		return
	if id == "lesson_ack" and modal == "lesson":
		if not is_instance_valid(_learning_provider) or not _learning_provider.active() \
				or _learning_attempt != _learning_provider.achievement_events.attempt_id:
			return
		var provider := _learning_provider
		var milestone := _learning_key
		var topic := _learning_topic
		close_panel()
		var saved: bool = provider.acknowledge_help(topic) if milestone.is_empty() else provider.introduce(milestone)
		if not saved and open_lesson(topic, milestone):
			panels.status.text = "Learning progress could not be saved. Try again."
			panels.status.show()
		return
	match id:
		"save_menu":
			world.save_and_menu()
		"close", "resume":
			_dismiss_panel()
		"return":
			open_panel("pause")
		"edit_controls":
			open_control_editor()
		"developer":
			open_developer()
		"map":
			open_map()
		"guides", "journal", "travel", "settings", "objectives":
			open_panel(id)
		"open_guide":
			_open_guide(str(payload.get("value", "")))
		"review_feedback":
			close_panel()
			if allowed():
				_show_pending_explanation(true)
		"request_travel":
			_travel(str(payload.get("value", "")))
		"replay_demo":
			if modal == "journal":
				_leave_journal(payload)
				replay_demonstration(str(payload.get("value", "")).trim_prefix("demo_"))
		"replay_heat_particles":
			if modal == "journal":
				_leave_journal(payload)
				replay_heat_particles(str(payload.get("value", "")).trim_prefix("hp_"))
		"replay_story":
			if modal == "journal":
				_leave_journal(payload)
				open_story(str(payload.get("value", "")).trim_prefix("story_"), true)
		"story_next":
			_story_next()
		"setting":
			var setting := str(payload.get("setting_id", ""))
			var value := bool(payload.get("value", false))
			if setting in ["music", "sfx"]:
				get_node("/root/GameAudio").set_enabled(setting, value)
			elif setting == "reduced_effects" and modal == "settings":
				_set_reduced_effects(value)
			elif setting == "large_text" and modal == "settings":
				_set_large_text(value)

## The phone's Back (the button, or the swipe from the side): it opens Pause, and closes whatever is open. It never quits
## the game (project.godot, quit_on_go_back).
func _go_back() -> void:
	if not is_instance_valid(world) or modal in ["death", "mill_tour", "cutscene"]:
		return
	if modal.is_empty():
		action("pause")
	elif modal == "settings":
		open_panel("pause")
	elif modal == "story":
		# A stray swipe turns a page; it never throws the scene away.
		_story_next()
	else:
		_dismiss_panel()

## The mouse aims and its left button fires. Touches that Godot copies into mouse events are not the mouse.
func _unhandled_input(event: InputEvent) -> void:
	if not event is InputEventMouse or event.device == InputEvent.DEVICE_ID_EMULATION:
		return
	if event is InputEventMouseMotion:
		aim_input.mouse_moved()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed and not (modal.is_empty() and allowed()):
			return
		aim_input.mouse_button(event.pressed)
		_steer()
		get_viewport().set_input_as_handled()

func _unhandled_key_input(event: InputEvent) -> void:
	if not event is InputEventKey or event.echo:
		return
	# The death screen and camera moves take their own skip.
	if modal in ["death", "mill_tour"]:
		return
	if event.physical_keycode == KEY_ESCAPE and event.pressed:
		if modal.is_empty():
			action("pause")
		elif modal == "story":
			_story_next()
		else:
			_dismiss_panel()
		get_viewport().set_input_as_handled()
	elif event.physical_keycode == KEY_F:
		_hold("fire", event.pressed)
		get_viewport().set_input_as_handled()
	elif event.pressed and event.physical_keycode == KEY_E:
		action("interact")
		get_viewport().set_input_as_handled()
	elif event.pressed and event.physical_keycode == KEY_G:
		action("guides")
		get_viewport().set_input_as_handled()
	elif event.pressed and event.physical_keycode == KEY_J:
		action("journal")
		get_viewport().set_input_as_handled()
	elif event.pressed and event.physical_keycode == KEY_M:
		action("map")
		get_viewport().set_input_as_handled()

func _puzzle_covers_view() -> bool:
	# The film fills the whole screen too.
	if is_instance_valid(film) and film.is_visible_in_tree():
		return true
	if modal != "puzzle" or not is_instance_valid(puzzle) or not puzzle.is_visible_in_tree():
		return false
	if puzzle.scale != Vector2.ONE or puzzle.modulate.a < 1.0 or puzzle.self_modulate.a < 1.0:
		return false
	return puzzle.get_global_rect().encloses(puzzle.get_viewport_rect())

func _cover_world(covered: bool) -> void:
	if covered == _world_covered or not is_instance_valid(world):
		return
	_world_covered = covered
	var items: Array = [world]
	for child in world.get_children():
		if child is CanvasItem:
			items.append(child)
	for item: CanvasItem in items:
		RenderingServer.canvas_item_set_visible(item.get_canvas_item(), item.visible and not covered)

func _exit_tree() -> void:
	_cover_world(false)

func _process(delta: float) -> void:
	if not is_instance_valid(world):
		return
	_cover_world(_puzzle_covers_view())
	if world.dead or world.hp <= 0:
		close_panel()
	var enabled := allowed()
	if _was_allowed and not enabled:
		stop_all("input_blocked", true)
	elif not enabled \
			and (_fire_down or not world.player.touch_movement.is_zero_approx() or world.player.touch_sprinting):
		stop_all("input_blocked")
	_was_allowed = enabled
	aim_input.advance(delta)
	if enabled:
		_steer()
	# Picking something up for the first time, and the first return after a fall.
	var carrying: bool = world.player.carrying
	if carrying and not _demo_was_carrying:
		request_demonstration("carry")
	_demo_was_carrying = carrying
	var falls := int(world.get("fall_count")) if world.get("fall_count") != null else 0
	if falls > _demo_falls:
		request_demonstration("fall")
	_demo_falls = falls
	if enabled and modal.is_empty():
		_show_pending_explanation()
	# A new game opens with the film: the level's arrival title waits until it is over.
	if enabled and modal.is_empty() and is_instance_valid(story) and story.next_scene() == FILM_LIBRARY.PROLOGUE:
		overlays.hold_arrival()
	# A story scene goes first, then a waiting demonstration. Both wait for the same quiet moment.
	if enabled and modal.is_empty() and is_instance_valid(story) and not story.next_scene().is_empty() \
			and demonstration_ready():
		open_story(story.pop())
	if enabled and modal.is_empty() and not _demo_queue.is_empty() and demonstration_ready():
		_open_demonstration(_demo_queue.pop_front())
	_clock += delta
	if _clock >= 0.08:
		_clock = 0
		refresh()

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		_go_back()
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_focused = false
	elif what == NOTIFICATION_APPLICATION_FOCUS_IN:
		_focused = true
	elif what == NOTIFICATION_APPLICATION_PAUSED:
		_suspended = true
	elif what == NOTIFICATION_APPLICATION_RESUMED:
		_suspended = false
	if what in [NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_EXIT_TREE] \
			and is_instance_valid(world):
		stop_all("lifecycle", true)
