class_name DockAssembly
extends "res://Scripts/World/Zone1/Stillwater/stillwater_assembly.gd"
## Z1L6 Frozen Dock: the dock's saved parts.
##   harbour/ice   solid, liquid                    the harbour ice in front of the dock gate
##   dock/gate     closed, open                     the two gate leaves, worked by the hand wheel on the south quay
##   dock/basin    dry, full, frozen                the dry dock: its floor, the harbour water in it, or that water
##   frozen
##   dock/boat     blocks, floating, held           Finn's boat: on its keel blocks, afloat, or fast in ice
## Their pictures are pixel sheets drawn by dock_works.gd; the kit sprites here only hold the places, on the south quay
## beside the water they stand for. The device targets are made by frozen_dock_world.gd.

const LAYOUT = preload("res://Scripts/World/Zone1/FrozenDock/dock_layout.gd")

static func holders() -> Dictionary:
	return {"harbour": LAYOUT.at(508.8, 112.0), "gate": LAYOUT.at(509.3, 111.8), "basin": LAYOUT.at(505.5, 111.6),
		"boat": LAYOUT.at(504.8, 111.6)}

## The level's parts as data, for puzzle_assembly.gd: where each one stands, its states and its pictures.
static func definition(points: Dictionary) -> Dictionary:
	var origin: Vector2 = points.origin
	var at := holders()
	var harbour := spread(
		"harbour",
		at.harbour,
		[placed(held("ice", 0.4, {"phase": "solid"}, ["solid", "liquid"]), at.harbour, origin)]
	)
	var dock := spread("dock", at.basin, [
		placed(held("gate", 0.4, {"phase": "closed"}, ["closed", "open"]), at.gate, origin),
		placed(held("basin", 0.4, {"phase": "dry"}, ["dry", "full", "frozen"]), at.basin, origin),
		placed(held("boat", 0.4, {"phase": "blocks"}, ["blocks", "floating", "held"]), at.boat, origin)])
	return {"subregion": "Z1L6", "assemblies": [harbour, dock], "items": {}, "actions": {}, "targets": {},
		"guide_topics": ["melting", "freezing"]}
