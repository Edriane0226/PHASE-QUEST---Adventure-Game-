class_name PuzzleFeedback
extends Node
## A right step and a wrong try look and sound different. Each level's _think(line) hands its line here
## (world.puzzle_feedback.said(line)). The table (Scripts/Content/Learning/feedback_lines.gd) says whether the line is a right
## step, a wrong try or information. Right: a short rising chime and a small sparkle over the explorer's head. Wrong: a
## soft falling two-note sound and a small "?" (the line itself says why). Information: nothing new. The HUD reads
## kind_on_line() to mark and tint the feedback line. Reduced Effects: the mark is one still frame for a second, with no
## motion; sound and text are the same. Nothing here changes a puzzle, a state or a save.

const LINES := preload("res://Scripts/Content/Learning/feedback_lines.gd")
const SHEET := preload("res://Scripts/World/Art/prop_sheet.gd")

const BASE := "res://assets/pixel_v1/world/feedback_pop"
const CUES := {"right": "right", "wrong": "not_yet"}

## The sheet's clip for each kind (clip names follow the art standard: "success" for a right step).
const CLIPS := {"right": "success", "wrong": "wrong"}

## Seconds a still mark stays under Reduced Effects, and the fade at the end of either.
const STILL := 1.0
const FADE := 0.25

## Where the mark sits: beside the head, not over it, because the thought bubble's tail points at the top of the head.
## SIDE: world pixels right of the explorer's centre to the middle of the mark; DROP: world pixels from the top of the
## drawn frame down to the foot of the mark.
const SIDE := 20.0
const DROP := 12.0

## The last marks shown, newest last, for the checks: {"kind", "line", "still", "level", "at" (msec)}.
const KEEP := 20

var world: Node
var sheet: RefCounted
var pop: Sprite2D
var line := ""
var kind := ""
var shown: Array = []
var _clip: Dictionary = {}
var _time := 0.0
var _length := 0.0

## Connects this object to the parts of the game it works with. Call it once, before use.
func bind(host: Node) -> void:
	world = host
	sheet = SHEET.read(BASE)
	_make_pop()

## The mark rides on the explorer; a new explorer (a level rebuilt) takes a new one.
func _make_pop() -> void:
	pop = Sprite2D.new()
	pop.name = "FeedbackPop"
	pop.centered = false
	pop.region_enabled = true
	pop.visible = false
	pop.z_index = 30
	pop.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if sheet != null:
		pop.texture = sheet.texture

## A level's line was put on the feedback line. Returns its kind ("" for information).
func said(text: String) -> String:
	line = text
	kind = LINES.kind(str(world.get("active_subregion_id")), text)
	if kind.is_empty():
		return kind
	var audio: Node = get_node_or_null("/root/GameAudio")
	if audio:
		audio.play(CUES[kind])
	_show(kind)
	return kind

## The kind of the line the HUD shows now: the mark goes away with the line.
func kind_on_line() -> String:
	if not is_instance_valid(world) or world.input_adapter == null:
		return ""
	return kind if not line.is_empty() and world.input_adapter.feedback == line else ""

func reduced() -> bool:
	var store: Node = get_node_or_null("/root/PlayerSave")
	return store != null and bool(store.data.get("extras", {}).get("level1_reduced_effects", false))

func _show(which: String) -> void:
	var still := reduced()
	shown.append(
		{
			"kind": which,
			"line": line,
			"still": still,
			"level": str(world.get("active_subregion_id")),
			"at": Time.get_ticks_msec()
		}
	)
	if shown.size() > KEEP:
		shown.pop_front()
	if sheet == null or not is_instance_valid(world.player):
		return
	if not is_instance_valid(pop):
		_make_pop()
	_clip = sheet.clips.get(CLIPS[which] + ("_still" if still else ""), {})
	if _clip.is_empty():
		return
	_length = STILL if still else _clip.length
	_time = 0.0
	if pop.get_parent() != world.player:
		if pop.get_parent():
			pop.get_parent().remove_child(pop)
		world.player.add_child(pop)
	pop.visible = true
	pop.modulate.a = 1.0
	_place()
	_frame()

func _process(delta: float) -> void:
	if not is_instance_valid(pop) or not pop.visible:
		return
	_time += delta
	if _time >= _length + FADE:
		pop.visible = false
		return
	pop.modulate.a = 1.0 if _time < _length else 1.0 - (_time - _length) / FADE
	_place()
	_frame()

func _frame() -> void:
	var at: Vector2 = SHEET.frame_at(_clip, minf(_time, _clip.length), false)
	pop.region_rect = sheet.rects[int(at.x)]
	pop.offset = -sheet.pivot

## Beside the head: the explorer's drawn frame, as the HUD finds it for thoughts (world_input.gd).
func _place() -> void:
	var sprite: Variant = world.player.get("animated_sprite")
	var top := -40.0
	if sprite is AnimatedSprite2D and sprite.sprite_frames != null:
		var frame: Texture2D = sprite.sprite_frames.get_frame_texture(sprite.animation, sprite.frame)
		var height: float = (frame.get_height() if frame else 80.0) * absf(sprite.scale.y)
		top = sprite.position.y - height * 0.4
	pop.position = Vector2(SIDE, top + DROP).round()

func _exit_tree() -> void:
	if is_instance_valid(pop) and pop.get_parent() == null:
		pop.free()
