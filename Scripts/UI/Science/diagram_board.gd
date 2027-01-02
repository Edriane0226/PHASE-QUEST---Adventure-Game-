class_name DiagramBoard
extends Control
## The change-of-state diagram board. Three states in a row (solid, liquid, gas) and four arrows between them: the
## forward arrows on top, the return arrows below. Each arrow has a slot for the change and a slot for its heat tag. The
## tray holds the four changes and "Heat in" / "Heat out". Touch: tap a tile, then tap a slot. Tapping a filled slot
## with no tile chosen empties it. Every target is at least 48 pixels. "Check" marks each arrow: right (a tick and its
## particle clip), wrong (a "?" and why), or empty. A wrong arrow changes nothing in the world (shared rule: a wrong
## idea is safe and can be undone). read_only (the Journal) shows a saved diagram with its particle clips and no tray.

const STYLE := preload("res://Scripts/UI/Support/support_style.gd")
const CONTENT := preload("res://Scripts/Content/Learning/heat_particles.gd")
const TEXT := preload("res://Scripts/UI/Theme/text_size.gd")
const STAGE := preload("res://Scripts/UI/Science/particle_stage.gd")

signal checked(result: Dictionary, placed: Dictionary)
signal closed
const TARGET := 48.0

## The card's width where the screen has room, and the height of the particle clip under the diagram.
const WIDE := 1120.0
const CLIP_TALL := 160.0

## The widest change name with its mark, and the widest heat tag.
const CHANGE_WIDE := 190.0
const HEAT_WIDE := 124.0
var placed: Dictionary = {}
var result: Dictionary = {}
var chosen := ""
var read_only := false
var shade: ColorRect
var card: PanelContainer
var title: Label
var canvas: Control
var model_box: STAGE
var model: Node2D
var status: Label
var tray: HFlowContainer
var check_button: Button
var close_button: Button
var slot_buttons: Dictionary = {} # slot -> {"change":Button, "heat":Button}
var tile_buttons: Dictionary = {}
var state_labels: Dictionary = {}
var _model_change := ""
var _model_time := 0.0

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
	column.add_theme_constant_override("separation", 8)
	card.add_child(column)
	title = Label.new()
	title.name = "Title"
	title.text = "Change-of-state diagram"
	TEXT.apply(title, TEXT.HEADING)
	title.add_theme_color_override("font_color", STYLE.AMBER)
	column.add_child(title)
	canvas = Control.new()
	canvas.name = "Diagram"
	canvas.custom_minimum_size = Vector2(560, 300)
	canvas.draw.connect(_draw_arrows)
	canvas.resized.connect(_layout)
	column.add_child(canvas)
	for state: String in CONTENT.STATES:
		var label := Label.new()
		label.name = state.capitalize()
		label.text = CONTENT.STATE_NAMES[state]
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		TEXT.apply(label, TEXT.BODY)
		label.add_theme_color_override("font_color", Color("26382f"))
		label.add_theme_constant_override("outline_size", 0)
		canvas.add_child(label)
		state_labels[state] = label
	for slot: String in CONTENT.SLOTS:
		var pair := {}
		for part in ["change", "heat"]:
			var button := Button.new()
			button.name = "%s_%s" % [slot, part]
			button.custom_minimum_size = Vector2(TARGET, TARGET)
			button.clip_text = true
			TEXT.apply(button, TEXT.SMALL)
			button.pressed.connect(_slot_pressed.bind(slot, part))
			canvas.add_child(button)
			pair[part] = button
		slot_buttons[slot] = pair
	# The particle clip has its own strip under the diagram, shown once an arrow is right.
	model_box = STAGE.new()
	model_box.name = "ModelBox"
	model_box.custom_minimum_size = Vector2(0, CLIP_TALL)
	model_box.visible = false
	column.add_child(model_box)
	model = model_box.model
	tray = HFlowContainer.new()
	tray.name = "Tray"
	tray.alignment = FlowContainer.ALIGNMENT_CENTER
	tray.add_theme_constant_override("h_separation", 8)
	tray.add_theme_constant_override("v_separation", 8)
	column.add_child(tray)
	for token: String in CONTENT.CHANGES + CONTENT.HEATS:
		var tile := Button.new()
		tile.name = "Tile_" + token
		tile.text = CONTENT.token_name(token)
		tile.toggle_mode = true
		tile.custom_minimum_size = Vector2(96, TARGET)
		TEXT.apply(tile, TEXT.SMALL)
		tile.pressed.connect(_tile_pressed.bind(token))
		tray.add_child(tile)
		tile_buttons[token] = tile
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	column.add_child(row)
	status = Label.new()
	status.name = "Status"
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	TEXT.apply(status, TEXT.BODY)
	status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	status.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(status)
	check_button = Button.new()
	check_button.name = "Check"
	check_button.text = "Check"
	check_button.theme_type_variation = &"MainTag"
	check_button.custom_minimum_size = Vector2(150, TARGET)
	check_button.size_flags_vertical = Control.SIZE_SHRINK_END
	row.add_child(check_button)
	close_button = Button.new()
	close_button.name = "Close"
	close_button.text = "Close"
	close_button.theme_type_variation = &"Tag"
	close_button.custom_minimum_size = Vector2(150, TARGET)
	close_button.size_flags_vertical = Control.SIZE_SHRINK_END
	row.add_child(close_button)
	check_button.pressed.connect(check)
	close_button.pressed.connect(func(): if visible: closed.emit())
	resized.connect(reflow)
	hide()

## Opens the board. start: a diagram already placed ({slot:{"change","heat"}}), or {} for an empty one.
func present(start: Dictionary = {}, journal := false, heading := "Change-of-state diagram") -> void:
	placed = start.duplicate(true)
	result = {}
	chosen = ""
	read_only = journal
	title.text = heading
	tray.visible = not read_only
	check_button.visible = not read_only
	status.text = "Your diagram. Tap an arrow to see its particles." if read_only else "Tap a tile, then tap a slot on an arrow. Tap Check when all four arrows are full."
	close_button.text = "Back" if read_only else "Close"
	if read_only:
		result = CONTENT.check_diagram(placed)
	_model_change = ""
	model_box.visible = false
	_refresh()
	add_to_group("teaching_modal")
	show()
	reflow()
	reflow.call_deferred()
	(close_button if read_only else check_button).grab_focus.call_deferred()

func close() -> void:
	if is_in_group("teaching_modal"):
		remove_from_group("teaching_modal")
	hide()

func _tile_pressed(token: String) -> void:
	chosen = "" if chosen == token else token
	_refresh()

func _slot_pressed(slot: String, part: String) -> void:
	var entry: Dictionary = placed.get(slot, {}).duplicate()
	if read_only or (result.get("slots", {}).get(slot, {}).get("result", "") == "right" and chosen.is_empty()):
		# A right arrow plays its change in the particle model.
		if entry.has("change"):
			_show_model(str(entry.change))
		return
	if chosen.is_empty():
		entry.erase(part)
	elif CONTENT.token_kind(chosen) == ("change" if part == "change" else "heat"):
		entry[part] = chosen
		chosen = ""
	else:
		status.text = "That slot takes a %s. Choose a %s tile." % [
			"change" if part == "change" else "heat tag",
			"change" if part == "change" else "heat"
		]
		return
	placed[slot] = entry
	result = {}
	_refresh()

## Marks every arrow. Emits checked; the level decides what a correct diagram opens.
func check() -> Dictionary:
	result = CONTENT.check_diagram(placed)
	if result.correct:
		status.text = "All four arrows are right. Tap any arrow to see its particles."
		_show_model("melting")
	else:
		var first := ""
		for slot: String in CONTENT.SLOTS:
			if result.slots[slot].result != "right":
				first = result.slots[slot].why
				break
		status.text = first
	_refresh()
	checked.emit(result, placed.duplicate(true))
	return result

func _show_model(change: String) -> void:
	if not CONTENT.CHANGES.has(change):
		return
	_model_change = change
	_model_time = 0.0
	model_box.visible = true
	model.reduced = _reduced()
	reflow.call_deferred()
	model_box.show_change(change, 1.0 if model.reduced else 0.0)

func _reduced() -> bool:
	var store := get_node_or_null("/root/PlayerSave")
	return store != null and bool(store.data.get("extras", {}).get("level1_reduced_effects", false))

func _process(delta: float) -> void:
	if not visible or _model_change.is_empty() or model.reduced:
		return
	_model_time += delta
	model_box.show_change(_model_change, preload("res://Scripts/UI/Science/particle_view.gd").change_amount(_model_time))

func _refresh() -> void:
	for token: String in tile_buttons:
		tile_buttons[token].set_pressed_no_signal(token == chosen)
	for slot: String in CONTENT.SLOTS:
		var entry: Dictionary = placed.get(slot, {})
		var mark := ""
		var outcome := str(result.get("slots", {}).get(slot, {}).get("result", ""))
		if outcome == "right":
			mark = "✓ "
		elif outcome == "wrong":
			mark = "? "
		slot_buttons[slot].change.text = mark + (CONTENT.token_name(str(entry.change)) if entry.has("change") else "change")
		slot_buttons[slot].heat.text = CONTENT.token_name(str(entry.heat)) if entry.has("heat") else "heat"
		for part in ["change", "heat"]:
			slot_buttons[slot][part].modulate = Color(1, 1, 1, 1) if entry.has(part) else Color(1, 1, 1, .7)
	canvas.queue_redraw()

## Where each part sits in the diagram area: the states in a row, the forward arrows above, the return arrows below.
func _layout() -> void:
	if state_labels.size() < CONTENT.STATES.size() or slot_buttons.size() < CONTENT.SLOTS.size():
		return
	var w := canvas.size.x
	var h := canvas.size.y
	var node := Vector2(clampf(w * .22 * TEXT.grow(), 100, 270), 64)
	var change_w := CHANGE_WIDE * TEXT.grow()
	var heat_w := HEAT_WIDE * TEXT.grow()
	var xs := [w * .14, w * .5, w * .86]
	for i in CONTENT.STATES.size():
		var label: Label = state_labels[CONTENT.STATES[i]]
		label.size = node
		label.position = Vector2(xs[i], h * .5) - node / 2
	for slot: String in CONTENT.SLOTS:
		var row: Dictionary = CONTENT.DIAGRAM[slot]
		var a: int = CONTENT.STATES.find(row.from)
		var b: int = CONTENT.STATES.find(row.to)
		var mid_x: float = (xs[a] + xs[b]) / 2
		var y: float = h * .5 - 80 - TARGET / 2 if b > a else h * .5 + 80 - TARGET / 2
		var pair_w := change_w + heat_w + 8
		slot_buttons[slot].change.size = Vector2(change_w, TARGET)
		slot_buttons[slot].change.position = Vector2(mid_x - pair_w / 2, y)
		slot_buttons[slot].heat.size = Vector2(heat_w, TARGET)
		slot_buttons[slot].heat.position = Vector2(mid_x - pair_w / 2 + change_w + 8, y)
	canvas.queue_redraw()

func _draw_arrows() -> void:
	if state_labels.size() < CONTENT.STATES.size():
		return
	var w := canvas.size.x
	var h := canvas.size.y
	var xs := [w * .14, w * .5, w * .86]
	var ink := Color("26382f")
	for state: String in CONTENT.STATES:
		var label: Label = state_labels[state]
		canvas.draw_rect(Rect2(label.position, label.size), Color("edf2e8"))
		canvas.draw_rect(Rect2(label.position, label.size), ink, false, 2)
	for slot: String in CONTENT.SLOTS:
		var row: Dictionary = CONTENT.DIAGRAM[slot]
		var a: int = CONTENT.STATES.find(row.from)
		var b: int = CONTENT.STATES.find(row.to)
		var forward := b > a
		var y: float = h * .5 - 44 if forward else h * .5 + 44
		var from := Vector2(xs[a] + (40 if forward else -40), y)
		var to := Vector2(xs[b] - (40 if forward else -40), y)
		var outcome := str(result.get("slots", {}).get(slot, {}).get("result", ""))
		var colour := Color("3e7a4a") if outcome == "right" else (Color("a3474f") if outcome == "wrong" else ink)
		# A wrong arrow is dashed: the shape tells, not only the colour.
		if outcome == "wrong":
			canvas.draw_dashed_line(from, to, colour, 3, 8)
		else:
			canvas.draw_line(from, to, colour, 3, true)
		var direction := (to - from).normalized()
		canvas.draw_colored_polygon(
			PackedVector2Array(
				[
					to,
					to - direction * 12 + direction.orthogonal() * 7,
					to - direction * 12 - direction.orthogonal() * 7
				]
			),
			colour
		)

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
	canvas.custom_minimum_size = Vector2(0, 210.0 if model_box.visible else clampf(safe.size.y * .42, 210, 320))
	card.size = Vector2(width, 0)
	card.size = Vector2(width, minf(card.get_combined_minimum_size().y, safe.size.y))
	card.position = (safe.get_center() - card.size / 2).round()
	_layout()
