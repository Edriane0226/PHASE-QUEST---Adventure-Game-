extends RefCounted
## Z3L2 The Heat Ledger (ADV-14, 20 December 2026, adv-14/z3l2/report.md): the level has no saved parts on the ground.
## What is saved (the finished rounds, the prediction, the solve) is in sample_sorting_world.gd's own state; the puzzle
## is on its own screen (Scripts/UI/Puzzles/heat_sorter.gd).
const REGION := "Z3L2"

static func definition() -> Dictionary:
	return {"subregion":REGION, "assemblies":[], "items":{}, "actions":{}, "targets":{}, "guide_topics":["sorting"]}
