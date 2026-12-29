class_name WorkshopAssembly
extends "res://Scripts/World/Zone1/Stillwater/stillwater_assembly.gd"
## Z1L5 Snowbound Workshop: the workshop's saved parts.
##   pipe/water     flowing, frozen               the water in the pipe along the north-east wall
##   pipe/tap       broken, removed, fitted       what is on the pipe's end: the cracked tap, nothing, the new tap
##   pipe/barrel    empty, full                   the barrel under the tap
##   bench/new_tap  bench, carried, fitted        the new tap from Finn's bench (the item "new_tap")
##   desk/bench, desk/blueprint                   Finn's bench and the boat plan, kept from the old workshop
## The pipe's parts are pixel sheets drawn by workshop_pipeworks.gd; their kit sprites here only hold the places.
## The device targets are made by workshop_world.gd.

const LAYOUT = preload("res://Scripts/World/Zone1/Workshop/workshop_layout.gd")

const ITEM := "new_tap"
const BENCH_OWNER := "world:bench/new_tap"
const FITTED_OWNER := "installed:pipe/tap"

## The level's parts as data, for puzzle_assembly.gd: where each one stands, its states and its pictures.
static func definition(points: Dictionary) -> Dictionary:
	var origin: Vector2 = points.origin
	var at: Dictionary = LAYOUT.PLACES
	var pipe := spread("pipe", at.tap, [
		placed(held("water", 0.4, {"phase": "flowing"}, ["flowing", "frozen"]), at.pipe_target, origin),
		placed(held("tap", 0.4, {"phase": "broken"}, ["broken", "removed", "fitted"]), at.tap_stand, origin),
		placed(held("barrel", 0.4, {"phase": "empty"}, ["empty", "full"]), at.barrel, origin)])
	var new_tap := held("new_tap", 0.4, {"phase": "bench"}, ["bench", "carried", "fitted"])
	new_tap.item_id = ITEM
	var bench := spread("bench", at.bench_stand, [placed(new_tap, at.bench_stand, origin)])
	var plan := part("blueprint", [], 1.6, {"phase": "recorded"}, {"recorded": visual("boat_blueprint", .8)})
	var desk := spread("desk", at.bench, [
		placed(part("bench", [], 2.2, {"phase": "bench"}, {"bench": visual("workshop_bench", .85)}), at.bench, origin),
		placed(plan, at.bench + Vector2(10, -4), origin),
	])
	return {"subregion": "Z1L5", "assemblies": [pipe, bench, desk],
		"items": {ITEM: {"source": "bench/new_tap", "initial_owner": BENCH_OWNER}},
		"actions": {}, "targets": {}, "guide_topics": ["freezing", "melting"]}
