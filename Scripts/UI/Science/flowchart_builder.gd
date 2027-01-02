class_name FlowchartBuilder
extends Control
## The flowchart builder. A row of boxes from a flowchart in heat_particles.gd: a state, then a change with its heat
## tag, then a state, and so on. It wraps onto more lines on a narrow screen. The tray holds the three states, the four
## changes and the two heat tags; a tile can be used again. Touch: tap a tile, then tap a box. Tapping a filled box with
## no tile chosen empties it. Targets are at least 48 pixels. "Check" marks each box right (a tick), wrong (a "?" and
## why) or empty. Nothing in the world changes until the level reads a correct result. read_only (the Journal) shows a
## saved flowchart.

const STYLE := preload("res://Scripts/UI/Support/support_style.gd")
const CONTENT := preload("res://Scripts/Content/Learning/heat_particles.gd")
const TEXT := preload("res://Scripts/UI/Theme/text_size.gd")

signal checked(result: Dictionary, placed: Array)
signal closed
const TARGET := 48.0

## The card's width where the screen has room, and a box wide enough for the longest change with its mark.
const WIDE := 1120.0
const BOX_WIDE := 188.0
var chart_id := ""
var boxes: Array = []
var placed: Array = []
var heat: Dictionary = {}
var result: Dictionary = {}
var chosen := ""
var read_only := false
var shade: ColorRect
var card: PanelContainer
var title: Label
var row: HFlowContainer
var status: Label
var tray: VBoxContainer
var check_button: Button
var close_button: Button
var box_buttons: Array = [] # per box: {"token":Button, "heat":Button or null}
var tile_buttons: Dictionary = {}

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade = ColorRect.new()
	shade.name = "Shade"
	shade.color = Color(.02, .06, .17, .6)
	shade.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	card = PanelContainer.new()
	card.name = "Card"
	card.add_theme_stylebox_override("panel", STYLE.paper())
	add_child(card)
	card.theme = STYLE.theme_for()
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	card.add_child(column)
	title = Label.new()
	title.name = "Title"
	TEXT.apply(title, TEXT.HEADING)
	title.add_theme_color_override("font_color", STYLE.AMBER)
	column.add_child(title)
	row = HFlowContainer.new()
	row.name = "Boxes"
	row.alignment = FlowContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("h_separation", 2)
	row.add_theme_constant_override("v_separation", 10)
	column.add_child(row)
	# The states and the changes on one line, the two heat tags on the next.
	tray = VBoxContainer.new()
	tray.name = "Tray"
	tray.add_theme_constant_override("separation", 8)
	column.add_child(tray)
	var lines: Array[HBoxContainer] = []
	for i in 2:
		var line := HBoxContainer.new()
		line.alignment = BoxContainer.ALIGNMENT_CENTER
		line.add_theme_constant_override("separation", 8)
		tray.add_child(line)
		lines.append(line)
	for token: String in CONTENT.STATES + CONTENT.CHANGES + CONTENT.HEATS:
		var tile := Button.new()
		tile.name = "Tile_" + token
		tile.text = CONTENT.short_name(token)
		tile.toggle_mode = true
		tile.custom_minimum_size = Vector2(96, TARGET)
		TEXT.apply(tile, TEXT.SMALL)
		tile.pressed.connect(_tile_pressed.bind(token))
		lines[1 if token in CONTENT.HEATS else 0].add_child(tile)
		tile_buttons[token] = tile
	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 10)
	column.add_child(buttons)
	status = Label.new()
	status.name = "Status"
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	TEXT.apply(status, TEXT.BODY)
	status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	status.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	buttons.add_child(status)
	check_button = Button.new()
	check_button.name = "Check"
	check_button.text = "Check"
	check_button.theme_type_variation = &"MainTag"
	check_button.custom_minimum_size = Vector2(150, TARGET)
	check_button.size_flags_vertical = Control.SIZE_SHRINK_END
	buttons.add_child(check_button)
	close_button = Button.new()
	close_button.name = "Close"
	close_button.text = "Close"
	close_button.theme_type_variation = &"Tag"
	close_button.custom_minimum_size = Vector2(150, TARGET)
	close_button.size_flags_vertical = Control.SIZE_SHRINK_END
	buttons.add_child(close_button)
	check_button.pressed.connect(check)
	close_button.pressed.connect(func(): if visible: closed.emit())
	resized.connect(reflow)
	hide()

## Opens one flowchart of heat_particles.gd. start: tokens already placed (the Journal passes the saved chart, whose
## heat tags are the ones each change needs).
func present(id: String, start: Array = [], journal := false) -> bool:
	var chart: Dictionary = CONTENT.FLOWCHARTS.get(id, {})
	if chart.is_empty():
		return false
	chart_id = id
	boxes = chart.boxes
	read_only = journal
	chosen = ""
	result = {}
	placed = []
	heat = {}
	for i in boxes.size():
		placed.append(str(start[i]) if i < start.size() else "")
	if read_only:
		for i in boxes.size():
			if CONTENT.token_kind(str(boxes[i])) == "change":
				heat[i] = CONTENT.change_heat(str(placed[i]))
	title.text = str(chart.title)
	tray.visible = not read_only
	check_button.visible = not read_only
	close_button.text = "Back" if read_only else "Close"
	status.text = "Your flowchart." if read_only else "Put the steps in order: a state, the change that comes next with its heat, then the new state."
	_build_boxes()
	if read_only:
		result = CONTENT.check_flowchart(chart_id, placed, heat)
	_refresh()
	add_to_group("teaching_modal")
	show()
	reflow()
	reflow.call_deferred()
	(close_button if read_only else check_button).grab_focus.call_deferred()
	return true

func close() -> void:
	if is_in_group("teaching_modal"):
		remove_from_group("teaching_modal")
	hide()

func _build_boxes() -> void:
	for child in row.get_children():
		row.remove_child(child)
		child.queue_free()
	box_buttons.clear()
	for i in boxes.size():
		if i > 0:
			var arrow := Label.new()
			arrow.text = "→"
			TEXT.apply(arrow, TEXT.BODY)
			arrow.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			arrow.custom_minimum_size = Vector2(18, TARGET)
			arrow.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
			row.add_child(arrow)
		var cell := VBoxContainer.new()
		cell.add_theme_constant_override("separation", 4)
		row.add_child(cell)
		var token := Button.new()
		token.name = "Box%d" % i
		token.custom_minimum_size = Vector2(BOX_WIDE * TEXT.grow(), TARGET)
		token.clip_text = true
		TEXT.apply(token, TEXT.SMALL)
		token.pressed.connect(_box_pressed.bind(i, "token"))
		cell.add_child(token)
		var tag: Button = null
		if CONTENT.token_kind(str(boxes[i])) == "change":
			tag = Button.new()
			tag.name = "Heat%d" % i
			tag.custom_minimum_size = Vector2(BOX_WIDE * TEXT.grow(), TARGET)
			TEXT.apply(tag, TEXT.SMALL)
			tag.pressed.connect(_box_pressed.bind(i, "heat"))
			cell.add_child(tag)
		box_buttons.append({"token": token, "heat": tag})

func _tile_pressed(token: String) -> void:
	chosen = "" if chosen == token else token
	_refresh()

func _box_pressed(index: int, part: String) -> void:
	if read_only:
		return
	var wants_heat := part == "heat"
	if chosen.is_empty():
		if wants_heat:
			heat.erase(index)
		else:
			placed[index] = ""
	elif (CONTENT.token_kind(chosen) == "heat") != wants_heat:
		status.text = "That box takes a heat tag." if wants_heat else "Heat tags go in the small box under a change."
		return
	elif wants_heat:
		heat[index] = chosen
		chosen = ""
	else:
		placed[index] = chosen
		chosen = ""
	result = {}
	_refresh()

## Marks every box. Emits checked; the level decides what a correct flowchart does.
func check() -> Dictionary:
	result = CONTENT.check_flowchart(chart_id, placed, heat)
	if result.correct:
		status.text = "Every step is right. The same water changed, and changed back."
	else:
		for entry: Dictionary in result.boxes:
			if entry.result != "right":
				status.text = entry.why
				break
	_refresh()
	checked.emit(result, placed.duplicate())
	return result

func _refresh() -> void:
	for token: String in tile_buttons:
		tile_buttons[token].set_pressed_no_signal(token == chosen)
	for i in box_buttons.size():
		var outcome := str(result.get("boxes", [])[i].result) if result.has("boxes") else ""
		var mark := "✓ " if outcome == "right" else ("? " if outcome == "wrong" else "")
		var kind := CONTENT.token_kind(str(boxes[i]))
		box_buttons[i].token.text = mark + (
			CONTENT.short_name(placed[i]) if not str(placed[i]).is_empty() else (
				"state" if kind == "state" else "change"
			)
		)
		box_buttons[i].token.modulate = Color(1, 1, 1, 1) if not str(placed[i]).is_empty() else Color(1, 1, 1, .7)
		if box_buttons[i].heat != null:
			box_buttons[i].heat.text = CONTENT.token_name(str(heat[i])) if heat.has(i) else "heat"
			box_buttons[i].heat.modulate = Color(1, 1, 1, 1) if heat.has(i) else Color(1, 1, 1, .7)

func reflow() -> void:
	if not is_node_ready():
		return
	shade.position = Vector2.ZERO
	shade.size = size
	var safe := Rect2(Vector2.ZERO, size).grow(-12)
	if OS.has_feature("android"):
		var display := DisplayServer.get_display_safe_area()
		var inverse := get_viewport().get_screen_transform().affine_inverse()
		safe = safe.intersection(
			Rect2(
				inverse * Vector2(display.position),
				inverse * Vector2(display.end) - inverse * Vector2(display.position)
			)
		)
	var width := minf(WIDE, safe.size.x)
	var panel_style := card.get_theme_stylebox("panel")
	var inner := width - (
		panel_style.get_margin(SIDE_LEFT) + panel_style.get_margin(SIDE_RIGHT) if panel_style else 0.0
	)
	row.custom_minimum_size.x = inner
	tray.custom_minimum_size.x = inner
	card.size = Vector2(width, 0)
	card.size = Vector2(width, minf(card.get_combined_minimum_size().y, safe.size.y))
	card.position = (safe.get_center() - card.size / 2).round()
