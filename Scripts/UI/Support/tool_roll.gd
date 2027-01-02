class_name ToolRoll
extends HBoxContainer
## The title menu's Options. A canvas roll with a pocket for each thing: the Guides, the Journal, the tools. A thing is
## a real button: it is lifted under the pointer or the focus, and pushed down when pressed. Its name is on cloth tape.

const PIXEL := preload("res://Scripts/UI/Theme/pixel_ui.gd")
const FONT := preload("res://assets/fonts/InterfaceSans.tres")

const TEXT := preload("res://Scripts/UI/Theme/text_size.gd")

signal chosen(action: String)
const POCKET := Vector2(240, 248) # kit_pocket at 2x
var buttons: Dictionary = {}

## things: {"id", "title", "text"}; id is a tag of kit_pocket and the action.
func setup(things: Array) -> Control:
	alignment = BoxContainer.ALIGNMENT_CENTER
	add_theme_constant_override("separation", 12)
	for thing: Dictionary in things:
		var view := Button.new()
		view.name = "Thing_" + str(thing.id)
		view.custom_minimum_size = POCKET
		view.tooltip_text = str(thing.title)
		for look in ["normal", "hover", "pressed", "disabled", "focus"]:
			view.add_theme_stylebox_override(look, StyleBoxEmpty.new())
		view.draw.connect(_draw_thing.bind(view, thing))
		for event in [
			view.focus_entered,
			view.focus_exited,
			view.mouse_entered,
			view.mouse_exited,
			view.button_down,
			view.button_up
		]:
			event.connect(view.queue_redraw)
		view.pressed.connect(func(): chosen.emit(str(thing.id)))
		add_child(view)
		buttons[str(thing.id)] = view
	return self

func _draw_thing(view: Button, thing: Dictionary) -> void:
	var state := "pressed" if view.button_pressed else ("focus" if view.has_focus() or view.is_hovered() else "normal")
	PIXEL.frame(view, "kit_pocket", str(thing.id) + "_" + state, Rect2(Vector2.ZERO, POCKET), Color.WHITE, 2.0)
	var title := str(thing.title)
	var wide := ceilf((FONT.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, TEXT.of(TEXT.BODY)).x + 36) / 4) * 4
	PIXEL.nine(view, "kit_tape", "idle", Rect2((POCKET.x - wide) / 2, 172, wide, 32))
	view.draw_string(FONT, Vector2(0, 195), title, HORIZONTAL_ALIGNMENT_CENTER, POCKET.x, TEXT.of(TEXT.BODY), PIXEL.SEPIA)
	view.draw_string(FONT, Vector2(0, 226), str(thing.text), HORIZONTAL_ALIGNMENT_CENTER, POCKET.x, TEXT.of(TEXT.SMALL), Color("fcfdf5"))
