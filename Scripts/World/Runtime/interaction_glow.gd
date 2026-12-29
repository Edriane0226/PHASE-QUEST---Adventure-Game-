class_name InteractionGlow
extends Node2D
## The object the explorer can use now glows, and the HUD writes what a tap on it will do above it. A level names only
## the place of an action (a bare Marker2D). This node finds the picture that stands there, among the props that
## cover_fade.gd already keeps near the explorer, and draws a glow round it in the same sorting place, so whoever stands
## in front of the object also stands in front of its glow. A place with no picture gets a ring on the ground. A level
## can name the object itself: marker.set_meta("glow_on", node), a node with "visuals". Presentation only. With Reduced
## Effects the glow does not breathe.

const COVER := preload("res://Scripts/World/Runtime/cover_fade.gd")
const SHADER := preload("res://assets/shaders/world/interaction_glow.gdshader")

## An object further than this from the place, in world units, is not the one meant. One with the action's name may be
## a little further.
const REACH := 46.0
const NAMED_REACH := 64.0

## A picture bigger than this is ground or a building, not a thing to use.
const LARGEST := Vector2(190, 190)

## Never the thing meant, however near: lights, plants, pieces of buildings and those who walk along.
const BYSTANDERS := [
	"lamp", "grass", "bush", "tree", "pine", "flower", "reeds", "rock", "snow", "cluster", "scenery_", "trail",
	"roof", "wall", "pip"
]

## The way out of a level has no object of its own, so only one of these can stand for it.
const WAYS_OUT := ["gate", "door", "carrier", "boat", "lift", "bridge"]

## Puzzle pieces in this group show what the player changed, so the thought bubble and the guide arrow stay off them.
## Each is a node with "visuals".
const KEEP_CLEAR := &"keep_clear"

## A piece whose water or steam moves names its still part: a Rect2 from its foot. Words and bubbles keep to that.
const BOX := &"clear_box"
const RING := 3.0

## The words stand no higher than this above the place, however tall the object (a hoist, a windmill). A piece that
## names its still part (BOX) has them over that part instead.
const HIGHEST := 84.0
const BREATH := 1.6 # seconds from bright to bright
const GOLD := Color(1.0, 0.85, 0.36)
const GREY := Color(0.80, 0.86, 0.90)
var world: Node2D
var hud: Control
var target: Node2D
var identity := ""
var enabled := true

## The object found, or null for a bare place.
var prop: Node2D
var _items: Array = [] # {"rid","material","key"} for each picture of the object
var _tops: Dictionary = {} # [texture, region] -> the solid part of that picture
var _clock := 0.0
var _parent: Node2D

## What the place named as its object when it was offered: a level may name another one later.
var _named: Variant = null

## Connects this object to the parts of the game it works with. Call it once, before use.
func bind(host: Node2D, view: Control) -> void:
	world = host
	hud = view
	name = "InteractionGlow"
	z_index = -40
	z_as_relative = false
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	# After the camera and the props have moved.
	process_priority = 100

## The place and the state of the action offered now. An empty id takes the glow away.
func offer(id: String, at: Node2D, can_use: bool) -> void:
	if id.is_empty() or not is_instance_valid(at):
		if identity.is_empty():
			return
		identity = ""
		target = null
		prop = null
		_clear()
		queue_redraw()
		return
	enabled = can_use
	var named: Variant = at.get_meta("glow_on") if at.has_meta("glow_on") else null
	if id == identity and at == target and named == _named:
		return
	_named = named
	identity = id
	target = at
	_clock = 0.0
	prop = find(at)
	_clear()
	queue_redraw()
	follow()

func _reduced() -> bool:
	return world.get_node("/root/PlayerSave").data.get("extras", {}).get("level1_reduced_effects", false)

func _process(delta: float) -> void:
	if identity.is_empty():
		return
	if not is_instance_valid(target) or not target.is_inside_tree():
		offer("", null, false)
		return
	_clock += delta
	follow()

## Every picture of an object, as cover_fade.gd lists them, and its animated people.
static func pictures(visuals: Node2D) -> Array:
	var found: Array = COVER._drawables(visuals)
	for node in visuals.find_children("*", "AnimatedSprite2D", true, false):
		var body: AnimatedSprite2D = node
		if not body.is_visible_in_tree() or body.sprite_frames == null:
			continue
		var texture := body.sprite_frames.get_frame_texture(body.animation, body.frame)
		if texture == null:
			continue
		var extent := texture.get_size()
		var box := Rect2(body.offset - (extent * .5 if body.centered else Vector2.ZERO), extent)
		if texture is AtlasTexture and texture.margin == Rect2():
			found.append([texture.atlas, texture.region, box, body.global_transform])
		else:
			found.append([texture, Rect2(Vector2.ZERO, extent), box, body.global_transform])
	return found

## The object whose foot is nearest to the place. One that carries the action's own name ("Orchard_trough" for "trough")
## comes before any other.
func find(at: Node2D) -> Node2D:
	var named: Variant = at.get_meta("glow_on") if at.has_meta("glow_on") else null
	if is_instance_valid(named) and named.is_inside_tree() and named.is_visible_in_tree():
		return named
	var meant := identity.get_slice(":", identity.get_slice_count(":") - 1).to_lower()
	var leaving := meant == "exit" or meant.ends_with(".forward") or meant.ends_with(".return")
	var best: Node2D = null
	var best_named := false
	var nearest := INF
	for item in _nearby():
		if not is_instance_valid(item):
			continue
		var other: Node2D = item
		var foot: Vector2 = other.visuals.global_position
		var away := foot.distance_to(at.global_position)
		if away >= NAMED_REACH:
			continue
		var called := str(other.name).to_lower()
		var is_named := not meant.is_empty() and called.contains(meant)
		if leaving:
			if not WAYS_OUT.any(func(word: String) -> bool: return called.contains(word)):
				continue
			is_named = true
		if not is_named and (
			best_named or away >= REACH or BYSTANDERS.any(func(word: String) -> bool: return called.contains(word))
		):
			continue
		if (away >= nearest and is_named == best_named) or not other.is_visible_in_tree():
			continue
		var box := bounds(pictures(other.visuals))
		if not box.has_area() or box.size.x > LARGEST.x or box.size.y > LARGEST.y:
			continue
		best = other
		nearest = away
		best_named = is_named
	return best

## The props near the explorer. A run without a screen has no cover_fade.gd, so there they are looked up on the spot.
func _nearby() -> Array:
	var cover: Node = world.get_node_or_null("CoverFade")
	if cover != null:
		return cover._near
	var found: Array = []
	var stack: Array = [world.get_node_or_null("GroundSort")]
	while not stack.is_empty():
		var node: Node = stack.pop_back()
		if node == null or node == world.player:
			continue
		if node is Node2D and node.get("visuals") is Node2D:
			found.append(node)
		else:
			stack.append_array(node.get_children())
	return found

## The solid part of the pictures, in world units.
func bounds(drawn: Array) -> Rect2:
	var whole := Rect2()
	for item: Array in drawn:
		var box: Rect2 = Transform2D(item[3]) * _solid(item)
		if box.has_area():
			whole = box if not whole.has_area() else whole.merge(box)
	return whole

## Where the puzzle pieces that nothing may cover stand, in world units.
func kept_clear() -> Array[Rect2]:
	var found: Array[Rect2] = []
	for piece: Node2D in get_tree().get_nodes_in_group(KEEP_CLEAR):
		if not piece.is_visible_in_tree():
			continue
		var box := _still_box(piece)
		if not box.has_area():
			box = bounds(pictures(piece.visuals))
		if box.has_area():
			found.append(box)
	return found

func _still_box(piece: Node2D) -> Rect2:
	return piece.visuals.global_transform * Rect2(piece.get_meta(BOX)) if piece.has_meta(BOX) else Rect2()

func _solid(item: Array) -> Rect2:
	var key := [item[0], item[1]]
	if not _tops.has(key):
		var region: Rect2 = item[1]
		var used := Rect2(Vector2.ZERO, region.size)
		var cover: Node = world.get_node_or_null("CoverFade")
		# Read from the file, not back from the graphics card, which froze a phone (picture_pixels.gd).
		var image: Image = cover.pixels.of(item[0]) if cover != null else null
		# A run without a screen has no picture data: the whole cell counts then.
		if image != null and not image.is_empty() and not image.is_invisible():
			used = Rect2(image.get_region(Rect2i(region)).get_used_rect())
		_tops[key] = used
	var solid: Rect2 = _tops[key]
	var local: Rect2 = item[2]
	var scale_by: Vector2 = local.size / Rect2(item[1]).size
	return Rect2(local.position + solid.position * scale_by, solid.size * scale_by)

## Draws the glow for the frame the object shows now, and tells the HUD where the words belong.
func follow() -> void:
	if identity.is_empty():
		return
	if prop != null and (not is_instance_valid(prop) or not prop.is_visible_in_tree()):
		prop = find(target)
		_clear()
		queue_redraw()
	var drawn: Array = pictures(prop.visuals) if prop != null else []
	var strength := 1.0
	if not _reduced():
		strength = 0.72 + 0.28 * cos(_clock * TAU / BREATH)
	if prop != null and _parent != prop.visuals:
		_clear()
		_parent = prop.visuals
	while _items.size() < drawn.size():
		_items.append(_make())
	for i in _items.size():
		var slot: Dictionary = _items[i]
		if i >= drawn.size():
			if not slot.key.is_empty():
				RenderingServer.canvas_item_clear(slot.rid)
				slot.key = []
			continue
		_paint(slot, drawn[i])
		slot.material.set_shader_parameter("strength", strength)
		slot.material.set_shader_parameter("glow", GOLD if enabled else GREY)
	if prop == null:
		modulate = Color(GOLD if enabled else GREY, strength)
	var box := _still_box(prop) if prop != null else Rect2()
	if not box.has_area():
		box = bounds(drawn)
	if not box.has_area():
		box = Rect2(target.global_position - Vector2(12, 8), Vector2(24, 16))
	var top := box.position.y if prop != null and prop.has_meta(BOX) else maxf(
		box.position.y,
		target.global_position.y - HIGHEST
	)
	if top < box.end.y:
		box = Rect2(box.position.x, top, box.size.x, box.end.y - top)
	if is_instance_valid(hud):
		hud.point_at(world.get_viewport().get_canvas_transform() * box)

func _make() -> Dictionary:
	var material := ShaderMaterial.new()
	material.shader = SHADER
	var rid := RenderingServer.canvas_item_create()
	RenderingServer.canvas_item_set_parent(rid, _parent.get_canvas_item())
	RenderingServer.canvas_item_set_material(rid, material.get_rid())
	RenderingServer.canvas_item_set_default_texture_filter(rid, RenderingServer.CANVAS_ITEM_TEXTURE_FILTER_NEAREST)
	return {"rid": rid, "material": material, "key": []}

func _paint(slot: Dictionary, item: Array) -> void:
	var texture: Texture2D = item[0]
	var region: Rect2 = item[1]
	var local: Rect2 = item[2]
	var place: Transform2D = _parent.global_transform.affine_inverse() * Transform2D(item[3])
	var key := [texture, region, local, place]
	if slot.key == key:
		return
	slot.key = key
	var ratio: Vector2 = region.size / local.size # texture pixels in one unit of the picture
	var unit := ratio / Transform2D(item[3]).get_scale().abs() # and in one world unit
	var extent := texture.get_size()
	var from := region.position / extent
	var to := region.end / extent
	slot.material.set_shader_parameter("cell", Vector4(from.x, from.y, to.x, to.y))
	slot.material.set_shader_parameter("unit", unit / extent)
	RenderingServer.canvas_item_clear(slot.rid)
	RenderingServer.canvas_item_set_transform(slot.rid, place)
	var grow := unit * RING
	RenderingServer.canvas_item_add_texture_rect_region(slot.rid,
		Rect2(local.position - grow / ratio, local.size + grow * 2 / ratio), texture.get_rid(),
		Rect2(region.position - grow, region.size + grow * 2), Color.WHITE, false, false)

func _clear() -> void:
	for slot in _items:
		RenderingServer.free_rid(slot.rid)
	_items.clear()
	_parent = null

## A place with no picture: a ring on the ground, in the 2:1 view and in whole pixels.
func _draw() -> void:
	if identity.is_empty() or prop != null or not is_instance_valid(target):
		return
	var middle := target.global_position.round()
	for k in 3:
		var half := 16 + k
		var last := Vector2.INF
		for step in 96:
			var p := (middle + Vector2(cos(step * TAU / 96) * half, sin(step * TAU / 96) * half * .5)).round()
			if p == last:
				continue
			last = p
			draw_rect(Rect2(p, Vector2.ONE), Color(1, 1, 1, [1.0, .5, .22][k]))

func _exit_tree() -> void:
	_clear()
