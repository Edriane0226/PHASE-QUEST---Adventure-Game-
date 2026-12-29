class_name AirlockAssembly
extends RefCounted
## Z3L1 The Particle Lab: the level has no saved parts on the ground. What is saved (the finished boards, the
## prediction, the solve) is in vanishing_ice_lab_world.gd's own state; the puzzle is on its own screen
## (Scripts/UI/Puzzles/particle_board.gd).
const REGION := "Z3L1"

## The level's parts as data, for puzzle_assembly.gd: where each one stands, its states and its pictures.
static func definition() -> Dictionary:
	return {"subregion": REGION, "assemblies": [], "items": {}, "actions": {}, "targets": {},
		"introductions": ["z3l1_particles"], "guide_topics": ["particles"]}
