class_name LabRoom
extends Node
## Shows one of the Laboratory's rooms (lab_rooms.gd). The roof is left off, so the inside can be seen from outside.
## While the explorer is inside, the two near walls sink to a kerb. The art is
## tools/art/pixel_v1/build_zone3_rooms.lua. The walls' blockers belong to the level's works. This node only shows;
## nothing about it is saved.

const ROOMS = preload("res://Scripts/World/Zone3/Rooms/lab_rooms.gd")
const PROP = preload("res://Scripts/World/Art/sheet_prop.gd")
const SHEET = preload("res://Scripts/World/Art/prop_sheet.gd")

const ART := "res://assets/pixel_v1/zone_3/"

## The walls are cut into strips this wide, each sorted by its own foot, so the explorer passes in front of them and
## behind them rightly.
const STRIP := 10
const SHADE_STRENGTH := 0.28

## Sorts what lies on the floor after the floor itself, which has the same layer.
const OVER_FLOOR := -200.0

var works: Node
var room: Dictionary
var inside := false
var _near: Array[Node2D] = [] # shown from outside
var _rim: Array[Node2D] = [] # shown from inside

func install(owner_works: Node, plan: Dictionary) -> void:
	works = owner_works
	room = plan
	name = "LabRoom"
	if ResourceLoader.exists(ART + room.name + "_shade.png"):
		var shade := _flat("shade", ROOMS.uv(room.u1 + ROOMS.HALF, room.v1 + ROOMS.HALF))
		shade.modulate.a = SHADE_STRENGTH
	_flat("floor_w", Vector2.ZERO)
	_flat("floor_e", Vector2(room.split, 0))
	_wall("far", [])
	_wall("near", _near)
	_wall("rim", _rim)
	inside = _is_inside()
	_apply()

## Stands a piece of furniture or a door at (u, v) in the room. Layer -1 is for what lies on the floor.
func stand(id: String, sheet: String, u: float, v: float, state := "idle", layer := 0) -> Node2D:
	return PROP.attach(
		works.world.prop_art,
		works._anchor(id, room.at + ROOMS.uv(u, v), works.ground, layer, OVER_FLOOR if layer < 0 else 0.0),
		ART + sheet,
		state
	)

## Hides a thing that hangs on the outside of a near wall while that wall is a kerb.
func hang_outside(anchor: Node2D) -> void:
	_near.append(anchor)
	_apply()

## A part that lies on the ground, under everything that stands.
func _flat(part: String, offset: Vector2) -> Node2D:
	var anchor: Node2D = works._anchor("room_" + part, room.at + offset, works.ground, -1)
	_picture(anchor, part, Rect2())
	return anchor

func _wall(part: String, list: Array) -> void:
	for half: String in ["w", "e"]:
		var sheet: RefCounted = SHEET.read(ART + "%s_%s_%s" % [room.name, part, half])
		if sheet == null:
			continue # a room open on its right side has no near wall there
		var start: int = -int(sheet.pivot.x) if half == "w" else int(room.split)
		var x := start
		while x < start + int(sheet.cell.x):
			var wide := mini(STRIP, start + int(sheet.cell.x) - x)
			var foot := _foot(part, x + wide * 0.5)
			var anchor: Node2D = works._anchor("room_%s_%d" % [part, x - start + (0 if half == "w" else 1000)], room.at, works.ground, 0, -foot)
			var cut := Rect2(x - start, 0, wide, sheet.cell.y)
			_picture(anchor, "%s_%s" % [part, half], cut, Vector2(x, -sheet.pivot.y))
			list.append(anchor)
			x += wide

## Where the wall drawn in the column x meets the ground, down the screen from the pivot.
func _foot(part: String, x: float) -> float:
	if part == "far":
		return -x * 0.5 + room.u0 if x < room.u0 - room.v0 else x * 0.5 + room.v0
	return x * 0.5 + room.v1 if x < room.u1 - room.v1 else -x * 0.5 + room.u1

func _picture(anchor: Node2D, part: String, cut: Rect2, at := Vector2.INF) -> void:
	var sheet: RefCounted = SHEET.read(ART + room.name + "_" + part)
	var sprite := Sprite2D.new()
	sprite.name = "Artwork"
	sprite.texture = sheet.texture
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sprite.centered = false
	sprite.region_enabled = true
	sprite.region_rect = cut if cut.has_area() else Rect2(Vector2.ZERO, sheet.cell)
	sprite.position = at if at.is_finite() else -sheet.pivot
	anchor.visuals.add_child(sprite)

func _is_inside() -> bool:
	var player: Node2D = works.world.get("player")
	return is_instance_valid(player) and absf(float(player.get("_floor_height")) - works.ground) < 30.0 \
			and ROOMS.holds(room, player.position, 6.0 if inside else 0.0)

func _apply() -> void:
	for node in _near:
		node.visible = not inside
	for node in _rim:
		node.visible = inside

func _process(_delta: float) -> void:
	if works == null or not is_instance_valid(works.world):
		return
	var now := _is_inside()
	if now != inside:
		inside = now
		_apply()
