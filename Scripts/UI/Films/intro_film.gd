class_name IntroFilm
extends Control
## The prologue as a short animated film: four shots over the four lines of story.gd's "prologue". Snow melts and the
## water goes round; the Core stops; the Hush comes; the explorer sets off with the Phase Device. It only draws and
## reports. The world input owns the page, pauses the world and keeps the record, as it does for every story scene, so
## the film can also be read page by page, skipped, and watched again from the Field Log. A shot plays and stays alive
## until the player clicks or taps anywhere (tap_prompt.gd says so at the bottom). Reduced Effects shows one still
## picture per shot. boat_film.gd, lift_film.gd and ending_film.gd are other films on the same screen: each has its own
## shots(), loop_kind(), look() and scene().

const STYLE := preload("res://Scripts/UI/Support/support_style.gd")
const SHEET := preload("res://Scripts/World/Art/prop_sheet.gd")
const PROMPT := preload("res://Scripts/UI/Dialogue/tap_prompt.gd")

signal turned
const ROOT := "res://assets/pixel_v1/%s"

## The art (tools/art/pixel_v1/build_intro.lua). The middle 320 pixels of a picture show on every screen.
const ART := Vector2(480, 130)
const MIDDLE := 320.0
const NIGHT := Color("08183f")
const GOLD := Color("f5b23c")
const PALE := Color("fcfdf5")
const FADE := 0.4
const MARGIN := 28.0

## The moment of each shot that Reduced Effects shows, and its sounds as [second, cue].
const SHOTS := [
	{"still": 9.4, "cues": []},
	{"still": 6.0, "cues": [[2.6, "valve"], [3.4, "vent"]]},
	{"still": 8.5, "cues": [[2.4, "freeze_complete"]]},
	{
		"still": 5.6,
		"cues": [
			[0.5, "step_snow0"], [1.0, "step_snow1"], [1.5, "step_snow2"], [2.0, "step_snow0"],
			[2.5, "step_snow1"], [3.0, "step_snow2"], [4.4, "ignite"], [4.9, "melt"]
		]
	},
]
const CORE_STOPS := 2.6 # it flickers from here
const CORE_DARK := 3.4
const HUSH_AT := 2.4 # rain, stream and wheel hold still from here
const WALK_END := 3.6
const FIRE_AT := 4.4
const THAW_AT := 4.9
const FIRE_END := 6.5
const EXPLORER_STOP := Vector2(250, 114)
const PROFESSOR := Vector2(198, 104)
const HIT := Vector2(337, 96)
const VILLAGERS := [
	["cast/miller", "south", Vector2(196, 112)],
	["cast/keeper", "south_east", Vector2(262, 121)],
	["cast/carter", "south_west", Vector2(322, 113)]
]

var page := 0
var time := 0.0
var reduced := false
var replay := false
var stage: Control
var words: Label
var next: Button # "Click to Continue"
var marks: Control
var _pages := 0
var _scale := 4
var _pan := 0.0
var _sheets: Dictionary = {}
var _cue := 0
var _gone := false # this page has already asked for the next one
var _focused := true
var _loop: AudioStreamPlayer
var _loop_kind := ""
@onready var _audio: Node = get_node("/root/GameAudio")
@onready var _cover: Node = get_node("/root/SceneTransition") # the loading screen

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = STYLE.theme_for()
	stage = Control.new()
	stage.name = "Stage"
	stage.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	stage.clip_contents = true
	stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.draw.connect(_draw_stage)
	add_child(stage)
	marks = Control.new()
	marks.name = "Marks"
	marks.mouse_filter = Control.MOUSE_FILTER_IGNORE
	marks.draw.connect(_draw_marks)
	add_child(marks)
	words = Label.new()
	words.name = "Line"
	words.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	words.mouse_filter = Control.MOUSE_FILTER_IGNORE
	STYLE.TEXT.apply(words, STYLE.TEXT.BODY)
	words.add_theme_color_override("font_color", PALE)
	words.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	words.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	add_child(words)
	# The whole film takes the tap.
	next = PROMPT.new()
	next.name = "Continue"
	next.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(next)
	next.pressed.connect(_go_on)
	_loop = AudioStreamPlayer.new()
	_loop.name = "Water"
	_loop.volume_db = -22.0
	add_child(_loop)
	resized.connect(reflow)
	hide()

## Shows one page of the scene. The same call opens the film.
func show_page(index: int, line: String, count: int, reduced_effects: bool, from_journal: bool) -> void:
	page = clampi(index, 0, shots().size() - 1)
	_pages = count
	reduced = reduced_effects
	replay = from_journal
	time = float(shots()[page].still) if reduced else 0.0
	_cue = 0
	_gone = false
	words.text = line
	next.reduced = reduced
	next.restart()
	if not is_in_group("teaching_modal"):
		add_to_group("teaching_modal")
	# Measured again a frame later: wrapped words know their height only once they have been laid out at their width.
	show()
	reflow()
	reflow.call_deferred()
	next.grab_focus.call_deferred()

func close() -> void:
	if is_in_group("teaching_modal"):
		remove_from_group("teaching_modal")
	hide()
	_loop.stop()
	_loop_kind = ""
	_sheets.clear() # The pictures are only needed here.

## The world comes up out of the film's dark in four steps, after a film that plays in the middle of the game.
func _rise_from_dark() -> void:
	var dark := ColorRect.new()
	dark.color = NIGHT
	dark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dark.set_anchors_preset(Control.PRESET_FULL_RECT)
	get_parent().add_child(dark)
	var tween := dark.create_tween()
	tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tween.tween_method(func(left: float): dark.color.a = ceilf(left * 4.0) / 4.0, 1.0, 0.0, FADE * 1.5)
	tween.tween_callback(dark.queue_free)

func _go_on() -> void:
	if not visible or _gone:
		return
	_gone = true
	turned.emit()

func _gui_input(event: InputEvent) -> void:
	if next.takes(event):
		accept_event()
		_go_on()

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_focused = false
	elif what == NOTIFICATION_APPLICATION_FOCUS_IN:
		_focused = true

func _process(delta: float) -> void:
	if not visible:
		return
	_sound()
	# Behind the loading screen the film waits at its first moment.
	if reduced or not _focused or _cover.busy:
		return
	time += minf(delta, 0.1)
	var cues: Array = shots()[page].cues
	while _cue < cues.size() and time >= float(cues[_cue][0]):
		_audio.play(str(cues[_cue][1]))
		_cue += 1
	stage.queue_redraw()

## Running water while water runs in the picture, and nothing at all once it stops.
func _sound() -> void:
	var kind := "" if reduced or not _audio.sfx_enabled or _audio.suspended or not _focused or _cover.busy else loop_kind()
	if kind == _loop_kind:
		return
	_loop_kind = kind
	if kind.is_empty():
		_loop.stop()
	else:
		_loop.stream = _audio.loop_stream(kind)
		_loop.play()

## What a film tells: its shots, the sound that runs under a moment, where the camera looks, and the picture.
func shots() -> Array:
	return SHOTS

func loop_kind() -> String:
	var runs := page == 0 or (
		page == 1 and time < CORE_STOPS
	) or (page == 2 and time < HUSH_AT) or (page == 3 and time >= THAW_AT)
	return "water_run" if runs else ("wind" if page == 2 else "")

## -1 shows the left end of the picture, 1 the right end.
func look() -> float:
	if page == 0:
		return -0.9 + 1.8 * (ease_in_out(time, 1.2, 4.6) - ease_in_out(time, 5.8, 9.0))
	if page == 3:
		return -0.5 + 0.9 * ease_in_out(time, 0.6, WALK_END + 0.4)
	return 0.0

func scene() -> void:
	match page:
		0:
			_lands()
		1:
			_core()
		2:
			_hush()
		3:
			_device()

func safe_area() -> Rect2:
	var safe := Rect2(Vector2.ZERO, size)
	if OS.has_feature("android"):
		var display := DisplayServer.get_display_safe_area()
		var inverse := get_viewport().get_screen_transform().affine_inverse()
		safe = safe.intersection(
			Rect2(
				inverse * Vector2(display.position),
				inverse * Vector2(display.end) - inverse * Vector2(display.position)
			)
		)
	return safe

func reflow() -> void:
	if not is_node_ready() or size.x < 1.0:
		return
	# The largest whole-number scale that keeps the middle of the picture on screen and leaves room for the words.
	_scale = maxi(1, mini(floori(size.x / MIDDLE), floori((size.y - 150.0) / ART.y)))
	var width := minf(size.x, ART.x * _scale)
	var tall := ART.y * _scale
	# Large text takes more of the room under the picture, and longer lines.
	var low := minf(maxf(140.0, (size.y - tall) * 0.72) * STYLE.TEXT.grow(), size.y - tall)
	stage.size = Vector2(width, tall)
	stage.position = Vector2((size.x - width) / 2.0, maxf(0.0, size.y - low - tall)).round()
	var safe := safe_area()
	var top := stage.position.y + tall
	var band := Rect2(safe.position.x + MARGIN, top, safe.size.x - MARGIN * 2.0, minf(size.y, safe.end.y) - top)
	next.size = next.get_combined_minimum_size()
	next.position = Vector2(band.get_center().x - next.size.x / 2.0, band.end.y - next.size.y - 4.0).round()
	var wide := minf(band.size.x, 1000.0 * STYLE.TEXT.grow())
	words.position = Vector2(band.get_center().x - wide / 2.0, top + 20.0).round()
	words.size = Vector2(wide, next.position.y - words.position.y)
	marks.position = Vector2(size.x / 2.0, top + 14.0).round()
	queue_redraw()
	stage.queue_redraw()
	marks.queue_redraw()

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), NIGHT)

## One small mark per shot; the one that plays is wide and gold.
func _draw_marks() -> void:
	var x := -(_pages * 20.0 + 12.0) / 2.0
	for i in _pages:
		var wide := 24.0 if i == page else 8.0
		marks.draw_rect(Rect2(x, -4, wide, 8), GOLD if i == page else Color("4f85c9") if i < page else Color("1d3d82"))
		x += wide + 12.0

# ---------------------------------------------------------------- drawing

func _sheet(key: String) -> RefCounted:
	if not _sheets.has(key):
		_sheets[key] = SHEET.read(ROOT % key)
	return _sheets[key]

static func ease_in_out(t: float, from: float, to: float) -> float:
	return smoothstep(from, to, t)

## A frame of a clip with its pivot at `at`, in art pixels of the 480-wide picture.
func _put(key: String, clip: String, at: Vector2, t: float, loops := true, tint := Color.WHITE) -> void:
	var sheet := _sheet(key)
	if sheet == null or not sheet.clips.has(clip):
		return
	var frame := int(SHEET.frame_at(sheet.clips[clip], maxf(0.0, t), loops).x)
	stage.draw_texture_rect_region(
		sheet.texture,
		Rect2(((at - sheet.pivot).round() * _scale) - Vector2(_pan, 0), sheet.cell * _scale),
		sheet.rects[frame],
		tint
	)

func _back(key: String, clip: String, t: float, loops := true) -> void:
	_put(key, clip, ART / 2.0, t, loops)

func _dot(at: Vector2, extent: Vector2, colour: Color) -> void:
	stage.draw_rect(Rect2(at.floor() * _scale - Vector2(_pan, 0), extent * _scale), colour)

func _shade(colour: Color) -> void:
	stage.draw_rect(Rect2(Vector2.ZERO, stage.size), colour)

func _shadow(at: Vector2) -> void:
	for row in range(-2, 3):
		var half: float = [10, 9, 6][absi(row)]
		_dot(at + Vector2(-half, row), Vector2(half * 2, 1), Color(0.08, 0.08, 0.12, 0.28))

## The same number for the same drop every time.
static func _spread(i: int, salt: int, top: float) -> float:
	return fposmod(sin(float(i * 127 + salt * 311)) * 43758.5453, 1.0) * top

func _draw_stage() -> void:
	# The camera moves by whole screen pixels.
	var spare := ART.x * _scale - stage.size.x
	_pan = roundf(spare * (0.5 + 0.5 * look()))
	scene()
	if not reduced:
		# Fades in, in four steps, so it keeps the look of the art.
		var dark := 1.0 - time / FADE
		if dark > 0.0:
			_shade(Color(NIGHT, ceilf(clampf(dark, 0.0, 1.0) * 4.0) / 4.0))

## Shot 1: the camera follows the water down from the snow to the lake, and the cloud back to the mountain.
func _lands() -> void:
	_back("story/intro_lands", "idle_flow", time)
	for i in 9:
		var x := 318.0 + i * 14.0
		var y := 112.0 + _spread(i, 1, 10.0)
		_put("story/intro_wisp", "idle_rise", Vector2(x, y - 26.0), time + i * 0.23)
		_put("story/intro_wisp", "idle_rise", Vector2(x + 7.0, y - 54.0), time + i * 0.31, true, Color(1, 1, 1, 0.6))
	var there := ease_in_out(time, 5.6, 8.8)
	var at := Vector2(lerpf(364.0, 112.0, there), lerpf(30.0, 16.0, there))
	# Rain falls from the cloud on the mountain, and the circle starts again.
	if time > 8.6:
		for i in 26:
			var fallen := _spread(i, 3, 60.0) + time * 62.0
			var y := fposmod(fallen, 62.0)
			if y < (time - 8.6) * 62.0:
				_dot(Vector2(at.x - 38.0 + _spread(i, 2, 76.0), at.y + 12.0 + y), Vector2(1, 4), Color("2c5aa8"))
	var formed := ceilf(ease_in_out(time, 3.6, 5.4) * 5.0) / 5.0
	if formed > 0.0:
		_put("story/intro_cloud", "idle", at, 0.0, true, Color(1, 1, 1, formed))

## Shot 2: the Core flickers and stops; its lamps and its water stop with it.
func _core() -> void:
	var dark := time >= CORE_DARK or (time >= CORE_STOPS and int(time * 12.0) % 3 != 0)
	_back("story/intro_hall", "idle_dark" if dark else "idle_running", time)
	var shake := Vector2(roundf(sin(time * 55.0)), 0) if time >= CORE_STOPS and time < CORE_DARK and not reduced else Vector2.ZERO
	var tint := Color(0.45, 0.47, 0.62) if dark else Color.WHITE
	_put("zone_3/core_drum", "idle_dark" if dark else "idle_running", Vector2(240, 112) + shake, time, true, tint)
	_put("zone_3/core_lamp", "idle_dark" if dark else "idle_lit", Vector2(240, 24) + shake, time, true, tint)
	_put("zone_3/core_wheel", "idle_off" if dark else "idle_locked", Vector2(240, 112) + shake, time, true, tint)
	if time >= CORE_DARK:
		_shade(Color(NIGHT, 0.3 * ease_in_out(time, CORE_DARK, CORE_DARK + 1.5)))

## Shot 3: rain, stream and mill wheel hold still, the fog rises, and the village falls asleep.
func _hush() -> void:
	var held := minf(time, HUSH_AT)
	var hush := ease_in_out(time, HUSH_AT, HUSH_AT + 3.6)
	_back("story/intro_vale", "idle_flow", held)
	var drift := time * 5.0
	_fog("idle_back", drift, (1.0 - hush) * 92.0, Color(1, 1, 1, 0.72))
	for person: Array in VILLAGERS:
		_shadow(person[2])
		if time < HUSH_AT + 0.5:
			_put(person[0], "idle_" + person[1], person[2], time)
		else:
			_put(person[0], "idle_cold_" + person[1], person[2], 0.0)
	for i in 70:
		var y := fposmod(_spread(i, 5, 130.0) + held * 120.0, 134.0) - 4.0
		_dot(Vector2(_spread(i, 4, 480.0) - held * 8.0, y), Vector2(1, 4), Color("c8dcea"))
	_shade(Color(NIGHT, 0.22 * hush))
	_fog("idle_front", -drift * 1.4, (1.0 - hush) * 50.0 + 6.0, Color(1, 1, 1, 0.85))
	if time > HUSH_AT + 2.4:
		for i in VILLAGERS.size():
			var over: Vector2 = VILLAGERS[i][2] + Vector2(13, -40)
			# A dark edge, so the pale letters read on the pale fog.
			for side in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
				_put("story/sleep", "idle_asleep", over + side, time + i * 0.37, true, Color(NIGHT, 1.0))
			_put("story/sleep", "idle_asleep", over, time + i * 0.37)

func _fog(clip: String, drift: float, down: float, tint: Color) -> void:
	var x := fposmod(drift, ART.x)
	for copy in [-1, 0]:
		_put("story/intro_fog", clip, ART / 2.0 + Vector2(x + copy * ART.x, down), 0.0, true, tint)

## Shot 4: the explorer comes to the Professor, warms the frozen fall, and the water runs again.
func _device() -> void:
	if time < THAW_AT:
		_back("story/intro_fall", "idle_frozen", 0.0)
	else:
		var thaw: Dictionary = _sheet("story/intro_fall").clips["to_flow_from_frozen"]
		if time < THAW_AT + float(thaw.length):
			_back("story/intro_fall", "to_flow_from_frozen", time - THAW_AT, false)
		else:
			_back("story/intro_fall", "idle_flow", time)
	_shadow(PROFESSOR)
	_put(
		"cast/scaldwell",
		"success_east" if time > FIRE_END and time < FIRE_END + 1.6 else "explaining_east" if time > 2.2 else "idle_west",
		PROFESSOR,
		time - (FIRE_END if time > FIRE_END else 0.0),
		time <= FIRE_END
	)
	var walk: Dictionary = _sheet("cast/explorer").clips["walk_east"]
	# One walk loop covers 36 pixels (explorer.meta.json), so the boots do not slide.
	var at := EXPLORER_STOP - Vector2(maxf(0.0, WALK_END - time) * 36.0 / float(walk.length), 0)
	_shadow(at)
	if time < WALK_END:
		_put("cast/explorer", "walk_east", at, time)
	elif time < FIRE_AT:
		_put("cast/explorer", "aim_east", at, time - WALK_END, false)
	elif time < FIRE_END:
		_put("cast/explorer", "fire_east", at, time)
		_beam(at + Vector2(12, -18), HIT)
	else:
		_put("cast/explorer", "holster_east", at, time - FIRE_END, false)
	# The Hush backs away from moving water.
	_fog("idle_front", time * 4.0, 18.0 + 60.0 * ease_in_out(time, THAW_AT, THAW_AT + 3.5), Color(0.72, 0.8, 0.92, 0.9))

## The warm beam: a bright core, long dashes that travel along it, and sparks where it lands.
func _beam(from: Vector2, to: Vector2) -> void:
	var reach := from.lerp(to, clampf((time - FIRE_AT) / 0.25, 0.0, 1.0)) if not reduced else to
	var step := 0 if reduced else int(time * 40.0)
	for x in range(int(from.x), int(reach.x)):
		_dot(Vector2(x, from.y - 1), Vector2(1, 3), Color("d9741f") if posmod(x - step, 9) < 6 else Color("f5b23c"))
		_dot(Vector2(x, from.y), Vector2(1, 1), Color("fff0a3"))
	if reach.x >= to.x - 1.0:
		for i in 8:
			var turn := i * TAU / 8.0 + float(step / 6) * 0.4
			_dot(
				to + Vector2.from_angle(turn) * (3.0 + float((step / 4 + i) % 5)),
				Vector2(1, 1),
				Color("fff0a3") if i % 2 == 0 else Color("f5b23c")
			)
