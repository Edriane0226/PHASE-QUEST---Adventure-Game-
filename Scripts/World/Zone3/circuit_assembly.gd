extends RefCounted
## Z3L4 The Reversible Circuit (ADV-14, 21 December 2026, adv-14/z3l4/report.md): the level has no saved parts on the
## ground. What is saved (the finished rooms, the answer, the solve) is in reversible_frost_world.gd's own state; the
## puzzle is on its own screen (Scripts/UI/Puzzles/pipe_builder.gd). The ADV-06 parts (the jar, the windows, the
## thermometers, the door latch and the drains) are in adv-14/z3l4/before-build/code/.
const REGION := "Z3L4"

static func definition() -> Dictionary:
	return {"subregion":REGION, "assemblies":[], "items":{}, "actions":{}, "targets":{}, "guide_topics":["circuit"]}
