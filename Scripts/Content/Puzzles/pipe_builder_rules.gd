class_name PipeBuilderRules
extends RefCounted
## The rules of the pipe builder (The Reversible Circuit), with no pictures, sound or input, so a script can play it.
## The room is seen from the side. The player lays a pipe from the jar of ice at A to the window of door B, puts heaters
## and coolers on it, and opens the valve. Pip goes along:
##   ice does not flow; water runs down or along, never up; vapour goes every way.
## A heater melts ice and evaporates water; a cooler condenses vapour and freezes water, one change at a time. The door
## opens when its window holds ice. A cell of cold air works as a cooler that is already there.
## The changes come from heat_particles.gd. There is no clock and no way to lose.

const CONTENT := preload("res://Scripts/Content/Learning/heat_particles.gd")

## A: the jar. B: the door's window. #: rock. *: cold air. "boxes": how long the room's flowchart is.
const ROOMS := [
	{"name": "Downhill", "heater": 1, "cooler": 1, "boxes": 5, "grid": [
		"A.#....",
		"..#....",
		"..#....",
		".......",
		"..#...B"]},
	{"name": "Uphill", "heater": 2, "cooler": 2, "boxes": 9, "grid": [
		"..#...B",
		"..#....",
		".......",
		"..#....",
		"A.#...."]},
	{"name": "Door B", "heater": 2, "cooler": 1, "boxes": 9, "grid": [
		"...*...",
		".#.#...",
		".#.##..",
		"A..#.#.",
		"##.#..B"]},
]
const KINDS := ["heater", "cooler"]
const HEAT := {"heater": "in", "cooler": "out"}
var index := 0
var across := 0
var down := 0
var from := Vector2i.ZERO
var to := Vector2i.ZERO
var rock: Dictionary = {}
var cold: Dictionary = {}

## The pipe's cells in order, always starting at the jar.
var pipe: Array[Vector2i] = []

## Cell to "heater" or "cooler".
var devices: Dictionary = {}

func start(number: int) -> void:
	index = clampi(number, 0, ROOMS.size() - 1)
	rock.clear()
	cold.clear()
	devices.clear()
	var grid: Array = ROOMS[index].grid
	down = grid.size()
	across = str(grid[0]).length()
	for y in down:
		for x in across:
			var at := Vector2i(x, y)
			match grid[y][x]:
				"#":
					rock[at] = true
				"*":
					cold[at] = true
				"A":
					from = at
				"B":
					to = at
	pipe.assign([from])

## How many heaters or coolers are still in the tray.
func stock(kind: String) -> int:
	return int(ROOMS[index].get(kind, 0)) - devices.values().count(kind)

func joined() -> bool:
	return pipe.back() == to

func open_at(at: Vector2i) -> bool:
	return at.x >= 0 and at.y >= 0 and at.x < across and at.y < down and not rock.has(at) and not pipe.has(at)

## Adds one cell to the end of the pipe.
func extend(at: Vector2i) -> bool:
	var off: Vector2i = at - pipe.back()
	if joined() or absi(off.x) + absi(off.y) != 1 or not open_at(at):
		return false
	pipe.append(at)
	return true

## Takes the pipe back to one of its cells. Heaters and coolers on the lost part go back to the tray.
func cut_to(at: Vector2i) -> bool:
	var k := pipe.find(at)
	if k < 0 or k == pipe.size() - 1:
		return false
	for lost in pipe.slice(k + 1):
		devices.erase(lost)
	pipe.resize(k + 1)
	return true

func put(kind: String, at: Vector2i) -> bool:
	if not pipe.has(at) or cold.has(at) or stock(kind) <= 0 or devices.get(at, "") == kind:
		return false
	devices[at] = kind
	return true

func lift(at: Vector2i) -> String:
	var kind: String = devices.get(at, "")
	devices.erase(at)
	return kind

## The change that heat going "in" or "out" makes in a state, or "" for none.
static func change_for(state: String, heat: String) -> String:
	for slot: String in CONTENT.DIAGRAM:
		var row: Dictionary = CONTENT.DIAGRAM[slot]
		if row.from == state and row.heat == heat:
			return row.change
	return ""

static func after(change: String) -> String:
	for slot: String in CONTENT.DIAGRAM:
		if CONTENT.DIAGRAM[slot].change == change:
			return CONTENT.DIAGRAM[slot].to
	return ""

## The state of water that leaves a cell.
func _pass(state: String, at: Vector2i) -> Dictionary:
	var heat: String = "out" if cold.has(at) else HEAT.get(devices.get(at, ""), "")
	var change := change_for(state, heat)
	return {"cell": at, "change": change, "state": state if change.is_empty() else after(change)}

## Opens the valve. "steps": each cell Pip reaches, {"cell", "change" (or ""), "state" (as it leaves)}. "end": "ice" (ice
## does not flow), "climb" (water does not run up), "gap" (the pipe stops short), "window" (at B, but not ice) or "home".
func run() -> Dictionary:
	var steps: Array[Dictionary] = []
	var state := "solid"
	for k in pipe.size():
		var row := _pass(state, pipe[k])
		steps.append(row)
		state = row.state
		if pipe[k] == to:
			return {"steps": steps, "end": "home" if state == "solid" else "window", "state": state}
		if state == "solid":
			return {"steps": steps, "end": "ice", "state": state}
		if k + 1 < pipe.size() and pipe[k + 1].y < pipe[k].y and state == "liquid":
			return {"steps": steps, "end": "climb", "state": state}
	return {"steps": steps, "end": "gap", "state": state}

## The run so far as a flowchart: a state, a change, a state, and so on.
static func chart(steps: Array) -> Array[String]:
	var tokens: Array[String] = ["solid"]
	for row: Dictionary in steps:
		if not row.change.is_empty():
			tokens.append_array([row.change, row.state])
	return tokens
