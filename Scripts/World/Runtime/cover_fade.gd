class_name CoverFade
extends Node2D
## Lets the player see themselves behind tall ground and props.
## Terrain is drawn as flat pages under every actor, so ground in front of the player never covers them.
## This node paints only the higher cells in front of the player again, over the player, at COVER opacity.
## Props that are sorted in front of the player and overlap them fade to COVER opacity.
## Presentation only: it never changes support, collision or sorting.

const GRID = preload("res://Scripts/World/Terrain/terrain_relief.gd")
const SURFACE = preload("res://Scripts/World/Terrain/cube_surface.gd")
const PIXELS = preload("res://Scripts/World/Art/picture_pixels.gd")

## Opacity of whatever covers the player.
const COVER := 0.35

## Opacity change per second while fading in or out.
const FADE_SPEED := 4.0

## Ground this much higher than the player's floor counts as covering.
const RISE := 4

## Extra pixels painted around the player, so small moves need no new paint.
const MARGIN := 24

## Props further away than this, in ground units, are not checked.
const PROP_REACH := 220.0
const RESCAN_SECONDS := 3.0

## A puzzle piece with this meta stays solid in front of the player: what it shows is the answer to what they did, and
## it is low enough to leave their head clear (the plants of Z2L3).
const SOLID := &"stays_solid"
var world: Node2D
var surface: RefCounted
var _overlay: Sprite2D
var _painted := Rect2i()
var _painted_key := ""
var _repaint_clock := 0.0
var _painted_generation := -1
var _has_cover := false
var _props: Array = []
var _faded: Dictionary = {}
var _scan_clock := RESCAN_SECONDS
var _scan_due := false

## Thousands of props sit in the sorted ground and walking all of them each frame cost milliseconds on a phone. The
## props within PROP_REACH+NEAR_MARGIN are listed again every NEAR_SECONDS, or sooner when the player has moved
## NEAR_MARGIN/2, and each frame checks only those. A prop would have to move faster than NEAR_MARGIN/2/NEAR_SECONDS
## (240 units a second) to be missed for a moment.
const NEAR_MARGIN := 120.0
const NEAR_SECONDS := 0.25
var _near: Array = []
var _near_clock := INF
var _near_at := Vector2.INF

## The pictures of a prop that has just come near are read before the explorer reaches it (picture_pixels.gd).
var _prepared: Dictionary = {} # instance ids of the props near now

var pixels := PIXELS.new()

## Connects this object to the parts of the game it works with. Call it once, before use.
func bind(host: Node2D, ground_surface: RefCounted) -> void:
	world = host
	surface = ground_surface
	z_index = 50
	z_as_relative = false
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_overlay = Sprite2D.new()
	_overlay.name = "TerrainCover"
	_overlay.centered = false
	_overlay.region_enabled = true
	_overlay.modulate.a = 0.0
	add_child(_overlay)
	_scan_props()
	# Props are only collected under GroundSort, so only a node added there calls for a new scan. Other new nodes (ground
	# pages, effects, labels) are ignored, because a scan walks the whole sorted ground.
	get_tree().node_added.connect(func(node: Node):
		var sort: Node = world.get_node_or_null("GroundSort") if is_instance_valid(world) else null
		if sort == null or sort.is_ancestor_of(node): _scan_due = true)

## Screen rectangle of the player's drawn body, in world drawing units.
func player_rect() -> Rect2:
	var player: Node2D = world.player
	var sprite: AnimatedSprite2D = player.get_node_or_null("AnimatedSprite2D")
	if sprite == null or sprite.sprite_frames == null:
		return Rect2(player.global_position + Vector2(-12, -48), Vector2(24, 48))
	var texture := sprite.sprite_frames.get_frame_texture(sprite.animation, sprite.frame)
	var size := (texture.get_size() if texture else Vector2(32, 48)) * sprite.global_scale.abs()
	var centre := sprite.global_position + sprite.offset * sprite.global_scale
	var rect := Rect2(centre - size * .5, size) if sprite.centered else Rect2(centre, size)
	# Transparent margins of the frame are not body. Trim a quarter of the width and a little of the top.
	return Rect2(
		rect.position + Vector2(rect.size.x * .25, rect.size.y * .1),
		Vector2(rect.size.x * .5, rect.size.y * .9)
	)

func _process(delta: float) -> void:
	if not is_instance_valid(world) or not is_instance_valid(world.player) or not world.player.is_inside_tree():
		return
	var body := player_rect()
	_update_terrain(body, delta)
	_scan_clock += delta
	if _scan_due and _scan_clock >= RESCAN_SECONDS:
		_scan_clock = 0.0
		_scan_props()
	_update_props(body, delta)

# ---------------------------------------------------------------- terrain

func _update_terrain(body: Rect2, delta: float) -> void:
	var player: Node2D = world.player
	var ground: Vector2 = player.global_position
	var cell := GRID.cell_at(ground)
	var floor := int(roundf(player._floor_height))
	var key := "%d:%d" % [cell.x + cell.y, floor]
	_repaint_clock += delta
	var inside := Rect2(_painted).encloses(body)
	# The paint was made again every half second, a new image and texture each time, though it changes only when what
	# it reads changes: the cell row and floor (key), the painted rectangle, or the ground surface (cube_surface.gd
	# generation). A surface without that count keeps the half-second clock.
	var generation: Variant = surface.get("generation") if surface != null else null
	var stale: bool = _repaint_clock > 0.5 if generation == null else generation != _painted_generation
	if surface != null and (key != _painted_key or not inside or stale):
		_repaint_clock = 0.0
		_paint(body, cell.x + cell.y, floor)
		_painted_key = key
		_painted_generation = generation if generation != null else -1
	# Show only the part of the paint over the player.
	var shown := Rect2i(body.position.floor(), body.size.ceil()).intersection(_painted)
	_overlay.position = Vector2(shown.position)
	_overlay.region_rect = Rect2(Vector2(shown.position - _painted.position), Vector2(shown.size))
	var target := COVER if _has_cover and not world.dead else 0.0
	_overlay.modulate.a = move_toward(_overlay.modulate.a, target, FADE_SPEED * delta)
	_overlay.visible = _overlay.modulate.a > 0.0 and shown.size.x > 0 and shown.size.y > 0

## Paints the cells in front of the player that rise above their floor.
func _paint(body: Rect2, row: int, floor: int) -> void:
	var rect := Rect2i(body.position.floor(), body.size.ceil()).grow(MARGIN)
	var image := Image.create(rect.size.x, rect.size.y, false, Image.FORMAT_RGBA8)
	var job := {"rect": rect, "image": image, "water": PackedInt32Array()}
	surface._prepare_roads()
	var any := false
	var last := floori((rect.end.y + SURFACE.REACH + 10) / 10.0)
	for s in range(row + 1, last + 1):
		for d in range(floori((rect.position.x - 20) / 20.0), ceili((rect.end.x + 20) / 20.0) + 1):
			if posmod(d + s, 2) != 0:
				continue
			var cell := Vector2i((s + d) >> 1, (s - d) >> 1)
			var data: Dictionary = surface.info(cell)
			if data.k == SURFACE.EMPTY or _top(data) <= floor + RISE:
				continue
			var at := Vector2i(GRID.center(cell))
			# The cap and wall of this cell start at its top and run down; skip cells drawn below the body.
			if at.y - _top(data) - 30 > rect.end.y:
				continue
			if data.k == SURFACE.CUT:
				surface._paint_cut(job, cell, at, data)
			else:
				surface._paint_whole(job, cell, at, data)
			any = true
	_has_cover = any and not image.is_invisible()
	_painted = rect
	_overlay.texture = ImageTexture.create_from_image(image)

static func _top(data: Dictionary) -> int:
	if data.k != SURFACE.CUT:
		return data.h
	var best: int = data.h
	for value: int in data.heights:
		best = maxi(best, value)
	return best

# ---------------------------------------------------------------- props

## Every node with grounded artwork in the sorted ground: scenery, machines and level props.
func _scan_props() -> void:
	_scan_due = false
	_props.clear()
	_near_clock = INF
	var root: Node = world.get_node_or_null("GroundSort")
	if root == null:
		return
	var stack: Array = [root]
	while not stack.is_empty():
		var node: Node = stack.pop_back()
		if node == world.player:
			continue
		if node is Node2D and node != root and node.get("visuals") is Node2D:
			_props.append(node)
			continue
		stack.append_array(node.get_children())

func _refresh_near(at: Vector2, delta: float) -> void:
	_near_clock += delta
	if _near_clock < NEAR_SECONDS and at.distance_to(_near_at) < NEAR_MARGIN * 0.5:
		return
	_near_clock = 0.0
	_near_at = at
	_near.clear()
	pixels.collect()
	var before := _prepared
	_prepared = {}
	var reach := PROP_REACH + NEAR_MARGIN
	for item in _props:
		if not is_instance_valid(item):
			continue
		var prop: Node2D = item
		if absf(prop.global_position.x - at.x) <= reach and absf(prop.global_position.y - at.y) <= reach:
			_near.append(prop)
			_prepared[prop.get_instance_id()] = true
			if not before.has(prop.get_instance_id()):
				_prepare(prop)

func _prepare(prop: Node2D) -> void:
	for item: Array in _drawables(prop.visuals):
		pixels.prepare(item[0])
	for body: AnimatedSprite2D in prop.visuals.find_children("*", "AnimatedSprite2D", true, false):
		if body.sprite_frames == null:
			continue
		var texture := body.sprite_frames.get_frame_texture(body.animation, body.frame)
		pixels.prepare(texture.atlas if texture is AtlasTexture and texture.margin == Rect2() else texture)

func _update_props(body: Rect2, delta: float) -> void:
	var player: Node2D = world.player
	var feet: float = player.global_position.y
	var covering := {}
	var depth := {} # sample point of the body -> how many covering props lie over it
	_refresh_near(player.global_position, delta)
	for item in _near:
		# A short-lived prop (an ice skin) may be freed between two frames.
		if not is_instance_valid(item):
			continue
		var prop: Node2D = item
		# The cheap distance test first; is_visible_in_tree walks every parent and most props are far away.
		if absf(prop.global_position.x - player.global_position.x) > PROP_REACH \
				or absf(prop.global_position.y - feet) > PROP_REACH:
			continue
		if not prop.is_visible_in_tree():
			continue
		# Sorted behind the player: the player is drawn over it already (a prop level with the feet may draw after
		# them, so it is checked). A piece raised above the sorted ground (a roof, z_index 2) is drawn over the player
		# wherever it stands, so it is checked too.
		if prop.global_position.y < feet and prop.z_index <= 0:
			continue
		if prop.has_meta(SOLID):
			continue
		var hits := _hits(prop.visuals, body)
		if hits.size() >= 2:
			covering[prop] = true
			for k: int in hits:
				depth[k] = depth.get(k, 0) + 1
	for prop in covering:
		if not _faded.has(prop):
			_faded[prop] = 1.0
	# Props stacked over the same part of the player (the trees of a group) together let as much of them show as one
	# prop at COVER would: each fades further. Pieces side by side (a roof) do not stack.
	var stack := 1
	for k: int in depth:
		stack = maxi(stack, depth[k])
	var each := 1.0 - pow(1.0 - COVER, 1.0 / stack)
	for prop in _faded.keys():
		if not is_instance_valid(prop):
			_faded.erase(prop)
			continue
		var target := each if covering.has(prop) else 1.0
		var value := move_toward(float(_faded[prop]), target, FADE_SPEED * delta)
		prop.visuals.modulate.a = value
		if value >= 1.0 and not covering.has(prop):
			_faded.erase(prop)
		else:
			_faded[prop] = value

## The sample points of the player's body (of 5 by 7) that fall on solid pixels of this artwork. Two or more cover the
## player. Pixels, not boxes: a tree's empty corners never fade it.
func _hits(visuals: Node2D, body: Rect2) -> Array:
	var found: Array = []
	# A sample point can only be solid on a picture whose box on screen holds it, and every sample point lies inside
	# the body, so pictures whose box (grown by a pixel, for rounding) misses the body are left out, and most props
	# near the player have none left. The answer is the same; 35 samples per picture cost a phone time.
	var drawn: Array = []
	for item: Array in _drawables(visuals):
		if (Transform2D(item[3]) * Rect2(item[2])).grow(1.0).intersects(body, true):
			drawn.append(item)
	if drawn.is_empty():
		return found
	for gx in 5:
		for gy in 7:
			var p := body.position + body.size * Vector2((gx + .5) / 5.0, (gy + .5) / 7.0)
			for item in drawn:
				if _solid(item, p):
					found.append(gx * 7 + gy)
					break
	return found

## Each picture under the artwork: [texture, source region, local rectangle, global transform].
static func _drawables(visuals: Node2D) -> Array:
	var result: Array = []
	var stack: Array = [visuals]
	while not stack.is_empty():
		var node: Node = stack.pop_back()
		stack.append_array(node.get_children())
		if not node is CanvasItem or not node.is_visible_in_tree():
			continue
		if node is Sprite2D and node.texture != null and node.self_modulate.a > 0.0:
			var sprite: Sprite2D = node
			var region := sprite.region_rect if sprite.region_enabled else Rect2(
				Vector2.ZERO,
				sprite.texture.get_size()
			)
			# A sprite showing one frame of a sheet (the building pieces): only that frame's cell.
			if sprite.hframes > 1 or sprite.vframes > 1:
				var cell := region.size / Vector2(sprite.hframes, sprite.vframes)
				region = Rect2(
					region.position + cell * Vector2(sprite.frame % sprite.hframes, sprite.frame / sprite.hframes),
					cell
				)
			result.append([sprite.texture, region, sprite.get_rect(), sprite.global_transform])
		elif node.get("sheet") != null and int(node.get("frame")) >= 0:
			# A pixel sheet actor draws its own frame at the pivot.
			var sheet: RefCounted = node.get("sheet")
			result.append(
				[
					sheet.texture,
					sheet.rects[int(node.get("frame"))],
					Rect2(-sheet.pivot, sheet.cell),
					node.global_transform
				]
			)
	return result

func _solid(item: Array, p: Vector2) -> bool:
	var local: Vector2 = Transform2D(item[3]).affine_inverse() * p
	var rect: Rect2 = item[2]
	if not rect.has_point(local):
		return false
	var texture: Texture2D = item[0]
	var image: Image = pixels.of(texture)
	if image == null:
		return true
	var region: Rect2 = item[1]
	var at := region.position + (local - rect.position) * region.size / rect.size
	var x := clampi(int(at.x), 0, image.get_width() - 1)
	var y := clampi(int(at.y), 0, image.get_height() - 1)
	return image.get_pixel(x, y).a > 0.5

func _exit_tree() -> void:
	pixels.close()
	for prop in _faded:
		if is_instance_valid(prop):
			prop.visuals.modulate.a = 1.0
	_faded.clear()
