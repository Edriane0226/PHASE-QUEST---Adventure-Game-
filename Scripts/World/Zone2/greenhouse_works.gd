extends Node
## Z2L3 Dewglass Greenhouse (ADV-05, 7 December 2026): the greenhouse's ground and its things. Blockers: the glass
## walls (the back sides whole, the front sides with the door gap), the warm pond, the plant bed and the shed's stove.
## The ground is not changed: the greenhouse stands on the flat grass.
## Drawn here: the glass walls (tall at the back, low at the front; the gutter and spout along the back), the window
## with its thermometer (warm, misting, drops, running, and the drop that blinks), the watering can (under the spout,
## or by the bed once poured; hidden while carried), the plant bed, the warm pond, the shed's stove and fan, the
## shed's window, and the words on them. It shows the states dewglass_world.gd gives it and decides nothing.
const ANCHOR = preload("res://Scripts/World/Runtime/grounded_visual.gd")
const PROP = preload("res://Scripts/World/Art/sheet_prop.gd")
const LAYOUT = preload("res://Scripts/World/Zone2/greenhouse_layout.gd")
const ART := "res://assets/pixel_v1/zone_2/"
const PATH := "Greenhouse:"
const PANE_WORDS := {"warm":"Window: warm", "cool":"Window: cool, misting", "drops":"Window: drops forming",
	"running":"Window: drops running", "pip":"Window: drops running"}
const CAN_WORDS := {"empty":"Watering can: empty", "half":"Watering can: half full", "full":"Watering can: full"}
const BED_WORDS := {"dry":"Plants: dry", "watered":"Plants: watered"}
const SHED_WORDS := {"warm":"Shed window: warm", "cold":"Shed window: cold, still dry"}
## Where the can stands once it has been poured: at the bed's north-east end.
static var CAN_AT_BED := LAYOUT.at(598.95, 24.45)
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
var _added_blockers: Array = []
var _anchors: Array[Node2D] = []
var _bodies: Array[StaticBody2D] = []
var _gutter: Array = []
var _spout: Node2D

func install(host: Node2D, owner_chunk: Node2D) -> bool:
	world = host
	chunk = owner_chunk
	region = chunk.subregion_id
	model = world.geometry.region_models[region]
	var at: Dictionary = LAYOUT.PLACES
	var things := _body("things")
	for k in LAYOUT.wall_strips().size(): _wall_shape(things, LAYOUT.strip(LAYOUT.wall_strips()[k]), "glass%d" % k)
	_wall_shape(things, _oval(at.pond, Vector2(30, 15)), "pond")
	_wall_shape(things, LAYOUT.strip(LAYOUT.BED), "bed")
	_wall_shape(things, _diamond(at.shed_stove, Vector2(11, 6)), "stove")
	things.collision_layer = 8
	# The walls, one cell at a time. The back cells along the window's wall carry the gutter (two cells past the
	# window) and the spout (over the can).
	var walls: Array = LAYOUT.walls()
	var j0: float = LAYOUT.HOUSE[2] - 0.5
	for k in walls.size():
		var w: Array = walls[k]
		var look: String = w[2] + "_" + w[1]
		var anchor := _anchor("glass%d" % k, w[0], 0.0)
		if w[2] == "back" and w[1] == "a":
			var i: float = LAYOUT.cell_of(w[0]).x
			if is_equal_approx(i, 597.0): look = "gutter_dry"
			elif is_equal_approx(i, 598.0): look = "spout_dry"
		var prop: Node2D = PROP.attach(world.prop_art, anchor, ART + "greenhouse_glass", look)
		if look == "gutter_dry": _gutter.append(prop)
		if look == "spout_dry": _spout = prop
	art.pane = PROP.attach(world.prop_art, _anchor("pane", at.pane, 0.0), ART + "greenhouse_pane", "warm")
	art.pond = PROP.attach(world.prop_art, _anchor("pond", at.pond, 0.0, -1), ART + "warm_pond", "idle")
	art.bed = PROP.attach(world.prop_art, _anchor("bed", at.bed, 0.0), ART + "plant_bed", "dry")
	art.can = PROP.attach(world.prop_art, _anchor("can", at.can, 0.0), ART + "watering_can", "empty")
	art.stove = PROP.attach(world.prop_art, _anchor("stove", at.shed_stove, 0.0), ART + "shed_stove", "idle")
	# The shed's window sits on the shed's own wall piece, a hair in front of it.
	art.shed = PROP.attach(world.prop_art, _anchor("shed_pane", at.shed_pane + Vector2(0, 0.6), 0.0), ART + "shed_pane", "warm")
	# The window's words over its top, the can's to its right, clear of the explorer and the action button.
	labels.pane = _label(_anchor("pane_words", at.pane + Vector2(0, 1), 0.0, 3).visuals, Vector2(0, -72))
	labels.can = _label(_anchor("can_words", at.can + Vector2(0, 1), 0.0, 3).visuals, Vector2(58, -18))
	labels.bed = _label(_anchor("bed_words", at.bed + Vector2(0, 1), 0.0, 3).visuals, Vector2(86, 6))
	labels.shed = _label(_anchor("shed_words", LAYOUT.STANDS.shed_pane + Vector2(0, 14), 0.0, 3).visuals, Vector2.ZERO)
	# The shed's sign by its door, seen from outside.
	labels.stove = _label(_anchor("stove_words", LAYOUT.shed(6.0, 3.5) + Vector2(4, 16), 0.0, 3).visuals, Vector2.ZERO)
	labels.stove.text = "Drying shed: hot, dry air"
	return true

# ---------------------------------------------------------------- ground

static func _diamond(c: Vector2, half: Vector2) -> PackedVector2Array:
	return PackedVector2Array([c + Vector2(-half.x, 0), c + Vector2(0, -half.y), c + Vector2(half.x, 0), c + Vector2(0, half.y)])

static func _oval(c: Vector2, half: Vector2) -> PackedVector2Array:
	var points := PackedVector2Array()
	for k in 16:
		var a := TAU * k / 16.0
		points.append(c + Vector2(cos(a) * half.x, sin(a) * half.y))
	return points

func _body(id: String) -> StaticBody2D:
	var body := StaticBody2D.new()
	body.name = "Greenhouse_" + id
	body.collision_layer = 0
	body.collision_mask = 4
	chunk.add_child(body)
	_bodies.append(body)
	return body

## Each blocker is a shape of its own: its record in the shared ground, its polygon in physics.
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

# ---------------------------------------------------------------- art

func _anchor(id: String, at: Vector2, height: float, layer := 0) -> Node2D:
	var anchor: Node2D = ANCHOR.new()
	anchor.name = "Greenhouse_" + id
	anchor.position = at
	anchor.elevation = height + float(world.raised_surface(at).get("height", 0.0))
	anchor.z_index = layer
	world.district_art_parent(chunk).add_child(anchor)
	_anchors.append(anchor)
	anchors[id] = anchor
	return anchor

func _label(parent: Node2D, offset: Vector2) -> Label:
	var label := Label.new()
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

## view: pane ("warm", "cool", "drops", "running", "pip"), can ("empty", "half", "full"), can_at ("spout", "player",
## "bed"), bed ("dry", "watered"), shed ("warm", "cold"), in_shed (the explorer is inside the shed: its stove and
## window show only then, as the shed's roof and walls are drawn over them from outside), instant (no motion).
func present(view: Dictionary) -> void:
	shown = view.duplicate()
	var instant: bool = view.get("instant", false) or still
	var pane: String = view.get("pane", "warm")
	_show(art.pane, pane, instant)
	labels.pane.text = PANE_WORDS.get(pane, "")
	var running := pane == "running" or pane == "pip"
	for prop in _gutter: _show(prop, "gutter_running" if running else "gutter_dry", instant)
	if is_instance_valid(_spout): _show(_spout, "spout_running" if running else "spout_dry", instant)
	var can: String = view.get("can", "empty")
	var where: String = view.get("can_at", "spout")
	_show(art.can, can, instant)
	anchors.can.visible = where != "player"
	anchors.can.position = CAN_AT_BED if where == "bed" else LAYOUT.PLACES.can
	labels.can.text = CAN_WORDS.get(can, "") if where == "spout" else ""
	var bed: String = view.get("bed", "dry")
	_show(art.bed, bed, instant)
	labels.bed.text = BED_WORDS.get(bed, "")
	var shed: String = view.get("shed", "warm")
	_show(art.shed, shed, instant)
	labels.shed.text = SHED_WORDS.get(shed, "")
	var inside: bool = view.get("in_shed", false)
	anchors.stove.visible = inside
	anchors.shed_pane.visible = inside
	labels.shed.visible = inside
	labels.stove.visible = not inside

func _show(prop: Node2D, state: String, instant: bool) -> void:
	prop.set_state(state)
	if instant and prop.is_inside_tree(): prop.follow(true)

## Every look of the greenhouse's ground, for the terrain bake: it never changes the ground.
func bake_views() -> Array:
	return [{"instant":true}]

## The can in the explorer's hands: its own pixel picture.
static func carried_texture(fill: String) -> Texture2D:
	var sheet: RefCounted = preload("res://Scripts/World/Art/prop_sheet.gd").read(ART + "watering_can")
	var clip := "idle_" + fill
	if sheet == null or not sheet.clips.has(clip): return null
	var rect: Rect2 = sheet.rects[sheet.clips[clip].frames[0]]
	return ImageTexture.create_from_image(sheet.texture.get_image().get_region(Rect2i(rect)))

func _exit_tree() -> void:
	if model != null:
		var blockers: Array = model.blockers.filter(func(record): return not _added_blockers.has(record))
		model.blockers = []
		model.blocker_bins = {}
		for record in blockers: model.index_record(record, model.blockers, model.blocker_bins)
	for node in _anchors:
		if is_instance_valid(node): node.queue_free()
	for node in _bodies:
		if is_instance_valid(node): node.queue_free()
