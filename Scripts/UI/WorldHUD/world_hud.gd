class_name WorldHUD
extends Control
## The HUD of the world: joystick, buttons, task line, minimap and prompt. It draws the model world_input.gd gives it
## and sends signals for what the player presses. It never changes the game.

const PROGRESS = preload("res://Scripts/Content/Save/phase_device_progress.gd")
const BUTTON = preload("res://Scripts/UI/WorldHUD/hud_action.gd")
const MINIMAP = preload("res://Scripts/UI/WorldHUD/hud_minimap.gd")
const FONT = preload("res://assets/fonts/InterfaceSans.tres")
const PIXEL = preload("res://Scripts/UI/Theme/pixel_ui.gd")
const PROMPT = preload("res://Scripts/UI/WorldHUD/hud_prompt.gd")
const LAYOUT = preload("res://Scripts/UI/WorldHUD/control_layout.gd")

signal action_requested(action: String)
signal mode_requested(mode: String)
signal selector_canceled
signal movement_preview(value: Vector2)
signal hold_preview(action: String, held: bool)

## The Fire stick: where the thumb pushes it, 0 to 1 of its reach. Zero when let go.
signal aim_preview(value: Vector2)

## +1 shows the world one step nearer, -1 one step wider.
signal zoom_requested(step: int)

## Each dial's icon in the field kit. The Journal, the Guides and Pause are things of their own (hud_action.gd).
const ICONS = {"run": "run", "jump": "jump", "fire": "thermal"}
const NAMES = {"thermal": "Thermal", "cryo": "Cryo", "lens": "Lens"}
const COLORS = {"thermal": Color("b77c35"), "cryo": Color("388da9"), "lens": Color("497d72")}
const LOCKS = {"thermal": "Z1L1 · Melting", "cryo": "Z1L3 · Freezing", "lens": "Z3L1 · Particles"}

## Two fingers on free screen. Moving them together zooms in, apart zooms out; false turns this round.
const PINCH_TOGETHER_ZOOMS_IN := true

## The distance between the fingers must change by this much for one step.
const PINCH_STEP := 1.3
const PINCH_MIN := 40.0

## Fire stick: a push under FIRE_AT of the reach only looks (aim and ground cue); from FIRE_AT to 1 it fires.
const FIRE_AT := 0.6

## A push shorter than this is a tap: no aim, no fire.
const AIM_DEAD := 0.15

## Full reach of the stick, as a share of its width. The ring at FIRE_AT is drawn inside it.
const AIM_REACH := 0.42
@export var preview_input := false
var model: Dictionary = {}
var device: Dictionary = PROGRESS.defaults()
var controls: Dictionary = {}
var labels: Dictionary = {}
var rects: Dictionary = {}
var safe_override := Rect2()
var safe := Rect2()
var minimap: Control
var joystick_value := Vector2.ZERO
var aim_value := Vector2.ZERO
var pointers: Dictionary = {}

## Fingers that hold no control. They never move the player or press anything.
var free_fingers: Dictionary = {}
var _pinch_from := 0.0
var preview_mode := ""
var supported := true
var unit := 1.0
var interaction_key := ""
var _context_token := ""

## What a tap on the object will do, written above it (hud_prompt.gd), and that object's box on the screen. There is no
## button for it: the object and its words are what the player taps. The control "context" lies on the words and draws
## nothing.
var prompt: Control
var pointed := Rect2()
var _has_focus := true
var _suspended := false
var visible_quest_count := 0

## The feedback line's mark (a sparkle or a "?", from world/feedback_pop) and its tint, by the kind of the line
## (puzzle_feedback.gd). The mark and the sound carry the meaning too, so the tint is never the only sign.
const FEEDBACK_SHEET = preload("res://Scripts/World/Art/prop_sheet.gd")
const FEEDBACK_TINT = {"right": Color("d6e489"), "wrong": Color("ffb8c6")}
var feedback_mark: TextureRect
var feedback_marks: Dictionary = {}
var _layout_signature := 0

## The player's own places and sizes for the controls (control_layout.gd).
var custom: Dictionary = {}

## Room kept free along the edges, where a phone's own swipes start (home from the bottom, back from the sides), in units
## of a 1280x720 screen. EDGE_MIDDLE is for the device buttons in the middle: they are tapped, never pushed about.
const EDGE_SIDE := 56.0
const EDGE_BOTTOM := 48.0
const EDGE_MIDDLE := 28.0

## A thought shows for THOUGHT_TIME seconds when it changes, and again after IDLE_TIME seconds of standing still.
const THOUGHT_TIME := 7.0
const IDLE_TIME := 10.0
var _thought_age := 0.0
var _idle := 0.0

## Tracker: the part shown, how many steps glow, and a glow fading away after a wrong step.
const LOSS_TIME := 0.8
var _track_title := ""
var _track_lit := 0
var _lost: Array = []
var _loss_age := -1.0
var _clock := 0.0

var _free_cache: Dictionary = {}

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	# The project draws with nearest filtering, which breaks text up when the screen is under 1280x720. The HUD's text
	# is smooth; its pixel art keeps nearest through its own CanvasTexture (pixel_ui.gd).
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	for id in ["journal", "guides", "pause", "run", "jump", "fire", "thermal", "cryo", "lens", "selected", "context"]:
		var view := BUTTON.new()
		view.name = id.capitalize()
		view.mouse_filter = Control.MOUSE_FILTER_IGNORE
		view.focus_mode = Control.FOCUS_NONE
		view.caption = NAMES.get(
			id,
			{
				"journal": "Journal",
				"guides": "Guides",
				"pause": "Pause",
				"run": "Run",
				"jump": "Jump",
				"fire": "Fire",
				"context": "Use"
			}.get(id, "")
		)
		view.shape = "object" if id in ["journal", "guides", "pause"] else (
			"stick" if id == "fire" else ("none" if id == "context" else "circle")
		)
		view.object = id if view.shape == "object" else ""
		view.wears_mode = id == "selected"
		if id in NAMES:
			view.glyph = PIXEL.kit_icon(id)
			view.tint = COLORS[id]
			view.mode = id
		elif ICONS.has(id):
			view.glyph = PIXEL.kit_icon(ICONS[id])
		add_child(view)
		controls[id] = view
	for id in ["quest_title", "goal", "quest_0", "quest_1", "quest_2", "tutorial", "rotate", "feedback"]:
		var label := Label.new()
		label.name = id.capitalize()
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		label.add_theme_font_override("font", FONT)
		label.add_theme_color_override("font_color", PIXEL.TEXT)
		label.add_theme_color_override("font_outline_color", PIXEL.INK)
		label.add_theme_constant_override("outline_size", 3)
		label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		add_child(label)
		labels[id] = label
	for id in ["rotate", "feedback"]:
		labels[id].horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	for id in ["quest_0", "quest_1", "quest_2", "tutorial"]:
		labels[id].autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		labels[id].max_lines_visible = 2
	labels.tutorial.add_theme_color_override("font_color", PIXEL.SEPIA)
	labels.tutorial.add_theme_constant_override("outline_size", 0)
	labels.tutorial.max_lines_visible = 4
	# The objective sits on the scene: centred, one line, a heavier outline so it reads over snow and earth.
	labels.quest_0.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	labels.quest_0.autowrap_mode = TextServer.AUTOWRAP_OFF
	labels.quest_0.add_theme_constant_override("outline_size", 5)
	# The story goal sits just above the task, smaller and in the story's amber.
	labels.goal.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	labels.goal.autowrap_mode = TextServer.AUTOWRAP_OFF
	labels.goal.add_theme_constant_override("outline_size", 4)
	labels.goal.add_theme_color_override("font_color", Color("f3dca0"))
	prompt = PROMPT.new()
	prompt.name = "Prompt"
	prompt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	prompt.visible = false
	add_child(prompt)
	move_child(prompt, 0)
	minimap = MINIMAP.new()
	minimap.name = "Minimap"
	add_child(minimap)
	feedback_mark = TextureRect.new()
	feedback_mark.name = "FeedbackMark"
	feedback_mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	feedback_mark.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	feedback_mark.stretch_mode = TextureRect.STRETCH_SCALE
	feedback_mark.visible = false
	add_child(feedback_mark)
	var marks: RefCounted = FEEDBACK_SHEET.read("res://assets/pixel_v1/world/feedback_pop")
	if marks != null:
		for kind in ["right", "wrong"]:
			var still: Dictionary = marks.clips.get({"right": "success", "wrong": "wrong"}[kind] + "_still", {})
			if still.is_empty():
				continue
			var icon := AtlasTexture.new()
			icon.atlas = marks.texture
			icon.region = marks.rects[int(still.frames[0])]
			feedback_marks[kind] = icon
	resized.connect(reflow)
	custom = LAYOUT.read()
	present({})

## The part of the screen clear of notches and rounded corners.
func computed_safe() -> Rect2:
	var area := Rect2(Vector2.ZERO, size)
	if safe_override.has_area():
		return area.intersection(safe_override).grow(-8)
	if OS.has_feature("android"):
		var display := DisplayServer.get_display_safe_area()
		var inverse := get_viewport().get_screen_transform().affine_inverse()
		var usable := Rect2(
			inverse * Vector2(display.position),
			inverse * Vector2(display.end) - inverse * Vector2(display.position)
		)
		if usable.has_area():
			area = area.intersection(usable)
	return area.grow(-8)

## Gives a control or label its place and size.
func place(id: String, at: Vector2, extent: Vector2) -> void:
	rects[id] = Rect2(at, extent)
	if controls.has(id):
		controls[id].position = at if at.is_finite() else Vector2.ZERO
		controls[id].size = extent
	if labels.has(id):
		labels[id].position = at if at.is_finite() else Vector2.ZERO
		labels[id].size = extent

## Takes a new set of places and sizes, at once.
func set_custom(value: Dictionary) -> void:
	custom = LAYOUT.normalize(value)
	_layout_signature = 0
	reflow()

## Moves and sizes the controls the player has changed. A control never leaves the screen and never gets too small to
## press.
func _apply_custom() -> void:
	if not supported:
		return
	for id: String in custom:
		var box: Rect2 = rects[id]
		var factor := LAYOUT.scale_of(custom[id].step)
		factor = maxf(factor, 44.0 / minf(box.size.x, box.size.y))
		factor = minf(factor, safe.size.y * .7 / box.size.y)
		var extent := box.size * factor
		place(
			id,
			(safe.position + safe.size * custom[id].at - extent / 2).clamp(safe.position, safe.end - extent).round(),
			extent
		)

## The lowest place for a block of words in the middle of the screen that is clear of every control: at "foot" or above
## it.
func _above_controls(foot: float, extent: Vector2) -> float:
	var clear := foot
	for turn in LAYOUT.IDS.size():
		var box := Rect2(safe.get_center().x - extent.x / 2, clear - extent.y, extent.x, extent.y)
		var hit := false
		for id: String in custom:
			if rects[id].intersects(box):
				clear = minf(clear, rects[id].position.y - 4)
				hit = true
		if not hit:
			return clear if clear - extent.y >= safe.position.y else foot
	return foot

## Lays the HUD out again. The controls move only when the screen itself changed.
func reflow() -> void:
	if not is_node_ready():
		return
	safe = computed_safe()
	# Only a new screen moves the controls. A new list of tasks (the next level) must not take the thumb off the
	# joystick.
	var signature := hash([safe, size])
	if signature != _layout_signature:
		reset_preview()
		_layout_signature = signature
	rects.clear()
	supported = safe.size.x >= 540 and safe.size.y >= 300 and safe.size.x > safe.size.y
	unit = clampf(minf(safe.size.x / 1280, safe.size.y / 720), .45, 1.5)
	var left := safe.position.x
	var top := safe.position.y
	var right := safe.end.x
	var bottom := safe.end.y
	# The top left is kept empty.
	var map_d := maxf(94, 180 * unit)
	var square := maxf(44, 64 * unit)
	place("minimap", Vector2(right - map_d, top), Vector2.ONE * map_d)
	minimap.position = rects.minimap.position
	minimap.size = rects.minimap.size
	# A thing with its name under it.
	var thing := Vector2(square, square + maxf(12, 18 * unit))
	place("pause", Vector2(right - map_d - 10 - square, top), thing)
	place("guides", Vector2(rects.pause.position.x - 10 - square, top), thing)
	place("journal", Vector2(rects.guides.position.x - 10 - square, top), thing)
	var side := EDGE_SIDE * unit
	var low := bottom - EDGE_BOTTOM * unit
	var stick_d := maxf(100, 210 * unit)
	place("joystick", Vector2(left + side, low - stick_d), Vector2.ONE * stick_d)
	var slot := maxf(52, 68 * unit)
	var gap := maxf(8, 10 * unit)
	var width := 3 * slot + 2 * gap
	var cluster := Vector2(safe.get_center().x - width / 2, bottom - EDGE_MIDDLE * unit - (2 * slot + gap + 3))
	# Lens takes the middle of the top row.
	place("lens", cluster + Vector2(width * .5 - slot / 2, 0), Vector2.ONE * slot)
	place("thermal", cluster + Vector2(0, slot + gap), Vector2.ONE * slot)
	place("selected", cluster + Vector2(width / 2 - slot / 2 - 3, slot + gap - 3), Vector2.ONE * (slot + 6))
	place("cryo", cluster + Vector2(width - slot, slot + gap), Vector2.ONE * slot)
	var fire := maxf(66, 136 * unit)
	var jump := maxf(46, 92 * unit)
	var run := maxf(46, 84 * unit)
	place("fire", Vector2(right - side - fire, low - fire), Vector2.ONE * fire)
	place("jump", Vector2(right - side - fire - 12 - jump, low - jump), Vector2.ONE * jump)
	place("run", Vector2(right - side - fire / 2 - run / 2, low - fire - 12 - run), Vector2.ONE * run)
	_apply_custom()
	minimap.position = rects.minimap.position
	minimap.size = rects.minimap.size
	# The objective: one task at a time, straight on the scene above the device buttons, no panel. A level with a
	# tracker shows its step icons under the task.
	var tracker: Dictionary = model.get("tracker", {})
	visible_quest_count = 1 if not str(labels.quest_0.text).is_empty() else 0
	var icon_h := maxf(30, 42 * unit) if not tracker.is_empty() else 0.0
	var steps: int = tracker.get("steps", []).size()
	var objective_w := maxf(width + 120, 460 * unit)
	var objective_h := maxf(26, 34 * unit)
	var icons_w := maxf(0.0, steps * (icon_h + 8) - 8.0)
	var goal_h := maxf(18, 22 * unit) if visible_quest_count > 0 and not str(labels.goal.text).is_empty() else 0.0
	var foot := cluster.y - 4
	if supported and not custom.is_empty():
		foot = _above_controls(foot, Vector2(objective_w, (icon_h if icon_h > 0 else 0.0) + objective_h + goal_h + 28))
	# Tight above the device buttons, under the device's own aim cue (which the world draws below the explorer).
	place("tracker_icons", Vector2(safe.get_center().x - icons_w / 2, foot - icon_h), Vector2(icons_w, icon_h))
	place(
		"quest_0",
		Vector2(
			safe.get_center().x - objective_w / 2,
			(rects.tracker_icons.position.y if icon_h > 0 else foot) - objective_h - 2
		),
		Vector2(objective_w, objective_h)
	)
	place(
		"goal",
		Vector2(rects.quest_0.position.x, rects.quest_0.position.y - goal_h),
		Vector2(rects.quest_0.size.x, goal_h)
	)
	# Messages sit above the story goal, never on it, and are as wide as the task line, so a spoken line is not cut.
	var feedback_w := maxf(maxf(width + 40, objective_w), safe.size.x * 0.62)
	place(
		"feedback",
		Vector2(safe.get_center().x - feedback_w / 2, rects.goal.position.y - 24),
		Vector2(feedback_w, 22)
	)
	rects.quest = rects.quest_0.merge(rects.tracker_icons).merge(rects.goal) if visible_quest_count > 0 else Rect2()
	for id in ["quest_title", "quest_1", "quest_2"]:
		place(id, Vector2.ZERO, Vector2.ZERO)
	# Set a size only when it changes. Each override re-themes and reshapes its label, 12 times a second.
	for id in labels:
		var font_size := maxi(
			12,
			roundi((18 if id == "quest_title" else (26 if id == "quest_0" else (17 if id == "goal" else 15))) * unit)
		)
		if not labels[id].has_theme_font_size_override("font_size") \
				or labels[id].get_theme_font_size("font_size") != font_size:
			labels[id].add_theme_font_size_override("font_size", font_size)
	for id in controls:
		controls[id].label_size = maxi(
			11,
			roundi(16 * unit * (clampf(LAYOUT.scale_of(custom[id].step), .8, 1.4) if custom.has(id) else 1.0))
		)
	controls.fire.fire_at = FIRE_AT
	controls.fire.reach = AIM_REACH
	_place_prompt()
	# The hint is the explorer's thought: a bubble over their head, clear of the HUD. Sized to its words: up to four
	# lines.
	var bubble_w := maxf(166, 280 * unit)
	var font_px := maxi(12, roundi(15 * unit))
	# Measured a little narrower than it is: the label breaks a full line sooner, and its last word fell out of the
	# bubble.
	var text_h := FONT.get_multiline_string_size(
		labels.tutorial.text,
		HORIZONTAL_ALIGNMENT_LEFT,
		bubble_w - 32,
		font_px,
		4
	).y
	var bubble_size := Vector2(bubble_w, maxf(44, text_h + 18))
	var head: Vector2 = model.get("player_head", safe.get_center())
	var crown: Vector2 = model.get("player_crown", head)
	var over_head := crown - Vector2(bubble_size.x / 2, bubble_size.y + 26)
	place("bubble", _thought_position(bubble_size, over_head, crown), bubble_size)
	place("tutorial", rects.bubble.position + Vector2(12, 8), rects.bubble.size - Vector2(24, 16))
	place("rotate", safe.position, Vector2(maxf(0, safe.size.x), maxf(0, safe.size.y)))
	_refresh_visibility()
	queue_redraw()

## The boxes already used on the screen.
func occupied() -> Array[Rect2]:
	var result: Array[Rect2] = []
	for id in [
		"quest", "journal", "guides", "pause", "minimap", "joystick", "thermal", "cryo", "lens", "selected",
		"run", "jump", "fire"
	]:
		if id == "quest" and model.get("quests", []).is_empty() and model.get("tracker", {}).is_empty():
			continue
		result.append(rects[id])
	return result

## Where the object the explorer can use is on the screen now. The world says so on every frame (interaction_glow.gd).
func point_at(box: Rect2) -> void:
	pointed = box
	_place_prompt()

## The words stand just above the object. Where a control is in the way they go under it, or beside it.
func _place_prompt() -> void:
	if prompt == null or rects.is_empty():
		return
	var words := str(model.get("context", ""))
	rects.context = Rect2()
	prompt.visible = supported and not bool(model.get("modal", false)) and not words.is_empty()
	if not prompt.visible:
		rects.prompt = Rect2()
		return
	prompt.write(words, not controls.context.disabled, maxi(13, roundi(18 * unit)))
	var extent: Vector2 = prompt.extent(safe.size.x * .4)
	var box := pointed if pointed.has_area() else Rect2(model.get("context_at", safe.get_center()), Vector2.ZERO)
	var middle := box.get_center()
	var blocked := occupied()
	var above := Vector2(middle.x - extent.x / 2, box.position.y - extent.y - 10)
	var at := Vector2(INF, INF)
	# The explorer's head and body, which long words should not cover: there they slide along, still above the object.
	var head: Vector2 = model.get("player_head", Vector2(INF, INF))
	var body := Rect2(head - Vector2(24, 18) * unit, Vector2(48, 110) * unit)
	# What the explorer holds overhead counts as body.
	if head.is_finite():
		body = body.merge(Rect2(model.get("player_crown", head) - Vector2(24, 0) * unit, Vector2(48, 8) * unit))
	var spots := [above]
	if head.is_finite():
		if body.position.x - 4 >= box.position.x + 4:
			spots.append(Vector2(body.position.x - 4 - extent.x, above.y))
		if body.end.x + 4 <= box.end.x - 4:
			spots.append(Vector2(body.end.x + 4, above.y))
	spots.append_array(
		[
			Vector2(above.x, box.end.y + 10),
			Vector2(box.position.x - extent.x - 10, middle.y - extent.y / 2),
			Vector2(box.end.x + 10, middle.y - extent.y / 2)
		]
	)
	for turn in 2:
		if at.is_finite():
			break
		for spot: Vector2 in spots:
			var kept := spot.clamp(safe.position, safe.end - extent)
			var area := Rect2(kept, extent)
			if _free_at(kept, extent, blocked) and not area.intersects(box) \
					and (turn == 1 or not head.is_finite() or not area.intersects(body)):
				at = kept
				break
	# Hemmed in by controls: the nearest free place.
	if not at.is_finite():
		at = free_position(extent, above.round())
	if not at.is_finite():
		prompt.visible = false
		rects.prompt = Rect2()
		return
	at = at.round()
	prompt.position = at
	if prompt.size != extent:
		prompt.size = extent
		prompt.queue_redraw()
	prompt.aim(middle - at)
	rects.prompt = Rect2(at, extent)
	place("context", at, extent)

## A finger on a control. For the object in reach that is the object itself, never smaller than a fingertip, or its
## words.
func _over(id: String, point: Vector2, slack := 0.0) -> bool:
	if id != "context":
		return controls[id]._has_point(point - controls[id].position)
	if rects.context.has_area() and rects.context.grow(8 + slack).has_point(point):
		return true
	if not pointed.has_area():
		return false
	var least := maxf(56, 72 * unit)
	var room := (Vector2(least, least) - pointed.size).max(Vector2.ZERO) / 2
	return pointed.grow_individual(room.x + slack, room.y + slack, room.x + slack, room.y + slack).has_point(point)

## Over the explorer's head. Where that would cover a puzzle piece (model.keep_clear), the thought slides sideways past it,
## as little as it can and still near the head. With no such room it stays over the head: words over a piece are better
## than words over the explorer or none.
func _thought_position(extent: Vector2, over_head: Vector2, head: Vector2) -> Vector2:
	var pieces: Array = model.get("keep_clear", [])
	var usual := free_position(extent, over_head, true)
	if pieces.is_empty() or not usual.is_finite():
		return usual
	var taken: Array[Rect2] = []
	taken.assign(pieces)
	if _free_at(usual, extent, taken):
		return usual
	var blocked := occupied()
	blocked.append_array(taken)
	if rects.get("prompt", Rect2()).has_area():
		blocked.append(rects.prompt)
	var body := Rect2(head - Vector2(24, 0) * unit, Vector2(48, 92) * unit)
	blocked.append(body)
	var best := usual
	var least := extent.x
	for box: Rect2 in taken:
		for x: float in [box.position.x - extent.x - 8, box.end.x + 8]:
			var at := Vector2(x, over_head.y).round()
			var away := absf(x - over_head.x)
			if away < least and at == at.clamp(safe.position, safe.end - extent) and _free_at(at, extent, blocked):
				best = at
				least = away
	# The usual place can itself lie over the explorer, when a control or the object's words push it down: any free
	# place then.
	if best == usual and Rect2(usual, extent).intersects(body):
		var elsewhere := _free_search(extent, over_head, blocked)
		if elsewhere.is_finite():
			return elsewhere
	return best

## A free place for a bubble, as near as possible to where it wants to be.
func free_position(extent: Vector2, preferred: Vector2, avoid_prompt := false) -> Vector2:
	var blocked := occupied()
	# On an 8-unit grid, so a camera that glides does not ask for a new search each time.
	if avoid_prompt and rects.get("prompt", Rect2()).has_area():
		blocked.append(
			Rect2((rects.prompt.position / 8).floor() * 8, (rects.prompt.size / 8).ceil() * 8 + Vector2(8, 8))
		)
	# The answer depends only on these inputs, and the HUD asks again every refresh (12 times a second) with the same
	# ones while the explorer stands still. The search below tries one candidate at a time with plain loops, because
	# there can be up to 15,000 of them.
	var key := [extent, preferred, blocked, safe]
	if _free_cache.has(key):
		return _free_cache[key]
	if _free_cache.size() > 8:
		_free_cache.clear()
	var found := _free_search(extent, preferred, blocked)
	_free_cache[key] = found
	return found

func _free_at(at: Vector2, extent: Vector2, blocked: Array[Rect2]) -> bool:
	var area := Rect2(at.clamp(safe.position, safe.end - extent), extent).grow(3)
	for obstacle in blocked:
		if area.intersects(obstacle):
			return false
	return true

func _free_search(extent: Vector2, preferred: Vector2, blocked: Array[Rect2]) -> Vector2:
	for at: Vector2 in [
		preferred,
		Vector2(safe.get_center().x - extent.x / 2, safe.position.y + 92),
		safe.get_center() - extent / 2
	]:
		if _free_at(at, extent, blocked):
			return at.clamp(safe.position, safe.end - extent)
	# Exact obstacle edges preserve narrow usable bands that an8pxgrid can miss.
	var xs: Array[float] = [safe.position.x, safe.end.x - extent.x, preferred.x]
	var ys: Array[float] = [safe.position.y, safe.end.y - extent.y, preferred.y]
	for obstacle: Rect2 in blocked:
		xs.append_array([obstacle.position.x - extent.x - 4, obstacle.end.x + 4])
		ys.append_array([obstacle.position.y - extent.y - 4, obstacle.end.y + 4])
	for y: float in ys:
		for x: float in xs:
			if _free_at(Vector2(x, y), extent, blocked):
				return Vector2(x, y).clamp(safe.position, safe.end - extent)
	for y in range(int(safe.position.y), int(safe.end.y - extent.y) + 1, 8):
		for x in range(int(safe.position.x), int(safe.end.x - extent.x) + 1, 8):
			if _free_at(Vector2(x, y), extent, blocked):
				return Vector2(x, y).clamp(safe.position, safe.end - extent)
	return Vector2(INF, INF) # Visibility hides unplaceable optional content; caller can defer tutorial.

static func _same_words(a: String, b: String) -> bool:
	return a.strip_edges().trim_suffix(".").to_lower() == b.strip_edges().trim_suffix(".").to_lower()

## Shows a new model (a record made by world_input.gd). The HUD never changes the game itself.
func present(value: Dictionary) -> void:
	var old_selected: String = device.selected_mode
	model = value.duplicate(true)
	device = PROGRESS.normalize(value.get("device", {}))
	interaction_key = str(value.get("context_key", ""))
	labels.quest_title.text = str(value.get("quest_title", "Current objective"))
	labels.quest_title.tooltip_text = labels.quest_title.text
	labels.goal.text = str(value.get("goal", ""))
	var quests: Array = value.get("quests", [])
	var tracker: Dictionary = value.get("tracker", {})
	# One task: the tracker's part, or else the first task not yet done.
	var current := str(tracker.get("title", "")) if not tracker.is_empty() else ""
	if current.is_empty():
		for quest: Dictionary in quests:
			if quest.get("state", "") != "done":
				current = str(quest.get("text", ""))
				break
	# When the task is the story goal itself ("Find Pip"), it is written once.
	if _same_words(current, labels.goal.text):
		labels.goal.text = ""
	for i in 3:
		labels["quest_" + str(i)].text = current if i == 0 else ""
		labels["quest_" + str(i)].tooltip_text = labels["quest_" + str(i)].text
	_track(tracker)
	var thought := str(value.get("tutorial", ""))
	if thought != labels.tutorial.text:
		labels.tutorial.text = thought
		_thought_age = 0.0
		_idle = 0.0
	labels.feedback.text = str(value.get("feedback", ""))
	_mark_feedback(str(value.get("feedback_kind", "")))
	for mode: String in NAMES:
		controls[mode].locked = not device.unlocked_modes.has(mode)
		controls[mode].selected = device.selected_mode == mode
		controls[mode].tooltip_text = NAMES[mode] + (
			" · Learn " + LOCKS[mode] if controls[mode].locked else " · Select mode"
		)
		controls[mode].reduced = bool(value.get("reduced_effects", false))
		controls[mode].queue_redraw()
	controls.selected.locked = device.selected_mode.is_empty()
	controls.selected.glyph = controls[device.selected_mode].glyph if not device.selected_mode.is_empty() else null
	# The Fire stick's knob carries the selected mode's icon and colour.
	if not device.selected_mode.is_empty():
		controls.fire.glyph = controls[device.selected_mode].glyph
		controls.fire.tint = COLORS[device.selected_mode]
	controls.selected.mode = device.selected_mode
	controls.fire.mode = device.selected_mode
	controls.selected.tint = COLORS.get(device.selected_mode, Color("4b5e45"))
	controls.selected.tooltip_text = "Selected: " + NAMES.get(device.selected_mode, "None") + " · Cancel selection preview"
	controls.context.disabled = str(value.get("context", "")).is_empty() or not bool(value.get("context_enabled", true))
	if str(value.get("context", "")).is_empty():
		pointed = Rect2()
	for id in ["run", "jump", "fire"]:
		controls[id].disabled = not bool(value.get(id + "_enabled", true))
	controls.fire.disabled = controls.fire.disabled or device.selected_mode.is_empty()
	minimap.present(value.get("minimap", {}))
	reflow()
	if bool(model.get("modal", false)) or old_selected != device.selected_mode:
		reset_preview()
	else:
		for index in pointers.keys():
			var id: String = pointers[index]
			if id == "minimap":
				continue
			if id == "joystick":
				continue
			if not controls[id].visible or controls[id].disabled \
					or (id == "context" and _context_token != interaction_key):
				route_touch(index, Vector2.ZERO, false, true)

func _refresh_visibility() -> void:
	var modal := bool(model.get("modal", false))
	var active := supported and not modal
	for id in controls:
		controls[id].visible = active
		controls[id].queue_redraw()
	for id in labels:
		labels[id].visible = active
	labels.rotate.visible = not supported
	labels.rotate.text = "Rotate device to landscape" if safe.size.x < safe.size.y else "Larger landscape viewport required"
	labels.rotate.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	minimap.visible = active
	for i in 3:
		labels["quest_" + str(i)].visible = active and i < visible_quest_count
	labels.quest_title.visible = false
	labels.goal.visible = active and visible_quest_count > 0 and not labels.goal.text.is_empty()
	controls.context.visible = active and not str(model.get("context", "")).is_empty()
	labels.tutorial.visible = active and not labels.tutorial.text.is_empty() and rects.bubble.position.is_finite() and _thought_age < THOUGHT_TIME

## Lets go of every touch.
func reset_preview() -> void:
	if pointers.values().has("run"):
		hold_preview.emit("run", false)
	if pointers.values().has("fire") or not aim_value.is_zero_approx():
		aim_value = Vector2.ZERO
		aim_preview.emit(aim_value)
	pointers.clear()
	free_fingers.clear()
	_pinch_from = 0.0
	joystick_value = Vector2.ZERO
	preview_mode = ""
	_context_token = ""
	if controls.has("fire"):
		controls.fire.stick = Vector2.ZERO
	if prompt != null:
		prompt.press(false)
	for view in controls.values():
		view.set_pressed_no_signal(false)
		view.visual_override = ""
		view.queue_redraw()
	movement_preview.emit(Vector2.ZERO)
	queue_redraw()

func _request(id: String) -> void:
	if id in NAMES:
		if controls[id].locked:
			labels.feedback.text = "Learn " + LOCKS[id]
			return
		mode_requested.emit(id) # Do not mutate committed selection; adapter must confirm/save it.
	elif id == "selected":
		preview_mode = ""
		labels.feedback.text = ""
		selector_canceled.emit()
	elif id == "context":
		action_requested.emit("interact")
	else:
		action_requested.emit(id)

## A finger goes down or up. True when a control took it.
func route_touch(index: int, point: Vector2, pressed: bool, canceled := false) -> bool:
	if not supported or bool(model.get("modal", false)) or not _has_focus or _suspended or get_tree().paused:
		reset_preview()
		return false
	if pointers.has(index):
		var id: String = pointers[index]
		if pressed and not canceled:
			return true
		pointers.erase(index)
		if id == "minimap":
			if not canceled and minimap.visible and rects.minimap.has_point(point):
				action_requested.emit("map")
			return true
		if id == "joystick":
			joystick_value = Vector2.ZERO
			movement_preview.emit(joystick_value)
			queue_redraw()
			return true
		controls[id].set_pressed_no_signal(false)
		controls[id].queue_redraw()
		if id == "context":
			prompt.press(false)
		if id == "fire":
			aim_value = Vector2.ZERO
			controls.fire.stick = aim_value
			aim_preview.emit(aim_value)
		elif id == "run":
			hold_preview.emit(id, false)
		elif not canceled and _over(id, point, 24.0 if id == "context" else 0.0) \
				and (id != "context" or _context_token == interaction_key):
			_request(id)
		return true
	if not pressed or canceled:
		if free_fingers.erase(index):
			_pinch_from = _finger_gap()
		return false
	if rects.joystick.has_point(point) and not pointers.values().has("joystick"):
		pointers[index] = "joystick"
		route_drag(index, point)
		return true
	if minimap.visible and point.distance_to(rects.minimap.get_center()) <= rects.minimap.size.x / 2 \
			and not pointers.values().has("minimap"):
		pointers[index] = "minimap"
		return true
	for id: String in controls:
		var button: Button = controls[id]
		if not button.visible or button.disabled or pointers.values().has(id) or not _over(id, point):
			continue
		pointers[index] = id
		button.set_pressed_no_signal(true)
		button.queue_redraw()
		# The Fire stick starts where the thumb lands: at the centre it neither aims nor fires, so a tap does nothing.
		if id == "fire":
			route_drag(index, point)
		elif id == "run":
			hold_preview.emit(id, true)
		if id in NAMES:
			preview_mode = id
		if id == "context":
			_context_token = interaction_key
			prompt.press(true)
		return true
	if index >= 0:
		free_fingers[index] = point
		_pinch_from = _finger_gap()
	return free_fingers.size() == 2

func _finger_gap() -> float:
	if free_fingers.size() != 2:
		return 0.0
	var points: Array = free_fingers.values()
	return maxf(PINCH_MIN, points[0].distance_to(points[1]))

func _pinch(index: int, point: Vector2) -> bool:
	free_fingers[index] = point
	var gap := _finger_gap()
	if gap <= 0:
		return false
	# Each step starts a new measure, so a held pinch does not flicker between two scales.
	while gap >= _pinch_from * PINCH_STEP:
		_pinch_from *= PINCH_STEP
		zoom_requested.emit(-1 if PINCH_TOGETHER_ZOOMS_IN else 1)
	while gap <= _pinch_from / PINCH_STEP:
		_pinch_from /= PINCH_STEP
		zoom_requested.emit(1 if PINCH_TOGETHER_ZOOMS_IN else -1)
	return true

## A finger moves. True when a control or the pinch took it.
func route_drag(index: int, point: Vector2) -> bool:
	if free_fingers.has(index):
		return _pinch(index, point)
	if not pointers.has(index):
		return false
	if pointers[index] == "joystick":
		joystick_value = ((point - rects.joystick.get_center()) / (rects.joystick.size.x * .32)).limit_length()
		if joystick_value.length() < .12:
			joystick_value = Vector2.ZERO
		movement_preview.emit(joystick_value)
		queue_redraw()
	elif pointers[index] == "fire":
		aim_value = aim_from(point)
		controls.fire.stick = aim_value
		controls.fire.queue_redraw()
		aim_preview.emit(aim_value)
	return true

## The stick's push for a point on screen: 0 to 1 of its reach, in the pushed direction. A tap is zero.
func aim_from(point: Vector2) -> Vector2:
	if not rects.has("fire"):
		return Vector2.ZERO
	var area: Rect2 = rects.fire
	var value := ((point - area.get_center()) / (area.size.x * AIM_REACH)).limit_length()
	return Vector2.ZERO if value.length() < AIM_DEAD else value

func _input(event: InputEvent) -> void:
	if not preview_input:
		return
	# A native touch owns its own ID. Godot's emulated mouse must not claim it first.
	if event is InputEventMouse and event.device == InputEvent.DEVICE_ID_EMULATION:
		return
	var used := false
	if event is InputEventScreenTouch:
		used = route_touch(event.index, event.position, event.pressed, event.canceled)
	elif event is InputEventScreenDrag:
		used = route_drag(event.index, event.position)
	elif event is InputEventMouseButton and event.pressed \
			and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		used = supported and not bool(model.get("modal", false)) and _has_focus and not _suspended and not get_tree().paused
		if used:
			zoom_requested.emit(1 if event.button_index == MOUSE_BUTTON_WHEEL_UP else -1)
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		used = route_touch(-2, event.position, event.pressed)
	elif event is InputEventMouseMotion:
		used = route_drag(-2, event.position)
		if not used:
			for button in controls.values():
				button.visual_override = "hovered" if not button.locked and not button.disabled and button.visible and button._has_point(
					event.position - button.position
				) else ""
				button.queue_redraw()
	if used:
		get_viewport().set_input_as_handled()

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_has_focus = false
	elif what == NOTIFICATION_APPLICATION_FOCUS_IN:
		_has_focus = true
	elif what == NOTIFICATION_APPLICATION_PAUSED:
		_suspended = true
	elif what == NOTIFICATION_APPLICATION_RESUMED:
		_suspended = false
	if what in [NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_EXIT_TREE]:
		reset_preview()

func _process(delta: float) -> void:
	if get_tree().paused and not (pointers.is_empty() and free_fingers.is_empty()):
		reset_preview()
	if get_tree().paused:
		return
	_clock += delta
	var was_shown := _thought_age < THOUGHT_TIME
	_thought_age += delta
	_idle = 0.0 if bool(model.get("moving", false)) else _idle + delta
	if _idle >= IDLE_TIME and _thought_age >= THOUGHT_TIME:
		_thought_age = 0.0
		_idle = 0.0
	if was_shown != (_thought_age < THOUGHT_TIME):
		_refresh_visibility()
	if _loss_age >= 0:
		_loss_age += delta
		if _loss_age >= LOSS_TIME:
			_loss_age = -1.0
			_lost.clear()
	# The glow breathes and the lost glow fades, so the tracker redraws while it is shown.
	if not model.get("tracker", {}).is_empty() or labels.tutorial.visible:
		queue_redraw()

## A wrong step lowers the count: the glows that are lost fade and break up instead of vanishing.
func _track(tracker: Dictionary) -> void:
	var title := str(tracker.get("title", ""))
	var lit := int(tracker.get("lit", 0))
	if title == _track_title and lit < _track_lit:
		_lost = range(lit, _track_lit)
		_loss_age = 0.0
	elif title != _track_title:
		_lost.clear()
		_loss_age = -1.0
	_track_title = title
	_track_lit = lit

## One step icon: bell, ice, hinge or crank, in a small square. Glowing when lit.
func _icon(kind: String, area: Rect2, lit: bool, glow: float) -> void:
	var c := area.get_center()
	var r := area.size.y * .42
	if glow > 0.0:
		for k in 3:
			draw_circle(c, r * (1.15 + k * .22), Color(1.0, .78, .38, glow * (.34 - k * .1)))
	var ink := Color("fff1c4") if lit else Color(.86, .88, .8, .55)
	var fill := Color("f5b23c") if lit else Color(.2, .28, .22, .8)
	match kind:
		"bell":
			var body := PackedVector2Array(
				[
					c + Vector2(-r * .15, -r * .95), c + Vector2(r * .15, -r * .95),
					c + Vector2(r * .55, -r * .35), c + Vector2(r * .7, r * .5), c + Vector2(r * .95, r * .7),
					c + Vector2(-r * .95, r * .7), c + Vector2(-r * .7, r * .5),
					c + Vector2(-r * .55, -r * .35)
				]
			)
			draw_colored_polygon(body, fill)
			body.append(body[0])
			draw_polyline(body, Color("132226"), 3.5, true)
			draw_polyline(body, ink, 1.5, true)
			draw_circle(c + Vector2(0, r * .85), r * .2, Color("132226"))
			draw_circle(c + Vector2(0, r * .85), r * .16, ink)
		"ice":
			var hexa := PackedVector2Array()
			for k in 6:
				hexa.append(c + Vector2.from_angle(k * TAU / 6 + PI / 6) * r)
			draw_colored_polygon(hexa, Color("b4f5e3") if lit else fill)
			hexa.append(hexa[0])
			draw_polyline(hexa, Color("132226"), 3.5, true)
			draw_polyline(hexa, ink, 1.5, true)
			draw_line(c + Vector2(-r * .4, -r * .2), c + Vector2(r * .3, r * .35), ink, 1.2, true)
		"hinge":
			draw_rect(Rect2(c - Vector2(r * .9, r * .25), Vector2(r * 1.8, r * .5)).grow(1.5), Color("132226"))
			draw_rect(Rect2(c - Vector2(r * .9, r * .25), Vector2(r * 1.8, r * .5)), fill)
			draw_rect(Rect2(c - Vector2(r * .9, r * .25), Vector2(r * 1.8, r * .5)), ink, false, 1.5)
			draw_circle(c, r * .42 + 1.5, Color("132226"))
			draw_circle(c, r * .42, ink if lit else fill)
			draw_arc(c, r * .42, 0, TAU, 20, ink, 1.5, true)
		_:
			draw_arc(c, r * .8, 0, TAU, 24, Color("132226"), 4.0, true)
			draw_arc(c, r * .8, 0, TAU, 24, ink, 2.0, true)
			draw_circle(c, r * .25, fill)
			for k in 4:
				draw_line(c, c + Vector2.from_angle(k * PI / 2 + .4) * r * .8, ink, 1.5, true)

func _draw_tracker(area: Rect2, tracker: Dictionary) -> void:
	var steps: Array = tracker.get("steps", [])
	var lit := int(tracker.get("lit", 0))
	if steps.is_empty():
		return
	var size_px := minf(area.size.y, area.size.x / maxf(1, steps.size()) - 6)
	var breathe := .75 + .25 * sin(_clock * 3.2)
	# A tracker may size its icons (the bells, big to small by pitch). Smaller icons stand on the same baseline.
	var scales: Array = tracker.get("scales", [])
	for i in steps.size():
		var s: float = clampf(float(scales[i]), .3, 1.0) if i < scales.size() else 1.0
		var box := Rect2(
			area.position + Vector2(i * (size_px + 8) + size_px * (1.0 - s) * .5, size_px * (1.0 - s)),
			Vector2(size_px * s, size_px * s)
		)
		var glow := breathe if i < lit else 0.0
		if _lost.has(i) and _loss_age >= 0:
			# The lost glow fades and breaks into a few rising specks.
			var t := _loss_age / LOSS_TIME
			glow = (1.0 - t) * .9
			for k in 5:
				var a := Vector2.from_angle(k * TAU / 5 + i) * box.size.x * (.35 + t * .5)
				draw_circle(box.get_center() + a - Vector2(0, t * 10), 2.0 * (1.0 - t), Color(1, .8, .4, 1.0 - t))
		_icon(str(steps[i]), box, i < lit, glow)

func polygon(points: Array, at: Vector2, color: Color) -> void:
	var p := PackedVector2Array()
	for point: Vector2 in points:
		p.append(point + at)
	draw_colored_polygon(p, color)
	p.append(p[0])
	draw_polyline(p, Color("d9dfc2"), 1.5, true)

func panel(area: Rect2, cream := false) -> void:
	var style := StyleBoxFlat.new()
	style.bg_color = Color("f5e9c2") if cream else Color(.11, .18, .12, .83)
	style.border_color = Color("bbbe9c")
	style.set_border_width_all(2)
	style.set_corner_radius_all(10)
	style.shadow_color = Color(0, 0, 0, .25)
	style.shadow_size = 4
	draw_style_box(style, area)

func _draw() -> void:
	if rects.is_empty() or not supported or bool(model.get("modal", false)):
		return
	var tracker: Dictionary = model.get("tracker", {})
	# The objective has no panel and no backing: the icons carry their own dark outline.
	if visible_quest_count > 0 and not tracker.is_empty():
		_draw_tracker(rects.tracker_icons, tracker)
	var stick: Rect2 = rects.joystick
	var center := stick.get_center()
	var radius := stick.size.x / 2
	# A brass ring with its four marks over a dark, see-through middle; a leather grip.
	var cells := PIXEL.sized("kit_pad", stick.size.x)
	var k := PIXEL.fit(Vector2.ONE * cells, stick.size)
	draw_circle(center, cells * .5 * k - 4 * k, Color(PIXEL.SEPIA, .5))
	PIXEL.frame(self, "kit_pad_%d" % cells, "idle", stick)
	var knob := ((center + joystick_value * radius * .32) / k).round() * k
	var grip := PIXEL.sized("kit_grip", cells * .37 * PIXEL.SCALE)
	PIXEL.frame(
		self,
		"kit_grip_%d" % grip,
		"pressed" if not joystick_value.is_zero_approx() else "normal",
		Rect2(knob - Vector2.ONE * grip * .5 * k, Vector2.ONE * grip * k)
	)
	if labels.tutorial.visible:
		# A thought bubble: rounded cloud, then three small puffs down to the explorer's head.
		var bubble := Rect2((rects.bubble.position / 2).round() * 2, (rects.bubble.size / 2).round() * 2)
		PIXEL.nine(self, "kit_bubble", "idle", bubble)
		var head: Vector2 = model.get("player_crown", Vector2(bubble.get_center().x, bubble.end.y + 30))
		var from := Vector2(clampf(head.x, bubble.position.x + 16, bubble.end.x - 16), bubble.end.y)
		# Three square puffs, big to small, down to the explorer's head.
		for n in 3:
			var t := (n + 1) / 4.0
			var puff := (from.lerp(head, t) / 2).round() * 2
			var r := 6.0 - n * 2.0
			draw_rect(Rect2(puff - Vector2.ONE * (r + 2), Vector2.ONE * (r + 2) * 2), PIXEL.SEPIA)
			draw_rect(Rect2(puff - Vector2.ONE * r, Vector2.ONE * r * 2), PIXEL.CREAM)

## Tint the feedback line by its kind and set the mark just left of its centred text, at a whole-pixel scale.
func _mark_feedback(kind: String) -> void:
	var label: Label = labels.feedback
	if FEEDBACK_TINT.has(kind):
		label.add_theme_color_override("font_color", FEEDBACK_TINT[kind])
	else:
		label.add_theme_color_override("font_color", PIXEL.TEXT)
	feedback_mark.visible = feedback_marks.has(kind) and not label.text.is_empty() and rects.has("feedback")
	if not feedback_mark.visible:
		return
	feedback_mark.texture = feedback_marks[kind]
	var px := float(maxi(1, roundi(unit)))
	var side := 24.0 * px
	var font_px: int = label.get_theme_font_size("font_size")
	var text_w := minf(FONT.get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_px).x, label.size.x)
	var area: Rect2 = rects.feedback
	feedback_mark.size = Vector2.ONE * side
	feedback_mark.position = (
		Vector2(area.get_center().x - text_w / 2 - side - 2, area.get_center().y - side * 0.55)
	).round()
