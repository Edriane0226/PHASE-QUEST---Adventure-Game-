extends Control
## Draws level states, marks and the player around the centre. No travel or unlock authority here.
const FONT := preload("res://assets/fonts/InterfaceSans.tres")
const MARKER := preload("res://assets/ui/hud/r3_v1/player_marker.svg")
const SHADER := preload("res://assets/shaders/world/world_map_view.gdshader")
const ICONS := preload("res://Scripts/UI/WorldHUD/map_icons.gd")
const MAP := preload("res://Scripts/World/Navigation/world_map.gd")
const PIXEL := preload("res://Scripts/UI/pixel_ui.gd")
## World units from the centre to the rim.
const RADIUS := 720.0
var map_view: ColorRect
var record: Dictionary = {}
var visible_markers := 0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	map_view = ColorRect.new()
	map_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var shader := ShaderMaterial.new()
	shader.shader = SHADER
	shader.set_shader_parameter("round_mask",true)
	map_view.material = shader
	map_view.hide()
	add_child(map_view)
	map_view.show_behind_parent = true
	resized.connect(_layout)
	_layout()

func _layout() -> void:
	if not is_instance_valid(map_view): return
	map_view.position = Vector2.ONE*7
	map_view.size = size-Vector2.ONE*14
	queue_redraw()

func present(value: Dictionary) -> void:
	record = value.duplicate()
	map_view.visible = value.get("map") is Texture2D
	if map_view.visible:
		# The map is drawn in blocks of a whole number of screen pixels at every screen size.
		var scale := get_viewport().get_screen_transform().get_scale().x
		var block := maxi(1,roundi(scale*2.0))
		var blocks := (map_view.size*scale/block).round()
		var span := Vector2.ONE*RADIUS*2.0/MAP.MAP_UNIT
		var shader: ShaderMaterial = map_view.material
		shader.set_shader_parameter("blocks",blocks)
		shader.set_shader_parameter("map",value.map)
		shader.set_shader_parameter("map_size",value.map.get_size())
		shader.set_shader_parameter("levels",value.levels)
		shader.set_shader_parameter("span",span)
		shader.set_shader_parameter("origin",(((value.center-Vector2(0,MAP.TOP))/MAP.MAP_UNIT-span*0.5)/(span/blocks)).round()*(span/blocks))
	queue_redraw()

func _draw() -> void:
	var center := size/2
	var radius := size.x/2-4
	if not is_instance_valid(map_view) or not map_view.visible:
		draw_circle(center,radius,PIXEL.R[1])
		var caption := "Uncharted"
		draw_string(FONT,center+Vector2(-FONT.get_string_size(caption,HORIZONTAL_ALIGNMENT_LEFT,-1,12).x/2,18),caption,HORIZONTAL_ALIGNMENT_LEFT,-1,12,PIXEL.TEXT)
	# PX-15: the pixel ring (outline, a lit band, an inner outline) at 2x.
	PIXEL.frame(self,"ui_minimap","idle",Rect2(Vector2.ZERO,size))
	draw_string_outline(FONT,Vector2(center.x-5,19),"N",HORIZONTAL_ALIGNMENT_LEFT,-1,13,4,PIXEL.INK)
	draw_string(FONT,Vector2(center.x-5,19),"N",HORIZONTAL_ALIGNMENT_LEFT,-1,13,PIXEL.TEXT)
	visible_markers = 0
	for mark: Dictionary in record.get("marks",[]):
		var p: Vector2 = (mark.ground-record.center)/RADIUS
		if p.length() > 0.84:
			# A sleeping beacon is the one thing that shows its direction from the rim.
			if mark.kind != "asleep": continue
			p = p.normalized()*0.84
		visible_markers += 1
		ICONS.stamp(self,mark.kind,center+p*(size.x/2-7),1.0,record.get("pulse",0.0))
	draw_set_transform(center,float(record.get("heading",0.0)),Vector2.ONE)
	draw_texture_rect(MARKER,Rect2(-9,-9,18,18),false)
	draw_set_transform(Vector2.ZERO)
