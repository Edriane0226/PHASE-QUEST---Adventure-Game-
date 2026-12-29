class_name OrchardAssembly
extends "res://Scripts/World/Zone1/Stillwater/stillwater_assembly.gd"
## Z2L2 Drying Orchard: the orchard's saved parts.
##   orchard/trough       idle                 the water trough, where the wet belt soaks
##   orchard/belt         wet, damp, dry       the canvas drive belt (the item "belt" says where it is)
##   orchard/line_crest   idle                 the clothes line on the sunny, windy crest
##   orchard/line_still   idle                 the clothes line in the sunny hollow, out of the wind
##   orchard/line_shade   idle                 the clothes line in the shade, in the wind
##   orchard/windmill     turning, driving     the windmill; it drives the gate only with a dry belt on its pulley
##   orchard/gate         closed, open         the harvest gate across the trail to the exit
## The belt (item "belt") lies in the trough, hangs on a line, is fitted to the windmill's pulley or is in the
## explorer's hands. Their pictures are pixel sheets drawn by orchard_works.gd; the kit sprites here only hold the
## places.

const LAYOUT = preload("res://Scripts/World/Zone2/DryingOrchard/orchard_layout.gd")

const ITEM := "belt"
const IN_TROUGH := "world:orchard/trough"
const ON_PULLEY := "installed:orchard/windmill"
const ON_LINE := {"line_crest": "installed:orchard/line_crest", "line_still": "installed:orchard/line_still",
	"line_shade": "installed:orchard/line_shade"}
const OWNERS := [IN_TROUGH, ON_PULLEY, "installed:orchard/line_crest", "installed:orchard/line_still",
	"installed:orchard/line_shade", "player"]

## The level's parts as data, for puzzle_assembly.gd: where each one stands, its states and its pictures.
static func definition(points: Dictionary) -> Dictionary:
	var origin: Vector2 = points.origin
	var at: Dictionary = LAYOUT.PLACES
	var belt := held("belt", 0.4, {"phase": "wet"}, ["wet", "damp", "dry"])
	belt.item_id = ITEM
	var orchard := spread("orchard", at.trough, [
		placed(held("trough", 0.4, {"phase": "idle"}, ["idle"]), at.trough, origin),
		placed(belt, at.trough + Vector2(0, 6), origin),
		placed(held("line_crest", 0.4, {"phase": "idle"}, ["idle"]), at.line_crest, origin),
		placed(held("line_still", 0.4, {"phase": "idle"}, ["idle"]), at.line_still, origin),
		placed(held("line_shade", 0.4, {"phase": "idle"}, ["idle"]), at.line_shade, origin),
		placed(held("windmill", 0.4, {"phase": "turning"}, ["turning", "driving"]), at.wheels, origin),
		placed(held("gate", 0.4, {"phase": "closed"}, ["closed", "open"]), at.gate, origin)])
	return {"subregion": "Z2L2", "assemblies": [orchard],
		"items": {ITEM: {"source": "orchard/belt", "initial_owner": IN_TROUGH}},
		"actions": {}, "targets": {}, "guide_topics": ["vaporization"]}
