class_name CampaignPlayer
extends "res://Actors/Player/player_model.gd"
## The explorer in the game: walking, running, jumping and the action animations.

const CARRIED_PIXEL = preload("res://Scripts/World/Art/carried_pixel.gd")

signal action_finished(action: String)
signal jumped
signal landed(origin: Vector2, destination: Vector2)
@export var jump_duration := 0.56
@export var jump_speed := 185.0
@export var jump_height := 48.0
@export var carry_speed_multiplier := 0.70
@export var facing_hysteresis_degrees := 8.0

# One walk or run cycle of the pixel explorer, in world units. A planted foot moves back 4.5 px (walk) or 8 px (run) a
# frame over 8 frames, so with the gait clock below the feet do not slide.
@export var walk_cycle_distance := 36.0
@export var run_cycle_distance := 64.0

# Hand and muzzle places per frame, measured by the explorer sheet's builder.
const SOCKETS = preload("res://Actors/Player/explorer_sockets.gd")

# Largest size of a carried thing and of the warming tool, in world units. Things without a pixel sheet were shrunk to
# 14x7, smaller than the head; held overhead in both hands they may now span the raised arms.
const CARRY_FIT := Vector2(28, 18)
const WARMING_FIT := Vector2(8.8, 7)
var _gait_phase := 0.0
var _gait_action := ""
var locomotion := "idle"
var carrying := false:
	set(value):
		carrying = value
		if is_node_ready() and is_instance_valid(device_rig):
			if value:
				device_rig.interrupt()
			device_rig.sync_pose()
@onready var device_rig = $PhaseDeviceRig
var context_action := ""
var context_progress := -1.0
var context_target := Vector2.ZERO
var jump_elapsed := -1.0
var action_elapsed := -1.0
var action_duration := 0.45
var action_name := ""
var _action_commit := Callable()
var _action_committed := false
var _jump_origin := Vector2.ZERO
var _travel_direction := Vector2.ZERO
var _visual_home := Vector2.ZERO
var _visual_scale := Vector2.ONE
var _saved_visual_scale := Vector2.ONE
var _saved_visual_home := Vector2.ZERO
var _shadow_scale := Vector2.ONE
var _shadow_home := Vector2.ZERO
var _floor_height := 0.0
var _display_floor := 0.0
var _jump_floor := 0.0
var _jump_target_floor := 0.0
var _landing_recovery := false
var _landing_target := Vector2.ZERO
var _support_body: StaticBody2D
var _clock := 0.0
var _pickup_source: Sprite2D
var _pickup_held: Sprite2D
var _pickup_transform := Transform2D.IDENTITY
var _pickup_z := 0
var _pickup_processing := false
var _grip_offsets := {}
var _place_item: Sprite2D
var _place_start := Vector2.ZERO
var _place_target := Vector2.ZERO
var _warming_grip := Vector2.ZERO

func _ready() -> void:
	# Seen from above there is no floor or ceiling. The default mode nearly stops at a slanted wall.
	motion_mode = CharacterBody2D.MOTION_MODE_FLOATING
	_visual_home = animated_sprite.position
	_visual_scale = animated_sprite.scale
	_saved_visual_scale = _visual_scale
	_saved_visual_home = _visual_home
	_fit_carried_objects()
	_fit_warming_tool()
	animated_sprite.frame_changed.connect(_normalize_pose)
	animated_sprite.animation_changed.connect(_normalize_pose)
	_shadow_scale = $GroundShadow.scale
	_shadow_home = $GroundShadow.position
	_jump_origin = position
	_sync_ground_support()
	_jump_floor = _floor_height
	_play("idle")

## The world the explorer is in.
func level() -> Node:
	return get_parent().get_parent()

## Whether the explorer may act now.
func controls_allowed() -> bool:
	return is_inside_tree() and not get_tree().paused and level().player_controls_allowed()

## The walking or running speed now, slower while carrying.
func movement_speed() -> float:
	return super.movement_speed() * (carry_speed_multiplier if carrying else 1.0)

func set_device_aim(direction: Vector2, enabled := true) -> bool:
	return device_rig.aim(direction, enabled)

func set_device_firing(pressed: bool) -> bool:
	return device_rig.fire(pressed)

## Where a shot leaves the device.
func device_muzzle() -> Marker2D:
	return device_rig.muzzle()

func _unhandled_key_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo or not controls_allowed():
		return
	if event.physical_keycode == KEY_SPACE:
		request_jump()
		get_viewport().set_input_as_handled()

## Jumps, if the explorer is free to.
func request_jump() -> bool:
	if not controls_allowed() or carrying or context_progress >= 0 or jump_elapsed >= 0 or action_elapsed >= 0:
		return false
	_landing_recovery = false
	device_rig.interrupt()
	_jump_origin = position
	_sync_ground_support()
	_jump_floor = _floor_height
	_travel_direction = movement_input().normalized()
	var destination: Dictionary = level().raised_surface(position + _travel_direction * jump_speed * jump_duration)
	_jump_target_floor = float(destination.get("height", 0))
	jump_elapsed = 0.0
	locomotion = "jump"
	set_collision_mask_value(2, false)
	jumped.emit()
	device_rig.sync_pose()
	return true

## Plays an action clip and runs commit during it. False when the explorer is busy.
func perform_action(action: String, commit: Callable, duration := 0.45) -> bool:
	if not controls_allowed() or context_progress >= 0 or action_elapsed >= 0 or jump_elapsed >= 0:
		return false
	velocity = Vector2.ZERO
	action_name = action
	action_duration = duration
	action_elapsed = 0.0
	_action_commit = commit
	_action_committed = false
	device_rig.interrupt()
	device_rig.sync_pose()
	return true

## Ends a jump, lift or action and puts the explorer back where it began.
func cancel_motion() -> void:
	device_rig.interrupt()
	_restore_pickup_visual()
	_place_item = null
	if jump_elapsed >= 0:
		position = _jump_origin
		reset_physics_interpolation()
	jump_elapsed = -1.0
	_landing_recovery = false
	action_elapsed = -1.0
	action_name = ""
	_action_commit = Callable()
	set_collision_mask_value(2, true)
	velocity = Vector2.ZERO
	if is_instance_valid(animated_sprite):
		_sync_ground_support()
		_display_floor = _floor_height
		animated_sprite.position = _visual_home - Vector2(0, _floor_height)
		$GroundShadow.position = _shadow_home - Vector2(0, _floor_height)
		animated_sprite.scale = _visual_scale
		$GroundShadow.scale = _shadow_scale
		if context_progress >= 0:
			sync_operation(context_progress, context_target)
		else:
			_play("carry_idle" if carrying else "idle")

## Lets go of the touch controls and ends any motion under way.
func reset_touch_movement() -> void:
	super.reset_touch_movement()
	if is_node_ready():
		cancel_motion()

## The place to save: in a jump, where it began.
func safe_save_position() -> Vector2:
	return _jump_origin if jump_elapsed >= 0 else position

func _physics_process(delta: float) -> void:
	_clock += delta
	if not controls_allowed():
		velocity = Vector2.ZERO
		return
	animated_sprite.position = _visual_home
	if jump_elapsed < 0:
		_sync_ground_support()
	var visual_elevation := _floor_height
	var input := movement_input()
	if context_progress >= 0:
		if not input.is_zero_approx():
			level().cancel_thaw_operation()
		else:
			velocity = Vector2.ZERO
			var aim := context_target - global_position
			if not aim.is_zero_approx():
				_facing = _direction_from_vector(aim)
	if input.length_squared() > 0.0025 and action_elapsed < 0 and context_progress < 0:
		_update_movement_facing(input)
	if device_rig.aiming and not device_rig.blocked():
		_facing = device_rig.aim_facing()
	if action_elapsed >= 0:
		action_elapsed += delta
		velocity = Vector2.ZERO
		_play_timed(action_name, action_elapsed, action_duration)
		_sync_carry_socket()
		var contact := 0.68 if action_name == "place" else (1.0 if action_name == "operate" else 0.55)
		if action_elapsed >= action_duration * contact and not _action_committed:
			_action_committed = true
			var commit := _action_commit
			_action_commit = Callable()
			if commit.is_valid():
				commit.call()
		if action_elapsed >= action_duration:
			var completed := action_name
			_restore_pickup_visual()
			_place_item = null
			action_elapsed = -1.0
			action_name = ""
			action_finished.emit(completed)
	elif jump_elapsed >= 0:
		jump_elapsed += delta
		velocity = _travel_direction * jump_speed
		if _landing_recovery:
			if not level().valid_landing(_landing_target):
				_landing_target = _nearest_safe_landing()
			velocity = (_landing_target - position).limit_length(jump_speed * delta) / maxf(delta, 0.001)
		move_and_slide()
		var phase := clampf(jump_elapsed / jump_duration, 0, 1)
		_play_timed("jump", jump_elapsed, jump_duration)
		var destination: Dictionary = level().raised_surface(position)
		var target_height := float(destination.get("height", 0))
		visual_elevation = lerpf(_jump_floor, _jump_target_floor, phase) + sin(phase * PI) * jump_height
		$GroundShadow.scale = _shadow_scale * (1.0 - 0.28 * sin(phase * PI))
		if jump_elapsed >= jump_duration:
			if level().unsupported_fall(position):
				level().traversal_fall()
				return
			if target_height > _jump_floor + jump_height or not level().valid_landing(position):
				if not _landing_recovery or position.distance_to(_landing_target) < 1:
					_landing_target = _nearest_safe_landing()
				_landing_recovery = true
			else:
				set_collision_mask_value(2, true)
				jump_elapsed = -1.0
				_landing_recovery = false
				velocity = Vector2.ZERO
				_sync_ground_support()
				_display_floor = _floor_height
				visual_elevation = _floor_height
				$GroundShadow.scale = _shadow_scale
				landed.emit(_jump_origin, position)
	else:
		var speed := movement_speed()
		if carrying:
			speed = move_speed * carry_speed_multiplier
		velocity = velocity.move_toward(
			input * speed,
			(acceleration if not input.is_zero_approx() else friction) * delta
		)
		var before := position
		move_and_slide()
		if level().unsupported_fall(position):
			level().traversal_fall()
			return
		_sync_ground_support()
		visual_elevation = _floor_height
		var travelled := position.distance_to(before)
		var actual_speed := travelled / maxf(delta, 0.001)
		var was_running := locomotion == "run"
		var run_threshold := move_speed * (0.60 if was_running and movement_speed() > move_speed else 1.28)
		locomotion = "idle" if actual_speed < 3 else (
			"run" if actual_speed > run_threshold and not carrying else "walk"
		)
		var visual_action := ("carry_idle" if locomotion == "idle" else "carry_walk") if carrying else (
			context_action if locomotion == "idle" and not context_action.is_empty() else locomotion
		)
		if context_progress >= 0:
			_play_timed("operate", context_progress, 1.0)
		elif not device_rig.drive_body(locomotion != "idle", travelled):
			_play(visual_action)
			_advance_grounded_gait(visual_action, travelled)
		animated_sprite.position = _visual_home
		animated_sprite.scale = _visual_scale
	if jump_elapsed < 0:
		_display_floor = move_toward(_display_floor, _floor_height, 320 * delta)
		visual_elevation = _display_floor
	animated_sprite.position = _visual_home - Vector2(0, visual_elevation)
	$GroundShadow.position = _shadow_home - Vector2(0, _floor_height)
	_sync_carry_socket()
	_sync_pickup_visual()
	device_rig.sync_pose()

func _update_movement_facing(direction: Vector2) -> void:
	var current := Vector2.RIGHT.rotated(DIRECTIONS.find(_facing) * PI / 4)
	var angle := absf(rad_to_deg(current.angle_to(direction)))
	if angle > 22.5 + facing_hysteresis_degrees:
		_facing = _direction_from_vector(direction)

func _nearest_safe_landing() -> Vector2:
	# Resolve a clipped prop edge or moving animal locally, without teleporting
	# to takeoff. Hard walls and frozen gates remain in the active collision mask.
	for radius in range(4, 129, 4):
		for direction in range(16):
			var offset := Vector2.RIGHT.rotated(_travel_direction.angle() + direction * TAU / 16) * radius
			var candidate := position + offset
			if not level().valid_landing(candidate):
				continue
			var surface: Dictionary = level().raised_surface(candidate)
			if float(surface.get("height", 0)) > _jump_floor + jump_height:
				continue
			if not test_move(global_transform, offset):
				return candidate
	return position

func _sync_ground_support() -> void:
	var surface: Dictionary = level().raised_surface(position)
	_floor_height = float(surface.get("height", 0))
	var body: StaticBody2D = surface.get("body", null)
	# Retain the leaving shelf exception until the complete foot shape clears its edge.
	if body == null and is_instance_valid(_support_body):
		var nearby: Dictionary = level().raised_surface(position, 14)
		if nearby.get("body", null) == _support_body:
			body = _support_body
	if body == _support_body:
		return
	if is_instance_valid(_support_body):
		remove_collision_exception_with(_support_body)
	_support_body = body
	if is_instance_valid(_support_body):
		add_collision_exception_with(_support_body)

func _advance_grounded_gait(action: String, travelled: float) -> void:
	if action not in ["walk", "run", "carry_walk", "aim_walk", "fire_walk"]:
		_gait_action = ""
		return
	if _gait_action.is_empty():
		_gait_phase = 0.0
	_gait_action = action
	var cycle := run_cycle_distance if action == "run" else walk_cycle_distance
	var advanced := _gait_phase + maxf(0, travelled) / maxf(1, cycle)
	if floori(advanced * 2) != floori(_gait_phase * 2):
		get_node("/root/GameAudio").play_footstep(level().footstep_surface(global_position))
	_gait_phase = fposmod(advanced, 1.0)
	# Gait follows actual ground travel, so blocking, acceleration and turns cannot skate.
	animated_sprite.pause()
	var cursor := _gait_phase * animated_sprite.sprite_frames.get_frame_count(animated_sprite.animation)
	animated_sprite.set_frame_and_progress(floori(cursor), fposmod(cursor, 1.0))

func _play(action: String) -> void:
	animated_sprite.flip_h = false
	var key := action + "_" + _facing
	if not animated_sprite.sprite_frames.has_animation(key):
		key = "idle_" + _facing
	if animated_sprite.animation != key:
		animated_sprite.play(key)
	elif not animated_sprite.is_playing() and animated_sprite.sprite_frames.get_animation_loop(key):
		animated_sprite.play(key)
	_normalize_pose()

## The clip for standing or moving now: the device's body clip while it is out (aim, fire, holster), else locomotion.
func play_locomotion() -> void:
	if not device_rig.drive_body(locomotion in ["walk", "run"], 0.0):
		_play(locomotion)

func _play_timed(action: String, elapsed: float, duration: float) -> void:
	# Fit the complete authored pose sequence to the existing physics/action clock.
	_play(action)
	animated_sprite.pause()
	var frames := animated_sprite.sprite_frames
	var clip := animated_sprite.animation
	var total := 0.0
	for i in range(frames.get_frame_count(clip)):
		total += frames.get_frame_duration(clip, i)
	var cursor := clampf(elapsed / maxf(duration, 0.001), 0, 1) * total
	var selected := frames.get_frame_count(clip) - 1
	for i in range(frames.get_frame_count(clip)):
		cursor -= frames.get_frame_duration(clip, i)
		if cursor < 0:
			selected = i
			break
	animated_sprite.frame = selected
	_normalize_pose()

func _normalize_pose() -> void:
	# The pixel sheet stands every frame on the same feet at scale 1, with breathing drawn in idle, so a pose needs no
	# offset, scale or shader correction. Direct play() calls (pause, defeat, restore) reset mirroring.
	animated_sprite.flip_h = false
	animated_sprite.offset = Vector2.ZERO
	var lift := animated_sprite.position - _visual_home
	_visual_scale = _saved_visual_scale
	_visual_home = _saved_visual_home
	animated_sprite.scale = _visual_scale
	animated_sprite.position = _visual_home + lift
	if is_node_ready() and carrying:
		_sync_carry_socket()
	if is_node_ready() and is_instance_valid(device_rig):
		device_rig.sync_pose()

func _sync_carry_socket() -> void:
	var socket: Marker2D = get_node("CarrySockets/" + _facing)
	$CarriedModule.visible = carrying
	$CarriedModule.position = socket.position + Vector2(0, animated_sprite.position.y - _visual_home.y)
	for visual: Sprite2D in $CarriedModule.get_children():
		if visual.visible or visual == _pickup_held:
			$CarriedModule.position = _carry_hand_position() - _held_grip_offset(visual)
			break
	if is_instance_valid(_place_item) and action_name == "place" and not _action_committed:
		var progress := smoothstep(0.15, 0.65, action_elapsed / action_duration)
		var preferred := _place_start.lerp(_place_target, progress)
		var hand := to_global(_carry_hand_position())
		# The fixture guides the contact, but cannot pull the object away from
		# the drawn hands. The close-range gate supplies the remaining reach.
		var grip := hand + (preferred - hand).limit_length(1.0)
		$CarriedModule.position = to_local(grip) - _held_grip_offset(_place_item)
	# Diagonal rear poses expose their forward hand at the silhouette edge;
	# draw the object over that hand instead of hiding it behind the whole body.
	# Things held overhead are above the hat in every view.
	var overhead := false
	for visual: Sprite2D in $CarriedModule.get_children():
		overhead = overhead or visual.has_meta("carry_grip")
	$CarriedModule.z_index = -1 if _facing == "north" and not overhead else 1
	var tool: Sprite2D = $WarmingTool
	tool.position = _operate_hand_position() - _warming_grip * tool.scale
	$WarmingTool.z_index = $CarriedModule.z_index

func sync_operation(progress: float, target := Vector2.ZERO) -> void:
	if progress >= 0:
		device_rig.interrupt()
	var was_active := context_progress >= 0
	context_progress = clampf(progress, 0, 1) if progress >= 0 else -1.0
	context_target = target
	context_action = "operate" if context_progress >= 0 else ""
	$WarmingTool.visible = context_progress >= 0
	if context_progress >= 0:
		velocity = Vector2.ZERO
		var aim := target - global_position
		if not aim.is_zero_approx():
			_facing = _direction_from_vector(aim)
		_play_timed("operate", context_progress, 1.0)
		_sync_carry_socket()
	elif was_active and action_elapsed < 0:
		_play("carry_idle" if carrying else "idle")
	device_rig.sync_pose()

func _operate_hand_position() -> Vector2:
	return _hand_socket("operate_" + _facing)

func _fit_warming_tool() -> void:
	var tool: Sprite2D = $WarmingTool
	var size := Vector2(tool.texture.get_image().get_used_rect().size) * tool.scale.abs()
	var maximum := WARMING_FIT
	tool.scale *= minf(1.0, minf(maximum.x / maxf(size.x, 0.001), maximum.y / maxf(size.y, 0.001)))
	_warming_grip = _sprite_grip(tool)

## Picks a thing up; commit saves it.
func perform_lift(commit: Callable, source: Sprite2D, item: String, duration := 0.65) -> bool:
	if not perform_action("lift", commit, duration):
		return false
	_pickup_source = source
	_pickup_transform = source.global_transform
	_pickup_z = source.z_index
	_pickup_processing = source.get_parent().is_processing()
	source.get_parent().set_process(false)
	for visual: Sprite2D in $CarriedModule.get_children():
		if visual.get_meta("carry_id", "") == item:
			_pickup_held = visual
			break
	return true

## Puts the carried thing down; commit saves it.
func perform_place(commit: Callable, destination: Vector2, duration := 0.72) -> bool:
	if not carrying:
		return false
	var held: Sprite2D
	for visual: Sprite2D in $CarriedModule.get_children():
		if visual.visible:
			held = visual
			break
	if held == null:
		return false
	_sync_carry_socket()
	var start := held.to_global(_sprite_grip(held))
	if not perform_action("place", commit, duration):
		return false
	_place_item = held
	_place_start = start
	_place_target = destination
	return true

func _carry_hand_position() -> Vector2:
	return _hand_socket("carry_idle_" + _facing)

## The middle of the explorer's hands in the current frame, from the sheet's sockets. Clips without a hand socket
## (idle, walking without a load) use the fallback clip's first frame.
func _hand_socket(fallback: String) -> Vector2:
	var point: Variant = SOCKETS.find(str(animated_sprite.animation), animated_sprite.frame, "hand")
	if point == null:
		point = SOCKETS.find(fallback, 0, "hand")
	if point == null:
		return $CarrySockets.get_node(_facing).position
	return SOCKETS.to_parent(animated_sprite, point)

func _sprite_grip(visual: Sprite2D) -> Vector2:
	# A thing drawn from its pixel sheet (carried_pixel.gd) holds its own grip.
	if visual.has_meta("carry_grip"):
		return visual.get_meta("carry_grip")
	var used := visual.texture.get_image().get_used_rect()
	# AtlasTexture.get_image() omits the transparent margin that is present
	# when the texture is drawn. Restore it before converting to sprite space.
	var margin := Vector2.ZERO
	if visual.texture is AtlasTexture:
		margin = (visual.texture as AtlasTexture).margin.position
	return Vector2(
		used.position.x + used.size.x * 0.5,
		used.end.y
	) + margin + visual.offset - visual.texture.get_size() * 0.5

func _fit_carried_objects() -> void:
	# Ground props retain their authored size. Only the held instance is fitted
	# to the space above the palms, leaving the explorer's face visible.
	var maximum := CARRY_FIT
	for visual: Sprite2D in $CarriedModule.get_children():
		# A thing with a pixel sheet is held overhead at its world size, drawn from its "carry" clip.
		if visual.has_meta("carry_grip") or CARRIED_PIXEL.cover(visual) != null:
			continue
		var size := Vector2(visual.texture.get_image().get_used_rect().size) * visual.scale.abs()
		var factor := minf(1.0, minf(maximum.x / maxf(size.x, 0.001), maximum.y / maxf(size.y, 0.001)))
		visual.scale *= factor

func _held_grip_offset(visual: Sprite2D) -> Vector2:
	var key := visual.get_instance_id()
	if not _grip_offsets.has(key):
		_grip_offsets[key] = visual.position + _sprite_grip(visual) * visual.scale
	return _grip_offsets[key]

func _sync_pickup_visual() -> void:
	if not is_instance_valid(_pickup_source) or not is_instance_valid(_pickup_held) or _action_committed:
		return
	var phase := action_elapsed / action_duration
	# Wait until the crouched hands reach the object, then lift into the grip.
	var progress := smoothstep(0.25, 0.55, phase)
	var target := _pickup_held.global_transform
	target.origin = to_global(_carry_hand_position()) - target.basis_xform(_sprite_grip(_pickup_source))
	_pickup_source.global_transform = _pickup_transform.interpolate_with(target, progress)
	if progress > 0:
		_pickup_source.z_index = 2

func _restore_pickup_visual() -> void:
	if is_instance_valid(_pickup_source):
		_pickup_source.global_transform = _pickup_transform
		_pickup_source.z_index = _pickup_z
		_pickup_source.get_parent().set_process(_pickup_processing)
	_pickup_source = null
	_pickup_held = null
