class_name MenuBackdrop
extends Control
## The picture behind the title menu. Its owner chooses which land it shows.

var entries: Dictionary = {}
var current_region := ""
var variant := "static"
var reduced_motion := true
var clock := 0.0
var textures: Dictionary = {}
var fallback := true

## The region's pixel background (assets/pixel_v1/title/title_<region>.png, built by
## tools/art/pixel_v1/build_title_backdrops.lua): scene, veil and atmosphere, 800x360 each, drawn at a whole-number
## scale (2x on the 1280x720 canvas) and cropped to the screen. The atmosphere drifts by whole art pixels; with reduced
## motion it holds still. The painted layers above stay as the fallback.
const SHEET = preload("res://Scripts/World/Art/prop_sheet.gd")
const PIXEL_ROOT := "res://assets/pixel_v1/title/title_%s.png"
const PIXEL_CELL := Vector2(800, 360)

## Art pixels a second for each region's atmosphere: snow falls and slides, mist and cloud drift.
const DRIFT := {"gardens": Vector2(-3, 6), "vale": Vector2(2, 0), "laboratory": Vector2(1.5, 0)}
var pixel: Texture2D
var _drawn_step := Vector2i(-1, -1)
var _focused := true
var _suspended := false

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var path := "res://assets/ui/main_menu/r3_v1/regions.json"
	if FileAccess.file_exists(path):
		var record: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
		if record is Dictionary and record.get("regions") is Dictionary:
			entries = record.regions
	resized.connect(queue_redraw)

## Shows this screen or picture with the given content.
func present(region: String, reduce := true, mode := "static", missing := false) -> void:
	current_region = region if entries.has(region) else ""
	reduced_motion = reduce
	variant = mode if mode in ["static", "layered"] else "static"
	clock = 0
	textures.clear()
	fallback = current_region.is_empty() or missing
	pixel = null
	clip_contents = true
	if not fallback:
		var picture: Texture2D = SHEET._picture(PIXEL_ROOT % current_region)
		if picture != null and picture.get_width() >= int(PIXEL_CELL.x) * 3:
			var sharp := CanvasTexture.new()
			sharp.diffuse_texture = picture
			sharp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			pixel = sharp
			queue_redraw()
			return
	if not fallback:
		var value: Variant = entries[current_region]
		if not value is Dictionary:
			fallback = true
			queue_redraw()
			return
		var entry: Dictionary = value
		for key: String in (["static"] if variant == "static" else ["painting", "veil", "atmosphere"]):
			if not entry.get(key) is String or not ResourceLoader.exists(entry[key]):
				fallback = true
				break
			var texture = load(entry[key])
			if not texture is Texture2D or texture.get_width() <= 0 or texture.get_height() <= 0:
				fallback = true
				break
			textures[key] = texture
	if fallback:
		textures.clear()
	queue_redraw()

func cover(texture: Texture2D, offset := Vector2.ZERO) -> void:
	var factor := maxf(size.x / texture.get_width(), size.y / texture.get_height())
	var extent := texture.get_size() * factor
	draw_texture_rect(texture, Rect2((size - extent) / 2 + offset, extent), false)

func _pixel_frame(index: int, at: Vector2, k: float) -> void:
	draw_texture_rect_region(pixel, Rect2(at, PIXEL_CELL * k), Rect2(Vector2(index * PIXEL_CELL.x, 0), PIXEL_CELL))

## The drift so far, in whole art pixels, wrapped to the frame.
func _step() -> Vector2i:
	if reduced_motion:
		return Vector2i.ZERO
	var d: Vector2 = DRIFT.get(current_region, Vector2.ZERO) * clock
	return Vector2i(posmod(floori(d.x), int(PIXEL_CELL.x)), posmod(floori(d.y), int(PIXEL_CELL.y)))

func _draw() -> void:
	if pixel != null:
		var k := maxf(1.0, ceilf(maxf(size.x / PIXEL_CELL.x, size.y / PIXEL_CELL.y)))
		var origin := ((size - PIXEL_CELL * k) / 2).round()
		_pixel_frame(0, origin, k)
		_pixel_frame(1, origin, k)
		# The atmosphere wraps: four copies cover the frame wherever the drift has moved it.
		var step := _step()
		_drawn_step = step
		var shift := Vector2(step) * k
		for dx in [-1, 0]:
			for dy in [-1, 0]:
				_pixel_frame(2, origin + shift + Vector2(dx, dy) * PIXEL_CELL * k, k)
		return
	if fallback:
		draw_rect(Rect2(Vector2.ZERO, size), Color("243c3e"))
		for i in 5:
			var y := size.y * (.58 + i * .07)
			draw_colored_polygon(
				PackedVector2Array(
					[
						Vector2(0, y),
						Vector2(size.x * .28, y - size.y * .05),
						Vector2(size.x * .58, y + size.y * .01),
						Vector2(size.x, y - size.y * .04),
						size,
						Vector2(0, size.y)
					]
				),
				Color(.07 + i * .012, .12 + i * .016, .13 + i * .016)
			)
	elif variant == "static":
		cover(textures.static)
	else:
		cover(textures.painting)
		cover(textures.veil)
		cover(textures.atmosphere, Vector2(0 if reduced_motion else sin(clock / 18.0) * size.x * .004, 0))

func _process(delta: float) -> void:
	if is_visible_in_tree() and pixel != null and not reduced_motion and _focused and not _suspended \
			and not get_tree().paused:
		# Redrawn only when the drift reaches a new whole pixel.
		clock += minf(delta, .05)
		if _step() != _drawn_step:
			queue_redraw()
		return
	if is_visible_in_tree() and not fallback and variant == "layered" and not reduced_motion and _focused \
			and not _suspended and not get_tree().paused:
		clock += minf(delta, .05)
		queue_redraw()

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_focused = false
	elif what == NOTIFICATION_APPLICATION_FOCUS_IN:
		_focused = true
	elif what == NOTIFICATION_APPLICATION_PAUSED:
		_suspended = true
	elif what == NOTIFICATION_APPLICATION_RESUMED:
		_suspended = false
