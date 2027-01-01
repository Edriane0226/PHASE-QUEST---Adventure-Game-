class_name CanalWaterworks
extends Node
## Z1L4 Two-State Canal: the canal's ground and its things. Cuts the basin, the plug's mouth, the fork and both channels
## out of the floors as bands of whole cells (canal_layout.gd), so the terrain painter draws them as water with straight
## banks. Each state of a channel is ground too:
##   dry                 a bed below the banks (the painter's dry channel tiles); rails along its edges keep people out
##   flowing, still      no floor: the painter's own water. Flow marks run along moving water; still water is flat
##   frozen              ice, level with the lower bank, that carries the explorer
## The walkway is a bridge floor, so the painter draws its planks. The ice plug, the fork with its sluice board, the
## low wall, the waterwheel, the village and the words on them are drawn here. It shows the states canal_world.gd gives
## it and decides nothing.

const ANCHOR = preload("res://Scripts/World/Runtime/grounded_visual.gd")
const PROP = preload("res://Scripts/World/Art/sheet_prop.gd")
const LAYOUT = preload("res://Scripts/World/Zone1/Canal/canal_layout.gd")
const GLOW = preload("res://Scripts/World/Runtime/interaction_glow.gd")
const COVER = preload("res://Scripts/World/Runtime/cover_fade.gd")
const GRID = preload("res://Scripts/World/Terrain/terrain_relief.gd")

const ART := "res://assets/pixel_v1/zone_1/"
const PATH := "Canal:"
const ICE := Color("b4f5e3")
const ICE_ALT := Color("a3e8dc")
const ICE_DEEP := Color("6cc6cf")
const ICE_LIT := Color("fcfdf5")

## Rails along a dry channel: thin walls on the bank edge. Layer 8 stays solid through an ordinary jump.
const RAIL := 4.0

## Ice grows in from the banks over this time.
const FREEZE_SECONDS := 1.2

## Water runs down a channel at this speed when the plug lets go (the flow marks only; the ground changes at once).
const SWEEP_SPEED := 260.0
const WORDS := {"dry": "Dry", "flowing": "Moving water", "still": "Still water", "frozen": "Frozen"}

## What the explorer works on and what it changes: labels and prompts keep off these (interaction_glow.gd). From the
## pivot.
const HANDLE_BOX := Rect2(-32, -78, 60, 86)
const ROAD_BOX := Rect2(-78, -70, 156, 110)
const PLUG_BOX := Rect2(-58, -66, 122, 96)
const BOARD_WORDS := {"out": "Board: out", "road": "Board: road channel", "village": "Board: village channel"}
var world: Node2D
var chunk: Node2D
var model: RefCounted
var region := ""

## Per channel its state, read by the checks.
var channels: Dictionary = {"village": "dry", "road": "dry", "fork": "dry", "plug": "solid"}
var wheel: Node2D
var art: Dictionary = {}
var labels: Dictionary = {}
var houses: Array = []
var still := false
var walkway_height := 0.0
var _beds: Dictionary = {}
var _rails: Dictionary = {}
var _ice: Dictionary = {}
var _marks: Dictionary = {}
var _replaced_floors: Array = []
var _added_floors: Array = []
var _replaced_blockers: Array = []
var _added_blockers: Array = []
var _shapes: Array = []
var _anchors: Array[Node2D] = []
var _bodies: Array[StaticBody2D] = []
var _supports: Dictionary = {}
var _view: Dictionary = {}
var _skins: Array = []
var _sweep := INF
var _plug_wall: Dictionary = {}
var _rest_wall: Dictionary = {}

## The handle's own anchor: the glow goes on it (canal_world.gd).
var handle_anchor: Node2D

## First, before the parts are placed: the walkway is ground, so the explorer can stand by the plug.
func lay_walkway(host: Node2D, owner_chunk: Node2D) -> bool:
	world = host
	chunk = owner_chunk
	region = chunk.subregion_id
	model = world.geometry.region_models[region]
	var walk: Array = LAYOUT.WALKWAY
	var west := LAYOUT.at(walk[0], walk[3])
	var east := LAYOUT.at(walk[1] + 0.8, (walk[2] + walk[3]) * 0.5)
	if world.raised_surface(west).is_empty() or world.raised_surface(east).is_empty():
		push_warning(
			"Canal walkway ends: west %s %s, east %s %s" % [
				west,
				world.raised_surface(west),
				east,
				world.raised_surface(east)
			]
		)
		if OS.get_cmdline_user_args().has("--raw-map"):
			for j in range(20, 61):
				var line := "%3d " % j
				for i in range(372, 416):
					var record: Dictionary = world.raised_surface(LAYOUT.at(i, j))
					line += "~" if record.is_empty() else str(clampi(int(record.height) / 20, 0, 9))
				print("RAWMAP ", line)
		return false
	walkway_height = _surface(west)
	_add(LAYOUT.poly(walk), "bridge", walkway_height, "walkway")
	_gap_walls(LAYOUT.poly([walk[0] - 1, walk[1] + 1, walk[2], walk[3]]))
	return true

## Then, with the parts in place, the canal is cut around them.
func install(_host: Node2D = null, _owner_chunk: Node2D = null, _points: Dictionary = {}) -> bool:
	if model == null:
		return false
	var island: Dictionary = model.height_record(LAYOUT.PLACES.C2)
	var banks := {"fork": _bank("fork"), "road": _bank("road"), "village": float(island.get("height", 0.0))}
	for line in LAYOUT.RIVERS.shore(LAYOUT.village(), func(_at: Vector2) -> String: return "bank"):
		var out: Vector2 = (line[1] - line[0]).normalized().orthogonal() * 24.0
		if LAYOUT.in_channel("village", (line[0] + line[1]) * 0.5 + out):
			out = -out
		var record: Dictionary = model.height_record((line[0] + line[1]) * 0.5 + out)
		if not record.is_empty():
			banks.village = minf(banks.village, float(record.height))
	# The cut leaves the canal's own floors alone, so the walkway stays over the basin.
	_cut_floors(LAYOUT.cuts())
	# The island is laid again as one level floor at the height of the land that was there. A hair wider, so no line of
	# water shows between it and the road channel.
	for ground in LAYOUT.RIVERS.without(
		Geometry2D.offset_polygon(LAYOUT.island(), 1.5),
		[LAYOUT.poly(LAYOUT.ROAD), LAYOUT.poly(LAYOUT.FORK)]
	):
		if absf(_area(ground)) > 100.0:
			_add(ground, "terrace", float(island.get("height", 0.0)), "island")
	for id in ["fork", "village", "road"]:
		_beds[id] = []
		for bed in (
			[LAYOUT.village()] if id == "village" else LAYOUT.bands(id).map(func(band): return LAYOUT.poly(band))
		):
			_beds[id].append(
				{"polygon": bed, "height": maxf(0.0, banks[id] - 20.0), "path": "bed:%s:%d" % [id, _beds[id].size()]}
			)
		_rails[id] = _build_rails(id)
		if id != "fork":
			_ice[id] = _build_ice(id, banks[id])
		_marks[id] = _build_marks(id)
	_build_plug()
	_build_fork()
	_build_wall()
	_build_wheel()
	_build_lost_bridge()
	_build_village()
	labels.plug = _label(LAYOUT.PLACES.plug + Vector2(0, -22), _surface(LAYOUT.PLACES.walkway_plug))
	labels.board = _label(LAYOUT.PLACES.handle_post + Vector2(52, -62), _surface(LAYOUT.PLACES.handle_post))
	labels.road = _label(LAYOUT.PLACES.road, 0.0)
	labels.village = _label(LAYOUT.PLACES.village, 0.0)
	labels.wheel = _label(LAYOUT.PLACES.wheel + Vector2(0, -92), 0.0)
	return true

# ---------------------------------------------------------------- heights

func _surface(at: Vector2) -> float:
	return float(model.height_record(at).get("height", 0.0))

## The lowest bank beside a channel, measured before the cut: one cell outside each corner of its bands.
func _bank(id: String) -> float:
	var lowest := INF
	for band in LAYOUT.bands(id):
		for c in [
			[band[0] - 1, band[2] - 1],
			[band[1] + 1, band[2] - 1],
			[band[1] + 1, band[3] + 1],
			[band[0] - 1, band[3] + 1]
		]:
			var record: Dictionary = model.height_record(LAYOUT.at(c[0], c[1]))
			if not record.is_empty():
				lowest = minf(lowest, float(record.get("height", 0.0)))
	return 0.0 if lowest == INF else lowest

## A floor whose drawn surface stands at this height. Bridge floors also rise with the land's terraces.
func _add(polygon: PackedVector2Array, kind: String, height: float, id: String) -> void:
	var base := height
	if kind == "bridge" and model.terraces != null:
		base = maxf(0.0, height - model.terraces.offset_at(_box(polygon).get_center()))
	# Only the walkway is a body of its own. The island, the ice and the dry beds are ground like the land around
	# them, so a foot that stands half on one and half on the other stands, and may land, as on any ground. They
	# are known by their "canal" name instead.
	model.add_floor(polygon, region, kind, base, false, PATH + id if kind == "bridge" else "")
	model.floors[-1]["canal"] = PATH + id
	_added_floors.append(model.floors[-1])

static func _box(points: PackedVector2Array) -> Rect2:
	var box := Rect2(points[0], Vector2.ZERO)
	for p in points:
		box = box.expand(p)
	return box

# ---------------------------------------------------------------- ground

func _cut_floors(cuts: Array) -> void:
	var kept: Array = []
	for record in model.floors:
		if record.has("canal") or str(record.get("body_path", "")).begins_with(PATH):
			kept.append(record)
			continue
		var fragments: Array = [record.polygon]
		var touched := false
		for cut: PackedVector2Array in cuts:
			if not record.bounds.intersects(_box(cut)):
				continue
			var next: Array = []
			for fragment in fragments:
				var pieces := subtract(fragment, cut)
				if pieces.size() != 1 or pieces[0] != fragment:
					touched = true
				next.append_array(pieces)
			fragments = next
		if not touched:
			kept.append(record)
			continue
		_replaced_floors.append(record)
		for polygon in fragments:
			if polygon.size() < 3 or absf(_area(polygon)) < 1.0:
				continue
			var piece: Dictionary = record.duplicate()
			piece.polygon = polygon
			kept.append(piece)
			_added_floors.append(piece)
	_reindex_floors(kept)

static func _area(polygon: PackedVector2Array) -> float:
	var total := 0.0
	for i in polygon.size():
		total += polygon[i].cross(polygon[(i + 1) % polygon.size()])
	return total * 0.5

## What is left of a floor beside a hole of any shape, never with a hole contour: a hole that lies wholly inside is
## first split off by a line through it, so each part meets the hole at its edge.
static func subtract(polygon: PackedVector2Array, hole: PackedVector2Array) -> Array:
	if Geometry2D.intersect_polygons(polygon, hole).is_empty():
		return [polygon]
	var parts: Array = Geometry2D.clip_polygons(polygon, hole)
	var enclosed := false
	if parts.size() > 1:
		for a in parts:
			for b in parts:
				if a != b and Geometry2D.is_point_in_polygon(a[0], b):
					enclosed = true
	if not enclosed:
		return parts
	var box := _box(polygon).grow(4)
	var mid := _box(hole).get_center().x
	var result: Array = []
	for half: Rect2 in [
		Rect2(box.position, Vector2(mid - box.position.x, box.size.y)),
		Rect2(Vector2(mid, box.position.y), Vector2(box.end.x - mid, box.size.y))
	]:
		if half.size.x <= 0.001:
			continue
		for piece in Geometry2D.intersect_polygons(polygon, LAYOUT.rect_poly(half)):
			if piece.size() >= 3:
				result.append_array(subtract(piece, hole))
	return result

func _reindex_floors(records: Array) -> void:
	model.floors = []
	model.floor_bins = {}
	for record in records:
		model.index_record(record, model.floors, model.floor_bins)

func _reindex_blockers(records: Array) -> void:
	model.blockers = []
	model.blocker_bins = {}
	for record in records:
		model.index_record(record, model.blockers, model.blocker_bins)

## A deck lands on a bank: the bank's wall is opened where the deck meets it, in the shared ground and in physics.
func _gap_walls(hole: PackedVector2Array) -> void:
	var area := _box(hole)
	var kept: Array = []
	for record in model.blockers:
		if not record.bounds.intersects(area) or Geometry2D.intersect_polygons(record.polygon, hole).is_empty():
			kept.append(record)
			continue
		_replaced_blockers.append(record)
		for polygon in Geometry2D.clip_polygons(record.polygon, hole):
			var piece: Dictionary = record.duplicate()
			piece.polygon = polygon
			kept.append(piece)
			_added_blockers.append(piece)
	_reindex_blockers(kept)
	var query := PhysicsShapeQueryParameters2D.new()
	var shape := ConvexPolygonShape2D.new()
	var local := PackedVector2Array()
	for p in hole:
		local.append(p - area.get_center())
	shape.points = local
	query.shape = shape
	query.transform = Transform2D(0, chunk.to_global(area.get_center() - chunk.ground_origin))
	query.collision_mask = 1 | 2 | 8
	for hit in world.get_world_2d().direct_space_state.intersect_shape(query, 64):
		var body: Variant = hit.collider
		if not body is StaticBody2D or _bodies.has(body):
			continue
		for child in body.get_children():
			if not child is CollisionPolygon2D or child.disabled or child.has_meta("canal_gap"):
				continue
			var local_hole := PackedVector2Array()
			for p in hole:
				local_hole.append(child.global_transform.affine_inverse() * chunk.to_global(p - chunk.ground_origin))
			if Geometry2D.intersect_polygons(child.polygon, local_hole).is_empty():
				continue
			_shapes.append({"shape": child, "polygon": child.polygon})
			child.set_deferred("disabled", true)
			for polygon in Geometry2D.clip_polygons(child.polygon, local_hole):
				var part := CollisionPolygon2D.new()
				part.polygon = polygon
				part.transform = child.transform
				part.set_meta("canal_gap", true)
				body.add_child.call_deferred(part)
				_shapes.append({"added": part})

func _support(id: String, polygon: PackedVector2Array, kind: String, height: float, present: bool) -> bool:
	if _supports.has(id) == present:
		return false
	if present:
		_add(polygon, kind, height, id)
		_supports[id] = true
	else:
		_reindex_floors(model.floors.filter(func(record): return record.get("canal", "") != PATH + id))
		_supports.erase(id)
	return true

func _body(id: String) -> StaticBody2D:
	var body := StaticBody2D.new()
	body.name = "Canal_" + id
	body.collision_layer = 0
	body.collision_mask = 4
	chunk.add_child(body)
	_bodies.append(body)
	return body

func _wall_shape(body: StaticBody2D, polygon: PackedVector2Array, id: String) -> Dictionary:
	model.add_blocker(polygon, region, 0, false, PATH + id)
	var record: Dictionary = model.blockers[-1]
	_added_blockers.append(record)
	var shape := CollisionPolygon2D.new()
	var local := PackedVector2Array()
	for p in polygon:
		local.append(p - chunk.ground_origin)
	shape.polygon = local
	body.add_child(shape)
	return record

## A thin wall along a line.
static func _strip(a: Vector2, b: Vector2, width: float) -> PackedVector2Array:
	var across := (b - a).normalized().orthogonal() * width * 0.5
	return PackedVector2Array([a - across, b - across, b + across, a + across])

## Thin walls on the outer edges of a channel. Shut while the channel is dry, open when it holds water or ice
## (water already stops a walker, and a step off a bank into water is a fall, as at every river).
func _build_rails(id: String) -> Dictionary:
	var body := _body(id + "_rails")
	var records: Array = []
	if id == "village":
		# Also where the bed meets the pond: a jump over a corner of the pond would land in the dry bed.
		for line in LAYOUT.RIVERS.shore(LAYOUT.village(), func(_at: Vector2) -> String: return "bank"):
			records.append(_wall_shape(body, _strip(line[0], line[1], RAIL), "rail:" + id))
	for band in LAYOUT.bands(id):
		var p := LAYOUT.poly(band)
		for k in 4:
			var a: Vector2 = p[k]
			var b: Vector2 = p[(k + 1) % 4]
			var out := (a + b - p[(k + 2) % 4] - p[(k + 3) % 4]).normalized() * 12.0
			# Only the stretches of edge that face land: an edge shared with other water needs no rail. Each cell's
			# length is tested on its own, as one edge can face water at one end and land at the other.
			var steps := maxi(1, roundi(a.distance_to(b) / LAYOUT.at(1, 0).length()))
			var start := -1
			for s in steps + 1:
				var land := s < steps and not _water_at(a.lerp(b, (s + 0.5) / steps) + out)
				if land and start < 0:
					start = s
				elif not land and start >= 0:
					records.append(
						_wall_shape(
							body,
							_strip(a.lerp(b, float(start) / steps), a.lerp(b, float(s) / steps), RAIL),
							"rail:" + id
						)
					)
					start = -1
	return {"body": body, "records": records, "shut": false}

static func _water_at(point: Vector2) -> bool:
	return LAYOUT.water_at(point)

func _shut(rails: Dictionary, shut: bool) -> void:
	if rails.shut == shut:
		return
	rails.shut = shut
	rails.body.collision_layer = 8 if shut else 0
	for record in rails.records:
		record.layer = 8 if shut else 0

# ---------------------------------------------------------------- art

func _anchor(at: Vector2, height: float, layer := 0) -> Node2D:
	var anchor: Node2D = ANCHOR.new()
	anchor.position = at
	anchor.elevation = height
	anchor.z_index = layer
	world.district_art_parent(chunk).add_child(anchor)
	_anchors.append(anchor)
	return anchor

static func _poly(parent: Node2D, points: PackedVector2Array, color: Color) -> Polygon2D:
	var shape := Polygon2D.new()
	shape.polygon = points
	shape.color = color
	shape.antialiased = false
	parent.add_child(shape)
	return shape

func _label(point: Vector2, height: float) -> Label:
	var label := preload("res://Scripts/World/Runtime/state_label.gd").new()
	label.world = world
	label.position = Vector2(-60, -4)
	label.size = Vector2(120, 16)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 10)
	label.add_theme_color_override("font_color", Color("f2f5e4"))
	label.add_theme_color_override("font_outline_color", Color("223c43"))
	label.add_theme_constant_override("outline_size", 3)
	_anchor(point, height, 3).visuals.add_child(label)
	return label

## Ice over a whole channel, cell by cell, as the painter lays land: each cell lit on its north-west edges and shaded on
## its south-east edges, some with a crack. Each cell remembers how far it lies from the nearer bank, so the ice can
## grow in from both banks.
func _build_ice(id: String, height: float) -> Dictionary:
	var water := LAYOUT.village() if id == "village" else LAYOUT.poly(LAYOUT.ROAD)
	var box := _box(water)
	var root := _anchor(box.position.round(), height, -1)
	var pieces: Array = []
	var banks: Array = LAYOUT.RIVERS.shore(water, func(at: Vector2) -> String: return "" if _water_at(at) else "bank")
	var here := PackedVector2Array()
	for p in water:
		here.append(p - root.position)
	for cell in _cells(water):
			var at: Vector2 = LAYOUT.at(cell.x, cell.y)
			var nearest := INF
			for bank in banks:
				nearest = minf(nearest, at.distance_to(Geometry2D.get_closest_point_to_segment(at, bank[0], bank[1])))
			var depth := int(nearest / 20.0) if is_finite(nearest) else 0
			var group := Node2D.new()
			var top: Vector2 = (at - root.position).round()
			var diamond := PackedVector2Array(
				[top + Vector2(0, -10), top + Vector2(20, 0), top + Vector2(0, 10), top + Vector2(-20, 0)]
			)
			var tone := absi(cell.x * 7 + cell.y * 13) % 5
			# A cell on a curved bank is cut by it.
			var shapes := Geometry2D.intersect_polygons(diamond, here)
			if shapes.is_empty():
				continue
			root.visuals.add_child(group)
			for shape in shapes:
				_poly(group, shape, ICE if tone != 0 else ICE_ALT)
			for edge in [
				[top + Vector2(-20, 0), top + Vector2(0, -10), ICE_LIT],
				[top + Vector2(0, 10), top + Vector2(20, 0), ICE_DEEP]
			]:
				for part in Geometry2D.intersect_polyline_with_polygon(PackedVector2Array([edge[0], edge[1]]), here):
					var line := Line2D.new()
					line.width = 1
					line.default_color = edge[2]
					line.antialiased = false
					line.points = part
					group.add_child(line)
			if tone == 2 and Geometry2D.is_point_in_polygon(top + Vector2(8, 2), here) \
					and Geometry2D.is_point_in_polygon(top + Vector2(-8, -2), here):
				for s in 4:
					_poly(
						group,
						LAYOUT.rect_poly(Rect2(top + Vector2(-8 + s * 4, -2 + (s % 2) * 2), Vector2(4, 1))),
						ICE_DEEP
					)
			group.visible = false
			pieces.append({"node": group, "depth": depth})
	var floors: Array = [LAYOUT.poly(LAYOUT.ROAD_ICE)]
	if id == "village":
		floors = LAYOUT.RIVERS.without(
			Geometry2D.offset_polygon(water, LAYOUT.ICE_REACH),
			[
				LAYOUT.poly(LAYOUT.FORK),
				LAYOUT.poly(LAYOUT.ROAD),
				LAYOUT.poly(LAYOUT.POND[0]),
				LAYOUT.poly(LAYOUT.POND[1])
			] + LAYOUT.RIVERS.course().water
		).filter(func(p): return absf(_area(p)) > 400.0)
	return {"root": root, "pieces": pieces, "height": height, "grow": -1.0, "goal": 0.0, "floors": floors}

## The cells a water touches.
static func _cells(water: PackedVector2Array) -> Array:
	var box := _box(water)
	var result: Array = []
	for sum in range(floori(box.position.y / 10.0) - 1, ceili(box.end.y / 10.0) + 2):
		for across in range(floori(box.position.x / 20.0) - 1, ceili(box.end.x / 20.0) + 2):
			if posmod(sum + across, 2) == 0:
				result.append(Vector2i((sum + across) / 2, (sum - across) / 2))
	return result

## Flow marks on every other cell of a channel: bright streaks that run with the water, or flat glints on still water.
func _build_marks(id: String) -> Array:
	var result: Array = []
	var water := LAYOUT.village() if id == "village" else LAYOUT.poly(LAYOUT.bands(id)[0])
	for cell in _cells(water):
		var at: Vector2 = LAYOUT.at(cell.x, cell.y)
		# A mark is as wide as its cell: on a curved bank only whole cells carry one.
		if (cell.x + cell.y) % 2 != 0 or not [
			Vector2.ZERO,
			Vector2(14, 0),
			Vector2(-14, 0)
		].all(func(by): return Geometry2D.is_point_in_polygon(at + by, water)):
			continue
		var prop: Node2D = PROP.attach(world.prop_art, _anchor(at, 0.0, -1), ART + "channel_flow", "still")
		prop.visible = false
		result.append({"prop": prop, "run": LAYOUT.run_at(id, at), "along": _along(id, cell)})
	return result

## How far the water has run from the plug when it reaches a cell. A step from cell to cell is 22.4 units.
static func _along(id: String, cell: Vector2i) -> float:
	if id == "fork":
		return (cell.y - 35.5) * 22.4
	if id == "road" or cell.x > 391:
		return 134.0 + (cell.x - 391.5) * 22.4 + (314.0 if id == "village" else 0.0)
	return 134.0 + (cell.y - 41.5) * 22.4

func _build_plug() -> void:
	var place := _anchor(LAYOUT.PLACES.plug, 0.0)
	art.plug = PROP.attach(world.prop_art, place, ART + "ice_plug", "solid")
	_keep_clear(place, PLUG_BOX)
	# The block of ice is solid: nobody walks over the mouth while it stands there.
	var body := _body("plug")
	_plug_wall = {"body": body, "records": [_wall_shape(body, LAYOUT.poly(LAYOUT.PLUG), "plug")], "shut": false}

## The body of the plug's wall: the beam that meets it has met the plug, so the plug's target hangs under it.
func plug_body() -> StaticBody2D:
	return _plug_wall.get("body")

## The fork: a stone slot in each mouth, the handle post on the east bank, and the rack the board lies on when it is
## out. A rope runs from the handle over the posts of both mouths.
func _build_fork() -> void:
	var mi: float = (LAYOUT.FORK[0] + LAYOUT.FORK[1]) * 0.5
	var mj: float = (LAYOUT.FORK[2] + LAYOUT.FORK[3]) * 0.5
	var road_place := _anchor(LAYOUT.at(mi + 3.05, mj), 0.0)
	art.road_mouth = PROP.attach(world.prop_art, road_place, ART + "sluice_road", "open")
	art.village_mouth = PROP.attach(
		world.prop_art,
		_anchor(LAYOUT.at(mi, mj + 3.05), 0.0),
		ART + "sluice_village",
		"open"
	)
	handle_anchor = _anchor(LAYOUT.PLACES.handle_post, 0.0)
	art.handle = PROP.attach(world.prop_art, handle_anchor, ART + "sluice_handle", "out")
	# The lever shows what the pull did, so it stays solid beside the explorer.
	handle_anchor.set_meta(COVER.SOLID, true)
	_keep_clear(handle_anchor, HANDLE_BOX)
	_keep_clear(road_place, ROAD_BOX)
	var post := _body("handle")
	post.collision_layer = 8
	_wall_shape(post, LAYOUT.poly([393.4, 392.6, 35.4, 34.6]), "handle").layer = 8
	# The board out of the water, in three pieces, each sorted by its own foot.
	var rest: Array = LAYOUT.REST
	art.rest = []
	for k in 3:
		var foot := LAYOUT.at((rest[0] + rest[1]) * 0.5 + (k - 1) * 1.8, rest[2])
		var piece := _anchor(foot, 0.0)
		piece.set_meta(COVER.SOLID, true)
		art.rest.append(PROP.attach(world.prop_art, piece, ART + "sluice_rest", ["a", "b", "c"][k]))
	var rack := _body("rest")
	_rest_wall = {
		"body": rack,
		"records": [_wall_shape(rack, _strip(LAYOUT.at(rest[0], rest[2]), LAYOUT.at(rest[1], rest[2]), 8.0), "rest")],
		"shut": false
	}

## Labels and prompts stay off a picture.
func _keep_clear(anchor: Node2D, box: Rect2) -> void:
	anchor.set_meta(GLOW.BOX, box)
	anchor.add_to_group(GLOW.KEEP_CLEAR)

func _build_wall() -> void:
	var road: Array = LAYOUT.ROAD
	var a := LAYOUT.at(road[1] + 0.5, road[2] - 0.5)
	var b := LAYOUT.at(road[1] + 0.5, road[3] + 0.5)
	art.wall = PROP.attach(world.prop_art, _anchor((a + b) * 0.5, 0.0), ART + "low_wall", "dry")
	var body := _body("wall")
	body.collision_layer = 8
	var record := _wall_shape(body, _strip(a, b, 8.0), "wall")
	record.layer = 8

func _build_wheel() -> void:
	wheel = PROP.attach(world.prop_art, _anchor(LAYOUT.PLACES.wheel, 0.0), ART + "canal_wheel", "stopped")

## The broken posts and planks where the bridge to the island stood.
func _build_lost_bridge() -> void:
	var body := _body("lost_bridge")
	body.collision_layer = 8
	for part: Dictionary in LAYOUT.LOST_BRIDGE:
		var foot := LAYOUT.at(part.at[0], part.at[1])
		PROP.attach(world.prop_art, _anchor(foot, 0.0), ART + "lost_bridge", part.state)
		_wall_shape(body, LAYOUT.poly(part.solid), "lost_bridge").layer = 8

func _build_village() -> void:
	for house in LAYOUT.HOUSES:
		var height := float(world.raised_surface(house.at).get("height", 0.0))
		var anchor := _anchor(house.at, height)
		world.add_solid(anchor, house.at, house.half)
		houses.append({"prop": PROP.attach(world.prop_art, anchor, house.sheet, house.cold), "house": house})

# ---------------------------------------------------------------- states

## view: plug ("solid", "gone"), board ("out", "road", "village"), village and road ("dry", "flowing", "still",
## "frozen"), wheel ("stopped", "turning"), instant (no motion), sweep (the water has just been let go: the flow marks
## run down the channels from the plug).
func present(view: Dictionary) -> void:
	var was := _view
	_view = view.duplicate()
	var changed := false
	var plug: String = view.get("plug", "solid")
	var fork := "dry" if plug == "solid" else "water"
	var states := {"fork": fork, "village": view.get("village", "dry"), "road": view.get("road", "dry")}
	for id in ["fork", "village", "road"]:
		var state: String = states[id]
		for bed in _beds[id]:
			changed = _support(bed.path, bed.polygon, "channel", bed.height, state == "dry") or changed
		_shut(_rails[id], state == "dry")
		if _ice.has(id):
			var ice: Dictionary = _ice[id]
			for k in ice.floors.size():
				changed = _support(
					"ice:%s:%d" % [id, k],
					ice.floors[k],
					"terrace",
					ice.height,
					state == "frozen"
				) or changed
			ice.goal = 1.0 if state == "frozen" else 0.0
			var now: bool = view.get("instant", false) or still or ice.grow < 0.0 or was.get(id, "") == ""
			if now:
				ice.grow = ice.goal
			_draw_ice(ice)
		channels[id] = state
	channels.plug = plug
	_shut(_plug_wall, plug == "solid")
	if view.get("sweep", false) and not still and not view.get("instant", false):
		_sweep = 0.0
	elif plug == "solid" or view.get("instant", false):
		_sweep = INF
	_draw_marks()
	art.plug.set_state("solid" if plug == "solid" else "gone")
	var board: String = view.get("board", "out")
	art.road_mouth.set_state("shut" if board == "road" else "open")
	art.village_mouth.set_state("shut" if board == "village" else "open")
	# The lever leans toward the channel that is shut, and stands up while the board is out.
	art.handle.set_state(board)
	for piece in art.rest:
		piece.visible = board == "out"
	_shut(_rest_wall, board == "out")
	art.wall.set_state("spill" if states.road == "flowing" else "dry")
	if is_instance_valid(wheel):
		wheel.set_state("turn" if view.get("wheel", "stopped") == "turning" else "stopped")
	for entry in houses:
		entry.prop.set_state(entry.house.warm if view.get("wheel", "stopped") == "turning" else entry.house.cold)
	if not labels.is_empty():
		labels.plug.text = "Blocked by ice" if plug == "solid" else ""
		labels.board.text = BOARD_WORDS.get(view.get("board", "out"), "")
		labels.road.text = WORDS.get(states.road, "")
		labels.village.text = WORDS.get(states.village, "")
		labels.wheel.text = "Wheel: turning" if view.get("wheel", "stopped") == "turning" else "Wheel: stopped"
	channels.fork = fork
	if changed:
		_repaint()

func _draw_ice(ice: Dictionary) -> void:
	# Depth 0 is the cell on a bank; the middle cells freeze last.
	var deepest := 0
	for piece in ice.pieces:
		deepest = maxi(deepest, piece.depth)
	for piece in ice.pieces:
		piece.node.visible = ice.grow >= 1.0 or (ice.grow > 0.0 and float(piece.depth) < ice.grow * float(deepest + 1))

func _draw_marks() -> void:
	for id in _marks:
		var state: String = channels.get(id, "dry")
		if id == "fork":
			state = "dry" if channels.plug == "solid" else (
				"flowing" if channels.village == "flowing" or channels.road == "flowing" else "still"
			)
		for mark in _marks[id]:
			var clip := "none"
			if state == "flowing" and mark.along <= _sweep:
				clip = mark.run
			elif state == "still":
				clip = "still"
			mark.prop.visible = clip != "none"
			if clip != "none":
				mark.prop.set_state(clip)

func _repaint() -> void:
	var layers: Variant = world.get("art_layers")
	if not layers is Array:
		return
	for layer in layers:
		if is_instance_valid(layer) and layer.has_method("queue_refresh"):
			layer.queue_refresh()

## Every look of the canal's ground, for the terrain bake: then no page is painted while playing.
func bake_views() -> Array:
	var views: Array = [{"plug": "solid", "village": "dry", "road": "dry", "instant": true}]
	for village in ["flowing", "frozen"]:
		for road in ["flowing", "frozen"]:
			views.append({"plug": "gone", "village": village, "road": road, "instant": true})
	return views

## A thin skin of ice where the cold beam meets moving water. The water carries it off downstream. Nothing is saved.
func skin(point: Vector2, downstream: Vector2) -> void:
	if _skins.size() > 14:
		return
	var anchor := _anchor(point + Vector2(randf_range(-10, 10), randf_range(-6, 6)), 0.0, -1)
	var prop: Node2D = PROP.attach(world.prop_art, anchor, ART + "ice_skin", "drift")
	_skins.append(
		{
			"anchor": anchor,
			"prop": prop,
			"velocity": Vector2.ZERO if still else downstream * randf_range(38, 52),
			"age": 0.0
		}
	)

## Which way water runs at a place, or zero where none runs.
func downstream(point: Vector2) -> Vector2:
	for id in ["road", "village"]:
		if LAYOUT.in_channel(id, point):
			return Vector2(20, 10).normalized() if LAYOUT.run_at(id, point) == "se" else Vector2(-20, 10).normalized()
	return Vector2.ZERO

func _process(delta: float) -> void:
	for id in _ice:
		var ice: Dictionary = _ice[id]
		if ice.grow >= 0.0 and not is_equal_approx(ice.grow, ice.goal):
			ice.grow = move_toward(ice.grow, ice.goal, delta / FREEZE_SECONDS)
			_draw_ice(ice)
	if is_finite(_sweep):
		_sweep += SWEEP_SPEED * delta
		_draw_marks()
		if _sweep > 1200.0:
			_sweep = INF
			_draw_marks()
	for k in range(_skins.size() - 1, -1, -1):
		var s: Dictionary = _skins[k]
		if not is_instance_valid(s.anchor):
			_skins.remove_at(k)
			continue
		s.age += delta
		s.anchor.position += s.velocity * delta
		if s.age > 2.6 and s.prop.prop_state != "none":
			s.prop.set_state("none")
		if s.age > 3.0:
			_anchors.erase(s.anchor)
			s.anchor.queue_free()
			_skins.remove_at(k)

func _exit_tree() -> void:
	if model != null and (not _replaced_floors.is_empty() or not _added_floors.is_empty()):
		var floors: Array = model.floors.filter(
			func(record): return not _added_floors.has(record) and not record.has("canal") and not str(record.get("body_path", "")).begins_with(PATH)
		)
		floors.append_array(_replaced_floors)
		_reindex_floors(floors)
	if model != null and (not _replaced_blockers.is_empty() or not _added_blockers.is_empty()):
		var blockers: Array = model.blockers.filter(func(record): return not _added_blockers.has(record))
		blockers.append_array(_replaced_blockers)
		_reindex_blockers(blockers)
	for entry in _shapes:
		if entry.has("added"):
			if is_instance_valid(entry.added):
				entry.added.queue_free()
		elif is_instance_valid(entry.shape):
			entry.shape.polygon = entry.polygon
			entry.shape.set_deferred("disabled", false)
	for node in _anchors:
		if is_instance_valid(node):
			node.queue_free()
	for node in _bodies:
		if is_instance_valid(node):
			node.queue_free()
