extends RefCounted
## The little moving scenes on the swipe sorter's cards (ADV-14 Z3L2). Final art (ADV-14 step 4 part 2, set B,
## 21 December 2026): each scene is a 144x96 pixel picture, pz_scene_<id>, built by
## tools/art/pixel_v1/build_puzzle_sorter.lua, with six frames from before its change (t = 0) to after it (t = 1).
## What moves all the time is drawn here on the same pixel grid: vapour dots rising from a wet place or gathering on a
## cold one, drips from the icicles, bubbles and steam in the kettle. "clock" moves them; 0 keeps them still. Water
## vapour cannot be seen: the dots stand for it, as the card says.
## The picture is shown at the biggest whole scale that fits, 4x at 720 high, twice the HUD's pixel.
const PIXEL := preload("res://Scripts/UI/pixel_ui.gd")
const SIZE := Vector2(144, 96)
const DOT := Color("fcfdf5")
const WATER := Color("2f8fa6")
const OUTLINE := Color("08183f")
## The scenes with vapour dots in them.
const VAPOUR := ["puddle", "shirt", "kettle", "glass", "mirror", "leaf"]

## The rectangle a scene is drawn in, inside "box": whole pixels, centred.
static func area(box: Rect2) -> Rect2:
	var k := maxf(1.0, floorf(minf(box.size.x / SIZE.x, box.size.y / SIZE.y)))
	var extent := SIZE * k
	return Rect2((box.get_center() - extent / 2).round(), extent)

static func paint(c: CanvasItem, id: String, box: Rect2, t: float, clock: float) -> void:
	var group := "pz_scene_" + id
	var sheet := PIXEL.sheet(group)
	if sheet.texture == null: return
	var place := area(box)
	var k := place.size.x / SIZE.x
	var frame := clampi(roundi(t * 5.0), 0, 5)
	var shown := frame / 5.0
	c.draw_rect(place.grow(k), OUTLINE)
	c.draw_texture_rect_region(sheet.texture, place, PIXEL.region(group, "s%d" % frame))
	var dot := func(x: float, y: float, colour: Color, wide := 2, tall := 2) -> void:
		if x < 0 or y < 0 or x + wide > SIZE.x or y + tall > SIZE.y: return
		c.draw_rect(Rect2(place.position + Vector2(floorf(x), floorf(y)) * k, Vector2(wide, tall) * k), colour)
	match id:
		"icicle":
			if shown > 0.05:
				for n in 3:
					var tip := 16.0 + roundf((40 - 6 * absf(n - 1)) * (1.0 - 0.75 * shown))
					var fall := fposmod(clock * 0.8 + n * 0.37, 1.0)
					dot.call(40 + n * 28, tip + fall * (86.0 - tip), WATER, 1, 2)
		"puddle": _rise(dot, Vector2(62, 74), Vector2(62, 8), 30.0, t, clock)
		"shirt": _rise(dot, Vector2(66, 50), Vector2(66, 4), 24.0, t, clock)
		"kettle":
			var low := roundf(42 + 32 * (0.1 + 0.45 * shown))
			for n in 6:
				var up := fposmod(clock * 0.9 + n * 0.29, 1.0)
				dot.call(48 + 42 * (0.12 + n * 0.15), lerpf(72.0, low + 2.0, up), DOT, 1, 1)
			_rise(dot, Vector2(122, 32), Vector2(130, 2), 8.0, 0.5, clock)
		"glass": _gather(dot, Rect2(54, 18, 36, 66), t, clock)
		"mirror": _gather(dot, Rect2(26, 8, 92, 78), t, clock)
		"leaf": _gather(dot, Rect2(30, 44, 88, 28), t, clock)

## Vapour dots rising from a wet place, spreading as they go, fading near the top.
static func _rise(dot: Callable, from: Vector2, to: Vector2, wide: float, t: float, clock: float) -> void:
	if t <= 0.02 or t >= 0.99: return
	for n in 9:
		var up := fposmod(clock * 0.45 + n * 0.113, 1.0)
		var side := (n % 5 - 2) / 2.0 * wide * (0.5 + up * 0.6)
		var at := from.lerp(to, up) + Vector2(side, 0)
		dot.call(at.x, at.y, Color(DOT, 1.0 - up * 0.7))

## Vapour dots coming in from the air to the sides of a cold surface.
static func _gather(dot: Callable, surface: Rect2, t: float, clock: float) -> void:
	if t >= 0.99: return
	for n in 8:
		var near := fposmod(clock * 0.45 + n * 0.125, 1.0)
		var dir := -1.0 if n % 2 == 0 else 1.0
		var edge := Vector2(surface.position.x - 2 if dir < 0 else surface.end.x, surface.position.y + surface.size.y * (0.1 + (n / 2) * 0.25))
		var at := edge + Vector2(dir * 31.0 * (1.0 - near), -5.0 * (1.0 - near))
		dot.call(at.x, at.y, DOT)
