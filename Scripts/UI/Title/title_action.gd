class_name TitleAction
extends Button
## One button of the title menu. It only looks and feels like a button; the menu decides what it does.

const FONT = preload("res://assets/fonts/InterfaceSans.tres")
const PIXEL = preload("res://Scripts/UI/Theme/pixel_ui.gd")

var visual_override := ""

func _ready() -> void:
	for state in ["normal", "hover", "pressed", "focus", "disabled"]:
		add_theme_stylebox_override(state, StyleBoxEmpty.new())
	add_theme_font_override("font", FONT)
	# Smooth text; the arrows keep nearest through their own texture (pixel_ui.gd).
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	for state in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color"]:
		add_theme_color_override(state, PIXEL.TEXT)
	add_theme_color_override("font_disabled_color", Color("a3abbd"))
	add_theme_color_override("font_outline_color", PIXEL.INK)
	add_theme_constant_override("outline_size", 4)
	for event in [mouse_entered, mouse_exited, focus_entered, focus_exited, button_down, button_up]:
		event.connect(queue_redraw)
	resized.connect(queue_redraw)

func _draw() -> void:
	var state := visual_override
	if state.is_empty():
		state = "disabled" if disabled else "pressed" if is_pressed() else "focus" if has_focus() else "hovered" if is_hovered() else "idle"
	if state not in ["pressed", "focus", "hovered"]:
		return
	# Two pixel arrows at 2x point in at the words; pressed, they close in by two art pixels.
	var arrow := PIXEL.icon("arrow")
	if arrow == null:
		return
	var y := roundf(size.y / 4) * 2
	var span := roundf(minf(size.x * .23, 56) / 2) * 2 + (4 if state == "pressed" else 0)
	for side in [-1, 1]:
		var at := Vector2(size.x / 2 + side * (size.x / 2 - span), y)
		draw_set_transform(at.round(), PI / 2 if side < 0 else -PI / 2, Vector2.ONE)
		draw_texture_rect(arrow, Rect2(-16, -16, 32, 32), false)
	draw_set_transform(Vector2.ZERO)
