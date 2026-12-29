class_name LandingAssembly
extends "res://Scripts/World/Zone1/Stillwater/stillwater_assembly.gd"
## Z2L1 Sunlit Landing: the landing's saved parts.
##   landing/pump     idle                         the hand pump; it fills the kettle under its spout
##   landing/kettle   empty, full, boiling         the whistle kettle's water (the item "kettle" says where it stands)
##   landing/fire     cold, burning                the fire pit; Thermal lights it
##   landing/basin    full, lower, low             the sunny basin: its water goes down in the sun
##   landing/rock     idle                         the flat sunny rock beside the basin, where the kettle may stand
##   landing/ramp     up, down                     the keeper's ramp up to the landing stage
## The kettle (item "kettle") stands under the pump's spout, on the fire pit, on the sunny rock or in the explorer's
## hands. Their pictures are pixel sheets drawn by landing_works.gd; the kit sprites here only hold the places.

const LAYOUT = preload("res://Scripts/World/Zone2/SunlitLanding/landing_layout.gd")

const ITEM := "kettle"
const AT_PUMP := "world:landing/pump"
const ON_FIRE := "installed:landing/fire"
const ON_ROCK := "installed:landing/rock"
const OWNERS := [AT_PUMP, ON_FIRE, ON_ROCK, "player"]

## The level's parts as data, for puzzle_assembly.gd: where each one stands, its states and its pictures.
static func definition(points: Dictionary) -> Dictionary:
	var origin: Vector2 = points.origin
	var at: Dictionary = LAYOUT.PLACES
	var kettle := held("kettle", 0.4, {"phase": "empty"}, ["empty", "full", "boiling"])
	kettle.item_id = ITEM
	var landing := spread("landing", at.pump, [
		placed(held("pump", 0.4, {"phase": "idle"}, ["idle"]), at.pump, origin),
		placed(kettle, at.spout, origin),
		placed(held("fire", 0.4, {"phase": "cold"}, ["cold", "burning"]), at.fire, origin),
		placed(held("basin", 0.4, {"phase": "full"}, ["full", "lower", "low"]), at.basin, origin),
		placed(held("rock", 0.4, {"phase": "idle"}, ["idle"]), at.rock, origin),
		placed(held("ramp", 0.4, {"phase": "up"}, ["up", "down"]), at.ramp_foot, origin)])
	return {"subregion": "Z2L1", "assemblies": [landing],
		"items": {ITEM: {"source": "landing/kettle", "initial_owner": AT_PUMP}},
		"actions": {}, "targets": {}, "guide_topics": ["vaporization"]}
