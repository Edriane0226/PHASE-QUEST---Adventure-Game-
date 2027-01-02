class_name ControlEditor
extends Control
## Settings, Edit controls: the player drags each touch control to where the thumb rests and makes it bigger or smaller.
## It shows the real HUD (world_hud.gd) with example values, so what is seen here is what the game shows. Nothing is
## kept until Save. The shaded strips are where a phone's own swipes begin.

const HUD = preload("res://Scripts/UI/WorldHUD/world_hud.gd")
const LAYOUT = preload("res://Scripts/UI/WorldHUD/control_layout.gd")
const STYLE = preload("res://Scripts/UI/Support/support_style.gd")

signal closed(saved: bool)
const HINT := "Drag a control to move it. Tap it to change its size."
const SHADE := Color(.03, .09, .25, .72)

## A finger that moves less than this has only tapped.
const DRAG_FROM := 8.0

## The strips along the edges, in units of a 1280x720 screen.
const STRIP_SIDE := 44.0
const STRIP_BOTTOM := 36.0
const ROUND := ["fire", "jump", "run", "lens", "thermal", "cryo", "selected", "minimap"]

## A solid ground behind everything, for the title menu, where there is no game behind the shade.
var solid := false
var safe_override := Rect2()
var hud: Control
var marks: Control
var panel: PanelContainer
var title: Label
var hint: Label
var chosen_name: Label
var smaller: Button
var bigger: Button
var actions: Dictionary = {}
var layout: Dictionary = {}
var chosen := ""
var _finger := -99
var _from := Vector2.ZERO
var _offset := Vector2.ZERO
var _dragging := false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_STOP
	focus_mode = Control.FOCUS_NONE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layout = LAYOUT.read()
	hud = HUD.new()
	hud.name = "Example"
	hud.safe_override = safe_override
	add_child(hud)
	hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hud.present(
		{
			"device": {
				"version": 1,
				"unlocked_modes": {"thermal": true, "cryo": true, "lens": true},
				"selected_mode": "thermal"
			}
		}
	)
	marks = Control.new()
	marks.name = "Marks"
	marks.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(marks)
	marks.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	marks.draw.connect(_draw_marks)
	_build_panel()
	resized.connect(_resized)
	hud.set_custom(layout)
	_refresh()
	_settle.call_deferred()

func _build_panel() -> void:
	panel = PanelContainer.new()
	panel.name = "Tools"
	panel.theme = STYLE.theme_for()
	panel.add_theme_stylebox_override("panel", STYLE.card())
	add_child(panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	panel.add_child(column)
	title = Label.new()
	title.text = "Edit controls"
	STYLE.TEXT.apply(title, STYLE.TEXT.HEADING)
	title.add_theme_color_override("font_color", STYLE.AMBER)
	column.add_child(title)
	hint = Label.new()
	hint.name = "Hint"
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.custom_minimum_size = Vector2(480, 68) * STYLE.TEXT.grow()
	hint.text = HINT
	column.add_child(hint)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	column.add_child(row)
	smaller = _button(row, "−", resize.bind(-1))
	chosen_name = Label.new()
	chosen_name.name = "Chosen"
	chosen_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	chosen_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	STYLE.TEXT.apply(chosen_name, STYLE.TEXT.BODY)
	row.add_child(chosen_name)
	bigger = _button(row, "+", resize.bind(1))
	smaller.name = "Smaller"
	bigger.name = "Bigger"
	smaller.tooltip_text = "Smaller"
	bigger.tooltip_text = "Bigger"
	for view in [smaller, bigger]:
		view.custom_minimum_size = Vector2(72, 52)
		STYLE.TEXT.apply(view, STYLE.TEXT.HEADING)
	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 10)
	column.add_child(foot)
	for spec in [["reset", "Put all back", reset], ["cancel", "Cancel", cancel], ["save", "Save", save]]:
		var view := _button(foot, spec[1], spec[2])
		view.name = str(spec[0]).capitalize()
		view.theme_type_variation = &"MainTag" if spec[0] == "save" else &"Tag"
		view.custom_minimum_size = Vector2(160 if spec[0] == "reset" else 124, 50)
		view.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		actions[spec[0]] = view

func _button(parent: Node, words: String, call: Callable) -> Button:
	var view := Button.new()
	view.text = words
	view.pressed.connect(call)
	parent.add_child(view)
	return view

func _resized() -> void:
	_drop()
	hud.reflow()
	_refresh()
	_settle()

## The tools stand in the free space nearest the middle, never on a control.
func _settle() -> void:
	panel.size = Vector2.ZERO
	panel.size = panel.get_combined_minimum_size()
	var middle: Vector2 = hud.safe.get_center() - panel.size / 2 - Vector2(0, 40)
	var at: Vector2 = hud.free_position(panel.size, middle)
	panel.position = (at if at.is_finite() else middle).round()

func _refresh() -> void:
	var touching := clashes(hud)
	hint.text = HINT if touching.is_empty() else "%s and %s touch. Move one of them away." % [
		_label(touching[0][0]),
		_label(touching[0][1])
	]
	hint.add_theme_color_override("font_color", STYLE.INK if touching.is_empty() else STYLE.WARN)
	chosen_name.text = "Tap a control" if chosen.is_empty() else "%s  %d%%" % [
		LAYOUT.NAMES[chosen],
		roundi(LAYOUT.scale_of(_step()) * 100)
	]
	smaller.disabled = chosen.is_empty() or _step() <= LAYOUT.SMALLEST or minf(
		hud.rects[chosen].size.x,
		hud.rects[chosen].size.y
	) <= 44.5
	bigger.disabled = chosen.is_empty() or _step() >= LAYOUT.BIGGEST
	actions.save.disabled = not touching.is_empty()
	actions.reset.disabled = layout.is_empty()
	marks.queue_redraw()

static func _label(id: String) -> String:
	return LAYOUT.NAMES.get(id, "")

func _step() -> int:
	return int(layout[chosen].step) if layout.has(chosen) else 0

## Every pair of controls that touch each other.
static func clashes(view: Control) -> Array:
	var found: Array = []
	var ids: Array = LAYOUT.IDS
	for i in ids.size():
		for j in range(i + 1, ids.size()):
			var a: Rect2 = view.rects[ids[i]]
			var b: Rect2 = view.rects[ids[j]]
			if not a.intersects(b):
				continue
			# Two round buttons may share a corner of their boxes without touching.
			if ids[i] in ROUND and ids[j] in ROUND \
					and a.get_center().distance_to(b.get_center()) >= (a.size.x + b.size.x) / 2:
				continue
			found.append([ids[i], ids[j]])
	return found

func control_at(point: Vector2) -> String:
	var best := ""
	for id: String in LAYOUT.IDS:
		if hud.rects[id].grow(8).has_point(point) \
				and (best.is_empty() or hud.rects[id].get_area() < hud.rects[best].get_area()):
			best = id
	return best

func _keep(id: String, middle: Vector2, step: int) -> void:
	layout[id] = {"at": (middle - hud.safe.position) / hud.safe.size, "step": step}
	hud.set_custom(layout)
	# What the HUD made of it: kept on the screen.
	layout[id].at = (hud.rects[id].get_center() - hud.safe.position) / hud.safe.size

func resize(by: int) -> void:
	if chosen.is_empty():
		return
	var next := clampi(_step() + by, LAYOUT.SMALLEST, LAYOUT.BIGGEST)
	_keep(chosen, hud.rects[chosen].get_center(), next)
	_refresh()
	_settle()

func reset() -> void:
	layout = {}
	hud.set_custom(layout)
	_refresh()
	_settle()

func cancel() -> void:
	closed.emit(false)

func save() -> void:
	if not clashes(hud).is_empty():
		return
	if LAYOUT.write(layout):
		closed.emit(true)
		return
	hint.text = "Your controls could not be saved. Try again."
	hint.add_theme_color_override("font_color", STYLE.WARN)

func press(finger: int, point: Vector2) -> void:
	if _finger != -99:
		return
	var id := control_at(point)
	if id.is_empty():
		return
	chosen = id
	_finger = finger
	_from = point
	_offset = hud.rects[id].get_center() - point
	_dragging = false
	_refresh()

## A finger or the mouse moves while held down.
func drag(finger: int, point: Vector2) -> void:
	if finger != _finger:
		return
	if not _dragging:
		if point.distance_to(_from) < DRAG_FROM:
			return
		_dragging = true
		panel.hide()
	_keep(chosen, point + _offset, _step())
	_refresh()

func release(finger: int) -> void:
	if finger != _finger:
		return
	_drop()
	_settle()

func _drop() -> void:
	_finger = -99
	_dragging = false
	panel.show()

func _gui_input(event: InputEvent) -> void:
	# A finger comes as a touch; the mouse event Godot copies from it is not a second one.
	if event is InputEventMouse and event.device == InputEvent.DEVICE_ID_EMULATION:
		return
	if event is InputEventScreenTouch:
		if event.pressed:
			press(event.index, event.position)
		else:
			release(event.index)
	elif event is InputEventScreenDrag:
		drag(event.index, event.position)
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			press(-2, event.position)
		else:
			release(-2)
	elif event is InputEventMouseMotion:
		drag(-2, event.position)
	else:
		return
	accept_event()

func _notification(what: int) -> void:
	if what in [NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_APPLICATION_PAUSED] and is_node_ready() \
			and _finger != -99:
		_drop()
		_settle()

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color("0d2f57") if solid else SHADE)

func _draw_marks() -> void:
	var k: float = hud.unit
	var band := Color(STYLE.PIXEL.CREAM, .13)
	var line := Color(STYLE.PIXEL.CREAM, .45)
	var side := STRIP_SIDE * k
	var low := STRIP_BOTTOM * k
	marks.draw_rect(Rect2(0, size.y - low, size.x, low), band)
	for x: float in [0.0, size.x - side]:
		marks.draw_rect(Rect2(x, 0, side, size.y - low), band)
	marks.draw_dashed_line(Vector2(side, 0), Vector2(side, size.y - low), line, 2, 10)
	marks.draw_dashed_line(Vector2(size.x - side, 0), Vector2(size.x - side, size.y - low), line, 2, 10)
	marks.draw_dashed_line(Vector2(0, size.y - low), Vector2(size.x, size.y - low), line, 2, 10)
	var words := "Phone swipe area"
	var px := STYLE.TEXT.of(maxf(STYLE.TEXT.SMALL, STYLE.TEXT.SMALL * k))
	marks.draw_string_outline(
		STYLE.FONT,
		Vector2(side + 10, size.y - low / 2 + px * .35),
		words,
		HORIZONTAL_ALIGNMENT_LEFT,
		-1,
		px,
		4,
		STYLE.INK
	)
	marks.draw_string(
		STYLE.FONT,
		Vector2(side + 10, size.y - low / 2 + px * .35),
		words,
		HORIZONTAL_ALIGNMENT_LEFT,
		-1,
		px,
		STYLE.PIXEL.CREAM
	)
	if not chosen.is_empty():
		_corners(hud.rects[chosen].grow(5), Color("f5b23c"))
	# Controls that touch: a whole red frame, not only a colour.
	for pair: Array in clashes(hud):
		for id: String in pair:
			marks.draw_rect(hud.rects[id].grow(3), STYLE.INK, false, 8)
			marks.draw_rect(hud.rects[id].grow(3), Color("f08a7c"), false, 4)

## Four corners round the chosen control.
func _corners(box: Rect2, colour: Color) -> void:
	var arm := minf(22, box.size.x * .3)
	for corner: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(0, 1), Vector2(1, 1)]:
		var at := box.position + box.size * corner
		var turn := Vector2(1, 1) - corner * 2
		for pass_no in 2:
			var wide := 8.0 if pass_no == 0 else 4.0
			var ink: Color = STYLE.INK if pass_no == 0 else colour
			marks.draw_line(at - Vector2(turn.x * wide / 2, 0), at + Vector2(turn.x * arm, 0), ink, wide)
			marks.draw_line(at - Vector2(0, turn.y * wide / 2), at + Vector2(0, turn.y * arm), ink, wide)
