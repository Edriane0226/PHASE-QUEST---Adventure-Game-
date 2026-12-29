class_name BuildingArt
extends Node
## Pixel art for one modular room. Art only: it swaps each piece's texture for its sheet frame and adds the roof extras;
## the pieces, the walls' bodies and the cutaway flags stay as they are. A front wall (camera_facing) shows its outside
## face, a back wall its inside face. Gables, the chimney and its smoke, and the vent hang under roof pieces, so they
## hide with the roof. The door opens as the explorer nears it. Sheets: assets/pixel_v1/buildings
## (tools/art/pixel_v1/build_buildings.lua). ROOMS must match that builder.

const ROOM = preload("res://Scripts/World/Runtime/modular_room.gd")
const PROP_SHEET = preload("res://Scripts/World/Art/prop_sheet.gd")

const DIR := "res://assets/pixel_v1/buildings/"
const PITCH := 10.0
const ROOMS := {
	"snow-workshop": {
		"sheet": "snow_workshop",
		"front": [2, 5],
		"side": [1, 6],
		"chimney": Vector2(2, 2),
		"gable": true
	},
	"dewglass-workroom": {
		"sheet": "dewglass_workroom",
		"front": [1, 4],
		"side": [1],
		"chimney": Vector2(1, 1),
		"gable": true
	},
	"lab-service-room": {
		"sheet": "lab_service_room",
		"front": [2, 5],
		"side": [1, 6],
		"vent": Vector2(5, 2),
		"gable": false
	},
}
const GLOW_MS := 200
const SMOKE_MS := 120
const STEAM_MS := 100
const FAN_MS := 90
const DOOR_MS := 80

## Rooms whose stove a level controls: the chimney smokes only while it is lit (workshop_pipeworks.gd sets it).
static var stoves := {"snow-workshop": false}
static var _sheets := {}
var room: Node2D
var world: Node
var profile: Node
var windows: Array = []
var loops: Array = []
var door: Sprite2D
var door_uv := Vector2.ZERO
var door_state := 0.0
var door_clock := 0.0
var last_update_usec := 0

static func sheet(group: String) -> Dictionary:
	if _sheets.has(group):
		return _sheets[group]
	var found := {}
	var meta_path := DIR + group + ".meta.json"
	if FileAccess.file_exists(meta_path):
		var meta: Variant = JSON.parse_string(FileAccess.get_file_as_string(meta_path))
		var texture: Texture2D = PROP_SHEET._picture(DIR + group + ".png")
		if meta is Dictionary and texture != null:
			var cell := Vector2(meta.cell[0], meta.cell[1])
			found = {"texture": texture, "cell": cell, "pivot": Vector2(meta.pivot[0], meta.pivot[1]),
				"cols": int(texture.get_width() / cell.x), "rows": int(texture.get_height() / cell.y)}
	_sheets[group] = found
	return found

## Shows frame `frame` of `group` with the sheet's pivot at `at` (in the sprite's parent space).
static func show(sprite: Sprite2D, group: String, frame: int, at: Vector2) -> bool:
	var s := sheet(group)
	if s.is_empty():
		return false
	sprite.texture = s.texture
	sprite.hframes = s.cols
	sprite.vframes = s.rows
	sprite.frame = clampi(frame, 0, s.cols * s.rows - 1)
	sprite.centered = false
	sprite.offset = Vector2.ZERO
	sprite.position = at - s.pivot
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	return true

## Connects this object to the parts of the game it works with. Call it once, before use.
func bind(host: Node2D, owner_world: Node) -> void:
	room = host
	world = owner_world
	profile = room.get_node_or_null("/root/PlayerSave")
	var biome: String = room.biome_material
	var n := int(room.size_cubes.x)
	var config: Dictionary = ROOMS.get(room.room_id, {})
	for piece in room.pieces:
		if not is_instance_valid(piece):
			continue
		var art: Sprite2D = piece.get_node_or_null("Visuals/Artwork")
		if art == null:
			continue
		var kind := String(piece.get_meta("module_id", "")).get_slice(".", 1)
		var o: Vector3 = piece.get_meta("offset_cubes", Vector3.ZERO)
		var uv := Vector2(o.x, o.y)
		var outside: bool = piece.get_meta("camera_facing", false)
		var mid := Vector2(.5, 0) if kind.ends_with("_u") else Vector2(0, .5) if kind.ends_with("_v") else Vector2.ZERO
		if kind == "door_v":
			mid = Vector2(0, 1.5)
		var at := -ROOM.project(mid)
		if kind == "floor":
			show(art, biome + "_floor", posmod(int(uv.x) * 3 + int(uv.y) * 5, 8), at)
		elif kind == "roof":
			if config.is_empty() or not show(art, "roof_" + config.sheet, int(uv.x) * n + int(uv.y), at):
				continue
			_roof_extras(piece, art, config, uv, n)
		elif kind == "door_v":
			if show(art, biome + "_door", 0, at):
				door = art
				door_uv = uv
		else:
			var axis := kind.right(1)
			var along := int(uv.x) if axis == "u" else int(uv.y)
			var window: bool = kind.begins_with("window") or (
				outside and along in config.get("front" if axis == "u" else "side", [])
			)
			var side := "out" if outside else "in"
			if window:
				if show(art, "%s_window_%s_%s" % [biome, axis, side], 0, at) and outside:
					windows.append(art)
			else:
				show(art, "%s_wall_%s_%s" % [biome, axis, side], posmod(along, 4), at)

func _roof_extras(piece: Node2D, art: Sprite2D, config: Dictionary, uv: Vector2, n: int) -> void:
	var visuals: Node2D = piece.get_node("Visuals")
	if config.gable and int(uv.x) == n - 1:
		var gable := Sprite2D.new()
		gable.name = "Gable"
		if show(gable, "gable_" + config.sheet, int(uv.y), ROOM.project(Vector2(1, 0))):
			visuals.add_child(gable)
			visuals.move_child(gable, art.get_index())
		else:
			gable.free()
	for key in ["chimney", "vent"]:
		if not config.has(key) or Vector2(int(uv.x), int(uv.y)) != config[key]:
			continue
		var rise := PITCH * minf(uv.y + .5, n - uv.y - .5) if config.gable else 0.0
		var foot := ROOM.project(Vector2(.5, .5)) - Vector2(0, rise)
		var biome: String = room.biome_material
		var stack := Sprite2D.new()
		stack.name = key.capitalize()
		stack.z_index = 1
		var puff := Sprite2D.new()
		puff.name = "Smoke" if key == "chimney" else "Steam"
		puff.z_index = 1
		if key == "chimney":
			show(stack, biome + "_chimney", 0, foot)
			show(puff, biome + "_smoke", 0, foot - Vector2(0, 26))
			loops.append({"sprite": puff, "ms": SMOKE_MS, "frames": 8, "vapour": true})
		else:
			show(stack, "lab_vent", 0, foot)
			show(puff, "lab_steam", 0, foot - Vector2(0, 28))
			loops.append({"sprite": stack, "ms": FAN_MS, "frames": 4, "vapour": false})
			loops.append({"sprite": puff, "ms": STEAM_MS, "frames": 8, "vapour": true})
		visuals.add_child(stack)
		visuals.add_child(puff)

func reduced() -> bool:
	return is_instance_valid(profile) and profile.data.get("extras", {}).get("level1_reduced_effects", false)

func near_door() -> bool:
	if not is_instance_valid(world) or not is_instance_valid(world.get("player")):
		return false
	var player: Node2D = world.player
	if absf(float(player.get("_floor_height")) - room.elevation) > 30:
		return false
	var uv: Vector2 = room.coordinates(player.position)
	var n: float = room.size_cubes.x
	return uv.x > n - 1.5 and uv.x < n + 2.0 and uv.y > door_uv.y - .6 and uv.y < door_uv.y + 3.6

func _process(delta: float) -> void:
	var begin := Time.get_ticks_usec()
	var t := Time.get_ticks_msec()
	var calm := reduced()
	for w in windows:
		if is_instance_valid(w):
			w.frame = 0 if calm else int(t / GLOW_MS) % 4
	for l in loops:
		var s: Sprite2D = l.sprite
		if not is_instance_valid(s):
			continue
		s.visible = not (calm and l.vapour) and (s.name != &"Smoke" or stoves.get(room.room_id, true))
		s.frame = 0 if calm else int(t / l.ms) % l.frames
	if is_instance_valid(door):
		var target := 3.0 if near_door() else 0.0
		if calm:
			door_state = target
		elif door_state != target:
			door_clock += delta * 1000
			while door_clock >= DOOR_MS and door_state != target:
				door_clock -= DOOR_MS
				door_state = move_toward(door_state, target, 1)
		else:
			door_clock = 0
		door.frame = int(door_state)
	last_update_usec = Time.get_ticks_usec() - begin
