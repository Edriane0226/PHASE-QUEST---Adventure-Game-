class_name HUDMinimap
extends Control
## Draws the minimap: level states, marks, and the player in the middle. It cannot unlock or travel.

const FONT := preload("res://assets/fonts/InterfaceSans.tres")
const TEXT_SIZE := preload("res://Scripts/UI/Theme/text_size.gd")
const SHADER := preload("res://assets/shaders/world/world_map_view.gdshader")
const ICONS := preload("res://Scripts/UI/WorldHUD/map_icons.gd")
const MAP := preload("res://Scripts/World/Navigation/world_map.gd")
const PIXEL := preload("res://Scripts/UI/Theme/pixel_ui.gd")

## World units from the centre to the rim.
const RADIUS := 720.0

## Marks stay inside this share of the glass.
const RIM := 0.84
var map_view: ColorRect
var record: Dictionary = {}
var visible_markers := 0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST # the HUD smooths its text; the marks are pixel art
	map_view = ColorRect.new()
	map_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var shader := ShaderMaterial.new()
	shader.shader = SHADER
	shader.set_shader_parameter("round_mask", true)
	map_view.material = shader
	map_view.hide()
	add_child(map_view)
	map_view.show_behind_parent = true
	resized.connect(_layout)
	_layout()

func _layout() -> void:
	if not is_instance_valid(map_view):
		return
	map_view.position = Vector2.ONE * 7
	map_view.size = size - Vector2.ONE * 14
	queue_redraw()

## Shows this screen or picture with the given content.
func present(value: Dictionary) -> void:
	record = value.duplicate()
	map_view.visible = value.get("map") is Texture2D
	if map_view.visible:
		# The map is drawn in blocks of a whole number of screen pixels at every screen size.
		var scale := get_viewport().get_screen_transform().get_scale().x
		var block := maxi(1, roundi(scale * 2.0))
		var blocks := (map_view.size * scale / block).round()
		var span := Vector2.ONE * RADIUS * 2.0 / MAP.MAP_UNIT
		var shader: ShaderMaterial = map_view.material
		shader.set_shader_parameter("blocks", blocks)
		shader.set_shader_parameter("map", value.map)
		shader.set_shader_parameter("map_size", value.map.get_size())
		shader.set_shader_parameter("levels", value.levels)
		shader.set_shader_parameter("span", span)
		shader.set_shader_parameter(
			"origin",
			(
				((value.center - Vector2(0, MAP.TOP)) / MAP.MAP_UNIT - span * 0.5) / (span / blocks)
			).round() * (span / blocks)
		)
	queue_redraw()

func _draw() -> void:
	var center := size / 2
	var radius := size.x / 2 - 4
	if not is_instance_valid(map_view) or not map_view.visible:
		draw_circle(center, radius - 6, PIXEL.CREAM)
		var caption := "Uncharted"
		draw_string(
			FONT,
			center + Vector2(-FONT.get_string_size(caption, HORIZONTAL_ALIGNMENT_LEFT, -1, TEXT_SIZE.of(TEXT_SIZE.SMALL)).x / 2, 30),
			caption,
			HORIZONTAL_ALIGNMENT_LEFT,
			-1,
			TEXT_SIZE.of(TEXT_SIZE.SMALL),
			PIXEL.SEPIA
		)
	# A brass compass at 2x. Its red point is north.
	PIXEL.frame(self, "kit_compass_%d" % PIXEL.sized("kit_compass", size.x), "idle", Rect2(Vector2.ZERO, size))
	visible_markers = 0
	var reach := size.x / 2 - 7
	# The explorer, the task and the beacons are drawn at twice the size of the other marks.
	var unit := 1.0 if size.x > 130 else 0.75
	var goal: Dictionary = record.get("target", {})
	# The way to the task, as far as the rim.
	var line := PackedVector2Array()
	for point: Vector2 in record.get("way", PackedVector2Array()):
		var p: Vector2 = (point - record.center) / RADIUS
		if p.length() > RIM:
			break
		# under the explorer's own mark
		if p.length() < 0.12:
			continue
		line.append(center + p * reach)
	ICONS.dots(self, line, maxf(7.0, size.x * 0.055), unit * 0.75)
	for mark: Dictionary in record.get("marks", []):
		var p: Vector2 = (mark.ground - record.center) / RADIUS
		if p.length() > RIM \
				or (not goal.is_empty() and mark.ground.distance_to(goal.at) < 60.0 and mark.kind != "asleep"):
			continue
		visible_markers += 1
		ICONS.stamp(
			self,
			mark.kind,
			center + p * reach,
			unit if mark.kind in ["waypoint", "asleep"] else unit * 0.5,
			record.get("pulse", 0.0)
		)
	ICONS.put(self, ICONS.me(float(record.get("heading", 0.0))), center, unit)
	if goal.is_empty():
		return
	# The task never leaves the small map: out of range, its star waits on the rim, on the side the way leaves by.
	var spot: Vector2 = (goal.at - record.center) / RADIUS
	var beat := Vector2(0, -2) if int(record.get("pulse", 0.0) * 2.0) % 2 == 1 else Vector2.ZERO
	if spot.length() > RIM:
		var leaves: Vector2 = (line[-1] - center) if line.size() > 1 else spot
		if leaves.length() < reach * 0.5:
			leaves = spot
		spot = leaves.normalized() * RIM
	elif goal.kind == "beacon":
		return
	visible_markers += 1
	ICONS.stamp(self, "goal", center + spot * reach + beat, unit)
