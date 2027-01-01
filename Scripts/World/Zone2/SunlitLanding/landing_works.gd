class_name LandingWorks
extends Node
## Z2L1 Sunlit Landing: the landing's ground and its things. Adds the keeper's landing stage (a platform of whole cells
## raised 60, landing_layout.gd) and its two stone steps (40 and 20) to the floors, so the terrain painter draws them as
## raised stone. The stage stands in the only gap of a grassy bank that runs from the lake to the sea, so the road inland
## leads over the ramp. Walking does not read heights, so the bank is solid and rails along the stage's edges keep people
## off it; the rails at the top of the steps and of the back steps open once the keeper has lowered the ramp. Drawn here: the hand pump, the whistle kettle (under the
## spout, on the fire, on the sunny rock; hidden while carried), the fire pit, the sunny basin, the ramp, the keeper's
## hut, Finn's boat pulled up on the shore, and the words on them. It shows the states sunlit_landing_world.gd gives it
## and decides nothing.

const ANCHOR = preload("res://Scripts/World/Runtime/grounded_visual.gd")
const PROP = preload("res://Scripts/World/Art/sheet_prop.gd")
const GLOW = preload("res://Scripts/World/Runtime/interaction_glow.gd")
const CANAL = preload("res://Scripts/World/Zone1/Canal/canal_waterworks.gd")
const LAYOUT = preload("res://Scripts/World/Zone2/SunlitLanding/landing_layout.gd")

const ART := "res://assets/pixel_v1/zone_2/"
const BOAT := "res://assets/pixel_v1/zone_1/finn_boat"
const PATH := "Landing:"
const RAIL := 4.0

## How high the kettle stands: on the ring of the fire's stand, and on the sunny rock.
const HEIGHTS := {"fire": 18.0, "rock": 7.0}

## Where the kettle's words stand, from its foot: below it, or on the fire beside it, clear of the flames and the steam.
const WORDS_AT := {"fire": Vector2(72, -10), "rock": Vector2(14, 28)}
const WORDS_BELOW := Vector2(4, 10)

## The part of the pump and the kettle that nothing may cover, from the foot. Their water and steam move, so the words and
## the thought bubble would hop about if they followed the whole picture.
const PUMP_BOX := Rect2(-36, -84, 72, 88)
const KETTLE_BOX := Rect2(-24, -52, 62, 54)
const FIRE_BOX := Rect2(-31, -26, 62, 42)
const BASIN_BOX := Rect2(-32, -36, 64, 48)
const KETTLE_WORDS := {
	"empty": "Kettle: empty",
	"full": "Kettle: full",
	"sun": "Kettle: full",
	"warm": "Kettle: heating",
	"dry": "Kettle: empty",
	"boiling": "Kettle: boiling",
	"whistling": "Kettle: boiling",
	"steaming": "Kettle: boiling"
}
const FIRE_WORDS := {"cold": "Fire: out", "burning": "Fire: burning"}
const BASIN_WORDS := {"full": "Basin: full", "lower": "Basin: lower", "low": "Basin: nearly dry"}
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
var _rails: Dictionary = {}
var _added_floors: Array = []
var _added_blockers: Array = []
var _anchors: Array[Node2D] = []
var _bodies: Array[StaticBody2D] = []

## Where the kettle sits on its picture: the middle of its base (landing_kettle.meta.json).
const CARRIER_PIVOT := Vector2(40, 100)

## The part of the picture that the kettle itself fills, without the room for its steam.
const HELD := Rect2(16, 46, 64, 56)

func install(host: Node2D, owner_chunk: Node2D) -> bool:
	world = host
	chunk = owner_chunk
	region = chunk.subregion_id
	model = world.geometry.region_models[region]
	_floor(LAYOUT.poly(LAYOUT.STAGE), LAYOUT.STAGE_HEIGHT, "stage")
	for step in LAYOUT.STEPS + LAYOUT.BACK_STEPS:
		_floor(LAYOUT.poly(step[0]), step[1], "step%d" % int(step[1]))
	_bank()
	var body := _body("rails")
	for edge in LAYOUT.edges():
		_rails[edge[2]] = {
			"record": _wall_shape(body, CANAL._strip(edge[0], edge[1], RAIL), "rail:" + edge[2]),
			"shut": true
		}
	# The things that stand in the way: the hut on the stage, the pump, the fire's stones, the basin and the boat.
	var things := _body("things")
	_wall_shape(things, LAYOUT.poly([514.2, 515.9, 73.1, 73.9]), "hut")
	for id in ["pump", "fire", "basin", "boat"]:
		var half: Vector2 = {
			"pump": Vector2(17, 8),
			"fire": Vector2(28, 13),
			"basin": Vector2(35, 17),
			"boat": Vector2(36, 14)
		}[id]
		var c: Vector2 = LAYOUT.PLACES[id]
		_wall_shape(
			things,
			PackedVector2Array(
				[c + Vector2(-half.x, 0), c + Vector2(0, -half.y), c + Vector2(half.x, 0), c + Vector2(0, half.y)]
			),
			id
		)
	things.collision_layer = 8
	body.collision_layer = 8
	var at: Dictionary = LAYOUT.PLACES
	art.basin = PROP.attach(world.prop_art, _anchor("basin", at.basin, 0.0), ART + "sunny_basin", "full")
	art.fire = PROP.attach(world.prop_art, _anchor("fire", at.fire, 0.0), ART + "landing_fire", "cold")
	art.rock = PROP.attach(world.prop_art, _anchor("rock", at.rock, 0.0, -1), ART + "landing_rock", "idle")
	art.pump = PROP.attach(world.prop_art, _anchor("pump", at.pump, 0.0), ART + "landing_pump", "idle")
	art.kettle = PROP.attach(world.prop_art, _anchor("kettle", at.spout, 0.0), ART + "landing_kettle", "empty")
	for piece in [["pump", PUMP_BOX], ["kettle", KETTLE_BOX], ["fire", FIRE_BOX], ["basin", BASIN_BOX]]:
		anchors[piece[0]].set_meta(GLOW.BOX, piece[1])
		anchors[piece[0]].add_to_group(GLOW.KEEP_CLEAR)
	art.ramp = PROP.attach(world.prop_art, _anchor("ramp", at.ramp_foot, 0.0), ART + "landing_ramp", "up")
	art.hut = PROP.attach(world.prop_art, _anchor("hut", at.hut, LAYOUT.STAGE_HEIGHT), ART + "keeper_hut", "asleep")
	art.boat = PROP.attach(world.prop_art, _anchor("boat", at.boat, 0.0), BOAT, "blocks")
	labels.kettle = _label(anchors.kettle.visuals, WORDS_BELOW)
	labels.fire = _label(_anchor("fire_words", at.fire + Vector2(0, 24), 0.0, 3).visuals, Vector2.ZERO)
	labels.basin = _label(_anchor("basin_words", at.basin + Vector2(0, 30), 0.0, 3).visuals, Vector2.ZERO)
	_repaint.call_deferred()
	return true

# ---------------------------------------------------------------- ground

func _floor(polygon: PackedVector2Array, height: float, id: String) -> void:
	model.add_floor(polygon, region, "platform", height, false, "")
	model.floors[-1]["landing"] = PATH + id
	_added_floors.append(model.floors[-1])

## The bank: solid over its whole length, and raised wherever a row of its cells lies on land.
func _bank() -> void:
	var body := _body("bank")
	var land: Array = []
	for band: Array in LAYOUT.bank():
		_wall_shape(body, LAYOUT.poly(band), "bank")
		land.append_array(_on_land(band))
	body.collision_layer = 8
	for band: Array in land:
		_floor(LAYOUT.poly(band), LAYOUT.STAGE_HEIGHT, "bank")
	for hump: Array in LAYOUT.HUMPS:
		_floor(LAYOUT.poly(hump[0]), hump[1], "bank")

## The part of a band whose rows across it lie on land from side to side, as a band again. Empty when none does.
func _on_land(band: Array) -> Array:
	var along_i: bool = band[1] - band[0] > band[3] - band[2]
	var first := 0 if along_i else 2
	var other := 2 - first
	var from := 0
	var to := -1
	for row in range(band[first], band[first + 1] + 1):
		var whole := true
		for k in range(band[other], band[other + 1] + 1):
			var cell := Vector2(row, k) if along_i else Vector2(k, row)
			whole = whole and not model.height_record(LAYOUT.at(cell.x, cell.y)).is_empty()
		if whole:
			from = row if to < from else from
			to = row
	if to < from:
		return []
	return [[from, to, band[2], band[3]] if along_i else [band[0], band[1], from, to]]

func _body(id: String) -> StaticBody2D:
	var body := StaticBody2D.new()
	body.name = "Landing_" + id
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
	for p in polygon:
		local.append(p - chunk.ground_origin)
	shape.polygon = local
	body.add_child(shape)
	return {"blocker": record, "shape": shape}

func _shut(id: String, shut: bool) -> void:
	var rail: Dictionary = _rails[id]
	if rail.shut == shut:
		return
	rail.shut = shut
	rail.record.blocker.layer = 8 if shut else 0
	rail.record.shape.set_deferred("disabled", not shut)

## True while the rail at the top of the steps is shut.
func steps_shut() -> bool:
	return _rails.get("steps", {}).get("shut", true)

# ---------------------------------------------------------------- art

func _anchor(id: String, at: Vector2, height: float, layer := 0) -> Node2D:
	var anchor: Node2D = ANCHOR.new()
	anchor.name = "Landing_" + id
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
	label.position = Vector2(-60, -4) + offset
	label.size = Vector2(120, 16)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 10)
	label.add_theme_color_override("font_color", Color("f2f5e4"))
	label.add_theme_color_override("font_outline_color", Color("223c43"))
	label.add_theme_constant_override("outline_size", 3)
	label.z_index = 3
	parent.add_child(label)
	return label

# ---------------------------------------------------------------- states

## view: kettle ("empty", "full", "sun", "dry", "warm", "boiling", "whistling", "steaming"), kettle_at ("pump", "fire", "rock",
## "player"), fire ("cold", "burning"), basin ("full", "lower", "low"), ramp ("up", "down"), keeper ("asleep", "awake"),
## pump ("idle", "pumping", "splash"), instant (no motion).
func present(view: Dictionary) -> void:
	var was := shown
	shown = view.duplicate()
	var instant: bool = view.get("instant", false) or still or was.is_empty()
	var ramp: String = view.get("ramp", "up")
	_shut("steps", ramp != "down")
	_shut("back", ramp != "down")
	# Lowered, the ramp lies on the steps and sorts under the explorer; raised, it stands up beside the stage.
	anchors.ramp.z_index = -1 if ramp == "down" else 0
	_show(art.ramp, ramp, instant)
	_show(art.hut, view.get("keeper", "asleep"), instant)
	var fire: String = view.get("fire", "cold")
	_show(art.fire, fire, instant)
	var basin: String = view.get("basin", "full")
	_show(art.basin, basin, instant)
	var kettle: String = view.get("kettle", "empty")
	var where: String = view.get("kettle_at", "pump")
	var spot: Vector2 = LAYOUT.PLACES.get(LAYOUT.SPOTS.get(where, "spout"), LAYOUT.PLACES.spout)
	anchors.kettle.visible = where != "player"
	# On the fire the kettle stands just in front of the stand, so it sorts over the flames behind it.
	anchors.kettle.position = spot + (Vector2(0, 1) if where == "fire" else Vector2.ZERO)
	anchors.kettle.elevation = HEIGHTS.get(where, 0.0)
	labels.kettle.position = Vector2(-60, -4) + WORDS_AT.get(where, WORDS_BELOW)
	# While the lever goes, the water rises in the kettle under the spout. With no kettle there the pump only draws.
	var pump: String = view.get("pump", "idle")
	var filling := pump == "pumping" and where == "pump" and kettle == "empty"
	_show(art.pump, "priming" if pump == "pumping" and not filling else pump, instant)
	if where != "player":
		_show(art.kettle, "filling" if filling else kettle, instant)
	labels.kettle.text = "Kettle: filling" if filling else KETTLE_WORDS.get(kettle, "")
	labels.fire.text = FIRE_WORDS.get(fire, "")
	labels.basin.text = BASIN_WORDS.get(basin, "")
	art.boat.get_parent().get_parent().get_parent().visible = true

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

## Every look of the landing's ground, for the terrain bake: the stage, its steps and the bank never change.
func bake_views() -> Array:
	return [{"instant": true}]

## The kettle in the explorer's hands: its own pixel picture, full or empty.
static func carried_texture(full: bool) -> Texture2D:
	var sheet: RefCounted = preload("res://Scripts/World/Art/prop_sheet.gd").read(ART + "landing_kettle")
	var clip := "idle_held_full" if full else "idle_held_empty"
	if sheet == null or not sheet.clips.has(clip):
		return null
	var cell: Rect2 = sheet.rects[sheet.clips[clip].frames[0]]
	var rect := Rect2(cell.position + HELD.position, HELD.size)
	return ImageTexture.create_from_image(sheet.texture.get_image().get_region(Rect2i(rect)))

func _exit_tree() -> void:
	if model != null:
		var floors: Array = model.floors.filter(
			func(record): return not _added_floors.has(record) and not record.has("landing")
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
