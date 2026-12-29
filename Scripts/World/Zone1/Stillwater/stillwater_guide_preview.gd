class_name StillwaterGuidePreview
extends Control
## The moving example in Stillwater's Guide. It touches nothing in the real level.

const EXPOSURE = preload("res://Scripts/World/Device/phase_device_exposure.gd")
const SHEET = preload("res://Scripts/World/Art/prop_sheet.gd")

signal narrated(text: String)
const POOL := "res://assets/pixel_v1/zone_1/pool"
var _pool: RefCounted
var topic := "freezing"
var elapsed := 0.0
var playing := true
var simulation = EXPOSURE.new()
var _caption := ""

func _ready() -> void:
	custom_minimum_size = Vector2(0, 220)
	replay()

func replay() -> void:
	elapsed = 0
	playing = true
	simulation.configure(
		{
			"id": "stillwater_preview",
			"zone": "melting_and_freezing",
			"level": 3,
			"material": "water",
			"process": "melting" if topic == "melting" else "freezing",
			"allowed_modes": ["thermal" if topic == "melting" else "cryo"],
			"required_exposure": 3.0,
			"max_range": 100.0,
			"required_flags": []
		}
	)
	queue_redraw()

func toggle_playback() -> void:
	playing = not playing

func _process(delta: float) -> void:
	if not playing:
		return
	elapsed += delta
	if elapsed > 10:
		replay()
	var melt: bool = topic == "melting"
	var mode: String = "thermal" if melt else "cryo"
	var process: String = "melting" if melt else "freezing"
	if elapsed > 2 and simulation.outcome().is_empty():
		simulation.advance(
			delta,
			mode,
			{
				"version": 1,
				"unlocked_modes": {mode: true},
				"learned_capabilities": {process: true},
				"selected_mode": mode
			},
			{
				"material": "water",
				"state": "solid" if melt else "liquid",
				"amount": 1.0,
				"phase_region": process,
				"heat_flow": "in" if melt else "out"
			},
			{}
		)
	var caption: String = "Thermal adds heat: the ice bridge melts back into liquid water. It is still water." if melt else "Still water loses heat and freezes into solid ice, from the edges to the middle. Moving water carries thin ice away."
	if _caption != caption:
		_caption = caption
		narrated.emit(caption)
	queue_redraw()

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color("dce5df"))
	var solid: bool = not simulation.outcome().is_empty()
	var melt: bool = topic == "melting"
	if _pool == null:
		_pool = SHEET.read(POOL)
	var clip: String = ("idle_still" if solid else "idle_frozen") if melt else (
		"idle_frozen" if solid else ("to_frozen_from_still" if simulation.exposure() > 0 else "idle_still")
	)
	if _pool != null and _pool.clips.has(clip):
		var piece: Dictionary = _pool.clips[clip]
		var frame := int(
			SHEET.frame_at(
				piece,
				simulation.exposure() if clip.begins_with("to_") else elapsed,
				not clip.begins_with("to_")
			).x
		)
		draw_texture_rect_region(_pool.texture, Rect2(size.x * .5 - 120, 40, 240, 112), _pool.rects[frame])
	var from := Vector2(size.x * .5 + 25, 70)
	var to := from + Vector2(65, 0)
	if melt:
		var swap := from
		from = to
		to = swap
	draw_line(from, to, Color("be783d") if melt else Color("398aaa"), 4)
	draw_line(
		to,
		to + Vector2(-12, -8) if not melt else to + Vector2(12, -8),
		Color("be783d") if melt else Color("398aaa"),
		4
	)
