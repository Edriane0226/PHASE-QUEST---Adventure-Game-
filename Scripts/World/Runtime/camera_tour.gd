class_name CameraTour
extends Node
## A short camera move that shows what a puzzle changed far away, then gives the view back.
## Presentation only: the owner saves the new state before the tour starts, so quitting halfway loses nothing.
## Stops: [{"at": canvas position, "hold": seconds, "call": Callable run on arrival, "cut": true to jump there}]. Any key, click or touch skips;
## a skip still runs every remaining call, so the world ends as it would after the full tour.
## With Reduced Effects the view cuts from stop to stop instead of gliding.
signal finished
const SPEED := 420.0
const CUT_HOLD := 1.2
var world: Node2D
var kind := ""
var stops: Array = []
var _index := -1
var _at := Vector2.INF
var _hold := 0.0
var _arrived := false
var _done := false

static func play(host: Node2D, path: Array, name: String) -> Node:
	var tour: Node = (load("res://Scripts/World/Runtime/camera_tour.gd") as GDScript).new()
	tour.world = host
	tour.stops = path
	tour.kind = name
	if path.is_empty() or not host.input_adapter.begin_cutscene(name):
		# No tour now (a panel is open, or the player cannot act): the world still changes.
		for stop: Dictionary in path:
			tour._call(stop)
		tour.free()
		return null
	host.add_child(tour)
	return tour

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_at = world.pixel_camera.camera.global_position if is_instance_valid(world.pixel_camera) else stops[0].at
	_next()

func _reduced() -> bool:
	return is_instance_valid(world.pixel_camera) and world.pixel_camera.reduced_effects()

func _call(stop: Dictionary) -> void:
	var action: Variant = stop.get("call")
	if action is Callable and action.is_valid():
		action.call()

func _next() -> void:
	_index += 1
	_arrived = false
	if _index >= stops.size():
		_finish()
		return
	if _reduced() or stops[_index].get("cut", false):
		_arrive()

func _arrive() -> void:
	_arrived = true
	_at = stops[_index].at
	_call(stops[_index])
	_hold = CUT_HOLD if _reduced() else float(stops[_index].get("hold", 0.6))

func _process(delta: float) -> void:
	if _done:
		return
	if not is_instance_valid(world) or world.input_adapter.modal != kind:
		_skip()
		return
	if _arrived:
		_hold -= delta
		if _hold <= 0.0:
			_next()
	else:
		var goal: Vector2 = stops[_index].at
		_at = _at.move_toward(goal, SPEED * delta)
		if _at.is_equal_approx(goal):
			_arrive()
	# The last stop's hold may have just finished the tour, which gave the view back.
	if not _done and is_instance_valid(world.pixel_camera):
		world.pixel_camera.tour_at = _at

func _unhandled_input(event: InputEvent) -> void:
	if _done:
		return
	if (event is InputEventKey or event is InputEventMouseButton or event is InputEventScreenTouch or event is InputEventJoypadButton) \
			and event.is_pressed() and not event.is_echo():
		get_viewport().set_input_as_handled()
		_skip()

func _skip() -> void:
	if _done:
		return
	# The stop being travelled to has not run yet; nor have the ones after it.
	var from := _index + 1 if _arrived else _index
	for i in range(maxi(0, from), stops.size()):
		_call(stops[i])
	_finish()

func _finish() -> void:
	if _done:
		return
	_done = true
	if is_instance_valid(world):
		if is_instance_valid(world.pixel_camera):
			world.pixel_camera.tour_at = Vector2.INF
		world.input_adapter.end_cutscene(kind)
	finished.emit()
	queue_free()

func _exit_tree() -> void:
	if not _done and is_instance_valid(world) and is_instance_valid(world.pixel_camera):
		world.pixel_camera.tour_at = Vector2.INF
