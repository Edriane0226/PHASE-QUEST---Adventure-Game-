extends Node
## Scripted StyleBoxes require a SceneTree; apply the shared theme after startup.
## PX-15 step 2b: the pixel interface (support_style.gd, pixel_ui.gd) is merged over QuestTheme, so a control
## without its own style also gets the pixel panels, buttons, rows and light blue text.
const STYLE=preload("res://Scripts/UI/Support/support_style.gd")
func _ready() -> void:
	var theme: Theme=(load("res://UI/Themes/QuestTheme.tres") as Theme).duplicate()
	theme.merge_with(STYLE.theme_for())
	for type in ["Panel","PanelContainer","PopupPanel"]:theme.set_stylebox("panel",type,STYLE.paper())
	for type in ["TabBar","TabContainer"]:
		theme.set_stylebox("tab_selected",type,STYLE.inset(true));theme.set_stylebox("tab_unselected",type,STYLE.inset())
		theme.set_stylebox("tab_hovered",type,STYLE.PIXEL.style("ui_inset","focus",Vector4(12,8,12,8)));theme.set_stylebox("tab_focus",type,STYLE.PIXEL.style("ui_inset","focus",Vector4(12,8,12,8)))
		theme.set_stylebox("tab_disabled",type,STYLE.PIXEL.style("ui_inset","disabled",Vector4(12,8,12,8)))
		for colour in ["font_color","font_selected_color","font_unselected_color","font_hovered_color","font_hover_color","font_focus_color","font_pressed_color"]:theme.set_color(colour,type,STYLE.INK)
		theme.set_color("font_outline_color",type,STYLE.OUTLINE)
	theme.set_stylebox("panel","TabContainer",STYLE.paper())
	theme.set_stylebox("background","ProgressBar",STYLE.PIXEL.style("ui_bar","idle",Vector4(4,4,4,4)))
	var fill:=StyleBoxFlat.new();fill.bg_color=STYLE.BORDER;theme.set_stylebox("fill","ProgressBar",fill)
	for type in ["OptionButton","MenuButton"]:
		for state in ["normal","hover","pressed","disabled","focus"]:theme.set_stylebox(state,type,theme.get_stylebox(state,"Button"))
		for colour in ["font_color","font_hover_color","font_focus_color","font_pressed_color"]:theme.set_color(colour,type,STYLE.INK)
		theme.set_color("font_outline_color",type,STYLE.OUTLINE)
	for type in ["CheckBox"]:
		for colour in ["font_color","font_hover_color","font_focus_color","font_pressed_color","font_hover_pressed_color"]:theme.set_color(colour,type,STYLE.INK)
		for name in ["checked","radio_checked"]:theme.set_icon(name,type,STYLE.PIXEL.big("ui_switch","on"))
		for name in ["unchecked","radio_unchecked"]:theme.set_icon(name,type,STYLE.PIXEL.big("ui_switch","off"))
	theme.set_color("default_color","RichTextLabel",STYLE.INK)
	get_tree().root.theme = theme
