class_name StillwaterCrossing
extends Node
## The ground of Stillwater Crossing: the still pool between the pier and the islet, the stone dam with its gate on the
## pool's west side, the weir on its east side, the ice bridge, the islet gates, the stuck ferry and the ice skins that
## moving water carries away. It shows and applies states that stillwater_world.gd owns. It decides nothing.

const ANCHOR = preload("res://Scripts/World/Runtime/grounded_visual.gd")
const PROP = preload("res://Scripts/World/Art/sheet_prop.gd")
const RIVERS = preload("res://Scripts/World/Terrain/river_course.gd")

const ART := "res://assets/pixel_v1/zone_1/"
const REGION := "Z1L3"
const PATH := "Stillwater:"

## Measured from the pool's station (court3). The pool is today's second gap: 245 by 110, too wide to jump.
const POOL := Rect2(-115, -56, 245, 110)

## The dam and the weir stand on the pool's west and east edges. Neither can be walked on.
const DAM := Rect2(-115, -60, 18, 118)
const WEIR := Rect2(112, -60, 18, 118)

## The gate's slot in the dam, near its north end: river water comes in here while the gate is up.
const MOUTH := Vector2(-100, -38)

## The ice floor that carries the explorer: the pool between the dam and the weir, and 24 units under both banks.
## A foot stands on one floor, so the floor must reach under a foot that is half on the bank and half on the ice.
const ICE := Rect2(-97, -80, 209, 158)

## Where the explorer counts as standing on the ice: anywhere on the ice where only the ice holds them up. A fixed
## rectangle would miss the pool's north edge, and Thermal there would melt the ground under the explorer. The two
## bridges of the islet, by a point on each (course.json). A gate stands across the islet end of each until the player
## has crossed the ice. They follow the curved bank.
const GATES := {"west": Vector2(7268, 3365), "south": Vector2(7600, 3602)}

## How far inland of the bank a gate stands.
const GATE_IN := 8.0

## The land south of the pool that the rivers cut off, inside this box, is the islet. The exit stands on it.
const ISLET_BOX := Rect2(7200, 3159, 700, 580)
const EXIT := Vector2(7430, 3240)

## Moving water this near the pool answers a cold beam.
const RIVER_REACH := 460.0

## Along the pier and the islet beside the pool. The middle of each edge is open: the way onto the ice. The river banks
## have walls of their own.
const RAILS := [Rect2(-97, -62, 29, 6), Rect2(70, -62, 42, 6), Rect2(-97, 56, 29, 6), Rect2(70, 64, 42, 6)]
const FERRY := Vector2(185, 396)
const WOOD := Color("574739")
const WOOD_LIT := Color("8f6a50")
const IRON := Color("434a58")
const IRON_LIT := Color("7e8886")
var world: Node2D
var chunk: Node2D
var model: RefCounted
var at := Vector2.ZERO
var islet := PackedVector2Array()
var gates: Dictionary = {}
var art: Dictionary = {}

## Plain words on the objects (rule 8): the pool says what its water is doing, the wheel where the gate is.
var labels: Dictionary = {}
const POOL_WORDS := {"flowing": "Moving water", "still": "Still water", "frozen": "Frozen"}
const GATE_WORDS := {"up": "Gate: up", "down": "Gate: down"}
var _original_floors: Array = []
var _anchors: Array[Node2D] = []
var _bodies: Array[StaticBody2D] = []
var _ice := false
var _skins: Array = []

func install(host: Node2D, owner_chunk: Node2D, points: Dictionary) -> void:
	world = host
	chunk = owner_chunk
	model = world.models[0]
	at = points.court3
	_original_floors = model.floors.filter(func(record): return record.region == REGION)
	var kept: Array = []
	for record in model.floors:
		if record.region != REGION:
			kept.append(record)
			continue
		for fragment in cut_rect(record.polygon, moved(POOL, at)):
			var piece: Dictionary = record.duplicate(true)
			piece.polygon = fragment
			kept.append(piece)
	_reindex(kept)
	for rail: Rect2 in RAILS:
		_fence("rail", moved(rail, at))
	for land in RIVERS.without([model.rect_poly(ISLET_BOX)], RIVERS.course().water):
		if Geometry2D.is_point_in_polygon(EXIT, land):
			islet = land
	for id in GATES:
		gates[id] = _gate(id, GATES[id])
	_wall("dam", moved(DAM, at))
	_wall("weir", moved(WEIR, at))
	art.pool = PROP.attach(world.prop_art, _anchor(at + POOL.get_center(), 0.0, -1), ART + "pool", "flowing")
	art.dam = PROP.attach(
		world.prop_art,
		_anchor(at + Vector2(DAM.get_center().x, DAM.end.y), 0.0),
		ART + "dam_gate",
		"up"
	)
	art.weir = PROP.attach(
		world.prop_art,
		_anchor(at + Vector2(WEIR.get_center().x, WEIR.end.y), 0.0),
		ART + "weir",
		"spill"
	)
	art.ferry = PROP.attach(world.prop_art, _anchor(at + FERRY, 0.0), ART + "ferry", "idle")
	labels.pool = _label(at + Vector2(7, -50), 0.0)
	labels.gate = _label(at + Vector2(-88, -60), _height(at + Vector2(-88, -74)))

static func moved(rect: Rect2, by: Vector2) -> Rect2:
	return Rect2(rect.position + by, rect.size)

## What is left of a floor beside a hole. Four plain bands keep large banks whole, without long seams.
func cut_rect(polygon: PackedVector2Array, hole: Rect2) -> Array:
	if Geometry2D.intersect_polygons(polygon, model.rect_poly(hole)).is_empty():
		return [polygon]
	var box: Rect2 = model.box_of(polygon).grow(1)
	var x0 := maxf(box.position.x, hole.position.x)
	var x1 := minf(box.end.x, hole.end.x)
	var result: Array = []
	for band: Rect2 in [
		Rect2(box.position, Vector2(hole.position.x - box.position.x, box.size.y)),
		Rect2(Vector2(hole.end.x, box.position.y), Vector2(box.end.x - hole.end.x, box.size.y)),
		Rect2(Vector2(x0, box.position.y), Vector2(x1 - x0, hole.position.y - box.position.y)),
		Rect2(Vector2(x0, hole.end.y), Vector2(x1 - x0, box.end.y - hole.end.y)),
	]:
		if band.size.x > 0.001 and band.size.y > 0.001:
			result.append_array(Geometry2D.intersect_polygons(polygon, model.rect_poly(band)))
	return result

func _reindex(records: Array) -> void:
	model.floors = []
	model.floor_bins = {}
	for record in records:
		model.index_record(record, model.floors, model.floor_bins)

func _height(point: Vector2) -> float:
	var record: Dictionary = world.raised_surface(point)
	return float(record.height) if not record.is_empty() else model.base_height_mainland(point)

func _anchor(point: Vector2, height: float, layer := 0) -> Node2D:
	var anchor: Node2D = ANCHOR.new()
	anchor.position = point
	anchor.elevation = height
	anchor.z_index = layer
	world.district_art_parent(chunk).add_child(anchor)
	_anchors.append(anchor)
	return anchor

func _label(point: Vector2, height: float) -> Label:
	var label := preload("res://Scripts/World/Runtime/state_label.gd").new()
	label.world = world
	label.position = Vector2(-50, -4)
	label.size = Vector2(100, 16)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 10)
	label.add_theme_color_override("font_color", Color("f2f5e4"))
	label.add_theme_color_override("font_outline_color", Color("223c43"))
	label.add_theme_constant_override("outline_size", 3)
	_anchor(point, height, 2).visuals.add_child(label)
	return label

func _box(parent: Node2D, rect: Rect2, color: Color) -> Polygon2D:
	var shape := Polygon2D.new()
	shape.polygon = PackedVector2Array(
		[rect.position, Vector2(rect.end.x, rect.position.y), rect.end, Vector2(rect.position.x, rect.end.y)]
	)
	shape.color = color
	parent.add_child(shape)
	return shape

func _body(id: String, area: Rect2) -> StaticBody2D:
	var body := StaticBody2D.new()
	body.name = "Stillwater_%s_%d" % [id, _bodies.size()]
	body.position = area.get_center() - chunk.ground_origin
	body.collision_layer = 8
	body.collision_mask = 4
	var collision := CollisionShape2D.new()
	var shape := RectangleShape2D.new()
	shape.size = area.size
	collision.shape = shape
	body.add_child(collision)
	chunk.add_child(body)
	_bodies.append(body)
	return body

## A stone wall in the water: nobody walks along it around the pool.
func _wall(id: String, area: Rect2) -> void:
	_body(id, area)
	model.add_blocker(model.rect_poly(area), REGION, 8, false, PATH + id)

## Posts every 32 units with beams between.
func _fence(id: String, area: Rect2) -> void:
	var along := Vector2.RIGHT if area.size.x > area.size.y else Vector2.DOWN
	var length := maxf(area.size.x, area.size.y)
	_wall(id, area)
	var start := area.get_center() - along * length * 0.5
	var count := maxi(1, ceili(length / 32.0))
	var step := length / count
	for k in count + 1:
		var post_at := start + along * step * k
		var anchor := _anchor(post_at, _height(post_at))
		_box(anchor.visuals, Rect2(-3, -26, 6, 26), WOOD)
		_box(anchor.visuals, Rect2(-3, -26, 2, 26), WOOD_LIT)
		_box(anchor.visuals, Rect2(-3, -28, 6, 2), Color("fcfdf5"))
		if k == count:
			continue
		for rise in [10, 19]:
			_box(
				anchor.visuals,
				Rect2(3, -rise, step - 6, 3) if along == Vector2.RIGHT else Rect2(-1, -rise, 3, step),
				WOOD
			)

## The islet end of a bridge: the shore that lies nearest the exit.
func _landing(bridge: Vector2) -> PackedVector2Array:
	var best := PackedVector2Array()
	var least := INF
	for arch in model.arches:
		if arch.at.distance_to(bridge) > 40.0:
			continue
		for line: PackedVector2Array in arch.shores:
			var middle: Vector2 = model.box_of(line).get_center()
			if middle.distance_to(EXIT) < least:
				least = middle.distance_to(EXIT)
				best = line
	return best

## Iron bars across the islet end of a bridge, on the land beside the bank. Both ends turn back to the bank, where the
## walls of the bank go on. It sinks when it opens.
func _gate(id: String, bridge: Vector2) -> Dictionary:
	var bank := _landing(bridge)
	var inland := (bank[-1] - bank[0]).normalized().orthogonal()
	if not Geometry2D.is_point_in_polygon((bank[0] + bank[-1]) * .5 + inland * 20.0, islet):
		inland = -inland
	var line := PackedVector2Array([bank[0]])
	for p in bank:
		line.append(p + inland * GATE_IN)
	line.append(bank[-1])
	var area: PackedVector2Array = Geometry2D.offset_polyline(
		line,
		4.0,
		Geometry2D.JOIN_MITER,
		Geometry2D.END_SQUARE
	)[0]
	var body := StaticBody2D.new()
	body.name = "Stillwater_%s_%d" % [id, _bodies.size()]
	body.collision_layer = 8
	body.collision_mask = 4
	var shape := CollisionPolygon2D.new()
	var local := PackedVector2Array()
	for p in area:
		local.append(p - chunk.ground_origin)
	shape.polygon = local
	body.add_child(shape)
	chunk.add_child(body)
	_bodies.append(body)
	model.add_blocker(area, REGION, 8, false, PATH + id)
	var record: Dictionary = model.blockers.back()
	# Posts every 32 units along the curve.
	var curve := Curve2D.new()
	for p in line.slice(1, line.size() - 1):
		curve.add_point(p)
	var count := maxi(1, ceili(curve.get_baked_length() / 32.0))
	var posts: Array = []
	for k in count + 1:
		posts.append(curve.sample_baked(curve.get_baked_length() * k / count).round())
	var bars: Array = []
	for k in posts.size():
		var here: Vector2 = posts[k]
		var anchor := _anchor(here, _height(here))
		var post := [
			_box(anchor.visuals, Rect2(-3, -26, 6, 26), IRON), _box(anchor.visuals, Rect2(-3, -26, 2, 26), IRON_LIT),
			_box(anchor.visuals, Rect2(-3, -28, 6, 2), Color("fcfdf5")),
		]
		# An open gate leaves only its two end posts. A row of posts up the screen would still look closed.
		if k > 0 and k < count:
			bars.append_array(post)
		if k == count:
			continue
		var way: Vector2 = posts[k + 1] - here - Vector2(0, _height(posts[k + 1]) - _height(here))
		for rise in [8, 15, 22]:
			var beam := _box(anchor.visuals, Rect2(0, 0, 1, 1), IRON)
			# As thick along a steep bank as along a level one.
			var ends := PackedVector2Array()
			for corner: Vector2 in [Vector2(-1, 0), Vector2(2, 0), Vector2(2, 3), Vector2(-1, 3)]:
				ends.append(corner + Vector2(0, -rise))
				ends.append(corner + way + Vector2(0, -rise))
			beam.polygon = Geometry2D.convex_hull(ends)
			bars.append(beam)
		if k % 2 == 0:
			bars.append(
				_box(anchor.visuals, Rect2((way * .5).round() + Vector2(-5, -20), Vector2(10, 9)), Color("f5b23c"))
			)
	return {"body": body, "record": record, "bars": bars}

# ---------------------------------------------------------------- places

func pool_rect() -> Rect2:
	return moved(POOL, at)

func ice_rect() -> Rect2:
	return moved(ICE, at)

func on_river(point: Vector2) -> bool:
	return point.distance_to(at) < RIVER_REACH and RIVERS.within(point, RIVERS.course().water) \
			and not model.supported_box(Rect2(point - Vector2.ONE, Vector2(2, 2)))

func on_islet(point: Vector2) -> bool:
	return Geometry2D.is_point_in_polygon(point, islet)

func islet_rect() -> Rect2:
	return model.box_of(islet)

func on_ice(point: Vector2) -> bool:
	return _ice and ice_rect().has_point(point) and not model.supported_without(point, PATH + "ice")

# ---------------------------------------------------------------- states

func _set_ice(present: bool) -> void:
	if _ice == present:
		return
	_ice = present
	if present:
		model.add_floor(model.rect_poly(ice_rect()), REGION, "bridge", 0, false, PATH + "ice")
	else:
		_reindex(model.floors.filter(func(record): return record.body_path != PATH + "ice"))

## gate: up or down. pool: flowing, still or frozen. crossed opens the islet gates.
func present(gate: String, pool: String, crossed: bool) -> void:
	_set_ice(pool == "frozen")
	art.dam.set_state(gate)
	art.weir.set_state("spill" if gate == "up" and pool != "frozen" else "dry")
	art.pool.set_state(pool)
	labels.pool.text = POOL_WORDS.get(pool, "")
	labels.gate.text = GATE_WORDS.get(gate, "")
	for id in gates:
		gates[id].body.collision_layer = 0 if crossed else 8
		gates[id].record.layer = 0 if crossed else 8
		for bar in gates[id].bars:
			bar.visible = not crossed

## A thin skin of ice where the cold beam meets moving water. The water carries it off downstream: south in the
## river, east over the weir in the pool. Nothing is saved.
func skin(point: Vector2, downstream: Vector2) -> void:
	if _skins.size() > 14:
		return
	var anchor := _anchor(point + Vector2(randf_range(-10, 10), randf_range(-6, 6)), 0.0, -1)
	var prop: Node2D = PROP.attach(world.prop_art, anchor, ART + "ice_skin", "drift")
	# Reduced Effects: the skins still form and fade, but nothing slides across the screen.
	var reduced: bool = world.get_node("/root/PlayerSave").data.get("extras", {}).get("level1_reduced_effects", false)
	_skins.append(
		{
			"anchor": anchor,
			"prop": prop,
			"velocity": Vector2.ZERO if reduced else downstream * randf_range(38, 52),
			"age": 0.0
		}
	)

func _process(delta: float) -> void:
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
	if model != null and not _original_floors.is_empty():
		var retained: Array = model.floors.filter(func(record): return record.region != REGION)
		retained.append_array(_original_floors)
		_reindex(retained)
		var blockers: Array = model.blockers.filter(func(record): return not str(record.source_path).begins_with(PATH))
		model.blockers = []
		model.blocker_bins = {}
		for record in blockers:
			model.index_record(record, model.blockers, model.blocker_bins)
	for node in _anchors + _bodies:
		if is_instance_valid(node):
			node.queue_free()
