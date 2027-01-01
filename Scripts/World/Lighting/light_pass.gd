class_name LightPass
extends Node2D
## The world's light, one pass over the finished picture (assets/shaders/world/pixel_light.gdshader). Presentation only:
## it reads the level and its solved state and changes nothing that is saved, reached or solved.
## - Ambient: one colour per district, set by the story: grey-blue dawn in the Gardens, noon gold in
##   the Vale. It changes when the level the explorer is in has been solved (a brighter blue in the Gardens, a warmer
##   gold
##   in the Vale), over BLEND seconds (at once with Reduced Effects). The Laboratory (Zone 3) is cold teal, warming a
##   little when solved.
## - Local: at most six lights at a time, the ones nearest the view's centre. Props give light by their sheet
##   and state (SHEETS), the Phase Device while Thermal fires; other sources may register with add_source().
## The pass is a rectangle over the view in world coordinates, drawn over the world and under the HUD (the HUD is on
## its own canvas layers, so it is never tinted).

const SHADER := preload("res://assets/shaders/world/pixel_light.gdshader")
const CONTENT := preload("res://Scripts/Content/Campaign/level_handoff.gd")
const WORKSHOP := preload("res://Scripts/World/Zone1/Workshop/workshop_layout.gd")
const CORE = preload("res://Scripts/World/Zone3/PhaseworksCore/core_layout.gd")

const MAX_LIGHTS := 6
const BLEND := 2.0 # seconds from the unsolved to the solved colour
const REDUCED_EFFECTS := "level1_reduced_effects"

## Ambient per zone, [before solving, after solving], multiplied with the picture (1.0 leaves a channel as it was).
const AMBIENT := [
	[Color(0.82, 0.88, 1.00), Color(0.92, 0.96, 1.00)], # the Gardens: clear blue dawn, a brighter blue morning when solved
	[Color(1.00, 0.96, 0.86), Color(1.00, 0.90, 0.76)], # the Vale: warm noon, late afternoon gold when solved
	[Color(0.80, 0.94, 0.95), Color(0.96, 0.99, 0.94)], # the Laboratory: cold teal, a pale warmer white when solved
]

## Three strengths of the Laboratory ambient, faint to strong. Only a review tool reads these; the game uses AMBIENT[2].
const AMBIENT_LAB_OPTIONS := {
	"A": [Color(0.90, 0.98, 0.98), Color(0.98, 1.00, 0.97)],
	"B": [Color(0.80, 0.94, 0.95), Color(0.96, 0.99, 0.94)],
	"C": [Color(0.70, 0.90, 0.92), Color(1.00, 0.96, 0.88)],
}

## Light colours. Lamps are pale yellow (light_service.gd draws their ground pool in the same colour): yellow, not
## orange, because orange means heat. Fires and heat are orange; warm windows between the two.
const LAMP := Color(1.00, 0.97, 0.80)
const FIRE := Color(1.00, 0.80, 0.55)
const WINDOW := Color(1.00, 0.90, 0.68)
const BEACON := Color(1.00, 0.95, 0.78)

## Zone 3: the lab lamps are white, as their ground pool in light_service.gd (not blue: ice blue is cold). Cold light is
## ice blue, for things that take heat out (the "Heat out" shelf, the ice lamp); each has its own arrow or beam in its sheet.
const LAB_LAMP := Color(0.98, 1.00, 0.96)
const COLD := Color(0.80, 0.92, 1.00)

## Which props give light. Per sheet: the states that give light and how strongly (0 to 1), the radius of the pool, its
## colour, and the pool's middle from the prop's foot. A prop gives light only in these states, so puzzle lights follow
## the real state; each also has its own shape or motion in its sheet (a flame, a turning wheel, a lit window), so
## colour is never the only sign.
const SHEETS := {
	"world/lantern": {"states": {"on": 1.0}, "radius": 72.0, "colour": LAMP, "offset": Vector2(8, 1)},
	"world/lamp_vale": {"states": {"on": 1.0}, "radius": 72.0, "colour": LAMP, "offset": Vector2(8, 1)},
	"world/waypoint": {"states": {"awake": 1.0}, "radius": 60.0, "colour": BEACON, "offset": Vector2.ZERO},
	"world/checkpoint_stone": {"states": {"lit": 0.7}, "radius": 34.0, "colour": BEACON, "offset": Vector2.ZERO},
	"world/heat_lamp": {"states": {"on": 1.0}, "radius": 56.0, "colour": FIRE, "offset": Vector2.ZERO},
	"world/mill_wheelhouse": {"states": {"working": 1.0}, "radius": 64.0, "colour": WINDOW, "offset": Vector2.ZERO},
	"zone_1/heater": {"states": {"active": 1.0}, "radius": 70.0, "colour": FIRE, "offset": Vector2.ZERO},
	"zone_1/receiver": {"states": {"on": 0.8}, "radius": 40.0, "colour": LAMP, "offset": Vector2.ZERO},
	"zone_1/shelter": {"states": {"warm": 1.0}, "radius": 44.0, "colour": WINDOW, "offset": Vector2.ZERO},
	"zone_1/camp_tent": {"states": {"idle": 0.7}, "radius": 40.0, "colour": WINDOW, "offset": Vector2(-44, 12)},
	"zone_1/stove": {"states": {"lit": 1.0}, "radius": 60.0, "colour": FIRE, "offset": Vector2.ZERO},
	"zone_2/fire_pit": {"states": {"burning": 1.0}, "radius": 70.0, "colour": FIRE, "offset": Vector2.ZERO},
	"zone_2/landing_fire": {"states": {"burning": 1.0}, "radius": 84.0, "colour": FIRE, "offset": Vector2.ZERO},
	"zone_2/keeper_hut": {"states": {"awake": 1.0}, "radius": 56.0, "colour": WINDOW, "offset": Vector2.ZERO},
	"zone_2/shed_stove": {"states": {"idle": 0.8}, "radius": 50.0, "colour": FIRE, "offset": Vector2.ZERO},
	"zone_2/shed_pane": {"states": {"warm": 0.7}, "radius": 36.0, "colour": WINDOW, "offset": Vector2.ZERO},
	"zone_2/steam_boiler": {"states": {"empty_glow": 0.4, "full_burning": 1.0, "low_burning": 1.0, "boiling": 1.0}, "radius": 70.0, "colour": FIRE, "offset": Vector2.ZERO},
	"zone_2/rain_tower": {"states": {"burning": 1.0, "steaming": 0.8}, "radius": 72.0, "colour": FIRE, "offset": Vector2(-32, 14)},
	"zone_2/boiler": {"states": {"warm": 0.5, "boil": 1.0}, "radius": 60.0, "colour": FIRE, "offset": Vector2.ZERO},
	"zone_2/engine_assembly": {"states": {"heated": 0.7, "turning": 0.7, "condensing": 0.7, "returning": 0.7, "tested": 0.7}, "radius": 64.0, "colour": FIRE, "offset": Vector2.ZERO},
	# Zone 3, the Heat and Particles Laboratory.
	"world/lamp_lab": {"states": {"on": 1.0}, "radius": 72.0, "colour": LAB_LAMP, "offset": Vector2(8, 1)},
	"zone_3/lab_heat_lamp": {"states": {"on": 1.0}, "radius": 56.0, "colour": FIRE, "offset": Vector2.ZERO},
	"zone_3/core_lamp": {"states": {"lit": 1.0}, "radius": 80.0, "colour": FIRE, "offset": Vector2.ZERO},
	"zone_3/core_wheel": {"states": {"round1": 0.2, "round2": 0.3, "round3": 0.4, "locked": 0.5}, "radius": 60.0, "colour": COLD, "offset": Vector2.ZERO},
	"zone_3/sort_shelf": {"states": {"in_lit": 0.6, "out_lit": 0.6}, "radius": 48.0, "colour": FIRE, "offset": Vector2.ZERO, "colours": {"out_lit": COLD}},
	"zone_3/ledger_lamp_side": {"states": {"lit": 0.6}, "radius": 52.0, "colour": LAB_LAMP, "offset": Vector2.ZERO},
	"zone_3/ledger_lamp_l": {"states": {"lit": 0.6}, "radius": 52.0, "colour": LAB_LAMP, "offset": Vector2.ZERO},
	"zone_3/ledger_lamp_r": {"states": {"lit": 0.6}, "radius": 52.0, "colour": LAB_LAMP, "offset": Vector2.ZERO},
	"zone_3/frost_door": {"states": {"frame_lit": 0.7}, "radius": 36.0, "colour": WINDOW, "offset": Vector2.ZERO},
	"zone_3/light_gate": {"states": {"open": 0.6}, "radius": 48.0, "colour": WINDOW, "offset": Vector2.ZERO},
	"zone_3/circuit_gate": {"states": {"a_open": 0.6, "b_open": 0.6}, "radius": 48.0, "colour": WINDOW, "offset": Vector2.ZERO},
	"zone_3/lab_doorway": {"states": {"clear": 0.6}, "radius": 48.0, "colour": WINDOW, "offset": Vector2.ZERO},
	"zone_3/light_lamp": {"states": {"on": 0.7}, "radius": 48.0, "colour": COLD, "offset": Vector2(-14, -10)},
	"zone_3/finn_table": {"states": {"lit": 0.6}, "radius": 36.0, "colour": LAB_LAMP, "offset": Vector2.ZERO},
	"zone_3/ice_lamp": {"states": {"on": 0.7}, "radius": 40.0, "colour": COLD, "offset": Vector2.ZERO},
}

## Inside a room (room_cutaway.gd) or the Workshop the ambient is darker, the light comes through the windows, and there
## are no cloud shadows. The change takes INDOOR_BLEND seconds, quicker than solving.
const INDOOR := Color(0.70, 0.72, 0.80)
const INDOOR_BLEND := 0.5

## Daylight through a window: white, so the pool shows the room's own colours.
const DAYLIGHT := Color(1.00, 1.00, 1.00)

## Cloud shadows: how strong (0 to 1) and how fast they drift, in world units a second, with the wind (left to right).
const CLOUD := 1.0
const CLOUD_DRIFT := Vector2(-5.0, -1.5)

## The Phase Device lights the ground at its muzzle while Thermal fires.
const DEVICE := {"radius": 48.0, "colour": FIRE}

## Zones whose props and device give light, and zones with cloud shadows (open ground). In Zone 3 the Laboratory's yards
## are open ground too; its rooms are indoors like any other (no clouds there).
const LIT_ZONES := ["Z1", "Z2", "Z3"]
const CLOUD_ZONES := ["Z1", "Z2", "Z3"]
var world: Node
var profile: Node
var enabled := true
var ambient := Color.WHITE
var level := ""
var solved := false
var shown: Array = [] # the lights drawn this frame: {"at", "radius", "colour", "strength"}
var last_update_usec := 0

## Review tools only: 0 shows the level unsolved, 1 solved, -1 (the game) follows the save.
var review_solved := -1

## Review tools only: a [before, after] pair that stands in for the Laboratory's ambient (the Zone 3 options).
var review_ambient: Array = []
var _sources: Array = [] # {"node", "offset", "radius", "colour", "on": Callable}
var _material: ShaderMaterial
var _view := Rect2()
var _lit: Dictionary = {} # props that already have their light
var indoors := false
var _indoor_clock := 0.0
var _cloud_clock := 0.0
var _fog_levels := PackedInt32Array()

## Looking at every prop once a second stalled a phone for a frame each second (about 2,300 props), and spreading that
## look over the second still cost every frame. A prop can only gain a light when it comes into the world or changes its
## sheet, and the director says when (prop_director.gd actor_changed), so only those props are looked at, on the next
## frame. The first look, when the director is found, takes all of them.
var _watched: Node
var _changed: Dictionary = {}

## Connects this object to the parts of the game it works with. Call it once, before use.
func bind(host: Node) -> void:
	world = host
	profile = host.get_node("/root/PlayerSave")
	name = "LightPass"
	top_level = true
	z_as_relative = false
	z_index = RenderingServer.CANVAS_ITEM_Z_MAX - 1 # over every world layer; the HUD's canvas layers stay above
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_material = ShaderMaterial.new()
	_material.shader = SHADER
	material = _material
	_add_device()
	_add_windows()
	_add_hall_windows()
	_watch_props()
	ambient = _target()

## A light source. node: what it hangs on; offset: from the node's global position to the middle of its pool on the
## ground; on: returns the strength now, 0 to 1 (0 is off), so puzzle lights follow the real state. tint, if given,
## returns the colour now, for a source whose colour follows its state.
func add_source(node: Node2D, offset: Vector2, radius: float, colour: Color, on: Callable, tint := Callable()) -> void:
	_sources.append({"node": node, "offset": offset, "radius": radius, "colour": colour, "on": on, "tint": tint})

## Props with a light in SHEETS, each once. Props come and go with the levels; after this first look, a prop is looked
## at again when it comes into the world or changes its sheet (_watch_props).
## The lamps that lead the way (light_service.gd) are lantern and lamp_vale props, so they are found here too.
func _find_props() -> void:
	var director: Node = world.get("prop_art")
	if director == null:
		return
	for actor: Node in director.actors:
		_look_at(actor)

func _watch_props() -> void:
	var director: Node = world.get("prop_art")
	if director == null or director == _watched:
		return
	_watched = director
	director.actor_changed.connect(_actor_changed)
	_find_props()

func _actor_changed(actor: Node2D) -> void:
	_changed[actor] = true

func _look_at_changed() -> void:
	_watch_props()
	if _changed.is_empty():
		return
	var changed := _changed
	_changed = {}
	for actor: Variant in changed:
		_look_at(actor)

func _look_at(actor: Variant) -> void:
	if not is_instance_valid(actor) or _lit.has(actor):
		return
	var sheet := _sheet_name(actor)
	if not SHEETS.has(sheet):
		return
	if not _level_of(actor).substr(0, 2) in LIT_ZONES:
		return
	_lit[actor] = true
	var light: Dictionary = SHEETS[sheet]
	var states: Dictionary = light.states
	var art: Node2D = actor.sprite.get_parent() if is_instance_valid(actor.get("sprite")) else actor
	add_source(art, light.offset, light.radius, light.colour, func() -> float:
		return float(states.get(str(actor.shown_state()), 0.0)) if is_instance_valid(actor) else 0.0,
		_colour_of(actor, light))

## A prop whose states give light in different colours (the Zone 3 shelf: "Heat in" orange, "Heat out" ice blue).
func _colour_of(actor: Node, light: Dictionary) -> Callable:
	if not light.has("colours"):
		return Callable()
	var colours: Dictionary = light.colours
	var base: Color = light.colour
	return func() -> Color: return colours.get(str(actor.shown_state()), base) if is_instance_valid(actor) else base

## "world/lantern" for res://assets/pixel_v1/world/lantern, from the actor's sheet.
func _sheet_name(actor: Node) -> String:
	var base := str(actor.get("base")) if actor.get("base") != null else ""
	if base.is_empty() and actor.get("sheet") != null and actor.sheet.texture != null:
		base = actor.sheet.texture.resource_path.get_basename()
	return base.replace("res://assets/pixel_v1/", "")

func _level_of(node: Node) -> String:
	while node != null:
		if "subregion_id" in node:
			return str(node.subregion_id)
		node = node.get_parent()
	return ""

## The Workshop's windows light the floor inside, only while the explorer is indoors.
func _add_windows() -> void:
	for at: Vector2 in WORKSHOP.WINDOWS:
		var marker := Node2D.new()
		marker.position = at
		add_child(marker)
		add_source(marker, Vector2(0, 24), 40.0, DAYLIGHT, func() -> float: return 1.0 if indoors else 0.0)

## The Core's hall has windows along both back walls: one wide pool for each wall, as few lights are drawn at once.
func _add_hall_windows() -> void:
	for at: Vector2 in CORE.HALL_LIGHTS:
		var marker := Node2D.new()
		marker.position = at - Vector2(0, CORE.HALL_FLOOR)
		add_child(marker)
		add_source(
			marker,
			Vector2.ZERO,
			120.0,
			DAYLIGHT,
			func() -> float: return 0.9 if indoors and level == "Z3L6" else 0.0
		)

## Inside a room, the Workshop or the Core's hall.
func _indoors() -> bool:
	var cutaway: Node = world.get("room_cutaway")
	if cutaway != null and str(cutaway.get("occupied_id")) != "":
		return true
	var player: Node2D = world.get("player")
	if player == null:
		return false
	return level == "Z1L5" and WORKSHOP.inside_room(player.position) or level == "Z3L6" \
			and CORE.inside_hall(player.position)

func _add_device() -> void:
	var player: Node = world.get("player")
	if player == null:
		return
	var rig: Node = player.get_node_or_null("PhaseDeviceRig")
	if rig == null:
		return
	var muzzle: Node2D = rig.get_node_or_null("Muzzle") as Node2D
	add_source(muzzle if muzzle != null else player, Vector2.ZERO, DEVICE.radius, DEVICE.colour, func() -> float:
		return 1.0 if is_instance_valid(rig) and rig.emission_active() and profile.selected_device_mode() == "thermal" and _level().substr(0, 2) in LIT_ZONES else 0.0)

func _reduced() -> bool:
	return profile.data.get("extras", {}).get(REDUCED_EFFECTS, false)

## The level the explorer is in and whether it has been solved.
func _level() -> String:
	return str(world.get("active_subregion_id")) if world.get("active_subregion_id") != null else ""

func _solved(id: String) -> bool:
	var index := CONTENT.ORDER.find(id)
	if index < 0:
		return false
	return profile.is_level_complete(CONTENT.ZONES[index / 6], index % 6 + 1)

func _target() -> Color:
	level = _level()
	solved = _solved(level) if review_solved < 0 else review_solved == 1
	var zone := int(level.substr(1, 1)) - 1 if level.length() >= 2 else -1
	if zone < 0 or zone >= AMBIENT.size():
		return Color.WHITE
	var pair: Array = review_ambient if zone == 2 and review_ambient.size() == 2 else AMBIENT[zone]
	var colour: Color = pair[1 if solved else 0]
	return colour * INDOOR if indoors else colour

## Tells the shader which levels lie under fog, so that no cloud shadow moves over it.
func _show_fog() -> void:
	var fog: Node = world.get("map_provider")
	if not is_instance_valid(fog) or fog.field == null or fog.levels == _fog_levels:
		return
	_fog_levels = fog.levels
	_material.set_shader_parameter("fog_owners", fog.field)
	_material.set_shader_parameter("fog_extent", fog.EXTENT)
	_material.set_shader_parameter("fog_top", fog.TOP)
	_material.set_shader_parameter("fog_owner_step", float(fog.OWNER_STEP))
	_material.set_shader_parameter("fog_levels", _fog_levels)
	_material.set_shader_parameter("fog_known", true)

func _process(delta: float) -> void:
	if not is_instance_valid(world):
		return
	var start := Time.get_ticks_usec()
	# Reduced Effects turns the light pass off; it costs a phone a few frames a second.
	visible = enabled and not _reduced()
	if not visible:
		return
	_look_at_changed()
	var was_indoors := indoors
	indoors = _indoors()
	if indoors != was_indoors:
		_indoor_clock = INDOOR_BLEND
	_indoor_clock = maxf(0.0, _indoor_clock - delta)
	var target := _target()
	var reduced := _reduced()
	var outdoors_lit := not indoors and not reduced and level.substr(0, 2) in CLOUD_ZONES
	if outdoors_lit and not get_tree().paused:
		_cloud_clock += delta
	_material.set_shader_parameter("cloud_strength", CLOUD if outdoors_lit else 0.0)
	_show_fog()
	_material.set_shader_parameter("cloud_shift", CLOUD_DRIFT * _cloud_clock)
	if reduced:
		ambient = target
	else:
		var step := delta / (INDOOR_BLEND if _indoor_clock > 0.0 else BLEND)
		ambient = Color(
			move_toward(ambient.r, target.r, step),
			move_toward(ambient.g, target.g, step),
			move_toward(ambient.b, target.b, step)
		)
	var view := get_viewport().get_canvas_transform().affine_inverse() * get_viewport_rect()
	if view != _view:
		_view = view
		queue_redraw()
	_choose_lights(view)
	_material.set_shader_parameter("ambient", Vector3(ambient.r, ambient.g, ambient.b))
	var places := PackedVector4Array()
	var tints := PackedVector3Array()
	for i in MAX_LIGHTS:
		if i < shown.size():
			var light: Dictionary = shown[i]
			places.append(Vector4(light.at.x, light.at.y, light.radius, light.strength))
			tints.append(Vector3(light.colour.r, light.colour.g, light.colour.b))
		else:
			places.append(Vector4.ZERO)
			tints.append(Vector3.ONE)
	_material.set_shader_parameter("place", places)
	_material.set_shader_parameter("tint", tints)
	last_update_usec = Time.get_ticks_usec() - start

## The lights that are on and reach the view, nearest the view's centre first, at most six.
func _choose_lights(view: Rect2) -> void:
	var centre := view.get_center()
	var found: Array = []
	# Each field is read once, and the list is rebuilt only when a light's node has gone, not every frame. The lights
	# that stay keep their order.
	var lost := false
	for source: Dictionary in _sources:
		var node: Variant = source.node
		if not is_instance_valid(node):
			lost = true
			continue
		# The cheap on-screen test first. is_visible_in_tree walks every parent and on.call reads level state; both
		# only read, and most lights are off screen.
		var at: Vector2 = node.global_position + source.offset
		var radius: float = source.radius
		if not view.grow_individual(radius, radius * 0.5, radius, radius * 0.5).has_point(at):
			continue
		if not node.is_visible_in_tree():
			continue
		var strength: float = clampf(source.on.call(), 0.0, 1.0)
		if strength <= 0.0:
			continue
		var colour: Color = source.tint.call() if source.tint.is_valid() else source.colour
		found.append(
			{
				"at": at,
				"radius": source.radius,
				"colour": colour,
				"strength": strength,
				"gap": at.distance_squared_to(centre)
			}
		)
	if lost:
		_sources = _sources.filter(func(source: Dictionary) -> bool: return is_instance_valid(source.node))
	found.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.gap < b.gap)
	shown = found.slice(0, MAX_LIGHTS)

func _draw() -> void:
	draw_rect(_view.grow(4), Color.WHITE)
