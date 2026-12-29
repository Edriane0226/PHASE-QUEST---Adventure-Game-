class_name DiagramAssembly
extends RefCounted
## Z3L3 The Diagram Door: the level has no saved parts on the ground. What is saved (the finished rooms, the solve) is
## in frostprint_world.gd's own state; the puzzle is on its own screen (Scripts/UI/Puzzles/light_maze.gd).
const REGION := "Z3L3"

## The level's parts as data, for puzzle_assembly.gd: where each one stands, its states and its pictures.
static func definition() -> Dictionary:
	return {
		"subregion": REGION,
		"assemblies": [],
		"items": {},
		"actions": {},
		"targets": {},
		"guide_topics": ["diagram"]
	}
