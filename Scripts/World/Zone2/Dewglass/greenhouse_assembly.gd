class_name GreenhouseAssembly
extends "res://Scripts/World/Zone1/Stillwater/stillwater_assembly.gd"
## Z2L3 Dewglass Greenhouse: the greenhouse's saved parts.
##   greenhouse/pane   warm, cool, drops      the window in the back wall: cool is the mist (and Finn's handprint),
##                                            drops are the drops running down into the gutter
##   greenhouse/can    empty, half, full      the watering can (the item "can" says where it is)
##   greenhouse/bed    dry, watered           the plant bed
##   shed/pane         idle                   the shed's window, in the hot dry air from the stove: it never dews
## The can (item "can") stands under the gutter's spout, is in the explorer's hands, or stands by the bed once poured.
## Their pictures are pixel sheets drawn by greenhouse_works.gd; the kit sprites here only hold the places. Replaces the
## 2026 dewglass courts (humid-air feed, pane, dew cup, gutter, elbow, tank, cooling jacket, cartridge and latch).

const LAYOUT = preload("res://Scripts/World/Zone2/Dewglass/greenhouse_layout.gd")

const ITEM := "can"
const UNDER_SPOUT := "world:greenhouse/spout"
const AT_BED := "installed:greenhouse/bed"
const OWNERS := [UNDER_SPOUT, AT_BED, "player"]

## The level's parts as data, for puzzle_assembly.gd: where each one stands, its states and its pictures.
static func definition(points: Dictionary) -> Dictionary:
	var origin: Vector2 = points.origin
	var at: Dictionary = LAYOUT.PLACES
	var can := held("can", 0.4, {"phase": "empty"}, ["empty", "half", "full"])
	can.item_id = ITEM
	var house := spread("greenhouse", at.pane, [
		placed(held("pane", 0.4, {"phase": "warm"}, ["warm", "cool", "drops"]), at.pane, origin),
		placed(held("spout", 0.4, {"phase": "idle"}, ["idle"]), at.spout, origin),
		placed(can, at.can, origin),
		placed(held("bed", 0.4, {"phase": "dry"}, ["dry", "watered"]), at.bed, origin)])
	var shed := spread("shed", at.shed_pane, [
		placed(held("pane", 0.4, {"phase": "idle"}, ["idle"]), at.shed_pane, origin)])
	return {"subregion": "Z2L3", "assemblies": [house, shed],
		"items": {ITEM: {"source": "greenhouse/can", "initial_owner": UNDER_SPOUT}},
		"actions": {}, "targets": {}, "guide_topics": ["condensation"]}
