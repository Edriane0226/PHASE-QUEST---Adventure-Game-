class_name DemonstrationPanel
extends Control
## First-use demonstration pop-up: a looping pixel clip in a pixel frame, one plain line and "Click to Continue": a
## click or tap anywhere closes it. It only shows and reports; the world input decides when it opens, pauses the world
## and saves the record. Reduced Effects shows one still frame with the same line.

const STYLE := preload("res://Scripts/UI/Support/support_style.gd")
const PROMPT := preload("res://Scripts/UI/Dialogue/tap_prompt.gd")
const DEMOS := preload("res://Scripts/Content/Learning/demonstrations.gd")
const STAGE := preload("res://Scripts/UI/Guides/demo_stage.gd")

signal finished(id: String, action: String)
const STICK_RING := STAGE.STICK_RING

var demo_id := ""
var clip: Dictionary = {}
var reduced := false
var replay := false
var time: float:
	get:
		return stage.time if stage != null else 0.0
	set(value):
		if stage != null:
			stage.time = value
var shade: ColorRect
var card: PanelContainer
var title: Label
var stage: Control
var words: Label
var primary: Button
var secondary: Button

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	# Smooth text (the project's nearest filter breaks text up under 1280x720); pixel pictures set nearest.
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
	title.add_theme_font_size_override("font_size", 22)
	title.add_theme_color_override("font_color", STYLE.AMBER)
	column.add_child(title)
	stage = STAGE.new()
	stage.name = "Stage"
	stage.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	stage.custom_minimum_size = Vector2(176, 112)
	stage.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(stage)
	words = Label.new()
	words.name = "Line"
	words.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	words.add_theme_font_size_override("font_size", 18)
	words.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(words)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_END
	row.add_theme_constant_override("separation", 10)
	column.add_child(row)
	secondary = Button.new()
	secondary.name = "Replay"
	secondary.theme_type_variation = &"Tag"
	secondary.custom_minimum_size = Vector2(150, 48)
	row.add_child(secondary)
	primary = PROMPT.new(true)
	primary.name = "Continue"
	primary.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	column.add_child(primary)
	# A click or tap anywhere goes on, not only on the words.
	for view: Control in [shade, card]:
		view.gui_input.connect(
			func(event: InputEvent): if visible and primary.takes(event): accept_event(); primary.pressed.emit()
		)
	primary.pressed.connect(func(): if visible: finished.emit(demo_id, "back" if replay else "skip"))
	secondary.pressed.connect(func(): if visible: time = 0.0; stage.queue_redraw())
	resized.connect(reflow)
	hide()

## Opens one demonstration. replay: from the Journal, with Watch again.
func present(id: String, reduced_effects: bool, from_journal := false) -> bool:
	var entry := DEMOS.definition(id)
	if entry.is_empty():
		return false
	demo_id = id
	clip = entry.clip
	reduced = reduced_effects
	replay = from_journal
	time = float(clip.get("still", 0.0)) if reduced else 0.0
	title.text = str(entry.title)
	words.text = str(entry.line)
	primary.reduced = reduced
	primary.restart()
	secondary.text = "Watch again"
	secondary.visible = replay and not reduced
	secondary.get_parent().visible = secondary.visible
	stage.reduced = reduced
	stage.load_clip(clip)
	add_to_group("teaching_modal")
	# Measured again a frame later: on the first open the words have not been laid out yet.
	show()
	reflow()
	reflow.call_deferred()
	primary.grab_focus.call_deferred()
	return true

func close() -> void:
	if is_in_group("teaching_modal"):
		remove_from_group("teaching_modal")
	hide()
	demo_id = ""

func _process(delta: float) -> void:
	if not visible or clip.is_empty():
		return
	if not reduced:
		time = fposmod(time + delta, float(clip.length))
	stage.queue_redraw()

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
	var width := minf(640.0, safe.size.x)
	# The stage keeps a whole-number scale of the clip and never stretches. It takes at most 55% of the height, so
	# the line and the button stay on a phone screen.
	var art := Vector2(clip.get("size", [176, 112])[0], clip.get("size", [176, 112])[1])
	var scale := maxi(1, mini(floori((width - 40) / (art.x + 4)), floori(safe.size.y * .55 / (art.y + 4))))
	stage.custom_minimum_size = (art + Vector2(4, 4)) * scale
	# Wrapped words know their height only at a width: give them the card's inner width first, or the first open
	# measures them one letter wide and the card runs off the screen.
	var panel_style := card.get_theme_stylebox("panel")
	var inner := width - (
		panel_style.get_margin(SIDE_LEFT) + panel_style.get_margin(SIDE_RIGHT) if panel_style else 0.0
	)
	for view: Label in card.find_children("*", "Label", true, false):
		# A label in the card's column takes the whole width; one beside the star, the width less the star and gap.
		if view.autowrap_mode != TextServer.AUTOWRAP_OFF:
			view.custom_minimum_size.x = inner if view.get_parent().get_parent() == card else inner - 50.0
	card.size = Vector2(width, 0)
	card.size = Vector2(width, minf(card.get_combined_minimum_size().y, safe.size.y))
	card.position = (safe.get_center() - card.size / 2).round()

## The art scale chosen by reflow.
func art_scale() -> int:
	return stage.art_scale()

func stick_push(t: float) -> Vector2:
	return stage.stick_push(t)
