extends Node
## Phone performance probe. Debug builds only, and silent unless the file user://perf_probe_on exists, so play builds
## and normal debug runs are unchanged. Every 2 seconds it prints one PQPERF line to the log (adb logcat -s godot:*).
## Commands: write lines to user://perf_cmd.txt (tools/perf01/probe.ps1 does it over adb); each file is read once and
## deleted.
##   census                 nodes and processing nodes grouped by script and by class
##   tree <depth>           the current scene's tree to <depth>, with node and processing counts under each node
##   hide <path> / show <path>         toggle visible on a node (path from the current scene)
##   freeze <path> / thaw <path>       process_mode DISABLED / INHERIT on a node
##   class_off <Class> / class_on <Class>  hide (and stop emitting) every node of a built-in class, e.g. PointLight2D
##   script_off <res path> / script_on <res path>  stop / restart _process and _physics_process of nodes with that
##   script
##   stretch viewport|canvas_items  the window's content scale mode, to price drawing at 1280 wide against full size
##   maxfps <n>             Engine.max_fps (0 = no cap)
##   physics <n>            Engine.max_physics_steps_per_frame
##   reduced on|off         Reduced Effects in memory only (not saved); the game reads it live
##   puzzle on|off / unpuzzle  open the Zone 3 light maze (light_maze.gd) the way frostprint_world.gd does, with Reduced
##                          Effects on or off, and close it again. Only the screen opens; nothing is saved.
##   trace on|off           run every script's _process and _physics_process from here, timed, and print each
##                          call over TRACE_SLOW and each frame over 33 ms with the script time in it
const INTERVAL := 2.0
const TRACE_SLOW := 6000 # microseconds
var traced := {"_process": [], "_physics_process": []}
var tracing := false
var trace_sum := 0
var trace_from := 0
var on := false
var acc := 0.0
var frames := 0
var worst := 0.0
var hidden_by_class: Dictionary = {}
var stopped_by_script: Dictionary = {}

func _ready() -> void:
	on = OS.is_debug_build() and FileAccess.file_exists("user://perf_probe_on")
	set_process(on)
	set_physics_process(false)
	process_mode = Node.PROCESS_MODE_ALWAYS
	if on:
		RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
		print("PQPERF probe on")

func _trace(value: bool) -> void:
	if value == tracing:
		return
	tracing = value
	if value:
		var nodes: Array[Node] = []
		_all(get_tree().root, nodes)
		for node in nodes:
			if node == self or node.get_script() == null:
				continue
			if node.is_processing() and node.has_method("_process"):
				traced._process.append(node)
				node.set_process(false)
			if node.is_physics_processing() and node.has_method("_physics_process"):
				traced._physics_process.append(node)
				node.set_physics_process(false)
		traced._process.sort_custom(func(a, b): return a.process_priority < b.process_priority)
		traced._physics_process.sort_custom(func(a, b): return a.process_physics_priority < b.process_physics_priority)
	else:
		for node in traced._process:
			if is_instance_valid(node):
				node.set_process(true)
		for node in traced._physics_process:
			if is_instance_valid(node):
				node.set_physics_process(true)
		traced._process.clear()
		traced._physics_process.clear()
	set_physics_process(value)
	print("PQPERF trace ", value)

func _run_traced(kind: String, delta: float) -> void:
	for node in traced[kind]:
		if not is_instance_valid(node) or not node.is_inside_tree() or not node.can_process():
			continue
		var begin := Time.get_ticks_usec()
		node.call(kind, delta)
		var took := Time.get_ticks_usec() - begin
		trace_sum += took
		if took > TRACE_SLOW:
			print("PQPERF slow %.1f ms %s %s" % [took / 1000.0, node.get_script().resource_path.get_file(), kind])

func _physics_process(delta: float) -> void:
	if tracing:
		_run_traced("_physics_process", delta)

func _process(delta: float) -> void:
	if tracing:
		var now := Time.get_ticks_usec()
		if now - trace_from > 33000 and trace_from > 0:
			print("PQPERF long frame %.0f ms, scripts %.1f ms" % [(now - trace_from) / 1000.0, trace_sum / 1000.0])
		trace_from = now
		trace_sum = 0
		_run_traced("_process", delta)
	acc += delta
	frames += 1
	worst = maxf(worst, delta)
	if acc < INTERVAL:
		return
	var rid := get_viewport().get_viewport_rid()
	var scene := get_tree().current_scene
	print(
		"PQPERF fps %.1f worst %.0f proc %.1f phys %.1f render_cpu %.1f render_gpu %.1f draws %d objs %d prims %d nodes %d orphans %d video %.0f static %.0f bodies %d pairs %d scene %s" % [
			frames / acc,
			worst * 1000.0,
			Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0,
			Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0,
			RenderingServer.viewport_get_measured_render_time_cpu(rid),
			RenderingServer.viewport_get_measured_render_time_gpu(rid),
			int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)),
			int(Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME)),
			int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)),
			int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)),
			int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)),
			Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0,
			Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0,
			int(Performance.get_monitor(Performance.PHYSICS_2D_ACTIVE_OBJECTS)),
			int(Performance.get_monitor(Performance.PHYSICS_2D_COLLISION_PAIRS)),
			scene.scene_file_path if scene else "-"
		]
	)
	acc = 0.0
	frames = 0
	worst = 0.0
	_read_commands()

func _read_commands() -> void:
	var path := "user://perf_cmd.txt"
	if not FileAccess.file_exists(path):
		return
	var text := FileAccess.get_file_as_string(path)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	for raw in text.split("\n"):
		var line := raw.strip_edges()
		if line.is_empty():
			continue
		print("PQPERF cmd ", line)
		var word := line.get_slice(" ", 0)
		var arg := line.substr(word.length()).strip_edges()
		match word:
			"census":
				_census()
			"cost":
				_cost(int(arg) if arg.is_valid_int() else 10)
			"tree":
				_tree(get_tree().current_scene, 0, int(arg) if arg.is_valid_int() else 2)
			"hide", "show":
				var node := _node(arg)
				if node is CanvasItem:
					(node as CanvasItem).visible = word == "show"
			"freeze", "thaw":
				var node := _node(arg)
				if node:
					node.process_mode = Node.PROCESS_MODE_DISABLED if word == "freeze" else Node.PROCESS_MODE_INHERIT
			"class_off":
				_class_toggle(arg, false)
			"class_on":
				_class_toggle(arg, true)
			"script_off":
				_script_toggle(arg, false)
			"script_on":
				_script_toggle(arg, true)
			"stretch":
				get_window().content_scale_mode = Window.CONTENT_SCALE_MODE_VIEWPORT if arg == "viewport" else Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
				print(
					"PQPERF stretch ",
					get_window().content_scale_mode,
					" size ",
					get_viewport().get_visible_rect().size
				)
			"maxfps":
				Engine.max_fps = int(arg)
			"physics":
				Engine.max_physics_steps_per_frame = int(arg)
			"reduced":
				get_node("/root/PlayerSave").data.extras["level1_reduced_effects"] = arg == "on"
				print("PQPERF reduced ", arg == "on")
			"trace":
				_trace(arg == "on")
			"puzzle":
				var world := get_tree().current_scene
				var board: Control = (load("res://Scripts/UI/Puzzles/light_maze.gd") as GDScript).new()
				board.name = "LightMaze"
				var reduced_board := arg == "on"
				print(
					"PQPERF puzzle ",
					world.input_adapter.open_puzzle(board, func(): board.present(0, reduced_board), func(): pass)
				)
			"unpuzzle":
				get_tree().current_scene.input_adapter.close_panel()
			_:
				print("PQPERF unknown command")

func _node(path: String) -> Node:
	var scene := get_tree().current_scene
	var node: Node = scene.get_node_or_null(path) if scene else null
	if node == null:
		print("PQPERF no node ", path)
	return node

func _all(from: Node, into: Array[Node]) -> void:
	into.append(from)
	for child in from.get_children():
		_all(child, into)

func _census() -> void:
	var nodes: Array[Node] = []
	_all(get_tree().root, nodes)
	var by_script: Dictionary = {}
	var by_class: Dictionary = {}
	for node in nodes:
		var script: Script = node.get_script()
		var key: String = script.resource_path if script else "-"
		var processing := node.is_processing() or node.is_physics_processing()
		var row: Array = by_script.get(key, [0, 0, 0])
		row[0] += 1
		if node.is_processing():
			row[1] += 1
		if node.is_physics_processing():
			row[2] += 1
		by_script[key] = row
		var crow: Array = by_class.get(node.get_class(), [0, 0])
		crow[0] += 1
		if processing:
			crow[1] += 1
		by_class[node.get_class()] = crow
	print("PQPERF census nodes %d" % nodes.size())
	for key in by_script:
		var row: Array = by_script[key]
		if row[1] + row[2] > 0 or row[0] >= 50:
			print("PQPERF script %s count %d process %d physics %d" % [key, row[0], row[1], row[2]])
	for key in by_class:
		var crow: Array = by_class[key]
		if crow[0] >= 20 or crow[1] > 0:
			print("PQPERF class %s count %d processing %d" % [key, crow[0], crow[1]])

## Times every running _process and _physics_process <repeat> times in a row (they run extra: animations advance).
func _cost(repeat: int) -> void:
	var nodes: Array[Node] = []
	_all(get_tree().root, nodes)
	var rows: Array = []
	var total := 0.0
	for node in nodes:
		var script: Script = node.get_script()
		if script == null or node == self:
			continue
		for kind in ["_process", "_physics_process"]:
			var running: bool = node.is_processing() if kind == "_process" else node.is_physics_processing()
			if not running or not node.has_method(kind):
				continue
			var begin := Time.get_ticks_usec()
			for i in repeat:
				node.call(kind, 1.0 / 60)
			var each := float(Time.get_ticks_usec() - begin) / repeat
			total += each
			rows.append([each, "%s %s (%s)" % [script.resource_path.get_file(), kind, node.name]])
	rows.sort_custom(func(a, b): return a[0] > b[0])
	print("PQPERF cost total %.0f us per frame of script process calls" % total)
	for row in rows.slice(0, 25):
		print("PQPERF cost %8.1f us  %s" % [row[0], row[1]])

func _tree(node: Node, depth: int, limit: int) -> void:
	if node == null or depth > limit:
		return
	var nodes: Array[Node] = []
	_all(node, nodes)
	var processing := 0
	for each in nodes:
		if each.is_processing() or each.is_physics_processing():
			processing += 1
	var script: Script = node.get_script()
	print(
		"PQPERF tree %s%s [%s%s] nodes %d processing %d visible %s" % [
			"  ".repeat(depth),
			node.name,
			node.get_class(),
			(" " + script.resource_path.get_file()) if script else "",
			nodes.size(),
			processing,
			str((node as CanvasItem).visible) if node is CanvasItem else "-"
		]
	)
	for child in node.get_children():
		_tree(child, depth + 1, limit)

func _class_toggle(name: String, value: bool) -> void:
	var nodes: Array[Node] = []
	_all(get_tree().root, nodes)
	var count := 0
	for node in nodes:
		if not node.is_class(name) or not node is CanvasItem:
			continue
		var item := node as CanvasItem
		if not value:
			if not item.visible:
				continue
			hidden_by_class[item.get_instance_id()] = true
			item.visible = false
			if "emitting" in item:
				item.set("emitting", false)
			count += 1
		elif hidden_by_class.has(item.get_instance_id()):
			hidden_by_class.erase(item.get_instance_id())
			item.visible = true
			if "emitting" in item:
				item.set("emitting", true)
			count += 1
	print("PQPERF %s %s: %d nodes" % ["class_on" if value else "class_off", name, count])

func _script_toggle(path: String, value: bool) -> void:
	var nodes: Array[Node] = []
	_all(get_tree().root, nodes)
	var count := 0
	for node in nodes:
		var script: Script = node.get_script()
		if script == null or script.resource_path != path:
			continue
		var id := node.get_instance_id()
		if not value:
			stopped_by_script[id] = [node.is_processing(), node.is_physics_processing()]
			node.set_process(false)
			node.set_physics_process(false)
			count += 1
		elif stopped_by_script.has(id):
			var was: Array = stopped_by_script[id]
			node.set_process(was[0])
			node.set_physics_process(was[1])
			stopped_by_script.erase(id)
			count += 1
	print("PQPERF %s %s: %d nodes" % ["script_on" if value else "script_off", path, count])
