extends "res://Scripts/World/Zone1/stillwater_assembly.gd"
## Z2L4 Returning Stream (ADV-05, 7 December 2026, from adv-09/puzzles.md): the solar still's saved parts.
##   still/shade    closed, open       the wooden sun shade over the still
##   still/spring   off, on            the cold spring's tap: on, cold water runs over the glass roof
##   stream/bed     dry, running       the stream below Finn's dam
##   stream/dam     shut, open         Finn's dam: he opens it himself when the stream is back
## The pond's shimmer, the drops on the glass and the trough's water are not saved: they follow from the shade and the
## tap, and start again from the start of their timings after a load. Their pictures are pixel sheets drawn by
## still_works.gd; the kit sprites here only hold the places. Replaces the 2026 stream circuit (inlet, basin, channel
## cover and fitting, shutter, warm plate, tank, water lift and its exit control).
## A part needs ground under it, and the bed and the dam stand in the stream: their saved parts are held on the west
## bank, beside C1 (as the Frozen Mill's pool is held on its pier).
const LAYOUT = preload("res://Scripts/World/Zone2/still_layout.gd")
const STREAM_HOLD := Vector2(-34, 0)

static func definition(points: Dictionary) -> Dictionary:
	var origin: Vector2 = points.origin
	var at: Dictionary = LAYOUT.PLACES
	var still := spread("still", at.still, [
		placed(held("shade", 0.4, {"phase":"closed"}, ["closed", "open"]), at.shade, origin),
		placed(held("spring", 0.4, {"phase":"off"}, ["off", "on"]), at.tap, origin)])
	var hold: Vector2 = at.C1 + STREAM_HOLD
	var stream := spread("stream", hold, [
		placed(held("bed", 0.4, {"phase":"dry"}, ["dry", "running"]), hold, origin),
		placed(held("dam", 0.4, {"phase":"shut"}, ["shut", "open"]), hold + Vector2(0, 14), origin)])
	return {"subregion":"Z2L4", "assemblies":[still, stream], "items":{}, "actions":{}, "targets":{},
		"guide_topics":["return_circuit"]}
