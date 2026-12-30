class_name Footprints
extends Node2D
## The explorer leaves footprints that fade. In snow (Zone 1) they are blue-grey dents, in the Vale (Zone 2) trodden
## marks, on the Laboratory's frosted paving (Zone 3) faint slate marks. Each print is a small boot shape in three hard
## pixel rows, a little to the left or right of the walking line, one every STEP world units. Presentation only. None
## while jumping, in water, indoors, or with Reduced Effects.
const ROOMS = preload("res://Scripts/World/Zone3/Rooms/lab_rooms.gd")

const STEP := 12.0 # world units walked between prints
const LIFE := 8.0 # seconds a print lasts; it fades over the last FADE seconds
const FADE := 3.0
const MAX_PRINTS := 60
const REDUCED_EFFECTS := "level1_reduced_effects"

## Per zone: the print's colour and its strength when new.
const LOOK := {
	"Z1": [Color(0.30, 0.38, 0.58), 0.6],
	"Z2": [Color(0.30, 0.20, 0.10), 0.4],
	"Z3": [Color(0.28, 0.36, 0.44), 0.4]
}
var world: Node
var profile: Node
var prints: Array = [] # {"at", "age", "zone"}
var _walked := 0.0
var _last := Vector2.INF
var _left := false
var _clock := 0.0

## Connects this object to the parts of the game it works with. Call it once, before use.
func bind(host: Node) -> void:
	world = host
	profile = host.get_node("/root/PlayerSave")
	name = "Footprints"
	top_level = true
	z_as_relative = false
	z_index = -45 # over the ground and the lamps' pools (-50); under every prop and person
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

func _feet() -> Vector2:
	var player: Node2D = world.get("player")
	var shadow: Node2D = player.get_node_or_null("GroundShadow") as Node2D
	return (shadow.global_position if shadow != null else player.global_position).round()

func _can_print(zone: String, at: Vector2) -> bool:
	var player: Node2D = world.get("player")
	if player == null or not LOOK.has(zone):
		return false
	if profile.data.get("extras", {}).get(REDUCED_EFFECTS, false):
		return false
	if player.get("jump_elapsed") != null and player.jump_elapsed >= 0:
		return false
	var light: Node = world.get("light_pass")
	if light != null and light.indoors:
		return false
	if ROOMS.inside(str(world.get("active_subregion_id")), player.position, 4.0):
		return false
	return not world.geometry.height_record(player.position).is_empty()

func _process(delta: float) -> void:
	if not is_instance_valid(world) or world.get("player") == null:
		return
	if get_tree().paused:
		return
	var changed := false
	for p: Dictionary in prints:
		p.age += delta
	var before := prints.size()
	prints = prints.filter(func(p: Dictionary) -> bool: return p.age < LIFE)
	changed = prints.size() != before
	_clock += delta
	# the fade, in four steps a second
	if _clock >= 0.25:
		_clock = 0.0
		changed = true
	var at := _feet()
	if _last != Vector2.INF:
		var moved := at.distance_to(_last)
		# a jump in place (travel, restore): no trail across it
		if moved > 40.0:
			_walked = 0.0
		else:
			_walked += moved
	var zone := str(world.get("active_subregion_id")).substr(0, 2)
	if _walked >= STEP:
		_walked = 0.0
		if _can_print(zone, at):
			var heading := (at - _last).normalized() if at != _last else Vector2.RIGHT
			var side := Vector2(-heading.y, heading.x * 0.5) * (2.0 if _left else -2.0)
			_left = not _left
			prints.append({"at": (at + side).round(), "age": 0.0, "zone": zone})
			if prints.size() > MAX_PRINTS:
				prints.pop_front()
			changed = true
	_last = at
	if changed:
		queue_redraw()

func _draw() -> void:
	for p: Dictionary in prints:
		var look: Array = LOOK[p.zone]
		var fade := clampf((LIFE - p.age) / FADE, 0.0, 1.0)
		# Whole steps of strength, so the fade is stepped like the rest of the light.
		var strength: float = look[1] * ceilf(fade * 3.0) / 3.0
		if strength <= 0.0:
			continue
		var colour: Color = look[0]
		colour.a = strength
		draw_rect(Rect2(p.at + Vector2(-1, -1), Vector2(2, 1)), colour)
		draw_rect(Rect2(p.at + Vector2(-2, 0), Vector2(4, 1)), colour)
		draw_rect(Rect2(p.at + Vector2(-1, 1), Vector2(3, 1)), colour)
