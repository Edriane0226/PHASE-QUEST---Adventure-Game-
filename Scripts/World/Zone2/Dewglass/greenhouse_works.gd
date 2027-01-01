class_name GreenhouseWorks
extends Node
## Z2L3 Dewglass Greenhouse: the greenhouse's ground and its things. Blockers: the glass walls (the back sides whole,
## the front sides with the door gap), the warm pond, the plant bed, the shed's stove and the dried-out corn field. The ground is not changed: the
## greenhouse stands on the flat grass. Drawn here: the glass walls (tall at the back, low at the front), the window
## with its thermometer (warm, misting, drops, running, and the drop that blinks), its gutter and spout, the watering
## can (under the spout, or by the bed once poured; hidden while carried), the plant bed (all from
## build_zone2_bigdew.lua), the warm pond, the shed's stove and fan, the shed's window, and the words on them. It shows
## the states dewglass_world.gd gives it and decides nothing.

const ANCHOR = preload("res://Scripts/World/Runtime/grounded_visual.gd")
const PROP = preload("res://Scripts/World/Art/sheet_prop.gd")
const COVER = preload("res://Scripts/World/Runtime/cover_fade.gd")
const GLOW = preload("res://Scripts/World/Runtime/interaction_glow.gd")
const LAYOUT = preload("res://Scripts/World/Zone2/Dewglass/greenhouse_layout.gd")

const ART := "res://assets/pixel_v1/zone_2/"
const PATH := "Greenhouse:"
const PANE_WORDS := {"warm": "Window: warm", "cool": "Window: cool, misting", "drops": "Window: drops forming",
	"running": "Window: drops running", "pip": "Window: drops running"}
const CAN_WORDS := {"empty": "Watering can: empty", "half": "Watering can: half full", "full": "Watering can: full"}
const BED_WORDS := {"dry": "Plants: dry", "watered": "Plants: watered"}
const SHED_WORDS := {"warm": "Shed window: warm", "cold": "Shed window: cold, still dry"}

## Where the can stands once it has been poured: at the bed's north-east end.
static var CAN_AT_BED := LAYOUT.at(598.95, 24.2)

## The parts of the pictures that words, bubbles and arrows keep off, from each foot.
const PANE_BOX := Rect2(-30, -118, 60, 90)
const CAN_BOX := Rect2(-20, -44, 54, 48)
const BED_BOX := Rect2(-40, -66, 80, 62)

## Half of the window's fall along its wall: how far its sorting place moves (see _process).
const PANE_FALL := 15.0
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
var _inside := 0

## Seconds left of the pour. It runs here, so that it goes on while a scene holds the level still.
var _pour := 0.0
const POUR_SECONDS := 1.8

## Where the can sits on its picture: the middle of its base (dew_can.meta.json), and the part the can itself fills.
const CAN_PIVOT := Vector2(36, 66)
const HELD := Rect2(12, 20, 60, 50)

func install(host: Node2D, owner_chunk: Node2D) -> bool:
	world = host
	chunk = owner_chunk
	region = chunk.subregion_id
	model = world.geometry.region_models[region]
	var at: Dictionary = LAYOUT.PLACES
	var things := _body("things")
	for k in LAYOUT.wall_strips().size():
		_wall_shape(things, LAYOUT.strip(LAYOUT.wall_strips()[k]), "glass%d" % k)
	_wall_shape(things, _oval(at.pond, Vector2(30, 15)), "pond")
	_wall_shape(things, LAYOUT.strip(LAYOUT.BED), "bed")
	_wall_shape(things, _diamond(at.shed_stove, Vector2(11, 6)), "stove")
	things.collision_layer = 8
	_wall_shape(things, _diamond(at.can, Vector2(18, 9)), "slab")
	# The walls, one cell at a time.
	var walls: Array = LAYOUT.walls()
	for k in walls.size():
		var w: Array = walls[k]
		var look: String = w[2] + "_" + w[1]
		PROP.attach(world.prop_art, _anchor("glass%d" % k, w[0], 0.0), ART + "dew_glass", look)
	art.pane = PROP.attach(world.prop_art, _anchor("pane", at.pane, 0.0), ART + "dew_window", "warm")
	art.gutter = PROP.attach(world.prop_art, _anchor("gutter", at.spout, 0.0), ART + "dew_gutter", "dry")
	art.pond = PROP.attach(world.prop_art, _anchor("pond", at.pond, 0.0, -1), ART + "warm_pond", "idle")
	art.bed = PROP.attach(world.prop_art, _anchor("bed", at.bed, 0.0), ART + "dew_bed", "dry")
	art.can = PROP.attach(world.prop_art, _anchor("can", at.can, 0.0), ART + "dew_can", "empty")
	for piece in [["pane", PANE_BOX], ["can", CAN_BOX], ["bed", BED_BOX]]:
		anchors[piece[0]].set_meta(GLOW.BOX, piece[1])
		anchors[piece[0]].add_to_group(GLOW.KEEP_CLEAR)
	for id in ["can", "bed"]:
		anchors[id].set_meta(COVER.SOLID, true)
	art.stove = PROP.attach(world.prop_art, _anchor("stove", at.shed_stove, 0.0), ART + "shed_stove", "idle")
	# The shed's window sits on the shed's own wall piece, a hair in front of it.
	art.shed = PROP.attach(
		world.prop_art,
		_anchor("shed_pane", at.shed_pane + Vector2(0, 0.6), 0.0),
		ART + "shed_pane",
		"warm"
	)
	# The window's words over its top, the can's to its right, past its spout.
	labels.pane = _label(_anchor("pane_words", at.pane + Vector2(0, 1), 0.0, 3).visuals, Vector2(0, -122))
	labels.can = _label(_anchor("can_words", at.can + Vector2(0, 1), 0.0, 3).visuals, Vector2(88, -14))
	labels.bed = _label(_anchor("bed_words", at.bed + Vector2(0, 1), 0.0, 3).visuals, Vector2(86, 6))
	labels.shed = _label(_anchor("shed_words", LAYOUT.STANDS.shed_pane + Vector2(0, 14), 0.0, 3).visuals, Vector2.ZERO)
	# The shed's sign by its door, seen from outside.
	labels.stove = _label(_anchor("stove_words", LAYOUT.shed(6.0, 3.5) + Vector2(4, 16), 0.0, 3).visuals, Vector2.ZERO)
	labels.stove.text = "Drying shed: hot, dry air"
	_wall_shape(things, LAYOUT.field_solid(), "field")
	_build_field()
	return true

## Reed's dried-out corn field: the soil under everything, the corn in blocks, and the fence one cell at a time, so that
## each piece sorts by its own place. The scarecrow is the landmark (landmark_service.gd).
func _build_field() -> void:
	for half in [["left", -98.0], ["right", 158.0]]:
		PROP.attach(world.prop_art, _anchor("field_" + half[0], LAYOUT.FIELD + Vector2(half[1], 15), 0.0, -1), ART + "field_soil", half[0])
	for k in LAYOUT.FIELD_CORN.size():
		var block: Array = LAYOUT.FIELD_CORN[k]
		PROP.attach(world.prop_art, _anchor("corn%d" % k, LAYOUT.field_at(block[0], block[1]), 0.0), ART + "field_corn", block[2])
	var f: Array = LAYOUT.FIELD_FENCE
	for k in (f[1] - f[0]) / 20:
		_fence(f[0] + 10 + k * 20, f[3], "u", k)
		_fence(f[0] + 10 + k * 20, f[2], "u", k + 4)
	for k in (f[3] - f[2]) / 20:
		_fence(f[1], f[2] + 10 + k * 20, "v", k)
		_fence(f[0], f[2] + 10 + k * 20, "v", k + 5)
	PROP.attach(world.prop_art, _anchor("fence_post", LAYOUT.field_at(f[1], f[3]), 0.0), ART + "field_fence", "post")

## One cell of fence. Now and then a rail is down or broken, never both rails.
func _fence(u: float, v: float, along: String, k: int) -> void:
	var look: String = along + ("2" if k % 7 == 3 else "3" if k % 9 == 6 else "1")
	PROP.attach(world.prop_art, _anchor("fence_%d_%d" % [u, v], LAYOUT.field_at(u, v), 0.0), ART + "field_fence", look)

# ---------------------------------------------------------------- ground

static func _diamond(c: Vector2, half: Vector2) -> PackedVector2Array:
	return PackedVector2Array(
		[c + Vector2(-half.x, 0), c + Vector2(0, -half.y), c + Vector2(half.x, 0), c + Vector2(0, half.y)]
	)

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
	for p in polygon:
		local.append(p - chunk.ground_origin)
	shape.polygon = local
	body.add_child(shape)
	return {"blocker": record, "shape": shape}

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

## view: pane ("warm", "cool", "drops", "running", "pip"), can ("empty", "half", "full"), can_at ("spout", "player",
## "bed"), bed ("dry", "watered"), shed ("warm", "cold"), in_shed (the explorer is inside the shed: its stove and
## window show only then, as the shed's roof and walls are drawn over them from outside), instant (no motion).
func present(view: Dictionary) -> void:
	var was := shown
	shown = view.duplicate()
	var instant: bool = view.get("instant", false) or still
	if instant or view.get("bed", "dry") == "dry":
		_pour = 0.0
	elif was.get("bed", "") == "dry":
		_pour = POUR_SECONDS
	var pane: String = view.get("pane", "warm")
	_show(art.pane, pane, instant)
	labels.pane.text = PANE_WORDS.get(pane, "")
	var running := pane == "running" or pane == "pip"
	_show(art.gutter, "running" if running else "dry", instant)
	var can: String = view.get("can", "empty")
	var where: String = view.get("can_at", "spout")
	if where == "bed":
		can = "pouring" if _pour > 0 else "rest"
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

## The window is one picture three cells long on a slanting wall, so no single sorting place suits both sides of the
## glass. Seen from inside it sorts by its far end (always behind the explorer), from outside by its near end.
func _process(delta: float) -> void:
	if _pour > 0:
		_pour -= delta
		if _pour <= 0:
			_show(art.can, "rest", false)
	if not is_instance_valid(world) or not anchors.has("pane"):
		return
	var side := -1 if LAYOUT.cell_of(world.player.position).y > LAYOUT.HOUSE[2] - 0.5 else 1
	if side == _inside:
		return
	_inside = side
	anchors.pane.position.y = LAYOUT.PLACES.pane.y + side * PANE_FALL
	anchors.pane.elevation = side * PANE_FALL + float(world.raised_surface(LAYOUT.PLACES.pane).get("height", 0.0))

func _show(prop: Node2D, state: String, instant: bool) -> void:
	prop.set_state(state)
	if instant and prop.is_inside_tree():
		prop.follow(true)

## Every look of the greenhouse's ground, for the terrain bake: it never changes the ground.
func bake_views() -> Array:
	return [{"instant": true}]

## The can in the explorer's hands: its own pixel picture.
static func carried_texture(fill: String) -> Texture2D:
	var sheet: RefCounted = preload("res://Scripts/World/Art/prop_sheet.gd").read(ART + "dew_can")
	var clip := "idle_" + fill
	if sheet == null or not sheet.clips.has(clip):
		return null
	var cell: Rect2 = sheet.rects[sheet.clips[clip].frames[0]]
	var rect := Rect2(cell.position + HELD.position, HELD.size)
	return ImageTexture.create_from_image(sheet.texture.get_image().get_region(Rect2i(rect)))

func _exit_tree() -> void:
	if model != null:
		var blockers: Array = model.blockers.filter(func(record): return not _added_blockers.has(record))
		model.blockers = []
		model.blocker_bins = {}
		for record in blockers:
			model.index_record(record, model.blockers, model.blocker_bins)
	for node in _anchors:
		if is_instance_valid(node):
			node.queue_free()
	for node in _bodies:
		if is_instance_valid(node):
			node.queue_free()
