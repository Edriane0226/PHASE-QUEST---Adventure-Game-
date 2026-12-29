class_name MapIcons
extends RefCounted
## Map marks and guide marks as pixel rows. Each kind has its own shape, so colour is never the only sign.
## A picture is made once for each mark and kept; the dark outline is added here.
const INK := Color("14141f")
const TONES := {
	"w": Color("fcfdf5"),
	"g": Color("ffd95c"),
	"o": Color("f5a72c"),
	"r": Color("d1434a"),
	"d": Color("942036"),
	"s": Color("c2c5bb"),
	"m": Color("868b8e"),
	"k": Color("14141f"),
	"t": Color("6cc6cf"),
	"l": Color("a9d05f"),
	"b": Color("8a5a3c"),
	"p": Color("f0c29a")
}
const SHAPES := {
	# A fire in a bowl, and the same stone figure without its fire.
	"waypoint": ["...g...", "..gg...", "..gwg..", ".gwwog.", ".owwwo.", "..owo..", "sssssss", ".mmmmm.", "..mmm.."],
	"asleep": ["..sss..", ".sssss.", ".skskm.", ".ssssm.", "..ssm..", ".ssssm.", "sssssmm", "mmmmmmm"],
	"checkpoint": ["wtt..", "wtttt", "wtt..", "w....", "w...."],
	"professor": [".sss.", "spppss", "sppps.", ".www.", "bbwbb"],
	"exit": ["bbbbb", "b...b", "b..gb", "b...b", "b...b"],
	"lock": ["..sss..", ".s...s.", ".s...s.", "ooooooo", "oogkgoo", "oookooo", "ooooooo"],
	"goal": ["....g....", "....g....", "...gwg...", "ggggwgggg", ".ggwwggo.", "..ggggo..", "..gggoo..", ".ggo.ogo.", ".o.....o."],
	"done": ["......l", "l....ll", "ll..ll.", ".llll..", "..ll..."],
	# Over the place of the task in the world.
	"pointer": [".......g.......", "......ggg......", "......ggg......", ".gggggggggggoo.", "..ggggwggggoo..", "....gggggoo....", "....gggggoo....", "...gggooogoo...", "...ggo...ooo...", "..oo.......oo..", "...............", "...............", "..ggg.....ggo..", "...ggg...ggo...", "....ggg.ggo....", ".....ggggo.....", "......ggo......", ".......o......."],
}
const ARROWS := 32
static var _made: Dictionary = {}

static func texture(kind: String) -> ImageTexture:
	if _made.has(kind):
		return _made[kind]
	var rows: Array = SHAPES.get(kind, SHAPES.checkpoint)
	var wide := 0
	for row: String in rows:
		wide = maxi(wide, row.length())
	var image := Image.create_empty(wide + 2, rows.size() + 2, false, Image.FORMAT_RGBA8)
	for y in rows.size():
		for x in rows[y].length():
			if rows[y][x] != ".":
				image.set_pixel(x + 1, y + 1, TONES[rows[y][x]])
	_outline(image)
	_made[kind] = ImageTexture.create_from_image(image)
	return _made[kind]

static func _outline(image: Image) -> void:
	var solid := image.duplicate() as Image
	for y in image.get_height():
		for x in image.get_width():
			if solid.get_pixel(x, y).a > 0:
				continue
			for step: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
				var p := Vector2i(x, y) + step
				if Rect2i(Vector2i.ZERO, solid.get_size()).has_point(p) and solid.get_pixelv(p).a > 0:
					image.set_pixel(x, y, INK)
					break

## The arrow beside the explorer in the world: a head and a shaft, so its direction reads at a glance.
static func arrow(angle: float) -> ImageTexture:
	var turn := posmod(roundi(angle / TAU * ARROWS), ARROWS)
	return _needle("arrow%d" % turn, turn * TAU / ARROWS, 14.0, TONES.g, TONES.o, true)

## The explorer on a map, seen from straight above. It points where the explorer looks.
static func me(angle: float) -> ImageTexture:
	var turn := posmod(roundi(angle / TAU * 16.0), 16)
	return _needle("me%d" % turn, turn * TAU / 16.0, 6.5, TONES.w, TONES.r, false)

static func _needle(key: String, angle: float, long: float, light: Color, dark: Color, shaft: bool) -> ImageTexture:
	if _made.has(key):
		return _made[key]
	var half := Vector2i.ONE * (ceili(long) + 1)
	var image := Image.create_empty(half.x * 2 + 1, half.y * 2 + 1, false, Image.FORMAT_RGBA8)
	for y in image.get_height():
		for x in image.get_width():
			var p := (Vector2(x, y) - Vector2(half)).rotated(-angle) / long
			# x runs from -1 at the tail to 1 at the tip.
			if shaft:
				if p.x < -0.9 or absf(p.y) > (0.2 if p.x < 0.0 else (1.0 - p.x) * 0.72):
					continue
			# A dart with a notch in its tail.
			elif absf(p.y) > (1.0 - p.x) * 0.34 or p.x < -0.85 + 0.55 * (1.0 - absf(p.y) / 0.63):
				continue
			image.set_pixel(x, y, light if p.y < 0.0 else dark)
	_outline(image)
	_made[key] = ImageTexture.create_from_image(image)
	return _made[key]

## The middle of the mark is on the point. A pixel of the mark is a whole number of screen pixels.
static func stamp(canvas: CanvasItem, kind: String, at: Vector2, unit := 1.0, pulse := 0.0) -> void:
	if kind == "asleep":
		draw_ring(canvas, at, pixel_of(canvas, unit), pulse > 0.0 and int(pulse * 3.0) % 2 == 0)
	put(canvas, texture(kind), at, unit)

static func pixel_of(canvas: CanvasItem, unit: float) -> float:
	var scale := canvas.get_viewport().get_screen_transform().get_scale().x
	return maxf(1.0, roundf(2.0 * unit * scale)) / scale

static func put(canvas: CanvasItem, picture: Texture2D, at: Vector2, unit := 1.0) -> void:
	var scale := canvas.get_viewport().get_screen_transform().get_scale().x
	var extent := picture.get_size() * pixel_of(canvas, unit)
	canvas.draw_texture_rect(picture, Rect2(((at - extent * 0.5) * scale).round() / scale, extent), false)

## A dotted way. The points are on the canvas, and the dots stand the same distance apart.
static func dots(canvas: CanvasItem, points: PackedVector2Array, apart: float, unit := 1.0) -> void:
	var size := Vector2.ONE * pixel_of(canvas, unit)
	var left := apart
	var spots := PackedVector2Array()
	for i in range(1, points.size()):
		var span := points[i - 1].distance_to(points[i])
		while span > 0.0 and left <= span:
			spots.append(points[i - 1].lerp(points[i], left / span))
			left += apart
		left -= span
	for spot in spots:
		canvas.draw_rect(Rect2(spot - size, size * 2.0), INK)
	for spot in spots:
		canvas.draw_rect(Rect2(spot - size * 0.5, size), TONES.g)

static func draw_ring(canvas: CanvasItem, at: Vector2, pixel: float, wide: bool) -> void:
	var reach := 8.0 if wide else 6.5
	for k in 12:
		var spot := at + Vector2.from_angle(k * TAU / 12.0) * reach * pixel
		canvas.draw_rect(Rect2((spot - Vector2.ONE * pixel * 0.5), Vector2.ONE * pixel), Color("fff0a3"))
