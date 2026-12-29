class_name CoreAssembly
extends "res://Scripts/World/Zone1/Stillwater/stillwater_assembly.gd"
## Z3L6 Phaseworks Core: the Core's saved parts.
##   core/cartridge  liquid, frozen   the frost cartridge's water (the item "cartridge" says where it is)
##   core/stand      idle             the cold stand, where the cartridge starts
##   core/cradle     idle             the Core's cradle; the cartridge fitted in it
##   core/lamp       dark, lit        the sun lamp; lit only at the Solve
## The cartridge (item "cartridge") is on its stand as water until the Solve, then frozen in the cradle (the water wheel
## freezes it at its last gate; it is never carried, so the owner "player" is not used). The Core starting is never
## saved. Their pictures are pixel sheets drawn by core_works.gd; the kit sprites here only hold the places.
##
## A part needs ground under it: they are held on the open plain east of the cable, clear of the walk.

const LAYOUT = preload("res://Scripts/World/Zone3/PhaseworksCore/core_layout.gd")

const REGION := "Z3L6"
const ITEM := "cartridge"
const ON_STAND := "world:core/stand"
const IN_CRADLE := "installed:core/cradle"
const OWNERS := [ON_STAND, IN_CRADLE, "player"]
const HOLD := Vector2(16820, 4440)

## The level's parts as data, for puzzle_assembly.gd: where each one stands, its states and its pictures.
static func definition(points: Dictionary) -> Dictionary:
	var origin: Vector2 = points.origin
	var cartridge := held("cartridge", 0.4, {"phase": "liquid"}, ["liquid", "frozen"])
	cartridge.item_id = ITEM
	var core := spread("core", HOLD, [
		placed(cartridge, HOLD, origin),
		placed(held("stand", 0.4, {"phase": "idle"}, ["idle"]), HOLD + Vector2(0, 14), origin),
		placed(held("cradle", 0.4, {"phase": "idle"}, ["idle"]), HOLD + Vector2(0, 28), origin),
		placed(held("lamp", 0.4, {"phase": "dark"}, ["dark", "lit"]), HOLD + Vector2(0, 42), origin)])
	return {"subregion": REGION, "assemblies": [core],
		"items": {ITEM: {"source": "core/cartridge", "initial_owner": ON_STAND}},
		"actions": {}, "targets": {}, "introductions": [], "guide_topics": ["core"]}
