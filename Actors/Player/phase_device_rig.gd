class_name PhaseDeviceRig
extends Node2D
## The pose and animation of the Phase Device. It only shows. The pixel explorer draws the Phase Device itself. Aiming
## takes it out of the satchel (the `aim` clip), firing plays `fire`, letting go puts it back (`holster`); moving
## while aiming uses `aim_walk` and `fire_walk`. The muzzle and grip markers follow the sheet's measured sockets.

const SOCKETS = preload("res://Actors/Player/explorer_sockets.gd")

signal phase_changed(phase: String)
signal animation_emission_changed(active: bool)

# Seconds to take the device out of the satchel and to put it back. The aim and holster clips are fitted to these.
const DRAW_TIME := 0.25
const STOW_TIME := 0.25
const RELEASE_TIME := 0.12
var phase := "hold"
var pose_frame := 0
var phase_elapsed := 0.0
var aiming := false
var aim_direction := Vector2.DOWN
var requires_release := false
var preview_enabled := false
var _pressed := false
var _emitting := false
var _mode := ""
var _available := false
var _syncing := false
var _player
var _store
var _muzzle: Marker2D
var _grip: Marker2D

# Facing north the device is out of sight in front of the explorer and the shot (drawn at z 1, see
# device_effect_presentation.gd) starts behind the body. This copy of the sprite rows above the muzzle covers it.
var _head_cover: Sprite2D

# 0 = in the satchel, 1 = out and aimed.
var _draw := 0.0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_player = get_parent()
	set_process(false)
	if _player.is_node_ready():
		_bind_player()
	else:
		_player.ready.connect(_bind_player, CONNECT_ONE_SHOT)

func _bind_player() -> void:
	_store = get_node("/root/PlayerSave")
	_mode = _store.selected_device_mode()
	_muzzle = Marker2D.new()
	_grip = Marker2D.new()
	_muzzle.name = "Muzzle"
	_grip.name = "Grip"
	add_child(_muzzle)
	add_child(_grip)
	_head_cover = Sprite2D.new()
	_head_cover.name = "HeadCover"
	_head_cover.centered = false
	_head_cover.region_enabled = true
	_head_cover.z_as_relative = false
	_head_cover.z_index = 2
	_head_cover.visible = false
	_player.animated_sprite.add_child(_head_cover)
	_store.changed.connect(_profile_changed)
	_store.restored.connect(_profile_changed)
	set_process(true)
	sync_pose()

func _exit_tree() -> void:
	_pressed = false
	_set_emitting(false)

func _profile_changed() -> void:
	var selected: String = _store.selected_device_mode()
	if selected != _mode:
		if _pressed:
			interrupt()
		_mode = selected
	# A save can emit changed inside an inherited level _ready(), before its
	# learning-support references exist. The normal next-frame sync renders it;
	# mode changes still interrupt emission immediately above.

func available() -> bool:
	# One look at the device state instead of three (PlayerSave.selected_device_mode_ready).
	return preview_enabled or (is_instance_valid(_store) and _store.selected_device_mode_ready())

func blocked() -> bool:
	if not _player.is_node_ready():
		return true
	var owning_level: Node = _player.level()
	if not is_instance_valid(owning_level) or not owning_level.is_node_ready():
		return true
	# Embedded Guides animate inside a paused tree. This pose-only exception is
	# restricted to the disposable demo; the live emitter always rejects demos.
	if preview_enabled and owning_level.get("demonstration_mode") == true \
			and owning_level.get_meta("thermal_guide_playback", false) == true:
		return _player.carrying or _player.jump_elapsed >= 0 or _player.action_elapsed >= 0
	return not _player.controls_allowed() or _player.carrying or _player.jump_elapsed >= 0 \
			or _player.action_elapsed >= 0 or _player.context_progress >= 0 \
			or _player.get_node("WarmingTool").visible

func aim(direction: Vector2, enabled := true) -> bool:
	if not enabled:
		aiming = false
		if not _pressed and phase not in ["fire_start", "fire_loop", "fire_release"]:
			_set_phase("hold")
		sync_pose()
		return true
	if not direction.is_finite() or direction.is_zero_approx() or not available() or blocked():
		return false
	aim_direction = direction.normalized()
	aiming = true
	if not _pressed and phase != "fire_release":
		_set_phase("aim")
	_player._facing = _player._direction_from_vector(aim_direction)
	if not drive_body(_player.locomotion in ["walk", "run"], 0.0):
		_player._play(_player.locomotion)
	sync_pose()
	return true

## Trigger down or up, for the pose. False when the device cannot fire.
func fire(pressed: bool) -> bool:
	if not pressed:
		requires_release = false
		_pressed = false
		if phase in ["fire_start", "fire_loop"]:
			_set_phase("fire_release")
		sync_pose()
		return true
	if requires_release or not available() or blocked():
		if _pressed:
			interrupt()
		return false
	if _pressed:
		return true
	_pressed = true
	_set_phase("fire_start")
	sync_pose()
	return true

func interrupt() -> void:
	requires_release = requires_release or _pressed
	_pressed = false
	aiming = false
	_set_phase("hold")
	_set_emitting(false)

func _set_phase(value: String) -> void:
	if phase == value:
		return
	phase = value
	phase_elapsed = 0
	pose_frame = 0
	if phase != "fire_loop":
		_set_emitting(false)
	phase_changed.emit(phase)

func _set_emitting(value: bool) -> void:
	if value == _emitting:
		return
	_emitting = value
	animation_emission_changed.emit(value)

## Whether the beam is on.
func emission_active() -> bool:
	return _emitting and available() and not blocked() and _draw >= 1.0

## What the device looks like now: hidden, holstered or its phase.
func visual_state() -> String:
	if not _available:
		return "hidden"
	if _draw <= 0.0:
		return "holstered"
	return phase

func muzzle() -> Marker2D:
	return _muzzle

func grip() -> Marker2D:
	return _grip

func aim_facing() -> String:
	return _player._direction_from_vector(aim_direction) if aiming else _player._facing

func _process(delta: float) -> void:
	if not is_instance_valid(_player) or not _player.is_node_ready():
		return
	if blocked() or not available():
		if _pressed or aiming or phase != "hold":
			interrupt()
		# Jumping, carrying or an action puts the device away at once, as before.
		_draw = 0.0
	else:
		phase_elapsed += maxf(delta, 0)
		if phase == "hold":
			_draw = maxf(0.0, _draw - maxf(delta, 0) / STOW_TIME)
		else:
			_draw = minf(1.0, _draw + maxf(delta, 0) / DRAW_TIME)
		if phase == "fire_start" and _draw >= 1.0:
			_set_phase("fire_loop")
		elif phase == "fire_release" and phase_elapsed >= RELEASE_TIME:
			_set_phase("aim" if aiming else "hold")
	sync_pose()

## The body clip the device needs now ("aim", "fire" or "holster"), or "" when the device is in the satchel.
func body_clip() -> String:
	if not _available or blocked() or _draw <= 0.0:
		return ""
	if phase == "hold":
		return "holster"
	if _draw < 1.0:
		return "aim"
	return "fire" if phase == "fire_loop" else "aim"

## Plays the device's body clip on the explorer. Returns false when the device is away and the player's own
## clip should play. Walking with the device up uses the walk's gait clock, so the feet stay locked.
func drive_body(moving: bool, travelled: float) -> bool:
	var clip := body_clip()
	if clip.is_empty():
		return false
	# Reduced Effects: no flickering burst at the lens; the explorer holds the aimed pose and the beam shows the shot.
	var still := clip == "fire" and _reduced_effects()
	if moving and clip in ["aim", "fire"] and _draw >= 1.0:
		var walking := ("aim" if still else clip) + "_walk"
		_player._play(walking)
		_player._advance_grounded_gait(walking, travelled)
	elif still:
		_player._play_timed("aim", 1.0, 1.0)
	elif clip == "fire":
		_player._play("fire")
	elif clip == "aim":
		_player._play_timed("aim", _draw, 1.0)
	else:
		_player._play_timed("holster", 1.0 - _draw, 1.0)
	return true

func _reduced_effects() -> bool:
	var save: Node = get_node_or_null("/root/PlayerSave")
	return save != null and bool(save.data.get("extras", {}).get("level1_reduced_effects", false))

func _sync_head_cover(sprite: AnimatedSprite2D, point: Variant) -> void:
	if not is_instance_valid(_head_cover):
		return
	var shown: bool = point != null and aim_facing() == "north" and phase in [
		"fire_start",
		"fire_loop",
		"fire_release"
	] and _draw >= 1.0
	_head_cover.visible = shown
	if not shown:
		return
	var frame: Texture2D = sprite.sprite_frames.get_frame_texture(sprite.animation, sprite.frame)
	if frame is AtlasTexture:
		_head_cover.texture = frame.atlas
		var cell: Rect2 = frame.region
		_head_cover.region_rect = Rect2(cell.position, Vector2(cell.size.x, floorf(point.y)))
	else:
		_head_cover.texture = frame
		_head_cover.region_rect = Rect2(0, 0, frame.get_width(), floorf(point.y))
	_head_cover.position = sprite.offset - Vector2(
		sprite.sprite_frames.get_frame_texture(sprite.animation, sprite.frame).get_size()
	) / 2

func sync_pose() -> void:
	if _syncing or _muzzle == null or not is_instance_valid(_player) or not _player.is_node_ready():
		return
	_syncing = true
	_available = available()
	# Paused Guides do not run the player's physics; pose the body here so their demonstrations still aim.
	if not _player.controls_allowed() and not body_clip().is_empty():
		drive_body(false, 0.0)
	var sprite: AnimatedSprite2D = _player.animated_sprite
	pose_frame = sprite.frame
	var point: Variant = SOCKETS.find(str(sprite.animation), sprite.frame, "muzzle")
	# Before the device is out, the muzzle is where the aimed device will be.
	if point == null:
		point = SOCKETS.find("aim_" + aim_facing(), -1, "muzzle")
	if point != null:
		_muzzle.position = SOCKETS.to_parent(sprite, point)
		_grip.position = _muzzle.position
	_sync_head_cover(sprite, point)
	_set_emitting(_pressed and phase == "fire_loop")
	_syncing = false
