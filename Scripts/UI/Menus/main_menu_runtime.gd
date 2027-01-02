class_name MainMenuRuntime
extends Control
## Runs the title screen: the menu, Settings, Journal and Guides windows, and starting or continuing a game.

const TITLE = preload("res://UI/Menus/Title/TitleMenu.tscn")
const SESSION = preload("res://Scripts/UI/Title/menu_session.gd")
const TEACHING = preload("res://Scripts/World/Learning/professor_content.gd")
const BOOK = preload("res://Scripts/UI/Support/journal_book.gd")
const STYLE = preload("res://Scripts/UI/Support/support_style.gd")
const TEXT := preload("res://Scripts/UI/Theme/text_size.gd")
const REPLAY = preload("res://Scripts/UI/Support/journal_replay.gd")
const CONTROL_EDITOR = preload("res://Scripts/UI/WorldHUD/control_editor.gd")
const DEVELOPER = preload("res://Scripts/Dev/developer_mode.gd")
const DEVELOPER_PANEL = preload("res://Scripts/Dev/developer_panel.gd")

const VIEWS = "res://assets/ui/main_menu/world_v1/views.json"
var view: Control
var preferences: RefCounted
var profile: Node
var chosen_region := ""
var context := ""
var pending_context := ""
var pending_revision := -1
var name_input: LineEdit
var error_label: Label

## The question before an adventure is replaced, as dialogs.json has it.
var _replace_spec: Dictionary = {}
var guide_preview: Node
var control_editor: Control
var developer: Control

## A scene, a demonstration or a diagram opened again from the Journal, and the page to return to.
var replay: Control
var busy := false
var resume: Dictionary = {}

func _ready() -> void:
	profile = get_node("/root/PlayerSave")
	preferences = SESSION.new()
	preferences.load_preferences()
	view = TITLE.instantiate()
	add_child(view)
	_replace_spec = view.dialog_specs.new_game
	# Quiet action contrast over actual terrain. Presentation only; no world simulation.
	var shade := TextureRect.new()
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var gradient := Gradient.new()
	gradient.colors = PackedColorArray([Color(.025, .06, .07, .50), Color(.025, .06, .07, .08)])
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.width = 256
	texture.height = 256
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(.5, .55)
	texture.fill_to = Vector2(.5, 0)
	shade.texture = texture
	shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	view.add_child(shade)
	view.move_child(shade, 1)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var catalog: Variant = JSON.parse_string(
		FileAccess.get_file_as_string(VIEWS)
	) if FileAccess.file_exists(VIEWS) else null
	view.backdrop.entries = catalog.regions if catalog is Dictionary and catalog.get("regions") is Dictionary else {}
	resume = profile.menu_resume()
	chosen_region = preferences.choose(str(resume.get("region", "")))
	view.action_requested.connect(_intent)
	view.dialog.visibility_changed.connect(func():
		if not view.dialog.visible: _clear_preview())
	view.dialog.title_knocked.connect(func():
		if view.dialog_id == "runtime_settings": _developer())
	profile.changed.connect(_profile_changed)
	profile.restored.connect(_profile_changed)
	_refresh()
	if profile.read_only:
		var recovery: Dictionary = view.dialog_specs.unsupported_save.duplicate(true)
		recovery.title = "Adventure recovery"
		recovery.body = profile.last_error + " Keep this save and its backups."
		view.dialog_specs.unsupported_save = recovery
		view.open_dialog("unsupported_save")

func _refresh() -> void:
	context = profile.menu_context()
	resume = profile.menu_resume()
	view.present(
		{
			"region": chosen_region,
			"reduced_motion": preferences.reduced_motion,
			"variant": "static" if preferences.reduced_motion else "layered",
			"continue_available": not resume.is_empty(),
			"new_game_enabled": not profile.read_only,
			"confirm_new_game_in_provider": true,
			"has_progress": not profile.data.active_run.is_empty() or not profile.data.completed.is_empty(),
			"context_key": context,
			"exit_supported": not OS.has_feature("web"),
			"interactions_enabled": not busy,
			"version": ProjectSettings.get_setting("application/config/version", "")
		}
	)

func _profile_changed() -> void:
	# Keep view fixed for this opening; invalidate any stale destructive dialog.
	pending_context = ""
	pending_revision = -1
	_refresh()

## The explorer's name is asked once, for the first adventure. A later one keeps it and only asks whether to replace the
## adventure there is now, if there is one.
func _new_game_dialog() -> void:
	_clear_preview()
	name_input = null
	error_label = null
	pending_context = profile.menu_context()
	pending_revision = view.revision
	var known: bool = profile.has_player_name()
	if known and profile.data.active_run.is_empty() and profile.data.completed.is_empty():
		if not _start_new(str(profile.data.player_name)):
			_panel("runtime_new_failed", {"title": "New Game", "body": profile.last_error})
		return
	var spec: Dictionary = _replace_spec.duplicate(true)
	if known:
		spec.body = "%s, a new adventure replaces the one you have now. A copy of your save is kept first." % profile.data.player_name
	else:
		spec.title = "What is your name?"
		spec.body = "Your name goes in your Journal. You can change it there later."
		spec.question = false
		spec.at_top = true
		spec.actions = [{"id": "confirm_new_game", "label": "Start", "enabled": true}]
	view.dialog_specs.new_game = spec
	view.open_dialog("new_game")
	if not known:
		name_input = LineEdit.new()
		name_input.placeholder_text = "Explorer name"
		name_input.max_length = 24
		name_input.custom_minimum_size.y = 48
		view.dialog.body.add_child(name_input)
		name_input.text_submitted.connect(func(_text): view.dialog.action_buttons.confirm_new_game.pressed.emit())
	error_label = Label.new()
	error_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	error_label.add_theme_color_override("font_color", STYLE.WARN)
	error_label.custom_minimum_size.x = 400
	error_label.hide()
	view.dialog.body.add_child(error_label)
	if not known:
		name_input.grab_focus()
	view.dialog.reflow()

func _name_error(words: String) -> void:
	if not is_instance_valid(error_label):
		return
	error_label.text = words
	error_label.show()
	view.dialog.reflow.call_deferred()

func _start_new(player_name: String) -> bool:
	var path: String = profile.start_new_world(player_name, pending_context)
	if path.is_empty():
		return false
	_open_world(path)
	return true

func _intent(action: String, payload: Dictionary) -> void:
	if busy:
		return
	var token: int = payload.get("menu_revision", payload.get("view_revision", -1))
	if token != view.revision or payload.get("context_key", context) != context:
		return
	match action:
		"new_game":
			_new_game_dialog()
		"confirm_new_game":
			if view.dialog_id != "new_game" or pending_revision != view.revision \
					or pending_context != profile.menu_context():
				return
			if is_instance_valid(name_input) and name_input.text.strip_edges().is_empty():
				_name_error("Write your name first.")
				return
			if not _start_new(name_input.text if is_instance_valid(name_input) else str(profile.data.player_name)):
				_name_error(profile.last_error)
		"continue":
			var path: String = profile.request_world_continue()
			if path.is_empty():
				view.open_dialog("continue_unavailable")
				return
			_open_world(path)
		"confirm_exit":
			if view.dialog_id == "exit" and not OS.has_feature("web"):
				get_tree().quit()
		"settings":
			_settings()
		"edit_controls":
			_edit_controls()
		"developer":
			_developer()
		"setting":
			if view.dialog_id != "runtime_settings":
				return
			var id: String = str(payload.get("setting_id", ""))
			if id == "reduced_motion":
				preferences.reduced_motion = payload.get("value", true) == true
				preferences.save_preferences()
				view._before_modal_reduce = preferences.reduced_motion
			elif id == "large_text":
				_set_large_text(payload.get("value", false) == true)
			elif id in ["music", "sfx"]:
				get_node("/root/GameAudio").set_enabled(id, payload.get("value", true) == true)
		"journal":
			_journal()
		"guides":
			_guides()
		"open_guide":
			_guides(str(payload.get("value", "")))
		"replay_story", "replay_demo", "replay_heat_particles":
			_replay(action, str(payload.get("value", "")))
		"change_name":
			if view.dialog_id == "runtime_journal":
				_panel("runtime_name", BOOK.name_window(profile))
		"save_name":
			_save_name()
		"recovery":
			_panel(
				"runtime_recovery",
				{
					"title": "Adventure recovery",
					"body": "Your save remains unchanged. Keep your profile and backup files; return with the matching game version or retry after restoring a known-good copy."
				}
			)

func _open_world(path: String) -> void:
	busy = true
	_clear_preview()
	view.dialog.hide()
	view.dialog_id = ""
	view.menu.hide()
	get_tree().paused = false
	var transition := get_node("/root/SceneTransition")
	transition.run(_change_world.bind(path), true, path)

func _change_world(path: String) -> void:
	var error: Error = await get_node("/root/SceneTransition").change_scene(path)
	if error != OK:
		busy = false
		_refresh()
		view.open_dialog("continue_unavailable")

func _panel(id: String, spec: Dictionary) -> void:
	_clear_preview()
	for key in ["rows", "settings", "badges", "choices"]:
		if not spec.has(key):
			spec[key] = []
	spec.search = false
	if not spec.has("actions"):
		spec.actions = []
	view.dialog_specs[id] = spec
	view.open_dialog(id)

func _settings() -> void:
	var audio := get_node("/root/GameAudio")
	_panel(
		"runtime_settings",
		{
			"title": "Settings",
			"body": "Change the sound, the menu, the text and the controls.",
			"settings": [
				{"id": "music", "icon": "music", "label": "Music", "value": audio.music_enabled},
				{"id": "sfx", "icon": "sfx", "label": "Sound effects", "value": audio.sfx_enabled},
				{
					"id": "reduced_motion",
					"icon": "motion",
					"label": "Reduced menu motion",
					"value": preferences.reduced_motion
				},
				{"id": "large_text", "icon": "text", "label": "Large text", "value": TEXT.large},
				{"id": "edit_controls", "icon": "controls", "label": "Edit controls", "action": "edit_controls"}
			] + ([{"id": "developer", "icon": "controls", "label": "Developer mode", "action": "developer"}] if DEVELOPER.service(get_tree()).unlocked else [])
		}
	)

## The window is made again, because every row needs another height.
func _set_large_text(value: bool) -> void:
	var kept: bool = get_node("/root/UITheme").set_large_text(value)
	_settings()
	view.dialog.focus_setting("large_text")
	if not kept:
		view.dialog.status.text = "Large text could not be saved. It lasts until you leave the game."
		view.dialog.status.show()

## Hidden: five taps on the title of Settings, then a password. Once open, Settings has a row for it.
func _developer() -> void:
	if is_instance_valid(developer) or view.dialog_id != "runtime_settings":
		return
	developer = DEVELOPER_PANEL.new()
	developer.name = "DeveloperPanel"
	view.dialog.hide()
	add_child(developer)
	developer.back.connect(func(): _drop_developer(); _settings())
	developer.closed.connect(func(): _drop_developer(); view.dialog.show(); view._dialog_intent("", "close", {}))
	developer.open(null, func(): return view.dialog.safe)

func _drop_developer() -> void:
	developer.hide()
	developer.queue_free()
	developer = null

## The same screen as in the game's own Settings. The places are kept for the phone, so they need no adventure.
func _edit_controls() -> void:
	if is_instance_valid(control_editor) or view.dialog_id != "runtime_settings":
		return
	control_editor = CONTROL_EDITOR.new()
	control_editor.name = "ControlEditor"
	control_editor.solid = true
	control_editor.safe_override = view.safe_override
	view.dialog.hide()
	add_child(control_editor)
	control_editor.closed.connect(func(saved: bool):
		control_editor.queue_free(); control_editor = null; _settings()
		if saved: view.dialog.status.text = "Your controls are saved."; view.dialog.status.show())

func _notification(what: int) -> void:
	# After title_menu.gd has heard the same Back.
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and is_instance_valid(control_editor):
		control_editor.cancel.call_deferred()
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and is_instance_valid(developer):
		developer.go_back.call_deferred()
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and is_instance_valid(replay):
		replay.stop.call_deferred()

## The same book as in the game (journal_book.gd).
func _journal(at := {}) -> void:
	_panel("runtime_journal", BOOK.model(profile, at, true))

## The menu is drawn again when the save changes, so the windows are opened again after it.
func _save_name() -> void:
	if view.dialog_id != "runtime_name":
		return
	var problem: String = BOOK.keep_name(profile, view.dialog.name_field.text)
	if not problem.is_empty():
		view.dialog.status.text = problem
		view.dialog.status.show()
		view.dialog.reflow.call_deferred()
		return
	if view.dialog_id.is_empty():
		view.open_dialog("options")
	_journal()

func _replay(action: String, value: String) -> void:
	if view.dialog_id != "runtime_journal" or is_instance_valid(replay):
		return
	var at := {"tab": view.dialog.shown_tab, "selected": value}
	replay = REPLAY.new()
	replay.name = "JournalReplay"
	add_child(replay)
	replay.finished.connect(func():
		replay.queue_free(); replay = null; _journal(at))
	if replay.play(action, value, profile):
		view.dialog.hide()
	else:
		replay.queue_free()
		replay = null

func _guides(selected := "") -> void:
	var book: Dictionary = BOOK.guides(profile, selected)
	_panel("runtime_guides", book.model)
	if book.record.is_empty():
		return
	guide_preview = TEACHING.preview(book.record, profile.data.extras.get("level1_reduced_effects", false))
	view.dialog.attach_guide_demo(guide_preview)

func _clear_preview() -> void:
	if is_instance_valid(guide_preview):
		guide_preview.queue_free()
	guide_preview = null

func _exit_tree() -> void:
	_clear_preview()
