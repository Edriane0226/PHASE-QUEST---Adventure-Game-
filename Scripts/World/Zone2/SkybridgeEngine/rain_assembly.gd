class_name RainAssembly
extends "res://Scripts/World/Zone1/Stillwater/stillwater_assembly.gd"
## Z2L6 Skybridge Engine: the rain tower's saved parts.
##   tower/fire    cold, burning     the fire under the copper pan: Thermal lights it, Cryo puts it out
##   tower/snow    idle              the old snow in the shade of the north rocks, where the basket starts
##   tower/cap     warm              the cold cap on the tower's top; the basket set in it makes it cold
##   tower/basket  full              the snow basket (the item "basket" says where it is)
## The basket (item "basket") stands on the snow, is in the explorer's hands, or is in the cap. The steaming, the vapour
## rising, the cloud, the rain and the pools are not saved: they follow from these and from "solved", and start again
## from the start of their timings after a load. Their pictures are pixel sheets drawn by rain_works.gd; the kit sprites
## here only hold the places. A part needs ground under it: the four are held on the open hilltop beside C1, clear of
## the tower.

const LAYOUT = preload("res://Scripts/World/Zone2/SkybridgeEngine/rain_layout.gd")

const REGION := "Z2L6"
const ITEM := "basket"
const ON_SNOW := "world:tower/snow"
const IN_CAP := "installed:tower/cap"
const OWNERS := [ON_SNOW, IN_CAP, "player"]
const HOLD := Vector2(-40, 0)

## The level's parts as data, for puzzle_assembly.gd: where each one stands, its states and its pictures.
static func definition(points: Dictionary) -> Dictionary:
	var origin: Vector2 = points.origin
	var hold: Vector2 = LAYOUT.PLACES.C1 + HOLD
	var basket := held("basket", 0.4, {"phase": "full"}, ["full"])
	basket.item_id = ITEM
	var tower := spread("tower", hold, [
		placed(held("fire", 0.4, {"phase": "cold"}, ["cold", "burning"]), hold, origin),
		placed(held("snow", 0.4, {"phase": "idle"}, ["idle"]), hold + Vector2(0, 14), origin),
		placed(held("cap", 0.4, {"phase": "warm"}, ["warm"]), hold + Vector2(0, 28), origin),
		placed(basket, hold + Vector2(0, 42), origin)])
	return {"subregion": REGION, "assemblies": [tower],
		"items": {ITEM: {"source": "tower/basket", "initial_owner": ON_SNOW}},
		"actions": {}, "targets": {}, "guide_topics": ["skybridge"]}
