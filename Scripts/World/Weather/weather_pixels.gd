class_name WeatherPixels
extends RefCounted
## The weather, as hard pixels. A port of tools/art/pixel_v1/weather_v1.lua, which explains each kind;
## tools/world/weather/weather_check.gd checks that the two agree pixel for pixel. Each kind fills `out` ({Vector2i:
## colour name}, later pixels over earlier ones) with the world pixels of frame t (0..T-1) inside the view x0..x0+w,
## y0..y0+h. density 1 is the phone budget; the game uses 3 and density 1 with reduced on for Reduced Effects. Each
## returns how many particles the view holds.
##
## Ports of Lua rules: "/" is float division, "%" is floored (posmod, fposmod), "//" floors, round is floor(v + 0.5).

const T := 96 # frames in a loop
const MS := 50 # ms a frame
const VIEW := 640.0 * 360.0
const LIFE_TILE := Vector2i(320, 180)
const DEVIL_TILE := Vector2i(720, 400)
const M8 := 8
const BAYER := [[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]
const KINDS := ["snow", "dust", "vapour", "rain", "bubbles", "frost"]

## Colours from tools/art/pixel_v1/palette.lua, only those the weather uses.
const COLOURS := {
	"snow2": Color8(0x73, 0x96, 0xbd),
	"snow3": Color8(0x98, 0xb9, 0xd7),
	"snow4": Color8(0xc8, 0xdc, 0xea),
	"snow5": Color8(0xfc, 0xfd, 0xf5),
	"ice4": Color8(0x6c, 0xc6, 0xcf),
	"ice5": Color8(0xb4, 0xf5, 0xe3),
	"ink8": Color8(0xe9, 0xe7, 0xdb),
	"earth3": Color8(0x8f, 0x6a, 0x50),
	"earth4": Color8(0xbd, 0x98, 0x70),
	"earth5": Color8(0xe6, 0xcf, 0x9f),
}
const FLAKE_NEAR := ["..aa..", ".aaaab", "aaaabb", "aaabbc", ".abbc.", "..cc.."]
const FLAKE_MID := [".a.", "aab", ".bc"]
const FLAKE_FAR := ["a", "b"]
const SNOW_C := {"a": "snow5", "b": "snow3", "c": "snow2"}
const DUST_C := {"a": "earth5", "b": "earth4", "c": "earth3"}
const CLUMP_BIG := [".aa.", "abbc", ".cc."]
const CLUMP_SMALL := ["ab", "bc"]
const ICE_C := {"a": "snow5", "b": "ice5", "c": "ice4"}
const RING := [[".ab.", "a..c", "b..c", ".cc."], [".aab.", "a...c", "a...c", "b...c", ".ccc."]]
const POP := [Vector2i(-3, -3), Vector2i(3, -3), Vector2i(-3, 2), Vector2i(3, 2), Vector2i(0, -4)]
const CRYSTAL := [".a.", "aba", ".a."]
const GLINT := [
	["a"],
	[".b.", "bab", ".b."],
	["..c..", "..b..", "cbabc", "..b..", "..c.."],
	["c...c", ".cbc.", ".bab.", ".cbc.", "c...c"]
]
const GLINT_STAGES := [1, 2, 3, 4, 3, 2, 1]

# ---------------------------------------------------------------- snow
const FLAKE := {"near": FLAKE_NEAR, "mid": FLAKE_MID, "far": FLAKE_FAR}

## What a flake leaves where it lands, from the moment it touches down until it has melted.
const SETTLE := {
	"near": [["b....b", ".aaaa.", ".cccc."], [".aaa.", "bcccb"], [".aa.", ".cc."], ["ab"]],
	"mid": [["b...b", ".aaa."], [".aa.", ".cc."], ["ab"], ["b"]],
	"far": [["aa"], ["ab"], ["b"], ["b"]],
}

## size, density, salt, pixels a frame, sway, frames a sway takes, gust push
const SNOW := [
	["far", 50.0, 17.3, 1.0, 1.5, 48.0, 6.0],
	["mid", 35.0, 23.9, 1.25, 2.0, 32.0, 12.0],
	["near", 22.0, 31.1, 1.5, 3.0, 24.0, 20.0]
]
const SNOW_FALL := 72 # frames in the air; the rest of the loop is spent on the ground
const SNOW_REACH := Vector2i(32, 240) # y: the fall (108) and the highest ground a flake can land on

static func rnd(v: float) -> int:
	return int(floor(v + 0.5))

static func _hash(i: float) -> float:
	var v := sin(i * 12.9898) * 43758.5453
	return v - floor(v)

static func _per_tile(want: float, density: float, tw: int, th: int) -> int:
	return maxi(1, rnd(want * density * tw * th / VIEW))

## A layer on a tile tw x th moving (u, v) a frame; f(out, x, y, i) for every copy inside the view.
static func _layer(
	want: float,
	density: float,
	seed: float,
	tw: int,
	th: int,
	u: float,
	v: float,
	t: int,
	view: Rect2i,
	f: Callable
) -> int:
	var n := _per_tile(want, density, tw, th)
	var drawn := 0
	var x0 := view.position.x
	var y0 := view.position.y
	for i in range(1, n + 1):
		var x := fposmod(_hash(seed + i * 1.37) * tw + u * t, tw)
		var y := fposmod(_hash(seed + i * 2.71) * th + v * t, th)
		for ty in range(floori((y0 - M8 - y) / th), floori((y0 + view.size.y + M8 - y) / th) + 1):
			for tx in range(floori((x0 - M8 - x) / tw), floori((x0 + view.size.x + M8 - x) / tw) + 1):
				var px := x + tx * tw
				var py := y + ty * th
				if px > x0 - M8 and px < x0 + view.size.x + M8 and py > y0 - M8 and py < y0 + view.size.y + M8:
					f.call(px, py, i)
					drawn += 1
	return drawn

## Particles living P frames, dealt over world tiles of LIFE_TILE; f(c, s, frame, key, corner). reach is how far beside
## and below the view a particle can start and still reach into it.
static func _lives(
	want: float,
	density: float,
	P: int,
	salt: float,
	t: int,
	view: Rect2i,
	f: Callable,
	reach := Vector2i(16, 16)
) -> int:
	var n := _per_tile(want, density, LIFE_TILE.x, LIFE_TILE.y)
	var x0 := view.position.x
	var y0 := view.position.y
	for gy in range(
		floori((y0 - 16) / float(LIFE_TILE.y)),
		floori((y0 + view.size.y + reach.y) / float(LIFE_TILE.y)) + 1
	):
		for gx in range(
			floori((x0 - reach.x) / float(LIFE_TILE.x)),
			floori((x0 + view.size.x + reach.x) / float(LIFE_TILE.x)) + 1
		):
			for i in range(1, n + 1):
				var lt := posmod(t + floori(_hash(i * 5.3 + gx * 7.1 + gy * 3.7) * P), T)
				var c := lt / P
				f.call(
					c,
					float(posmod(lt, P)) / P,
					posmod(lt, P),
					i * salt + c * 3.3 + gx * 101.3 + gy * 57.1,
					Vector2i(gx * LIFE_TILE.x, gy * LIFE_TILE.y)
				)
	return rnd(float(n) * view.size.x * view.size.y / (LIFE_TILE.x * LIFE_TILE.y))

static func _stamp(out: Dictionary, x: int, y: int, rows: Array, colours: Dictionary) -> void:
	var oy := rows.size() / 2
	var ox := (rows[0] as String).length() / 2
	for r in rows.size():
		var row: String = rows[r]
		for k in row.length():
			var ch := row[k]
			if ch != ".":
				out[Vector2i(x + k - ox, y + r - oy)] = colours[ch]

static func draw(
	kind: String,
	out: Dictionary,
	t: int,
	view: Rect2i,
	reduced: bool,
	density: float,
	extra: Variant = null
) -> int:
	match kind:
		"snow":
			return snow(out, t, view, reduced, density, extra)
		"dust":
			return dust(out, t, view, reduced, density)
		"vapour":
			return vapour(out, t, view, reduced, extra if extra is Array else [])
		"rain":
			return rain(out, t, view, reduced, density, extra)
		"bubbles":
			return bubbles(out, t, view, reduced, extra if extra is Array else [])
		"frost":
			return frost(out, t, view, reduced, density, extra)
	return 0

## ground: Callable(Vector2i) -> Vector2i(what, height), or null for flat land everywhere. What is 0 for none of this
## weather's ground, 1 for land, 2 for water. A flake falls only toward its own zone's ground.
static func snow(out: Dictionary, t: int, view: Rect2i, reduced: bool, density: float, ground: Variant = null) -> int:
	var k := 0.4 if reduced else 1.0
	var gust := not reduced and t >= 56 and t < 80
	var push := (1 - cos((t - 56) / 24.0 * TAU)) / 2 if gust else 0.0
	var n := 0
	for s: Array in SNOW:
		var size: String = s[0]
		var speed: float = s[3]
		var sway: float = s[4]
		var turn: float = s[5]
		var blown: float = s[6]
		n += _lives(s[1] * k, density, T, s[2], t, view, func(_c: int, _s: float, f: int, key: float, corner: Vector2i) -> void:
			var gx := corner.x + rnd(_hash(key) * LIFE_TILE.x)
			var gy := corner.y + rnd(_hash(key + 1.1) * LIFE_TILE.y)
			if gx + SNOW_REACH.x < view.position.x or gx - SNOW_REACH.x >= view.end.x: return
			var under: Vector2i = ground.call(Vector2i(gx, gy)) if ground is Callable else Vector2i(1, 0)
			if under.x == 0: return
			gy -= under.y
			if gy + 4 < view.position.y or gy - 112 >= view.end.y: return
			if f < SNOW_FALL:
				var left := SNOW_FALL - f
				var air := float(left) / SNOW_FALL # sway and gusts die away as it comes down, so it lands where it is meant to
				# Its shadow waits on the ground for the last stretch.
				if under.x == 1 and size != "far" and left <= 20:
					out[Vector2i(gx, gy + 1)] = "snow3"
					if left <= 10: out[Vector2i(gx - 1, gy + 1)] = "snow3"; out[Vector2i(gx + 1, gy + 1)] = "snow3"
				var shape := "far" if f < 4 else "mid" if f < 8 and size == "near" else size
				var bend := minf(1.0, air * 4)
				_stamp(out, rnd(gx + (sin(f * TAU / turn + key) * sway + push * blown) * bend), rnd(gy - left * speed), FLAKE[shape], SNOW_C)
				return
			var rest := f - SNOW_FALL
			if under.x == 2:
				if rest < 6:
					var r := 1 + rest / 2
					out[Vector2i(gx - r, gy)] = "ice5"; out[Vector2i(gx + r, gy)] = "ice5"
					if r > 1: out[Vector2i(gx, gy - 1)] = "ice4"; out[Vector2i(gx, gy + 1)] = "ice4"
				return
			_stamp(out, gx, gy, SETTLE[size][0 if rest < 3 else 1 if rest < 12 else 2 if rest < 19 else 3], SNOW_C), SNOW_REACH)
	if gust:
		# Wind lines sweep over the ground, each from its own place in the world.
		var g := (t - 56) / 24.0
		for gy in range(
			floori((view.position.y - 16) / float(LIFE_TILE.y)),
			floori((view.end.y + 16) / float(LIFE_TILE.y)) + 1
		):
			for gx in range(
				floori((view.position.x - 200) / float(LIFE_TILE.x)),
				floori((view.end.x + 32) / float(LIFE_TILE.x)) + 1
			):
				for j in range(1, _per_tile(8, density, LIFE_TILE.x, LIFE_TILE.y) + 1):
					var key := j * 3.1 + gx * 101.3 + gy * 57.1
					var x := gx * LIFE_TILE.x + rnd(_hash(key) * LIFE_TILE.x + g * 160)
					var y := gy * LIFE_TILE.y + rnd(_hash(key + 1.1) * LIFE_TILE.y)
					if x + 1 <= view.position.x or x - 20 >= view.end.x or y + 2 <= view.position.y or y >= view.end.y:
						continue
					if ground is Callable and (ground.call(Vector2i(x, y)) as Vector2i).x == 0:
						continue
					var length := rnd((8 + _hash(key + 2.3) * 10) * sin(g * PI))
					for d in length:
						out[Vector2i(x - d, y + (1 if d > length / 2 else 0))] = "snow5" if d < 3 else "snow3"
					n += 1
	return n

# ---------------------------------------------------------------- dust
static func dust(out: Dictionary, t: int, view: Rect2i, reduced: bool, density: float) -> int:
	var k := 0.4 if reduced else 1.0
	var n := 0
	n += _layer(40 * k, density, 11, 96, 96, 1, 0, t, view, func(x: float, y: float, i: int) -> void:
		var sx := rnd(x)
		var sy := rnd(y + sin(t * TAU / 48 + i * 2) * 2)
		out[Vector2i(sx, sy)] = "earth5"; out[Vector2i(sx - 1, sy)] = "earth4")
	n += _layer(30 * k, density, 12, 192, 120, 2, 0, t, view, func(x: float, y: float, i: int) -> void:
		_stamp(out, rnd(x), rnd(y + sin(t * TAU / 32 + i * 2) * 3), CLUMP_BIG if i % 2 == 0 else CLUMP_SMALL, DUST_C))
	if reduced:
		return n
	n += _layer(8, density, 13, 384, 120, 4, 0, t, view, func(x: float, y: float, _i: int) -> void:
		var sx := rnd(x)
		var sy := rnd(y)
		for d in 10: out[Vector2i(sx - d, sy + (1 if d >= 6 else 0))] = "earth5" if d < 3 else "earth4")
	var x0 := view.position.x
	var y0 := view.position.y
	for gy in range(floori((y0 - 60) / float(DEVIL_TILE.y)), floori((y0 + view.size.y + 60) / float(DEVIL_TILE.y)) + 1):
		for gx in range(
			floori((x0 - 60) / float(DEVIL_TILE.x)),
			floori((x0 + view.size.x + 60) / float(DEVIL_TILE.x)) + 1
		):
			var cx := gx * DEVIL_TILE.x - 40 + float(t) / T * (DEVIL_TILE.x + 80)
			var by := gy * DEVIL_TILE.y + 120 + rnd(_hash(gx * 3.3 + gy * 5.9) * (DEVIL_TILE.y - 160))
			if cx > x0 - 20 and cx < x0 + view.size.x + 20 and by > y0 and by < y0 + view.size.y + 50:
				n += 16
			for kk in range(1, 17):
				var height := kk * 2.6
				var r := 2 + kk * 0.6
				var a := t * 0.6 + kk * 0.85
				var front := sin(a) > 0
				var x := rnd(cx + cos(a) * r + kk * 0.4)
				var y := rnd(by - height + sin(a) * r * 0.35)
				out[Vector2i(x, y)] = "earth5" if front else "earth3"
				out[Vector2i(x + 1, y)] = "earth4" if front else "earth3"
			for d in range(-5, 6):
				if posmod(d + t, 2) == 0:
					out[Vector2i(rnd(cx) + d, by + 1)] = "earth4"
					out[Vector2i(rnd(cx) + floori(d / 2.0), by)] = "earth5"
	return n

# ---------------------------------------------------------------- vapour
# # sources: world points of vents.
static func vapour(out: Dictionary, t: int, view: Rect2i, reduced: bool, sources: Array) -> int:
	var per := 1 if reduced else 3
	var n := 0
	for si in range(1, sources.size() + 1):
		var src: Vector2 = sources[si - 1]
		if not (
			src.x > view.position.x - 40 and src.x < view.end.x + 40 and src.y > view.position.y - 10 and src.y < view.end.y + 60
		):
			continue
		for j in range(1, per + 1):
			var P := 48
			var lt := posmod(t + floori((j - 1) * P / float(per)) + si * 7, P)
			var s := float(lt) / P
			var cx := src.x + sin(s * PI * 1.5 + si) * 3 + s * 6
			var cy := src.y - 2 - s * 40
			var r := 2.5 + s * 8
			var amount := 0.95 * (1 - s * s)
			var reach := floori(r) + 1
			for dy in range(-reach, reach + 1):
				for dx in range(-reach, reach + 1):
					var d2 := dx * dx + dy * dy * 1.5
					if d2 <= r * r:
						var x := rnd(cx + dx)
						var y := rnd(cy + dy)
						var edge := 1 - sqrt(d2) / (r + 0.01) * 0.55
						if BAYER[posmod(y, 4)][posmod(x, 4)] < amount * edge * 16:
							out[Vector2i(x, y)] = "snow5" if (d2 < r * r * 0.35 and dy <= 0) else "ink8"
			n += 1
	return n

# ---------------------------------------------------------------- rain
# # water: Callable(Vector2i) -> bool, or null for ground everywhere.
static func rain(out: Dictionary, t: int, view: Rect2i, reduced: bool, density: float, water: Variant) -> int:
	var P := 24
	var FALL := 18
	return _lives(45 if reduced else 110, density, P, 13.7, t, view, func(_c: int, _s: float, f: int, key: float, corner: Vector2i) -> void:
		var ex := corner.x + rnd(_hash(key) * LIFE_TILE.x)
		var ey := corner.y + rnd(_hash(key + 1.1) * LIFE_TILE.y)
		# Nothing of this drop reaches the view (the streak starts up to 27 right and 116 above where it lands).
		if ex + 30 < view.position.x or ex - 6 >= view.end.x or ey + 4 < view.position.y or ey - 118 >= view.end.y: return
		if f < FALL:
			var left := FALL - f
			var x := ex + rnd(left * 1.5)
			var y := ey - left * 6
			out[Vector2i(x, y)] = "ice5"
			out[Vector2i(x - 1, y)] = "ice4"
			for d in range(1, 9): out[Vector2i(x + rnd(d * 0.25), y - d)] = "snow4" if d <= 3 else "snow3"
			return
		var k := f - FALL
		if k > 4 or (reduced and k > 1): return
		if water is Callable and water.call(Vector2i(ex, ey)):
			if k == 0: out[Vector2i(ex, ey)] = "snow5"; out[Vector2i(ex, ey - 1)] = "ice5"
			elif k <= 4:
				var r := k + 1
				var m := 8 + k * 2
				for a in m: out[Vector2i(ex + rnd(cos(a * TAU / m) * r), ey + rnd(sin(a * TAU / m) * r * 0.5))] = "ice5" if k <= 2 else "ice4"
		else:
			if k == 0:
				out[Vector2i(ex, ey)] = "ice5"; out[Vector2i(ex - 1, ey - 1)] = "snow5"; out[Vector2i(ex + 1, ey - 1)] = "snow5"; out[Vector2i(ex, ey - 2)] = "snow5"
			elif k == 1:
				out[Vector2i(ex - 2, ey - 2)] = "snow5"; out[Vector2i(ex + 2, ey - 2)] = "snow5"; out[Vector2i(ex - 1, ey - 3)] = "snow4"; out[Vector2i(ex + 1, ey - 3)] = "snow4"
			elif k == 2:
				out[Vector2i(ex - 3, ey - 2)] = "snow4"; out[Vector2i(ex + 3, ey - 2)] = "snow4"
			elif k == 3:
				out[Vector2i(ex - 4, ey - 1)] = "snow3"; out[Vector2i(ex + 4, ey - 1)] = "snow3")

# ---------------------------------------------------------------- bubbles
# # sources: world points of the openings of props that hold boiling water (as vapour has vents).
static func bubbles(out: Dictionary, t: int, view: Rect2i, reduced: bool, sources: Array) -> int:
	var P := 32
	var per := 2 if reduced else 4
	var n := 0
	for si in range(1, sources.size() + 1):
		var src: Vector2 = sources[si - 1]
		if not (
			src.x > view.position.x - 20 and src.x < view.end.x + 20 and src.y > view.position.y - 10 and src.y < view.end.y + 20
		):
			continue
		for j in range(1, per + 1):
			var at := t + floori((j - 1) * P / float(per)) + si * 5
			var f := posmod(at, P)
			var s := float(f) / P
			var life := posmod(floori(at / float(P)), T / P)
			var key := si * 13.1 + j * 3.7 + life * 1.9
			var bx := src.x + rnd((_hash(key) - 0.5) * 12)
			var by := src.y + rnd((_hash(key + 0.5) - 0.5) * 4)
			var y := by - rnd(f * 0.35)
			if s < 0.25:
				out[Vector2i(bx, y)] = "snow5"
				out[Vector2i(bx + 1, y)] = "ice5"
				out[Vector2i(bx, y + 1)] = "ice4"
				out[Vector2i(bx + 1, y + 1)] = "ice4"
			elif s < 0.7:
				_stamp(out, bx, y, RING[0 if s < 0.45 else 1], ICE_C)
			elif s < 0.8:
				for p: Vector2i in POP:
					out[Vector2i(bx + p.x, y + p.y)] = "snow5"
			elif not reduced:
				var r := 3 + (s - 0.8) * 20
				for a in 16:
					out[
						Vector2i(bx + rnd(cos(a * TAU / 16) * r), y + rnd(sin(a * TAU / 16) * r * 0.5))
					] = "ice5" if s < 0.9 else "ice4"
			n += 1
	return n

# ---------------------------------------------------------------- frost
# # frozen: Callable(Vector2i) -> bool, or null for anywhere.
static func frost(out: Dictionary, t: int, view: Rect2i, reduced: bool, density: float, frozen: Variant) -> int:
	var k := 0.4 if reduced else 1.0
	var n := _layer(60 * k, density, 31, 160, 48, 0, 0.5, t, view, func(x: float, y: float, i: int) -> void:
		var sx := rnd(x + sin(t * TAU / 96 + i) * 4)
		var sy := rnd(y)
		if i % 2 == 0: _stamp(out, sx, sy, CRYSTAL, ICE_C)
		else: out[Vector2i(sx, sy)] = "ice5")
	return n + _lives(40 * k, density, 24, 9.7, t, view, func(_c: int, _s: float, f: int, key: float, corner: Vector2i) -> void:
		var stage: int = 2 if reduced else (GLINT_STAGES[f] if f < GLINT_STAGES.size() else 0)
		if stage == 0: return # resting: no glint, so no need to find where it would be
		var at := Vector2i.ZERO
		var found := false
		for attempt in 9:
			var x := corner.x + rnd(_hash(key + attempt) * LIFE_TILE.x)
			var y := corner.y + rnd(_hash(key + attempt + 0.3) * LIFE_TILE.y)
			if not frozen is Callable or frozen.call(Vector2i(x, y)): at = Vector2i(x, y); found = true; break
		if not found: return
		_stamp(out, at.x, at.y, GLINT[stage - 1], ICE_C))
