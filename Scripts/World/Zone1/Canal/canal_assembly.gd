class_name CanalAssembly
extends "res://Scripts/World/Zone1/Stillwater/stillwater_assembly.gd"
## Z1L4 Two-State Canal: the canal's saved parts.
##   intake/plug    solid, liquid                    the block of ice in the basin's mouth (liquid: melted and gone)
##   fork/board     out, village, road               the sluice board at the fork, and the mouth it stands in
##   village/water  dry, flowing, still, frozen      the channel to the waterwheel
##   village/wheel  stopped, turning                 the waterwheel by the village
##   road/water     dry, flowing, still, frozen      the channel under the village road, ending at a low wall
## Their pictures are pixel sheets drawn by canal_waterworks.gd; the kit sprites here only hold the places, on ground
## beside the water they stand for. The device targets are made by canal_world.gd.
## Where each part is held: on ground beside its water.
const HOLDERS := {
	"plug": Vector2(7100, 4225), "board": Vector2(7160, 4280), "village": Vector2(6880, 4250),
	"road": Vector2(7200, 4300), "wheel": Vector2(6990, 4470),
}
const WATER := ["dry", "flowing", "still", "frozen"]

## The level's parts as data, for puzzle_assembly.gd: where each one stands, its states and its pictures.
static func definition(points: Dictionary) -> Dictionary:
	var origin: Vector2 = points.origin
	var at := HOLDERS
	var intake := spread(
		"intake",
		at.plug,
		[placed(held("plug", 0.4, {"phase": "solid"}, ["solid", "liquid"]), at.plug, origin)]
	)
	var fork := spread(
		"fork",
		at.board,
		[placed(held("board", 0.4, {"phase": "out"}, ["out", "village", "road"]), at.board, origin)]
	)
	var village := spread("village", at.village, [
		placed(held("water", 0.4, {"phase": "dry"}, WATER), at.village, origin),
		placed(held("wheel", 0.4, {"phase": "stopped"}, ["stopped", "turning"]), at.wheel, origin)])
	var road := spread("road", at.road, [placed(held("water", 0.4, {"phase": "dry"}, WATER), at.road, origin)])
	return {"subregion": "Z1L4", "assemblies": [intake, fork, village, road], "items": {}, "actions": {}, "targets": {},
		"guide_topics": ["melting", "freezing"]}
