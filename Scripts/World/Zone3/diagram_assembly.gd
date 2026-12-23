extends RefCounted
## Z3L3 The Diagram Door (ADV-14, 21 December 2026, adv-14/z3l3/report.md): the level has no saved parts on the ground.
## What is saved (the finished rooms, the solve) is in frostprint_world.gd's own state; the puzzle is on its own screen
## (Scripts/UI/Puzzles/light_maze.gd).
const REGION := "Z3L3"

static func definition() -> Dictionary:
	return {"subregion":REGION, "assemblies":[], "items":{}, "actions":{}, "targets":{}, "guide_topics":["diagram"]}
