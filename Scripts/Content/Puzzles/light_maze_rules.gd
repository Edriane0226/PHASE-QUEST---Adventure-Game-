class_name LightMazeRules
extends RefCounted
## The rules of the light maze (The Diagram Door), with no pictures, sound or input, so a script can play it. A beam
## leaves the ice lamp carrying "solid". Mirrors turn it. A gate holding a change tile lets it through only if it
## carries the state that change starts from, and it leaves as the state the change ends in. A lamp lights only for its
## own state. A room is solved when the beam has lit every lamp, gone through every gate and reached the goal. In the
## last room the beam's way is the change-of-state diagram. The changes come from heat_particles.gd. There is no clock
## and no way to lose.

const CONTENT := preload("res://Scripts/Content/Learning/heat_particles.gd")

## S, L, G: the lamps. o: a gate for a tile. / and \: mirrors as they stand at the start. #: a wall.
const ROOMS := [
	{"name": "From ice to water", "tiles": ["freezing", "melting"], "goal": "L", "grid": [
		"S./.#",
		"#.o..",
		"L.\\.."]},
	{"name": "On to vapor", "tiles": ["condensation", "melting", "freezing", "evaporation"], "goal": "G", "grid": [
		"S.o./.#",
		"#.#....",
		"\\.L.\\./",
		".......",
		"/..o..G"]},
	{"name": "Round and back", "tiles": ["freezing", "evaporation", "condensation", "melting"], "goal": "S", "grid": [
		"...\\.o/",
		"......G",
		"So.Lo.\\",
		".#.....",
		"\\.o\\../"]},
]
const LAMPS := {"S": "solid", "L": "liquid", "G": "gas"}
var index := 0
var across := 0
var down := 0
var start_at := Vector2i.ZERO

## Cell to lean: true for "\", false for "/".
var mirrors: Dictionary = {}

## Cell to the change in that gate, or "".
var gates: Dictionary = {}

## Cell to the state of that lamp.
var lamps: Dictionary = {}
var walls: Dictionary = {}

func start(number: int) -> void:
	index = clampi(number, 0, ROOMS.size() - 1)
	mirrors.clear()
	gates.clear()
	lamps.clear()
	walls.clear()
	var grid: Array = ROOMS[index].grid
	down = grid.size()
	across = str(grid[0]).length()
	for y in down:
		for x in across:
			var at := Vector2i(x, y)
			var mark: String = grid[y][x]
			match mark:
				"/", "\\":
					mirrors[at] = mark == "\\"
				"o":
					gates[at] = ""
				"#":
					walls[at] = true
				"S", "L", "G":
					lamps[at] = LAMPS[mark]
					if mark == "S":
						start_at = at

func tiles() -> Array:
	return ROOMS[index].tiles

## True while a tile is not in any gate.
func in_tray(change: String) -> bool:
	return change in tiles() and not gates.values().has(change)

func turn(at: Vector2i) -> bool:
	if not mirrors.has(at):
		return false
	mirrors[at] = not mirrors[at]
	return true

## Puts a tile from the tray in a gate. A tile already there goes back to the tray.
func place(change: String, at: Vector2i) -> bool:
	if not gates.has(at) or not in_tray(change):
		return false
	gates[at] = change
	return true

## Takes the tile out of a gate, back to the tray; returns it, or "".
func take(at: Vector2i) -> String:
	var change: String = gates.get(at, "")
	if not change.is_empty():
		gates[at] = ""
	return change

## The diagram's arrow for a change: {"from", "to", "change", "heat"}, or {}.
static func row_of(change: String) -> Dictionary:
	for slot: String in CONTENT.DIAGRAM:
		if CONTENT.DIAGRAM[slot].change == change:
			return CONTENT.DIAGRAM[slot]
	return {}

static func reflect(way: Vector2i, leans: bool) -> Vector2i:
	return Vector2i(way.y, way.x) if leans else Vector2i(-way.y, -way.x)

## Follows the beam. "steps": each cell it goes through, {"cell", "way" (as it leaves), "state" (as it leaves)}, the ice
## lamp first. "end": why it stopped: "edge", "wall", "empty" (a gate with no tile), "gate" (a tile that does not fit),
## "lamp" (a lamp of another state) or "goal". "stop": the cell that stopped it. "won": the room is solved.
func trace() -> Dictionary:
	var at := start_at
	var way := Vector2i.RIGHT
	var state := "solid"
	var goal: String = LAMPS[ROOMS[index].goal]
	var steps: Array[Dictionary] = [{"cell": at, "way": way, "state": state}]
	var lit := {at: true}
	var used := {}
	var end := "edge"
	# Each cell can be crossed four ways at most, so this is more than any beam needs.
	for n in across * down * 4:
		at += way
		if at.x < 0 or at.y < 0 or at.x >= across or at.y >= down:
			end = "edge"
			break
		if walls.has(at):
			end = "wall"
			break
		if mirrors.has(at):
			way = reflect(way, mirrors[at])
		elif gates.has(at):
			var row := row_of(gates[at])
			if row.is_empty():
				end = "empty"
				break
			if row.from != state:
				end = "gate"
				break
			state = row.to
			used[at] = true
		elif lamps.has(at):
			if lamps[at] != state:
				end = "lamp"
				break
			lit[at] = true
			if state == goal:
				steps.append({"cell": at, "way": way, "state": state})
				end = "goal"
				break
		steps.append({"cell": at, "way": way, "state": state})
	return {"steps": steps, "end": end, "stop": at, "state": state,
		"won": end == "goal" and lit.size() == lamps.size() and used.size() == gates.size()}
