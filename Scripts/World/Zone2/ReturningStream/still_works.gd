class_name StillWorks
extends Node
## Z2L4 Returning Stream: the still's ground and its things. Blockers: the still, its trough, the spring's rock, Finn's
## dam, and Finn while he stands there. The stream bed below the dam is ground while it is dry: a "channel" floor 20
## below the banks in each of LAYOUT.SLICES slices, with thin rails along the banks so nobody walks down into it, as the
## Canal's dry channels (Z1L4). When the stream comes back the slices go one by one from the dam down: then the painter
## draws water there again, as before. Drawn here: the still (pond, glass, gutter, trough), the sun shade and its lever,
## the spring's rock, pipe and tap, Finn's dam, Finn, and the words on them. It shows the states
## returning_stream_world.gd gives it and decides nothing.

const ANCHOR = preload("res://Scripts/World/Runtime/grounded_visual.gd")
const PROP = preload("res://Scripts/World/Art/sheet_prop.gd")
const LAYOUT = preload("res://Scripts/World/Zone2/ReturningStream/still_layout.gd")
const GLOW = preload("res://Scripts/World/Runtime/interaction_glow.gd")
const CAST = preload("res://Actors/Characters/CastActor.tscn")

const ART := "res://assets/pixel_v1/zone_2/"
const PATH := "Still:"
const RAIL := 8.0

## What the explorer works on and what it changes: labels and prompts keep off these (interaction_glow.gd). From the
## pivot.
const POND_BOX := Rect2(-54, -66, 110, 90)
const TAP_BOX := Rect2(-34, -56, 60, 68)
const SHADE_BOX := Rect2(-62, -96, 122, 124)
const SHADE_WORDS := {"closed": "Sun shade: closed", "open": "Sun shade: open"}
const SPRING_WORDS := {"off": "Spring tap: off", "on": "Spring tap: on, cold water"}
const POND_WORDS := {"still": "Pond: in the shade", "steaming": "Pond: warm", "cold": "Pond: cold"}
const GLASS_WORDS := {"drops": "Glass: drops forming", "running": "Glass: fresh water running"}
var world: Node2D
var chunk: Node2D
var model: RefCounted
var region := ""

## What is shown now, read by the checks.
var shown: Dictionary = {}
var art: Dictionary = {}
var labels: Dictionary = {}
var anchors: Dictionary = {}
var still := false
var finn: Node2D
var bank := 20.0
var bed_height := 0.0

## Per slice: [{polygon, path}], and its rails.
var beds: Array = []
var rails: Array = []
var _supports: Dictionary = {}
var _added_blockers: Array = []
var _added_floors: Array = []
var _anchors: Array[Node2D] = []
var _bodies: Array[StaticBody2D] = []
var _finn_body: StaticBody2D

## Set when a present() changed the bed's ground; the provider reads and clears it.
var ground_changed := false

func install(host: Node2D, owner_chunk: Node2D) -> bool:
	world = host
	chunk = owner_chunk
	region = chunk.subregion_id
	model = world.geometry.region_models[region]
	var at: Dictionary = LAYOUT.PLACES
	bank = float(model.height_record(LAYOUT.STILL).get("height", 20.0))
	var things := _body("things")
	_wall_shape(things, LAYOUT.still_poly(), "still")
	_wall_shape(things, LAYOUT.trough_poly(), "trough")
	_wall_shape(things, _diamond(at.rock, Vector2(18, 9)), "rock")
	_wall_shape(things, _diamond(at.shade, Vector2(9, 5)), "winch")
	_wall_shape(things, LAYOUT.dam_poly(), "dam")
	things.collision_layer = 8
	_finn_body = _body("finn")
	_wall_shape(_finn_body, _diamond(at.finn, Vector2(9, 5)), "finn")
	_finn_body.collision_layer = 8
	_build_bed()
	art.still = PROP.attach(world.prop_art, _anchor("still", at.still, bank), ART + "solar_still", "still")
	art.shade = PROP.attach(
		world.prop_art,
		_anchor("shade", at.still + Vector2(0, 0.5), bank),
		ART + "sun_shade",
		"closed"
	)
	art.spring = PROP.attach(world.prop_art, _anchor("spring", at.rock, bank), ART + "spring_tap", "off")
	art.dam = PROP.attach(world.prop_art, _anchor("dam", at.dam, bed_height), ART + "finn_dam", "shut")
	for piece in [["still", POND_BOX], ["spring", TAP_BOX], ["shade", SHADE_BOX]]:
		anchors[piece[0]].set_meta(GLOW.BOX, piece[1])
		anchors[piece[0]].add_to_group(GLOW.KEEP_CLEAR)
	# Finn, the hooded figure from the Frozen Dock, watching from the dam's east end.
	var place := _anchor("finn", at.finn, bank)
	finn = CAST.instantiate()
	finn.cast_id = "finn"
	finn.facing = "south_west"
	place.visuals.add_child(finn)
	labels.still = _label(_anchor("still_words", at.still + Vector2(0, 1), bank, 3).visuals, Vector2(142, -42))
	labels.glass = _label(_anchor("glass_words", at.still + Vector2(0, 1), bank, 3).visuals, Vector2(142, -28))
	for id in ["still", "glass"]:
		labels[id].horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	labels.shade = _label(
		_anchor("shade_words", LAYOUT.STANDS.shade + Vector2(0, 1), bank, 3).visuals,
		Vector2(-20, 22)
	)
	labels.spring = _label(_anchor("spring_words", at.rock + Vector2(0, 1), bank, 3).visuals, Vector2(-70, 38))
	labels.stream = _label(_anchor("stream_words", Vector2(10415, 7838), bed_height, 3).visuals, Vector2.ZERO)
	labels.stream.reach = 110.0
	return true

# ---------------------------------------------------------------- ground

static func _diamond(c: Vector2, half: Vector2) -> PackedVector2Array:
	return PackedVector2Array(
		[c + Vector2(-half.x, 0), c + Vector2(0, -half.y), c + Vector2(half.x, 0), c + Vector2(0, half.y)]
	)

func _body(id: String) -> StaticBody2D:
	var body := StaticBody2D.new()
	body.name = "Still_" + id
	body.collision_layer = 0
	body.collision_mask = 4
	chunk.add_child(body)
	_bodies.append(body)
	return body

## Each blocker is a shape of its own: its record in the shared ground, its polygon in physics.
func _wall_shape(body: StaticBody2D, polygon: PackedVector2Array, id: String, layer := 8) -> Dictionary:
	model.add_blocker(polygon, region, layer, false, PATH + id)
	var record: Dictionary = model.blockers[-1]
	_added_blockers.append(record)
	var shape := CollisionPolygon2D.new()
	var local := PackedVector2Array()
	for p in polygon:
		local.append(p - chunk.ground_origin)
	shape.polygon = local
	body.add_child(shape)
	return record

static func _box(points: PackedVector2Array) -> Rect2:
	var box := Rect2(points[0], Vector2.ZERO)
	for p in points:
		box = box.expand(p)
	return box

static func _area(polygon: PackedVector2Array) -> float:
	var total := 0.0
	for i in polygon.size():
		total += polygon[i].cross(polygon[(i + 1) % polygon.size()])
	return total * 0.5

## What is left of a polygon beside a hole of any shape, never with a hole contour: a hole wholly inside is first split
## off by a line through it (as the Canal's cut).
static func subtract(polygon: PackedVector2Array, hole: PackedVector2Array) -> Array:
	if Geometry2D.intersect_polygons(polygon, hole).is_empty():
		return [polygon]
	var parts: Array = Geometry2D.clip_polygons(polygon, hole)
	var enclosed := false
	for part in parts:
		if Geometry2D.is_polygon_clockwise(part) != Geometry2D.is_polygon_clockwise(polygon):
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
		var quad := PackedVector2Array(
			[half.position, Vector2(half.end.x, half.position.y), half.end, Vector2(half.position.x, half.end.y)]
		)
		for piece in Geometry2D.intersect_polygons(polygon, quad):
			if piece.size() >= 3:
				result.append_array(subtract(piece, hole))
	return result

## The dry bed: each slice of the bed's box with all the land floors cut out of it, so only the stream's water is left.
func _build_bed() -> void:
	var land: Array = model.floors.filter(
		func(record): return str(record.get("kind", "")) != "bridge" and not record.has("still")
	)
	var offset := 0.0
	if model.get("terraces") != null:
		offset = float(model.terraces.offset_at(LAYOUT.DAM))
	bed_height = bank - 20.0
	for k in LAYOUT.SLICES:
		var pieces: Array = [LAYOUT.slice_box(k)]
		var area := _box(pieces[0])
		for record in land:
			if not record.bounds.intersects(area):
				continue
			var next: Array = []
			for piece in pieces:
				next.append_array(subtract(piece, record.polygon))
			pieces = next
		var slice: Array = []
		for piece in pieces:
			if piece.size() < 3 or absf(_area(piece)) < 40.0:
				continue
			slice.append({"polygon": piece, "path": "bed:%d:%d" % [k, slice.size()], "height": bed_height - offset})
		beds.append(slice)
		rails.append(_build_rails(k, slice))

func _water_at(point: Vector2) -> bool:
	return model.height_record(point).is_empty()

## Thin walls on the edges of a slice that face land. Shut while the slice is dry, open when it holds water (water
## already stops a walker, and a step off a bank into water is a fall, as at every river).
func _build_rails(k: int, slice: Array) -> Dictionary:
	var body := _body("rails%d" % k)
	var records: Array = []
	for piece in slice:
		var p: PackedVector2Array = piece.polygon
		var outward := 1.0 if Geometry2D.is_polygon_clockwise(p) else -1.0
		for i in p.size():
			var a: Vector2 = p[i]
			var b: Vector2 = p[(i + 1) % p.size()]
			if a.distance_to(b) < 1.0:
				continue
			var normal := (b - a).normalized().orthogonal() * outward
			# Which side is out: the one not inside the piece.
			if Geometry2D.is_point_in_polygon((a + b) * 0.5 + normal * 3.0, p):
				normal = -normal
			var steps := maxi(1, roundi(a.distance_to(b) / 8.0))
			var start := -1
			for s in steps + 1:
				var land := s < steps and not _water_at(a.lerp(b, (s + 0.5) / steps) + normal * 10.0)
				if land and start < 0:
					start = s
				elif not land and start >= 0:
					records.append(
						_wall_shape(
							body,
							_strip(a.lerp(b, float(start) / steps), a.lerp(b, float(s) / steps), RAIL),
							"rail:%d" % k,
							0
						)
					)
					start = -1
	return {"body": body, "records": records, "shut": false}

static func _strip(a: Vector2, b: Vector2, width: float) -> PackedVector2Array:
	var across := (b - a).normalized().orthogonal() * width * 0.5
	var along := (b - a).normalized() * 2.0
	return PackedVector2Array([a - along - across, b + along - across, b + along + across, a - along + across])

func _shut(rail: Dictionary, shut: bool) -> void:
	if rail.shut == shut:
		return
	rail.shut = shut
	rail.body.collision_layer = 8 if shut else 0
	for record in rail.records:
		record.layer = 8 if shut else 0

## A slice of the bed as ground (dry) or not (water).
func _support(k: int, dry: bool) -> bool:
	if _supports.has(k) == dry:
		return false
	if dry:
		for piece in beds[k]:
			model.add_floor(piece.polygon, region, "channel", piece.height, false, "")
			model.floors[-1]["still"] = PATH + piece.path
			_added_floors.append(model.floors[-1])
		_supports[k] = true
	else:
		var tags: Array = beds[k].map(func(piece): return PATH + piece.path)
		_reindex_floors(model.floors.filter(func(record): return not tags.has(record.get("still", ""))))
		_supports.erase(k)
	return true

func _reindex_floors(records: Array) -> void:
	model.floors = []
	model.floor_bins = {}
	for record in records:
		model.index_record(record, model.floors, model.floor_bins)

func _repaint() -> void:
	var layers: Variant = world.get("art_layers")
	if not layers is Array:
		return
	for layer in layers:
		if is_instance_valid(layer) and layer.has_method("queue_refresh"):
			layer.queue_refresh()

# ---------------------------------------------------------------- art

func _anchor(id: String, at: Vector2, height: float, layer := 0) -> Node2D:
	var anchor: Node2D = ANCHOR.new()
	anchor.name = "Still_" + id
	anchor.position = at
	anchor.elevation = height
	anchor.z_index = layer
	world.district_art_parent(chunk).add_child(anchor)
	_anchors.append(anchor)
	anchors[id] = anchor
	return anchor

func _label(parent: Node2D, offset: Vector2) -> Label:
	var label := preload("res://Scripts/World/Runtime/state_label.gd").new()
	label.world = world
	label.position = Vector2(-80, -4) + offset
	label.size = Vector2(160, 16)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 10)
	label.add_theme_color_override("font_color", Color("f2f5e4"))
	label.add_theme_color_override("font_outline_color", Color("223c43"))
	label.add_theme_constant_override("outline_size", 3)
	label.z_index = 3
	parent.add_child(label)
	return label

# ---------------------------------------------------------------- states

## view: shade ("closed", "open"), spring ("off", "on"), pond ("still", "steaming", "cold"), glass ("clear", "drops",
## "running"), filled (how many slices of the bed hold water, 0 to LAYOUT.SLICES), dam ("shut", "open"), finn ("there",
## "leaving", "gone") and finn_t (0 to 1 along his way out), instant (no motion).
func present(view: Dictionary) -> void:
	shown = view.duplicate()
	var instant: bool = view.get("instant", false) or still
	var shade: String = view.get("shade", "closed")
	var spring: String = view.get("spring", "off")
	var pond: String = view.get("pond", "still")
	var glass: String = view.get("glass", "clear")
	var look := pond + ("_wet" if spring == "on" else "")
	if glass in ["drops", "running"]:
		look = glass
	_show(art.still, look, instant)
	_show(art.shade, shade, instant)
	_show(art.spring, spring, instant)
	_show(art.dam, view.get("dam", "shut"), instant)
	labels.shade.text = SHADE_WORDS.get(shade, "")
	labels.spring.text = SPRING_WORDS.get(spring, "")
	labels.still.text = POND_WORDS.get(pond, "")
	labels.glass.text = GLASS_WORDS.get(glass, "")
	var filled: int = clampi(int(view.get("filled", 0)), 0, LAYOUT.SLICES)
	var changed := false
	for k in LAYOUT.SLICES:
		changed = _support(k, k >= filled) or changed
		_shut(rails[k], k >= filled)
	labels.stream.text = "Stream bed: dry" if filled == 0 else ("Stream: running" if filled >= LAYOUT.SLICES else "")
	if changed:
		_repaint()
		ground_changed = true
	if world.get("landmarks") != null:
		world.landmarks.show_state(region, landmark_state())
	var who: String = view.get("finn", "there")
	var t: float = clampf(float(view.get("finn_t", 0.0)), 0.0, 1.0)
	anchors.finn.visible = who != "gone"
	anchors.finn.position = LAYOUT.PLACES.finn.lerp(LAYOUT.PLACES.finn_gone, t if who == "leaving" else 0.0)
	anchors.finn.modulate.a = 1.0 if who != "leaving" else clampf((1.0 - t) / 0.3, 0.0, 1.0)
	if is_instance_valid(finn):
		finn.facing = "north_east" if who == "leaving" else "south_west"
	_finn_body.collision_layer = 8 if who == "there" else 0
	for record in _added_blockers:
		if str(record.get("source_path", record.get("path", ""))) == PATH + "finn":
			record.layer = 8 if who == "there" else 0

## The waterfall on the level's landmark is dry until the stream has filled its bed again.
func landmark_state() -> String:
	return "standing" if int(shown.get("filled", 0)) >= LAYOUT.SLICES else "dry"

func _show(prop: Node2D, state: String, instant: bool) -> void:
	prop.set_state(state)
	if instant and prop.is_inside_tree():
		prop.follow(true)

## Every look of the stream bed, for the terrain bake: dry, then filled one slice at a time from the dam down.
func bake_views() -> Array:
	var views: Array = []
	for k in LAYOUT.SLICES + 1:
		views.append({"filled": k, "instant": true})
	return views

func _exit_tree() -> void:
	if model != null:
		var blockers: Array = model.blockers.filter(func(record): return not _added_blockers.has(record))
		model.blockers = []
		model.blocker_bins = {}
		for record in blockers:
			model.index_record(record, model.blockers, model.blocker_bins)
		_reindex_floors(model.floors.filter(func(record): return not record.has("still")))
	for node in _anchors:
		if is_instance_valid(node):
			node.queue_free()
	for node in _bodies:
		if is_instance_valid(node):
			node.queue_free()

## Whether a place lies in a slice of the bed that holds water now.
func in_wet_bed(at: Vector2) -> bool:
	var filled: int = clampi(int(shown.get("filled", 0)), 0, LAYOUT.SLICES)
	for k in filled:
		for piece in beds[k]:
			if Geometry2D.is_point_in_polygon(at, piece.polygon):
				return true
	return false
