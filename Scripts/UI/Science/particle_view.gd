class_name ParticleView
extends Control
## The Lens's particle view. A pop-up card with the particle model (water_molecules.gd), a title and one plain line, and
## a button that closes it. It only shows: the world input opens it when Lens "fires" at a sample, pauses the world and
## closes it again; the Journal opens it to replay. A sample is {"title", "line", and either "state" (solid, liquid,
## gas) or "change" (melting, freezing, evaporation, condensation)}. A change plays in a loop: the state before, the
## change, the state after. Reduced Effects shows one still: the state after, with its heat arrow.

const STYLE := preload("res://Scripts/UI/Support/support_style.gd")
const MODEL := preload("res://Scripts/UI/Science/water_molecules.gd")

signal closed

## One loop of a change, in seconds: before, changing, after.
const HOLD_BEFORE := 1.2
const CHANGING := 2.6
const HOLD_AFTER := 1.8
var sample: Dictionary = {}
var reduced := false
var time := 0.0
var shade: ColorRect
var card: PanelContainer
var title: Label
var stage: Control
var model: Node2D
var words: Label
var close_button: Button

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
	title.add_theme_font_size_override("font_size", 22)
	title.add_theme_color_override("font_color", STYLE.AMBER)
	column.add_child(title)
	stage = Control.new()
	stage.name = "Stage"
	stage.custom_minimum_size = Vector2(300, 280)
	stage.clip_contents = true
	column.add_child(stage)
	model = MODEL.new()
	model.name = "Model"
	stage.add_child(model)
	stage.resized.connect(_place_model)
	words = Label.new()
	words.name = "Line"
	words.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	words.add_theme_font_size_override("font_size", 18)
	words.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(words)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_END
	column.add_child(row)
	close_button = Button.new()
	close_button.name = "Close"
	close_button.text = "Close"
	close_button.theme_type_variation = &"Tag"
	close_button.custom_minimum_size = Vector2(150, 48)
	row.add_child(close_button)
	close_button.pressed.connect(func(): if visible: closed.emit())
	resized.connect(reflow)
	hide()

## Opens the view on one sample. False when the sample names no state or change the model knows.
## from_journal: its button says Back, because it returns to the Journal.
func present(value: Dictionary, reduced_effects: bool, from_journal := false) -> bool:
	var change := str(value.get("change", ""))
	var state := str(value.get("state", ""))
	if not MODEL.CHANGES.has(change) and not MODEL.SPEED.has(state):
		return false
	sample = value.duplicate(true)
	reduced = reduced_effects
	time = 0.0
	model.reduced = reduced
	title.text = str(value.get("title", "Lens"))
	close_button.text = "Back" if from_journal else "Close"
	words.text = str(value.get("line", ""))
	words.visible = not words.text.is_empty()
	_pose()
	add_to_group("teaching_modal")
	show()
	reflow()
	reflow.call_deferred()
	close_button.grab_focus.call_deferred()
	return true

func close() -> void:
	if is_in_group("teaching_modal"):
		remove_from_group("teaching_modal")
	hide()
	sample = {}

## Where a change stands at time t of its loop: 0 before, 1 after.
static func change_amount(t: float) -> float:
	return clampf((fposmod(t, HOLD_BEFORE + CHANGING + HOLD_AFTER) - HOLD_BEFORE) / CHANGING, 0.0, 1.0)

func _pose() -> void:
	var change := str(sample.get("change", ""))
	if MODEL.CHANGES.has(change):
		model.show_change(change, 1.0 if reduced else change_amount(time))
	else:
		model.show_state(str(sample.get("state", "")))

func _process(delta: float) -> void:
	if not visible or sample.is_empty():
		return
	if not reduced:
		time += delta
	_pose()

func _place_model() -> void:
	# The model is drawn about 270 wide (bar and arrow included) and 300 tall around its centre; it scales down to fit.
	var fit := minf(stage.size.x / 300.0, stage.size.y / 300.0)
	model.scale = Vector2.ONE * clampf(fit, 0.5, 1.6)
	model.position = stage.size / 2 + Vector2(0, -8 * model.scale.y)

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
	var width := minf(560.0, safe.size.x)
	# The model takes what height is left after the title, the line and the button, at most 60% of the screen.
	stage.custom_minimum_size = Vector2(width - 40, clampf(safe.size.y * .6, 150, 340))
	var panel_style := card.get_theme_stylebox("panel")
	var inner := width - (
		panel_style.get_margin(SIDE_LEFT) + panel_style.get_margin(SIDE_RIGHT) if panel_style else 0.0
	)
	words.custom_minimum_size.x = inner
	card.size = Vector2(width, 0)
	card.size = Vector2(width, minf(card.get_combined_minimum_size().y, safe.size.y))
	card.position = (safe.get_center() - card.size / 2).round()
	_place_model()
