class_name MillGuidePreview
extends Control
## The moving example in the Mill's Guide. It touches nothing in the real level. "melting" shows the three lumps of
## race ice melting nearest the wheel first; "balance" (kept as the topic's name) shows the sluice hinges thawing and
## the gate rising.

const SHEET = preload("res://Scripts/World/Art/prop_sheet.gd")

signal narrated(text: String)
var topic := "melting"
var playing := true
var elapsed := 0.0
var textures: Dictionary = {}
var sheets: Dictionary = {}
var _caption := ""

func _ready() -> void:
	custom_minimum_size = Vector2(0, 220)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var catalog: Dictionary = JSON.parse_string(
		FileAccess.get_file_as_string("res://assets/zones/zone_1/world_v1/kit_catalog.json")
	)
	for entry in catalog.entries:
		if entry.id.begins_with("bell_"):
			textures[entry.id] = load(entry.path)
	for id in ["race_ice", "sluice"]:
		sheets[id] = SHEET.read("res://assets/pixel_v1/world/mill_" + id)
	sheets.wheel = SHEET.read("res://assets/pixel_v1/demos/wheel")
	replay()

func replay() -> void:
	elapsed = 0
	playing = true
	queue_redraw()

func toggle_playback() -> void:
	playing = not playing

func _process(delta: float) -> void:
	if not playing:
		return
	elapsed += delta
	if elapsed >= 12:
		replay()
	var caption := ""
	if topic == "resonance":
		caption = "Ring low, then middle, then high. The shaking cracks the bridge ice. The pieces are still ice: nothing melted."
	elif topic == "balance":
		caption = "Thermal on each hinge: the ice melts, the iron stays solid. Then turn the crank."
	else:
		caption = "Thermal melts the race ice. Melt the lump nearest the wheel first, so the water can drain."
	if caption != _caption:
		_caption = caption
		narrated.emit(caption)
	queue_redraw()

func _texture(id: String, at: Vector2, extent := Vector2(130, 130)) -> void:
	if not textures.has(id):
		return
	draw_texture_rect(textures[id], Rect2(at, extent), false)

## One still frame of a sheet state, its pivot at foot, drawn at scale.
func _sheet(id: String, state: String, foot: Vector2, scale := 1.0) -> void:
	var sheet: RefCounted = sheets.get(id)
	if sheet == null:
		return
	var pose: Dictionary = sheet.pose(state)
	if pose.is_empty():
		return
	var frame: int = pose.frames[int(elapsed * 4) % pose.frames.size()]
	draw_texture_rect_region(sheet.texture, Rect2(foot - sheet.pivot * scale, sheet.cell * scale), sheet.rects[frame])

func _draw() -> void:
	draw_style_box(_panel(), Rect2(Vector2.ZERO, size))
	if topic == "resonance":
		for i in range(3):
			_texture(
				["bell_low", "bell_mid", "bell_high"][i] + ("_played" if elapsed > i + 1 else "_idle"),
				Vector2(size.x * (.1 + i * .28), 25),
				Vector2(110, 150)
			)
	elif topic == "balance":
		var state := "frozen" if elapsed < 3 else (
			"thawed_a" if elapsed < 5 else ("thawed" if elapsed < 7 else "raised")
		)
		_sheet("sluice", state, Vector2(size.x * .5, size.y * .8), 1.5)
	else:
		# The wheel on the left; lump 1 beside it melts first, then 2, then 3.
		var water := Rect2(10, size.y * .35, size.x - 20, size.y * .5)
		draw_rect(water, Color("2f8fa6"))
		_sheet("wheel", "turn" if elapsed >= 9.5 else "stopped", Vector2(size.x * .12, size.y * .7))
		for i in 3:
			var start := 1.0 + i * 3.0
			var t := elapsed - start
			var state := "frozen" if t < 0 else ("melting_early" if t < 1 else ("melting_late" if t < 2 else "clear"))
			_sheet("race_ice", state, Vector2(size.x * (.32 + i * .24), water.get_center().y), .5)

func _panel() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color("e5e8dc")
	style.set_corner_radius_all(8)
	return style
