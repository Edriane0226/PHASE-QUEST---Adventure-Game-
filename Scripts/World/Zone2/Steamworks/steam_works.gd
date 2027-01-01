class_name SteamWorks
extends Node
## Z2L5 Steamworks Garden: the steam yard's ground and its things. Ground: the gantry, a deck 60 above the yard, and the
## lift's platform, which stands at the yard's height when it is down and rises to the gantry's. Both are "platform"
## floors that keep their exact height (zone2_geometry.gd) and are never painted as terrain: their pictures are the
## gantry's and the platform's sheets. Rails (layer 8, which stops walking and jumping): round the gantry's three open
## sides and the two ends of its lift side, always; round the platform's three open sides while it is off the ground;
## and a gate between the platform and the gantry, open only while the platform is at the top. They stand just outside
## the decks' edges, so the whole deck is room to stand on. Nobody reaches the gantry but by the lift, and nobody steps
## off a moving lift. The rails are bodies only, never records in the shared ground: the ground's checks use the whole
## 20 by 22 foot, which is wider than the platform's middle, so a rider standing still between shut rails would count as
## standing in a wall (and every save checks where the explorer stands). The bodies stop the walk and the jump all the
## same. Blockers (layer 8): the boiler, the tap, the valve, the coil's tub, Finn's coat post, the ruin's two
## walls and its flywheel, and Finn. The desk on the gantry has none: between it and the gantry's rail a jump could wedge the explorer in a gap one body wide, where no
## landing is clear. Drawn here: the boiler and its fire, the tap, the lift's pit and piston, its platform, the gantry
## and its gate chain, the desk and its plan, the valve and its plume, the coil, the pipes, the coat, the ruin, Finn, and the
## words on them. It shows what steamworks_garden_world.gd gives it and decides nothing.

const ANCHOR = preload("res://Scripts/World/Runtime/grounded_visual.gd")
const PROP = preload("res://Scripts/World/Art/sheet_prop.gd")
const LAYOUT = preload("res://Scripts/World/Zone2/Steamworks/steam_layout.gd")
const CAST = preload("res://Actors/Characters/CastActor.tscn")
const GLOW = preload("res://Scripts/World/Runtime/interaction_glow.gd")

const ART := "res://assets/pixel_v1/zone_2/"
const PATH := "Steam:"
const RAIL := 6.0

## How far up the platform's sheet steps (its clips are idle_h00 to idle_h60).
const PLATFORM_STEP := 6

## The sheets of the deck, the pit and the gantry sort by their back corner, so whoever stands on them is drawn in
## front: the anchor moves back (up the screen) and its elevation down by as much, and the picture stays where it is.
const PIT_BACK := 19.0
const PLATFORM_BACK := 18.0
const GANTRY_BACK := 54.0
const PIPES_BACK := 200.0

## The ruin's worn floor lies under everything else, the pipes too.
const RUIN_FLOOR_BACK := 200.0

## The pipes' sheet hangs from a point 12 right of the boiler's middle, where they start.
const PIPES_AT := Vector2(12, 0)

## The still part of each piece the player acts on or that shows the change, from its foot: no words or bubble may cover
## it.
const BOILER_BOX := Rect2(-34, -90, 72, 106)
const TAP_BOX := Rect2(-18, -40, 36, 50)
const VALVE_BOX := Rect2(-28, -68, 48, 76)
const COIL_BOX := Rect2(-34, -48, 72, 66)
const BOILER_WORDS := {
	"empty": "Boiler: empty",
	"full": "Boiler: full",
	"boiling": "Boiler: boiling",
	"low": "Boiler: low"
}
const FIRE_WORDS := {"cold": "Firebox: cold", "lit": "Firebox: burning"}
const VALVE_WORDS := {"closed": "Valve: shut. Steam to the vent", "venting": "Valve: shut. Steam to the vent",
	"open": "Valve: open. Steam to the cold coil"}
const COIL_WORDS := {"idle": "Cold coil", "dripping": "Cold coil: drops", "warm": "Cold coil: warm"}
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
var ground := 40.0
var gantry_floor: Dictionary
var platform_floor: Dictionary

## Rails: "gantry" (always shut), "platform" (shut off the ground), "gate" (shut unless at the top).
var rails: Dictionary = {}
var _added_blockers: Array = []
var _anchors: Array[Node2D] = []
var _bodies: Array[StaticBody2D] = []
var _finn_body: StaticBody2D

func install(host: Node2D, owner_chunk: Node2D) -> bool:
	world = host
	chunk = owner_chunk
	region = chunk.subregion_id
	model = world.geometry.region_models[region]
	var at: Dictionary = LAYOUT.PLACES
	ground = float(model.height_record(LAYOUT.BOILER).get("height", 40.0))
	var things := _body("things")
	_wall_shape(things, LAYOUT.boiler_poly(), "boiler")
	_wall_shape(things, LAYOUT.coil_poly(), "coil")
	_wall_shape(things, LAYOUT.diamond(at.tap, 0.35, 0.35), "tap")
	_wall_shape(things, LAYOUT.diamond(at.valve, 0.25, 0.25), "valve")
	_wall_shape(things, LAYOUT.diamond(at.coat, 0.25, 0.25), "coat")
	_wall_shape(things, LAYOUT.ruin_long_wall_poly(), "ruin_long_wall")
	_wall_shape(things, LAYOUT.ruin_end_wall_poly(), "ruin_end_wall")
	_wall_shape(things, LAYOUT.ruin_wheel_poly(), "ruin_wheel")
	things.collision_layer = 8
	_finn_body = _body("finn")
	_wall_shape(_finn_body, LAYOUT.diamond(at.finn, 0.3, 0.3), "finn")
	_finn_body.collision_layer = 8
	gantry_floor = _deck(LAYOUT.gantry_poly(), LAYOUT.RISE, "gantry")
	platform_floor = _deck(LAYOUT.platform_poly(), 0.0, "platform")
	_build_rails()
	_build_ruin()
	art.pipes = PROP.attach(
		world.prop_art,
		_anchor("pipes", LAYOUT.BOILER + PIPES_AT, ground, 0, PIPES_BACK),
		ART + "steam_pipes",
		"cold"
	)
	art.boiler = PROP.attach(
		world.prop_art,
		_anchor("boiler", LAYOUT.BOILER, ground),
		ART + "steam_boiler",
		"empty_cold"
	)
	art.tap = PROP.attach(world.prop_art, _anchor("tap", at.tap, ground), ART + "garden_tap", "off")
	art.pit = PROP.attach(world.prop_art, _anchor("pit", at.lift, ground, 0, PIT_BACK), ART + "steam_lift", "none")
	art.platform = PROP.attach(
		world.prop_art,
		_anchor("platform", at.lift, ground, 0, PLATFORM_BACK),
		ART + "lift_platform",
		"h00"
	)
	art.gantry = PROP.attach(
		world.prop_art,
		_anchor("gantry", at.lift, ground, 0, GANTRY_BACK),
		ART + "steam_gantry",
		"shut"
	)
	art.desk = PROP.attach(world.prop_art, _anchor("desk", at.desk, ground + LAYOUT.RISE), ART + "plan_desk", "plan")
	art.valve = PROP.attach(world.prop_art, _anchor("valve", at.valve, ground), ART + "steam_valve", "closed")
	art.coil = PROP.attach(world.prop_art, _anchor("coil", at.coil, ground), ART + "cold_coil", "idle")
	art.coat = PROP.attach(world.prop_art, _anchor("coat", at.coat, ground), ART + "coat_hook", "idle")
	for piece in [["boiler", BOILER_BOX], ["tap", TAP_BOX], ["valve", VALVE_BOX], ["coil", COIL_BOX]]:
		anchors[piece[0]].set_meta(GLOW.BOX, piece[1])
		anchors[piece[0]].add_to_group(GLOW.KEEP_CLEAR)
	# Finn, coat off, at the firebox: the hooded figure of the Frozen Dock and the Returning Stream.
	var place := _anchor("finn", at.finn, ground)
	finn = CAST.instantiate()
	finn.cast_id = "finn"
	finn.facing = "north_east"
	place.visuals.add_child(finn)
	labels.boiler = _label(_anchor("boiler_words", LAYOUT.BOILER + Vector2(0, 1), ground, 3).visuals, Vector2(0, -116))
	labels.fire = _label(_anchor("fire_words", at.firebox + Vector2(0, 1), ground, 3).visuals, Vector2(22, 34))
	labels.gauge = _label(_anchor("gauge_words", at.lift + Vector2(0, 1), ground, 3).visuals, Vector2(112, -52))
	labels.valve = _label(_anchor("valve_words", at.valve + Vector2(0, 1), ground, 3).visuals, Vector2(0, 40))
	labels.coil = _label(_anchor("coil_words", at.coil + Vector2(0, 1), ground, 3).visuals, Vector2(64, 8))
	return true

# ---------------------------------------------------------------- ground

func _body(id: String) -> StaticBody2D:
	var body := StaticBody2D.new()
	body.name = "Steam_" + id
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

## A deck: a floor at an exact height over the yard, not painted.
func _deck(polygon: PackedVector2Array, height: float, id: String) -> Dictionary:
	model.add_floor(polygon, region, "platform", height, false, "")
	var record: Dictionary = model.floors[-1]
	record.exact = true
	record.unpainted = true
	record.steam = PATH + id
	return record

## A strip just outside the edge a to b of a deck whose middle is at "inside".
static func _outside(a: Vector2, b: Vector2, inside: Vector2, width := RAIL) -> PackedVector2Array:
	var normal := (b - a).normalized().orthogonal()
	if normal.dot((a + b) * 0.5 - inside) < 0:
		normal = -normal
	var along := (b - a).normalized() * 2.0
	return PackedVector2Array([a - along, b + along, b + along + normal * width, a - along + normal * width])

func _build_rails() -> void:
	var lift: Vector2 = LAYOUT.LIFT
	var lat := func(a: float, b: float) -> Vector2: return lift + LAYOUT.lat(a, b)
	var ga: float = LAYOUT.GANTRY_A
	var b0: float = LAYOUT.GANTRY_B[0]
	var b1: float = LAYOUT.GANTRY_B[1]
	var h: float = LAYOUT.LIFT_HALF
	var middle: Vector2 = lat.call(0.0, (b0 + b1) * 0.5)
	var gantry := _body("gantry_rails")
	var records: Array = []
	for edge in [
		[lat.call(-ga, b0), lat.call(ga, b0)],
		[lat.call(ga, b0), lat.call(ga, b1)],
		[lat.call(-ga, b1), lat.call(-ga, b0)],
		[lat.call(ga, b1), lat.call(h, b1)],
		[lat.call(-h, b1), lat.call(-ga, b1)]
	]:
		records.append(_rail_shape(gantry, _outside(edge[0], edge[1], middle)))
	rails.gantry = {"body": gantry, "records": records, "shut": false}
	_shut(rails.gantry, true)
	var deck := _body("platform_rails")
	records = []
	for edge in [
		[lat.call(h, -h), lat.call(h, h)],
		[lat.call(h, h), lat.call(-h, h)],
		[lat.call(-h, h), lat.call(-h, -h)]
	]:
		records.append(_rail_shape(deck, _outside(edge[0], edge[1], lift)))
	rails.platform = {"body": deck, "records": records, "shut": false}
	var gate := _body("gate")
	rails.gate = {
		"body": gate,
		"records": [_rail_shape(gate, _outside(lat.call(-h, -h), lat.call(h, -h), lift))],
		"shut": false
	}
	_shut(rails.gate, true)

## The ruin of the old engine hall. It never changes, so present() leaves it alone.
func _build_ruin() -> void:
	for half in [["left", -84.0], ["right", 84.0]]:
		var name_of: String = "ruin_floor_" + half[0]
		var middle: Vector2 = LAYOUT.RUIN_FLOOR + Vector2(half[1], 0)
		art[name_of] = PROP.attach(
			world.prop_art,
			_anchor(name_of, middle, ground, 0, RUIN_FLOOR_BACK),
			ART + "ruin_floor",
			half[0]
		)
	for piece in LAYOUT.RUIN_WALLS:
		var id: String = "ruin_" + piece[1]
		var at: Vector2 = LAYOUT.BOILER + LAYOUT.lat(piece[2], piece[3])
		art[id] = PROP.attach(world.prop_art, _anchor(id, at, ground), ART + piece[0], piece[1])
	art.ruin_wheel = PROP.attach(
		world.prop_art,
		_anchor("ruin_wheel", LAYOUT.RUIN_WHEEL, ground),
		ART + "ruin_wheel",
		"idle"
	)

## A rail: a polygon in physics only. Its polygon is kept (in world units) for the checks.
func _rail_shape(body: StaticBody2D, polygon: PackedVector2Array) -> PackedVector2Array:
	var shape := CollisionPolygon2D.new()
	var local := PackedVector2Array()
	for p in polygon:
		local.append(p - chunk.ground_origin)
	shape.polygon = local
	body.add_child(shape)
	return polygon

func _shut(rail: Dictionary, shut: bool) -> void:
	if rail.shut == shut:
		return
	rail.shut = shut
	rail.body.collision_layer = 8 if shut else 0

# ---------------------------------------------------------------- art

## An anchor at a place and height. "back" moves it up the screen and lowers its elevation as much: the picture stays,
## and it sorts behind whatever stands on it.
func _anchor(id: String, at: Vector2, height: float, layer := 0, back := 0.0) -> Node2D:
	var anchor: Node2D = ANCHOR.new()
	anchor.name = "Steam_" + id
	anchor.position = at - Vector2(0, back)
	anchor.elevation = height - back
	anchor.z_index = layer
	anchor.set_meta("back", back)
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

## view: water ("empty", "full", "low"), fire ("cold", "lit"), boiling (bool), tap ("off", "running"), lift (the
## platform's rise, 0 to LAYOUT.RISE), valve ("closed", "venting", "open"), coil ("idle", "dripping", "warm"),
## pipes ("cold", "venting", "returning"), desk ("plan", "taken"), pressure (bool), instant (no motion).
func present(view: Dictionary) -> void:
	shown = view.duplicate()
	var instant: bool = view.get("instant", false) or still
	var water: String = view.get("water", "empty")
	var fire: String = view.get("fire", "cold")
	var boiling: bool = view.get("boiling", false)
	var look := "boiling" if boiling else water + "_" + (
		"cold" if fire != "lit" else ("glow" if water == "empty" else "burning")
	)
	_show(art.boiler, look, instant)
	_show(art.tap, view.get("tap", "off"), instant)
	_show(art.valve, view.get("valve", "closed"), instant)
	_show(art.coil, view.get("coil", "idle"), instant)
	_show(art.pipes, view.get("pipes", "cold"), instant)
	_show(art.pit, "steam" if view.get("pressure", false) else "none", instant)
	_show(art.desk, view.get("desk", "plan"), instant)
	labels.boiler.text = BOILER_WORDS.get("boiling" if boiling else water, "")
	labels.fire.text = FIRE_WORDS.get(fire, "")
	labels.valve.text = VALVE_WORDS.get(view.get("valve", "closed"), "")
	labels.coil.text = COIL_WORDS.get(view.get("coil", "idle"), "")
	labels.gauge.text = "Pressure: steam" if view.get("pressure", false) else "Pressure: none"
	set_lift(float(view.get("lift", 0.0)))

## The platform at a rise above the yard: its floor, its rails, the gate, and its picture.
func set_lift(rise: float) -> void:
	rise = clampf(rise, 0.0, LAYOUT.RISE)
	platform_floor.height = rise
	_shut(rails.platform, rise > 0.5)
	var top := rise >= LAYOUT.RISE - 0.5
	_shut(rails.gate, not top)
	_show(art.gantry, "open" if top else "shut", true)
	var step := clampi(roundi(rise / PLATFORM_STEP) * PLATFORM_STEP, 0, int(LAYOUT.RISE))
	_show(art.platform, "h%02d" % step, true)
	anchors.platform.elevation = ground + rise - PLATFORM_BACK
	shown.lift = rise

func _show(prop: Node2D, state: String, instant: bool) -> void:
	prop.set_state(state)
	if instant and prop.is_inside_tree():
		prop.follow(true)

## The decks are never painted, so the terrain bake has nothing of this level's to draw in more than one way.
func bake_views() -> Array:
	return [{"instant": true}]

func _exit_tree() -> void:
	if model != null:
		var blockers: Array = model.blockers.filter(func(record): return not _added_blockers.has(record))
		model.blockers = []
		model.blocker_bins = {}
		for record in blockers:
			model.index_record(record, model.blockers, model.blocker_bins)
		var floors: Array = model.floors.filter(func(record): return not record.has("steam"))
		model.floors = []
		model.floor_bins = {}
		for record in floors:
			model.index_record(record, model.floors, model.floor_bins)
	for node in _anchors:
		if is_instance_valid(node):
			node.queue_free()
	for node in _bodies:
		if is_instance_valid(node):
			node.queue_free()

# ---------------------------------------------------------------- where the explorer is

## On the gantry's deck (anywhere on it, at its height).
func on_gantry(at: Vector2, height: float) -> bool:
	return LAYOUT.inside(LAYOUT.gantry_poly(), at) and height >= ground + LAYOUT.RISE - 2.0

## On the platform, well inside its edges, at its height.
func on_platform(at: Vector2, height: float, inset := 0.25) -> bool:
	return LAYOUT.inside(LAYOUT.platform_poly(inset), at) \
			and absf(height - (ground + float(platform_floor.height))) <= 3.0
