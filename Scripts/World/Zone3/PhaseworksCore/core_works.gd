class_name CoreWorks
extends Node
## Z3L6 Phaseworks Core: the Core's ground and its things. Blockers (layer 8): the Core's plinth, its cradle, the
## cartridge's cold stand, Finn and the hall's walls. Nothing is raised. The hall round it all is core_hall.gd. Drawn
## here: the Core, its sun lamp and its water wheel with the cradle in the middle (one place, sorted lamp and wheel in
## front of the drum), the frost cartridge on its stand, the stand, the cable from the cabinet by C0 to the Core (lit a part at a time,
## from the Core outward), Finn himself, the words, the air dimming (unused), the tour's caption with its heat arrow,
## and the rain cloud over the Skybridge in the ending tour. It shows what phaseworks_core_world.gd gives it and decides
## nothing.

const ANCHOR = preload("res://Scripts/World/Runtime/grounded_visual.gd")
const PROP = preload("res://Scripts/World/Art/sheet_prop.gd")
const CAST = preload("res://Actors/Characters/CastActor.tscn")
const LAYOUT = preload("res://Scripts/World/Zone3/PhaseworksCore/core_layout.gd")
const GLOW = preload("res://Scripts/World/Runtime/interaction_glow.gd")
const HALL = preload("res://Scripts/World/Zone3/PhaseworksCore/core_hall.gd")

const ART := "res://assets/pixel_v1/zone_3/"
const PATH := "Core:"

## What the explorer works on: labels and bubbles keep off it (interaction_glow.gd). From the pivot.
const WHEEL_BOX := Rect2(-38, -49, 76, 76)
const CARTRIDGE_BOX := Rect2(-10, -40, 20, 44)

## The wheel shows the finished rounds: four of its twelve lights and a third of its tank for each.
const ROUNDS := 3

## "back" sorts a picture against the explorer without moving it: the lamp and the wheel just in front of the drum.
const LAMP_BACK := -0.5

## The sun lamp sheet is pivoted at the Core's cap (build_zone3_bigcore.lua, 88 up), so it stands that high on the Core.
const LAMP_UP := 88.0
const CRADLE_BACK := -1.0
const CARTRIDGE_WORDS := {"liquid": "Cartridge: water", "frozen": "Cartridge: ice"}

## The tour caption's arrow and colour: heat in gold and up, heat out blue and down (the colours of the wheel's
## buttons).
const PIXEL = preload("res://Scripts/UI/Theme/pixel_ui.gd")

## The caption's heat sign is the drawn heat arrow (pz_arrow, the sorter's), gold up for heat in and blue down for heat
## out, at the HUD's pixel size (2 art pixels to a screen pixel at 720 high).
const HEAT_ARROWS := {"in": "in_u", "out": "out_d"}
const ARROW_SCALE := 2
const ARROW_GAP := 10.0
const HEAT_COLOURS := {"in": Color("ffdf9a"), "out": Color("a9d4ff"), "": Color(1, 0.97, 0.88)}
const CRADLE_WORDS := {"locked": "Cartridge: ice"}
var world: Node2D
var chunk: Node2D
var model: RefCounted
var region := ""

## What is shown now, read by the checks.
var shown: Dictionary = {}
var art: Dictionary = {}
var labels: Dictionary = {}
var anchors: Dictionary = {}
var cables: Array = []
var still := false
var ground := 180.0
var finn: Node2D
var hall: Node
var dim: ColorRect
var rain: Node2D
var _added_blockers: Array = []
var _anchors: Array[Node2D] = []
var _bodies: Array[StaticBody2D] = []
var _layer: CanvasLayer
var caption: Label
var arrow: TextureRect
var _shown_lands: Array[String] = []
var _hidden_finns: Array = []

func install(host: Node2D, owner_chunk: Node2D) -> bool:
	world = host
	chunk = owner_chunk
	region = chunk.subregion_id
	model = world.geometry.region_models[region]
	var at: Dictionary = LAYOUT.PLACES
	ground = float(model.height_record(LAYOUT.CORE).get("height", 180.0))
	var things := _body("things")
	_wall_shape(things, LAYOUT.plinth_poly(), "plinth")
	_wall_shape(things, LAYOUT.cradle_poly(), "cradle")
	_wall_shape(things, LAYOUT.stand_poly(), "stand")
	_wall_shape(things, LAYOUT.box(at.finn, -4, 4, -4, 4), "finn")
	var walls := LAYOUT.hall_walls()
	for i in walls.size():
		_wall_shape(things, walls[i], "hall_%d" % i)
	things.collision_layer = 8
	art.core = PROP.attach(world.prop_art, _anchor("core", at.core, ground), ART + "core_drum", "dark")
	art.lamp = PROP.attach(
		world.prop_art,
		_anchor("lamp", at.core, ground + LAMP_UP, 0, LAMP_BACK),
		ART + "core_lamp",
		"dark"
	)
	art.cradle = PROP.attach(
		world.prop_art,
		_anchor("cradle", at.core, ground, 0, CRADLE_BACK),
		ART + "core_wheel",
		"round0"
	)
	_keep_clear("cradle", WHEEL_BOX)
	var stand_height := _height(at.stand)
	art.stand = PROP.attach(world.prop_art, _anchor("stand", at.stand, stand_height), ART + "cold_stand", "holding")
	art.cartridge = PROP.attach(
		world.prop_art,
		_anchor("cartridge", at.stand, stand_height + LAYOUT.STAND_TALL, 0, -0.5),
		ART + "ice_cartridge",
		"liquid"
	)
	_keep_clear("cartridge", CARTRIDGE_BOX)
	var k := 0
	# The cable starts in the cabinet's side and runs round it. The plug stands in front of the cabinet's wall.
	var foot := _height(LAYOUT.CABINET + Vector2(0, 30))
	cables.append(
		PROP.attach(
			world.prop_art,
			_anchor("cable_plug", LAYOUT.CABINET + Vector2(0, 1), foot + 1),
			ART + "core_cord_plug",
			"dark"
		)
	)
	cables.append(
		PROP.attach(world.prop_art, _anchor("cable_lead", LAYOUT.CABINET, foot, -1), ART + "core_cord_lead", "dark")
	)
	for piece: Dictionary in LAYOUT.cable_pieces(_height):
		var id := "cable_%d" % k
		cables.append(
			PROP.attach(world.prop_art, _anchor(id, piece.at, piece.height, -1, 40), ART + "core_cord", "dark")
		)
		k += 1
	var place := _anchor("finn", at.finn, _height(at.finn))
	finn = CAST.instantiate()
	finn.cast_id = "finn"
	finn.facing = "south_west"
	place.visuals.add_child(finn)
	# Words: over the cartridge (to the left, clear of the wheel), over the wheel and over the lamp.
	var over_stand := _anchor("cartridge_words", at.stand, stand_height + 60, 3)
	labels.cartridge = _label(over_stand.visuals, Vector2(-18, -8))
	var by_cradle := _anchor("cradle_words", at.core, ground + 60, 3)
	labels.cradle = _label(by_cradle.visuals, Vector2(0, -8))
	var over_lamp := _anchor("lamp_words", at.core, ground + 128, 3)
	labels.lamp = _label(over_lamp.visuals, Vector2(0, -8))
	hall = HALL.new()
	add_child(hall)
	hall.install(self)
	# The air dimming in the wrong try: a thin dark veil over the screen.
	_layer = CanvasLayer.new()
	_layer.name = "CoreDim"
	_layer.layer = 4
	add_child(_layer)
	dim = ColorRect.new()
	dim.color = Color(0.08, 0.1, 0.12, 0.0)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_layer.add_child(dim)
	# The tour's words: the HUD and the explorer's bubble are off screen while the camera crosses the lands.
	caption = Label.new()
	caption.name = "TourCaption"
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	caption.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	caption.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	caption.offset_left = -420
	caption.offset_right = 420
	caption.offset_top = -132
	caption.offset_bottom = -72
	caption.add_theme_font_size_override("font_size", 26)
	caption.add_theme_color_override("font_color", Color(1, 0.97, 0.88))
	caption.add_theme_color_override("font_outline_color", Color(0.1, 0.09, 0.08))
	caption.add_theme_constant_override("outline_size", 8)
	caption.hide()
	_layer.add_child(caption)
	arrow = TextureRect.new()
	arrow.name = "TourHeatArrow"
	arrow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	arrow.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	arrow.stretch_mode = TextureRect.STRETCH_SCALE
	arrow.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	arrow.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	arrow.hide()
	_layer.add_child(arrow)
	return true

## The tour's caption at the bottom of the screen, with its heat arrow (heat "in", "out" or none); empty hides it.
func show_caption(line: String, heat := "") -> void:
	if not is_instance_valid(caption):
		return
	caption.text = line
	caption.add_theme_color_override("font_color", HEAT_COLOURS.get(heat, HEAT_COLOURS[""]))
	caption.visible = not line.is_empty()
	_show_arrow(line, heat)

## The heat arrow just left of the caption's words, centred on the caption's box; hidden with no heat or no sheet.
func _show_arrow(line: String, heat: String) -> void:
	if not is_instance_valid(arrow):
		return
	var sheet := PIXEL.sheet("pz_arrow")
	arrow.visible = not line.is_empty() and HEAT_ARROWS.has(heat) and sheet.texture != null
	if not arrow.visible:
		return
	var frame := AtlasTexture.new()
	frame.atlas = sheet.texture
	frame.region = PIXEL.region("pz_arrow", HEAT_ARROWS[heat])
	arrow.texture = frame
	var side: Vector2 = sheet.cell * ARROW_SCALE
	var font: Font = caption.get_theme_font("font")
	var words: float = minf(
		caption.offset_right - caption.offset_left,
		font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, caption.get_theme_font_size("font_size")).x
	)
	var right := roundf(-words / 2.0 - ARROW_GAP)
	var middle := (caption.offset_top + caption.offset_bottom) / 2.0
	arrow.offset_left = right - side.x
	arrow.offset_right = right
	arrow.offset_top = roundf(middle - side.y / 2.0)
	arrow.offset_bottom = arrow.offset_top + side.y

## A far land's district is drawn only near the explorer; the tour shows the one at a stop while the camera is there.
func show_land(at: Vector2) -> void:
	var bounds: Variant = world.get("district_bounds")
	if not bounds is Dictionary:
		return
	for id: String in bounds:
		if not (bounds[id] as Rect2).grow(300.0).has_point(at):
			continue
		var other: Node2D = world.chunks.get(id + ".shell")
		if other == null or other.visible or not bool(other.get("_shown")):
			continue
		other.visible = true
		_shown_lands.append(id)
		# Finn is here at the Core now, not where he was in that land's own story.
		for node in other.find_children("*", "", true, false):
			if node is CanvasItem and str(node.get("cast_id")) == "finn" and (node as CanvasItem).visible:
				(node as CanvasItem).hide()
				_hidden_finns.append(node)

## After the tour: the far lands go back to how the explorer's place leaves them.
func hide_lands() -> void:
	var nearby: Variant = world.get("nearby_districts")
	for id: String in _shown_lands:
		var other: Node2D = world.chunks.get(id + ".shell")
		if other != null and other.has_method("set_nearby"):
			other.set_nearby(bool(nearby.get(id, false)) if nearby is Dictionary else false)
	_shown_lands.clear()
	for node in _hidden_finns:
		if is_instance_valid(node):
			(node as CanvasItem).show()
	_hidden_finns.clear()

func _height(at: Vector2) -> float:
	return float(model.height_record(at).get("height", ground))

# ---------------------------------------------------------------- ground

func _body(id: String) -> StaticBody2D:
	var body := StaticBody2D.new()
	body.name = "Core_" + id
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

# ---------------------------------------------------------------- art

func _keep_clear(id: String, box: Rect2) -> void:
	anchors[id].set_meta(GLOW.BOX, box)
	anchors[id].add_to_group(GLOW.KEEP_CLEAR)

## An anchor at a place and height. "back" moves it up the screen and lowers its elevation as much: the picture stays,
## and it sorts behind whatever stands in front of it.
func _anchor(id: String, at: Vector2, height: float, layer := 0, back := 0.0, parent_chunk: Node2D = null) -> Node2D:
	var anchor: Node2D = ANCHOR.new()
	anchor.name = "Core_" + id
	anchor.position = at - Vector2(0, back)
	anchor.elevation = height - back
	anchor.z_index = layer
	anchor.set_meta("back", back)
	world.district_art_parent(parent_chunk if parent_chunk != null else chunk).add_child(anchor)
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

## view: core ("dark", "running"); lamp ("dark", "lit"); cradle ("empty", "locked"); cartridge ("liquid", "frozen", or ""
## when not on its stand);
## cartridge_words ("liquid", "frozen", or ""); cable ("dark", "lit"); cable_part (0 to 1: that part of the cable is lit,
## from the Core outward, whatever cable says; the wheel round an empty cradle shows the same part); finn ("waiting", "gone"); dim (0 to 1); instant.
func present(view: Dictionary) -> void:
	shown = view.duplicate()
	var instant: bool = view.get("instant", false) or still
	_show(art.core, str(view.get("core", "dark")), instant)
	hall.show_running(view.get("core", "dark") == "running", instant)
	_show(art.lamp, str(view.get("lamp", "dark")), instant)
	var cradle := str(view.get("cradle", "empty"))
	_show(
		art.cradle,
		"locked" if cradle == "locked" else "round%d" % roundi(
			clampf(float(view.get("cable_part", 0.0)), 0.0, 1.0) * ROUNDS
		),
		instant
	)
	var cartridge := str(view.get("cartridge", "liquid"))
	art.cartridge.visible = not cartridge.is_empty()
	if not cartridge.is_empty():
		_show(art.cartridge, cartridge, instant)
	_show(art.stand, "empty" if cartridge.is_empty() else "holding", instant)
	# The pieces run from C0 up to the Core: the last ones are nearest the Core.
	var lit := cables.size() - roundi(cables.size() * clampf(float(view.get("cable_part", 0.0)), 0.0, 1.0))
	for k in cables.size():
		_show(cables[k], "lit" if k >= lit else str(view.get("cable", "dark")), instant)
	labels.cartridge.text = CARTRIDGE_WORDS.get(
		str(view.get("cartridge_words", "")),
		""
	) if not cartridge.is_empty() else ""
	labels.cradle.text = CRADLE_WORDS.get(cradle, "")
	labels.lamp.text = "Sun lamp: lit" if view.get("lamp", "dark") == "lit" else "Sun lamp: dark"
	if is_instance_valid(finn):
		finn.visible = view.get("finn", "waiting") != "gone"
	if is_instance_valid(dim):
		dim.color.a = clampf(float(view.get("dim", 0.0)), 0.0, 1.0) * LAYOUT.DIM_ALPHA

func _show(prop: Node2D, state: String, instant: bool) -> void:
	prop.set_state(state)
	if instant and prop.is_inside_tree():
		prop.follow(true)

## The rain cloud over the Skybridge, for the ending tour; it stays once shown (the circle runs on its own).
func show_rain(at: Vector2) -> void:
	if is_instance_valid(rain):
		return
	var other: Node2D = world.chunks.get("Z2L6.shell") if world.get("chunks") is Dictionary else null
	if other == null:
		return
	var height := float(world.raised_surface(at).get("height", 0.0)) if world.has_method("raised_surface") else 0.0
	var anchor := _anchor("rain", at + Vector2(40, -10), height, 2, 0.0, other)
	rain = PROP.attach(world.prop_art, anchor, ART + "circle_rain", "idle")

## Nothing here is painted ground, so the terrain bake has nothing of this level's to draw in more than one way.
func bake_views() -> Array:
	return [{"instant": true}]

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
