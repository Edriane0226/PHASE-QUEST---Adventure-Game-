class_name DeveloperPanel
extends Control
## The developer mode window: the password, then every level and the films. A level opens its own page: Start, each of its
## steps in order, Finish. The title menu and the game's own Settings both open it; in the game it starts on the page of
## the level the explorer is in. back: one window back, to Settings. closed: leave every window.

const MODE := preload("res://Scripts/Dev/developer_mode.gd")
const STYLE := preload("res://Scripts/UI/Support/support_style.gd")
const REPLAY := preload("res://Scripts/UI/Support/journal_replay.gd")

signal back
signal closed
const ZONES := {"Z1": "Gardens", "Z2": "Vale", "Z3": "Laboratory", "films": "Films"}
const FILMS := {
	"prologue": "Opening film",
	"Z1L6.voyage": "Boat, first ride",
	"crossing.vale": "Boat, later ride out",
	"crossing.dock": "Boat, ride back",
	"Z2L6.ride": "Lift, first ride",
	"crossing.lab": "Lift, later ride up",
	"crossing.engine": "Lift, ride down",
	"Z3L6.ending": "Ending"
}
var service: Node

## The game's world, or null on the title menu.
var world: Node

## Gives the free part of the screen (the phone's edges).
var safe := Callable()
var card: PanelContainer
var column: VBoxContainer
var status: Label
var field: LineEdit
var scroll: ScrollContainer
var list: VBoxContainer
var tabs := {}
var buttons := {}
var shown := "Z1"

## The level whose page is open, or "".
var level := ""
var replay: Control

func open(host: Node = null, area := Callable()) -> void:
	world = host
	safe = area
	service = MODE.service(get_tree())
	process_mode = PROCESS_MODE_ALWAYS
	texture_filter = TEXTURE_FILTER_LINEAR
	theme = STYLE.theme_for()
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var shade := ColorRect.new()
	shade.color = Color(.03, .09, .25, .72)
	add_child(shade)
	shade.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	card = PanelContainer.new()
	card.name = "Card"
	card.add_theme_stylebox_override("panel", STYLE.paper())
	add_child(card)
	resized.connect(_place)
	if world != null:
		shown = str(world.active_subregion_id).left(2)
	if not ZONES.has(shown):
		shown = "Z1"
	if service.unlocked:
		_unlocked()
	else:
		_password()

func _fresh(title: String) -> HBoxContainer:
	if is_instance_valid(column):
		card.remove_child(column)
		column.queue_free()
	tabs = {}
	buttons = {}
	field = null
	scroll = null
	column = VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	card.add_child(column)
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 8)
	column.add_child(header)
	_tag("Back", "back", header, go_back)
	var words := _label(title, header)
	words.add_theme_font_size_override("font_size", 22)
	words.add_theme_color_override("font_color", STYLE.AMBER)
	words.size_flags_horizontal = SIZE_EXPAND_FILL
	return header

func _label(text: String, parent: Node) -> Label:
	var view := Label.new()
	view.text = text
	view.mouse_filter = MOUSE_FILTER_IGNORE
	parent.add_child(view)
	return view

func _tag(text: String, id: String, parent: Node, action: Callable, main := false) -> Button:
	var view := Button.new()
	view.name = "Do_" + id.validate_node_name()
	view.text = text
	view.theme_type_variation = &"MainTag" if main else &"Tag"
	view.custom_minimum_size = Vector2(104, 48)
	view.pressed.connect(action)
	view.mouse_filter = MOUSE_FILTER_PASS # A swipe that starts on a button still scrolls the list.
	parent.add_child(view)
	buttons[id] = view
	return view

func say(text: String) -> void:
	status.text = text
	status.visible = not text.is_empty()
	_place.call_deferred()

func _status() -> void:
	status = _label("", column)
	status.add_theme_color_override("font_color", STYLE.WARN)
	status.hide()

func _password() -> void:
	_tag("Close", "close", _fresh("Password"), func(): closed.emit())
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	column.add_child(row)
	field = LineEdit.new()
	field.name = "Password"
	field.secret = true
	field.max_length = 12
	field.placeholder_text = "Password"
	field.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_NUMBER
	field.custom_minimum_size.y = 48
	field.size_flags_horizontal = SIZE_EXPAND_FILL
	row.add_child(field)
	field.text_submitted.connect(func(_word): _try())
	_tag("Open", "open", row, _try, true)
	_status()
	_place()
	field.grab_focus.call_deferred()

func _try() -> void:
	if service.unlock(field.text):
		_unlocked()
		return
	field.clear()
	say("That password is not right.")

func _unlocked() -> void:
	if world != null and MODE.CONTENT.ORDER.has(world.active_subregion_id):
		_level(world.active_subregion_id)
	else:
		_levels()

func _levels() -> void:
	level = ""
	var header := _fresh("Developer mode")
	for id: String in ZONES:
		var tab := Button.new()
		tab.text = ZONES[id]
		tab.theme_type_variation = &"PageTab"
		tab.toggle_mode = true
		tab.custom_minimum_size.y = 46
		tab.pressed.connect(_show.bind(id))
		header.add_child(tab)
		tabs[id] = tab
	_tag("Close", "close", header, func(): closed.emit())
	_body()
	_show(shown)

## One level: Start, its steps in the order a player does them, Finish.
func _level(id: String) -> void:
	level = id
	shown = id.left(2)
	_tag("Close", "close", _fresh("%s  %s" % [id.right(1), MODE.REGIONS.definition(id).name]), func(): closed.emit())
	_body()
	var grid := GridContainer.new()
	grid.columns = 2
	grid.size_flags_horizontal = SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 6)
	list.add_child(grid)
	var rows: Array = [["Start of the level", MODE.START]]
	var steps: Array = MODE.STEPS.of(id)
	# Zone 3's names carry their own numbers.
	for i in steps.size():
		rows.append(
			[steps[i].name if id.begins_with("Z3") else "%d  %s" % [i + 1, steps[i].name], MODE.STEP + str(i + 1)]
		)
	rows.append(["Finish the level", MODE.FINISH])
	for row: Array in rows:
		_wide(row[0], id + "_" + row[1], grid, _jump.bind(id, row[1]), row[1] in [MODE.START, MODE.FINISH])
	_place()

## A button as wide as its column, its words at the left.
func _wide(text: String, id: String, parent: Node, action: Callable, main := false) -> void:
	var view := _tag(text, id, parent, action, main)
	view.size_flags_horizontal = SIZE_EXPAND_FILL
	view.alignment = HORIZONTAL_ALIGNMENT_LEFT
	view.clip_text = true

## The part that the list and a level's page share: the scrolling rows and the footer.
func _body() -> void:
	_status()
	scroll = ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = SIZE_EXPAND_FILL
	scroll.scroll_deadzone = 14
	column.add_child(scroll)
	list = VBoxContainer.new()
	list.size_flags_horizontal = SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 4)
	scroll.add_child(list)
	var footer := HBoxContainer.new()
	footer.add_theme_constant_override("separation", 10)
	column.add_child(footer)
	var note := _label(
		"Tests use their own save." if not service.testing() else "Test save in use. Turn off to get your own back.",
		footer
	)
	note.size_flags_horizontal = SIZE_EXPAND_FILL
	note.clip_text = true
	note.add_theme_color_override("font_color", STYLE.MUTED)
	if world != null:
		_tag("Go to next task", "task", footer, _task, true)
	_tag("Turn off", "off", footer, _off)

func _show(id: String) -> void:
	shown = id
	for key: String in tabs:
		tabs[key].set_pressed_no_signal(key == id)
	for child in list.get_children():
		list.remove_child(child)
		child.queue_free()
	scroll.scroll_vertical = 0
	if id == "films":
		for film: String in FILMS:
			_tag("Play", film, _row(FILMS[film]), _play.bind(film))
	else:
		for key: String in MODE.CONTENT.ORDER:
			if key.begins_with(id):
				_wide("%s  %s" % [key.right(1), MODE.REGIONS.definition(key).name], key, list, _level.bind(key))
	_place()

func _row(text: String) -> HBoxContainer:
	var frame := PanelContainer.new()
	frame.add_theme_stylebox_override("panel", STYLE.inset())
	frame.mouse_filter = MOUSE_FILTER_PASS
	list.add_child(frame)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	frame.add_child(row)
	var words := _label(text, row)
	words.size_flags_horizontal = SIZE_EXPAND_FILL
	words.clip_text = true
	return row

func _jump(id: String, how: String) -> void:
	service.jump(id, how) # The scene, and this window with it, goes away behind the loading screen.

func _task() -> void:
	if service.to_task(world):
		closed.emit()
	else:
		say("There is no task to go to now, or your hands are full.")

func _off() -> void:
	var leaves: bool = service.testing()
	service.turn_off()
	if not leaves:
		back.emit()

func _play(id: String) -> void:
	if is_instance_valid(replay):
		return
	replay = REPLAY.new()
	add_child(replay)
	replay.finished.connect(func(): replay.queue_free(); replay = null; card.show())
	if replay.play("replay_story", id, get_node("/root/PlayerSave")):
		card.hide()
	else:
		replay.queue_free()
		replay = null

## The Back button and the phone's Back: from a film or a level's page to the list, from the list to Settings.
func go_back() -> void:
	if is_instance_valid(replay):
		replay.stop()
	elif not level.is_empty():
		_levels()
	else:
		back.emit()

func _place() -> void:
	if not is_instance_valid(card) or not is_inside_tree():
		return
	var area := Rect2(Vector2.ZERO, size)
	if safe.is_valid():
		var given: Rect2 = safe.call()
		if given.has_area():
			area = given
	var writing := is_instance_valid(field)
	card.size = Vector2(minf(620.0 if writing else 960.0, area.size.x), 0.0 if writing else minf(640.0, area.size.y))
	card.position = Vector2(
		area.get_center().x - card.size.x / 2,
		area.position.y + 8 if writing else area.get_center().y - card.size.y / 2
	).round()
