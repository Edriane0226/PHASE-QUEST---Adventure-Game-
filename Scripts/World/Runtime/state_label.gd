class_name StateLabel
extends Label
## A word on a puzzle object that says what state it is in ("Gate: shut", "Belt: damp"). It shows only while the
## explorer stands near the object and fades when they walk off: from further away the objective says what to do. A
## level may also hide it outright with "visible" (indoors, for example). It slides aside when the explorer stands on it.
const TEXT := preload("res://Scripts/UI/Theme/text_size.gd")
const REACH := 80.0
const FADE := 4.0 # per second

## The explorer on the screen, from the feet, and how fast a word slides off them (world units per second).
const BODY := Rect2(-11, -46, 22, 48)
const SLIDE := 160.0
var world: Node

## A wide thing seen from its bank (the stream) says its state from a little further off.
var reach := REACH

## How far the word has slid from its place.
var _aside := 0.0

func _init() -> void:
	TEXT.apply(self, TEXT.WORLD)
	add_theme_color_override("font_color", Color("f2f5e4"))
	add_theme_color_override("font_outline_color", Color("223c43"))
	add_theme_constant_override("outline_size", 5)

func _ready() -> void:
	modulate.a = 0.0

func near() -> bool:
	if not is_instance_valid(world):
		return false
	var player: Variant = world.get("player")
	if not player is Node2D or not is_instance_valid(player):
		return false
	# The label hangs on an anchor that stands on the ground (grounded_visual.gd): that is where the object is.
	var anchor: Node = get_parent()
	while anchor != null and not "elevation" in anchor:
		anchor = anchor.get_parent()
	if anchor == null:
		return false
	var foot: Vector2 = anchor.global_position
	var beside := foot + Vector2(position.x + size.x / 2.0, 0.0)
	return player.global_position.distance_to(
		Geometry2D.get_closest_point_to_segment(player.global_position, foot, beside)
	) <= reach

func _process(delta: float) -> void:
	var shown := near() and not _under_words()
	modulate.a = move_toward(modulate.a, 1.0 if shown else 0.0, delta * FADE)
	if not shown and is_zero_approx(modulate.a):
		return
	var step := move_toward(_aside, _clear_by(), delta * SLIDE)
	if step != _aside:
		position.x += step - _aside
		_aside = step

## The letters of this word, from its own corner.
func _letters() -> Rect2:
	var wide := get_theme_font("font").get_string_size(
		text,
		HORIZONTAL_ALIGNMENT_LEFT,
		-1,
		get_theme_font_size("font_size")
	).x
	return Rect2((size.x - wide) / 2.0, 0, wide, size.y)

## A message or the task on the HUD lies over the word: the word waits until it is clear of them.
func _under_words() -> bool:
	var hud: Variant = world.get("hud")
	return hud is Control and hud.has_method("words_cover") \
			and hud.words_cover(get_global_transform_with_canvas() * _letters())

## How far to slide, left or right, so that the letters do not lie over the explorer: the shorter way.
func _clear_by() -> float:
	if not is_instance_valid(world) or not world.get("player") is Node2D:
		return 0.0
	var wide := _letters().size.x
	var home := get_global_transform().origin.x - _aside + size.x / 2.0
	var top := get_global_transform().origin.y
	var player: Node2D = world.player
	var feet := player.global_position - Vector2(0, float(player.get("_display_floor")))
	var body := Rect2(feet + BODY.position, BODY.size)
	if top > body.end.y or top + size.y < body.position.y:
		return 0.0
	var left := body.position.x - 3 - (home + wide / 2.0)
	var right := body.end.x + 3 - (home - wide / 2.0)
	if left >= 0.0 or right <= 0.0:
		return 0.0
	return left if -left < right else right
