extends RefCounted
## Z3L5 The Four-Change Observatory (ADV-14, 21 December 2026, adv-14/z3l5/report.md): the level has no saved parts on
## the ground. What is saved (the finished rooms, the answer, the solve) is in observatory_world.gd's own state; the
## puzzle is on its own screen (Scripts/UI/Puzzles/wipe_reveal.gd). The ADV-06 parts (the snow, the slit, the glass and
## the cover) are in adv-14/z3l5/before-build/code/.
const REGION := "Z3L5"

static func definition() -> Dictionary:
	return {"subregion":REGION, "assemblies":[], "items":{}, "actions":{}, "targets":{}, "guide_topics":["observatory"]}
