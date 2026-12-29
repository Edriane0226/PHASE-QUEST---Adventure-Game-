class_name AimInput
extends RefCounted
## Decides where the player aims and whether they want to fire. It only reads input: world_input.gd owns one of these
## and passes the answer on to the Phase Device.
##
## One aim and one trigger come from whichever input is in use, in this order:
##   the Fire stick on screen: a push under fire_at only looks, fire_at to full fires;
##   a gamepad's right stick, with the same rule;
##   the mouse: it aims while it is moving, and for MOUSE_LOOK seconds after, or while a shot it aimed goes on.
##   The left button on the world or the Fire key (F) fires. With no mouse look, F fires where the explorer faces.

const MOUSE_LOOK := 1.5
const PAD_DEAD := 0.2
const STICK_HINT := "PUSH TO FIRE"
const HOLD_HINT := "HOLD FIRE"

## The push of the on-screen Fire stick, 0 to 1.
var stick := Vector2.ZERO
var key_fire := false
var mouse_fire := false
var mouse_look := false
var _mouse_seen := -INF
var _time := 0.0

## Moves the clock on. Call it every frame.
func advance(delta: float) -> void:
	_time += delta

## Lets go of every input.
func clear() -> void:
	stick = Vector2.ZERO
	key_fire = false
	mouse_fire = false
	mouse_look = false

## The mouse moved, so it aims from now on.
func mouse_moved() -> void:
	mouse_look = true
	_mouse_seen = _time

## The left mouse button went down or up.
func mouse_button(pressed: bool) -> void:
	mouse_fire = pressed
	if pressed:
		mouse_moved()

## The push of the first gamepad's right stick that is past the dead zone, or zero.
func pad_aim() -> Vector2:
	for pad in Input.get_connected_joypads():
		var value := Vector2(
			Input.get_joy_axis(pad, JOY_AXIS_RIGHT_X),
			Input.get_joy_axis(pad, JOY_AXIS_RIGHT_Y)
		).limit_length()
		if value.length() >= PAD_DEAD:
			return value
	return Vector2.ZERO

## The aim and trigger the inputs ask for now: [aim, fire, hint].
## [param player] is where the mouse aims from. [param aim_dead] and [param fire_at] are the Fire stick's limits, and
## [param firing] says that a shot is going on.
func wanted(player: Node2D, aim_dead: float, fire_at: float, firing: bool) -> Array:
	var pad := pad_aim()
	if stick.length() >= aim_dead:
		return [stick, stick.length() >= fire_at, STICK_HINT]
	if not pad.is_zero_approx():
		return [pad, pad.length() >= fire_at, STICK_HINT]
	if mouse_look and not firing and _time - _mouse_seen > MOUSE_LOOK and not mouse_fire:
		mouse_look = false
	var aim := Vector2.ZERO
	if mouse_look and is_instance_valid(player):
		aim = player.get_global_mouse_position() - player.global_position
	return [aim, key_fire or mouse_fire, HOLD_HINT]
