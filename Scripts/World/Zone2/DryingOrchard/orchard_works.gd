class_name OrchardWorks
extends Node
## Z2L2 Drying Orchard: the orchard's ground and its things. Adds the crest, a low mound of whole cells raised 20
## (orchard_layout.gd), to the floors, so the terrain painter draws it as raised grass; it is walked up from any side.
## Blockers: the hedges round the sunny hollow, the trough, the clue's fire ring, the windmill, the line posts, the two
## shade trees, the fence and trees of the fruit field, the crates, and the harvest gate while it is shut. Drawn here: the trough (with the belt soaking in it), the three
## clothes lines (with the belt on one of them, swinging where the wind blows), the windmill and its wheel stand
## (turning, slipping, driving: all from build_zone2_bigbelt.lua, with the belt), the gate, Finn's scorched belt and
## note, the hedges, the shade trees and their shade, the grass on the crest and in the hollow, and the words on them.
## It shows the states drying_orchard_world.gd gives it and decides nothing.

const ANCHOR = preload("res://Scripts/World/Runtime/grounded_visual.gd")
const PROP = preload("res://Scripts/World/Art/sheet_prop.gd")
const CANAL = preload("res://Scripts/World/Zone1/Canal/canal_waterworks.gd")
const COVER = preload("res://Scripts/World/Runtime/cover_fade.gd")
const GLOW = preload("res://Scripts/World/Runtime/interaction_glow.gd")
const LAYOUT = preload("res://Scripts/World/Zone2/DryingOrchard/orchard_layout.gd")

const ART := "res://assets/pixel_v1/zone_2/"
const PATH := "Orchard:"
const BELT_WORDS := {"wet": "Belt: wet", "damp": "Belt: damp", "dry": "Belt: dry", "frost": "Belt: frozen"}
const LINE_WORDS := {"line_crest": "Sun and wind", "line_still": "Sun, no wind", "line_shade": "Shade and wind"}
const GATE_WORDS := {"closed": "Harvest gate: shut", "open": "Harvest gate: open"}

## The parts of the pictures that words, bubbles and arrows keep off, from each foot.
const TROUGH_BOX := Rect2(-32, -46, 64, 60)
const LINE_BOX := Rect2(-30, -76, 60, 76)
const WHEELS_BOX := Rect2(-28, -42, 58, 54)

## The dial stands beside the left post: the sign for the action covers the place above the line.
const DIAL_AT := Vector2(-46, -44)

## Half of the wheel stand's fall along its frame: how far its sorting place moves (see _process).
const WHEELS_FALL := 12.0
var world: Node2D
var chunk: Node2D
var model: RefCounted
var region := ""

## What is shown now, read by the checks.
var shown: Dictionary = {}
var art: Dictionary = {}
var labels: Dictionary = {}
var dials: Dictionary = {}
var anchors: Dictionary = {}
var still := false
var _gate: Dictionary = {}
var _gate_shut := true
var _added_floors: Array = []
var _added_blockers: Array = []
var _anchors: Array[Node2D] = []
var _bodies: Array[StaticBody2D] = []
var _front := 0

## How far the fence's solid part stays off the gate's posts. Less than the explorer's feet, so there is no way round.
const GATE_EASE := 16.0

## Where the belt sits on its picture (orchard_loop.meta.json), and the part the belt itself fills.
const BELT_PIVOT := Vector2(28, 38)
const HELD := Rect2(2, 2, 52, 36)

## The time a belt has left, beside its line: a pixel dial whose ring runs out clockwise round the seconds. The last three
## seconds are rust red.
class Dial extends Node2D:
	const RADIUS := 11
	const RING := 8.0
	const LAST := 3.0
	const FACE := Color("e9e7db")
	const EDGE := Color("223c43")
	const SPENT := Color("a9b3ad")
	const TEAL := Color("2f8f8a")
	const RUST := Color("b5532f")
	var limit := 1.0
	var _step := -1
	var _color := TEAL
	var _words: Label
	func _ready() -> void:
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_words = Label.new()
		_words.position = Vector2(-RADIUS, -RADIUS)
		_words.size = Vector2.ONE * (RADIUS * 2 + 1)
		_words.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_words.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_words.add_theme_font_size_override("font_size", 10)
		_words.add_theme_color_override("font_color", EDGE)
		add_child(_words)
		hide()
	## Seconds left, or below 0 to put the dial away.
	func show_time(left: float) -> void:
		visible = left >= 0.0
		if not visible:
			return
		_words.text = str(ceili(left))
		var step := ceili(clampf(left / limit, 0.0, 1.0) * 40.0)
		var color := RUST if left <= LAST else TEAL
		if step != _step or color != _color:
			_step = step
			_color = color
			queue_redraw()
	func _draw() -> void:
		var full := _step / 40.0
		for y in range(-RADIUS - 1, RADIUS + 2):
			for x in range(-RADIUS - 1, RADIUS + 2):
				var far := Vector2(x, y).length()
				if far > RADIUS + 1.2:
					continue
				var color := FACE
				if far > RADIUS + 0.2:
					color = EDGE
				elif far > RING:
					# Turns from the top, clockwise. What is spent goes first.
					var turn := fposmod(atan2(x, -y) / TAU, 1.0)
					color = _color if turn >= 1.0 - full else SPENT
				draw_rect(Rect2(x, y, 1, 1), color)

func install(host: Node2D, owner_chunk: Node2D) -> bool:
	world = host
	chunk = owner_chunk
	region = chunk.subregion_id
	model = world.geometry.region_models[region]
	_floor(LAYOUT.poly(LAYOUT.CREST), LAYOUT.CREST_HEIGHT, "crest")
	var at: Dictionary = LAYOUT.PLACES
	var things := _body("things")
	for hedge in LAYOUT.hedges():
		_wall_shape(things, LAYOUT.strip(hedge[2]), "hedge")
	var sizes := {"clue": Vector2(16, 8), "windmill": Vector2(18, 9),
		"tree1": Vector2(8, 4), "tree2": Vector2(8, 4)}
	for id in sizes:
		_wall_shape(things, _diamond(at[id], sizes[id]), id)
	_wall_shape(things, _along(at.trough, 1.25, 0.55), "trough")
	_wall_shape(things, _along(at.wheels, 1.25, 0.2), "wheels")
	for id in LAYOUT.LINES:
		for side in [-1.3, 1.3]:
			_wall_shape(things, _diamond(at[id] + Vector2(20, 10) * side, Vector2(4, 2)), id + ":post")
	var sections: Array = LAYOUT.fence()
	for k in sections.size():
		# Beside the gate the solid part starts a little past the post, so that the open gate is easy to walk through.
		var from: Vector2 = sections[k][2]
		var to: Vector2 = sections[k][3]
		if k == 0:
			from += (to - from).normalized() * GATE_EASE
		elif k == sections.size() - 1:
			to -= (to - from).normalized() * GATE_EASE
		_wall_shape(things, CANAL._strip(from, to, 5.0), "fence")
	for spot in LAYOUT.FRUIT_TREES:
		_wall_shape(things, _diamond(spot, Vector2(8, 4)), "fruit_tree")
	_wall_shape(things, _diamond(LAYOUT.CRATES, Vector2(24, 12)), "crates")
	things.collision_layer = 8
	var gate_body := _body("gate")
	_gate = _wall_shape(gate_body, CANAL._strip(at.gate + Vector2(-24, 12), at.gate + Vector2(24, -12), 6.0), "gate")
	gate_body.collision_layer = 8
	# The shade under the trees: a soft dark patch on the grass, drawn under everything.
	var shade := _anchor("shade", at.line_shade + Vector2(0, -6), 0.0, -2)
	var patch := Polygon2D.new()
	var points := PackedVector2Array()
	for k in 24:
		var a := TAU * k / 24.0
		points.append(Vector2(cos(a) * 62.0, sin(a) * 30.0))
	patch.polygon = points
	patch.color = Color(0.08, 0.16, 0.1, 0.32)
	shade.visuals.add_child(patch)
	art.trough = PROP.attach(world.prop_art, _anchor("trough", at.trough, 0.0), ART + "orchard_trough", "belt")
	art.clue = PROP.attach(world.prop_art, _anchor("clue", at.clue, 0.0), ART + "scorched_belt", "idle")
	for id in LAYOUT.LINES:
		var height: float = LAYOUT.CREST_HEIGHT if id == "line_crest" else 0.0
		art[id] = PROP.attach(world.prop_art, _anchor(id, at[id], height), ART + "orchard_line", "empty")
	art.windmill = PROP.attach(world.prop_art, _anchor("windmill", at.windmill, 0.0), ART + "orchard_mill", "turning")
	art.wheels = PROP.attach(world.prop_art, _anchor("wheels", at.wheels, 0.0), ART + "orchard_wheels", "turning")
	for piece in [
		["trough", TROUGH_BOX],
		["line_crest", LINE_BOX],
		["line_still", LINE_BOX],
		["line_shade", LINE_BOX],
		["wheels", WHEELS_BOX]
	]:
		anchors[piece[0]].set_meta(GLOW.BOX, piece[1])
		anchors[piece[0]].add_to_group(GLOW.KEEP_CLEAR)
		anchors[piece[0]].set_meta(COVER.SOLID, true)
	art.gate = PROP.attach(world.prop_art, _anchor("gate", at.gate, 0.0), ART + "orchard_gate", "closed")
	for id in ["tree1", "tree2"]:
		art[id] = PROP.attach(world.prop_art, _anchor(id, at[id], 0.0), ART + "fruit_tree", "a" if id == "tree1" else "b")
	var fence: Array = LAYOUT.fence()
	for k in fence.size():
		PROP.attach(world.prop_art, _anchor("fence%d" % k, fence[k][0], 0.0), ART + "orchard_fence_" + fence[k][1], "idle")
	for k in LAYOUT.FRUIT_TREES.size():
		PROP.attach(world.prop_art, _anchor("fruit%d" % k, LAYOUT.FRUIT_TREES[k], 0.0), ART + "fruit_tree", "ab"[k % 2])
	PROP.attach(world.prop_art, _anchor("crates", LAYOUT.CRATES, 0.0), ART + "fruit_crates", "idle")
	var hedges: Array = LAYOUT.hedges()
	for k in hedges.size():
		PROP.attach(world.prop_art, _anchor("hedge%d" % k, hedges[k][0], 0.0), ART + "orchard_hedge", hedges[k][1])
	# Grass: leaning on the crest and between the shade trees, still in the hollow.
	var tufts := [[LAYOUT.at(474.2, -5.6), 20.0, "windy"], [LAYOUT.at(475.8, -4.6), 20.0, "windy"],
		[LAYOUT.at(474.6, -4.2), 20.0, "windy"], [LAYOUT.at(476.1, -5.9), 20.0, "windy"],
		[at.line_shade + Vector2(-34, 4), 0.0, "windy"], [at.line_shade + Vector2(30, 8), 0.0, "windy"],
		[LAYOUT.at(477.4, -12.6), 0.0, "still"], [LAYOUT.at(478.7, -13.5), 0.0, "still"]]
	for k in tufts.size():
		PROP.attach(world.prop_art, _anchor("grass%d" % k, tufts[k][0], tufts[k][1]), ART + "crest_grass", tufts[k][2])
	labels.trough = _label(_anchor("trough_words", at.trough + Vector2(0, 22), 0.0, 3).visuals, Vector2.ZERO)
	for id in LAYOUT.LINES:
		var height: float = LAYOUT.CREST_HEIGHT if id == "line_crest" else 0.0
		labels[id] = _label(_anchor(id + "_words", at[id] + Vector2(0, 26), height, 3).visuals, Vector2.ZERO)
		var dial := Dial.new()
		dial.name = "Dial"
		dial.limit = LAYOUT.TIME_LIMIT
		dial.position = DIAL_AT
		_anchor(id + "_dial", at[id], height, 3).visuals.add_child(dial)
		dials[id] = dial
	labels.windmill = _label(_anchor("windmill_words", at.wheels + Vector2(14, 28), 0.0, 3).visuals, Vector2.ZERO)
	labels.gate = _label(_anchor("gate_words", at.gate + Vector2(0, 20), 0.0, 3).visuals, Vector2.ZERO)
	_repaint.call_deferred()
	return true

# ---------------------------------------------------------------- ground

## A block along the a diagonal: half its length and half its depth, in cells.
static func _along(c: Vector2, a: float, b: float) -> PackedVector2Array:
	var cell := LAYOUT.cell_of(c)
	return LAYOUT.strip([cell.x - a, cell.x + a, cell.y - b, cell.y + b])

static func _diamond(c: Vector2, half: Vector2) -> PackedVector2Array:
	return PackedVector2Array(
		[c + Vector2(-half.x, 0), c + Vector2(0, -half.y), c + Vector2(half.x, 0), c + Vector2(0, half.y)]
	)

func _floor(polygon: PackedVector2Array, height: float, id: String) -> void:
	model.add_floor(polygon, region, "platform", height, false, "")
	model.floors[-1]["orchard"] = PATH + id
	_added_floors.append(model.floors[-1])

func _body(id: String) -> StaticBody2D:
	var body := StaticBody2D.new()
	body.name = "Orchard_" + id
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

func _shut_gate(shut: bool) -> void:
	if _gate_shut == shut:
		return
	_gate_shut = shut
	_gate.blocker.layer = 8 if shut else 0
	_gate.shape.set_deferred("disabled", not shut)

## True while the harvest gate blocks the trail.
func gate_shut() -> bool:
	return _gate_shut

# ---------------------------------------------------------------- art

func _anchor(id: String, at: Vector2, height: float, layer := 0) -> Node2D:
	var anchor: Node2D = ANCHOR.new()
	anchor.name = "Orchard_" + id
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
	label.position = Vector2(-70, -4) + offset
	label.size = Vector2(140, 16)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 10)
	label.add_theme_color_override("font_color", Color("f2f5e4"))
	label.add_theme_color_override("font_outline_color", Color("223c43"))
	label.add_theme_constant_override("outline_size", 3)
	label.z_index = 3
	parent.add_child(label)
	return label

# ---------------------------------------------------------------- states

## view: belt ("wet", "damp", "dry", "frost"), belt_at ("trough", "line_crest", "line_still", "line_shade", "pulley",
## "player"), drying (0 to 1, while on a line), left (seconds before it goes stiff, below 0 for no dial), stiff, windmill ("turning", "slipping", "driving"), gate ("closed", "open"),
## instant (no motion).
func present(view: Dictionary) -> void:
	shown = view.duplicate()
	var instant: bool = view.get("instant", false) or still
	var belt: String = view.get("belt", "wet")
	var where: String = view.get("belt_at", "trough")
	_show(art.trough, "belt" if where == "trough" else "empty", instant)
	for id in LAYOUT.LINES:
		var look := "empty"
		if where == id:
			look = _drying_look(belt, view.get("drying", 0.0))
		# A stiff belt no longer swings in the wind.
		var stiff: bool = where == id and view.get("stiff", false)
		if LAYOUT.WIND[id] and look != "frost" and not stiff:
			look += "_wind"
		_show(art[id], look, instant)
		var words: String = LINE_WORDS[id]
		if where == id:
			words = BELT_WORDS.get(belt, "")
			if stiff and belt != "frost":
				words = "Failed: the belt is stiff"
			elif belt != "dry" and belt != "frost":
				words += "  %d%%" % int(round(clampf(view.get("drying", 0.0), 0.0, 1.0) * 100.0))
		labels[id].text = words
		dials[id].show_time(view.get("left", -1.0) if where == id else -1.0)
	labels.trough.text = "Belt: wet" if where == "trough" else ""
	var mill: String = view.get("windmill", "turning")
	_show(art.windmill, mill, instant)
	_show(art.wheels, mill, instant)
	labels.windmill.text = {
		"turning": "Pulley: no belt",
		"slipping": "Belt: slipping",
		"driving": "Belt: gripping"
	}.get(mill, "")
	var gate: String = view.get("gate", "closed")
	_show(art.gate, gate, instant)
	labels.gate.text = GATE_WORDS.get(gate, "")
	_shut_gate(gate != "open")

## The belt on a line dries from the top down in five steps, two for each saved stage.
static func _drying_look(belt: String, drying: float) -> String:
	if belt == "wet" and drying >= LAYOUT.DAMP * 0.5:
		return "wet2"
	if belt == "damp" and drying >= (1.0 + LAYOUT.DAMP) * 0.5:
		return "damp2"
	return belt

## The wheel stand is one long picture on a slant, so no single sorting place suits both sides. With the explorer in
## front it sorts by its far end, with the explorer behind it by its near end.
func _process(_delta: float) -> void:
	if not is_instance_valid(world) or not anchors.has("wheels"):
		return
	var side := -1 if LAYOUT.cell_of(world.player.position).y > LAYOUT.cell_of(LAYOUT.PLACES.wheels).y else 1
	if side == _front:
		return
	_front = side
	anchors.wheels.position.y = LAYOUT.PLACES.wheels.y + side * WHEELS_FALL
	anchors.wheels.elevation = side * WHEELS_FALL

func _show(prop: Node2D, state: String, instant: bool) -> void:
	prop.set_state(state)
	if instant and prop.is_inside_tree():
		prop.follow(true)

func _repaint() -> void:
	var layers: Variant = world.get("art_layers") if is_instance_valid(world) else null
	if not layers is Array:
		return
	for layer in layers:
		if is_instance_valid(layer) and layer.has_method("queue_refresh"):
			layer.queue_refresh()

## Every look of the orchard's ground, for the terrain bake: the crest never changes.
func bake_views() -> Array:
	return [{"instant": true}]

## The belt in the explorer's hands: its own pixel picture, wet, damp or dry.
static func carried_texture(stage: String) -> Texture2D:
	var sheet: RefCounted = preload("res://Scripts/World/Art/prop_sheet.gd").read(ART + "orchard_loop")
	var clip := "idle_" + stage
	if sheet == null or not sheet.clips.has(clip):
		return null
	var cell: Rect2 = sheet.rects[sheet.clips[clip].frames[0]]
	var rect := Rect2(cell.position + HELD.position, HELD.size)
	return ImageTexture.create_from_image(sheet.texture.get_image().get_region(Rect2i(rect)))

func _exit_tree() -> void:
	if model != null:
		var floors: Array = model.floors.filter(
			func(record): return not _added_floors.has(record) and not record.has("orchard")
		)
		model.floors = []
		model.floor_bins = {}
		for record in floors:
			model.index_record(record, model.floors, model.floor_bins)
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
