class_name WorldMapScreen
extends Control
## The full-screen map: lands, levels, the player, beacons, checkpoints and the level to go to next.
## Emits wishes to travel, to close and to go back. The world decides.

const FONT := preload("res://assets/fonts/InterfaceSans.tres")
const SHADER := preload("res://assets/shaders/world/world_map_view.gdshader")
const ICONS := preload("res://Scripts/UI/WorldHUD/map_icons.gd")
const MAP := preload("res://Scripts/World/Navigation/world_map.gd")
const STYLE := preload("res://Scripts/UI/Support/support_style.gd")
const PIXEL := preload("res://Scripts/UI/Theme/pixel_ui.gd")

signal travel_requested(id: String)
signal close_requested
signal pause_requested
const ZONES := ["Melting Gardens", "Sunpetal Vale", "Heat and Particles Laboratory"]
const INK := Color("14141f")
const PAPER := Color("e9e7db")
const PIN := 44.0
const BAR := 48.0
const EDGE := 12.0
const ASK_WIDTH := 380.0
var view: ColorRect
var record: Dictionary = {}
var zone := 0
var status := ""
var pins: Array[Button] = []
var tabs: Array[Button] = []
var close: Button
var back: Button

## The question before a journey, and the level it is about.
var ask: PanelContainer
var asked := ""
var safe := Rect2()
var _ask_text: Label
var _corner := Vector2.ZERO
var _pixel := 1.0

## The size of every word on the map, and one line of the strip that says what the marks mean.
var px: int:
	get:
		return STYLE.TEXT.of(STYLE.TEXT.SMALL)
var key_line: float:
	get:
		return 32.0 * STYLE.TEXT.grow()

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_STOP
	add_to_group("teaching_modal") # Toasts wait for it, as for the other views.
	theme = STYLE.theme_for()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	view = ColorRect.new()
	view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	view.show_behind_parent = true
	var shader := ShaderMaterial.new()
	shader.shader = SHADER
	view.material = shader
	add_child(view)
	for i in ZONES.size():
		var tab := _button(ZONES[i], show_zone.bind(i))
		tab.toggle_mode = true
		tab.theme_type_variation = &"PageTab"
		tab.clip_text = true
		tabs.append(tab)
	close = _button("Close", close_requested.emit)
	back = _button("Pause", pause_requested.emit)
	for button in [close, back]:
		button.theme_type_variation = &"Tag"
	_build_ask()
	resized.connect(layout)

func _button(text: String, pressed: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.pressed.connect(pressed)
	add_child(button)
	return button

func _build_ask() -> void:
	ask = PanelContainer.new()
	ask.name = "Ask"
	ask.add_theme_stylebox_override("panel", STYLE.card())
	ask.z_index = 1
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	ask.add_child(column)
	_ask_text = Label.new()
	_ask_text.custom_minimum_size = Vector2(ASK_WIDTH - 50, 0)
	_ask_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_ask_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(_ask_text)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	column.add_child(row)
	for choice: Array in [["Stay", false], ["Travel", true]]:
		var button := Button.new()
		button.name = choice[0]
		button.text = choice[0]
		button.theme_type_variation = &"MainTag" if choice[1] else &"Tag"
		button.custom_minimum_size = Vector2(0, BAR)
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.pressed.connect(_answer.bind(choice[1]))
		row.add_child(button)
	add_child(ask)
	ask.hide()

func _ask(id: String, place_name: String) -> void:
	asked = id
	_ask_text.text = "Travel to %s?" % place_name
	ask.show()
	layout()

func _answer(travel: bool) -> void:
	var id := asked
	_drop_ask()
	if travel and not id.is_empty():
		travel_requested.emit(id)

func _drop_ask() -> void:
	asked = ""
	ask.hide()

## Shows this screen or picture with the given content.
func present(value: Dictionary, from_pause: bool) -> void:
	record = value
	status = record.travel if not record.travel.is_empty() else "Choose an awake beacon."
	back.visible = from_pause
	zone = 0
	for place: Dictionary in record.places:
		if place.id == record.get("here", ""):
			zone = int(place.id.substr(1, 1)) - 1
	_build_pins()
	layout()

func say(text: String) -> void:
	status = text
	queue_redraw()

func show_zone(index: int) -> void:
	zone = index
	_drop_ask()
	_build_pins()
	layout()

## Land on the map: the levels of one zone, with a margin.
func _bounds() -> Rect2:
	var box := Rect2()
	for place: Dictionary in record.places:
		if int(place.id.substr(1, 1)) - 1 != zone:
			continue
		for point: Vector2 in place.polygon:
			box = Rect2(point, Vector2.ZERO) if not box.has_area() and box.position == Vector2.ZERO else box.expand(point)
	# The land itself, when the map knows it; the borders of the levels run far out over the sea.
	var land := Rect2()
	for place: Dictionary in record.places:
		if int(place.id.substr(1, 1)) - 1 == zone and place.get("box", Rect2()).has_area():
			land = place.box if not land.has_area() else land.merge(place.box)
	return (land if land.has_area() else box).grow(120)

## The map covers the whole screen. Buttons and words stay inside the safe area of a phone.
func layout() -> void:
	if record.is_empty() or size.x < 8:
		return
	safe = Rect2(Vector2.ZERO, size)
	if OS.has_feature("android"):
		var display := DisplayServer.get_display_safe_area()
		var inverse := get_viewport().get_screen_transform().affine_inverse()
		safe = safe.intersection(
			Rect2(
				inverse * Vector2(display.position),
				inverse * Vector2(display.end) - inverse * Vector2(display.position)
			)
		)
	safe = safe.grow(-EDGE)
	var side := 124.0
	close.position = Vector2(safe.end.x - side, safe.position.y)
	close.size = Vector2(side, BAR)
	back.position = safe.position
	back.size = Vector2(side, BAR)
	var room := minf(860.0, safe.size.x - (side + EDGE) * 2.0)
	# Each tab is as wide as its name needs, and the spare room is shared out. The Zone 3 name ("Heat and Particles
	# Laboratory") is much longer than the others.
	var gaps := 8.0 * (tabs.size() - 1)
	var needs: Array[float] = []
	var total := 0.0
	for tab: Button in tabs:
		var need := FONT.get_string_size(tab.text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x + 28.0
		needs.append(need)
		total += need
	var spare := maxf(0.0, room - gaps - total) / tabs.size()
	var x := safe.get_center().x - room * 0.5
	for i in tabs.size():
		var wide := needs[i] + spare if total + gaps <= room else (room - gaps) * needs[i] / total
		tabs[i].position = Vector2(x, safe.position.y)
		tabs[i].size = Vector2(wide, BAR)
		tabs[i].set_pressed_no_signal(i == zone)
		x += wide + 8.0
	var below := _key_lines().size() * key_line + 8.0
	var area := Rect2(safe.position.x, safe.position.y + BAR + 38.0, safe.size.x, safe.size.y - BAR - 38.0 - below)
	var box := _bounds()
	var scale := get_viewport().get_screen_transform().get_scale().x
	# The whole land fits between the bars. Blocks of whole screen pixels keep the drawing even.
	_pixel = minf(area.size.x / box.size.x, area.size.y / box.size.y) * MAP.MAP_UNIT
	view.position = Vector2.ZERO
	view.size = size
	_corner = (box.get_center() - Vector2(0, MAP.TOP)) / MAP.MAP_UNIT - area.get_center() / _pixel
	var shader: ShaderMaterial = view.material
	shader.set_shader_parameter("map", record.map)
	shader.set_shader_parameter("map_size", record.map.get_size())
	shader.set_shader_parameter("levels", record.levels)
	shader.set_shader_parameter("focus", zone)
	shader.set_shader_parameter("origin", _corner)
	shader.set_shader_parameter("span", size / _pixel)
	shader.set_shader_parameter("blocks", (size * scale / maxi(1, roundi(scale))).round())
	for pin in pins:
		pin.size = Vector2.ONE * PIN
		pin.position = spot(pin.get_meta("ground")) - pin.size * 0.5
	# Beside the land, not over it.
	ask.size = Vector2(ASK_WIDTH, 0)
	ask.position = Vector2(safe.end.x - ASK_WIDTH, safe.get_center().y - 60.0)
	queue_redraw()

func spot(ground: Vector2) -> Vector2:
	return ((ground - Vector2(0, MAP.TOP)) / MAP.MAP_UNIT - _corner) * _pixel

func _build_pins() -> void:
	for pin in pins:
		remove_child(pin)
		pin.queue_free()
	pins.clear()
	for mark: Dictionary in record.marks:
		if mark.kind != "waypoint" or int(mark.level.substr(1, 1)) - 1 != zone:
			continue
		var place: Dictionary = record.places.filter(func(row: Dictionary) -> bool: return row.id == mark.level)[0]
		var pin := Button.new()
		pin.flat = true
		pin.set_meta("ground", mark.ground)
		pin.set_meta("level", mark.level)
		pin.disabled = mark.level == record.here or not record.travel.is_empty()
		pin.tooltip_text = "You are here" if mark.level == record.here else (
			record.travel if not record.travel.is_empty() else "Travel to " + place.name
		)
		pin.pressed.connect(_ask.bind(mark.level, place.name))
		add_child(pin)
		pins.append(pin)

func _process(_delta: float) -> void:
	if is_visible_in_tree() and not record.is_empty() and record.get("moving", true):
		queue_redraw()

func _words(text: String, at: Vector2, colour := PAPER) -> void:
	draw_string_outline(FONT, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, 5, INK)
	draw_string(FONT, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, colour)

func _draw() -> void:
	if record.is_empty():
		return
	var pulse: float = Time.get_ticks_msec() / 1000.0 if record.get("moving", true) else 0.0
	# The way to the task lies under every mark.
	var goal: Dictionary = record.get("target", {})
	var way := PackedVector2Array()
	for point: Vector2 in record.get("way", PackedVector2Array()):
		way.append(spot(point))
	ICONS.dots(self, way, 10.0)
	# Checkpoints first, so a beacon is never under one.
	for kinds: Array in [["checkpoint"], ["waypoint", "asleep"]]:
		for mark: Dictionary in record.marks:
			if int(mark.level.substr(1, 1)) - 1 != zone or not mark.kind in kinds:
				continue
			ICONS.stamp(self, mark.kind, spot(mark.ground), 1.0, pulse)
	# A land that is still locked shows its shape and one lock, no level names.
	var land: Array = record.places.filter(
		func(place: Dictionary) -> bool: return int(place.id.substr(1, 1)) - 1 == zone
	)
	if land.all(func(place: Dictionary) -> bool: return place.state == MAP.ZONE_LOCKED):
		ICONS.stamp(self, "lock", spot(_bounds().get_center()), 2.0)
		land = []
	var named: Array[Rect2] = []
	for place: Dictionary in land:
		var at := spot(place.at)
		var label: String = place.name.trim_prefix("The ")
		var wide := FONT.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
		at += _quiet(at, wide, named)
		named.append(_name_box(at, wide))
		if place.state in [MAP.ZONE_LOCKED, MAP.LOCKED]:
			ICONS.stamp(self, "lock", at - Vector2(0, 27), 1.0)
		elif place.done:
			ICONS.stamp(self, "done", at - Vector2(0, 27), 1.0)
		elif place.id == record.get("goal", "") and (goal.is_empty() or goal.level != place.id):
			ICONS.stamp(self, "goal", at - Vector2(0, 29), 1.0)
		_words(label, at - Vector2(wide / 2, 0), Color("ffd95c") if place.id == record.get("here", "") else PAPER)
	var me := spot(record.player)
	if not goal.is_empty() and goal.kind != "beacon":
		ICONS.stamp(self, "goal", spot(goal.at) - Vector2(0, 3 if int(pulse * 2.0) % 2 == 1 else 0), 1.5)
	ICONS.put(self, ICONS.me(float(record.get("heading", 0.0))), me, 1.0)
	var long := FONT.get_string_size(status, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	_words(status, Vector2(safe.get_center().x - long / 2, safe.position.y + BAR + 27.0))
	_legend()

## The room a level's name takes with the mark over it. at: the middle of its base line.
func _name_box(at: Vector2, wide: float) -> Rect2:
	return Rect2(at - Vector2(wide / 2 + 16, 38), Vector2(wide + 32, 50))

## Moves a name off the marks and off the names already written, so nothing is covered.
func _quiet(at: Vector2, wide: float, named: Array[Rect2]) -> Vector2:
	var goal: Dictionary = record.get("target", {})
	var busy: Array = record.marks.filter(
		func(mark: Dictionary) -> bool: return mark.kind in ["waypoint", "asleep"]
	).map(func(mark: Dictionary) -> Vector2: return spot(mark.ground))
	busy.append_array(
		record.marks.filter(
			func(mark: Dictionary) -> bool: return mark.kind == "checkpoint"
		).map(func(mark: Dictionary) -> Vector2: return spot(mark.ground))
	)
	busy.append(spot(record.player))
	if not goal.is_empty():
		busy.append(spot(goal.at))
	for shift: Vector2 in [
		Vector2.ZERO, Vector2(0, 34), Vector2(0, -30), Vector2(0, 56), Vector2(0, -52),
		Vector2(-wide * 0.6, 20), Vector2(wide * 0.6, 20), Vector2(-wide * 0.7, -16), Vector2(wide * 0.7, -16),
		Vector2(-44, 0), Vector2(44, 0), Vector2(0, 78), Vector2(0, -74)
	]:
		var box := _name_box(at + shift, wide)
		if busy.all(func(at_mark: Vector2) -> bool: return not box.has_point(at_mark)) \
				and named.all(func(other: Rect2) -> bool: return not box.intersects(other)):
			return shift
	return Vector2.ZERO

## What the marks mean, in lines that fit the screen. The star says what the next task is.
func _key_lines() -> Array:
	var goal: Dictionary = record.get("target", {})
	var lines: Array = [[]]
	var wide := 14.0
	for row: Array in [
		["waypoint", "Beacon awake"],
		["asleep", "Beacon asleep"],
		["checkpoint", "Checkpoint"],
		["lock", "Locked"],
		["goal", "Next: " + str(goal.text) if not goal.is_empty() else "Go here next"]
	]:
		var need := _key_width(row)
		if wide + need > safe.size.x and not lines[-1].is_empty():
			lines.append([])
			wide = 14.0
		lines[-1].append(row)
		wide += need
	return lines

func _key_width(row: Array) -> float:
	return 48.0 + FONT.get_string_size(row[1], HORIZONTAL_ALIGNMENT_LEFT, -1, px).x

## The strip along the bottom with the lines of _key_lines.
func _legend() -> void:
	var lines := _key_lines()
	var widths: Array = lines.map(
		func(line: Array) -> float: return line.reduce(func(sum: float, row: Array) -> float: return sum + _key_width(row), 14.0)
	)
	var wide: float = widths.max()
	var tall := lines.size() * key_line + 4.0
	var strip := Rect2(safe.get_center().x - wide / 2, safe.end.y - tall, wide, tall)
	PIXEL.nine(self, "kit_canvas", "idle", Rect2((strip.position / 2).round() * 2, (strip.size / 2).round() * 2))
	for i in lines.size():
		var at := Vector2(
			safe.get_center().x - widths[i] / 2 + 24,
			strip.position.y + 2.0 + (i + 0.5) * key_line
		)
		for row: Array in lines[i]:
			ICONS.put(self, ICONS.texture(row[0]), at, 1.0)
			_words(row[1], at + Vector2(16, 7), Color("ffd95c") if row[0] == "goal" else PAPER)
			at.x += _key_width(row)
