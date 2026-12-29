class_name PixelCamera
extends Node
## Drives the one gameplay camera so that a world unit is a whole number of screen pixels.
## Presentation only: it never moves the player or changes access, reach, support or saves.
const VIEW_HEIGHT := 360.0
const HOME := Vector2(0, -20)

## A jump longer than this is a teleport. The view stays centred on the explorer and never leads ahead of movement, so
## walking does not swing the camera.
const TELEPORT := 200.0

## Keeps edges at whole and half units away from the centre of a screen pixel, where rounding could flip.
const EDGE_BIAS := 0.25

## The player may show 180 to 720 units of height. The view never changes its scale on its own.
const NEAR_HEIGHT := 180.0
const FAR_HEIGHT := 720.0

## Whole scale steps away from the play view that the player chose. Kept while the game runs, also across levels.
static var zoom_steps := 0
var world: Node2D
var player: Node2D
var camera: Camera2D
var pixel_scale := 0
var _previous := Vector2.ZERO
var _previous_floor := 0.0

## A short scene (camera_tour.gd) may look elsewhere for a moment. INF gives the view back to the player.
var tour_at := Vector2.INF

static func play_scale(screen_height: float) -> int:
	return maxi(1, roundi(screen_height / VIEW_HEIGHT))

static func scale_range(screen_height: float) -> Vector2i:
	var play := play_scale(screen_height)
	return Vector2i(clampi(ceili(screen_height / FAR_HEIGHT), 1, play), maxi(play, floori(screen_height / NEAR_HEIGHT)))

## One step is one whole scale. Returns false at the nearest and the widest view.
func zoom(step: int) -> bool:
	var height := float(get_window().size.y)
	var limits := scale_range(height)
	var play := play_scale(height)
	var before := clampi(play + zoom_steps, limits.x, limits.y)
	var after := clampi(before + step, limits.x, limits.y)
	zoom_steps = after - play
	return after != before

## Connects this object to the parts of the game it works with. Call it once, before use.
func bind(host: Node2D) -> void:
	world = host
	player = host.player
	camera = player.get_node("Camera2D")
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = 100
	# Runs first in a tick, when the player still has the position the renderer blends from.
	process_physics_priority = -1000
	camera.position_smoothing_enabled = false
	camera.process_callback = Camera2D.CAMERA2D_PROCESS_IDLE
	camera.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	RenderingServer.canvas_item_set_interpolated(player.get_canvas_item(), false)
	_reset()

func _exit_tree() -> void:
	RenderingServer.canvas_item_set_interpolated(player.get_canvas_item(), player.is_physics_interpolated())

func _notification(what: int) -> void:
	if what == NOTIFICATION_RESET_PHYSICS_INTERPOLATION and world != null:
		if player.global_position.distance_to(_previous) > TELEPORT:
			_reset()
		_previous = player.global_position
		_previous_floor = player._display_floor

func _reset() -> void:
	_previous = player.global_position
	_previous_floor = player._display_floor

func reduced_effects() -> bool:
	return world.get_node("/root/PlayerSave").data.extras.get("level1_reduced_effects", false)

func _physics_process(_delta: float) -> void:
	if world == null or get_tree().paused:
		if world != null:
			_previous = player.global_position
			_previous_floor = player._display_floor
		return
	_previous = player.global_position
	_previous_floor = player._display_floor

func _process(delta: float) -> void:
	if world != null:
		update_view(delta)

func update_view(_delta: float) -> void:
	var screen := Vector2(get_window().size)
	var content := get_viewport().get_stretch_transform().get_scale()
	if screen.x < 1 or screen.y < 1 or is_zero_approx(content.x) or is_zero_approx(content.y):
		return
	var limits := scale_range(screen.y)
	pixel_scale = clampi(play_scale(screen.y) + zoom_steps, limits.x, limits.y)
	var wanted := Vector2.ONE * pixel_scale / content
	var blend := Engine.get_physics_interpolation_fraction()
	var ground := _previous.lerp(player.global_position, blend)
	var height := lerpf(_previous_floor, player._display_floor, blend)
	# The player is drawn on the same screen pixel grid as the view, so they cannot jitter apart.
	var drawn := player.transform
	drawn.origin = on_pixel(ground)
	RenderingServer.canvas_item_set_transform(player.get_canvas_item(), drawn)
	# Review tools detach the camera to look at the whole map.
	if camera.top_level:
		return
	if camera.zoom != wanted:
		camera.zoom = wanted
	if tour_at.is_finite():
		camera.global_position = on_pixel(tour_at)
		camera.offset = (Vector2(Vector2i(screen) % 2) * 0.5 + Vector2.ONE * EDGE_BIAS) / pixel_scale
		camera.force_update_scroll()
		return
	camera.global_position = drawn.origin + HOME
	# Half a screen must also end on a pixel edge when the screen has an odd size.
	camera.offset = Vector2(
		0,
		-on_pixel(Vector2(0, height)).y
	) + (Vector2(Vector2i(screen) % 2) * 0.5 + Vector2.ONE * EDGE_BIAS) / pixel_scale
	camera.force_update_scroll()

func on_pixel(value: Vector2) -> Vector2:
	return (value * pixel_scale + Vector2(0.5, 0.5)).floor() / pixel_scale
