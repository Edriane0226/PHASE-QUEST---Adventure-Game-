extends Node
## Z1L6 Frozen Dock (ADV-04, 6 December 2026): the dry dock's ground and its things. Cuts the basin and the mouth in
## front of its gate out of the floors as bands of whole cells (dock_layout.gd), so the terrain painter draws them as
## water with straight banks. The basin is ground only while it is frozen: then its ice carries the explorer. Rails
## along its edges keep people out of it otherwise, and the gate edge always.
## Drawn here: the basin (dock_pit: its stone walls, the dry floor, the water, the ice; under everyone), Finn's boat,
## the gate and its hand wheel, the harbour ice in front of the gate (cell by cell, melting away from the gate), the
## broken pieces that float once it has melted, the rest of the harbour's ice, the warm light on the horizon, and the
## words on them. It shows the states frozen_dock_world.gd gives it and decides nothing.
const ANCHOR = preload("res://Scripts/World/Runtime/grounded_visual.gd")
const PROP = preload("res://Scripts/World/Art/sheet_prop.gd")
const GRID_ICE = preload("res://Scripts/World/Art/grid_ice.gd")
const CANAL = preload("res://Scripts/World/Zone1/canal_waterworks.gd")
const LAYOUT = preload("res://Scripts/World/Zone1/dock_layout.gd")
const ART := "res://assets/pixel_v1/zone_1/"
const PATH := "Dock:"
const ICE := Color("b4f5e3")
const ICE_ALT := Color("a3e8dc")
const ICE_DEEP := Color("6cc6cf")
const ICE_LIT := Color("fcfdf5")
const RAIL := 4.0
## The harbour ice melts away from the gate over this time; water pours through the open gate for this long.
const MELT_SECONDS := 1.5
const POUR_SECONDS := 2.5
const HARBOUR_WORDS := {"solid":"Harbour ice", "liquid":"Open water"}
const GATE_WORDS := {"closed":"Gate shut", "open":"Gate open"}
const BASIN_WORDS := {"dry":"Dock: dry", "full":"Dock: full", "frozen":"Dock: frozen"}
var world: Node2D
var chunk: Node2D
var model: RefCounted
var region := ""
## What is shown now, read by the checks.
var shown: Dictionary = {}
var art: Dictionary = {}
var labels: Dictionary = {}
var still := false
var _rails: Dictionary = {}
var _supports: Dictionary = {}
var _replaced_floors: Array = []
var _added_floors: Array = []
var _added_blockers: Array = []
var _anchors: Array[Node2D] = []
var _bodies: Array[StaticBody2D] = []
var _patch: Array = []
var _patch_reach := 1.0
var _patch_melt := 0.0
var _patch_goal := 0.0
var _bits: Array = []
var _rest_ice: Node2D
var _horizon: Node2D
var _boat_anchor: Node2D
var _pour := 0.0

func install(host: Node2D, owner_chunk: Node2D) -> bool:
	world = host
	chunk = owner_chunk
	region = chunk.subregion_id
	model = world.geometry.region_models[region]
	_cut_floors([LAYOUT.poly(LAYOUT.BASIN), LAYOUT.poly(LAYOUT.MOUTH)])
	var body := _body("rails")
	for edge in LAYOUT.edges():
		_rails[edge[2]] = {"record":_wall_shape(body, CANAL._strip(edge[0], edge[1], RAIL), "rail:" + edge[2]), "shut":true, "body":body}
	body.collision_layer = 8
	_build_ice()
	art.pit = PROP.attach(world.prop_art, _anchor(LAYOUT.PLACES.near_corner, 0.0, -1), ART + "dock_pit", "dry")
	_boat_anchor = _anchor(LAYOUT.PLACES.centre, 0.0)
	art.boat = PROP.attach(world.prop_art, _boat_anchor, ART + "finn_boat", "blocks")
	# The gate's sheet holds the wheel too. It is sorted by the wheel, which stands nearest the viewer; the gate is
	# drawn where it belongs.
	var gate_anchor := _anchor(LAYOUT.PLACES.wheel, 0.0)
	var shift := Node2D.new()
	gate_anchor.visuals.add_child(shift)
	shift.position = LAYOUT.PLACES.gate - LAYOUT.PLACES.wheel
	art.gate = PROP.attach(world.prop_art, gate_anchor, ART + "dock_gate", "closed")
	art.gate.get_parent().reparent(shift, false)
	labels.harbour = _label(LAYOUT.PLACES.harbour + Vector2(0, 6), 0.0)
	labels.gate = _label(LAYOUT.PLACES.gate + Vector2(14, -2), 22.0)
	labels.basin = _label(LAYOUT.at(506.5, 107.0), 0.0)
	return true

# ---------------------------------------------------------------- ground

func _cut_floors(cuts: Array) -> void:
	var kept: Array = []
	for record in model.floors:
		if record.has("dock"):
			kept.append(record)
			continue
		var fragments: Array = [record.polygon]
		var touched := false
		for cut: PackedVector2Array in cuts:
			if not record.bounds.intersects(CANAL._box(cut)): continue
			var next: Array = []
			for fragment in fragments:
				var pieces: Array = CANAL.subtract(fragment, cut)
				if pieces.size() != 1 or pieces[0] != fragment: touched = true
				next.append_array(pieces)
			fragments = next
		if not touched:
			kept.append(record)
			continue
		_replaced_floors.append(record)
		for polygon in fragments:
			if polygon.size() < 3 or absf(CANAL._area(polygon)) < 1.0: continue
			var piece: Dictionary = record.duplicate()
			piece.polygon = polygon
			kept.append(piece)
			_added_floors.append(piece)
	_reindex_floors(kept)

func _reindex_floors(records: Array) -> void:
	model.floors = []
	model.floor_bins = {}
	for record in records: model.index_record(record, model.floors, model.floor_bins)

func _support(id: String, present: bool) -> bool:
	if _supports.has(id) == present: return false
	if present:
		model.add_floor(LAYOUT.poly(LAYOUT.BASIN), region, "terrace", 0.0, false, "")
		model.floors[-1]["dock"] = PATH + id
		_added_floors.append(model.floors[-1])
		_supports[id] = true
	else:
		_reindex_floors(model.floors.filter(func(record): return record.get("dock", "") != PATH + id))
		_supports.erase(id)
	return true

func _body(id: String) -> StaticBody2D:
	var body := StaticBody2D.new()
	body.name = "Dock_" + id
	body.collision_layer = 0
	body.collision_mask = 4
	chunk.add_child(body)
	_bodies.append(body)
	return body

## Each rail is a shape of its own, so it can open alone: its blocker in the shared ground, its polygon in physics.
func _wall_shape(body: StaticBody2D, polygon: PackedVector2Array, id: String) -> Dictionary:
	model.add_blocker(polygon, region, 8, false, PATH + id)
	var record: Dictionary = model.blockers[-1]
	_added_blockers.append(record)
	var shape := CollisionPolygon2D.new()
	var local := PackedVector2Array()
	for p in polygon: local.append(p - chunk.ground_origin)
	shape.polygon = local
	body.add_child(shape)
	return {"blocker":record, "shape":shape}

## The one body of the four rails. The device target for the water in the dock is its child: the beam stops at the
## rail, and a hit on the rail is a hit on that water.
func rails_body() -> StaticBody2D:
	return _rails.get("north", {}).get("body")

func _shut(id: String, shut: bool) -> void:
	var rail: Dictionary = _rails[id]
	if rail.shut == shut: return
	rail.shut = shut
	rail.record.blocker.layer = 8 if shut else 0
	rail.record.shape.set_deferred("disabled", not shut)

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
	var label := Label.new()
	label.position = Vector2(-60, -4)
	label.size = Vector2(120, 16)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 10)
	label.add_theme_color_override("font_color", Color("f2f5e4"))
	label.add_theme_color_override("font_outline_color", Color("223c43"))
	label.add_theme_constant_override("outline_size", 3)
	_anchor(point, height, 3).visuals.add_child(label)
	return label

static func _water(at: Vector2, model_ref: RefCounted) -> bool:
	return model_ref.height_record(at).is_empty()

## The harbour ice in front of the gate, cell by cell on the open water; each cell remembers how far it lies from the
## gate, so it melts away from the gate. Some cells get a floating piece once it has melted. The rest of the harbour's
## ice is laid as before (grid_ice.gd), on open water outside the patch and the mouth.
func _build_ice() -> void:
	var root := _anchor(LAYOUT.PLACES.gate, 0.0, -1)
	var gate: Vector2 = LAYOUT.PLACES.gate
	var far := 1.0
	for cell in LAYOUT.cells(LAYOUT.PATCH):
		var at := LAYOUT.at(cell.x, cell.y)
		if not _water(at, model) or LAYOUT.in_basin(at): continue
		var group := Node2D.new()
		root.visuals.add_child(group)
		var top: Vector2 = (at - root.position).round()
		var diamond := PackedVector2Array([top + Vector2(0, -10), top + Vector2(20, 0), top + Vector2(0, 10), top + Vector2(-20, 0)])
		var tone := absi(cell.x * 7 + cell.y * 13) % 5
		_poly(group, diamond, ICE if tone != 0 else ICE_ALT)
		for edge in [[top + Vector2(-20, 0), top + Vector2(0, -10), ICE_LIT], [top + Vector2(0, 10), top + Vector2(20, 0), ICE_DEEP]]:
			var line := Line2D.new()
			line.width = 1
			line.default_color = edge[2]
			line.antialiased = false
			line.points = PackedVector2Array([edge[0], edge[1]])
			group.add_child(line)
		if tone == 2:
			for s in 4: _poly(group, LAYOUT.rect_poly(Rect2(top + Vector2(-8 + s * 4, -2 + (s % 2) * 2), Vector2(4, 1))), ICE_DEEP)
		var d := at.distance_to(gate)
		far = maxf(far, d)
		_patch.append({"node":group, "d":d})
		if (cell.x * 3 + cell.y) % 7 == 0:
			var bit: Node2D = PROP.attach(world.prop_art, _anchor(at + Vector2(randf_range(-6, 6), randf_range(-3, 3)).round(), 0.0, -1), ART + "ice_bits", "idle")
			bit.get_parent().get_parent().get_parent().visible = false
			_bits.append(bit)
	_patch_reach = far + 1.0
	_rest_ice = _anchor(LAYOUT.HARBOUR_ICE.position, 0.0, -1)
	var open_water := func(at: Vector2) -> bool:
		return _water(at, model) and not LAYOUT.inside(LAYOUT.PATCH, at) and not LAYOUT.inside(LAYOUT.MOUTH, at)
	GRID_ICE.lay(_rest_ice.visuals, LAYOUT.HARBOUR_ICE.position, LAYOUT.rect_poly(LAYOUT.HARBOUR_ICE), open_water)
	_horizon = _anchor(LAYOUT.HORIZON, 0.0, -1)
	for band in [[Rect2(-90, -6, 180, 4), Color("f5b23c")], [Rect2(-60, -10, 120, 4), Color("ffd77e")], [Rect2(-30, -13, 60, 3), Color("fff1c4")]]:
		_poly(_horizon.visuals, LAYOUT.rect_poly(band[0]), band[1])

func _draw_patch() -> void:
	for piece in _patch: piece.node.visible = piece.d >= _patch_melt * _patch_reach
	var melted := _patch_melt >= 1.0
	for bit in _bits: bit.get_parent().get_parent().get_parent().visible = melted and not shown.get("away", false)

# ---------------------------------------------------------------- states

## view: harbour ("solid", "liquid"), gate ("closed", "open"), basin ("dry", "full", "frozen"), boat ("blocks",
## "floating", "held", "away"), away (the rest of the harbour's ice has broken up), instant (no motion), pour (the
## water has just begun to come in).
func present(view: Dictionary) -> void:
	var was := shown
	shown = view.duplicate()
	var instant: bool = view.get("instant", false) or still or was.is_empty()
	var basin: String = view.get("basin", "dry")
	var changed := _support("ice", basin == "frozen")
	for id in ["north", "south", "west"]: _shut(id, basin != "frozen")
	_shut("gate", true)
	var harbour: String = view.get("harbour", "solid")
	_patch_goal = 1.0 if harbour == "liquid" else 0.0
	if instant: _patch_melt = _patch_goal
	_draw_patch()
	var away: bool = view.get("away", false)
	_rest_ice.visible = not away
	_horizon.visible = away
	if view.get("pour", false) and not instant: _pour = POUR_SECONDS
	elif instant: _pour = 0.0
	_show_state(art.pit, basin, instant)
	var boat: String = view.get("boat", "blocks")
	_boat_anchor.visible = boat != "away"
	if boat != "away": _show_state(art.boat, boat, instant)
	var gate: String = view.get("gate", "closed")
	_show_state(art.gate, "pour" if gate == "open" and _pour > 0 else gate, instant)
	labels.harbour.text = HARBOUR_WORDS.get(harbour, "") if not away else ""
	labels.gate.text = GATE_WORDS.get(gate, "")
	labels.basin.text = BASIN_WORDS.get(basin, "")
	if changed: _repaint()

func _show_state(prop: Node2D, state: String, instant: bool) -> void:
	prop.set_state(state)
	if instant and prop.is_inside_tree(): prop.follow(true)

func _repaint() -> void:
	var layers: Variant = world.get("art_layers")
	if not layers is Array: return
	for layer in layers:
		if is_instance_valid(layer) and layer.has_method("queue_refresh"): layer.queue_refresh()

## Every look of the dock's ground, for the terrain bake: then no page is painted while playing.
func bake_views() -> Array:
	return [{"basin":"dry", "instant":true}, {"basin":"frozen", "instant":true}]

func _process(delta: float) -> void:
	if not is_equal_approx(_patch_melt, _patch_goal):
		_patch_melt = move_toward(_patch_melt, _patch_goal, delta / MELT_SECONDS)
		_draw_patch()
	if _pour > 0:
		_pour = maxf(0.0, _pour - delta)
		if _pour == 0 and shown.get("gate", "") == "open": art.gate.set_state("open")

## Where the boat sits on its picture: the middle of the hull at the water line (finn_boat.meta.json).
const CARRIER_PIVOT := Vector2(64, 88)
## The boat's picture, afloat, for the passage to the Sunlit Landing.
static func carrier_texture() -> Texture2D:
	var sheet: RefCounted = preload("res://Scripts/World/Art/prop_sheet.gd").read(ART + "finn_boat")
	if sheet == null or not sheet.clips.has("idle_floating"): return null
	var rect: Rect2 = sheet.rects[sheet.clips.idle_floating.frames[0]]
	return ImageTexture.create_from_image(sheet.texture.get_image().get_region(Rect2i(rect)))

func _exit_tree() -> void:
	if model != null:
		var floors: Array = model.floors.filter(func(record): return not _added_floors.has(record) and not record.has("dock"))
		floors.append_array(_replaced_floors)
		_reindex_floors(floors)
		var blockers: Array = model.blockers.filter(func(record): return not _added_blockers.has(record))
		model.blockers = []
		model.blocker_bins = {}
		for record in blockers: model.index_record(record, model.blockers, model.blocker_bins)
	for node in _anchors:
		if is_instance_valid(node): node.queue_free()
	for node in _bodies:
		if is_instance_valid(node): node.queue_free()
