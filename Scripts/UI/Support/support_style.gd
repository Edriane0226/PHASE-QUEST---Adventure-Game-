extends RefCounted
## Shared native panel styling; no content, input or persistence authority.
## PX-15 step 2b (15 December 2026): panels, rows and buttons are the interface pixel kit at 2x (pixel_ui.gd), in
## the blue ramp, so every window reads as one interface with the HUD. Light text on the dark panel; a chosen row
## has a light rim and a lighter face, so the choice never rests on colour alone. High contrast keeps the light paper.
const FONT=preload("res://assets/fonts/InterfaceSans.tres")
const FRAME=preload("res://Scripts/UI/quest_frame.gd")
const PIXEL=preload("res://Scripts/UI/pixel_ui.gd")
## Text on panels. The names are kept from the paper style: INK is the main text, MUTED the quiet text, AMBER the
## headings and the chosen row (now the lightest blue: only the active device mode carries a meaning colour).
const INK=Color("dcefff")
const PAPER=Color("0d2f57")
const MUTED=Color("84b8ee")
const BORDER=Color("4f85c9")
const AMBER=Color("dcefff")
const GLASS=Color("1d3d82")
## Warnings and errors on a panel (red4, 5.8:1 on the panel).
const WARN=Color("f08a7c")
const OUTLINE=Color("08183f")
static func theme_for(large:=false,contrast:=false) -> Theme:
	var theme:=Theme.new();theme.default_font=FONT;theme.default_font_size=19 if large else 16
	var text:=Color("17251d") if contrast else INK
	for type in ["Label","Button","CheckButton","LineEdit"]:
		theme.set_color("font_color",type,text)
		for state in ["font_pressed_color","font_hover_color","font_hover_pressed_color","font_focus_color"]:theme.set_color(state,type,Color("17251d") if contrast else INK)
		theme.set_color("font_disabled_color",type,Color("5c6359") if contrast else Color("a3abbd"))
		theme.set_color("font_outline_color",type,Color("101a14") if contrast else OUTLINE)
	theme.set_color("font_placeholder_color","LineEdit",Color("546255") if contrast else MUTED)
	for state in ["normal","hover","pressed","disabled","focus"]:
		if contrast:
			var style:=StyleBoxFlat.new()
			style.bg_color=Color("e4d4aa") if state=="pressed" else Color("fff8e8");style.border_color=Color("273f2e")
			style.set_border_width_all(3 if state=="focus" else 2);style.set_corner_radius_all(8)
			style.content_margin_left=12;style.content_margin_right=12;style.content_margin_top=8;style.content_margin_bottom=8
			for type in ["Button","LineEdit","CheckButton"]:theme.set_stylebox(state,type,style)
			continue
		# Buttons: the square button frame. Hover shows as focus (a light inner ring); pressed reverses the light.
		var tag: String={"normal":"normal","hover":"focus","pressed":"pressed","disabled":"disabled","focus":"focus"}[state]
		theme.set_stylebox(state,"Button",PIXEL.style("ui_square",tag,Vector4(14,9,14,9)))
		theme.set_stylebox(state,"LineEdit",PIXEL.style("ui_inset",{"focus":"focus","disabled":"disabled"}.get(state,"normal"),Vector4(12,8,12,8)))
		# A switch's row stays quiet; its knob and mark show on or off.
		theme.set_stylebox(state,"CheckButton",PIXEL.style("ui_inset",{"focus":"focus","hover":"focus","disabled":"disabled"}.get(state,"normal"),Vector4(12,8,12,8)))
	if not contrast:
		for name in ["checked","checked_mirrored"]:theme.set_icon(name,"CheckButton",PIXEL.big("ui_switch","on"))
		for name in ["unchecked","unchecked_mirrored"]:theme.set_icon(name,"CheckButton",PIXEL.big("ui_switch","off"))
		for name in ["checked_disabled","unchecked_disabled","checked_disabled_mirrored","unchecked_disabled_mirrored"]:theme.set_icon(name,"CheckButton",PIXEL.big("ui_switch","disabled"))
		for state in ["font_pressed_color","font_hover_pressed_color"]:theme.set_color(state,"CheckButton",INK)
		_scrollbars(theme)
		# Dividers: a 2-unit line (one art pixel) in the lit edge's blue.
		for vertical in [false,true]:
			var line:=StyleBoxLine.new();line.color=BORDER;line.thickness=2;line.vertical=vertical
			theme.set_stylebox("separator","VSeparator" if vertical else "HSeparator",line)
	return theme

## Thin pixel scroll bars: a dark track and a light grip.
static func _scrollbars(theme: Theme) -> void:
	for type in ["VScrollBar","HScrollBar"]:
		theme.set_stylebox("scroll",type,PIXEL.style("ui_scroll","track",Vector4(6,6,6,6)))
		theme.set_stylebox("scroll_focus",type,PIXEL.style("ui_scroll","track",Vector4(6,6,6,6)))
		theme.set_stylebox("grabber",type,PIXEL.style("ui_scroll","grab",Vector4(6,6,6,6)))
		for state in ["grabber_highlight","grabber_pressed"]:theme.set_stylebox(state,type,PIXEL.style("ui_scroll","focus",Vector4(6,6,6,6)))

static func paper(contrast:=false) -> StyleBox:
	if contrast:
		var high:=StyleBoxFlat.new();high.bg_color=Color("fff9e9");high.border_color=Color("17251d");high.set_border_width_all(3);high.set_corner_radius_all(10);high.content_margin_left=14;high.content_margin_right=14;high.content_margin_top=12;high.content_margin_bottom=12
		return high
	return PIXEL.style("ui_panel","idle",Vector4(18,16,18,16))

## A row or a section inside a panel: the inset frame; chosen, it has a light rim and a lighter face.
static func inset(selected:=false) -> StyleBox:
	return PIXEL.style("ui_inset","selected" if selected else "normal",Vector4(12,8,12,8))
