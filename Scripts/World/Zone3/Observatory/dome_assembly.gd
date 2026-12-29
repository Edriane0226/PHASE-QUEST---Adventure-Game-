class_name DomeAssembly
extends RefCounted
## Z3L5 The Four-Change Observatory: the level has no saved parts on the ground. What is saved (the finished rooms, the
## answer, the solve) is in observatory_world.gd's own state; the puzzle is on its own screen
## (Scripts/UI/Puzzles/wipe_reveal.gd). 
const REGION := "Z3L5"

## The level's parts as data, for puzzle_assembly.gd: where each one stands, its states and its pictures.
static func definition() -> Dictionary:
	return {
		"subregion": REGION,
		"assemblies": [],
		"items": {},
		"actions": {},
		"targets": {},
		"guide_topics": ["observatory"]
	}
