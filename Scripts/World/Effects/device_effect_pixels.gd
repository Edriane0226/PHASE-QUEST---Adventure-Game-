class_name DeviceEffectPixels
extends RefCounted
## The device stream of each mode, drawn pixel by pixel along the aim line. The aim is analog, so the stream cannot be
## a rotated sprite (no free rotation); it is built from the same rule as the samples in
## tools/art/pixel_v1/effects_v1.lua (stream), and tools/world/effects/stream_check.gd checks that the two agree pixel
## for pixel. Every pixel is opaque. The start, impact, blocked and stop clips are sprite sheets
## (assets/pixel_v1/effects/<mode>.png), not drawn here.
##
## Ports of Lua rules: "/" is float division, "%" is floored (posmod), "//" floors, round is floor(v + 0.5).

const F := 6 # frames in a loop
const TONES := {
	"thermal": ["red1", "red3", "amber4", "amber5"],
	"cryo": ["ice1", "ice3", "ice4", "snow5"],
	"pressure": ["violet1", "violet3", "violet4", "violet5"],
	"vacuum": ["leaf1", "leaf4", "leaf5", "ink8"],
}

## Colours from tools/art/pixel_v1/palette.lua, only those the effects use.
const COLOURS := {
	"red1": Color8(0x56, 0x0a, 0x33),
	"red3": Color8(0xd1, 0x43, 0x4a),
	"amber4": Color8(0xf5, 0xb2, 0x3c),
	"amber5": Color8(0xff, 0xf0, 0xa3),
	"ice1": Color8(0x0d, 0x2f, 0x57),
	"ice3": Color8(0x2f, 0x8f, 0xa6),
	"ice4": Color8(0x6c, 0xc6, 0xcf),
	"snow5": Color8(0xfc, 0xfd, 0xf5),
	"violet1": Color8(0x24, 0x1a, 0x68),
	"violet3": Color8(0x8c, 0x66, 0xc8),
	"violet4": Color8(0xc3, 0x9f, 0xe6),
	"violet5": Color8(0xf2, 0xd9, 0xfb),
	"leaf1": Color8(0x0f, 0x3d, 0x33),
	"leaf3": Color8(0x4a, 0x8c, 0x4a),
	"leaf4": Color8(0x8d, 0xbb, 0x5c),
	"leaf5": Color8(0xd6, 0xe4, 0x89),
	"ink5": Color8(0x7e, 0x88, 0x86),
	"ink6": Color8(0xa0, 0xa7, 0xa1),
	"ink7": Color8(0xc2, 0xc5, 0xbb),
	"ink8": Color8(0xe9, 0xe7, 0xdb),
}

static func rnd(v: float) -> int:
	return int(floor(v + 0.5))

static func _hash(i: float) -> float:
	var v := sin(i * 12.9898) * 43758.5453
	return v - floor(v)

# ---------------------------------------------------------------- shapes
# A shape is {Vector2i: tone}. A tone is an int 1-4, a colour name ("ink6", gets an edge like the rest) or a loose
# colour name ("!snow5", no edge).
static func _rank(t: Variant) -> int:
	return t if t is int else 2

static func _put(s: Dictionary, x: int, y: int, t: Variant) -> void:
	var k := Vector2i(x, y)
	if not s.has(k) or _rank(s[k]) <= _rank(t):
		s[k] = t

static func _soft(s: Dictionary, x: int, y: int, colour: String) -> void:
	var k := Vector2i(x, y)
	if not s.has(k):
		s[k] = "!" + colour

static func _loose(t: Variant) -> bool:
	return t is String and t.begins_with("!")

## The 1-pixel edge, outside only: holes stay open. Loose pixels neither get nor block an edge.
static func edged(s: Dictionary) -> Dictionary:
	var out := s.duplicate()
	var lo := Vector2i(1 << 30, 1 << 30)
	var hi := Vector2i(-(1 << 30), -(1 << 30))
	for k: Vector2i in s:
		if not _loose(s[k]):
			lo = lo.min(k)
			hi = hi.max(k)
	if lo.x > hi.x:
		return out
	var outside := {}
	var todo: Array[Vector2i] = [lo - Vector2i.ONE]
	const SIDES := [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
	while not todo.is_empty():
		var p: Vector2i = todo.pop_back()
		if outside.has(p) or (s.has(p) and not _loose(s[p])):
			continue
		if p.x < lo.x - 1 or p.x > hi.x + 1 or p.y < lo.y - 1 or p.y > hi.y + 1:
			continue
		outside[p] = true
		for d: Vector2i in SIDES:
			todo.append(p + d)
	for k: Vector2i in s:
		if _loose(s[k]):
			continue
		for d: Vector2i in SIDES:
			var n: Vector2i = k + d
			if outside.has(n) and (not out.has(n) or _loose(out[n])):
				out[n] = 1
	return out

static func _line(s: Dictionary, x0: int, y0: int, x1: int, y1: int, t: Variant) -> void:
	var n := maxi(maxi(absi(x1 - x0), absi(y1 - y0)), 1)
	for i in n + 1:
		_put(s, rnd(x0 + (x1 - x0) * float(i) / n), rnd(y0 + (y1 - y0) * float(i) / n), t)

static func _blob(s: Dictionary, cx: int, cy: int, r: float, tones: Array = []) -> void:
	var big := maxf(0.6, r)
	var c := int(ceil(big))
	for dy in range(-c, c + 1):
		for dx in range(-c, c + 1):
			if dx * dx + dy * dy <= big * big + 0.3:
				var light := -float(dx + dy) / (big + 0.5)
				var t: Variant = 4 if (
					light > 0.25 and float(dx * dx + dy * dy) < pow(big * 0.75, 2) + 0.3
				) else (3 if light > -0.35 else 2)
				if not tones.is_empty():
					t = tones[int(t) - 1]
				_put(s, cx + dx, cy + dy, t)

static func _tongue(s: Dictionary, x: int, y: int, h: int, lean: float, hw: int) -> void:
	for k in h:
		var f := float(k) / maxi(1, h - 1)
		var half := rnd(hw * (1 - f * f))
		var cx := x + rnd(lean * f * f * 2)
		for dx in range(-half, half + 1):
			var t := (4 if (f < 0.55 and absi(dx) <= hw / 2) else 3) if (absi(dx) < half or half == 0) else 2
			_put(s, cx + dx, y - k, t)

static func _shard(s: Dictionary, x: int, y: int, h: int, w := 3) -> void:
	var half := floori(w / 2.0)
	for k in h:
		var top := k >= h - (half + 1)
		for dx in w:
			var inset := (k - (h - (half + 1)) + 1) if top else 0
			if dx >= inset and dx <= w - 1 - inset:
				_put(s, x + dx - half, y - k, 4 if dx == 0 else (2 if dx == w - 1 else 3))
	_put(s, x, y - h, 4)

static func _wave(s: Dictionary, cx: int, cy: int, h: int, thick: int, ax: float, ay: float) -> void:
	var px := -ay
	var py := ax
	for w in range(-h, h + 1):
		var back := pow(float(w) / h, 2) * h * 0.55
		for j in thick:
			var u := -back - j
			_put(s, rnd(cx + ax * u + px * w), rnd(cy + ay * u + py * w), 4 if j == 0 else (3 if j == 1 else 2))

# ---------------------------------------------------------------- the stream
# # From (0,0) along angle a, length L, frame t (0..F-1). quiet leaves out the scatter (Reduced Effects).
# # Returns {Vector2i: colour name}, edged.
static func stream(mode: String, a: float, L: int, t: int, quiet := false) -> Dictionary:
	var s := {}
	var dx := cos(a)
	var dy := sin(a)
	var px := -dy
	var py := dx
	if py < 0:
		px = -px
		py = -py
	var at := func(u: float, w: float) -> Vector2: return Vector2(dx * u + px * w, dy * u + py * w)
	const SP := 12
	const STEP := 2
	match mode:
		"thermal":
			var i := floori(L / 6.0) + 1
			while i >= -1:
				var u := i * 6 + t
				if u >= 0 and u <= L:
					var f := float(u) / L
					var p: Vector2 = at.call(u, sin(u * 0.45) * f * 4)
					p.y -= f * f * 7
					var r := 1.5 + f * 4.5
					if f > 0.9:
						_blob(s, rnd(p.x), rnd(p.y - 2), 1.5 + f * 2, ["ink5", "ink6", "ink6", "ink7"])
					else:
						_blob(s, rnd(p.x), rnd(p.y), r)
						var h := rnd(2 + f * 6 * (0.6 + 0.4 * sin(u * 0.9)))
						if f > 0.25:
							_tongue(s, rnd(p.x + sin(u) * r * 0.4), rnd(p.y - r + 1), h, 0, 1)
						_soft(s, rnd(p.x + sin(u * 1.7) * 4), rnd(p.y - r - h - 1 - posmod(t, 3)), "amber5")
				i -= 1
			for u in mini(5, L) + 1:
				var p: Vector2 = at.call(u, 0)
				_put(s, rnd(p.x), rnd(p.y), 4)
				var q: Vector2 = at.call(u, 1)
				_put(s, rnd(q.x), rnd(q.y), 3)
			if not quiet:
				_embers(s, at, L, t)
		"cryo":
			for u in range(2, L + 1):
				var f := float(u) / L
				var half := 2 + f * 11
				var w := -half
				while w <= half:
					var p: Vector2 = at.call(u, w)
					var x := rnd(p.x)
					var y := rnd(p.y)
					if posmod(x + y, 2) == 0 and posmod(x * 3 + y * 7 + t * 2, 10) == 0:
						_soft(s, x, y, "snow5")
					w += 1
			for k in range(1, floori(L / 9.0) + 1):
				var u := k * 9 + 2
				var f := float(u) / L
				if f > 0.3 and u <= L:
					var p: Vector2 = at.call(u, 0)
					_shard(s, rnd(p.x), rnd(p.y + 13), rnd(2 + f * 6 + _hash(k) * 2), 3)
			var u0 := 0
			while u0 <= L * 0.6:
				var p: Vector2 = at.call(u0, 0)
				_put(s, rnd(p.x), rnd(p.y), 4)
				var q: Vector2 = at.call(u0, 1)
				_put(s, rnd(q.x), rnd(q.y), 3)
				u0 += 1
			if not quiet:
				_snowfall(s, at, L, t)
			for lane in range(-2, 3):
				for i in range(-1, floori(float(L) / SP) + 2):
					var u := i * SP + posmod(lane * 5, SP) + t * STEP
					if u >= 4 and u <= L:
						var f := float(u) / L
						var p: Vector2 = at.call(u, lane * f * 4.5 + sin(u * 0.6 + lane) * 1.5)
						var x := rnd(p.x)
						var y := rnd(p.y)
						var r := 3 if lane == 0 else 2
						for k in range(-r, r + 1):
							_put(s, x + k, y, 3 if absi(k) == r else 4)
						for k in range(-(r - 1), r):
							_put(s, x, y + k, 3 if absi(k) == r - 1 else 4)
		"pressure":
			var i := floori(float(L) / SP) + 1
			while i >= 0:
				var u := i * SP + t * STEP
				if u >= 3 and u <= L:
					var f := float(u) / L
					var p: Vector2 = at.call(u, 0)
					_wave(s, rnd(p.x), rnd(p.y), rnd(8 - f * 4), 3, dx, dy)
				i -= 1
			if not quiet:
				_shocks(s, at, L, t)
			for u in range(2, L + 1, 3):
				for w in [-3, 3]:
					if posmod(u + t * 2, 6) < 2:
						var p: Vector2 = at.call(u, w)
						_soft(s, rnd(p.x), rnd(p.y), "violet3")
		_:
			if not quiet:
				_leaves(s, at, L, t)
			for lane in 3:
				for i in range(-1, floori(L / 12.0) + 2):
					var u := i * 12 + lane * 4 - t * 2
					if u >= 2 and u <= L:
						var path := func(v: float) -> float: return 10 * (v / L) * sin(v * 0.25 + lane * TAU / 3)
						var p: Vector2 = at.call(u, path.call(u))
						var q: Vector2 = at.call(u + 3, path.call(u + 3))
						_line(s, rnd(p.x), rnd(p.y), rnd(q.x), rnd(q.y), 2)
						if lane == 1:
							_blob(s, rnd(p.x), rnd(p.y), 1, ["ink5", "ink6", "ink7", "ink8"])
						else:
							_blob(s, rnd(p.x), rnd(p.y), 1)
			for u in range(2, L + 1, 2):
				for sg in [-1, 1]:
					var p: Vector2 = at.call(u, sg * (1 + 13.0 * u / L))
					if posmod(u + t * 2, 6) < 2:
						_soft(s, rnd(p.x), rnd(p.y), "leaf5")
	return s

# ---------------------------------------------------------------- each mode's scatter
static func _lanes(L: int, t: int, n: int, seed: int, step: int, f: Callable) -> void:
	for j in range(1, n + 1):
		var off := _hash(seed + j) * 12
		var wj := _hash(seed + j * 3.7) * 2 - 1
		for k in range(-3, floori(L / 12.0) + 4):
			var u := k * 12 + off + t * step
			if u >= 2 and u <= L:
				f.call(j, u, u / L, wj)

static func _embers(s: Dictionary, at: Callable, L: int, t: int) -> void:
	_lanes(L, t, 10, 1, 2, func(j: int, u: float, f: float, wj: float) -> void:
		var p: Vector2 = at.call(u, wj * (2 + f * 6))
		var rise := posmod(t * 2 + j * 4, 12) + f * 4
		var bx := rnd(p.x + sin((t + j) * 1.3))
		var by := rnd(p.y - 5 - rise)
		if rise < 9: _put(s, bx, by, 4); _put(s, bx, by + 1, 3)
		else: _soft(s, bx, by, "amber5" if posmod(t + j, 2) == 0 else "ink6"))

static func _snowfall(s: Dictionary, at: Callable, L: int, t: int) -> void:
	_lanes(L, t, 10, 20, 2, func(j: int, u: float, f: float, wj: float) -> void:
		var p: Vector2 = at.call(u, wj * (3 + f * 9))
		var fall := posmod(t * 2 + j * 4, 12)
		var bx := rnd(p.x + sin((t * 2 + j * 4) * 0.5) * 1.5)
		var by := rnd(p.y + 3 + fall)
		if j % 2 == 0:
			_put(s, bx, by, 4); _put(s, bx - 1, by, 3); _put(s, bx + 1, by, 3); _put(s, bx, by - 1, 3); _put(s, bx, by + 1, 3)
		else:
			_soft(s, bx, by, "snow5")
			if posmod(t + j, 3) == 0: _soft(s, bx + 1, by, "snow5"))

static func _shocks(s: Dictionary, at: Callable, L: int, t: int) -> void:
	var i := floori(L / 12.0) + 1
	while i >= 0:
		var u := i * 12 + t * 2
		if u >= 3 and u <= L:
			var f := float(u) / L
			var h := rnd(8 - f * 4)
			var out := rnd(f * 7)
			for sg in [-1, 1]:
				var p0: Vector2 = at.call(u - 3, sg * (h + 2 + out))
				var p1: Vector2 = at.call(u - 3, sg * (h + 4 + out))
				_line(s, rnd(p0.x), rnd(p0.y), rnd(p1.x), rnd(p1.y), 3)
				_put(s, rnd(p1.x), rnd(p1.y), 4)
		i -= 1
	for k in range(-1, floori(L / 9.0) + 2):
		var u := k * 9 + t * 3
		if u >= 6 and u <= L:
			var p: Vector2 = at.call(u, 0)
			for d in 3:
				_soft(s, rnd(p.x) - d, rnd(p.y) + 13, "ink5" if d == 0 else "ink6")

static func _leaves(s: Dictionary, at: Callable, L: int, t: int) -> void:
	_lanes(L, t, 12, 60, -4, func(j: int, u: float, _f: float, wj: float) -> void:
		var w := func(v: float) -> float: return wj * (2 + (v / L) * 16) + sin(v * 0.2 + j) * 2
		var p: Vector2 = at.call(u, w.call(u))
		var bx := rnd(p.x)
		var by := rnd(p.y)
		for d in [1, 2]:
			var q: Vector2 = at.call(u + d * 3, w.call(u + d * 3))
			_soft(s, rnd(q.x), rnd(q.y), "leaf4" if d == 1 else "leaf3")
		if j % 3 == 0: _soft(s, bx, by, "ink6"); _soft(s, bx + 1, by, "ink5")
		elif posmod(t + j, 2) == 0: _put(s, bx, by, 4); _put(s, bx + 1, by - 1, 3)
		else: _put(s, bx, by, 4); _put(s, bx + 1, by + 1, 3))

## The finished stream: {Vector2i: colour name}, with the edge and the mode's tones applied.
static func colours(mode: String, a: float, L: int, t: int, quiet := false) -> Dictionary:
	var tones: Array = TONES[mode]
	var out := {}
	var shape := edged(stream(mode, a, L, t, quiet))
	for k: Vector2i in shape:
		var v: Variant = shape[k]
		out[k] = tones[int(v) - 1] if v is int else (v.substr(1) if _loose(v) else v)
	return out

## The stream as a texture and the offset of its top-left pixel from the lens.
static func texture(mode: String, a: float, L: int, t: int, quiet := false) -> Dictionary:
	var pixels := colours(mode, a, L, t, quiet)
	if pixels.is_empty():
		return {}
	var lo := Vector2i(1 << 30, 1 << 30)
	var hi := Vector2i(-(1 << 30), -(1 << 30))
	for k: Vector2i in pixels:
		lo = lo.min(k)
		hi = hi.max(k)
	var size := hi - lo + Vector2i.ONE
	var image := Image.create_empty(size.x, size.y, false, Image.FORMAT_RGBA8)
	for k: Vector2i in pixels:
		image.set_pixelv(k - lo, COLOURS[pixels[k]])
	return {"texture": ImageTexture.create_from_image(image), "offset": Vector2(lo)}
