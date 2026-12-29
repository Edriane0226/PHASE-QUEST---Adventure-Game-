class_name PropSheet
extends RefCounted
## One exported pixel sheet (PNG, JSON and meta) and the lookup from a game texture to its catalog entry.
## The zone catalogs remain the only source of asset IDs, groups and state names.
const FOLDER := "res://assets/pixel_v1/zone_%d/%s"
const KIT := "res://assets/zones/zone_%d/world_v1/"
const ZONES := [1, 2, 3]

## Longest time a change may take on screen. A longer path plays faster.
const MAX_CHANGE := 1.2

## Clips played once on entering the state of the same name.
const FEEDBACK := ["use", "wrong", "solved"]

## Fixtures may point "zone/group" at another folder. The game leaves this empty.
static var sources: Dictionary = {}
static var _entries: Dictionary = {}
static var _sheets: Dictionary = {}
var texture: Texture2D
var cell := Vector2.ZERO
var pivot := Vector2.ZERO
var rects: Array[Rect2] = []
var clips: Dictionary = {}
var shadow: RefCounted
var _aliases: Dictionary = {}
var _enter: Dictionary = {}
var _chain := false
var _poses: Dictionary = {}

# ---------------------------------------------------------------- lookup

## The catalog entry behind a texture: zone, id, group and state. Empty for any other art.
static func identify(art: Texture2D) -> Dictionary:
	if art == null:
		return {}
	if _entries.is_empty():
		for zone in ZONES:
			_read_zone(zone)
	var found: Dictionary = _entries.get(art.resource_path, {})
	if found.is_empty() and art is AtlasTexture and art.atlas != null:
		found = _entries.get(art.atlas.resource_path + str(art.region), {})
	return found

## The kit atlas and the single pictures show the same catalog entry. Both lead to it.
static func _read_zone(zone: int) -> void:
	var base := KIT % zone
	var catalog: Variant = JSON.parse_string(FileAccess.get_file_as_string(base + "kit_catalog.json"))
	if not catalog is Dictionary:
		return
	var tiles: Dictionary = {}
	if ResourceLoader.exists(base + "kit_atlas.tres"):
		tiles = load(base + "kit_atlas.tres").get_meta("tiles", {})
	for row: Dictionary in catalog.entries:
		var entry := {"zone": zone, "id": str(row.id), "group": str(row.group), "state": str(row.state)}
		_entries[str(row.path)] = entry
		var tile: AtlasTexture = tiles.get(row.id)
		if tile != null:
			_entries[tile.atlas.resource_path + str(tile.region)] = entry

## The sheet of a catalog group, or null while that group has only its old art.
static func of(zone: int, group: String) -> RefCounted:
	var key := "%d/%s" % [zone, group]
	if not _sheets.has(key):
		var sheet: RefCounted = read(sources.get(key, FOLDER % [zone, group]))
		# A Zone 1 thing placed in Zone 2 (the interaction marker at Sunlit Landing) is listed in both catalogs under
		# one picture, so it is found as Zone 2's. Until that zone has its own sheet, use the other's.
		if sheet == null:
			for other in ZONES:
				if other == zone:
					continue
				var alias := "%d/%s" % [other, group]
				sheet = read(sources.get(alias, FOLDER % [other, group]))
				if sheet != null:
					break
		_sheets[key] = sheet
	return _sheets[key]

static func for_texture(art: Texture2D) -> RefCounted:
	var entry := identify(art)
	return null if entry.is_empty() else of(entry.zone, entry.group)

## Only fixtures need this, after they change the sources.
static func forget() -> void:
	_sheets.clear()

static func read(base: String) -> RefCounted:
	var data := _json(base + ".json")
	var meta := _json(base + ".meta.json")
	if data.is_empty() or meta.is_empty():
		return null
	var picture := _picture(base + ".png")
	if picture == null:
		return null
	var sheet: RefCounted = (load("res://Scripts/World/Art/prop_sheet.gd") as GDScript).new()
	if not sheet.fill(picture, data, meta):
		return null
	var dark := base + "_shadow"
	if FileAccess.file_exists(dark + ".json"):
		sheet.shadow = read(dark)
	return sheet

static func _json(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var value: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	return value if value is Dictionary else {}

static func _picture(path: String) -> Texture2D:
	if ResourceLoader.exists(path):
		return load(path)
	# Before the editor has imported a new sheet.
	if not FileAccess.file_exists(path):
		return null
	var image := Image.load_from_file(ProjectSettings.globalize_path(path))
	return null if image == null else ImageTexture.create_from_image(image)

# ---------------------------------------------------------------- clips

func fill(picture: Texture2D, data: Dictionary, meta: Dictionary) -> bool:
	if not data.get("frames") is Array or not data.get("meta") is Dictionary:
		return false
	if not meta.get("cell") is Array or not meta.get("pivot") is Array:
		return false
	texture = picture
	cell = Vector2(meta.cell[0], meta.cell[1])
	pivot = Vector2(meta.pivot[0], meta.pivot[1])
	for row: Dictionary in data.frames:
		rects.append(Rect2(row.frame.x, row.frame.y, row.frame.w, row.frame.h))
	_aliases = meta.get("states", {})
	_enter = meta.get("enter", {})
	_chain = meta.get("chain", false)
	var settings: Dictionary = meta.get("clips", {})
	for tag: Dictionary in data.meta.get("frameTags", []):
		if int(tag.to) >= rects.size():
			return false
		var order: Array = range(int(tag.from), int(tag.to) + 1)
		if tag.get("direction", "forward") == "reverse":
			order.reverse()
		elif tag.get("direction", "forward") == "pingpong":
			order += range(int(tag.to) - 1, int(tag.from), -1)
		var seconds: Array = order.map(func(index: int) -> float: return float(data.frames[index].duration) / 1000.0)
		clips[tag.name] = {"name": tag.name, "frames": order, "seconds": seconds, "length": _sum(seconds),
			"reverse": settings.get(tag.name, {}).get("reverse", false)}
	return not clips.is_empty()

static func _sum(values: Array) -> float:
	return values.reduce(func(total: float, value: float) -> float: return total + value, 0.0)

## x is the frame to show at a time in a clip, y the seconds it stays.
static func frame_at(clip: Dictionary, time: float, loops: bool) -> Vector2:
	if clip.frames.size() == 1:
		return Vector2(clip.frames[0], maxf(0.0, clip.length - time))
	if loops:
		time = fposmod(time, clip.length)
	for index in clip.frames.size():
		time -= clip.seconds[index]
		if time < 0.0:
			return Vector2(clip.frames[index], -time)
	return Vector2(clip.frames.back(), 0.0)

## Several catalog states may share one look, for example the two turning views of a fan.
func state_name(state: String) -> String:
	return str(_aliases.get(state, state))

## What a state looks like at rest. Empty when the sheet does not show that state.
func pose(state: String) -> Dictionary:
	if not _poses.has(state):
		_poses[state] = _find_pose(state)
	return _poses[state]

func _find_pose(state: String) -> Dictionary:
	if clips.has("idle_" + state):
		return clips["idle_" + state]
	if state == "idle" and clips.has("idle"):
		return clips.idle
	if state in FEEDBACK and clips.has(state):
		return _still(clips[state], clips[state].frames.back())
	for id: String in clips:
		if id.begins_with("to_%s_from_" % state):
			return _still(clips[id], clips[id].frames.back())
	for id: String in clips:
		if id.begins_with("to_") and id.ends_with("_from_" + state):
			return _still(clips[id], clips[id].frames.front())
	return {}

func _still(clip: Dictionary, frame: int) -> Dictionary:
	return {"name": clip.name, "frames": [frame], "seconds": [1.0], "length": 1.0, "reverse": false}

## The clips that lead from one state to another. Empty means a plain cut.
func path(from: String, to: String) -> Array:
	var direct := _step(from, to)
	var steps: Array = []
	if not direct.is_empty():
		steps = [direct]
	elif _chain:
		steps = _walk(from, to)
	if steps.is_empty():
		var feedback := str(_enter.get(to, to if to in FEEDBACK else ""))
		if clips.has(feedback):
			steps = [_play(clips[feedback], to, false)]
	var total := 0.0
	for step: Dictionary in steps:
		total += step.length
	for step: Dictionary in steps:
		step.speed = maxf(1.0, total / MAX_CHANGE)
	return steps

func _step(from: String, to: String) -> Dictionary:
	var forward := "to_%s_from_%s" % [to, from]
	if clips.has(forward):
		return _play(clips[forward], to, false)
	var back := "to_%s_from_%s" % [from, to]
	if clips.has(back) and clips[back].reverse:
		return _play(clips[back], to, true)
	return {}

static func _play(clip: Dictionary, to: String, backwards: bool) -> Dictionary:
	var step := {"name": clip.name, "to": to, "frames": clip.frames.duplicate(), "seconds": clip.seconds.duplicate(),
		"length": clip.length, "speed": 1.0}
	if backwards:
		step.frames.reverse()
		step.seconds.reverse()
	return step

## Shortest way through the drawn changes. Only a sheet that asks for it passes through other states.
func _walk(from: String, to: String) -> Array:
	var names: Array = []
	for id: String in clips:
		if not id.begins_with("to_"):
			continue
		for part in id.trim_prefix("to_").split("_from_"):
			if not part in names:
				names.append(part)
	var reached := {from: []}
	var open: Array = [from]
	while not open.is_empty():
		var here: String = open.pop_front()
		for next: String in names:
			if reached.has(next):
				continue
			var step := _step(here, next)
			if step.is_empty():
				continue
			reached[next] = reached[here] + [step]
			if next == to:
				return reached[next]
			open.append(next)
	return []
