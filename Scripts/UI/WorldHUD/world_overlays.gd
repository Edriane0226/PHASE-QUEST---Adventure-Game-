class_name WorldOverlays
extends Control
## Full-screen moments over the world, in the title menu's style: words straight on the scene, no card.
## Pause (PAUSED, then Continue, Settings, Save & Exit), the death screen after a fall, and the arrival title of a
## level (its name and story goal, which dissolve away). Presentation only: choices are signals, nothing is saved here.

const ACTION = preload("res://Scripts/UI/Title/title_action.gd")
const TEXT_SIZE := preload("res://Scripts/UI/Theme/text_size.gd")
const FONT = preload("res://assets/fonts/InterfaceSans.tres")
const DISSOLVE = preload("res://assets/shaders/ui/dissolve_text.gdshader")

signal pause_chosen(id: String)

## Level names and story goals.
const ARRIVALS := {
	"Z1L1": ["The Melting Garden", "Open the garden gate"],
	"Z1L2": ["The Frozen Mill", "Wake the mill wheel"],
	"Z1L3": ["Stillwater Crossing", "Build a way across"],
	"Z1L4": ["The Two-State Canal", "Give the village water and a path"],
	"Z1L5": ["The Snowbound Workshop", "Stop the water and mend the tap"],
	"Z1L6": ["The Frozen Dock", "Launch Finn's boat"],
	"Z2L1": ["The Sunlit Landing", "Wake the keeper"],
	"Z2L2": ["The Drying Orchard", "Open the harvest gate"],
	"Z2L3": ["The Dewglass Greenhouse", "Water the greenhouse"],
	"Z2L4": ["The Returning Stream", "Bring the stream back"],
	"Z2L5": ["The Steamworks Garden", "Find the engine plan"],
	"Z2L6": ["The Skybridge Engine", "Make it rain"],
	"Z3L1": ["The Particle Lab", "Melt the ice, keep the floor dry"],
	"Z3L2": ["The Heat Ledger", "Sort every change by its heat"],
	"Z3L3": ["The Diagram Door", "Guide the light all the way round"],
	"Z3L4": ["The Reversible Circuit", "Lay the pipe, and free Finn"],
	"Z3L5": ["The Four-Change Observatory", "Clear the dome and the mirror"],
	"Z3L6": ["The Phaseworks Core", "Restart the circle"]
}
const ARRIVE_IN := 0.9
const ARRIVE_HOLD := 3.0
const ARRIVE_OUT := 1.4
var world: Node
var pause_layer: Control
var pause_heading: Label
var pause_menu: VBoxContainer
var pause_buttons: Dictionary = {}
var death_layer: Control
var death_heading: Label
var death_line: Label
var death_count: Label
var death_skip: Label
var arrival: VBoxContainer
var arrival_name: Label
var arrival_goal: Label
var _dissolve: ShaderMaterial
var _arrival_time := -1.0
var _arrived_id := ""
var _death_tween: Tween

## Overlay text and shade in the interface blues (pixel_ui.gd): light text, darkest-blue outline and shade.
const TEXT := Color("dcefff")
const OUTLINE := Color("08183f")

# ---------------------------------------------------------------- death

## After a fall: YOU DIED first, then a countdown from 15 to the checkpoint. After 3 seconds "Tap to skip" appears and
## any tap, click or key ends it early. `done` runs once, when the screen is gone.
const DEATH_SECONDS := 15.0
const SKIP_AFTER := 3.0
var _death_time := -1.0
var _death_done: Callable

## The opening film goes before the arrival title: held, the title hides and starts again from the beginning after it.
var _held_arrival := false

static func shade(alpha_centre: float, alpha_edge: float, tint := Color(.02, .06, .17)) -> TextureRect:
	# The title menu's radial shade: the scene stays visible, darker at the edges.
	var view := TextureRect.new()
	view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var gradient := Gradient.new()
	gradient.colors = PackedColorArray([Color(tint, alpha_centre), Color(tint, alpha_edge)])
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.width = 256
	texture.height = 256
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(.5, .5)
	texture.fill_to = Vector2(1.05, 1.05)
	view.texture = texture
	view.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	view.stretch_mode = TextureRect.STRETCH_SCALE
	return view

static func words(text: String, size_px: int, colour := TEXT, outline := 3) -> Label:
	var view := Label.new()
	view.text = text
	view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	view.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	view.add_theme_font_override("font", FONT)
	TEXT_SIZE.apply(view, size_px)
	view.add_theme_color_override("font_color", colour)
	view.add_theme_color_override("font_outline_color", OUTLINE)
	view.add_theme_constant_override("outline_size", outline)
	return view

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	# Smooth text; the project's nearest filter breaks text up under 1280x720.
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	# Pause.
	pause_layer = Control.new()
	pause_layer.name = "Pause"
	pause_layer.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(pause_layer)
	pause_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var pause_shade := shade(.42, .78)
	pause_layer.add_child(pause_shade)
	pause_shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	pause_heading = words("PAUSED", 52, TEXT, 4)
	pause_layer.add_child(pause_heading)
	pause_menu = VBoxContainer.new()
	pause_menu.add_theme_constant_override("separation", 0)
	pause_layer.add_child(pause_menu)
	for id in ["continue", "settings", "save_exit"]:
		var button := ACTION.new()
		button.name = id.capitalize()
		button.text = {"continue": "Continue", "settings": "Settings", "save_exit": "Save & Exit"}[id]
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pause_menu.add_child(button)
		pause_buttons[id] = button
		button.pressed.connect(func(): if pause_layer.visible: pause_chosen.emit(id))
	pause_layer.hide()
	# Death.
	death_layer = Control.new()
	death_layer.name = "Death"
	death_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(death_layer)
	death_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var death_shade := shade(.35, .85, Color(.09, .03, .04))
	death_layer.add_child(death_shade)
	death_shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	death_heading = words("YOU DIED", 56, Color("ffb8c6"), 4)
	death_layer.add_child(death_heading)
	death_line = words("Back to the last checkpoint.", TEXT_SIZE.BODY, TEXT, 2)
	death_layer.add_child(death_line)
	death_count = words("", 30, TEXT, 3)
	death_layer.add_child(death_count)
	death_skip = words("Tap to skip", TEXT_SIZE.SMALL, Color("fff0a3"), 2)
	death_layer.add_child(death_skip)
	death_skip.hide()
	death_layer.hide()
	# Arrival title.
	_dissolve = ShaderMaterial.new()
	_dissolve.shader = DISSOLVE
	var noise := NoiseTexture2D.new()
	noise.width = 128
	noise.height = 128
	noise.seamless = true
	noise.noise = FastNoiseLite.new()
	noise.noise.frequency = 0.06
	_dissolve.set_shader_parameter("noise", noise)
	_dissolve.set_shader_parameter("progress", 1.0)
	arrival = VBoxContainer.new()
	arrival.name = "Arrival"
	arrival.mouse_filter = Control.MOUSE_FILTER_IGNORE
	arrival.add_theme_constant_override("separation", 2)
	add_child(arrival)
	arrival_name = words("", 34, TEXT, 4)
	arrival_goal = words("", TEXT_SIZE.BODY, Color("fff0a3"), 5)
	for view in [arrival_name, arrival_goal]:
		view.material = _dissolve
		arrival.add_child(view)
	arrival.hide()
	resized.connect(reflow)
	reflow()

## Connects this object to the parts of the game it works with. Call it once, before use.
func bind(host: Node) -> void:
	world = host

func reduced() -> bool:
	return is_instance_valid(world) \
			and world.get_node("/root/PlayerSave").data.get("extras", {}).get("level1_reduced_effects", false)

func reflow() -> void:
	var area := Rect2(Vector2.ZERO, size).grow(-8)
	if area.size.x <= 0:
		return
	var compact := area.size.y < 440
	var height := 44 if compact else 56
	TEXT_SIZE.apply(pause_heading, 38 if compact else 52)
	pause_heading.position = Vector2(area.position.x, area.position.y + area.size.y * .22)
	pause_heading.size = Vector2(area.size.x, 70)
	pause_menu.size = Vector2(minf(296, area.size.x * .62), 3 * height)
	pause_menu.position = Vector2(area.get_center().x - pause_menu.size.x / 2, area.position.y + area.size.y * .42)
	for button in pause_buttons.values():
		button.custom_minimum_size.y = height
		TEXT_SIZE.apply(button, TEXT_SIZE.BODY)
	TEXT_SIZE.apply(death_heading, 40 if compact else 56)
	death_heading.position = Vector2(area.position.x, area.get_center().y - 60)
	death_heading.size = Vector2(area.size.x, 72)
	death_line.position = Vector2(area.position.x, area.get_center().y + 14)
	death_line.size = Vector2(area.size.x, 36)
	death_count.position = Vector2(area.position.x, area.get_center().y + (56 if compact else 64))
	death_count.size = Vector2(area.size.x, 40)
	death_skip.position = Vector2(area.position.x, area.end.y - (44 if compact else 64))
	death_skip.size = Vector2(area.size.x, 30)
	TEXT_SIZE.apply(arrival_name, 26 if compact else 34)
	TEXT_SIZE.apply(arrival_goal, TEXT_SIZE.BODY)
	arrival.size = Vector2(area.size.x * .7, 0)
	arrival.position = Vector2(area.get_center().x - arrival.size.x / 2, area.position.y + (56.0 if compact else 72.0 + 26.0 * TEXT_SIZE.grow()))

# ---------------------------------------------------------------- pause

func show_pause() -> void:
	# A level name that is still on the screen would stand in the way. It comes back when play goes on.
	hold_arrival()
	pause_layer.show()
	reflow()
	pause_buttons["continue"].grab_focus()

func hide_pause() -> void:
	pause_layer.hide()

func show_death(reason := "", done := Callable()) -> void:
	if is_instance_valid(_death_tween):
		_death_tween.kill()
	_death_done = done
	_death_time = 0.0
	death_line.text = reason if not reason.is_empty() else "Back to the last checkpoint."
	death_count.text = ""
	death_skip.hide()
	death_layer.mouse_filter = Control.MOUSE_FILTER_STOP
	death_layer.show()
	death_layer.modulate.a = 0.0
	reflow()
	_death_tween = create_tween()
	_death_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_death_tween.tween_property(death_layer, "modulate:a", 1.0, 0.35 if not reduced() else 0.05)

func _end_death() -> void:
	if _death_time < 0:
		return
	_death_time = -1.0
	death_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if is_instance_valid(_death_tween):
		_death_tween.kill()
	_death_tween = create_tween()
	_death_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_death_tween.tween_property(death_layer, "modulate:a", 0.0, 0.4 if not reduced() else 0.05)
	_death_tween.tween_callback(death_layer.hide)
	var done := _death_done
	_death_done = Callable()
	if done.is_valid():
		done.call()

func _input(event: InputEvent) -> void:
	if _death_time < SKIP_AFTER:
		return
	if (event is InputEventKey or event is InputEventMouseButton or event is InputEventScreenTouch or event is InputEventJoypadButton) \
			and event.is_pressed() and not event.is_echo():
		get_viewport().set_input_as_handled()
		_end_death()

# ---------------------------------------------------------------- arrival

## Entering a level shows its name and story goal at the top. Once per level per session.
func arrive(id: String) -> void:
	if not ARRIVALS.has(id) or id == _arrived_id:
		return
	_arrived_id = id
	arrival_name.text = ARRIVALS[id][0]
	arrival_goal.text = ARRIVALS[id][1]
	arrival.show()
	reflow()
	_arrival_time = 0.0
	_set_arrival(0.0)

func hold_arrival() -> void:
	if _arrival_time < 0:
		return
	_held_arrival = true
	_arrival_time = -1.0
	arrival.hide()

func resume_arrival() -> void:
	if not _held_arrival:
		return
	_held_arrival = false
	arrival.show()
	reflow()
	_arrival_time = 0.0
	_set_arrival(0.0)

func _set_arrival(shown: float) -> void:
	# shown 0 is gone, 1 is whole. Reduced Effects fades instead of dissolving.
	if reduced():
		_dissolve.set_shader_parameter("progress", 0.0)
		arrival.modulate.a = shown
	else:
		arrival.modulate.a = 1.0
		_dissolve.set_shader_parameter("progress", 1.0 - shown)

func _process(delta: float) -> void:
	if _death_time >= 0:
		_death_time += delta
		death_count.text = "%d" % ceili(maxf(0.0, DEATH_SECONDS - _death_time))
		if _death_time >= SKIP_AFTER and not death_skip.visible:
			death_skip.show()
			death_skip.modulate.a = 0.0
			var fade := create_tween()
			fade.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
			fade.tween_property(death_skip, "modulate:a", 1.0, 0.4)
		# After its fade-in, the skip hint breathes gently (still with Reduced Effects).
		if death_skip.visible and _death_time > SKIP_AFTER + 0.5 and not reduced():
			death_skip.modulate.a = .7 + .3 * sin(_death_time * 3.0)
		if _death_time >= DEATH_SECONDS:
			_end_death()
	if _arrival_time < 0:
		return
	if get_tree().paused:
		return
	_arrival_time += delta
	var t := _arrival_time
	if t < ARRIVE_IN:
		_set_arrival(t / ARRIVE_IN)
	elif t < ARRIVE_IN + ARRIVE_HOLD:
		_set_arrival(1.0)
	elif t < ARRIVE_IN + ARRIVE_HOLD + ARRIVE_OUT:
		_set_arrival(1.0 - (t - ARRIVE_IN - ARRIVE_HOLD) / ARRIVE_OUT)
	else:
		_arrival_time = -1.0
		arrival.hide()
