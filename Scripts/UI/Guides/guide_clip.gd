class_name GuideClip
extends "res://Scripts/UI/Guides/demo_stage.gd"
## The moving picture at the top of a Guide: plays a clip of Scripts/Content/Learning/guide_clips.gd in a loop and says the
## caption that goes with each part. Under Reduced Effects it shows one still for each caption instead.
signal narrated(text: String)

## Seconds each still stays under Reduced Effects.
const STILL := 5.0
var playing := true
var elapsed := 0.0
var _step := -1

func setup(value: Dictionary) -> Control:
	load_clip(value)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(0, (float(clip.size[1]) + 4) * 2)
	return self

func _ready() -> void:
	replay()

func replay() -> void:
	elapsed = 0.0
	playing = true
	_step = -1
	_pose()

func toggle_playback() -> void:
	playing = not playing

func _process(delta: float) -> void:
	if not playing:
		return
	elapsed += delta
	_pose()

func _pose() -> void:
	var captions: Array = clip.captions
	var step := 0
	if reduced:
		step = int(elapsed / STILL) % captions.size()
		time = float(captions[step][1])
	else:
		time = fposmod(elapsed, float(clip.length))
		while step + 1 < captions.size() and time >= float(captions[step + 1][0]):
			step += 1
	if step != _step:
		_step = step
		narrated.emit(str(captions[step][2]))
	queue_redraw()
