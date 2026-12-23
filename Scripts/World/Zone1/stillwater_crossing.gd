extends Node
## The ground of Stillwater Crossing (ADV-04, 5 December 2026): the still pool between the pier and the islet, the
## stone dam with its gate on the pool's west side, the weir on its east side, the ice bridge, the islet gates, the
## stuck ferry and the ice skins that moving water carries away.
## It shows and applies states that stillwater_world.gd owns. It decides nothing.
const ANCHOR = preload("res://Scripts/World/Runtime/grounded_visual.gd")
const PROP = preload("res://Scripts/World/Art/sheet_prop.gd")
const ART := "res://assets/pixel_v1/zone_1/"
const REGION := "Z1L3"
const PATH := "Stillwater:"
## Measured from the pool's station (court3). The pool is today's second gap: 245 by 110, too wide to jump.
const POOL := Rect2(-115,-56,245,110)
## The dam and the weir stand on the pool's west and east edges. Neither can be walked on.
const DAM := Rect2(-115,-60,18,118)
const WEIR := Rect2(112,-60,18,118)
## The gate's slot in the dam, near its north end: river water comes in here while the gate is up.
const MOUTH := Vector2(-100,-38)
## The ice floor that carries the explorer: the pool between the dam and the weir, and 24 units under both banks.
## A foot stands on one floor, so the floor must reach under a foot that is half on the bank and half on the ice.
const ICE := Rect2(-97,-80,209,158)
## Where the explorer counts as standing on the ice: anywhere on the ice where only the ice holds them up. A fixed
## rectangle (the old ON_ICE) missed the pool's north edge, so Thermal there melted the ground under the explorer
## (found in ADV-14 step 2).
## They close every deck of the islet until the player has crossed.
const GATES := {"west":Rect2(-247,2,8,236), "east":Rect2(117,58,8,240), "south":Rect2(-137,362,238,8)}
## The ground behind the gates.
const ISLET := Rect2(-239,54,356,308)
## The river's channel west of the dam, where it runs south under the bridge.
const RIVER := Rect2(-240,-210,130,400)
## Along the pier and the islet beside the pool. The middle of each edge is open: the way onto the ice.
const RAILS := [
	Rect2(-112,-240,6,40), Rect2(-112,-110,6,52), Rect2(-97,-62,29,6), Rect2(70,-62,42,6),
	Rect2(-97,56,29,6), Rect2(70,64,42,6),
]
const FERRY := Vector2(185,396)
const WOOD := Color("574739")
const WOOD_LIT := Color("8f6a50")
const IRON := Color("434a58")
const IRON_LIT := Color("7e8886")
var world: Node2D
var chunk: Node2D
var model: RefCounted
var at := Vector2.ZERO
var gates: Dictionary = {}
var art: Dictionary = {}
## Plain words on the objects (section 5A, rule 8): the pool says what its water is doing, the wheel where the gate is.
var labels: Dictionary = {}
const POOL_WORDS := {"flowing":"Moving water","still":"Still water","frozen":"Frozen"}
const GATE_WORDS := {"up":"Gate up","down":"Gate down"}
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
		for fragment in cut_rect(record.polygon,moved(POOL,at)):
			var piece: Dictionary = record.duplicate(true)
			piece.polygon = fragment
			kept.append(piece)
	_reindex(kept)
	for rail: Rect2 in RAILS: _fence("rail",moved(rail,at),false)
	for id in GATES: gates[id] = _fence(id,moved(GATES[id],at),true)
	_wall("dam",moved(DAM,at))
	_wall("weir",moved(WEIR,at))
	art.pool = PROP.attach(world.prop_art,_anchor(at+POOL.get_center(),0.0,-1),ART+"pool","flowing")
	art.dam = PROP.attach(world.prop_art,_anchor(at+Vector2(DAM.get_center().x,DAM.end.y),0.0),ART+"dam_gate","up")
	art.weir = PROP.attach(world.prop_art,_anchor(at+Vector2(WEIR.get_center().x,WEIR.end.y),0.0),ART+"weir","spill")
	art.ferry = PROP.attach(world.prop_art,_anchor(at+FERRY,0.0),ART+"ferry","idle")
	labels.pool = _label(at+Vector2(7,-50),0.0)
	labels.gate = _label(at+Vector2(-88,-60),_height(at+Vector2(-88,-74)))

static func moved(rect: Rect2, by: Vector2) -> Rect2: return Rect2(rect.position+by,rect.size)

## What is left of a floor beside a hole. Four plain bands keep large banks whole, without long seams.
func cut_rect(polygon: PackedVector2Array, hole: Rect2) -> Array:
	if Geometry2D.intersect_polygons(polygon,model.rect_poly(hole)).is_empty(): return [polygon]
	var box: Rect2 = model.box_of(polygon).grow(1)
	var x0 := maxf(box.position.x,hole.position.x)
	var x1 := minf(box.end.x,hole.end.x)
	var result: Array = []
	for band: Rect2 in [
		Rect2(box.position,Vector2(hole.position.x-box.position.x,box.size.y)),
		Rect2(Vector2(hole.end.x,box.position.y),Vector2(box.end.x-hole.end.x,box.size.y)),
		Rect2(Vector2(x0,box.position.y),Vector2(x1-x0,hole.position.y-box.position.y)),
		Rect2(Vector2(x0,hole.end.y),Vector2(x1-x0,box.end.y-hole.end.y)),
	]:
		if band.size.x > 0.001 and band.size.y > 0.001: result.append_array(Geometry2D.intersect_polygons(polygon,model.rect_poly(band)))
	return result

func _reindex(records: Array) -> void:
	model.floors = []
	model.floor_bins = {}
	for record in records: model.index_record(record,model.floors,model.floor_bins)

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
	var label := Label.new()
	label.position = Vector2(-50,-4)
	label.size = Vector2(100,16)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size",10)
	label.add_theme_color_override("font_color",Color("f2f5e4"))
	label.add_theme_color_override("font_outline_color",Color("223c43"))
	label.add_theme_constant_override("outline_size",3)
	_anchor(point,height,2).visuals.add_child(label)
	return label

func _box(parent: Node2D, rect: Rect2, color: Color) -> Polygon2D:
	var shape := Polygon2D.new()
	shape.polygon = PackedVector2Array([rect.position,Vector2(rect.end.x,rect.position.y),rect.end,Vector2(rect.position.x,rect.end.y)])
	shape.color = color
	parent.add_child(shape)
	return shape

func _body(id: String, area: Rect2) -> StaticBody2D:
	var body := StaticBody2D.new()
	body.name = "Stillwater_%s_%d" % [id,_bodies.size()]
	body.position = area.get_center()-chunk.ground_origin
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
	_body(id,area)
	model.add_blocker(model.rect_poly(area),REGION,8,false,PATH+id)

## Posts every 32 units with beams between. A gate has iron bars and sinks when it opens.
func _fence(id: String, area: Rect2, gate: bool) -> Dictionary:
	var along := Vector2.RIGHT if area.size.x > area.size.y else Vector2.DOWN
	var length := maxf(area.size.x,area.size.y)
	var body := _body(id,area)
	model.add_blocker(model.rect_poly(area),REGION,8,false,PATH+id)
	var record: Dictionary = model.blockers.back()
	var bars: Array = []
	var start := area.get_center()-along*length*0.5
	var count := maxi(1,ceili(length/32.0))
	var step := length/count
	for k in count+1:
		var post_at := start+along*step*k
		var anchor := _anchor(post_at,_height(post_at))
		var post := [
			_box(anchor.visuals,Rect2(-3,-26,6,26),IRON if gate else WOOD),
			_box(anchor.visuals,Rect2(-3,-26,2,26),IRON_LIT if gate else WOOD_LIT),
			_box(anchor.visuals,Rect2(-3,-28,6,2),Color("fcfdf5")),
		]
		# An open gate leaves only its two end posts. A row of posts up the screen would still look closed.
		if gate and k > 0 and k < count: bars.append_array(post)
		if k == count: continue
		for rise in ([8,15,22] if gate else [10,19]):
			var beam := Rect2(3,-rise,step-6,3) if along == Vector2.RIGHT else Rect2(-1,-rise,3,step)
			var bar := _box(anchor.visuals,beam,IRON if gate else WOOD)
			if gate: bars.append(bar)
		if gate and k%2 == 0:
			var plate := Rect2(step*0.5-5,-20,10,9) if along == Vector2.RIGHT else Rect2(-5,step*0.5-20,10,9)
			bars.append(_box(anchor.visuals,plate,Color("f5b23c")))
	return {"body":body,"record":record,"bars":bars}

# ---------------------------------------------------------------- places

func pool_rect() -> Rect2: return moved(POOL,at)
func ice_rect() -> Rect2: return moved(ICE,at)
func river_rect() -> Rect2: return moved(RIVER,at)
func islet_rect() -> Rect2: return moved(ISLET,at)
func on_ice(point: Vector2) -> bool: return _ice and ice_rect().has_point(point) and not model.supported_without(point,PATH+"ice")

# ---------------------------------------------------------------- states

func _set_ice(present: bool) -> void:
	if _ice == present: return
	_ice = present
	if present: model.add_floor(model.rect_poly(ice_rect()),REGION,"bridge",0,false,PATH+"ice")
	else: _reindex(model.floors.filter(func(record): return record.body_path != PATH+"ice"))

## gate: up or down. pool: flowing, still or frozen. crossed opens the islet gates.
func present(gate: String, pool: String, crossed: bool) -> void:
	_set_ice(pool == "frozen")
	art.dam.set_state(gate)
	art.weir.set_state("spill" if gate == "up" and pool != "frozen" else "dry")
	art.pool.set_state(pool)
	labels.pool.text = POOL_WORDS.get(pool,"")
	labels.gate.text = GATE_WORDS.get(gate,"")
	for id in gates:
		gates[id].body.collision_layer = 0 if crossed else 8
		gates[id].record.layer = 0 if crossed else 8
		for bar in gates[id].bars: bar.visible = not crossed

## A thin skin of ice where the cold beam meets moving water. The water carries it off downstream: south in the
## river, east over the weir in the pool. Nothing is saved.
func skin(point: Vector2, downstream: Vector2) -> void:
	if _skins.size() > 14: return
	var anchor := _anchor(point+Vector2(randf_range(-10,10),randf_range(-6,6)),0.0,-1)
	var prop: Node2D = PROP.attach(world.prop_art,anchor,ART+"ice_skin","drift")
	# Reduced Effects: the skins still form and fade, but nothing slides across the screen.
	var reduced: bool = world.get_node("/root/PlayerSave").data.get("extras",{}).get("level1_reduced_effects",false)
	_skins.append({"anchor":anchor,"prop":prop,"velocity":Vector2.ZERO if reduced else downstream*randf_range(38,52),"age":0.0})

func _process(delta: float) -> void:
	for k in range(_skins.size()-1,-1,-1):
		var s: Dictionary = _skins[k]
		if not is_instance_valid(s.anchor):
			_skins.remove_at(k)
			continue
		s.age += delta
		s.anchor.position += s.velocity*delta
		if s.age > 2.6 and s.prop.prop_state != "none": s.prop.set_state("none")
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
		for record in blockers: model.index_record(record,model.blockers,model.blocker_bins)
	for node in _anchors+_bodies:
		if is_instance_valid(node): node.queue_free()
