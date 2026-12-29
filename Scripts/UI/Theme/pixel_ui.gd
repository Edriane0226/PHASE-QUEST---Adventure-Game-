class_name PixelUI
extends RefCounted
## The interface pixel kit (assets/pixel_v1/interface, built by tools/art/pixel_v1/build_interface.lua). Every piece is
## drawn at a whole-number scale, normally 2x on the 1280x720 interface canvas, so one art pixel is one world pixel.
## Each sheet is wrapped in a CanvasTexture with nearest filtering, so the art stays sharp while the HUD's own text
## keeps the default smooth filter (nearest text breaks up when the screen is under 1280x720).

const SHEET = preload("res://Scripts/World/Art/prop_sheet.gd")
const TAG_BOX = preload("res://Scripts/UI/Theme/tag_box.gd")

const ROOT := "res://assets/pixel_v1/interface/"

## A group with a folder in its name ("cast/pip_portrait") is read from assets/pixel_v1/ instead (the puzzle screens
## show Pip's portrait).
const ART := "res://assets/pixel_v1/"

## The interface ramp, dark to light: blue1, ice1, blue2, blue3, blue4, blue5, blue6.
const R := [
	Color("08183f"), Color("0d2f57"), Color("1d3d82"), Color("2c5aa8"), Color("4f85c9"), Color("84b8ee"),
	Color("dcefff")
]

## Light text and its outline. Light text passes 4.5:1 on ramp steps 1 to 4; dark text (INK) on steps 6 and 7.
const TEXT := Color("dcefff")
const INK := Color("08183f")

## Bar fills: health red2 with a red3 top line; warmth amber2 with an amber3 top line.
const FILLS := {"hp": [Color("942036"), Color("d1434a")], "warmth": [Color("9c3f16"), Color("d9741f")]}

## The art scale on the interface canvas: the world is shown at 2x and so is the interface.
const SCALE := 2.0

## The field kit (kit_* sheets, built by tools/art/pixel_v1/build_kit.lua) for every window and the HUD. The ui_* sheets
## and the ramp above stay for the title menu and Pause, which keep their look. CREAM is text on leather, SEPIA is dark
## ink on paper, cards and gold (the name is from the first, brown version).
const CREAM := Color("e9e7db")
const SEPIA := Color("08183f")

## The border of each nine-slice sheet, in art pixels: left, top, right, bottom. A sheet not listed has 3 all round.
const MARGINS := {
	"kit_sheet": [16, 16, 16, 16],
	"kit_note": [8, 8, 8, 12],
	"kit_tape": [4, 4, 4, 4],
	"kit_book": [12, 12, 12, 12],
	"kit_page": [16, 16, 16, 16],
	"kit_tag": [12, 10, 6, 10],
	"kit_plate": [6, 6, 6, 6],
	"kit_row": [4, 4, 4, 4],
	"kit_field": [4, 4, 4, 4],
	"kit_tab": [4, 4, 4, 4],
	"kit_canvas": [6, 6, 6, 6],
	"kit_tube": [4, 4, 4, 4],
	"kit_bubble": [6, 6, 6, 6]
}

## Sheets whose edges repeat (stitches, dashes, a torn edge) instead of stretching.
const TILED := ["kit_note", "kit_tape", "kit_book", "kit_page", "kit_row", "kit_tab", "kit_canvas"]

## The sizes a round piece is drawn in, in art pixels (build_kit.lua): the one that is nearest a box at 2x. A bigger
## control therefore has more pixels, not bigger ones.
const SIZES := {
	"kit_dial": [22, 24, 27, 30, 34, 37, 42, 46, 50, 56, 62, 68, 75, 82, 90, 100, 110, 124],
	"kit_knob": [16, 20, 24, 28, 35, 42, 50, 60, 70],
	"kit_grip": [22, 26, 30, 34, 38, 44, 50, 58, 66],
	"kit_pad": [62, 71, 82, 93, 105, 120, 136, 155, 178],
	"kit_compass": [60, 68, 78, 90, 104, 119, 136, 156, 180]
}

## The caches live on the scene tree's root window, not in static variables: static ones outlive the rendering
## server at exit, and freeing a CanvasTexture after it crashes the game on quit.
static func _cache(name: String) -> Dictionary:
	var root: Node = (Engine.get_main_loop() as SceneTree).root
	var key := StringName("pixel_ui_" + name)
	if not root.has_meta(key):
		root.set_meta(key, {})
	return root.get_meta(key)

## One sheet: its texture, its cell size and the frame of each tag.
static func sheet(group: String) -> Dictionary:
	var _sheets := _cache("sheets")
	if _sheets.has(group):
		return _sheets[group]
	var found := {"texture": null, "cell": Vector2.ZERO, "tags": {}, "spans": {}}
	var path := (ART if "/" in group else ROOT) + group
	var texture: Texture2D = SHEET._picture(path + ".png")
	var meta = JSON.parse_string(
		FileAccess.get_file_as_string(path + ".meta.json")
	) if FileAccess.file_exists(path + ".meta.json") else null
	if texture and meta is Dictionary:
		var sharp := CanvasTexture.new()
		sharp.diffuse_texture = texture
		sharp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		found.texture = sharp
		found.cell = Vector2(meta.cell[0], meta.cell[1])
		var i := 0
		for tag: String in meta.get("clips", {}):
			found.tags[tag.trim_prefix("idle_").trim_prefix("variant_")] = i
			i += 1
		# A sheet whose clips run over several frames (cast/pip): the frames of each tag come from Aseprite's data.
		var data = JSON.parse_string(
			FileAccess.get_file_as_string(path + ".json")
		) if FileAccess.file_exists(path + ".json") else null
		if data is Dictionary and data.get("meta", {}) is Dictionary:
			for tag in data.meta.get("frameTags", []):
				var name := str(tag.name).trim_prefix("idle_").trim_prefix("variant_")
				found.tags[name] = int(tag.from)
				found.spans[name] = int(tag.to) - int(tag.from) + 1
	_sheets[group] = found
	return found

## The source rectangle of one tag (frames are in rows of 8).
## "step" picks a frame within a tag that has several, going round.
static func region(group: String, tag: String, step := 0) -> Rect2:
	var s := sheet(group)
	var i: int = s.tags.get(tag, s.tags.get("normal", s.tags.get("idle", 0)))
	if s.spans.has(tag):
		i += posmod(step, s.spans[tag])
	return Rect2(Vector2(i % 8, i / 8) * s.cell, s.cell)

static func has(group: String) -> bool:
	return sheet(group).texture != null

## The scale for a piece drawn into a box: the nearest whole number when the box is within 15% of it (most
## sizes on the HUD), otherwise the exact fit, so a much smaller screen still shows the whole piece.
static func fit(cell: Vector2, box: Vector2) -> float:
	var k := minf(box.x / cell.x, box.y / cell.y)
	var whole := maxf(1.0, roundf(k))
	return whole if absf(k - whole) <= whole * .15 else k

## Draws one frame centred in a box. A given scale is used as it is.
static func frame(ci: CanvasItem, group: String, tag: String, box: Rect2, tint := Color.WHITE, scale := 0.0) -> void:
	var s := sheet(group)
	if s.texture == null:
		return
	var k := scale if scale > 0.0 else fit(s.cell, box.size)
	var extent: Vector2 = s.cell * k
	ci.draw_texture_rect_region(
		s.texture,
		Rect2((box.get_center() - extent / 2).round(), extent),
		region(group, tag),
		tint
	)

## The border and the way the edges fill, for one nine-slice sheet. "times" is the size of its pixels in the texture.
static func _slice(style: StyleBoxTexture, group: String, times: float) -> void:
	var margin: Array = MARGINS.get(group, [3, 3, 3, 3])
	for side in 4:
		style.set_texture_margin(side, margin[side] * times)
	if group in TILED:
		style.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_TILE
		style.axis_stretch_vertical = StyleBoxTexture.AXIS_STRETCH_MODE_TILE

static func sized(kind: String, width: float) -> int:
	var best: int = SIZES[kind][0]
	for n: int in SIZES[kind]:
		if absf(n * SCALE - width) < absf(best * SCALE - width):
			best = n
	return best

## The scale of a small picture inside a control: a whole number from 2x up, an exact fit below that.
static func icon_scale(cell: float, width: float) -> float:
	var k := width / cell
	return floorf(k + .15) if k >= 1.85 else k

## Draws a frame as a nine-slice box at the art scale; the border keeps its size, the middle stretches or repeats.
## "base" is the transform the caller draws with (a turned card); it is set again afterwards.
static func nine(
	ci: CanvasItem,
	group: String,
	tag: String,
	box: Rect2,
	scale := SCALE,
	base := Transform2D.IDENTITY
) -> void:
	var key := group + "/" + tag
	var _boxes := _cache("boxes")
	if not _boxes.has(key):
		var s := sheet(group)
		if s.texture == null:
			return
		var style := StyleBoxTexture.new()
		style.texture = s.texture
		style.region_rect = region(group, tag)
		_slice(style, group, 1.0)
		_boxes[key] = style
	var origin := box.position.round()
	ci.draw_set_transform_matrix(base * Transform2D(0, Vector2.ONE * scale, 0, origin))
	ci.draw_style_box(_boxes[key], Rect2(Vector2.ZERO, (box.size / scale).round()))
	ci.draw_set_transform_matrix(base)

## An icon as its own texture, for code that keeps a Texture2D (button glyphs).
static func icon(name: String) -> Texture2D:
	var _icons := _cache("icons")
	if _icons.has(name):
		return _icons[name]
	var group := "ui_icons_mode" if sheet("ui_icons_mode").tags.has(name) else "ui_icons"
	return _atlas(_icons, name, group, name)

## An icon of the field kit (24x24): thermal, cryo, lens, run, jump, use, lock.
static func kit_icon(name: String) -> Texture2D:
	var _icons := _cache("icons")
	if _icons.has("kit/" + name):
		return _icons["kit/" + name]
	return _atlas(_icons, "kit/" + name, "kit_icons", name)

static func _atlas(store: Dictionary, key: String, group: String, name: String) -> Texture2D:
	var s := sheet(group)
	if s.texture == null or not s.tags.has(name):
		return null
	var atlas := AtlasTexture.new()
	atlas.atlas = s.texture
	atlas.region = region(group, name)
	store[key] = atlas
	return atlas

## A bar's fill: a dark body with a lighter top line, in art pixels.
static func fill(ci: CanvasItem, kind: String, box: Rect2, fraction: float, scale := SCALE) -> void:
	var colours: Array = FILLS.get(kind, [R[3], R[4]])
	var inner := Rect2(box.position + Vector2.ONE * scale, box.size - Vector2.ONE * scale * 2)
	var width := floorf(inner.size.x * clampf(fraction, 0, 1) / scale) * scale
	if width <= 0:
		return
	var at := inner.position.round()
	ci.draw_rect(Rect2(at, Vector2(width, inner.size.y).round()), colours[0])
	ci.draw_rect(Rect2(at, Vector2(width, scale)), colours[1])

## A frame as a theme StyleBox, drawn at 2x. The frame is enlarged by whole pixels once, so the stylebox's border is the
## art's border at 2x (MARGINS); the middle stretches or repeats. content: left, top, right, bottom.
static func style(group: String, tag: String, content := Vector4(14, 10, 14, 10)) -> StyleBoxTexture:
	var key := "%s/%s/%s" % [group, tag, content]
	var made := _cache("styles")
	if made.has(key):
		return made[key]
	var texture := big(group, tag)
	var box := StyleBoxTexture.new()
	if texture:
		box.texture = texture
		_slice(box, group, SCALE)
	box.content_margin_left = content.x
	box.content_margin_top = content.y
	box.content_margin_right = content.z
	box.content_margin_bottom = content.w
	made[key] = box
	return box

## A luggage tag for a button: kit_tag with its brass eyelet. state: normal, focus, pressed, disabled, main.
static func tag(state: String, content := Vector4(36, 9, 18, 9)) -> StyleBox:
	var key := "tag/%s/%s" % [state, content]
	var made := _cache("styles")
	if made.has(key):
		return made[key]
	var box: StyleBox = TAG_BOX.new()
	box.tag = style("kit_tag", state, content)
	box.eyelet = big("kit_eyelet", "idle")
	box.content_margin_left = content.x
	box.content_margin_top = content.y
	box.content_margin_right = content.z
	box.content_margin_bottom = content.w
	made[key] = box
	return box

## One frame enlarged to 2x by whole pixels, as a sharp texture (for theme styleboxes and icons, which draw at their
## texture's own size).
static func big(group: String, tag: String) -> Texture2D:
	var key := group + "/" + tag
	var made := _cache("big")
	if made.has(key):
		return made[key]
	var s := sheet(group)
	if s.texture == null:
		return null
	var source: Texture2D = (s.texture as CanvasTexture).diffuse_texture
	var image := source.get_image()
	if image.is_compressed():
		image.decompress()
	var part := image.get_region(Rect2i(region(group, tag)))
	part.resize(part.get_width() * int(SCALE), part.get_height() * int(SCALE), Image.INTERPOLATE_NEAREST)
	var sharp := CanvasTexture.new()
	sharp.diffuse_texture = ImageTexture.create_from_image(part)
	sharp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	made[key] = sharp
	return sharp
