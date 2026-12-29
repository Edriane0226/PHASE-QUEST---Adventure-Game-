class_name CarriedPixel
extends Node2D
## A carried thing drawn from its pixel sheet's "carry" clip, at one art pixel per world unit, held overhead. It covers
## the carried Sprite2D, whose texture stays the asset ID (as with prop_actor.gd). This node's origin is the grip: the
## middle of the thing's bottom edge, which stands on the explorer's hands. A thing without a pixel sheet, or whose
## sheet has no "carry" clip, keeps its old picture.

const SHEET := preload("res://Scripts/World/Art/prop_sheet.gd")

## Bottom-centre grip of a sheet's carry frame, by sheet and frame.
static var _grips: Dictionary = {}
var sheet: RefCounted
var frame := -1

## Covers a carried sprite with its pixel art. Returns null when the sprite has none, so the caller keeps the old fit.
static func cover(visual: Sprite2D) -> Node2D:
	var art: RefCounted = visual.get_meta("pixel_sheet") if visual.has_meta("pixel_sheet") else SHEET.for_texture(visual.texture)
	if art == null or not art.clips.has("carry"):
		return null
	var actor: Node2D = (load("res://Scripts/World/Art/carried_pixel.gd") as GDScript).new()
	actor.name = "CarriedPixelArt"
	actor.sheet = art
	actor.frame = int(art.clips.carry.frames[0])
	actor.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	visual.add_child(actor)
	# The pixel art keeps whole units: no fitting scale, no old offset; the old picture is hidden, not removed.
	visual.scale = Vector2.ONE
	visual.offset = Vector2.ZERO
	visual.self_modulate.a = 0.0
	visual.set_meta("carry_grip", Vector2.ZERO)
	return actor

## The grip inside the cell, in art pixels. Half-pixel offsets put the art on whole pixels when the grip stands on a
## hand socket, which is the centre of a hand pixel.
func grip() -> Vector2:
	var key := "%d:%d" % [sheet.get_instance_id(), frame]
	if not _grips.has(key):
		var rect: Rect2 = sheet.rects[frame]
		var image: Image = sheet.texture.get_image()
		if image.is_compressed():
			image.decompress()
		var cell: Image = image.get_region(Rect2i(rect))
		var used: Rect2i = cell.get_used_rect()
		if used.size.x <= 0:
			_grips[key] = sheet.pivot
			return _grips[key]
		# Things are drawn in isometric view: the lowest pixel is often a front corner, off the middle. The hands hold
		# the underside in the middle, so the grip is the lowest pixel of the four middle columns.
		var middle := int(used.position.x + used.size.x / 2)
		var bottom := -1
		for x in range(middle - 2, middle + 2):
			for y in range(used.end.y - 1, used.position.y - 1, -1):
				if cell.get_pixel(x, y).a > 0.0:
					bottom = maxi(bottom, y)
					break
		if bottom < 0:
			bottom = used.end.y - 1
		_grips[key] = Vector2(middle + 0.5, bottom + 1.5)
	return _grips[key]

func _draw() -> void:
	if sheet == null or frame < 0:
		return
	var rect: Rect2 = sheet.rects[frame]
	draw_texture_rect_region(sheet.texture, Rect2(-grip(), rect.size), rect)
