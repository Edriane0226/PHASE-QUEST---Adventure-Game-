class_name CompletionCard
extends Control
## Level completion card, a postcard from the level: its photo, a star on a stamp with the postmark over it, the change
## of state learned, one story line, and where the explorer goes next. "Go on" (or the countdown running out) leads on;
## "Stay here" keeps the explorer in the level. When there is nowhere to go (already there, or the way on is closed) one
## "Continue" button closes it. It only shows and reports; level_handoff.gd decides when it opens and what happens next.

const STYLE := preload("res://Scripts/UI/Support/support_style.gd")
const PHOTO := preload("res://Scripts/UI/Support/level_photo.gd")

signal chosen(action: String)

## Seconds before the card leads on by itself.
const AUTO_GO := 10.0

## The stamp, 72x56 art pixels at 2x.
const STAMP := Vector2(144, 112)
const WIDTH := 1130.0
const GAP := 20.0

var can_go := false
var remaining := 0.0
var shade: ColorRect
var card: PanelContainer
var star: Control
var photo: Control
var stars_label: Label
var title: Label
var learned: Label
var line: Label
var next_label: Label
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
	card = PanelContainer.new()
	card.name = "Card"
	card.add_theme_stylebox_override("panel", STYLE.card())
	card.theme = STYLE.theme_for()
	add_child(card)
	var halves := HBoxContainer.new()
	halves.add_theme_constant_override("separation", int(GAP))
	card.add_child(halves)
	photo = PHOTO.new()
	photo.name = "Photo"
	halves.add_child(photo)
	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation", 10)
	halves.add_child(column)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 14)
	column.add_child(top)
	var heading := VBoxContainer.new()
	heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(heading)
	star = Control.new()
	star.name = "Star"
	star.custom_minimum_size = STAMP
	star.draw.connect(func(): STYLE.PIXEL.frame(star, "kit_postage", "idle", Rect2(Vector2.ZERO, STAMP)))
	top.add_child(star)
	title = Label.new()
	title.name = "Title"
	STYLE.TEXT.apply(title, STYLE.TEXT.HEADING)
	title.add_theme_color_override("font_color", STYLE.AMBER)
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	heading.add_child(title)
	stars_label = Label.new()
	stars_label.name = "Stars"
	STYLE.TEXT.apply(stars_label, STYLE.TEXT.SMALL)
	stars_label.add_theme_color_override("font_color", STYLE.MUTED)
	heading.add_child(stars_label)
	column.add_child(HSeparator.new())
	learned = Label.new()
	learned.name = "Learned"
	learned.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	STYLE.TEXT.apply(learned, STYLE.TEXT.BODY)
	column.add_child(learned)
	column.add_child(HSeparator.new())
	line = Label.new()
	line.name = "Line"
	line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	STYLE.TEXT.apply(line, STYLE.TEXT.BODY)
	line.add_theme_color_override("font_color", STYLE.AMBER)
	column.add_child(line)
	next_label = Label.new()
	next_label.name = "Next"
	next_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	STYLE.TEXT.apply(next_label, STYLE.TEXT.SMALL)
	next_label.add_theme_color_override("font_color", STYLE.MUTED)
	var space := Control.new()
	space.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(space)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_END
	row.add_theme_constant_override("separation", 10)
	column.add_child(row)
	next_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	next_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(next_label)
	secondary = Button.new()
	secondary.name = "Stay"
	secondary.text = "Stay here"
	secondary.theme_type_variation = &"Tag"
	secondary.custom_minimum_size = Vector2(150, 48)
	row.add_child(secondary)
	primary = Button.new()
	primary.name = "Go"
	primary.theme_type_variation = &"MainTag"
	primary.custom_minimum_size = Vector2(150, 48)
	row.add_child(primary)
	primary.pressed.connect(func(): if visible: chosen.emit("go" if can_go else "close"))
	secondary.pressed.connect(func(): if visible: chosen.emit("stay"))
	resized.connect(reflow)
	hide()

## model: region (the level, for its photo), title, learned, speaker, line, stars (int), next_name, can_go (bool), note
## (why it cannot go on).
func present(model: Dictionary) -> void:
	can_go = model.get("can_go", false)
	photo.setup(str(model.get("region", "")), Vector2(150, 150))
	photo.visible = photo.picture != null
	photo.queue_redraw()
	title.text = str(model.get("title", ""))
	stars_label.text = "Star earned  ·  %d / 18" % int(model.get("stars", 0))
	learned.text = "You learned: " + str(model.get("learned", ""))
	var speaker := str(model.get("speaker", ""))
	var said := str(model.get("line", ""))
	line.text = ("%s: \"%s\"" % [speaker, said]) if not speaker.is_empty() else said
	line.visible = not said.is_empty()
	var note := str(model.get("note", ""))
	next_label.text = note if not note.is_empty() else ("Next: %s" % model.get("next_name", "") if can_go else "")
	next_label.visible = not next_label.text.is_empty()
	secondary.visible = can_go
	remaining = AUTO_GO if can_go else 0.0
	_label()
	add_to_group("teaching_modal")
	# Measured again a frame later: on the first open the words have not been laid out yet.
	show()
	reflow()
	reflow.call_deferred()
	primary.grab_focus.call_deferred()

func close() -> void:
	if is_in_group("teaching_modal"):
		remove_from_group("teaching_modal")
	hide()
	remaining = 0.0

func _label() -> void:
	primary.text = ("Go on (%d)" % ceili(remaining)) if can_go else "Continue"

func _process(delta: float) -> void:
	if not visible or not can_go:
		return
	var before := ceili(remaining)
	remaining = maxf(0.0, remaining - delta)
	if ceili(remaining) != before:
		_label()
	if remaining <= 0.0:
		chosen.emit("go")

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
	# A canvas too small for the whole postcard keeps the words and leaves out the photo.
	photo.visible = photo.picture != null and safe.size.x >= 780.0 and safe.size.y >= 400.0
	# A very low one also leaves out the stamp and sets the words closer.
	var low := safe.size.y < 400.0
	star.visible = not low
	title.get_parent().get_parent().get_parent().add_theme_constant_override("separation", 5 if low else 10)
	var width := minf(WIDTH if photo.visible else (640.0 if low else 600.0), safe.size.x)
	# Wrapped words know their height only at a width: give them the card's inner width first, or the first open
	# measures them one letter wide and the card runs off the screen.
	var panel_style := card.get_theme_stylebox("panel")
	var inner := width - (
		panel_style.get_margin(SIDE_LEFT) + panel_style.get_margin(SIDE_RIGHT) if panel_style else 0.0
	)
	if photo.visible:
		inner -= photo.custom_minimum_size.x + GAP
	for view: Label in card.find_children("*", "Label", true, false):
		# A label in the column takes its whole width; the title, beside the stamp, the width less the stamp and gap.
		if view.autowrap_mode != TextServer.AUTOWRAP_OFF:
			view.custom_minimum_size.x = inner if view != title or not star.visible else inner - STAMP.x - 14.0
	# The next level's name stands beside the buttons.
	next_label.custom_minimum_size.x = inner - primary.get_combined_minimum_size().x - 10.0 - (
		secondary.get_combined_minimum_size().x + 10.0 if secondary.visible else 0.0
	)
	card.size = Vector2(width, 0)
	# A long card on a low screen sets its parts closer.
	if card.get_combined_minimum_size().y > safe.size.y:
		title.get_parent().get_parent().get_parent().add_theme_constant_override("separation", 5)
	# With Large text the longest one also needs the stamp's room for its title.
	if star.visible and card.get_combined_minimum_size().y > safe.size.y:
		star.visible = false
		title.custom_minimum_size.x = inner
	card.size = Vector2(width, minf(card.get_combined_minimum_size().y, safe.size.y))
	card.position = (safe.get_center() - card.size / 2).round()
