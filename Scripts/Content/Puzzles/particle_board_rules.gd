class_name ParticleBoardRules
extends RefCounted
## The rules of the particle board (The Particle Lab), with no pictures, sound or input, so a script can play every
## board. Each square holds one particle of ice: IN_PLACE, SHAKING or LOOSE. Heat warms a block of 3 x 3 squares by one
## step, Cold cools the shaking ones in it by one. Loose particles are liquid: they run into the tray, which holds
## TRAY_SIZE. Heat that would let more loose than the tray has room for is refused and changes nothing. There is no way
## to lose.
const IN_PLACE := 0
const SHAKING := 1
const LOOSE := 2
const TRAY_SIZE := 10

## pip: the square Pip is frozen in, or -1. Pip comes loose like a particle but hops out, not into the tray.
## target: the bursts shown as a goal. The fewest possible are 2, 8 and 12.
const BOARDS := [
	{"w": 3, "h": 3, "pip": -1, "target": 2},
	{"w": 5, "h": 4, "pip": -1, "target": 10},
	{"w": 7, "h": 5, "pip": 17, "target": 15},
]
var index := 0
var width := 3
var height := 3
var pip := -1
var target := 2
var squares: Array[int] = []
var tray := 0

## Bursts of heat used on this board, and how often one was refused on any board.
var used := 0
var refused := 0

func start(board: int) -> void:
	index = clampi(board, 0, BOARDS.size() - 1)
	var row: Dictionary = BOARDS[index]
	width = row.w
	height = row.h
	pip = row.pip
	target = row.target
	squares.clear()
	squares.resize(width * height)
	squares.fill(IN_PLACE)
	tray = 0
	used = 0

## The squares of the 3 x 3 block round a square that are on the board.
func block(centre: int) -> Array[int]:
	var found: Array[int] = []
	if centre < 0 or centre >= squares.size():
		return found
	for y in range(maxi(0, centre / width - 1), mini(height, centre / width + 2)):
		for x in range(maxi(0, centre % width - 1), mini(width, centre % width + 2)):
			found.append(y * width + x)
	return found

## {"result": "ok", "full" (too little room in the tray) or "empty" (no ice there), "shaken": [...], "loosed": [...]}
func heat(centre: int) -> Dictionary:
	var shaken: Array[int] = []
	var loosed: Array[int] = []
	for i in block(centre):
		if squares[i] == IN_PLACE:
			shaken.append(i)
		elif squares[i] == SHAKING:
			loosed.append(i)
	if shaken.is_empty() and loosed.is_empty():
		return {"result": "empty", "shaken": shaken, "loosed": loosed}
	var water := loosed.size() - (1 if loosed.has(pip) else 0)
	if tray + water > TRAY_SIZE:
		refused += 1
		return {"result": "full", "shaken": [], "loosed": []}
	for i in shaken:
		squares[i] = SHAKING
	for i in loosed:
		squares[i] = LOOSE
	tray += water
	used += 1
	return {"result": "ok", "shaken": shaken, "loosed": loosed}

## {"result": "ok", "solid" (nothing shaking there) or "empty", "cooled": [...]}
func cool(centre: int) -> Dictionary:
	var cooled: Array[int] = []
	var ice := false
	for i in block(centre):
		if squares[i] != LOOSE:
			ice = true
		if squares[i] == SHAKING:
			cooled.append(i)
	for i in cooled:
		squares[i] = IN_PLACE
	return {"result": "ok" if not cooled.is_empty() else ("solid" if ice else "empty"), "cooled": cooled}

## Empties the tray; how many particles ran out.
func drain() -> int:
	var gone := tray
	tray = 0
	return gone

func finished() -> bool:
	return squares.all(func(state): return state == LOOSE)

## The particles' speed for the bar, 0 to 1: the same scale as water_molecules.gd (solid 0.2, liquid 0.5).
func speed() -> float:
	var sum := 0.0
	for state in squares:
		sum += [0.2, 0.36, 0.5][state]
	return sum / maxf(1.0, squares.size())
