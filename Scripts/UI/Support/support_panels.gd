class_name SupportPanels
extends Control
## The windows of the game: pause, Settings, Journal, Guides, lessons and more. A window shows a model and sends
## signals with what the player chose; the owner decides and saves.

const STYLE = preload("res://Scripts/UI/Support/support_style.gd")
const SCIENCE = preload("res://Scripts/UI/Support/science_card.gd")
const TRAIL = preload("res://Scripts/UI/Support/journal_trail.gd")
const PROFILE = preload("res://Scripts/UI/Support/profile_page.gd")
const ROLL = preload("res://Scripts/UI/Support/tool_roll.gd")
const PHOTO = preload("res://Scripts/UI/Support/level_photo.gd")
const BADGE_ICON = preload("res://Scripts/UI/Achievements/achievement_icon.gd")
const BADGES = preload("res://Scripts/Autoload/achievement_registry.gd")
const TEACHING = preload("res://Scripts/World/Learning/professor_content.gd")
const TEXT = preload("res://Scripts/UI/Theme/text_size.gd")
const RANKS = preload("res://assets/ui/ranks/rank_badges.png")

signal intent_requested(panel_id: String, action: String, payload: Dictionary)

## The window's title was tapped five times in a row. Settings opens developer mode with it (Scripts/Dev).
signal title_knocked
var catalog: Dictionary = {}
var portraits: Dictionary = {}
var model: Dictionary = {}
var panel_id := ""
var revision := 0
var safe_override := Rect2()
var card: PanelContainer
var column: VBoxContainer
var header: HBoxContainer
var title: Label
var close_button: Button

## One step back, at the left of the title. Only there when the window was opened from another one: the model names the
## intent in "back". Close always leaves every window.
var back_button: Button
var scroll: ScrollContainer
var body: VBoxContainer
var footer: GridContainer
var science: Control
var choices: Dictionary = {}
var chosen_id := ""
var buttons: Array[Button] = []
var text_views: Array[Control] = []
var action_buttons: Dictionary = {}
var search: LineEdit
var name_field: LineEdit
var status: Label
var safe := Rect2()
var portrait_views: Array[TextureRect] = []

## The dialogue presentation, used when a model asks for "dialogue": a large portrait standing at the left, a name
## plate, and a dark text box along the bottom with its buttons. Our own art and colours.
var dialogue: Control
var dialogue_portrait: TextureRect
var dialogue_box: PanelContainer
var dialogue_body: VBoxContainer
var _dialogue_least := 0.0 # the box is never lower than this
var dialogue_actions: HBoxContainer
var dialogue_plate: PanelContainer
var dialogue_name: Label
var dialogue_words: Label
var shade: ColorRect
var card_body: VBoxContainer
var library_root: HBoxContainer
var library_list: VBoxContainer
var library_detail: VBoxContainer
var library_rows: Dictionary = {}

## A library (the Journal, the Guides) is an open leather book. Its cloth tabs, the pages, and the tab shown.
var tab_row: HBoxContainer
var tabs: Dictionary = {}
var trails: Dictionary = {}
var shown_tab := ""
var chosen_entry := ""
var pages: Array[PanelContainer] = []
var rule: HSeparator

## The shade behind a panel, from the darkest blue.
const SHADE := Color(.03, .09, .25, .72)
const SHADE_DIALOGUE := Color(.03, .09, .25, .36)

const KNOCKS := 5
const KNOCK_GAP := 1200 # milliseconds
var _knocks := 0
var _knocked := 0

## "Click to Continue" in place of a button (an action with "tap":true): the whole screen takes the click.
const PROMPT := preload("res://Scripts/UI/Dialogue/tap_prompt.gd")
var prompt: Button

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	# Smooth text (the project's nearest filter breaks text up under 1280x720); pixel pictures set nearest.
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	add_to_group("teaching_modal") # Retain original toast-deferral contract when this view is bound.
	catalog = JSON.parse_string(FileAccess.get_file_as_string("res://assets/ui/support/r3_v1/panels.json"))
	portraits = JSON.parse_string(FileAccess.get_file_as_string("res://assets/ui/support/r3_v1/portrait-index.json"))
	shade = ColorRect.new()
	shade.name = "ModalShade"
	shade.color = SHADE
	shade.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_dialogue()
	card = PanelContainer.new()
	card.name = "SharedCard"
	add_child(card)
	column = VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	card.add_child(column)
	header = HBoxContainer.new()
	header.add_theme_constant_override("separation", 12)
	column.add_child(header)
	back_button = Button.new()
	back_button.theme_type_variation = &"Tag"
	back_button.name = "Back"
	back_button.text = "Back"
	back_button.custom_minimum_size = Vector2(104, 46)
	header.add_child(back_button)
	back_button.pressed.connect(func(): _emit(str(model.get("back", "")), {}, revision))
	title = Label.new()
	title.name = "PanelTitle"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	header.add_child(title)
	title.mouse_filter = Control.MOUSE_FILTER_STOP
	title.gui_input.connect(_knock)
	tab_row = HBoxContainer.new()
	tab_row.name = "Tabs"
	tab_row.add_theme_constant_override("separation", 6)
	header.add_child(tab_row)
	close_button = Button.new()
	close_button.theme_type_variation = &"Tag"
	close_button.name = "Close"
	close_button.text = "Close"
	close_button.custom_minimum_size = Vector2(104, 46)
	header.add_child(close_button)
	close_button.pressed.connect(func(): _emit(str(model.get("close_action", "close")), {}, revision))
	rule = HSeparator.new()
	column.add_child(rule)
	scroll = ScrollContainer.new()
	scroll.name = "ContentScroll"
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	column.add_child(scroll)
	body = VBoxContainer.new()
	body.name = "Body"
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 12)
	scroll.add_child(body)
	# The library layout (Guides, Journal): a list of entries on the left, the chosen entry on the right.
	card_body = body
	library_root = HBoxContainer.new()
	library_root.name = "Library"
	library_root.size_flags_vertical = Control.SIZE_EXPAND_FILL
	library_root.add_theme_constant_override("separation", 0)
	column.add_child(library_root)
	var list_scroll := ScrollContainer.new()
	list_scroll.name = "EntryList"
	list_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	list_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list_scroll.follow_focus = true
	_page("left").add_child(list_scroll)
	library_list = VBoxContainer.new()
	library_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	library_list.add_theme_constant_override("separation", 2)
	list_scroll.add_child(library_list)
	var detail_scroll := ScrollContainer.new()
	detail_scroll.name = "EntryDetail"
	detail_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	detail_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_page("right").add_child(detail_scroll)
	library_detail = VBoxContainer.new()
	library_detail.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	library_detail.add_theme_constant_override("separation", 10)
	detail_scroll.add_child(library_detail)
	library_root.hide()
	# A tap may slip a little without turning into a swipe.
	for view: ScrollContainer in [scroll, list_scroll, detail_scroll]:
		view.scroll_deadzone = 14
	footer = GridContainer.new()
	footer.name = "Actions"
	footer.size_flags_horizontal = Control.SIZE_SHRINK_END
	footer.add_theme_constant_override("h_separation", 8)
	footer.add_theme_constant_override("v_separation", 6)
	column.add_child(footer)
	resized.connect(reflow)
	hide()

func _knock(event: InputEvent) -> void:
	if not event is InputEventMouseButton or event.button_index != MOUSE_BUTTON_LEFT or not event.pressed:
		return
	var now := Time.get_ticks_msec()
	_knocks = _knocks + 1 if now - _knocked <= KNOCK_GAP else 1
	_knocked = now
	if _knocks >= KNOCKS:
		_knocks = 0
		title_knocked.emit()

func _page(side: String) -> PanelContainer:
	var view := PanelContainer.new()
	view.name = side.capitalize() + "Page"
	view.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	view.add_theme_stylebox_override("panel", STYLE.page(side))
	library_root.add_child(view)
	pages.append(view)
	return view

## The words are on a torn strip of paper; the name is on a piece of cloth tape stuck over its edge.
static func _dialogue_style(light := false) -> StyleBox:
	return STYLE.PIXEL.style("kit_tape", "idle", Vector4(20, 3, 20, 5)) if light else STYLE.PIXEL.style(
		"kit_note",
		"idle",
		Vector4(30, 24, 30, 26)
	)

func _prompt(spec: Dictionary, parent: Node) -> void:
	prompt = PROMPT.new(true)
	prompt.name = "Intent_" + str(spec.id).validate_node_name()
	prompt.reduced = model.get("reduced", false)
	prompt.size_flags_horizontal = Control.SIZE_SHRINK_CENTER | Control.SIZE_EXPAND
	var token := revision
	var id := str(spec.id)
	prompt.pressed.connect(func(): _emit(id, {"value": null}, token))
	parent.add_child(prompt)
	action_buttons[id] = prompt
	prompt.grab_focus.call_deferred()

func _tapped(event: InputEvent) -> void:
	if visible and is_instance_valid(prompt) and prompt.is_visible_in_tree() and prompt.takes(event):
		accept_event()
		prompt.pressed.emit()

func _build_dialogue() -> void:
	dialogue = Control.new()
	dialogue.name = "Dialogue"
	dialogue.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dialogue)
	dialogue.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dialogue_portrait = TextureRect.new()
	dialogue_portrait.name = "Portrait"
	dialogue_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	dialogue_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	dialogue_portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dialogue.add_child(dialogue_portrait)
	dialogue_box = PanelContainer.new()
	dialogue_box.name = "TextBox"
	dialogue_box.add_theme_stylebox_override("panel", _dialogue_style())
	dialogue.add_child(dialogue_box)
	dialogue_box.minimum_size_changed.connect(_place_dialogue_again)
	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation", 10)
	dialogue_box.add_child(stack)
	for view: Control in [shade, dialogue_box]:
		view.gui_input.connect(_tapped)
	dialogue_body = VBoxContainer.new()
	dialogue_body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	stack.add_child(dialogue_body)
	dialogue_actions = HBoxContainer.new()
	dialogue_actions.alignment = BoxContainer.ALIGNMENT_END
	dialogue_actions.add_theme_constant_override("separation", 10)
	stack.add_child(dialogue_actions)
	dialogue_plate = PanelContainer.new()
	dialogue_plate.name = "NamePlate"
	var plate := _dialogue_style(true)
	dialogue_plate.add_theme_stylebox_override("panel", plate)
	dialogue.add_child(dialogue_plate)
	dialogue_name = Label.new()
	dialogue_name.add_theme_font_override("font", STYLE.FONT)
	dialogue_name.add_theme_color_override("font_color", STYLE.INK)
	dialogue_name.add_theme_constant_override("outline_size", 0)
	dialogue_plate.add_child(dialogue_name)
	dialogue.hide()

## Wrapped words know their height only once they are laid out. The box must then grow upwards, not off the screen, or
## shrink again when it was made too tall.
func _place_dialogue_again() -> void:
	if not dialogue.is_visible_in_tree():
		return
	var need := maxf(_dialogue_least, dialogue_box.get_combined_minimum_size().y)
	if not is_equal_approx(dialogue_box.size.y, need) or not is_equal_approx(dialogue_box.get_rect().end.y, safe.end.y):
		reflow.call_deferred()

## Fills the dialogue presentation from the model. Buttons are the same intents as on the card.
func _open_dialogue() -> void:
	for parent in [dialogue_body, dialogue_actions]:
		for child in parent.get_children():
			parent.remove_child(child)
			child.queue_free()
	var speaker: String = portraits.legacy_aliases.get(str(model.get("speaker", "")), str(model.get("speaker", "")))
	var info: Dictionary = portraits.roles.get(speaker, {})
	dialogue_portrait.texture = load(
		info.portraits.get(str(model.get("expression", "neutral")), info.portraits.neutral)
	) if not info.is_empty() else null
	dialogue_name.text = str(info.get("name", "")).to_upper()
	# Pixel portraits (Pip) keep hard pixels when scaled; a narrator line has no name plate.
	dialogue_portrait.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST if info.get("pixel", false) else CanvasItem.TEXTURE_FILTER_PARENT_NODE
	dialogue_plate.visible = not dialogue_name.text.is_empty()
	var heading := label(str(model.get("title", "")), dialogue_body, "heading")
	heading.add_theme_color_override("font_color", STYLE.AMBER)
	status = label(str(model.get("status", "")), dialogue_body)
	status.visible = not status.text.is_empty()
	status.add_theme_color_override("font_color", STYLE.WARN)
	var words := label(str(model.get("body", "")), dialogue_body)
	dialogue_words = words
	words.add_theme_color_override("font_color", STYLE.INK)
	for spec: Dictionary in model.get("actions", []):
		if spec.get("tap", false):
			_prompt(spec, dialogue_actions)
			continue
		var view := button(spec.label, spec.id, dialogue_actions, null, spec.get("enabled", true))
		action_buttons[spec.id] = view
		view.size_flags_horizontal = Control.SIZE_SHRINK_END
		_as_tag(view, spec.id == _main_action())
		view.grab_focus.call_deferred()

## Puts the focus back on a switch of Settings, after the window was made again.
func focus_setting(id: String) -> void:
	var view := card_body.get_node_or_null("Setting_" + id) as Control
	if view != null:
		view.grab_focus.call_deferred()

func _hush() -> void:
	var audio := get_node_or_null("/root/GameAudio")
	if audio and not is_visible_in_tree():
		audio.hush_murmur()

func label(text: String, parent: Node, kind := "body") -> Label:
	var view := Label.new()
	view.text = text
	view.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	view.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	TEXT.apply(view, TEXT.HEADING if kind == "heading" else TEXT.BODY)
	view.add_theme_color_override("font_color", STYLE.INK)
	parent.add_child(view)
	text_views.append(view)
	return view

## An action as a luggage tag as long as its words; the one that leads on is the gold one.
func _as_tag(view: Button, main: bool) -> void:
	view.theme_type_variation = &"MainTag" if main else &"Tag"
	var words := STYLE.FONT.get_string_size(
		view.text,
		HORIZONTAL_ALIGNMENT_LEFT,
		-1,
		TEXT.of(TEXT.SMALL)
	).x
	view.custom_minimum_size = Vector2(clampf(words + 64, 170, 340), 48)

## A window's gold action: the only one that does more than leave. With two or more (the answers to a question) none is
## gold, or the colour would point at an answer.
func _main_action() -> String:
	var ahead: Array = model.get("actions", []).filter(
		func(spec): return not str(spec.id) in ["close", "return", "cancel", "menu_back"]
	)
	return str(ahead[0].id) if ahead.size() == 1 else ""

func attach_guide_demo(preview: Control) -> void:
	var token := revision
	if is_instance_valid(preview):
		if is_instance_valid(science):
			science.hide()
		preview.process_mode = Node.PROCESS_MODE_ALWAYS
		preview.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		preview.custom_minimum_size = Vector2(0, maxf(220, preview.custom_minimum_size.y))
		# The demonstration comes first on the page, above the Professor's words, so it is seen without scrolling.
		var narration := label("", body)
		narration.custom_minimum_size.y = TEXT.of(TEXT.BODY) * 2.8 # Two lines, so the page does not jump between captions.
		narration.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		preview.narrated.connect(func(words): narration.text = words)
		body.add_child(preview)
		var controls := HBoxContainer.new()
		controls.alignment = BoxContainer.ALIGNMENT_CENTER
		controls.add_theme_constant_override("separation", 10)
		body.add_child(controls)
		var top := status.get_index() + 1
		for view: Control in [controls, narration, preview]:
			body.move_child(view, top)
		for caption in ["Replay demonstration", "Pause / Play"]:
			var control := Button.new()
			control.text = caption
			controls.add_child(control)
			_as_tag(control, false)
			var replay: bool = caption == "Replay demonstration"
			control.pressed.connect(func():
				if not visible or revision != token or not is_instance_valid(preview): return
				if replay: preview.replay()
				else: preview.toggle_playback())
		_let_swipe()
		return
	if not is_instance_valid(science):
		return
	for process: String in model.get("guide_processes", []):
		var control := Button.new()
		control.text = "Replay " + process.capitalize()
		control.custom_minimum_size.y = 48
		body.add_child(control)
		control.pressed.connect(func():
			if visible and revision == token:
				science.present(process)
				status.text = "Step 1 of 3 · demonstration"
				status.show())
	button("Previous step", "demo_previous", body)
	button("Next step", "demo_next", body)

static func journal_model(profile: Node) -> Dictionary:
	var rows: Array = []
	for row in profile.WORLD_SAVE.REGISTRY.definitions():
		if profile.is_level_complete(row.zone_id, row.level):
			rows.append({"title": row.name, "text": "Completed district", "region": row.id})
	for record: Dictionary in profile.guide_records().values():
		# An old save's lesson that the game no longer has has nothing to read; the Guides library skips it the same
		# way.
		if str(TEACHING.guide(record).body).strip_edges().is_empty():
			continue
		var district := TEACHING.REGISTRY.definition(TEACHING.region_for(record.zone, record.level))
		rows.append(
			{
				"title": TEACHING.guide(record).title,
				"text": "Guide · " + district.get("name", ""),
				"guide_for": TEACHING.region_for(record.zone, record.level)
			}
		)
	var badges: Array = []
	var achievements: Dictionary = profile.achievement_state()
	for item: Dictionary in BADGES.DEFINITIONS:
		badges.append(
			{
				"id": item.id,
				"earned": achievements.unlocks.has(item.id),
				"count": BADGES.progress_count(item, achievements)
			}
		)
	var stars: int = profile.total_stars()
	return {"title": "Journal", "body": "%s · %d stars" % [profile.rank_name(), stars],
		"rows": rows, "badges": badges}

func button(text: String, id: String, parent: Node, value: Variant = null, enabled := true) -> Button:
	var view := Button.new()
	view.text = text
	view.name = "Intent_" + id.validate_node_name()
	view.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	view.custom_minimum_size = Vector2(0, 48)
	view.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	view.disabled = not enabled
	var token := revision
	view.pressed.connect(func():
		if id == "choose_answer": _choose(str(value), token)
		_emit(id, {"value": value}, token))
	parent.add_child(view)
	buttons.append(view)
	return view

func _emit(action: String, payload: Dictionary, token: int) -> void:
	if not visible or token != revision:
		return
	if action_buttons.has(action) and action_buttons[action].disabled:
		return
	if action == "close" and not model.get("can_close", true):
		return
	if action in ["demo_replay", "demo_next", "demo_previous"] and is_instance_valid(science):
		var next := 0 if action == "demo_replay" else clampi(
			science.stage + (-1 if action == "demo_previous" else 1),
			0,
			2
		)
		science.present(science.process, next, model.get("reduced_motion", true))
		status.text = "Step %d of 3 · demonstration only" % (next + 1)
		status.show()
	payload = payload.duplicate(true)
	payload.selected_choice = chosen_id
	payload.context_key = model.get("context_key", "")
	payload.view_revision = revision
	intent_requested.emit(panel_id, action, payload)

func open_panel(id: String, override: Dictionary = {}) -> bool:
	if not catalog.get("panels", {}).has(id):
		return false
	revision += 1
	_knocks = 0
	panel_id = id
	model = catalog.panels[id].duplicate(true)
	model.merge(override.duplicate(true), true)
	var contrast: bool = model.get("high_contrast", false)
	var in_book: bool = model.get("library", false) and not contrast
	var in_roll: bool = model.has("roll") and not contrast
	theme = STYLE.theme_for(contrast)
	card.add_theme_stylebox_override(
		"panel",
		STYLE.book() if in_book else (STYLE.leather() if in_roll else STYLE.paper(contrast))
	)
	for view in pages:
		view.add_theme_stylebox_override(
			"panel",
			STYLE.paper(true) if contrast else STYLE.page("left" if view == pages[0] else "right")
		)
	title.add_theme_color_override(
		"font_color",
		STYLE.CREAM if in_book or in_roll else (STYLE.INK if contrast else STYLE.AMBER)
	)
	rule.visible = not in_book and not in_roll
	tabs.clear()
	trails.clear()
	shown_tab = ""
	chosen_entry = ""
	for parent in [card_body, footer, library_list, library_detail, tab_row]:
		for child in parent.get_children():
			parent.remove_child(child)
			child.queue_free()
	var as_library: bool = model.get("library", false)
	body = library_detail if as_library else card_body
	scroll.visible = not as_library
	library_root.visible = as_library
	library_rows.clear()
	buttons.clear()
	text_views.clear()
	choices.clear()
	portrait_views.clear()
	action_buttons.clear()
	science = null
	search = null
	name_field = null
	title.text = str(model.get("title", ""))
	title.tooltip_text = title.text
	TEXT.apply(title, TEXT.HEADING)
	var as_dialogue: bool = model.get("dialogue", false) and (
		not str(model.get("speaker", "")).is_empty() or model.get("actions", []).any(
			func(spec): return spec.get("tap", false)
		)
	)
	card.visible = not as_dialogue
	dialogue.visible = as_dialogue
	shade.color = SHADE_DIALOGUE if as_dialogue else SHADE
	# The speaker's murmur (audio_manager.gd): it stops when the line is turned or the box closes.
	var audio := get_node_or_null("/root/GameAudio")
	if audio:
		audio.murmur(
			portraits.legacy_aliases.get(
				str(model.get("speaker", "")),
				str(model.get("speaker", ""))
			) if as_dialogue else "",
			str(model.get("body", ""))
		)
		if not visibility_changed.is_connected(_hush):
			visibility_changed.connect(_hush)
	if as_dialogue:
		# Wrapped words know their height only after one layout pass: place the box again then.
		_open_dialogue()
		show()
		reflow()
		reflow.call_deferred()
		return true
	close_button.disabled = not bool(model.get("can_close", true))
	# A question is answered with its own tags: a Close beside them would be the same as one of the answers.
	close_button.visible = not model.get("question", false)
	back_button.visible = model.has("back")
	chosen_id = str(model.get("selected_choice", ""))
	if as_library:
		_fill_library()
		if not model.has("detail_title"):
			for entry: Dictionary in model.get("entries", []):
				if str(entry.get("id", "")) == str(model.get("selected", "")) and not entry.has("action"):
					_show_entry(entry)
			if chosen_entry.is_empty() and not tabs.is_empty():
				show_tab(shown_tab)
		if model.has("detail_title"):
			var heading := label(str(model.detail_title), body, "heading")
			heading.add_theme_color_override("font_color", STYLE.AMBER)
			var line := HSeparator.new()
			body.add_child(line)
			if model.has("detail_subtitle"):
				label(str(model.detail_subtitle), body).add_theme_color_override("font_color", STYLE.MUTED)
	status = label(str(model.get("status", "")), body)
	status.visible = not status.text.is_empty()
	var speaker: String = portraits.legacy_aliases.get(str(model.get("speaker", "")), str(model.get("speaker", "")))
	if not speaker.is_empty():
		_portrait(speaker)
	elif not str(model.get("body", "")).is_empty():
		label(str(model.body), body).add_theme_color_override("font_color", STYLE.CREAM if in_roll else STYLE.INK)
	if model.has("roll"):
		var roll: Control = ROLL.new().setup(model.roll)
		body.add_child(roll)
		var token := revision
		roll.chosen.connect(func(action): _emit(action, {}, token))
		action_buttons.merge(roll.buttons)
	if model.get("search", false):
		search = LineEdit.new()
		search.placeholder_text = "Search Guides"
		search.clear_button_enabled = true
		search.custom_minimum_size.y = 48
		body.add_child(search)
		search.text = str(model.get("search_text", ""))
		var token := revision
		search.text_changed.connect(func(value): _emit("search", {"text": value}, token))
	if model.has("field"):
		var field := LineEdit.new()
		field.name = "PlayerNameInput"
		field.placeholder_text = "Your name"
		field.max_length = 24
		field.custom_minimum_size.y = 48
		field.text = str(model.field.get("value", ""))
		body.add_child(field)
		var token := revision
		field.text_changed.connect(func(value): _emit("edit_name", {"text": value}, token))
		name_field = field
		field.caret_column = field.text.length()
		field.grab_focus.call_deferred()
		field.text_submitted.connect(func(_text): _emit("save_name", {}, token))
	var diagram: String = model.get("diagram", "")
	if not diagram.is_empty():
		science = SCIENCE.new()
		science.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		body.add_child(science)
		science.present(
			diagram,
			int(model.get("demo_stage", 0)),
			model.get("reduced_motion", true)
		)
	if model.has("rank_index"):
		_rank(int(model.rank_index))
	if not as_library:
		for row: Dictionary in model.get("rows", []):
			_row(row)
		for definition: Dictionary in model.get("badges", []):
			_badge(definition)
	for choice: Dictionary in model.get("choices", []):
		var view := button(choice.label, "choose_answer", body, choice.id)
		view.toggle_mode = true
		view.set_pressed_no_signal(str(choice.id) == chosen_id)
		choices[str(choice.id)] = view
	var feedback: String = model.get("feedback", "")
	if not feedback.is_empty():
		var frame := PanelContainer.new()
		frame.add_theme_stylebox_override(
			"panel",
			STYLE.inset() if not model.get("high_contrast", false) else STYLE.paper(true)
		)
		body.add_child(frame)
		var explanation := label(feedback, frame)
		_focus_feedback.call_deferred(explanation, revision)
	for setting: Dictionary in model.get("settings", []):
		# A row with an "action" opens something; the others have a switch.
		var opens: bool = setting.has("action")
		var view: Button = button(setting.label, setting.action, body) if opens else CheckButton.new()
		view.custom_minimum_size.y = 64
		view.icon = STYLE.PIXEL.big("kit_settings", str(setting.icon)) if setting.has("icon") else null
		view.add_theme_constant_override("h_separation", 16)
		if opens:
			view.alignment = HORIZONTAL_ALIGNMENT_LEFT
			action_buttons[setting.action] = view
			for state in ["normal", "hover", "focus", "pressed", "disabled"]:
				view.add_theme_stylebox_override(
					state,
					STYLE.PIXEL.style(
						"kit_row",
						{"pressed": "selected", "hover": "focus"}.get(state, state),
						Vector4(12, 8, 12, 8)
					)
				)
			var on := Label.new()
			on.text = "›"
			on.mouse_filter = Control.MOUSE_FILTER_IGNORE
			TEXT.apply(on, TEXT.HEADING)
			on.add_theme_color_override("font_color", STYLE.AMBER)
			on.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			on.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			view.add_child(on)
			on.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			on.offset_right = -24
			continue
		view.text = setting.label
		view.name = "Setting_" + str(setting.id)
		view.set_pressed_no_signal(setting.get("value", false))
		body.add_child(view)
		buttons.append(view)
		var token := revision
		view.toggled.connect(func(value): _emit("setting", {"setting_id": setting.id, "value": value}, token))
	for spec: Dictionary in model.get("actions", []):
		var view := button(spec.label, spec.id, footer, null, spec.get("enabled", true))
		action_buttons[spec.id] = view
		_as_tag(view, spec.id == _main_action())
		view.size_flags_horizontal = Control.SIZE_SHRINK_END
		if spec.id in ["submit", "next_item"] and not choices.is_empty():
			view.disabled = view.disabled or chosen_id.is_empty()
	# The book's own Close is enough: a second way out on the leather would only repeat it.
	footer.visible = footer.get_child_count() > 0 and not (
		in_book and model.get("actions", []).all(func(spec): return spec.id == "close")
	)
	# Wrapped words know their height only after one layout pass: size the card again then.
	scroll.scroll_vertical = 0
	show()
	reflow()
	reflow.call_deferred()
	if as_library:
		_find_selected.call_deferred(revision)
	_let_swipe()
	return true

## A finger that starts on a row, a card or a picture must also reach the page behind it, or a swipe there does not scroll.
## The page then calls off the press, so a swipe opens nothing. A field to write in keeps its own drag.
func _let_swipe() -> void:
	for content: Control in [card_body, library_list, library_detail]:
		content.mouse_filter = Control.MOUSE_FILTER_PASS
		for view: Control in content.find_children("*", "Control", true, false):
			if view.mouse_filter == Control.MOUSE_FILTER_STOP and not view is LineEdit and not view is ScrollBar:
				view.mouse_filter = Control.MOUSE_FILTER_PASS

## The list opens where the chosen entry is, not at its top.
func _find_selected(token: int) -> void:
	await get_tree().process_frame
	var row: Variant = library_rows.get(str(model.get("selected", ""))) if token == revision else null
	if row is Button and row.is_visible_in_tree() and row.get_parent() == library_list:
		(library_list.get_parent() as ScrollContainer).ensure_control_visible(row)

## The list of a library panel. An entry with an action asks the owner to show it (a guide needs its demonstration);
## one without shows its own detail here. With "tabs" in the model each entry belongs to the tab it names, and a tab with
## a "trail" shows its entries as stops on that land's trail (journal_trail.gd) instead of rows.
func _fill_library() -> void:
	var token := revision
	var selected := str(model.get("selected", ""))
	for spec: Dictionary in model.get("tabs", []):
		var view := Button.new()
		view.name = "Tab_" + str(spec.id)
		view.text = str(spec.title)
		view.toggle_mode = true
		view.theme_type_variation = &"PageTab"
		view.custom_minimum_size = Vector2(0, 46)
		tab_row.add_child(view)
		buttons.append(view)
		tabs[str(spec.id)] = view
		view.pressed.connect(func():
			if visible and token == revision: show_tab(str(spec.id)))
		if spec.has("profile"):
			var page: Control = PROFILE.new().explorer(spec.profile)
			page.set_meta("tab", str(spec.id))
			library_list.add_child(page)
			page.rename.connect(func(): _emit("change_name", {}, token))
		if spec.has("trail"):
			var top := VBoxContainer.new()
			top.add_theme_constant_override("separation", 2)
			top.set_meta("tab", str(spec.id))
			library_list.add_child(top)
			label(str(spec.heading), top, "heading").add_theme_color_override("font_color", STYLE.AMBER)
			label(str(spec.get("count", "")), top).add_theme_color_override("font_color", STYLE.MUTED)
			var trail: Control = TRAIL.new().setup(str(spec.trail))
			top.add_child(trail)
			trails[str(spec.id)] = trail
	for entry: Dictionary in model.get("entries", []):
		if entry.get("section", false):
			var section := label(str(entry.get("title", "")), library_list)
			section.add_theme_color_override("font_color", STYLE.MUTED)
			TEXT.apply(section, TEXT.SMALL)
			section.set_meta("tab", str(entry.get("tab", "")))
			continue
		var id := str(entry.get("id", ""))
		# The Profile page has no list.
		if entry.get("ranks", false):
			continue
		if trails.has(str(entry.get("tab", ""))):
			var stop: Button = trails[entry.tab].add_stop(int(entry.place), str(entry.title), str(entry.state))
			library_rows[id] = stop
			stop.pressed.connect(func():
				if visible and token == revision: _show_entry(entry))
			continue
		var row := Button.new()
		row.name = "Entry_" + id.validate_node_name()
		row.alignment = HORIZONTAL_ALIGNMENT_LEFT
		row.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		row.text = str(entry.get("title", "")) + (
			"\n" + str(entry.subtitle) if not str(entry.get("subtitle", "")).is_empty() else ""
		)
		row.custom_minimum_size = Vector2(0, 56)
		row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.disabled = not entry.get("enabled", true)
		row.set_meta("tab", str(entry.get("tab", "")))
		for state in ["normal", "hover", "focus", "pressed", "disabled"]:
			row.add_theme_stylebox_override(
				state,
				STYLE.inset(id == selected or state == "pressed", state in ["hover", "focus"])
			)
		if id == selected:
			row.add_theme_color_override("font_color", STYLE.AMBER)
		library_list.add_child(row)
		buttons.append(row)
		library_rows[id] = row
		row.pressed.connect(func():
			if not visible or token != revision: return
			if entry.has("action"): _emit(str(entry.action), {"value": id}, token)
			else: _show_entry(entry))
	if not tabs.is_empty():
		show_tab(str(model.get("tab", tabs.keys()[0])), false)

## Turns to one tab of the book. "turn" also opens that tab's own first page on the right.
func show_tab(id: String, turn := true) -> void:
	shown_tab = id
	for key: String in tabs:
		tabs[key].set_pressed_no_signal(key == id)
	for child in library_list.get_children():
		child.visible = str(child.get_meta("tab", "")) == id
	(library_list.get_parent() as ScrollContainer).scroll_vertical = 0
	if not turn:
		return
	var own: Array = model.get("entries", []).filter(
		func(entry): return not entry.get("section", false) and str(entry.get("tab", "")) == id
	)
	if own.any(func(entry): return str(entry.id) == chosen_entry):
		return
	var open: Array = own.filter(
		func(entry): return not entry.has("action") and str(entry.get("state", "")) != "locked"
	)
	var first: Array = model.get("tabs", []).filter(
		func(spec): return str(spec.id) == id and not str(spec.get("opens", "")).is_empty()
	)
	if not first.is_empty():
		open = open.filter(func(entry): return str(entry.id) == str(first[0].opens))
	if not open.is_empty():
		_show_entry(open[0])
	else:
		_show_entry(
			{
				"title": "",
				"detail_text": "Choose a page on the left to open it again." if not own.is_empty() and own.any(
					func(entry): return entry.has("action")
				) else "Nothing here yet. Your trail has not come this far."
			}
		)

func _show_entry(entry: Dictionary) -> void:
	chosen_entry = str(entry.get("id", ""))
	for trail: Control in trails.values():
		trail.choose(
			library_rows.get(chosen_entry) if library_rows.get(chosen_entry) is Button and library_rows[chosen_entry].get_parent() == trail else null
		)
	for child in library_detail.get_children():
		library_detail.remove_child(child)
		child.queue_free()
	text_views.clear()
	for id: String in library_rows:
		if library_rows[id].get_parent() != library_list:
			continue
		var chosen := id == str(entry.get("id", ""))
		for state in ["normal", "disabled"]:
			library_rows[id].add_theme_stylebox_override(state, STYLE.inset(chosen))
		if chosen:
			library_rows[id].add_theme_color_override("font_color", STYLE.AMBER)
		else:
			library_rows[id].remove_theme_color_override("font_color")
	if entry.get("ranks", false):
		for spec: Dictionary in model.get("tabs", []):
			if spec.has("profile"):
				library_detail.add_child(PROFILE.new().medals(spec.profile))
		return
	if entry.has("photo"):
		library_detail.add_child(PHOTO.new().setup(str(entry.photo), Vector2(228, 136), true))
	var words := str(entry.get("detail_title", entry.get("title", "")))
	if not words.is_empty():
		label(words, library_detail, "heading").add_theme_color_override("font_color", STYLE.AMBER)
		if not entry.has("photo"):
			library_detail.add_child(HSeparator.new())
	if not str(entry.get("subtitle", "")).is_empty():
		label(str(entry.subtitle), library_detail).add_theme_color_override("font_color", STYLE.MUTED)
	if entry.has("badge"):
		var icon := BADGE_ICON.new()
		icon.kind = str(entry.badge.kind)
		icon.earned = bool(entry.badge.earned)
		library_detail.add_child(icon)
	label(str(entry.get("detail_text", "")), library_detail)
	if not str(entry.get("note", "")).is_empty():
		label(str(entry.note), library_detail).add_theme_color_override("font_color", STYLE.MUTED)
	_let_swipe()

func _focus_feedback(explanation: Control, token: int) -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	if token == revision and is_instance_valid(explanation):
		scroll.ensure_control_visible(explanation)

func _choose(id: String, token: int) -> void:
	if token != revision:
		return
	chosen_id = id
	for key: String in choices:
		choices[key].set_pressed_no_signal(key == id)
	for key: String in ["submit", "next_item"]:
		if action_buttons.has(key):
			var specs: Array = model.get("actions", []).filter(func(spec): return spec.id == key)
			action_buttons[key].disabled = specs.is_empty() or not specs[0].get("enabled", true)

func _portrait(speaker: String) -> void:
	var info: Dictionary = portraits.roles.get(speaker, {})
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	body.add_child(row)
	if not info.is_empty():
		var view := TextureRect.new()
		view.texture = load(info.portraits.get(str(model.get("expression", "neutral")), info.portraits.neutral))
		view.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		view.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		view.custom_minimum_size = Vector2(100, 125)
		row.add_child(view)
		portrait_views.append(view)
		view.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		# Pixel portraits keep hard pixels here too.
		if info.get("pixel", false):
			view.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var words := VBoxContainer.new()
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(words)
	label(str(info.get("name", "Speaker unavailable")), words, "heading")
	label(str(model.get("body", "")), words)

func _row(data: Dictionary) -> void:
	var frame := PanelContainer.new()
	frame.add_theme_stylebox_override("panel", STYLE.inset())
	body.add_child(frame)
	var stack := VBoxContainer.new()
	frame.add_child(stack)
	label(str(data.get("title", "")), stack, "heading")
	label(str(data.get("text", "")), stack)
	if data.has("action"):
		button("Open", str(data.action), stack, data.get("id", ""), data.get("enabled", true))

func _badge(record: Dictionary) -> void:
	var matches: Array = BADGES.DEFINITIONS.filter(func(item): return item.id == record.get("id"))
	if matches.is_empty():
		return
	var definition: Dictionary = matches[0]
	var earned: bool = record.get("earned", false)
	var hidden: bool = definition.get("hidden", false) and not earned
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	body.add_child(row)
	var icon := BADGE_ICON.new()
	icon.kind = "hidden" if hidden else definition.icon
	icon.earned = earned
	row.add_child(icon)
	var words := VBoxContainer.new()
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(words)
	label("Hidden discovery" if hidden else definition.name, words, "heading")
	label("Keep exploring to discover this achievement." if hidden else definition.condition, words)
	label(
		"Earned" if earned else "Locked" if hidden else "Locked · %d / %d" % [
			int(record.get("count", 0)),
			BADGES.target(definition)
		],
		words
	)

func _rank(index: int) -> void:
	index = clampi(index, 0, 2)
	var texture := AtlasTexture.new()
	texture.atlas = RANKS
	var width := RANKS.get_width() / 3.0
	var height := minf(width, RANKS.get_height())
	texture.region = Rect2(index * width, (RANKS.get_height() - height) / 2, width, height)
	var view := TextureRect.new()
	view.texture = texture
	view.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	view.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	view.custom_minimum_size.y = 100
	body.add_child(view)

func reflow() -> void:
	if not is_node_ready():
		return
	safe = Rect2(Vector2.ZERO, size)
	if safe_override.has_area():
		safe = safe.intersection(safe_override)
	elif OS.has_feature("android"):
		var display := DisplayServer.get_display_safe_area()
		var inverse := get_viewport().get_screen_transform().affine_inverse()
		var display_rect := Rect2(
			inverse * Vector2(display.position),
			inverse * Vector2(display.end) - inverse * Vector2(display.position)
		)
		safe = safe.intersection(display_rect)
	safe = safe.grow(-8)
	if library_root.visible:
		card.size = Vector2(minf(1200 if TEXT.large else 1130, safe.size.x), minf(690, safe.size.y))
	else:
		# A sheet of paper as tall as what is written on it, and no wider than it needs.
		var wide := minf(
			1120.0 if not portrait_views.is_empty() or is_instance_valid(science) or model.get("rows", []).size() + model.get("badges", []).size() > 0 else (
				820.0 if model.has("roll") else 860.0
			),
			safe.size.x
		)
		card.size = Vector2(wide, 0)
		var tall := card.get_combined_minimum_size().y + card_body.get_combined_minimum_size().y + 8.0
		card.size = Vector2(wide, clampf(tall, minf(220.0, safe.size.y), minf(690.0, safe.size.y)))
	card.position = (safe.get_center() - card.size / 2).round()
	# A window to write in stands at the top, clear of the phone's keyboard.
	if model.has("field") or model.get("at_top", false):
		card.position.y = roundf(safe.position.y + 8)
	if is_instance_valid(dialogue) and dialogue.visible:
		# The portrait stands at the left and runs off the bottom; the text box spans the rest of the bottom.
		var compact := safe.size.y < 440
		var portrait_h := safe.size.y * (.62 if compact else .5)
		dialogue_portrait.size = Vector2(portrait_h * .8, portrait_h)
		dialogue_portrait.position = Vector2(safe.position.x + safe.size.x * .02, safe.end.y - portrait_h + 8)
		var box_h := clampf(safe.size.y * (.3 if compact else .22), 96, 170)
		var box_x := safe.position.x + safe.size.x * (
			.02 if dialogue_portrait.texture == null else .24 if compact else .2
		)
		# Grow upward if the words need more room, so the buttons always stay on screen.
		# The words wrap at the box's inner width; giving it first makes their height right on the first pass. A label
		# wraps at its size, so the size is set too: without it each letter counts as a line, and the box covers the
		# whole screen.
		var paper := dialogue_box.get_theme_stylebox("panel")
		var inner := safe.end.x - box_x - paper.get_margin(SIDE_LEFT) - paper.get_margin(SIDE_RIGHT)
		for view: Node in dialogue_body.get_children():
			if view is Label:
				view.custom_minimum_size.x = inner
				view.size.x = view.custom_minimum_size.x
				view.get_line_count() # Wraps the words now, not at the next frame.
				view.update_minimum_size()
		_dialogue_least = box_h
		dialogue_box.size = Vector2(safe.end.x - box_x, box_h)
		var need := maxf(box_h, dialogue_box.get_combined_minimum_size().y)
		dialogue_box.size = Vector2(safe.end.x - box_x, need)
		dialogue_box.position = Vector2(box_x, safe.end.y - need)
		dialogue_plate.position = dialogue_box.position + Vector2(26, -18)
		dialogue_plate.size = Vector2.ZERO
		TEXT.apply(dialogue_name, TEXT.SMALL if compact else TEXT.BODY)
	footer.columns = mini(3, maxi(1, footer.get_child_count()))
	for view in portrait_views:
		view.custom_minimum_size = Vector2(76, 95) if safe.size.y < 440 else Vector2(144, 180)
