class_name PhaseDeviceTargetCue
extends Node2D
## The marks around a target: reach, progress and a short caption. It is not the beam, and it decides nothing.

const TEXT := preload("res://Scripts/UI/Theme/text_size.gd")
const FONT = preload("res://assets/fonts/InterfaceSans.tres")

## Each mode's badge, the last cell of its effect sheet (tools/art/pixel_v1/build_effects.lua).
const BADGES := {
	"thermal": preload("res://assets/pixel_v1/effects/thermal.png"),
	"cryo": preload("res://assets/pixel_v1/effects/cryo.png")
}
const BADGE_CELL := Rect2(48, 96, 48, 48) # frame 17, 8 frames a row
const COLORS := {"thermal": Color("e6a34a"), "cryo": Color("80cce8"), "lens": Color("d6e489")}
var model: Dictionary = {}
var caption_layout: Callable
var caption_rect := Rect2()
var caption_exclusions: Array[Rect2] = []

func present(value: Dictionary) -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	model = value
	queue_redraw()

## The world is shown at twice its size, so this reads as SMALL.
func _px() -> int:
	return TEXT.of(TEXT.SMALL / 2.0)

func _caption(value: String, at: Vector2, color: Color) -> void:
	if value.is_empty():
		return
	var extent := FONT.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, _px())
	var baseline := at - Vector2(extent.x / 2, 0)
	if caption_layout.is_valid():
		var canvas := get_global_transform_with_canvas()
		var scale := canvas.get_scale().abs()
		# Keep text clear of the explorer and selected sample as well as HUD.
		caption_exclusions = [Rect2(canvas * model.actor - Vector2(14, 35) * scale, Vector2(28, 40) * scale)]
		if model.get("target", false):
			var radius: float = model.radius + 5
			caption_exclusions.append(
				Rect2(canvas * model.point - Vector2.ONE * radius * scale, Vector2.ONE * radius * 2 * scale)
			)
		var position: Vector2 = caption_layout.call(canvas * at, extent * scale, caption_exclusions)
		caption_rect = Rect2(position, extent * scale)
		baseline = canvas.affine_inverse() * (position + Vector2(0, FONT.get_ascent(_px()) * scale.y))
	draw_string_outline(FONT, baseline, value, HORIZONTAL_ALIGNMENT_LEFT, -1, _px(), 3, Color("172b3b"))
	draw_string(FONT, baseline, value, HORIZONTAL_ALIGNMENT_LEFT, -1, _px(), color)

## One art pixel, snapped to the world grid: the cue is drawn in hard pixels, never smoothed.
func _dot(at: Vector2, color: Color, size := 1.0) -> void:
	draw_rect(Rect2((at - Vector2.ONE * (size - 1) * 0.5).round(), Vector2.ONE * size), color)

func _draw() -> void:
	caption_rect = Rect2()
	if model.is_empty():
		return
	var origin: Vector2 = model.origin
	var facing: Vector2 = model.facing
	var reach: float = model.range
	var angle := facing.angle()
	var tint: Color = COLORS.get(model.mode, Color("e6cf99"))
	var sector := PackedVector2Array([origin.round()])
	for step in 17:
		sector.append(
			(origin + Vector2.from_angle(angle - deg_to_rad(30) + step * deg_to_rad(60) / 16) * reach).round()
		)
	draw_colored_polygon(sector, Color(tint, 0.045))
	# The reach: a dotted arc, one pixel every 3 along it, and short edge ticks.
	var dots := int(reach * deg_to_rad(60) / 3.0)
	for k in dots + 1:
		_dot(origin + Vector2.from_angle(angle - deg_to_rad(30) + k * deg_to_rad(60) / maxf(1, dots)) * reach, tint)
	for edge in [-1, 1]:
		var direction := facing.rotated(edge * deg_to_rad(30))
		for k in 6:
			_dot(origin + direction * (reach - k), tint)
	# Aimed by the player: a dashed line on the ground along the aim, 2-pixel marks every 4 with a 1-pixel shadow.
	if model.get("aiming", false):
		var length := int(reach)
		for k in range(8, length, 4):
			_dot(origin + facing * k + Vector2(0, 1), Color("172b3b"), 2)
			_dot(origin + facing * k, tint if model.get("shot", false) else Color("fff0c7"), 2)
	if model.get("target", false):
		var at: Vector2 = model.point
		var radius: float = model.radius
		for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
			var vertex := (at + corner * radius).round()
			for segment: Vector2 in [Vector2(-corner.x * 6, 0), Vector2(0, -corner.y * 6)]:
				draw_rect(
					Rect2(vertex.min(vertex + segment) - Vector2.ONE, (segment.abs() + Vector2.ONE * 3)),
					Color("172b3b")
				)
			for segment: Vector2 in [Vector2(-corner.x * 6, 0), Vector2(0, -corner.y * 6)]:
				draw_rect(Rect2(vertex.min(vertex + segment), segment.abs() + Vector2.ONE), Color("fff0c7"))
		# The mode badge sits off the bracket's top right corner, its 48x48 cell centred there.
		if BADGES.has(model.mode):
			draw_texture_rect_region(
				BADGES[model.mode],
				Rect2((at + Vector2(radius + 8, -radius - 8)).round() - Vector2(24, 24), Vector2(48, 48)),
				BADGE_CELL
			)
		var progress: float = clampf(model.get("progress", 0.0), 0, 1)
		if progress > 0:
			var marks := int((radius + 3) * TAU / 2.0)
			for k in int(marks * progress):
				_dot(at + Vector2.from_angle(-PI / 2 + TAU * k / maxf(1, marks)) * (radius + 3), tint)
		# What the device is doing to the target and how far the change has come. Never a distance: it read as health.
		var verb: String = {"thermal": "HEATING", "cryo": "COOLING"}.get(model.mode, "WORKING")
		var hint: String = model.get("hint", "HOLD FIRE")
		_caption(
			"%s %d%%" % [verb, floori(progress * 100)] if model.active else (
				"IN RANGE · " + hint if progress <= 0 else "IN RANGE · %d%%" % floori(progress * 100)
			),
			at + Vector2(0, -radius - 8),
			tint
		)
	else:
		_caption(model.get("status", "NO TARGET"), origin + Vector2(0, 52), Color("fff0c7"))
