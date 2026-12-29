class_name ExplorerSockets
extends RefCounted
## Hand and muzzle sockets of the pixel explorer sheet, read from its meta file. The builder
## (tools/art/pixel_v1/build_explorer.lua) measures them for every frame, in 64x64 cell pixels.
const META := "res://assets/pixel_v1/cast/explorer.meta.json"

# A cell pixel's middle, relative to the centred sprite: pixel x lies at x + 0.5 - 32.
const CENTRE := Vector2(31.5, 31.5)
static var _sockets := {}

static func _all() -> Dictionary:
	if _sockets.is_empty():
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(META))
		if parsed is Dictionary:
			_sockets = parsed.get("sockets", {})
	return _sockets

## The socket of one clip frame, in cell pixels, or null when that frame has none.
## A negative frame means the clip's last frame.
static func find(clip: String, frame: int, kind: String) -> Variant:
	var entry: Dictionary = _all().get(clip, {})
	var points: Array = entry.get(kind, [])
	if points.is_empty():
		return null
	var point: Variant = points[clampi(frame if frame >= 0 else points.size() - 1, 0, points.size() - 1)]
	return null if point == null else Vector2(point[0], point[1])

## A cell pixel in the parent space of the sprite (the player's local space).
static func to_parent(sprite: AnimatedSprite2D, point: Vector2) -> Vector2:
	return sprite.transform * (point - CENTRE + sprite.offset)
