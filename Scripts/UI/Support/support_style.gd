class_name SupportStyle
extends RefCounted
## The shared look of the windows: styles only, with no words, input or saving. Every window is a piece of the
## explorer's field kit (pixel_ui.gd, kit_* sheets): windows are paper, the Journal and Guides are a leather book,
## buttons are teal cards and luggage tags, rows are lines in a notebook. Dark ink on paper. A chosen row has a
## highlighter's swash and a rust bar, so the choice never rests on colour alone. High contrast keeps its plain light
## frames. Theme type variations a button can ask for: Tag (an action: Close, Back to game), MainTag (the one gold
## action of a window), PageTab (a cloth tab)

const FONT = preload("res://assets/fonts/InterfaceSans.tres")
const FRAME = preload("res://Scripts/UI/Theme/quest_frame.gd")
const PIXEL = preload("res://Scripts/UI/Theme/pixel_ui.gd")
const TEXT = preload("res://Scripts/UI/Theme/text_size.gd")

## Ink on paper. INK is the main text, MUTED the quiet text, AMBER the headings and the chosen row (rust ink).
const INK = Color("08183f")
const PAPER = Color("e9e7db")
const MUTED = Color("1b5c7a")
const BORDER = Color("6cc6cf")
const AMBER = Color("9c3f16")

## Text on leather: a book's cover, the HUD's canvas strip.
const CREAM = Color("e9e7db")
const LEATHER = Color("1b5c7a")

## Warnings and errors on paper.
const WARN = Color("942036")
const OUTLINE = Color("08183f")
const OFF = Color("574b62")
const STATES = ["normal", "hover", "pressed", "disabled", "focus"]

## Buttons with smaller words than BODY.
const TAGS := ["Tag", "MainTag", "PageTab"]

## One theme for every window, so that Large text reaches the open ones too.
static func theme_for(contrast := false) -> Theme:
	var themes := _themes()
	if not themes.has(contrast):
		themes[contrast] = _build_theme(contrast)
	return themes[contrast]

## Kept on the root window, not in a static variable: see _cache() in pixel_ui.gd.
static func _themes() -> Dictionary:
	return PIXEL._cache("themes")

## Sets the text sizes of the shared themes, and of another one that was made from them.
static func resize_text(other: Theme = null) -> void:
	for theme: Theme in _themes().values() + ([other] if other != null else []):
		theme.default_font_size = TEXT.of(TEXT.BODY)
		for name in TAGS:
			theme.set_font_size("font_size", name, TEXT.of(TEXT.SMALL))

static func _build_theme(contrast: bool) -> Theme:
	var theme := Theme.new()
	theme.default_font = FONT
	theme.default_font_size = TEXT.of(TEXT.BODY)
	var text := Color("17251d") if contrast else INK
	for type in ["Label", "Button", "CheckButton", "LineEdit"]:
		theme.set_color("font_color", type, text)
		theme.set_constant("outline_size", type, 0)
		for state in ["font_pressed_color", "font_hover_color", "font_hover_pressed_color", "font_focus_color"]:
			theme.set_color(state, type, text)
		theme.set_color("font_disabled_color", type, Color("5c6359") if contrast else Color("454b57"))
		theme.set_color("font_outline_color", type, Color("101a14") if contrast else OUTLINE)
	theme.set_color("font_placeholder_color", "LineEdit", Color("546255") if contrast else MUTED)
	theme.set_color("caret_color", "LineEdit", text)
	theme.set_color("default_color", "RichTextLabel", text)
	for name in TAGS:
		theme.set_type_variation(name, "Button")
		theme.set_font_size("font_size", name, TEXT.of(TEXT.SMALL))
	for state in STATES:
		if contrast:
			var style := StyleBoxFlat.new()
			style.bg_color = Color("e4d4aa") if state == "pressed" else Color("fff8e8")
			style.border_color = Color("273f2e")
			style.set_border_width_all(3 if state == "focus" else 2)
			style.set_corner_radius_all(8)
			style.content_margin_left = 12
			style.content_margin_right = 12
			style.content_margin_top = 8
			style.content_margin_bottom = 8
			for type in ["Button", "LineEdit", "CheckButton"]:
				theme.set_stylebox(state, type, style)
			continue
		# Hover shows as focus (a white line inside the edge); pressed reverses the light.
		var tag: String = {"hover": "focus"}.get(state, state)
		theme.set_stylebox(state, "Button", PIXEL.style("kit_plate", tag, Vector4(16, 9, 16, 9)))
		theme.set_stylebox(state, "Tag", PIXEL.tag(tag))
		# The gold tag keeps its colour under focus: only a press or a stop changes it.
		theme.set_stylebox(state, "MainTag", PIXEL.tag(tag if tag in ["pressed", "disabled"] else "main"))
		theme.set_stylebox(
			state,
			"PageTab",
			PIXEL.style("kit_tab", {"focus": "focus", "pressed": "on"}.get(tag, "off"), Vector4(14, 9, 14, 9))
		)
		theme.set_stylebox(
			state,
			"LineEdit",
			PIXEL.style(
				"kit_field",
				{"focus": "focus", "disabled": "disabled"}.get(state, "normal"),
				Vector4(12, 8, 12, 8)
			)
		)
		# A switch's row stays quiet; its lever and mark show on or off.
		theme.set_stylebox(
			state,
			"CheckButton",
			PIXEL.style(
				"kit_row",
				{"focus": "focus", "hover": "focus", "disabled": "disabled"}.get(state, "normal"),
				Vector4(12, 8, 12, 8)
			)
		)
	if not contrast:
		theme.set_stylebox("hover_pressed", "PageTab", PIXEL.style("kit_tab", "on", Vector4(14, 9, 14, 9)))
		theme.set_stylebox("focus", "PageTab", StyleBoxEmpty.new())
		theme.set_stylebox("focus", "MainTag", _ring())
		for state in ["font_pressed_color", "font_hover_pressed_color"]:
			theme.set_color(state, "PageTab", CREAM)
		for name in ["checked", "checked_mirrored"]:
			theme.set_icon(name, "CheckButton", PIXEL.big("kit_switch", "on"))
		for name in ["unchecked", "unchecked_mirrored"]:
			theme.set_icon(name, "CheckButton", PIXEL.big("kit_switch", "off"))
		for name in [
			"checked_disabled",
			"unchecked_disabled",
			"checked_disabled_mirrored",
			"unchecked_disabled_mirrored"
		]:
			theme.set_icon(name, "CheckButton", PIXEL.big("kit_switch", "disabled"))
		_scrollbars(theme)
		# Dividers: a 2-unit line (one art pixel), drawn in pale teal.
		for vertical in [false, true]:
			var line := StyleBoxLine.new()
			line.color = BORDER
			line.thickness = 2
			line.vertical = vertical
			theme.set_stylebox("separator", "VSeparator" if vertical else "HSeparator", line)
	return theme

## The focus mark of a gold tag: a rust line under its words, inside the tag.
static func _ring() -> StyleBox:
	var line := StyleBoxFlat.new()
	line.draw_center = false
	line.border_color = AMBER
	line.border_width_bottom = 4
	line.expand_margin_left = -34
	line.expand_margin_right = -14
	line.expand_margin_bottom = -8
	return line

## Thin scroll bars: a pencil line and a leather grip.
static func _scrollbars(theme: Theme) -> void:
	for type in ["VScrollBar", "HScrollBar"]:
		theme.set_stylebox("scroll", type, PIXEL.style("kit_scroll", "track", Vector4(6, 6, 6, 6)))
		theme.set_stylebox("scroll_focus", type, PIXEL.style("kit_scroll", "track", Vector4(6, 6, 6, 6)))
		theme.set_stylebox("grabber", type, PIXEL.style("kit_scroll", "grab", Vector4(6, 6, 6, 6)))
		for state in ["grabber_highlight", "grabber_pressed"]:
			theme.set_stylebox(state, type, PIXEL.style("kit_scroll", "focus", Vector4(6, 6, 6, 6)))

## A window: a sheet of paper taped up at its top corners.
static func paper(contrast := false) -> StyleBox:
	if contrast:
		var high := StyleBoxFlat.new()
		high.bg_color = Color("fff9e9")
		high.border_color = Color("17251d")
		high.set_border_width_all(3)
		high.set_corner_radius_all(10)
		high.content_margin_left = 14
		high.content_margin_right = 14
		high.content_margin_top = 12
		high.content_margin_bottom = 12
		return high
	return PIXEL.style("kit_sheet", "taped", Vector4(30, 26, 32, 24))

## A plain card without tape: the postcard, a small question.
static func card() -> StyleBox:
	return PIXEL.style("kit_sheet", "plain", Vector4(22, 18, 26, 20))

## The open book: its leather cover, and a page ("left" or "right"; the fold is on the inner side).
static func book() -> StyleBox:
	return PIXEL.style("kit_book", "idle", Vector4(22, 16, 22, 20))

static func page(side: String) -> StyleBox:
	return PIXEL.style("kit_page", side, Vector4(18, 14, 28, 16) if side == "left" else Vector4(32, 14, 14, 16))

## A strip of leather for text on the dark: the HUD's canvas.
static func leather() -> StyleBox:
	return PIXEL.style("kit_canvas", "idle", Vector4(16, 12, 16, 12))

## A line of the notebook: dotted under it; chosen, a highlighter's swash and a rust bar.
static func inset(selected := false, focus := false) -> StyleBox:
	return PIXEL.style("kit_row", "selected" if selected else ("focus" if focus else "normal"), Vector4(14, 8, 12, 8))
