class_name PickupIdle
extends Node2D
## A small idle motion for a thing the player can pick up now, so it reads as "take me". A glint crosses its top every
## few seconds. A "float" item also bobs slowly by 0-2 world units and a "hop" item jumps one unit as the glint passes;
## a "still" item has its own motion in its sheet. Presentation only: it raises the prop's pixel art (prop_actor.lift),
## never its shadow, collision, station or the prop itself. With Reduced Effects nothing moves and one steady glint
## shows. Add it with attach(); set `active` from the provider's state.
const PERIOD := 1.7
const GLINT_EVERY := 2.6
const GLINT_TIME := 0.45
const HOP_TIME := 0.16
var anchor: Node2D
var top := 30.0
var mode := "float"
var active := false:
	set(value):
		if active == value:
			return
		active = value
		if not value:
			_raise(0.0)
		queue_redraw()
var _time := 0.0
var _seed := 0.0
var _lift := 0.0

static func attach(prop: Node2D, glint_height: float, motion := "float") -> Node2D:
	var idle: Node2D = (load("res://Scripts/World/Art/pickup_idle.gd") as GDScript).new()
	idle.name = "PickupIdle"
	idle.anchor = prop
	idle.top = glint_height
	idle.mode = motion
	# Neighbours glint at different moments.
	idle._seed = fposmod(prop.global_position.x * 0.013 + prop.global_position.y * 0.007, 1.0) * GLINT_EVERY
	prop.add_child(idle)
	return idle

## The prop director's own switch, so the item follows the setting at the same moment as the other props.
func _reduced() -> bool:
	var art: Node2D = _art() if is_instance_valid(anchor) else null
	return art != null and is_instance_valid(art.director) and art.director.reduced

## The live pixel actor on the prop's Artwork. Found by kind, not name: a provider that replaces an actor (the Garden's
## rotor) frees the old one at the end of the frame, so the new one is renamed.
func _art() -> Node2D:
	var sprite: Node = anchor.visuals.get_node_or_null("Artwork")
	if sprite == null:
		return null
	for child in sprite.get_children():
		if child is Node2D and "lift" in child and not child.is_queued_for_deletion():
			return child
	return null

func _raise(units: float) -> void:
	_lift = units
	var art: Node2D = _art() if is_instance_valid(anchor) else null
	if art and "lift" in art:
		art.lift = units

func _process(delta: float) -> void:
	if not active or not is_instance_valid(anchor) or not anchor.is_visible_in_tree():
		return
	_time += delta
	var units := 0.0
	if not _reduced():
		# Whole units only, so the art stays on the pixel grid.
		if mode == "float":
			units = roundf(1.0 + sin(_time * TAU / PERIOD))
		elif mode == "hop" and fposmod(_time + _seed, GLINT_EVERY) < HOP_TIME:
			units = 1.0
	_raise(units)
	queue_redraw()

func _draw() -> void:
	if not active or not is_instance_valid(anchor):
		return
	var reduced := _reduced()
	var phase := fposmod(_time + _seed, GLINT_EVERY)
	if not reduced and phase > GLINT_TIME:
		return
	var t := 0.5 if reduced else phase / GLINT_TIME
	# A four-point star that travels a little way across the top, brightest in the middle of its run.
	var visuals: Node2D = anchor.visuals
	var at: Vector2 = (visuals.position + Vector2(-6.0 + 12.0 * t, -top - _lift + 4.0 * t)).round() + Vector2(0.5, 0.5)
	var strength := 1.0 if reduced else sin(t * PI)
	var arm := 1.0 + roundf(2.0 * strength)
	var light := Color(1.0, 0.98, 0.86, 0.85 * strength)
	draw_rect(Rect2(at - Vector2(arm + 0.5, 0.5), Vector2(arm * 2 + 1, 1)), light)
	draw_rect(Rect2(at - Vector2(0.5, arm + 0.5), Vector2(1, arm * 2 + 1)), light)
	draw_rect(Rect2(at - Vector2(0.5, 0.5), Vector2.ONE), Color(1, 1, 1, strength))
