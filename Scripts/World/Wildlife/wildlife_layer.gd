class_name WildlifeLayer
extends Node2D
## Small animals near the explorer. Presentation only: they have no collision, never take input and never change the
## game, so they cannot block a lane or an interaction. They live on the walkable ground of the level the explorer is
## in, keep away from puzzle things, and run from the explorer. Sheets: assets/pixel_v1/wildlife/<animal>
## (tools/art/pixel_v1/build_wildlife.lua).
##   zone 1  hares and buntings on open ground, moths at the waypoint's fire
##   zone 2  ladybirds and butterflies on open ground, frogs at the water's edge and the warm pond
##   zone 3  mice on the floor, moths at the waypoint and the lab lamps
## Homes are dealt over world tiles from a hash of the tile, so an animal is found in the same place each visit. At most
## MAX_NEAR animals live at a time, the nearest homes first; animals far from the explorer are taken away. An animal's
## node stands at its ground point, which sorts it with the people and props; its picture is drawn raised by the height
## of that ground, as theirs are. It keeps to ground of one height. Reduced Effects: flyers rest instead of fluttering
## and walkers wait twice as long between walks.

const SHEET = preload("res://Scripts/World/Art/prop_sheet.gd")
const SURFACE = preload("res://Scripts/World/Terrain/cube_surface.gd")
const WORKSHOP = preload("res://Scripts/World/Zone1/Workshop/workshop_layout.gd")
const CORE = preload("res://Scripts/World/Zone3/PhaseworksCore/core_layout.gd")
const ROOMS = preload("res://Scripts/World/Zone3/Rooms/lab_rooms.gd")
const PIXEL_FILE = preload("res://Scripts/World/Art/picture_pixels.gd")

const FOLDER := "res://assets/pixel_v1/wildlife/"
const CONTACT := Color(1, 1, 1, 0.34) # as prop shadows (prop_actor.gd)
const MAX_NEAR := 6
const NEAR := 420.0 # homes this close to the explorer may have an animal
const FAR := 760.0 # animals whose home is further are taken away
const TILE := Vector2i(320, 200) # one ground home at most per tile
const CLEAR := 48.0 # from puzzle things and the waypoint
const LOOK_EVERY := 0.5
const NEW_TILES := 3 # tiles worked out per look at most, so a look never stalls a frame

## How each animal behaves. speed in world units a second; roam: how far from home it wanders; flee: how close the
## explorer may come before it runs; rest: seconds between walks.
const SPECIES := {
	"hare": {"speed": 55.0, "roam": 60.0, "flee": 80.0, "rest": [1.5, 4.0]},
	"bunting": {"speed": 28.0, "roam": 28.0, "flee": 60.0, "rest": [0.8, 2.5]},
	"ladybird": {"speed": 6.0, "roam": 12.0, "flee": 0.0, "rest": [2.0, 5.0]},
	"frog": {"speed": 40.0, "roam": 20.0, "flee": 60.0, "rest": [2.0, 5.0]},
	"mouse": {"speed": 50.0, "roam": 50.0, "flee": 70.0, "rest": [1.0, 3.0]},
	"moth": {"fly": true, "orbit": Vector2(10, 4), "lift": 0.0, "rest": [1.0, 3.0], "flight": [2.0, 5.0]},
	"butterfly": {"fly": true, "orbit": Vector2(22, 8), "lift": 12.0, "rest": [1.5, 4.0], "flight": [3.0, 7.0]},
}

## What lives where. ground: on open walkable ground; light: at a lamp or the waypoint's fire; water: at the edge of
## real water or a pond.
## chance: how likely a tile has a ground home (fewer mice indoors).
const ZONES := {
	1: {"ground": ["hare", "bunting"], "light": ["moth"], "chance": 0.5},
	2: {"ground": ["ladybird", "butterfly", "ladybird"], "water": ["frog"], "chance": 0.6},
	3: {"ground": ["mouse"], "light": ["moth"], "chance": 0.25},
}
const PROPS_EVERY := 2.0 # seconds between looks at the props
const LIGHTS := ["waypoint", "lab_heat_lamp", "core_lamp"]
const PONDS := ["warm_pond"]
var world: Node
var profile: Node
var ground: Node
var reduced := false
var _clock := 0.0
var _budget := 0
var _homes := {} # tile key -> home Dictionary, or {} for a tile with none
var _level := ""
var _clear_points: PackedVector2Array = []
var _sheets := {}
var _tops := {} # sheet -> how far above its pivot its picture starts
var _props: Array = []
var _props_clock := 0.0
var _level_actors: Array = [] # [actor, anchor, sheet name, puzzle thing?] of this level's props that matter
var _seen_actors := -1
var _animals := {} # home key -> Animal
var last_update_usec := 0 # the layer's cost this frame, for checks

class Animal extends Node2D:
	var layer: Node
	var species := ""
	var kind: Dictionary
	var sheet: RefCounted
	var home := Vector2.ZERO
	var height := 0.0 # of the ground it lives on
	var perch := Vector2.ZERO # a flyer's resting place, from its node's ground point
	var target := Vector2.ZERO
	var moving := false
	var flying := false
	var wait := 0.0
	var cornered := 0.0 # seconds before it looks for a way out again
	var time := 0.0
	var angle := 0.0
	var flip := false
	var north := false
	var seed := 0.0

	func _rand(k: float) -> float:
		var v := sin((seed + k) * 12.9898) * 43758.5453
		return v - floor(v)

	func _rest_time() -> float:
		var span: Array = kind.rest
		var t := lerpf(span[0], span[1], _rand(time))
		return t * (2.0 if layer.reduced else 1.0)

	func setup() -> void:
		target = home
		position = home
		wait = _rest_time()
		angle = _rand(3.0) * TAU

	func tick(delta: float, explorer: Vector2) -> void:
		time += delta
		if kind.get("fly", false):
			_fly(delta)
			queue_redraw()
			return
		var away := position - explorer
		cornered -= delta
		if kind.flee > 0 and cornered <= 0 and away.length() < kind.flee \
				and (not moving or target.distance_to(explorer) < kind.flee):
			cornered = 0.25
			# Run away from the explorer, but not far from home: straight away if the ground allows, else to one side.
			for turn: float in [0.0, 0.8, -0.8, 1.6, -1.6]:
				for reach: float in [1.0, 0.5]:
					var run: Vector2 = position + away.normalized().rotated(turn) * kind.roam * reach
					if run.distance_to(home) > kind.roam * 1.6:
						run = home + (run - home).limit_length(kind.roam * 1.6)
					if run.distance_to(explorer) > away.length() + 4.0 and layer.path_clear(position, run):
						target = run
						moving = true
						break
				if moving and target.distance_to(explorer) > away.length():
					break
		if not moving:
			wait -= delta
			if wait <= 0:
				var a := _rand(time * 1.7) * TAU
				var next: Vector2 = home + Vector2(cos(a), sin(a) * 0.5) * kind.roam * (0.4 + _rand(time * 2.3) * 0.6)
				if layer.path_clear(position, next):
					target = next
					moving = true
				else:
					wait = _rest_time()
		if moving:
			var speed: float = kind.speed * (1.6 if away.length() < kind.flee else 1.0)
			var step := (target - position).limit_length(speed * delta)
			if step.length() < 0.01 or not layer.walkable(position + step * 4.0):
				moving = false
				wait = _rest_time()
			else:
				_face(step)
				position += step
				if position.distance_to(target) < 1.0:
					moving = false
					wait = _rest_time()
		queue_redraw()

	func _face(step: Vector2) -> void:
		if absf(step.x) > 0.001:
			flip = step.x < 0
		if absf(step.y) > 0.001:
			north = step.y < 0

	func _fly(delta: float) -> void:
		wait -= delta
		if wait <= 0:
			flying = not flying and not layer.reduced
			var span: Array = kind.flight if flying else kind.rest
			wait = lerpf(span[0], span[1], _rand(time))
		if flying:
			angle += delta * (2.6 if species == "moth" else 1.4)
			flip = cos(angle) > 0

	func _draw() -> void:
		if sheet == null:
			return
		var clip_name := _clip()
		var clip: Dictionary = sheet.clips.get(clip_name, {})
		if clip.is_empty():
			return
		var frame := int(SHEET.frame_at(clip, time, true).x)
		var floor_at := Vector2(0, -height).round()
		var at := Vector2.ZERO
		if kind.get("fly", false):
			if flying:
				var orbit: Vector2 = kind.orbit
				at = perch + Vector2(
					cos(angle) * orbit.x,
					sin(angle * 2.0) * orbit.y - 6.0 - absf(sin(angle)) * 4.0
				) - Vector2(0, kind.lift)
			else:
				at = perch
		var dark: RefCounted = sheet.shadow
		if dark != null and perch == Vector2.ZERO and dark.clips.has("idle_contact"):
			var shade := Vector2(at.x, 0) if kind.get("fly", false) else Vector2.ZERO
			draw_texture_rect_region(
				dark.texture,
				Rect2(floor_at + shade - dark.pivot, dark.cell),
				dark.rects[dark.clips.idle_contact.frames[0]],
				CONTACT
			)
		at = floor_at + at.round()
		if flip:
			draw_set_transform(at, 0.0, Vector2(-1, 1))
			draw_texture_rect_region(sheet.texture, Rect2(-sheet.pivot, sheet.cell), sheet.rects[frame])
			draw_set_transform(Vector2.ZERO)
		else:
			draw_texture_rect_region(sheet.texture, Rect2(at - sheet.pivot, sheet.cell), sheet.rects[frame])

	func _clip() -> String:
		if kind.get("fly", false):
			return "loop" if flying else "idle"
		return ("walk_" if moving else "idle_") + ("ne" if north else "se")

## Connects this object to the parts of the game it works with. Call it once, before use.
func bind(host: Node) -> void:
	world = host
	profile = host.get_node("/root/PlayerSave")
	ground = host.get_node_or_null("Terrain")
	name = "Wildlife"
	y_sort_enabled = true
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	for species: String in SPECIES:
		var sheet: RefCounted = SHEET.read(FOLDER + species)
		if sheet != null:
			_sheets[species] = sheet

func _level_id() -> String:
	return str(world.get("active_subregion_id"))

func _zone() -> int:
	var id := _level_id()
	return int(id.substr(1, 1)) if id.length() >= 4 and id.begins_with("Z") else 0

## Open ground an animal may stand on: the explorer could stand there and nothing solid is in the way.
## With a level, the ground must also have that height.
func walkable(at: Vector2, level := INF) -> bool:
	var floor_here: Dictionary = world.raised_surface(at)
	if floor_here.is_empty():
		return false
	if level != INF and absf(float(floor_here.get("height", 0.0)) - level) > 0.5:
		return false
	if _level_id() == "Z1L5" and WORKSHOP.inside_room(at):
		return false
	if _level_id() == "Z3L6" and CORE.inside_hall(at):
		return false
	if ROOMS.inside(_level_id(), at, 6.0):
		return false
	var query := PhysicsPointQueryParameters2D.new()
	query.position = at
	query.collision_mask = world.player.collision_mask
	query.exclude = [world.player.get_rid()]
	return world.player.get_world_2d().direct_space_state.intersect_point(query, 1).is_empty()

## The height of the ground at a point.
func height_at(at: Vector2) -> float:
	return float(world.raised_surface(at).get("height", 0.0))

## The whole straight way from one point to another is open ground of one height (checked every 8 units).
func path_clear(from: Vector2, to: Vector2) -> bool:
	var steps := maxi(1, ceili(from.distance_to(to) / 8.0))
	var level := height_at(from)
	# most ways that fail, fail here
	if not walkable(to, level):
		return false
	for i in range(1, steps + 1):
		if not walkable(from.lerp(to, float(i) / steps), level):
			return false
	return true

## Real water: no floor painted and nothing to stand on.
func _water(at: Vector2) -> bool:
	if not is_instance_valid(ground) or ground.get("surface") == null:
		return false
	return ground.surface.info(SURFACE.GRID.cell_at(at)).k == SURFACE.EMPTY and world.raised_surface(at).is_empty()

func _clear(at: Vector2) -> bool:
	for p in _clear_points:
		if p.distance_squared_to(at) < CLEAR * CLEAR:
			return false
	return true

func _hash(a: float, b: float, c: float) -> float:
	var v := sin(a * 12.9898 + b * 78.233 + c * 37.719) * 43758.5453
	return v - floor(v)

## Puzzle things, the waypoint and the lights and ponds of the level, from the live props.
func _look_at_props() -> Array:
	_clear_points.clear()
	var found: Array = []
	var director: Node = world.get("prop_art")
	if not is_instance_valid(director):
		return found
	var zone := _zone()
	if _level_actors.is_empty() or director.actors.size() != _seen_actors:
		# Once per level (and when props come or go): the props of this level that matter to animals.
		_seen_actors = director.actors.size()
		_level_actors.clear()
		var bounds: Rect2 = world.district_bounds.get(_level_id(), Rect2()).grow(200)
		for actor: Node in director.actors:
			if not is_instance_valid(actor) or not "base" in actor or actor.sheet == null:
				continue
			var anchor: Node2D = actor.sprite.get_parent()
			if not bounds.has_point(anchor.global_position):
				continue
			var named := str(actor.base).get_file()
			var live := str(anchor.get_path()).contains("/LiveArt/") or named == "waypoint"
			if live or named in LIGHTS or named in PONDS:
				_level_actors.append([actor, anchor, named, live])
	for row: Array in _level_actors:
		# A prop may be freed between two looks (a level's props are rebuilt): test before the typed assignment, which
		# fails on a freed instance.
		if not is_instance_valid(row[0]) or not is_instance_valid(row[1]):
			continue
		var actor: Node = row[0]
		var anchor: Node2D = row[1]
		if not anchor.is_visible_in_tree():
			continue
		var sheet: String = row[2]
		# A prop's picture hangs above its ground point by its height (grounded_visual.gd).
		var base: Node = anchor.get_parent()
		var at: Vector2 = base.global_position if base is Node2D and base.get("visuals") == anchor else anchor.global_position
		if row[3]:
			_clear_points.append(at)
		if sheet in LIGHTS and ZONES[zone].has("light"):
			# The moth flutters round the light, a little under the top of the sprite.
			found.append(
				{
					"key": "light:%d,%d" % [at.x, at.y],
					"species": ZONES[zone].light[0],
					"at": at + Vector2(0, 2),
					"height": at.y - anchor.global_position.y,
					"perch": Vector2(0, -_top(actor.sheet) - 2)
				}
			)
		elif sheet in PONDS and ZONES[zone].has("water"):
			var side := at + Vector2(-actor.sheet.pivot.x * 0.5, 4)
			if walkable(side):
				found.append({"key": "pond:%d,%d" % [at.x, at.y], "species": ZONES[zone].water[0], "at": side})
	return found

## How far above its pivot a sheet's first picture starts: where the moth flutters round a light.
func _top(sheet: RefCounted) -> float:
	if _tops.has(sheet):
		return _tops[sheet]
	var top: float = sheet.pivot.y * 0.8
	# From the file, not back from the graphics card (picture_pixels.gd).
	var image: Image = PIXEL_FILE.new().of(sheet.texture) if sheet.texture != null else null
	if image != null:
		var used := image.get_region(Rect2i(sheet.rects[0])).get_used_rect()
		if used.has_area():
			top = sheet.pivot.y - used.position.y - 4.0
	_tops[sheet] = top
	return top

## The ground home of one tile, or {} when it has none. Worked out once per tile and level.
func _tile_home(tile: Vector2i) -> Dictionary:
	var key := "%d,%d" % [tile.x, tile.y]
	if _homes.has(key):
		return _homes[key]
	# next look
	if _budget <= 0:
		return {}
	_budget -= 1
	var home := {}
	var zone := _zone()
	var bounds: Rect2 = world.district_bounds.get(_level_id(), Rect2())
	if ZONES.has(zone) and _hash(tile.x, tile.y, zone) < ZONES[zone].chance:
		var list: Array = ZONES[zone].ground
		var species: String = list[int(_hash(tile.y, tile.x, 7.0) * list.size()) % list.size()]
		for attempt in 6:
			var at := Vector2(tile * TILE) + Vector2(
				_hash(tile.x, tile.y, attempt + 1.3),
				_hash(tile.y, tile.x, attempt + 2.7)
			) * Vector2(TILE)
			if not bounds.has_point(at) or not _clear(at) or not walkable(at):
				continue
			# A frog wants water beside it.
			if ZONES[zone].has("water") and _shore(at):
				species = ZONES[zone].water[0]
			home = {"key": "tile:" + key, "species": species, "at": at.round()}
			break
	_homes[key] = home
	return home

func _shore(at: Vector2) -> bool:
	for d: Vector2 in [Vector2(40, 0), Vector2(-40, 0), Vector2(0, 20), Vector2(0, -20)]:
		if _water(at + d):
			return true
	return false

func _process(delta: float) -> void:
	var begin := Time.get_ticks_usec()
	_update(delta)
	last_update_usec = Time.get_ticks_usec() - begin

func _update(delta: float) -> void:
	if not is_instance_valid(world) or not is_instance_valid(world.get("player")):
		return
	reduced = profile.data.get("extras", {}).get("level1_reduced_effects", false)
	var explorer: Vector2 = world.player.position
	_clock -= delta
	if _clock <= 0 or _level_id() != _level:
		_clock = LOOK_EVERY
		_settle(explorer)
	for animal: Animal in _animals.values():
		animal.tick(delta, explorer)

## Keeps the MAX_NEAR nearest homes lived in and takes away animals that are far or in another level.
func _settle(explorer: Vector2) -> void:
	if _level_id() != _level:
		_level = _level_id()
		_homes.clear()
		_props.clear()
		_level_actors.clear()
		for key in _animals.keys():
			_animals[key].queue_free()
		_animals.clear()
	var homes: Array = []
	if ZONES.has(_zone()):
		_props_clock -= LOOK_EVERY
		if _props_clock <= 0 or _props.is_empty():
			_props_clock = PROPS_EVERY
			_props = _look_at_props()
		homes = _props.duplicate()
		_budget = NEW_TILES
		var low := Vector2i(((explorer - Vector2.ONE * NEAR) / Vector2(TILE)).floor())
		var high := Vector2i(((explorer + Vector2.ONE * NEAR) / Vector2(TILE)).floor())
		var tiles: Array[Vector2i] = []
		for ty in range(low.y, high.y + 1):
			for tx in range(low.x, high.x + 1):
				tiles.append(Vector2i(tx, ty))
		# The nearest tiles are worked out first.
		var middle := explorer / Vector2(TILE) - Vector2(0.5, 0.5)
		tiles.sort_custom(
			func(p: Vector2i, q: Vector2i) -> bool: return Vector2(p).distance_squared_to(middle) < Vector2(q).distance_squared_to(middle)
		)
		for tile in tiles:
			var home := _tile_home(tile)
			if not home.is_empty():
				homes.append(home)
	homes = homes.filter(
		func(h: Dictionary) -> bool: return h.at.distance_to(explorer) < NEAR and _sheets.has(h.species)
	)
	homes.sort_custom(
		func(a: Dictionary, b: Dictionary) -> bool: return a.at.distance_squared_to(explorer) < b.at.distance_squared_to(explorer)
	)
	homes = homes.slice(0, MAX_NEAR)
	var keep := {}
	for h: Dictionary in homes:
		keep[h.key] = h
	for key in _animals.keys():
		var animal: Animal = _animals[key]
		if not keep.has(key) and animal.home.distance_to(explorer) > FAR or not keep.has(key) \
				and _animals.size() > MAX_NEAR:
			animal.queue_free()
			_animals.erase(key)
	for key in keep:
		if _animals.has(key) or _animals.size() >= MAX_NEAR:
			continue
		var h: Dictionary = keep[key]
		var animal := Animal.new()
		animal.layer = self
		animal.species = h.species
		animal.kind = SPECIES[h.species]
		animal.sheet = _sheets[h.species]
		animal.home = h.at
		animal.height = h.height if h.has("height") else height_at(h.at)
		animal.perch = h.get("perch", Vector2.ZERO)
		animal.seed = float(hash(key) % 10007)
		animal.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		animal.setup()
		add_child(animal)
		_animals[key] = animal

## For checks: the animals alive now.
func animals() -> Array:
	return _animals.values()
