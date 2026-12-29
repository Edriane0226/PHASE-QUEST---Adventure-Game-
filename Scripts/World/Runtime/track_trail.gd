class_name TrackTrail
extends Node2D
## One trail of Finn's tracks on the ground: boot prints, left and right, along a path, with his sled's two deep lines
## beside them if he was pulling it. It is laid once into a picture, so it costs one draw. While the story speaks of
## the tracks the prints light up one after another the way he walked, and a small arrow hops over the last of them.
## Before the explorer has found them a faint glint runs along now and then. Art only: nothing here blocks or decides.

const SHEET := preload("res://Scripts/World/Art/prop_sheet.gd")

const PRINTS := "res://assets/pixel_v1/story/track_prints"
const ARROW := "res://assets/pixel_v1/story/track_arrow"

## Between one print and the next, and from the middle of the path to each foot and each sled runner, in ground units.
const STRIDE := 17.0
const FEET := 5.0
const RUNNERS := 17.0
const RUT := Color("2b2f3f")

## Nothing is printed where the ground drops by more than this right beside it: that is a cliff's edge or its face.
const DROP := 8.0

## Seconds from one print lighting up to the next while the story points at them, and the rest between two runs.
const STEP := 0.09
const REST := 0.7

## The quiet glint before they are found: how often, how strong and from how near.
const GLINT_EVERY := 4.0
const GLINT := 0.55
const NOTICE := 260.0

var pointed := false
var found := false
var still := false
var watcher: Node2D
var _sheet: RefCounted
var _arrow: RefCounted
var _picture: Texture2D
var _corner := Vector2.ZERO
var _steps: Array = []
var _clock := 0.0
var _shown := false

static func _facing(way: Vector2) -> int:
	return posmod(roundi(Vector2(way.x, way.y * 2.0).angle() / (PI / 4)), 8)

## Every place along the path, `gap` apart: where, and the way it goes there. Measured on the 2:1 ground.
static func along(path: Array, gap: float) -> Array:
	var places: Array = []
	var left := 0.0
	for i in range(1, path.size()):
		var way: Vector2 = path[i] - path[i - 1]
		var length := Vector2(way.x, way.y * 2.0).length()
		while left <= length:
			places.append({"at": path[i - 1] + way * (left / length), "way": way.normalized()})
			left += gap
		left -= length
	return places

## A step to the right of the way walked, on the 2:1 ground.
static func _side(way: Vector2) -> Vector2:
	var ground := Vector2(way.x, way.y * 2.0).normalized()
	return Vector2(-ground.y, ground.x * 0.5)

static func _on_edge(at: Vector2, height: Callable) -> bool:
	var here := float(height.call(at))
	for side in [Vector2(9, 0), Vector2(-9, 0), Vector2(0, 7), Vector2(0, -7)]:
		if absf(float(height.call(at + side)) - here) > DROP:
			return true
	return false

## spec: path (ground places), ground ("snow" or "earth"), sled. height: a Callable, the ground's height at a place.
func lay(spec: Dictionary, height: Callable) -> bool:
	_sheet = SHEET.read(PRINTS)
	_arrow = SHEET.read(ARROW)
	if _sheet == null:
		return false
	var ground: String = spec.get("ground", "snow")
	var row: Array = _sheet.clips[ground].frames
	var lights: Array = _sheet.clips.lit.frames
	var box := Rect2()
	var places := along(spec.path, STRIDE)
	for i in places.size():
		var at: Vector2 = places[i].at + _side(places[i].way) * (FEET if i % 2 else -FEET)
		if _on_edge(at, height):
			continue
		at = (at - Vector2(0, float(height.call(at)))).round()
		var facing := _facing(places[i].way)
		_steps.append({"at": at, "print": row[facing], "lit": lights[facing]})
		box = Rect2(at, Vector2.ZERO) if _steps.size() == 1 else box.expand(at)
	if _steps.is_empty():
		return false
	box = box.grow(32)
	_corner = box.position.floor()
	var picture := Image.create_empty(int(box.size.x) + 1, int(box.size.y) + 1, false, Image.FORMAT_RGBA8)
	if spec.get("sled", false):
		_runners(picture, spec.path, height, Color("eef6fb") if ground == "snow" else Color("d8b483"))
	var source: Image = _sheet.texture.get_image()
	if source.is_compressed():
		source.decompress()
	source.convert(Image.FORMAT_RGBA8)
	for step in _steps:
		var cell: Rect2 = _sheet.rects[step.print]
		picture.blend_rect(source, Rect2i(cell), Vector2i(step.at - _sheet.pivot - _corner))
	_picture = ImageTexture.create_from_image(picture)
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	queue_redraw()
	return true

## The sled's runners: two dark grooves with a bright edge where the snow is pushed up.
func _runners(picture: Image, path: Array, height: Callable, rim: Color) -> void:
	var dark: Array = []
	for place in along(path, 1.0):
		for side in [-RUNNERS, RUNNERS]:
			var at: Vector2 = place.at + _side(place.way) * side
			if _on_edge(at, height):
				continue
			dark.append(Vector2i((at - Vector2(0, float(height.call(at))) - _corner).floor()))
	for at in dark:
		picture.fill_rect(Rect2i(at + Vector2i(0, 1), Vector2i(3, 3)), rim)
	for at in dark:
		picture.fill_rect(Rect2i(at, Vector2i(3, 2)), RUT)

func _process(delta: float) -> void:
	if _picture == null:
		return
	var near: bool = is_instance_valid(watcher) and watcher.global_position.distance_to(
		_steps[_steps.size() / 2].at + global_position
	) < NOTICE
	var on := pointed or (not found and near and not still)
	if on:
		_clock += delta
	elif _clock > 0.0:
		_clock = 0.0
	if on or _shown:
		queue_redraw()
	_shown = on

func _draw() -> void:
	if _picture == null:
		return
	draw_texture(_picture, _corner)
	if not _shown:
		return
	if pointed and still:
		for step in _steps:
			_light(step, 1.0)
	else:
		var turn := _steps.size() * STEP + (REST if pointed else GLINT_EVERY)
		var head := fposmod(_clock, turn) / STEP
		for i in _steps.size():
			var age := head - i
			if age < 0.0:
				continue
			# Pointed at: each print stays lit until the run is over. The glint: only the last three, fading.
			var glow := 1.0 if pointed else maxf(0.0, 1.0 - age / 3.0) * GLINT
			if glow > 0.05:
				_light(_steps[i], glow)
	if not pointed or _arrow == null:
		return
	var hop := 0.0 if still else roundf(absf(sin(_clock * 4.0)) * 5.0)
	draw_texture_rect_region(
		_arrow.texture,
		Rect2(_steps.back().at - _arrow.pivot - Vector2(0, 10 + hop), _arrow.cell),
		_arrow.rects[0]
	)

func _light(step: Dictionary, strength: float) -> void:
	draw_texture_rect_region(
		_sheet.texture,
		Rect2(step.at - _sheet.pivot, _sheet.cell),
		_sheet.rects[step.lit],
		Color(1, 1, 1, strength)
	)
