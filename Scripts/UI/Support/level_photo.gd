class_name LevelPhoto
extends Control
## A photo of a level, as a print with a white edge, held by a strip of tape. The pictures are taken from the live game
## by tools/ui/journal_photos.gd (assets/ui/journal/<level>.png, 240x150) and shown at 2x, like the world. A level not
## finished yet has an empty dashed frame. A finished one can wear its stamp.

const PIXEL := preload("res://Scripts/UI/Theme/pixel_ui.gd")
const SHEET := preload("res://Scripts/World/Art/prop_sheet.gd")
const FONT := preload("res://assets/fonts/InterfaceSans.tres")
const TEXT := preload("res://Scripts/UI/Theme/text_size.gd")

const FOLDER := "res://assets/ui/journal/"
const EDGE := 8.0
const TAPE := 10.0
var picture: Texture2D
var part := Rect2()
var stamped := false

## region: "" leaves the frame empty. art: the part of the picture shown, in art pixels, from its middle.
func setup(region: String, art := Vector2(240, 150), stamp := false) -> Control:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	picture = null if region.is_empty() else SHEET._picture(FOLDER + region + ".png")
	stamped = stamp and picture != null
	part = Rect2((Vector2(240, 150) - art) / 2, art)
	custom_minimum_size = art * 2 + Vector2(EDGE, EDGE) * 2 + Vector2(0, TAPE)
	size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	return self

func _draw() -> void:
	var box := Rect2(0, TAPE, custom_minimum_size.x, custom_minimum_size.y - TAPE)
	if picture == null:
		var x := 0.0
		while x < box.size.x:
			for y: float in [box.position.y, box.end.y - 2]:
				draw_rect(Rect2(x, y, 8, 2), Color("2f8fa6"))
			x += 14.0
		var down := box.position.y
		while down < box.end.y:
			for at: float in [0.0, box.size.x - 2]:
				draw_rect(Rect2(at, down, 2, 8), Color("2f8fa6"))
			down += 14.0
		var words := "No photo yet"
		draw_string(
			FONT,
			Vector2(0, box.get_center().y + 6),
			words,
			HORIZONTAL_ALIGNMENT_CENTER,
			box.size.x,
			TEXT.of(TEXT.SMALL),
			Color("1b5c7a")
		)
		return
	draw_rect(box, Color("6cc6cf"))
	draw_rect(box.grow(-2), Color("fcfdf5"))
	draw_texture_rect_region(picture, Rect2(box.position + Vector2(EDGE, EDGE), part.size * 2), part)
	PIXEL.nine(self, "kit_tape", "idle", Rect2(roundf(box.get_center().x / 2) * 2 - 48, 0, 96, 24))
	if stamped:
		PIXEL.frame(self, "kit_stop", "done", Rect2(box.end - Vector2(76, 76), Vector2(56, 56)))
