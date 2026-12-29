class_name CubeSurface
extends RefCounted
## Paints the ground as pixel tiles, one art pixel per world unit, into page images.
## Heights and edges are read from the authoritative floors. Painting never grants or removes support.
## Whole cells use autotiled sheets. Cells cut by a floor edge are painted column by column, so the
## drawn edge is exactly the edge of the floor.

const GRID = preload("res://Scripts/World/Terrain/terrain_relief.gd")
const RIVERS = preload("res://Scripts/World/Terrain/river_course.gd")

const HALF := [Vector2(0, -10), Vector2(20, 0), Vector2(0, 10), Vector2(-20, 0)]
const ROAD_BIN := 256.0
const PAGE := Vector2i(768, 384)

## The tallest ground that can be drawn above its own place.
const REACH := 440

## Floors this close can touch the cells of a page or their neighbour lookups.
const PAGE_MARGIN := 64.0

## Raise after any change to the painter or the tiles, then run tools/world/terrain_bake/bake.gd.
const BAKE_VERSION := 13 # a new number throws away old baked pages, so they are painted again
const BAKE_DIR := "res://assets/world/terrain_bake_v3/"
const SHEETS := "res://assets/pixel_v1/terrain/"
const SETS := [
	"cap", "patch_a", "patch_b", "over", "path", "path_over", "foot", "edge", "side", "corner", "ramp",
	"decal"
]
const SHARED := [
	"water_cap", "water_deep", "water_reflect", "water_over", "bridge_cap", "channel_cap", "channel_side",
	"channel_foot", "band_snow_thin", "band_thaw_over", "band_grass_melt", "band_worn", "band_gravel",
	"band_kerb_edge"
]

## Near another zone a cell takes a band cap instead of its plain cap. Keyed by the biome the cell shows > the biome
## across the border, then by the distance to the border in cells (1, 2, 3).
const BANDS := {
	"snow>grass": ["band_snow_thin", "band_snow_thin", ""],
	"grass>snow": ["band_grass_melt", "band_grass_melt", ""],
	"grass>lab": ["band_gravel", "band_worn", "band_worn"],
	"lab>grass": ["", "", ""]}

## Only snow and grass interlock across their border; grass and the lab floor meet at a kerb.
const INTERLOCK := ["snow", "grass"]
const NE := 1
const SE := 2
const SW := 4
const NW := 8
const SIDES := {NE: Vector2i(0, -1), SE: Vector2i(1, 0), SW: Vector2i(0, 1), NW: Vector2i(-1, 0)}
const OPPOSITE := {NE: SW, SE: NW, SW: NE, NW: SE}
const NONE := -999
const WATER := -20

## Patch noise levels, from which a cell belongs to a warm or a cool patch.
const WARM := {"snow": .34, "grass": .38, "lab": .28}
const COOL := {"snow": -.38, "grass": -.42, "lab": -.30}
const EMPTY := 0
const WHOLE := 1
const CUT := 2

## Which biome creeps over which at a border.
const RANK := {"snow": 3, "grass": 2, "lab": 1}
const LIGHT := {"snow": Color("fcfdf5"), "grass": Color("d6e489"), "lab": Color("e9e7db")}
const TREAD := {"snow": Color("e6cf9f"), "grass": Color("e6cf9f"), "lab": Color("a0a7a1")}
const WOOD := [Color("e6cf9f"), Color("bd9870"), Color("8f6a50"), Color("8f6a50"), Color("574739"), Color("3a1f24")]
const SHORE := [Color("0d2f57"), Color("0d2f57"), Color("0d2f57"), Color("1b5c7a")]
const FOAM := Color("b4f5e3")

var models: Array = []
var biomes: Array = []
var routes: Array = []
var road_bins: Dictionary = {}

## Baked pages: page -> {signature of its floors -> record}. Read only while playing.
var pages: Dictionary = {}
var stats: Dictionary = {}
var dirty := true
var bake_loaded := false

## Counts the changes to what a paint reads: refresh() (its caches of what each cell holds change only then),
## configure() and set_routes() (the floors and the roads). A reader can keep its own answers until this moves (the
## weather's water map and the terrain cover in cover_fade.gd do).
var generation := 0
var _roads_ready := false
var _patches := FastNoiseLite.new()
var _border := FastNoiseLite.new()
var _info: Dictionary = {}
var _raw: Dictionary = {}
var _kinds: Dictionary = {}
var _bands: Dictionary = {}
var _shallow: Dictionary = {}

## The land bridges (river_course.gd): cell -> the bridge on it, cell -> the bridge whose trail it leads to, and the small
## things that grow on the edges.
var _arches: Dictionary = {}
var _leads: Dictionary = {}
var _tufts: Dictionary = {}
static var _tiles: Dictionary = {}
static var _head := PackedInt32Array()
static var _foot := PackedInt32Array()

## A whole cell with two neighbouring sides open to lower ground sticks out as a tooth. One tooth is a corner and stays.
## A tooth beside another of the same kind along the edge is part of a row of V teeth: its cap is cut back to its middle
## line, and the lower ground of each open side fills the rest, so the row becomes one straight edge. Paint only:
## support and collision still come from the floors.
const TEETH := {
	"S": [SW, SE, Vector2i(1, -1)],
	"N": [NE, NW, Vector2i(1, -1)],
	"E": [NE, SE, Vector2i(1, 1)],
	"W": [NW, SW, Vector2i(1, 1)]
}

## A cliff that runs up the screen is a staircase of diamond tips, which read as a row of identical sharp teeth. Each
## exposed west or east tip gets its own shape from the cell's seed: about a third stay sharp, the rest are rounded off
## or broken back to rock, so the edge reads as weathered ground. Paint only; support and collision come from the floors
## and do not change.
static var _rock_looks: Dictionary = {}

## A path cell whose neighbour behind is the same path one cube higher could be drawn as a ramp. Ramps are off:
## every step is drawn as a cube with its wall, which reads more clearly. Walking is unchanged: it follows the floors.
const RAMPS := false

# ---------------------------------------------------------------- the land bridges

## How far beyond its shores a bridge shapes the trail that leads to it, in steps of river_course.gd.
const LEAD := 20.0

## Under a land bridge: the edge of the dark, the dark, and its shadow on the water.
const UNDER := [Color("14141f"), Color("0d2f57"), Color("0d2f57")]
const SHADE := Color(.078, .078, .122, .42)
const BELLY := {"snow": Color("3a1f24"), "grass": Color("3a1f24"), "lab": Color("434a58")}

## What hangs under a bridge: icicles, or roots.
const HANG := {"snow": [Color("b4f5e3"), Color("6cc6cf")], "grass": [Color("4a8c4a"), Color("1f6247")]}

func _init() -> void:
	_patches.seed = 19017
	_patches.frequency = .05
	_border.seed = 4021
	_border.frequency = .16
	if _head.is_empty():
		for x in 40:
			# A cap is 2,6..38,38..6,2 pixels wide, so columns 0 and 39 are empty.
			var u: int = x if x < 20 else 39 - x
			_head.append(9 - (u - 1) / 2 if u > 0 else 10)
			_foot.append(10 + (u - 1) / 2 if u > 0 else 9)

func configure(values: Array, kinds: Array) -> void:
	generation += 1 # What a paint reads has changed (see generation)
	models = values
	biomes = kinds
	dirty = true
	pages.clear()
	_roads_ready = false
	routes.resize(models.size())
	for i in routes.size():
		if routes[i] == null:
			routes[i] = []

func set_routes(index: int, values: Array) -> void:
	generation += 1 # The roads a paint reads have changed (see generation)
	routes[index] = values
	dirty = true
	pages.clear()
	_roads_ready = false

# ---------------------------------------------------------------- bake

func bake_signature() -> String:
	# Actual generated geometry, not resource paths: also valid in compiled Android packs.
	# Floors change as puzzles are solved, so each page signs its own floors instead.
	var parts: Array = [BAKE_VERSION, biomes, routes]
	for model in models:
		parts.append_array([model.data, model.relief.columns])
	return _sha(var_to_bytes(parts))

func bake_path() -> String:
	return BAKE_DIR + ("campaign" if models.size() > 1 else str(biomes[0])) + ".res"

static func _sha(bytes: PackedByteArray) -> String:
	var context := HashingContext.new()
	context.start(HashingContext.HASH_SHA256)
	context.update(bytes)
	return context.finish().hex_encode()

func restore_bake() -> bool:
	if not ResourceLoader.exists(bake_path()):
		return false
	var resource = load(bake_path())
	if resource == null or resource.get_meta("signature", "") != bake_signature():
		return false
	var cached: Variant = resource.get_meta("pages", {})
	if not cached is Dictionary or cached.is_empty():
		return false
	for states in cached.values():
		if not states is Dictionary:
			return false
		for record in states.values():
			if not record is Dictionary or not record.get("image") is PackedByteArray \
					or not record.get("water") is PackedInt32Array:
				return false
	pages = cached
	bake_loaded = true
	return true

func bake_resource() -> Resource:
	var resource := Resource.new()
	resource.set_meta("signature", bake_signature())
	resource.set_meta("pages", pages)
	return resource

## Packs the exported sheets into one resource, so an exported game needs no loose images.
static func pack_tiles() -> Resource:
	var packed := {}
	for biome in ["snow", "grass", "lab"]:
		for part in SETS:
			packed[biome + "_" + part] = null
	for part in SHARED:
		packed[part] = null
	for name in packed:
		var image := Image.load_from_file(ProjectSettings.globalize_path(SHEETS + name + ".png"))
		image.convert(Image.FORMAT_RGBA8)
		packed[name] = image
	var resource := Resource.new()
	resource.set_meta("sheets", packed)
	return resource

static func tiles() -> Dictionary:
	if _tiles.is_empty():
		var path := BAKE_DIR + "tiles.res"
		_tiles = load(path).get_meta("sheets") if ResourceLoader.exists(path) else pack_tiles().get_meta("sheets")
		# A packed set from before a sheet was added: take the loose sheets instead.
		if SHARED.any(func(name: String) -> bool: return not _tiles.has(name)):
			_tiles = pack_tiles().get_meta("sheets")
	return _tiles

# ---------------------------------------------------------------- pages

## Signature of the visible floors each page can draw.
func current_signatures() -> Dictionary:
	var result: Dictionary = {}
	for index in models.size():
		var model: RefCounted = models[index]
		for floor in model.floors:
			if (floor.conditional and not model.science_open) or floor.get("unpainted", false):
				continue
			var box: Rect2 = floor.bounds.grow(PAGE_MARGIN)
			box = box.expand(box.position - Vector2(0, REACH))
			var mark := hash([index, floor.kind, float(floor.height), floor.polygon])
			for x in range(floori(box.position.x / PAGE.x), floori(box.end.x / PAGE.x) + 1):
				for y in range(floori(box.position.y / PAGE.y), floori(box.end.y / PAGE.y) + 1):
					var key := Vector2i(x, y)
					result[key] = hash([result.get(key, 0), mark])
	return result

## Signatures of the pages as they are now. The caches of the painter are dropped, because floors may have changed.
func refresh() -> Dictionary:
	var started := Time.get_ticks_msec()
	generation += 1
	if dirty and not restore_bake():
		pages.clear()
		bake_loaded = false
	dirty = false
	_info.clear()
	_raw.clear()
	_kinds.clear()
	_shallow.clear()
	_bands.clear()
	var wanted := current_signatures()
	var kept := 0
	for page in wanted:
		if not record(page, wanted[page]).is_empty():
			kept += 1
	stats = {
		"pages": wanted.size(),
		"baked": kept,
		"to_paint": wanted.size() - kept,
		"refresh_ms": Time.get_ticks_msec() - started
	}
	return wanted

## The baked page for these floors, or nothing.
func record(page: Vector2i, signature: int) -> Dictionary:
	return pages.get(page, {}).get(signature, {})

## Paints one page for the bake.
func bake_page(page: Vector2i, signature: int) -> Dictionary:
	var job := begin(page)
	while not advance(job, 1000000):
		pass
	var image: Image = job.image
	var baked := {
		"image": PackedByteArray() if image.is_invisible() else image.save_webp_to_buffer(false),
		"water": job.water
	}
	if not pages.has(page):
		pages[page] = {}
	pages[page][signature] = baked
	return baked

func begin(page: Vector2i) -> Dictionary:
	_prepare_roads()
	_info.clear()
	_raw.clear()
	_kinds.clear()
	_shallow.clear()
	_bands.clear()
	var rect := Rect2i(page * PAGE, PAGE)
	var image := Image.create(PAGE.x, PAGE.y, false, Image.FORMAT_RGBA8)
	_arch_shade(image, rect)
	return {"page": page, "rect": rect, "image": image, "water": PackedInt32Array(),
		"row": ceili((rect.position.y - 40) / 10.0), "last": floori((rect.end.y + REACH + 10) / 10.0)}

## Paints rows from back to front until the time is used. Returns true when the page is complete.
func advance(job: Dictionary, budget_usec: int) -> bool:
	var until := Time.get_ticks_usec() + budget_usec
	var rect: Rect2i = job.rect
	while job.row <= job.last:
		var s: int = job.row
		for d in range(floori((rect.position.x - 20) / 20.0), ceili((rect.end.x + 20) / 20.0) + 1):
			if posmod(d + s, 2) != 0:
				continue
			_paint_cell(job, Vector2i((s + d) >> 1, (s - d) >> 1))
		job.row += 1
		_apply_fillets(job, false)
		if Time.get_ticks_usec() >= until:
			if job.row > job.last:
				_apply_fillets(job, true)
			return job.row > job.last
	_apply_fillets(job, true)
	return true

## Fillets wait until the two rows in front of their cell are painted, so ground there cannot cover them.
func _apply_fillets(job: Dictionary, all: bool) -> void:
	var queue: Array = job.get("fillets", [])
	while not queue.is_empty() and (all or int(queue[0][0]) < int(job.row) - 2):
		var item: Array = queue.pop_front()
		_fillet(job, item[1], item[2], item[3], item[4], item[5])
	var faces: Array = job.get("faces", [])
	while not faces.is_empty() and (all or int(faces[0][0]) < int(job.row) - 2):
		var face: Array = faces.pop_front()
		_dot(job, face[1], face[2], face[3])

# ---------------------------------------------------------------- what stands where

func _road(points: Array, model: RefCounted) -> void:
	for i in range(1, points.size()):
		var a: Vector2 = model.v(points[i - 1])
		var b: Vector2 = model.v(points[i])
		var box := Rect2(a, Vector2.ZERO).expand(b).grow(140)
		for x in range(floori(box.position.x / ROAD_BIN), floori(box.end.x / ROAD_BIN) + 1):
			for y in range(floori(box.position.y / ROAD_BIN), floori(box.end.y / ROAD_BIN) + 1):
				var key := Vector2i(x, y)
				if not road_bins.has(key):
					road_bins[key] = []
				road_bins[key].append([a, b])

func _prepare_roads() -> void:
	if _roads_ready:
		return
	road_bins.clear()
	_roads_ready = true
	for i in models.size():
		var model: RefCounted = models[i]
		for branch in model.data.local_branches:
			_road(branch.points, model)
		for trail in model.data.trails:
			_road(trail.sampled_points, model)
		for source in model.data.get("sources", []):
			for portal in source.portal_routes:
				_road(portal.points, model)
		for chamber in model.data.get("chambers", []):
			_road(chamber.service_loop, model)
		for route in routes[i]:
			_road(route.points, model)
	_prepare_arches()

func _on_road(point: Vector2) -> bool:
	var distance := INF
	for segment in road_bins.get(Vector2i(floori(point.x / ROAD_BIN), floori(point.y / ROAD_BIN)), []):
		distance = minf(
			distance,
			point.distance_to(Geometry2D.get_closest_point_to_segment(point, segment[0], segment[1]))
		)
	return distance < 52.0 + _patches.get_noise_2d(point.x * .16, point.y * .16) * 22.0

## What covers one cell: nothing, one height everywhere, or a cut with a height per pixel.
func info(cell: Vector2i) -> Dictionary:
	var known: Variant = _info.get(cell)
	if known != null:
		return known
	var result := _straighten(cell, _raw_info(cell))
	_info[cell] = result
	return result

## What the floors give a cell, before edges are straightened.
func _raw_info(cell: Vector2i) -> Dictionary:
	var known: Variant = _raw.get(cell)
	if known != null:
		return known
	var result := _look(cell)
	_raw[cell] = result
	return result

func _tooth(cell: Vector2i) -> String:
	var data := _raw_info(cell)
	if data.k != WHOLE or data.deck:
		return ""
	var lower := 0
	for bit: int in SIDES:
		var side := _raw_info(cell + SIDES[bit])
		if side.k == EMPTY or (side.k == WHOLE and side.h < data.h):
			lower |= bit
	# Open on three or four sides, the cell is part of a thin wall or a point: it keeps its shape.
	if [0, 1, 1, 2, 1, 2, 2, 3, 1, 2, 2, 3, 2, 3, 3, 4][lower] != 2:
		return ""
	for kind: String in TEETH:
		if lower & TEETH[kind][0] and lower & TEETH[kind][1]:
			return kind
	return ""

func _straighten(cell: Vector2i, data: Dictionary) -> Dictionary:
	if data.k != WHOLE or data.deck:
		return data
	var kind := _tooth(cell)
	if kind == "":
		return data
	var step: Vector2i = TEETH[kind][2]
	if _tooth(cell + step) != kind and _tooth(cell - step) != kind:
		return data
	# The foot or head of a ramp keeps its shape.
	for bit in [NE, NW, SE, SW]:
		var next: Vector2i = cell + SIDES[bit]
		var side := _raw_info(next)
		if side.k == WHOLE and absi(side.h - data.h) == 20 and _on_road(GRID.center(next)) \
				and _on_road(GRID.center(cell)):
			return data
	var low := {}
	for bit: int in SIDES:
		var side := _raw_info(cell + SIDES[bit])
		low[bit] = side.h if side.k == WHOLE else NONE
	var heights := PackedInt32Array()
	heights.resize(800)
	heights.fill(NONE)
	var decks := PackedByteArray()
	decks.resize(800)
	for y in 20:
		var half := 2 * y + 1 if y < 10 else 2 * (19 - y) + 1
		for x in range(20 - half, 20 + half):
			var keep: bool
			var fill: int
			match kind:
				"S":
					keep = y <= 9
					fill = low[SW] if x < 20 else low[SE]
				"N":
					keep = y >= 10
					fill = low[NW] if x < 20 else low[NE]
				"E":
					keep = x <= 20
					fill = low[NE] if y < 10 else low[SE]
				_:
					keep = x >= 19
					fill = low[NW] if y < 10 else low[SW]
			heights[y * 40 + x] = data.h if keep else fill
	return {
		"k": CUT,
		"h": data.h,
		"deck": false,
		"mi": data.mi,
		"heights": heights,
		"decks": decks,
		"boards": 0,
		"straight": kind,
		"low": low,
		"bed": data.get("bed", false)
	}

func _look(cell: Vector2i) -> Dictionary:
	var at: Vector2 = GRID.center(cell)
	var box := Rect2(at - Vector2(20, 10), Vector2(40, 20))
	var found: Array = []
	var best := {}
	for index in models.size():
		var model: RefCounted = models[index]
		var seen := {}
		for bin in model.cells(box):
			for id in model.floor_bins.get(bin, []):
				if seen.has(id):
					continue
				seen[id] = true
				var floor: Dictionary = model.floors[id]
				if (floor.conditional and not model.science_open) or floor.get("unpainted", false):
					continue
				if not floor.bounds.intersects(box):
					continue
				var inside := 0
				for p: Vector2 in HALF:
					if Geometry2D.is_point_in_polygon(at + p * .985, floor.polygon):
						inside += 1
				var centre := Geometry2D.is_point_in_polygon(at, floor.polygon)
				if inside == 0 and not centre:
					var diamond := PackedVector2Array()
					for p: Vector2 in HALF:
						diamond.append(at + p)
					if Geometry2D.intersect_polygons(diamond, floor.polygon).is_empty():
						continue
				var entry := {
					"h": roundi(model.surface_height(floor, at)),
					"floor": floor,
					"mi": index,
					"all": inside == 4 and centre,
					"centre": centre,
					"deck": floor.kind == "bridge" and not floor.has("arch"),
					"bed": floor.kind == "channel"
				}
				found.append(entry)
				# Land wins over a deck at the same height: planks show only over water.
				if entry.all \
						and (best.is_empty() or entry.h > best.h or (entry.h == best.h and best.deck and not entry.deck)):
					best = entry
	if found.is_empty():
		return {"k": EMPTY, "h": WATER}
	var top: int = NONE
	for entry in found:
		top = maxi(top, entry.h)
	# A deck that meets land at its own height ends at the shore line, pixel by pixel.
	var shore := false
	if not best.is_empty() and best.deck:
		for entry in found:
			if entry.h == best.h and not entry.deck:
				shore = true
	if not best.is_empty() and best.h == top and not shore:
		return _whole(best)
	if best.is_empty() or shore:
		# Several pieces of one height may fill the cell together.
		var left: Array = [
			PackedVector2Array([at + HALF[0] * .985, at + HALF[1] * .985, at + HALF[2] * .985, at + HALF[3] * .985])
		]
		var even := true
		for entry in found:
			if shore and entry.deck:
				continue
			# Planks and land together never make one whole cell: the line between them stays exact.
			if entry.h != top or entry.deck != found[0].deck and not shore:
				even = false
			var next: Array = []
			for piece in left:
				next.append_array(Geometry2D.clip_polygons(piece, entry.floor.polygon))
			left = next
		var area := 0.0
		for piece in left:
			area += absf(_area(piece))
		if even and area < 1.0:
			var owner: Dictionary = {}
			for entry in found:
				if shore and entry.deck:
					continue
				if owner.is_empty() or (entry.centre and not entry.deck) or (owner.deck and not entry.deck):
					owner = entry
			return _whole(owner)
	found.sort_custom(func(p, q): return p.h < q.h if p.h != q.h else (p.deck and not q.deck))
	var heights := PackedInt32Array()
	heights.resize(800)
	heights.fill(NONE)
	var decks := PackedByteArray()
	decks.resize(800)
	var filled := 0
	for entry in found:
		for piece: PackedVector2Array in Geometry2D.intersect_polygons(
			PackedVector2Array([box.position, box.position + Vector2(40, 0), box.end, box.position + Vector2(0, 20)]),
			entry.floor.polygon
		):
			_raster(piece, box.position, heights, decks, entry.h, _ground(entry))
	var main: int = NONE
	for i in 800:
		if heights[i] != NONE:
			filled += 1
			main = maxi(main, heights[i])
	if filled == 0:
		return {"k": EMPTY, "h": WATER}
	var owner: Dictionary = found[-1]
	if filled == 400:
		var same := true
		for i in 800:
			if heights[i] != NONE and (heights[i] != main or decks[i] != _ground(owner)):
				same = false
				break
		if same:
			return _whole(owner)
	var planks := 0
	for entry in found:
		if entry.deck:
			planks = _boards(entry.floor)
	return {
		"k": CUT,
		"h": main,
		"deck": owner.deck,
		"mi": owner.mi,
		"heights": heights,
		"decks": decks,
		"boards": planks,
		"bed": owner.get("bed", false)
	}

## What a pixel of a cut cell shows: 0 land, 1 planks, 2 the dry bed of a channel.
static func _ground(entry: Dictionary) -> int:
	return 1 if entry.deck else (2 if entry.get("bed", false) else 0)

func _whole(entry: Dictionary) -> Dictionary:
	return {
		"k": WHOLE,
		"h": entry.h,
		"deck": entry.deck,
		"mi": entry.mi,
		"boards": _boards(entry.floor) if entry.deck else 0,
		"bed": entry.get("bed", false)
	}

## Boards lie across the longest side of a deck. First frame of the matching set.
static func _boards(floor: Dictionary) -> int:
	var long := Vector2.ZERO
	for i in floor.polygon.size():
		var edge: Vector2 = floor.polygon[(i + 1) % floor.polygon.size()] - floor.polygon[i]
		if edge.length() > long.length():
			long = edge
	return 0 if absf(long.dot(Vector2(2, 1))) >= absf(long.dot(Vector2(2, -1))) else 4

static func _area(p: PackedVector2Array) -> float:
	var sum := 0.0
	for i in p.size():
		sum += p[i].cross(p[(i + 1) % p.size()])
	return sum * .5

## Marks the pixels of the diamond whose centres lie in the polygon.
static func _raster(
	polygon: PackedVector2Array,
	origin: Vector2,
	heights: PackedInt32Array,
	decks: PackedByteArray,
	h: int,
	deck: int
) -> void:
	var n := polygon.size()
	for y in 20:
		var line := origin.y + y + .5
		var cross: Array = []
		for i in n:
			var a := polygon[i]
			var b := polygon[(i + 1) % n]
			if (a.y <= line) != (b.y <= line):
				cross.append(a.x + (line - a.y) / (b.y - a.y) * (b.x - a.x) - origin.x)
		cross.sort()
		var half := 2 * y + 1 if y < 10 else 2 * (19 - y) + 1
		for k in range(0, cross.size() - 1, 2):
			for x in range(maxi(20 - half, ceili(cross[k] - .5)), mini(19 + half, ceili(cross[k + 1] - .5) - 1) + 1):
				heights[y * 40 + x] = h
				decks[y * 40 + x] = deck

## The cell whose drawn cap owns this pixel.
static func owner(x: int, y: int) -> Vector2i:
	var s := floori(y / 10.0)
	for row in [s, s + 1, s - 1]:
		var inner: int = y - row * 10 + 10
		if inner < 0 or inner > 19:
			continue
		var half: int = 2 * inner + 1 if inner < 10 else 2 * (19 - inner) + 1
		# Centres of this row stand 40 apart.
		var d := roundi((x + .5) / 20.0)
		for column in [d, d - 1, d + 1]:
			if posmod(column + row, 2) != 0:
				continue
			var left: int = x - column * 20 + 20
			if left >= 20 - half and left <= 19 + half:
				return Vector2i((row + column) >> 1, (row - column) >> 1)
	return GRID.cell_at(Vector2(x + .5, y + .5))

func height_at(x: int, y: int) -> int:
	var cell := owner(x, y)
	var data := info(cell)
	if data.k == WHOLE:
		return data.h
	if data.k == EMPTY:
		return NONE
	var at: Vector2 = GRID.center(cell)
	return data.heights[(y - int(at.y) + 10) * 40 + x - int(at.x) + 20]

func deck_at(x: int, y: int) -> bool:
	var cell := owner(x, y)
	var data := info(cell)
	if data.k == WHOLE:
		return data.deck
	if data.k == EMPTY:
		return false
	var at: Vector2 = GRID.center(cell)
	return data.decks[(y - int(at.y) + 10) * 40 + x - int(at.x) + 20] == 1

static func scatter(c: Vector2i, salt: int) -> int:
	var h := (c.x * 374761393 + c.y * 668265263 + salt * 974634777) & 0x7fffffff
	h = ((h ^ (h >> 13)) * 1274126177) & 0x7fffffff
	return h >> 8

## Biome of a cell. Near a snow and grass border it wanders by up to three cells, so there is no straight line. Grass
## and the lab floor do not wander; they meet at a kerb.
func biome_of(cell: Vector2i, data: Dictionary) -> String:
	if models.size() < 2:
		return biomes[0]
	var own: int = data.mi
	for d in range(1, 4):
		for side: Vector2i in SIDES.values():
			var other := info(cell + side * d)
			if other.k == EMPTY or other.mi == own:
				continue
			if not (biomes[own] in INTERLOCK and biomes[other.mi] in INTERLOCK):
				return biomes[own]
			if _border.get_noise_2d(cell.x, cell.y) > [.05, .25, .42][d - 1]:
				return biomes[other.mi]
			return biomes[own]
	return biomes[own]

## The band sheet of a cell near another zone, or "". The width wanders by a cell with the border noise.
func band_of(cell: Vector2i, data: Dictionary) -> String:
	var known: Variant = _bands.get(cell)
	if known != null:
		return known
	var result := ""
	if models.size() > 1 and data.k != EMPTY:
		var own: int = data.mi
		for d in range(1, 4):
			var other := -1
			for side: Vector2i in SIDES.values():
				var next := _raw_info(cell + side * d)
				if next.k != EMPTY and next.mi != own:
					other = next.mi
					break
			# Where the border runs up the screen the cells of one row touch only at their corners, so a strip one cell
			# wide breaks into a chain of diamonds. Across a kerb a cell that meets the other zone at a corner counts
			# as next to it, which keeps the gravel strip whole.
			if other < 0:
				for corner_step: Vector2i in [Vector2i(1, 1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(-1, -1)]:
					var next := _raw_info(cell + corner_step * d)
					if next.k != EMPTY and next.mi != own \
							and not (biomes[own] in INTERLOCK and biomes[next.mi] in INTERLOCK):
						other = next.mi
						break
			if other < 0:
				continue
			var shown := biome_of(cell, data)
			var across: String = biomes[other] if shown == biomes[own] else biomes[own]
			var row: Array = BANDS.get(shown + ">" + across, ["", "", ""])
			var n := _border.get_noise_2d(cell.x, cell.y)
			var step := clampi(d - 1 + (1 if n > .3 else (-1 if n < -.3 else 0)), 0, 2)
			# The kerb always has gravel against it; the noise only widens the strip, never opens a gap in it.
			if not (shown in INTERLOCK and across in INTERLOCK) and d == 1:
				step = 0
			result = row[step]
			break
	_bands[cell] = result
	return result

## deck, path, a (warm patch), b (cool patch) or plain.
func kind_of(cell: Vector2i, data: Dictionary) -> String:
	var known: Variant = _kinds.get(cell)
	if known != null:
		return known
	var result := "plain"
	if data.k != EMPTY:
		if data.deck:
			result = "deck"
		elif data.get("bed", false):
			result = "bed"
		else:
			var at: Vector2 = GRID.center(cell)
			var trail := _arch_kind(cell, at)
			if trail != "":
				result = trail
			elif _on_road(at):
				result = "path"
			else:
				var n := _patches.get_noise_2d(cell.x, cell.y)
				var land: String = biomes[data.mi]
				result = "a" if n > WARM[land] else ("b" if n < COOL[land] else "plain")
				if result != "plain" and not _patch_holds(cell, n > 0.0, data.mi):
					result = "plain"
	_kinds[cell] = result
	return result

## A patch needs company and keeps away from a border of two biomes.
func _patch_holds(cell: Vector2i, warm: bool, mi: int) -> bool:
	var same := 0
	for side: Vector2i in SIDES.values():
		var n := _patches.get_noise_2d(cell.x + side.x, cell.y + side.y)
		if (n > WARM[biomes[mi]]) if warm else (n < COOL[biomes[mi]]):
			same += 1
		for d in [2, 4]:
			var far := info(cell + side * d)
			if far.k != EMPTY and far.mi != mi:
				return false
	return same >= 2

# ---------------------------------------------------------------- painting

func _stamp(job: Dictionary, name: String, frame: int, at: Vector2i) -> void:
	var sheet: Image = tiles()[name]
	var tall := 24 if name.ends_with("over") or name.ends_with("foot") or name.ends_with("edge") else (
		40 if name.ends_with("side") or name.ends_with("corner") or name.ends_with("ramp") or name.ends_with("decal") else 20
	)
	job.image.blend_rect(sheet, Rect2i((frame % 8) * 40, (frame / 8) * tall, 40, tall), at - job.rect.position)

func _dot(job: Dictionary, x: int, y: int, colour: Color) -> void:
	x -= job.rect.position.x
	y -= job.rect.position.y
	if x >= 0 and y >= 0 and x < job.image.get_width() and y < job.image.get_height():
		job.image.set_pixel(x, y, colour)

func _paint_cell(job: Dictionary, cell: Vector2i) -> void:
	var data := info(cell)
	var at := Vector2i(GRID.center(cell))
	# Under a land bridge the water goes on.
	if data.k != WHOLE or _arches.has(cell):
		_paint_water(job, cell, at)
	if data.k == EMPTY:
		return
	if at.y - data.h - 30 > job.rect.end.y:
		return
	if data.k == CUT:
		_paint_cut(job, cell, at, data)
	else:
		_paint_whole(job, cell, at, data)
	if _arches.has(cell):
		_dress_arch(job, cell, at, data)

func _paint_whole(job: Dictionary, cell: Vector2i, at: Vector2i, data: Dictionary) -> void:
	var h: int = data.h
	var corner := at - Vector2i(20, 10 + h)
	var biome := biome_of(cell, data)
	var kind := kind_of(cell, data)
	var lower := 0
	var higher := 0
	var climbed := 0
	var other_kind := 0
	var other_biome := {}
	var cut := 0
	for bit: int in SIDES:
		var next: Vector2i = cell + SIDES[bit]
		var side := info(next)
		if side.k == CUT:
			cut |= bit
			if side.h == h and kind != "deck" and not side.deck and kind_of(next, side) != kind:
				other_kind |= bit
			continue
		if side.k == EMPTY or side.h < h:
			# A ramp climbs to this edge: it has no lip.
			lower |= bit
			if side.k == WHOLE and side.h == h - 20 and _ramp(next, side.h) == OPPOSITE[bit]:
				climbed |= bit
			continue
		if side.h > h:
			higher |= bit
			continue
		if kind_of(next, side) != kind:
			other_kind |= bit
		var theirs := biome_of(next, side)
		if theirs != biome and RANK[theirs] > RANK[biome]:
			other_biome[theirs] = int(other_biome.get(theirs, 0)) | bit
	# Cap.
	match kind:
		"deck":
			_stamp(job, "bridge_cap", scatter(cell, 1) % 4 + data.boards, corner)
			_sill(job, corner, other_kind)
		"path":
			var up := _ramp(cell, h)
			if up != 0:
				_stamp(job, biome + "_ramp", 0 if up == NE else 1, corner - Vector2i(0, 20))
				higher &= ~up
			else:
				_stamp(job, biome + "_path", scatter(cell, 1) % 6, corner)
			var banks := 0
			for bit: int in SIDES:
				if other_kind & bit and kind_of(cell + SIDES[bit], info(cell + SIDES[bit])) != "deck":
					banks |= bit
			if banks and up == 0:
				_stamp(job, biome + "_path_over", banks, corner)
		"bed":
			# A dried waterway. Damp, darker mud next to water; dry, cracked mud elsewhere.
			var damp := false
			for bit: int in SIDES:
				if info(cell + SIDES[bit]).k == EMPTY:
					damp = true
			_stamp(job, "channel_cap", scatter(cell, 1) % 8 + (8 if damp else 0), corner)
		_:
			var roll := scatter(cell, 2) % 16
			# Most ground stays calm: about 70% of it is kept empty.
			var band := band_of(cell, data)
			if band != "":
				_stamp(job, band, roll % 4, corner)
				# The grass grows ragged over the gravel strip, so the strip has no sawtooth on its grass side.
				if band == "band_gravel":
					var grown := 0
					for bit: int in SIDES:
						var side := info(cell + SIDES[bit])
						if side.k == WHOLE and side.h == h \
								and biome_of(cell + SIDES[bit], side) == "grass" \
								and band_of(cell + SIDES[bit], side) != "band_gravel":
							grown |= bit
					if grown:
						_stamp(job, "grass_over", grown, corner)
			elif kind == "plain":
				_stamp(job, biome + "_cap", [0, 1, 0, 1, 0, 1, 0, 1, 0, 1, 2, 3, 4, 5, 6, 7][roll], corner)
			else:
				_stamp(job, biome + "_patch_" + kind, [0, 0, 0, 1, 1, 2, 0, 3][roll % 8], corner)
				if other_kind:
					_stamp(job, biome + "_over", other_kind, corner)
	# Snow melts into a wet line over the grass; the lab floor ends at a kerb where it meets the grass.
	if kind != "deck" and kind != "bed":
		for theirs in other_biome:
			if theirs == "snow" and biome == "grass":
				_stamp(job, "band_thaw_over", other_biome[theirs], corner)
			elif theirs == "grass" and biome == "lab":
				_stamp(job, "band_kerb_edge", other_biome[theirs], corner)
			else:
				_stamp(job, theirs + "_over", other_biome[theirs], corner)
	# A bed shows the wet line where the water stood against its banks.
	if higher & (NE | NW) and kind != "deck":
		_stamp(job, "channel_foot" if kind == "bed" else biome + "_foot", higher & (NE | NW), corner)
	# Walls, one cube at a time.
	for bit in [SW, SE]:
		if lower & bit:
			var side := info(cell + SIDES[bit])
			var base: int = WATER if side.k == EMPTY else side.h
			if kind == "deck":
				for x in _face(bit):
					_deck_wall(job, at.x - 20 + x, at.y - 10 + _foot[x], h, base)
			elif side.k == EMPTY and _arches.has(cell):
				for x in _face(bit):
					_column(job, at.x - 20 + x, at.y - 10 + _foot[x], h, base, true, bit == SW, biome, false)
				_close_wall(job, cell, at, bit, h, base, true, biome)
			else:
				var level := h
				# The bank of a dry channel is the damp stone the water ran along.
				var wall: String = "channel_side" if side.get("bed", false) else biome + "_side"
				while level > base:
					_stamp(
						job,
						wall,
						(0 if bit == SW else 4) + scatter(cell, 5 + level) % 4,
						at - Vector2i(20, 10 + level)
					)
					level -= 20
				if side.k == EMPTY:
					_shore(job, at, bit)
				_close_wall(job, cell, at, bit, h, base, side.k == EMPTY, biome)
		elif cut & bit:
			# Beside an edge cut straight up the screen, the cut draws the cliff face itself; a wall here would bring
			# the V teeth back.
			if info(cell + SIDES[bit]).get("straight", "") in ["E", "W"]:
				continue
			for x in _face(bit):
				var wx: int = at.x - 20 + x
				var wy: int = at.y - 10 + _foot[x]
				var below := height_at(wx, wy + 1)
				if below < h and height_at(wx, wy + 2) < h:
					_column(
						job,
						wx,
						wy,
						h,
						maxi(below, WATER),
						below == NONE,
						_faces_left(wx, wy, h),
						biome,
						kind == "deck"
					)
	if kind != "deck":
		if (lower & SW) and (lower & SE) and climbed == 0 and not _arches.has(cell):
			_stamp(job, biome + "_corner", 0, corner)
		if (higher & NE) and (higher & NW) and _ramp(cell, h) == 0:
			_stamp(job, biome + "_corner", 1, corner - Vector2i(0, 20))
		if lower & ~climbed and kind == "path":
			_path_edge(job, corner, lower & ~climbed, biome)
		elif lower & ~climbed:
			_stamp(job, biome + "_edge", lower & ~climbed, corner)
		if kind != "path":
			_shape_tips(job, cell, corner, lower & ~climbed, biome)
			_queue_fillets(job, cell, corner, lower & ~climbed, h, biome)
		if kind != "path" and lower == 0 and higher == 0 and cut == 0 and other_biome.is_empty():
			var roll := scatter(cell, 7) % 200
			if roll < 6:
				_stamp(job, biome + "_decal", roll, corner + Vector2i(0, -18))
	elif lower & (NE | NW):
		for x in range(1, 39):
			if lower & (NW if x < 20 else NE):
				_dot(job, corner.x + x, corner.y + _head[x], WOOD[0])

static func _rock_look(biome: String) -> Dictionary:
	if _rock_looks.has(biome):
		return _rock_looks[biome]
	var look := {"rock": Color("8f6a50"), "dark": Color("3a1f24"), "rim": Color("fcfdf5")}
	var side: Image = tiles().get(biome + "_side")
	if side != null:
		var counts := {}
		var darkest := Color.WHITE
		for y in 40:
			for x in 40:
				var c := side.get_pixel(x, y)
				if c.a < .5:
					continue
				counts[c] = int(counts.get(c, 0)) + 1
				if c.get_luminance() < darkest.get_luminance():
					darkest = c
		var best := 0
		for c: Color in counts:
			if counts[c] > best:
				best = counts[c]
				look.rock = c
		look.dark = darkest
	var edge: Image = tiles().get(biome + "_edge")
	if edge != null:
		var brightest := Color.BLACK
		# Mask NW|SW (12): the lit lip along a west edge.
		for y in 24:
			for x in 40:
				var c := edge.get_pixel(4 * 40 + x, 1 * 24 + y)
				if c.a > .5 and c.get_luminance() > brightest.get_luminance():
					brightest = c
		if brightest != Color.BLACK:
			look.rim = brightest
	_rock_looks[biome] = look
	return look

## The inner corner of the staircase: this cell and the one south of it (same height) meet at this cell's south tip,
## with a lower cell in the notch on the west (SW lower) or the east (SE lower). The wall face showing there is the
## sharp tooth. Most notches get a rounded fillet of this cell's ground, each its own size; some stay as drawn.
func _queue_fillets(job: Dictionary, cell: Vector2i, corner: Vector2i, lower: int, h: int, biome: String) -> void:
	var south := info(cell + Vector2i(1, 1))
	if south.k != WHOLE or south.h != h:
		return
	for east in [false, true]:
		if lower & (SE if east else SW) == 0:
			continue
		var roll := scatter(cell, 31 + int(east)) % 5
		if roll == 0:
			continue
		var reach: float = [0.0, 9.0, 12.0, 15.0, 18.0][roll]
		if not job.has("fillets"):
			job.fillets = []
		# A job painted in one go (no row counter) applies its fillet at once.
		if not job.has("row"):
			_fillet(job, corner, east, reach, biome, _cap_colour(job, corner))
			continue
		job.fillets.append([int(job.row), corner, east, reach, biome, _cap_colour(job, corner)])

## The most common colour of this cell's painted cap, read from a few points inside it.
func _cap_colour(job: Dictionary, corner: Vector2i) -> Color:
	var counts := {}
	var best := Color(0, 0, 0, 0)
	var most := 0
	for p in [Vector2i(14, 13), Vector2i(20, 14), Vector2i(26, 13), Vector2i(18, 11), Vector2i(22, 11)]:
		var x: int = corner.x + p.x - job.rect.position.x
		var y: int = corner.y + p.y - job.rect.position.y
		if x < 0 or y < 0 or x >= job.image.get_width() or y >= job.image.get_height():
			continue
		var c: Color = job.image.get_pixel(x, y)
		if c.a < .5:
			continue
		counts[c] = int(counts.get(c, 0)) + 1
		if counts[c] > most:
			most = counts[c]
			best = c
	return best

func _fillet(job: Dictionary, corner: Vector2i, east: bool, reach: float, biome: String, cap: Color) -> void:
	# The ground beside the tooth (past the notch, by the cliff's foot) is what the fillet shows; else this cell's cap.
	var beside := Vector2i(corner.x + (42 if east else -3) - job.rect.position.x, corner.y + 20 - job.rect.position.y)
	if beside.x >= 0 and beside.y >= 0 and beside.x < job.image.get_width() and beside.y < job.image.get_height():
		var ground: Color = job.image.get_pixelv(beside)
		if ground.a > .5:
			cap = ground
	if cap.a < .5:
		return
	var look := _rock_look(biome)
	# The notch lies between this cell's lower edge and the south cell's upper edge, beside the shared tip (20, 20).
	for u in range(0, int(reach) + 2):
		var x: int = 20 + u if east else 19 - u
		for y in range(20 - u / 2 - 1, 20 + u / 2 + 2):
			var d: float = float(u) + absf(y - 20) * 1.0
			if d < reach:
				_dot(job, corner.x + x, corner.y + y, cap)
			elif d < reach + 1.2 and y <= 20:
				_dot(job, corner.x + x, corner.y + y, look.rim)

func _shape_tips(job: Dictionary, cell: Vector2i, corner: Vector2i, lower: int, biome: String) -> void:
	for east in [false, true]:
		var both: int = (NE | SE) if east else (NW | SW)
		if lower & both != both:
			continue
		var roll := scatter(cell, 23 + int(east)) % 6
		# sharp, as drawn
		if roll < 2:
			continue
		var reach: float = [0.0, 0.0, 5.0, 7.0, 9.0, 7.0][roll]
		var broken := roll == 5
		var look := _rock_look(biome)
		for u in range(0, int(reach) + 2):
			var x: int = 39 - u if east else u
			for y in range(_head[x], _foot[x] + 1):
				# Rounded: a curve across the tip. Broken: a step, the upper half bitten deeper than the lower.
				var d: float = float(u) + absf(y - 9.5) * (0.35 if broken else 0.9)
				if broken and y < 10:
					d -= 2.5
				if d < reach - 1.0:
					_dot(job, corner.x + x, corner.y + y, look.rock)
				elif d < reach:
					_dot(job, corner.x + x, corner.y + y, look.dark if y >= 10 else look.rock)
				elif d < reach + 1.2:
					_dot(job, corner.x + x, corner.y + y, look.rim)

## A path keeps its own colour at a step: a lit tread, not the lip of the ground beside it.
func _path_edge(job: Dictionary, corner: Vector2i, mask: int, biome: String) -> void:
	for x in range(1, 39):
		if mask & (NW if x < 20 else NE) and x % 7 != 3:
			_dot(job, corner.x + x, corner.y + _head[x], TREAD[biome])
		if mask & (SW if x < 20 else SE):
			_dot(job, corner.x + x, corner.y + _foot[x] - 1, TREAD[biome])
			_dot(job, corner.x + x, corner.y + _foot[x], TREAD[biome])

func _ramp(cell: Vector2i, h: int) -> int:
	if not RAMPS:
		return 0
	for bit in [NE, NW]:
		var next: Vector2i = cell + SIDES[bit]
		var side := info(next)
		if side.k == WHOLE and side.h == h + 20 and kind_of(next, side) == "path":
			return bit
	return 0

## The end of a deck: a dark sill with a lit beam where planks meet the ground.
func _sill(job: Dictionary, corner: Vector2i, mask: int) -> void:
	if mask == 0:
		return
	for x in range(1, 39):
		for y in range(_head[x], _foot[x] + 1):
			var back: int = NW if x < 20 else NE
			var front: int = SW if x < 20 else SE
			var d := 99
			if mask & back:
				d = y - _head[x]
			if mask & front:
				d = mini(d, _foot[x] - y)
			if d <= 3:
				_dot(
					job,
					corner.x + x,
					corner.y + y,
					WOOD[5] if d == 0 else (WOOD[0] if d == 1 else (WOOD[1] if d == 2 else WOOD[4]))
				)

## The column at the tip belongs to the cell behind. Where that cell has no such wall, close it here.
func _close_wall(
	job: Dictionary,
	cell: Vector2i,
	at: Vector2i,
	bit: int,
	h: int,
	base: int,
	water: bool,
	biome: String
) -> void:
	var back: Vector2i = cell + SIDES[NW if bit == SW else NE]
	var behind := info(back)
	var top: int = mini(h, behind.h)
	if behind.k == EMPTY or top <= base:
		return
	var front := info(back + SIDES[bit])
	if behind.k == WHOLE and behind.h == h \
			and (front.k == EMPTY or front.k == WHOLE and front.h <= base and _ramp(back + SIDES[bit], front.h) == 0):
		return
	_column(job, at.x - 20 + (0 if bit == SW else 39), at.y - 1, top, base, water, bit == SW, biome, false)

## A wall is twenty columns wide, one more than its half of the cap, so neighbours leave no gap.
static func _face(bit: int) -> Array:
	return range(1, 21) if bit == SW else range(19, 39)

func _shore(job: Dictionary, at: Vector2i, bit: int) -> void:
	for x in _face(bit):
		_shore_column(job, at.x - 20 + x, at.y + 10 + _foot[x] + 1)

## The foot of a bank in the water: shade, then a broken line of foam.
func _shore_column(job: Dictionary, x: int, y: int) -> void:
	var wave: int = [0, 0, 1, 1, 1, 0, 0, -1, -1, 0][posmod(x / 2, 10)]
	for k in 4 + wave:
		_dot(job, x, y + k, SHORE[mini(k, 3)] if k < 3 + wave else SHORE[3])
	if posmod(x / 5 + y / 7, 3) != 0:
		_dot(job, x, y + 6 + wave, FOAM)

## One column of wall under a cut edge.
func _column(
	job: Dictionary,
	x: int,
	y: int,
	h: int,
	base: int,
	water: bool,
	left: bool,
	biome: String,
	deck: bool
) -> void:
	if deck:
		_deck_wall(job, x, y, h, base)
		return
	# A wall that drops into a dry channel is the damp stone the water ran along.
	var side: Image = tiles()["channel_side"] if info(owner(x, y + 1)).get("bed", false) else tiles()[biome + "_side"]
	var u := posmod(x, 20)
	var c := (1 if left else 19) + u
	var d := 0
	var drop := _arch_drop(x, y, h - base) if water and _arches.has(owner(x, y)) else h - base
	while d < drop:
		var part := mini(20 - d % 20, drop - d)
		var frame := (0 if left else 4) + scatter(Vector2i(floori(x / 20.0), (h - d) / 20), 6) % 4
		job.image.blend_rect(
			side,
			Rect2i(frame * 40 + c, _foot[c] + 1 + d % 20, 1, part),
			Vector2i(x, y + 1 - h + d) - job.rect.position
		)
		d += part
	var lip: Image = tiles()[biome + "_edge"]
	var mask := SW if left else SE
	var e := (1 if left else 20) + posmod(x, 19)
	job.image.blend_rect(
		lip,
		Rect2i(mask % 8 * 40 + e, mask / 8 * 24 + _foot[e] - 2, 1, 7),
		Vector2i(x, y - 2 - h) - job.rect.position
	)
	if drop < h - base:
		_far_bank(job, x, y + 1 - h + drop, y + 1 - base, h, biome)
		_underside(job, x, y + 1 - h + drop, biome)
	elif water:
		_shore_column(job, x, y + 1 - base)

## A deck has a beam and piers instead of a wall of earth.
func _deck_wall(job: Dictionary, x: int, y: int, h: int, base: int) -> void:
	var pier := posmod(x, 44) < 5
	var drop := h - base
	# Over ground the side is boarded up to the floor. Over water only the beam and the piers show.
	if base != WATER:
		for k in drop:
			_dot(
				job,
				x,
				y + 1 - h + k,
				WOOD[0] if k == 0 else (
					WOOD[1] if k < 3 else (WOOD[5] if posmod(x, 8) == 0 or k == drop - 1 else WOOD[4])
				)
			)
		return
	for k in (drop if pier else mini(drop, WOOD.size())):
		var colour: Color = WOOD[mini(k, 5)] if k < WOOD.size() else (WOOD[2] if posmod(x, 44) < 2 else WOOD[4])
		_dot(job, x, y + 1 - h + k, colour)
	_dot(job, x, y - h, WOOD[0])
	if base == WATER:
		for k in (4 if pier else 2):
			_dot(job, x, y + 1 - base + k, SHORE[0] if pier else SHORE[3])

## A front edge that falls to the right shows the lit left face.
func _faces_left(x: int, y: int, h: int) -> bool:
	# Steep edges first, then edges that are almost level on the screen.
	for probe in [Vector2i(6, 2), Vector2i(24, 1), Vector2i(12, 1)]:
		var right := height_at(x + probe.x, y + probe.y) >= h
		if right != (height_at(x - probe.x, y + probe.y) >= h):
			return right
	return true

func _paint_cut(job: Dictionary, cell: Vector2i, at: Vector2i, data: Dictionary) -> void:
	var biome := biome_of(cell, data)
	var heights: PackedInt32Array = data.heights
	var decks: PackedByteArray = data.decks
	var kind := kind_of(cell, data)
	var band := band_of(cell, data) if kind in ["plain", "a", "b"] else ""
	var land: Image = tiles()["channel_cap"] if kind == "bed" else (
		tiles()[band] if band != "" else tiles()[
			biome + {"path": "_path", "a": "_patch_a", "b": "_patch_b"}.get(kind, "_cap")
		]
	)
	var frame := scatter(cell, 1) % (8 if kind == "bed" else (4 if band != "" else 2))
	var bed: Image = tiles()["channel_cap"]
	var bed_frame := scatter(cell, 1) % 8
	var banks := 0
	for bit: int in SIDES:
		var side := info(cell + SIDES[bit])
		if kind in ["path", "a", "b"] and side.k != EMPTY and side.h == data.h and not side.deck \
				and kind_of(cell + SIDES[bit], side) != kind:
			banks |= bit
	var over: Image = tiles()[biome + ("_path_over" if kind == "path" else "_over")]
	var planks: Image = tiles()["bridge_cap"]
	var board: int = scatter(cell, 1) % 4 + data.boards
	var origin := at - Vector2i(20, 10)
	for x in range(1, 39):
		var y: int = _head[x]
		var last: int = _foot[x]
		while y <= last:
			var h: int = heights[y * 40 + x]
			if h == NONE:
				y += 1
				continue
			var deck := decks[y * 40 + x] == 1
			var end := y
			while end < last and heights[(end + 1) * 40 + x] == h and decks[(end + 1) * 40 + x] == decks[y * 40 + x]:
				end += 1
			var dst: Vector2i = Vector2i(origin.x + x, origin.y + y - h) - job.rect.position
			if deck:
				job.image.blend_rect(planks, Rect2i(board * 40 + x, y, 1, end - y + 1), dst)
			elif decks[y * 40 + x] == 2:
				job.image.blend_rect(bed, Rect2i(bed_frame * 40 + x, y, 1, end - y + 1), dst)
			else:
				job.image.blend_rect(land, Rect2i(frame * 40 + x, y, 1, end - y + 1), dst)
				if banks:
					job.image.blend_rect(over, Rect2i(banks % 8 * 40 + x, banks / 8 * 24 + y, 1, end - y + 1), dst)
			var wx: int = origin.x + x
			# Back edge: a lit rim.
			var above: int = heights[(y - 1) * 40 + x] if y > _head[x] else height_at(wx, origin.y + y - 1)
			if above < h and height_at(wx, origin.y + y - 2) < h:
				_dot(job, wx, origin.y + y - h, WOOD[0] if deck else LIGHT[biome])
			# Front edge: a wall down to whatever is there.
			var below: int = heights[(end + 1) * 40 + x] if end < last else height_at(wx, origin.y + end + 1)
			if below < h and height_at(wx, origin.y + end + 2) >= h:
				# A hairline between two pieces of one floor, less than a pixel wide: no wall belongs there.
				_dot(job, wx, origin.y + end + 1 - h, WOOD[2] if deck else land.get_pixel(20, 10))
			elif below < h:
				var wy := origin.y + end
				_column(job, wx, wy, h, maxi(below, WATER), below == NONE, _faces_left(wx, wy, h), biome, deck)
			elif deck and below == h and not deck_at(wx, origin.y + end + 1):
				_end_beam(job, wx, origin.y + end - h, -1, 4)
			if deck and above == h and not deck_at(wx, origin.y + y - 1):
				_end_beam(job, wx, origin.y + y - h, 1, mini(4, end - y + 1))
			y = end + 1
	# An edge cut straight up the screen shows no wall in this view, so the drop gets a narrow cliff face on the lower
	# ground beside it: shaded where the high ground lies west (the face looks away from the light), lit where it lies
	# east. Wider for a higher drop.
	var straight: String = data.get("straight", "")
	if (straight == "E" or straight == "W") and not _arches.has(cell):
		var side: Image = tiles()[biome + "_side"]
		var face: Color = side.get_pixel(4 * 40 + 30, 24) if straight == "E" else side.get_pixel(10, 24)
		var dark: Color = side.get_pixel(4 * 40 + 30, 36)
		var sides: Dictionary = data.low
		if not job.has("faces"):
			job.faces = []
		for y in 20:
			var cut_x := 21 if straight == "E" else 18
			var low: int = sides[(NE if y < 10 else SE) if straight == "E" else (NW if y < 10 else SW)]
			if low == NONE:
				low = WATER
			if low >= data.h:
				continue
			var width := clampi((data.h - low) / 8, 2, 6)
			for k in width:
				var x: int = cut_x + k if straight == "E" else cut_x - k
				# Queued: the lower cells beside the edge paint later and would cover it.
				if job.has("row"):
					job.faces.append([job.row, origin.x + x, origin.y + y - low, dark if k == 0 else face])
				else:
					_dot(job, origin.x + x, origin.y + y - low, dark if k == 0 else face)

## The end cap of a deck: a dark line on the ground side, then a lit beam.
func _end_beam(job: Dictionary, x: int, y: int, step: int, count: int) -> void:
	for k in count:
		_dot(job, x, y + step * k, [WOOD[5], WOOD[0], WOOD[1], WOOD[4]][k])

func _prepare_arches() -> void:
	_arches.clear()
	_leads.clear()
	_tufts.clear()
	for model in models:
		for arch: Dictionary in model.get("arches") if model.get("arches") != null else []:
			arch.road = _on_road(arch.at)
			_mark(_arches, arch, 12.0)
			_mark(_leads, arch, 60.0)
			if arch.built:
				continue
			var number := roundi(arch.at.x)
			for side: int in [-1, 1]:
				for k in 5:
					if scatter(Vector2i(number + k, side), 41) % 4 == 0:
						continue
					var u: float = [-31, -15, 3, 17, 33][k] + scatter(Vector2i(number + k, side), 42) % 5
					var at: Vector2 = RIVERS.place(arch, u, side * (RIVERS.HALF - 4.0))
					if not Geometry2D.is_point_in_polygon(at, arch.outline):
						continue
					var cell: Vector2i = GRID.cell_at(at)
					if not _tufts.has(cell):
						_tufts[cell] = []
					_tufts[cell].append([Vector2i(at.floor()), number + k])

static func _mark(cells: Dictionary, arch: Dictionary, reach: float) -> void:
	for wide: PackedVector2Array in Geometry2D.offset_polygon(arch.outline, reach):
		var box := Rect2(wide[0], Vector2.ZERO)
		for p in wide:
			box = box.expand(p)
		for y in range(floori(box.position.y / 10.0), ceili(box.end.y / 10.0) + 1):
			for x in range(floori(box.position.x / 20.0), ceili(box.end.x / 20.0) + 1):
				if posmod(x + y, 2) == 0 and Geometry2D.is_point_in_polygon(Vector2(x * 20, y * 10), wide):
					cells[Vector2i((y + x) >> 1, (y - x) >> 1)] = arch

## The trail on a bridge is three rows of tiles with the zone's own ground beside it, and it widens again on the land.
func _arch_kind(cell: Vector2i, at: Vector2) -> String:
	var arch: Variant = _leads.get(cell)
	if arch == null:
		return ""
	var on: Vector2 = RIVERS.axes(arch, at)
	var ends: Vector2 = RIVERS.shores(arch, on.y)
	var beyond := maxf(0.0, maxf(ends.x - on.x, on.x - ends.y))
	if beyond >= LEAD or absf(on.y) > RIVERS.SIDE:
		return ""
	if beyond > 0.0 and not _on_road(at):
		return ""
	return "path" if arch.road and absf(on.y) < RIVERS.WAY - .5 + 10.0 * ceilf(beyond / 5.0) else "plain"

## How deep the side of a bridge hangs: thin over the middle of the river, the whole bank at the shores.
func _arch_drop(x: int, y: int, deep: int) -> int:
	var arch: Dictionary = _arches[owner(x, y)]
	var t: float = RIVERS.along(arch, Vector2(x + .5, y + .5))
	var w: float = RIVERS.axes(arch, Vector2(x + .5, y + .5)).y
	# Beside the bridge it is the bank.
	if t <= 0.0 or t >= 1.0 or absf(w) > RIVERS._half(arch, t, 1 if w > 0.0 else -1) + 2.5:
		return deep
	var g := maxf(0.0, (absf(2.0 * t - 1.0) - .28) / .5)
	var thick := 8.0 + 26.0 * g * g if arch.built else 8.0 + 2.0 * RIVERS.wave(x / 7.0, 21) + (deep - 8) * g * g
	return mini(deep, int(thick))

## Seen under a bridge: where the river ends behind it, the face of the bank there.
func _far_bank(job: Dictionary, x: int, from: int, to: int, h: int, biome: String) -> void:
	var arch: Dictionary = _arches[owner(x, to - 1 + WATER)]
	var foot := to
	while foot > from and RIVERS.within(Vector2(x + .5, foot - .5 + WATER), arch.waters):
		foot -= 1
	if foot <= from:
		return
	var line: PackedVector2Array = arch.shores[0 if RIVERS.along(arch, Vector2(x + .5, foot - .5 + WATER)) < .5 else 1]
	var left := (line[-1].y - line[0].y) * (line[-1].x - line[0].x) > 0.0
	var side: Image = tiles()[biome + "_side"]
	var c := (1 if left else 19) + posmod(x, 20)
	var top := foot + WATER - h
	for y in range(from, foot):
		var d := y - top
		if d < 0:
			continue
		var frame := (0 if left else 4) + scatter(Vector2i(floori(x / 20.0), (h - d) / 20), 6) % 4
		var colour := side.get_pixel(frame * 40 + c, _foot[c] + 1 + d % 20)
		if colour.a > .5:
			_dot(job, x, y, colour)
	_shore_column(job, x, foot)

func _underside(job: Dictionary, x: int, y: int, biome: String) -> void:
	for k in 2:
		_dot(job, x, y - 1 - k, BELLY[biome])
	for k in 3:
		_dot(job, x, y + k, UNDER[k])
	var bunch := Vector2i(floori(x / 3.0), 40)
	if not HANG.has(biome) or scatter(bunch, 1) % 100 >= 26:
		return
	var u := posmod(x, 3)
	if u == 0:
		return
	for k in range(-1, 4 + scatter(bunch, 2) % 7 - (2 if u == 2 else 0)):
		_dot(job, x, y + k, HANG[biome][u - 1])

## The shadow of a bridge on the water. Painted first, so all ground covers it.
func _arch_shade(image: Image, rect: Rect2i) -> void:
	for model in models:
		for arch: Dictionary in model.get("arches") if model.get("arches") != null else []:
			if arch.built:
				continue
			var line := PackedVector2Array()
			for p: Vector2 in arch.outline:
				line.append(p + Vector2(-3, -WATER) - Vector2(rect.position))
			for y in PAGE.y:
				var cross: Array = []
				for i in line.size():
					var a := line[i]
					var b := line[(i + 1) % line.size()]
					if (a.y <= y + .5) != (b.y <= y + .5):
						cross.append(a.x + (y + .5 - a.y) / (b.y - a.y) * (b.x - a.x))
				cross.sort()
				for k in range(0, cross.size() - 1, 2):
					var from := clampi(ceili(cross[k] - .5), 0, PAGE.x)
					var to := clampi(ceili(cross[k + 1] - .5), 0, PAGE.x)
					if to > from:
						image.fill_rect(Rect2i(from, y, to - from, 1), SHADE)

## Footprints over the snow where no trail runs, and small tufts or lumps on the edges.
func _dress_arch(job: Dictionary, cell: Vector2i, at: Vector2i, data: Dictionary) -> void:
	var arch: Dictionary = _arches[cell]
	var biome := biome_of(cell, data)
	if biome == "snow" and not arch.road:
		for x in range(1, 39):
			for y in range(_head[x], _foot[x] + 1):
				var here := Vector2(at.x - 20 + x + .5, at.y - 10 + y + .5)
				var on: Vector2 = RIVERS.axes(arch, here)
				if absf(on.y) > 6.0 or not Geometry2D.is_point_in_polygon(here, arch.outline):
					continue
				var pace := floori(on.x / 7.0)
				var u := on.x - pace * 7.0
				if u <= 2.0 or u >= 4.2 \
						or absf(on.y - (3.0 if posmod(pace, 2) == 0 else -3.0) - 2.0 * (RIVERS.wave(on.x / 9.0, 3) - .5)) >= 1.4:
					continue
				var h: int = data.h if data.k == WHOLE else data.heights[y * 40 + x]
				if h != NONE:
					_dot(job, at.x - 20 + x, at.y - 10 + y - h, Color("7396bd") if u < 2.8 else Color("98b9d7"))
	for tuft: Array in _tufts.get(cell, []):
		var p: Vector2i = tuft[0]
		var number: int = tuft[1]
		var h := height_at(p.x, p.y)
		if h == NONE:
			continue
		# They wait for the rows in front, so the ground there cannot cut them.
		if not job.has("faces"):
			job.faces = []
		var row: int = job.get("row", 0)
		if biome == "grass":
			for k in range(-3, 4):
				if posmod(k + number, 2) != 0:
					continue
				var tall := 2 + scatter(Vector2i(k, number), 43) % 4
				for j in tall + 1:
					job.faces.append([row, p.x + k, p.y - j - h, Color("8dbb5c") if j == tall else Color("1f6247")])
			if number % 2 == 0:
				for j in [5, 6]:
					job.faces.append([row, p.x + 1, p.y - j - h, Color("f5b23c") if j == 5 else Color("fff0a3")])
		elif biome == "snow":
			for k in range(-5, 6):
				var tall := int(3.4 * sqrt(1.0 - pow(k / 5.5, 2.0)))
				for j in tall + 1:
					job.faces.append(
						[
							row,
							p.x + k,
							p.y - j - h,
							LIGHT.snow if j == tall else (Color("98b9d7") if k > 1 else Color("c8dcea"))
						]
					)

# ---------------------------------------------------------------- water

func is_shallow(cell: Vector2i) -> bool:
	var known: Variant = _shallow.get(cell)
	if known != null:
		return known
	var result := false
	for dx in range(-2, 3):
		for dy in range(-2, 3):
			if absi(dx) + absi(dy) <= 3 and info(cell + Vector2i(dx, dy)).k != EMPTY:
				result = true
				break
		if result:
			break
	_shallow[cell] = result
	return result

## Rows of the water atlas: 0-2 shallow, 3-4 reflection, 5-19 shallow over deep for masks 1-15.
func _paint_water(job: Dictionary, cell: Vector2i, at: Vector2i) -> void:
	var place := Rect2i(at + Vector2i(-20, 10), Vector2i(40, 20))
	if not job.rect.intersects(place):
		return
	if not job.rect.has_point(at + Vector2i(0, 20)):
		return
	var row := -1
	if is_shallow(cell):
		row = [0, 1, 2, 2, 1, 2, 2][scatter(cell, 3) % 7]
		if info(cell + SIDES[NE]).k != EMPTY or info(cell + SIDES[NW]).k != EMPTY:
			row = 3 + scatter(cell, 3) % 2
	else:
		var mask := 0
		for bit: int in SIDES:
			if is_shallow(cell + SIDES[bit]):
				mask |= bit
		if mask:
			row = 4 + mask
	if row >= 0:
		job.water.append_array(PackedInt32Array([place.position.x, place.position.y, row, scatter(cell, 4) % 4]))

static func water_atlas() -> Image:
	var sheet := tiles()
	var atlas := Image.create(160, 400, false, Image.FORMAT_RGBA8)
	for row in 20:
		for f in 4:
			var name := "water_cap" if row < 3 else ("water_reflect" if row < 5 else "water_over")
			var frame: int = row * 4 + f if row < 3 else ((row - 3) * 4 + f if row < 5 else row - 4)
			var tall := 24 if row >= 5 else 20
			atlas.blit_rect(
				sheet[name],
				Rect2i((frame % 8) * 40, (frame / 8) * tall, 40, 20),
				Vector2i(f * 40, row * 20)
			)
	return atlas

## Four frames of open deep water, 320x160, that repeat in both directions.
static func sea_frames() -> Array:
	var sheet: Image = tiles()["water_deep"]
	var result: Array = []
	for f in 4:
		var image := Image.create(320, 160, false, Image.FORMAT_RGBA8)
		for s in range(-1, 17):
			for d in range(-1, 9):
				var x := d * 40 + (20 if posmod(s, 2) == 1 else 0)
				var y := s * 10
				var home := Vector2i(posmod(x / 20, 16), posmod(s, 16))
				var variant := 0 if scatter(home, 31) % 4 == 0 else 1
				var frame := variant * 4 + (f + scatter(home, 32)) % 4
				image.blend_rect(sheet, Rect2i(frame * 40, 0, 40, 20), Vector2i(x - 20, y - 10))
		result.append(image)
	return result
