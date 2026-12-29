class_name StateLabel
extends Label
## A word on a puzzle object that says what state it is in ("Gate: shut", "Belt: damp"). It shows only while the
## explorer stands near the object and fades when they walk off: from further away the objective says what to do. A
## level may also hide it outright with "visible" (indoors, for example).
const REACH := 80.0
const FADE := 4.0 # per second
var world: Node

## A wide thing seen from its bank (the stream) says its state from a little further off.
var reach := REACH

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
	modulate.a = move_toward(modulate.a, 1.0 if near() else 0.0, delta * FADE)
