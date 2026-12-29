class_name DeviceEffectPresentation
extends Node2D
## Shows a shot of the Phase Device. It only reads the shot. No target/world writes. The pixel art effects of set D.
## The start, impact, blocked and stop clips come from the mode's sheet (assets/pixel_v1/effects/<mode>.png,
## tools/art/pixel_v1/build_effects.lua); the stream between the lens and the end of the shot is drawn pixel by pixel
## along the analog aim (device_effect_pixels.gd), so nothing is rotated or scaled. Reduced Effects: the stream keeps
## its shape but stands still and drops its scatter, and every clip holds one frame instead of looping.

const PIXELS = preload("res://Scripts/World/Effects/device_effect_pixels.gd")

const CELL := 48
const PIVOT := Vector2(24, 24)

## First frame, frame count and seconds a frame of each clip, in the sheet's fixed order (build_effects.lua).
const CLIPS := {
	"start": [0, 4, 0.06],
	"impact": [4, 6, 0.1],
	"blocked": [10, 4, 0.1],
	"stop": [14, 3, 0.06],
	"badge": [17, 1, 0.1]
}
const STREAM_FRAME := 0.1 # seconds a stream frame; the stream loops every PIXELS.F frames
const STREAM_GROWTH := 600.0 # pixels a second the stream reaches out when the shot starts
const ANGLE_STEPS := 256 # the aim is drawn to the nearest of these directions: under 1.3 pixels off at full reach
const CACHE_LIMIT := 48
const RELEASE_DURATION := 0.18 # the stop clip: 3 frames of 60 ms
var emitter: Node
var state := "idle"
var clock := 0.0
var elapsed := 0.0
var reduced := false
var frame: Dictionary = {}
var _model: Dictionary = {}
var _before_stop: Dictionary = {}
var _frozen := false
var _streams := {}
var sound: AudioStreamPlayer
var loop_stream: AudioStreamWAV
var last_update_usec := 0
var _release_audio_pending := false

func mode_id() -> String:
	return ""

func sheet() -> Texture2D:
	return null

func audio_clip(_phase: String) -> AudioStreamWAV:
	return null

## Whether the shot is working on its target, so the impact clip plays there. Chambers ask for a sealed sample.
func impact_allowed(model: Dictionary) -> bool:
	return bool(model.get("target", false)) and bool(model.get("active", false))

## Connects this object to the parts of the game it works with. Call it once, before use.
func bind(owner_emitter: Node) -> void:
	emitter = owner_emitter
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = 200
	top_level = true
	global_transform = Transform2D.IDENTITY
	z_index = 1 # Explorer's head and grip occluders remain above the muzzle fan.
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sound = AudioStreamPlayer.new()
	sound.name = mode_id().capitalize() + "Voice"
	sound.max_polyphony = 1
	add_child(sound)
	loop_stream = audio_clip("loop").duplicate()
	loop_stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	loop_stream.loop_begin = 0
	# The last sample, not one past it: the mixer reads the sample at loop_end, and past the end some devices crash.
	loop_stream.loop_end = loop_stream.data.size() / 2 - 1
	emitter.shot_started.connect(_begin)
	emitter.shot_stopped.connect(_stop)
	visible = false

func _audio_allowed() -> bool:
	var audio := get_node_or_null("/root/GameAudio")
	return audio != null and audio.sfx_enabled and not audio.suspended and not audio.loading

func _paused() -> bool:
	return get_tree().paused or (is_instance_valid(emitter.source) and emitter.source.get("preview_paused") == true)

func _play(clip: AudioStream, gain: float) -> void:
	sound.stop()
	if not _audio_allowed():
		return
	sound.stream = clip
	sound.volume_db = gain
	sound.play()

func _begin() -> void:
	var sample: Dictionary = emitter.snapshot()
	if sample.is_empty() or sample.mode != mode_id() or not sample.shot:
		return
	state = "start"
	clock = 0
	elapsed = 0
	_before_stop.clear()
	_frozen = false
	_release_audio_pending = false
	_model = sample
	_play(audio_clip("start"), -24)
	_refresh_frame()

func _stop(cause: String) -> void:
	if state == "idle" and frame.is_empty():
		return
	if _before_stop.is_empty():
		_before_stop = frame.duplicate(true)
	sound.stop()
	_release_audio_pending = false
	var sample: Dictionary = emitter.snapshot() if emitter.is_inside_tree() else {}
	if cause in ["release", "verified", "saved"] and not sample.is_empty() and sample.mode == mode_id():
		state = "release"
		elapsed = 0
		_model = sample
		# The level may save immediately before opening Pause. Defer only the
		# outro until the next gated presentation tick; stop the loop now.
		sound.stream = audio_clip("release")
		_release_audio_pending = true
		_refresh_frame()
	else:
		state = "idle"
		frame.clear()
		_present()

func clear() -> void:
	state = "idle"
	frame.clear()
	_before_stop.clear()
	_frozen = false
	_release_audio_pending = false
	if sound != null:
		sound.stop()
	_present()

func _refresh_frame() -> void:
	frame = _model.duplicate()
	frame["stage"] = state
	frame["clock"] = clock
	frame["elapsed"] = elapsed
	frame["reduced"] = reduced
	_present()

func _present() -> void:
	visible = not frame.is_empty()
	queue_redraw()

func _process(delta: float) -> void:
	var begin := Time.get_ticks_usec()
	_tick_effects(delta)
	last_update_usec = Time.get_ticks_usec() - begin

func _tick_effects(delta: float) -> void:
	if not is_instance_valid(emitter) or not emitter.is_inside_tree():
		clear()
		return
	if _paused():
		if not _frozen:
			if not _before_stop.is_empty():
				frame = _before_stop.duplicate(true)
			_frozen = true
			sound.stop()
			_present()
		return # The clock stands still while paused, so the picture freezes.
	if _frozen:
		clear() # Pause cleared input; never replay the frozen shot on resume.
		return
	_before_stop.clear()
	if _release_audio_pending:
		_release_audio_pending = false
		if state == "release":
			_play(audio_clip("release"), -27)
	if not _audio_allowed():
		sound.stop()
	reduced = emitter.store.data.get("extras", {}).get("level1_reduced_effects", false)
	if state == "idle":
		return
	var sample: Dictionary = emitter.snapshot()
	if sample.is_empty() or sample.mode != mode_id():
		clear()
		return
	_model = sample
	var step := clampf(delta, 0, 0.05)
	clock += step
	elapsed += step
	if state in ["start", "sustain"]:
		if not sample.shot:
			clear()
			return
		if sample.active and state != "sustain":
			state = "sustain"
			elapsed = 0
			_play(loop_stream, -55)
		if state == "sustain" and sound.stream == loop_stream:
			sound.volume_db = lerpf(-55, -22, minf(elapsed / 0.04, 1))
	elif state == "release" and elapsed >= RELEASE_DURATION:
		clear()
		return
	_refresh_frame()

# ---------------------------------------------------------------- drawing

## The frame of a clip at a time; looping clips repeat, the others hold their last frame. Reduced Effects holds one
## frame, the clip's last.
func clip_frame(clip: String, time: float, still := false) -> int:
	var c: Array = CLIPS[clip]
	var count: int = c[1]
	if still:
		return c[0] + count - 1
	var k := floori(time / float(c[2]))
	return c[0] + (posmod(k, count) if clip in ["impact", "blocked"] else mini(k, count - 1))

## One cell of the sheet with its pivot on a whole pixel at `at`. flip mirrors it left to right (blocked, aimed left).
func _cell(index: int, at: Vector2, flip := false) -> void:
	var source := Rect2((index % 8) * CELL, (index / 8) * CELL, CELL, CELL)
	var spot := at.round()
	if flip:
		draw_set_transform(spot, 0, Vector2(-1, 1))
		draw_texture_rect_region(sheet(), Rect2(-PIVOT, Vector2(CELL, CELL)), source)
		draw_set_transform(Vector2.ZERO)
	else:
		draw_texture_rect_region(sheet(), Rect2(spot - PIVOT, Vector2(CELL, CELL)), source)

## The stream as a texture, kept while the aim, reach and frame stay the same.
func stream_texture(angle: float, length: int, t: int, quiet: bool) -> Dictionary:
	var step := posmod(roundi(angle / TAU * ANGLE_STEPS), ANGLE_STEPS)
	var key := "%d|%d|%d|%s" % [step, length, t, quiet]
	if not _streams.has(key):
		if _streams.size() >= CACHE_LIMIT:
			_streams.clear()
		_streams[key] = PIXELS.texture(mode_id(), step * TAU / ANGLE_STEPS, length, t, quiet)
	return _streams[key]

func _draw() -> void:
	if frame.is_empty():
		return
	var origin: Vector2 = frame.origin
	var axis: Vector2 = frame.point - origin
	var still: bool = frame.reduced
	var stage: String = frame.stage
	if stage == "release":
		_cell(clip_frame("stop", frame.elapsed, still), origin)
		return
	if stage == "sustain" and axis.length() > 1:
		var reach := minf(axis.length(), PIXELS.F + frame.elapsed * STREAM_GROWTH)
		var t := 0 if still else posmod(floori(frame.clock / STREAM_FRAME), PIXELS.F)
		var drawn := stream_texture(axis.angle(), roundi(reach), t, still)
		if not drawn.is_empty():
			draw_texture(drawn.texture, origin.round() + drawn.offset)
		if reach >= axis.length():
			if impact_allowed(frame):
				_cell(clip_frame("impact", frame.elapsed, still), frame.get("sample_point", frame.point))
			elif frame.get("hit", false):
				_cell(clip_frame("blocked", frame.elapsed, still), frame.point, axis.x < 0)
	# The lens flares as the shot starts, over the root of the stream.
	if frame.clock < CLIPS.start[1] * CLIPS.start[2]:
		_cell(clip_frame("start", frame.clock, still), origin)

func _notification(what: int) -> void:
	if what in [NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_EXIT_TREE]:
		if is_instance_valid(sound):
			sound.stop()
		state = "idle"
		frame.clear()
		_before_stop.clear()
		_frozen = false
		_release_audio_pending = false
		if is_inside_tree():
			_present()
