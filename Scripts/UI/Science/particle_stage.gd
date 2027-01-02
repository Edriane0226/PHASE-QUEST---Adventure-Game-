class_name ParticleStage
extends Control
## The particle model with its words: the picture on the left, and beside it what the model is, what the particles are
## doing, and what the colours mean. The words are labels of their own, so they keep their size when the model is drawn
## smaller. Used by the Lens (particle_view.gd) and the change-of-state diagram (diagram_board.gd).

const STYLE := preload("res://Scripts/UI/Support/support_style.gd")
const TEXT := preload("res://Scripts/UI/Theme/text_size.gd")
const MODEL := preload("res://Scripts/UI/Science/water_molecules.gd")

## Between the picture and the words.
const GAP := 20.0
const WORDS_WIDE := 560.0

## Room for "Heat out" beyond the middle of its arrow.
const HALF_LABEL := 56.0
var model: Node2D
var words: VBoxContainer
var state_line: Label
var speed_label: Label
var heat_label: Label
var _words_box := Rect2()

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	model = MODEL.new()
	model.name = "Model"
	add_child(model)
	speed_label = _label("Speed", TEXT.SMALL, self)
	heat_label = _label("", TEXT.SMALL, self)
	words = VBoxContainer.new()
	words.name = "Words"
	words.mouse_filter = Control.MOUSE_FILTER_IGNORE
	words.add_theme_constant_override("separation", 2)
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	add_child(words)
	_label("Water molecules · H₂O", TEXT.SMALL, words).add_theme_color_override("font_color", STYLE.AMBER)
	state_line = _label("", TEXT.BODY, words)
	_label("Red: oxygen · White: hydrogen", TEXT.SMALL, words)
	_label("Same molecules · Model, not actual size", TEXT.SMALL, words)
	words.minimum_size_changed.connect(_fit_words)
	resized.connect(_layout)

func _label(value: String, points: int, parent: Node) -> Label:
	var label := Label.new()
	label.text = value
	TEXT.apply(label, points)
	if parent == self:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	else:
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(label)
	return label

## One of the four changes, part way through (0 to 1).
func show_change(change: String, amount: float) -> void:
	model.show_change(change, amount)
	_say()

func show_state(state: String) -> void:
	model.show_state(state)
	_say()

func _say() -> void:
	state_line.text = model.caption()
	heat_label.visible = not model.heat.is_empty()
	heat_label.text = "Heat in" if model.heat == "in" else "Heat out"
	_place_under(heat_label, MODEL.SIDE)

func _layout() -> void:
	var grow := clampf(minf(size.y / (MODEL.RADIUS * 2 + 6), size.x / 480.0), 0.5, 1.6)
	var half := MODEL.SIDE * grow + HALF_LABEL * TEXT.grow()
	var wide := minf(WORDS_WIDE * TEXT.grow(), size.x - half * 2 - GAP)
	model.scale = Vector2.ONE * grow
	model.position = Vector2((size.x - half * 2 - GAP - wide) / 2 + half, size.y / 2).round()
	# Room for the longest line, so the words below it stay still while a change plays.
	var tallest := 0.0
	var font := state_line.get_theme_font("font")
	for line: String in MODEL.every_caption():
		tallest = maxf(
			tallest,
			font.get_multiline_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, wide, TEXT.of(TEXT.BODY)).y
		)
	state_line.custom_minimum_size.y = tallest
	_words_box = Rect2(model.position.x + half + GAP, 0, wide, size.y)
	_fit_words()
	_place_under(speed_label, -MODEL.SIDE)
	_place_under(heat_label, MODEL.SIDE)

## A label knows its height only once it has its width, so the words are put back in their box whenever it changes.
func _fit_words() -> void:
	words.position = _words_box.position
	words.size = _words_box.size

## Puts a name under the speed bar or the heat arrow, clear of the round picture.
func _place_under(label: Label, x: float) -> void:
	label.size = label.get_combined_minimum_size()
	var away := maxf(absf(x), MODEL.RADIUS + 6 + label.size.x / 2 / model.scale.x) * signf(x)
	label.position = (model.position + Vector2(away, MODEL.BAR_HALF) * model.scale.x - Vector2(label.size.x / 2, 0)).round()
