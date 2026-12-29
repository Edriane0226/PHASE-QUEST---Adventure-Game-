class_name RoomCutaway
extends Node
## Hides the front walls of the room the explorer is in. It is worked out again from the ground on every frame and
## never saved.

var world: Node2D
var rooms: Array = []
var occupied_id := ""
var _shown: Dictionary = {} # Room -> [occupied, culled] as last applied
var _wall_bounds: Dictionary = {} # Room -> [wall count, Array of Rect2]

## Connects this object to the parts of the game it works with. Call it once, before use.
func bind(host: Node2D) -> void:
	world = host

## Adds a room that can be cut open.
func add_room(room: Node2D) -> void:
	rooms.append(room)
	if room.has_method("dress"):
		room.dress(world)
	recompute()

## Finds the room the explorer is in and opens it; the others close.
func recompute() -> void:
	if not is_instance_valid(world) or not is_instance_valid(world.player):
		return
	rooms = rooms.filter(
		func(room): return is_instance_valid(room) and room.is_inside_tree() and not room.is_queued_for_deletion()
	)
	var selected: Node2D
	# Retain current room across a 1.6px threshold band; no neighboring roof flicker.
	for room in rooms:
		if not is_instance_valid(room) or not room.is_inside_tree() or room.is_queued_for_deletion():
			continue
		if not world.dead and room.subregion_id == world.active_subregion_id \
				and room.contains_ground(world.player.position, world.player._floor_height, room.room_id == occupied_id):
			if selected == null or room.room_id == occupied_id:
				selected = room
	occupied_id = selected.room_id if selected else ""
	var camera: Camera2D = world.player.get_node("Camera2D")
	var half: Vector2 = world.get_viewport_rect().size / camera.zoom * .5
	var view := Rect2(camera.get_screen_center_position() - half, half * 2).grow(180)
	# Present() and set_culled() walk every piece of a room; a room whose occupied and culled states are the same as
	# last frame already shows the result, so it is left alone. Only this node sets the pieces' visibility.
	for room in rooms:
		if not is_instance_valid(room):
			continue
		var culled := not view.intersects(Rect2(room.origin + Vector2(-160, -room.elevation - 60), Vector2(320, 220)))
		var state := [room == selected, culled]
		if _shown.get(room) == state:
			continue
		_shown[room] = state
		room.present(room == selected)
		room.set_culled(culled)

func _bounds_of(room: Node2D) -> Array:
	var cached: Array = _wall_bounds.get(room, [])
	if not cached.is_empty() and cached[0] == room.walls.size():
		return cached[1]
	var list: Array = []
	for polygon: PackedVector2Array in room.walls:
		var box := Rect2(polygon[0], Vector2.ZERO) if not polygon.is_empty() else Rect2()
		for corner in polygon:
			box = box.expand(corner)
		list.append(box.grow(.01))
	_wall_bounds[room] = [room.walls.size(), list]
	return list

## How far along a line one gets before a room's wall, 0 to 1.
func ray_fraction(from: Vector2, to: Vector2) -> float:
	var fraction := 1.0
	var ray_box := Rect2(from, Vector2.ZERO).expand(to)
	for room in rooms:
		if not is_instance_valid(room) or not room.is_inside_tree() or room.is_queued_for_deletion():
			continue
		# A wall whose bounds miss the ray's bounds can neither hold its start nor cross it.
		var bounds: Array = _bounds_of(room)
		for w in room.walls.size():
			var polygon: PackedVector2Array = room.walls[w]
			if not bounds[w].intersects(ray_box, true):
				continue
			if Geometry2D.is_point_in_polygon(from, polygon):
				return 0
			for i in range(polygon.size()):
				var hit: Variant = Geometry2D.segment_intersects_segment(
					from,
					to,
					polygon[i],
					polygon[(i + 1) % polygon.size()]
				)
				if hit != null:
					fraction = minf(fraction, from.distance_to(hit) / maxf(.001, from.distance_to(to)))
	return fraction

func _process(_delta: float) -> void:
	recompute()

func _exit_tree() -> void:
	for room in rooms:
		if is_instance_valid(room):
			room.present(false)
