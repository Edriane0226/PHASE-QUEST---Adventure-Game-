class_name WipeRevealRules
extends RefCounted
## The rules of wipe and reveal (The Four-Change Observatory), with no pictures, sound or input, so a script can play
## it. A patch of glass is a grid of small cells, each holding water as a solid, a liquid or a gas. The warm hand puts
## heat in and the cold hand takes it out; enough rubbing makes one change. A cell that has reached the patch's goal
## stays there. Once nearly all have, the rest follow. The changes come from heat_particles.gd. There is no clock and no
## way to lose.

const CONTENT := preload("res://Scripts/Content/Learning/heat_particles.gd")

## From coldest to warmest, so heat in goes one up and heat out goes one down.
const STATES := ["solid", "liquid", "gas"]

## "at" and "size" in cells, on a board of BOARD cells. "stays": a hand that changes nothing here, beyond the plain rule
## that a solid cannot freeze and a gas cannot evaporate (a leak that is dried only drips again).
const BOARD := Vector2i(36, 24)
const PATCHES := {
	"dome": {"start": "solid", "goal": "liquid", "at": Vector2i(0, 0), "size": Vector2i(36, 24)},
	"mirror": {"start": "liquid", "goal": "gas", "at": Vector2i(0, 0), "size": Vector2i(36, 24)},
	"snow": {"start": "solid", "goal": "liquid", "at": Vector2i(0, 0), "size": Vector2i(17, 11)},
	"crack": {"start": "liquid", "goal": "solid", "stays": "in", "at": Vector2i(19, 0), "size": Vector2i(17, 11)},
	"words": {"start": "gas", "goal": "liquid", "at": Vector2i(0, 13), "size": Vector2i(17, 11)},
	"lens": {"start": "liquid", "goal": "gas", "at": Vector2i(19, 13), "size": Vector2i(17, 11)},
}
const ROOMS := [
	{"name": "The snowed dome", "patches": ["dome"]},
	{"name": "The fogged mirror", "patches": ["mirror"]},
	{"name": "Four jobs", "patches": ["snow", "crack", "words", "lens"]},
]

## How far the hand reaches, in cells, and how much of a patch is enough.
const REACH := 2.4
const ENOUGH := 0.9
var index := 0

## Id to {"state": one byte a cell (its place in STATES), "heat": how far to the next change, -1 to 1, "right": cells at
## the goal, "done"}.
var patches: Dictionary = {}

func start(number: int) -> void:
	index = clampi(number, 0, ROOMS.size() - 1)
	patches.clear()
	for id: String in ROOMS[index].patches:
		var size: Vector2i = PATCHES[id].size
		var state := PackedByteArray()
		state.resize(size.x * size.y)
		state.fill(STATES.find(PATCHES[id].start))
		var heat := PackedFloat32Array()
		heat.resize(size.x * size.y)
		patches[id] = {"state": state, "heat": heat, "right": 0, "done": false}

func solved() -> bool:
	return patches.values().all(func(patch): return patch.done)

## The part of a patch at its goal, 0 to 1.
func share(id: String) -> float:
	return 1.0 if patches[id].done else float(patches[id].right) / patches[id].state.size()

## The patch under a place on the board, in cells, or "".
func patch_at(at: Vector2) -> String:
	for id: String in patches:
		if Rect2(PATCHES[id].at, PATCHES[id].size).has_point(at):
			return id
	return ""

## The change from one state to the next, or "".
static func change_of(from: String, to: String) -> String:
	for slot: String in CONTENT.DIAGRAM:
		if CONTENT.DIAGRAM[slot].from == from and CONTENT.DIAGRAM[slot].to == to:
			return CONTENT.DIAGRAM[slot].change
	return ""

## One touch of a hand ("in" or "out") on a patch, at a place on the board. Returns {"changed": [{"cell", "change"}],
## "warming": cells on their way to a change, "stuck": cells this hand cannot change, "finished": the patch has just been completed}.
func rub(id: String, at: Vector2, hand: String, strength := 0.17) -> Dictionary:
	var result := {"changed": [], "warming": 0, "stuck": 0, "finished": false}
	var patch: Dictionary = patches.get(id, {})
	if patch.is_empty() or patch.done or not hand in CONTENT.HEATS:
		return result
	var size: Vector2i = PATCHES[id].size
	var here := at - Vector2(PATCHES[id].at)
	var goal := STATES.find(PATCHES[id].goal)
	var way := 1 if hand == "in" else -1
	for y in range(maxi(0, int(here.y - REACH)), mini(size.y, int(here.y + REACH) + 1)):
		for x in range(maxi(0, int(here.x - REACH)), mini(size.x, int(here.x + REACH) + 1)):
			var far := Vector2(x + 0.5, y + 0.5).distance_to(here)
			if far > REACH:
				continue
			var k := y * size.x + x
			var now: int = patch.state[k]
			if now == goal:
				continue
			if now + way < 0 or now + way > 2 or PATCHES[id].get("stays", "") == hand:
				result.stuck += 1
				continue
			result.warming += 1
			patch.heat[k] += way * strength * (1.0 if far < REACH * 0.6 else 0.6)
			if absf(patch.heat[k]) < 1.0:
				continue
			patch.heat[k] = 0.0
			patch.state[k] = now + way
			result.changed.append({"cell": Vector2i(x, y), "change": change_of(STATES[now], STATES[now + way])})
			if now + way == goal:
				patch.right += 1
	if patch.right >= ENOUGH * patch.state.size():
		patch.state.fill(goal)
		patch.heat.fill(0.0)
		patch.done = true
		result.finished = true
	return result
