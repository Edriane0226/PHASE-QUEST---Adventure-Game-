extends Node
## Applies the shared look to the whole game at start, once the SceneTree exists. The shared style (support_style.gd,
## pixel_ui.gd) is merged over QuestTheme, so a control without its own style also gets the field kit. A window sets
## support_style.gd's paper theme on itself; a control with no window stands on the scene, so here a label keeps the
## light text with the dark outline colour, and a bare panel is leather. It also keeps the Large text setting.

const STYLE = preload("res://Scripts/UI/Support/support_style.gd")
const TEXT := preload("res://Scripts/UI/Theme/text_size.gd")

## Large text on or off, at once for everything on the screen. False when it could not be kept for the next time.
func set_large_text(value: bool) -> bool:
	TEXT.large = value
	STYLE.resize_text(get_tree().root.theme)
	for view: Control in get_tree().get_nodes_in_group(TEXT.GROUP):
		TEXT.refresh(view)
	return TEXT.write()

func _ready() -> void:
	TEXT.read()
	var theme: Theme = (load("res://UI/Themes/QuestTheme.tres") as Theme).duplicate()
	theme.merge_with(STYLE.theme_for())
	theme.set_color("font_color", "Label", STYLE.PIXEL.TEXT)
	for type in ["Panel", "PanelContainer", "PopupPanel"]:
		theme.set_stylebox("panel", type, STYLE.leather())
	for type in ["TabBar", "TabContainer"]:
		var tabs := {
			"tab_selected": "on",
			"tab_unselected": "off",
			"tab_hovered": "focus",
			"tab_focus": "focus",
			"tab_disabled": "off"
		}
		for name in tabs:
			theme.set_stylebox(name, type, STYLE.PIXEL.style("kit_tab", tabs[name], Vector4(14, 9, 14, 9)))
		for colour in [
			"font_color",
			"font_unselected_color",
			"font_hovered_color",
			"font_hover_color",
			"font_focus_color",
			"font_pressed_color"
		]:
			theme.set_color(colour, type, STYLE.INK)
		theme.set_color("font_selected_color", type, STYLE.CREAM)
		theme.set_color("font_outline_color", type, STYLE.OUTLINE)
	theme.set_stylebox("panel", "TabContainer", STYLE.leather())
	theme.set_stylebox("background", "ProgressBar", STYLE.PIXEL.style("kit_tube", "idle", Vector4(4, 4, 4, 4)))
	var fill := StyleBoxFlat.new()
	fill.bg_color = STYLE.AMBER
	theme.set_stylebox("fill", "ProgressBar", fill)
	for type in ["OptionButton", "MenuButton"]:
		for state in STYLE.STATES:
			theme.set_stylebox(state, type, theme.get_stylebox(state, "Button"))
		for colour in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color"]:
			theme.set_color(colour, type, STYLE.INK)
		theme.set_color("font_outline_color", type, STYLE.OUTLINE)
	for type in ["CheckBox"]:
		for colour in [
			"font_color",
			"font_hover_color",
			"font_focus_color",
			"font_pressed_color",
			"font_hover_pressed_color"
		]:
			theme.set_color(colour, type, STYLE.INK)
		for name in ["checked", "radio_checked"]:
			theme.set_icon(name, type, STYLE.PIXEL.big("kit_switch", "on"))
		for name in ["unchecked", "radio_unchecked"]:
			theme.set_icon(name, type, STYLE.PIXEL.big("kit_switch", "off"))
	theme.set_color("default_color", "RichTextLabel", STYLE.PIXEL.TEXT)
	get_tree().root.theme = theme
