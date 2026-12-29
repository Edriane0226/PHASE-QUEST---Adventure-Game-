class_name SteamAssembly
extends "res://Scripts/World/Zone1/Stillwater/stillwater_assembly.gd"
## Z2L5 Steamworks Garden: the steam yard's saved parts.
##   steam/boiler   empty, full, low     the water in the boiler: low after a ride with nowhere for the steam to go
##   steam/fire     cold, lit            the fire in the firebox: Thermal lights it, Cryo puts it out
##   steam/valve    closed, open         the red wheel valve: closed, the used steam blows out of the vent; open, it
##   goes
##                                       through the cold coil and back to the boiler as water
## The boiling, the lift's ride, the drops in the coil and the plume are not saved: they follow from these and start
## again from the start of their timings after a load. Their pictures are pixel sheets drawn by steam_works.gd; the kit
## sprites here only hold the places. A part needs ground under it: the three are held on the open yard beside C1, clear
## of the boiler and the lift.

const LAYOUT = preload("res://Scripts/World/Zone2/Steamworks/steam_layout.gd")

const REGION := "Z2L5"
const HOLD := Vector2(-34, 0)

## The level's parts as data, for puzzle_assembly.gd: where each one stands, its states and its pictures.
static func definition(points: Dictionary) -> Dictionary:
	var origin: Vector2 = points.origin
	var hold: Vector2 = LAYOUT.PLACES.C1 + HOLD
	var steam := spread("steam", hold, [
		placed(held("boiler", 0.4, {"phase": "empty"}, ["empty", "full", "low"]), hold, origin),
		placed(held("fire", 0.4, {"phase": "cold"}, ["cold", "lit"]), hold + Vector2(0, 14), origin),
		placed(held("valve", 0.4, {"phase": "closed"}, ["closed", "open"]), hold + Vector2(0, 28), origin)])
	return {"subregion": REGION, "assemblies": [steam], "items": {}, "actions": {}, "targets": {},
		"guide_topics": ["steamworks"]}
