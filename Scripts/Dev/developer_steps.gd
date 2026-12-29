class_name DeveloperSteps
extends RefCounted
## The steps of every level, for developer mode: each one opens the level with the steps before it already done.
## A step is a name and what the level's saved state differs in from a fresh start:
##   parts   component id: phase          flags   other fields of the state
##   item    the item's owner, by its name in the level's parts file (a group and its place as an array)
##   legacy  fields of the older record that Z1L1 and Z1L2 keep
##   solved  start from the level's own solved state instead of a fresh one
##   live    values the level never saves, such as heat gathered so far, by their names in its layout file
##   story   scenes that have played by then, besides those before the first task
##   stand   where the explorer stands, by its name in the level's layout file, when beside the task will not do
##   scene   the puzzle has just been solved: the level's scene plays, and most levels then end by themselves
##   walk    nothing is left but a walk: the explorer stands where the step before it was done
## "Finish" (developer_mode.gd) skips all of it and shows only what comes after the level.

const SORTER := preload("res://Scripts/Content/Puzzles/heat_sorter_rules.gd")
const MAZE := preload("res://Scripts/Content/Puzzles/light_maze_rules.gd")
const PIPES := preload("res://Scripts/Content/Puzzles/pipe_builder_rules.gd")
const WIPE := preload("res://Scripts/Content/Puzzles/wipe_reveal_rules.gd")
const WHEEL := preload("res://Scripts/Content/Puzzles/water_wheel_rules.gd")

const SCENE := {"name": "The scene after the puzzle", "solved": true, "scene": true}
const THAWED := {"melted": [1.0, 0.0, 0.0]}
const FUELED := {"melted": [1.0, 0.0, 0.0], "wood": true, "lit": [false, true, true]}
const FANNED := {
	"melted": [1.0, 1.0, 0.0],
	"wood": true,
	"blades": true,
	"fan_installed": true,
	"vent": 1,
	"lit": [false, true, true]
}
const MIRRORED := {
	"melted": [1.0, 1.0, 1.0],
	"wood": true,
	"blades": true,
	"fan_installed": true,
	"vent": 1,
	"lit": [false, true, true],
	"receiver_lit": true,
	"ignition": 1.0
}
const BELLS := {"bell_count": 3, "furnace_on": true, "clear": true, "part": "docked"}
const RACE := {"race": [1, 1, 1], "latch_thawed": true, "gear_thawed": true}

## The levels of the Gardens and the Vale. Zone 3's follow from their rules files (rooms below).
const WORLD := {
	"Z1L1": [
		{"name": "Thaw the first ice"},
		{"name": "Fuel the heater", "legacy": [THAWED], "story": ["solve"]},
		{"name": "Repair the fan", "legacy": [FUELED], "story": ["solve"]},
		{"name": "Turn the mirrors", "legacy": [FANNED], "story": ["solve"]},
		{"name": "Collect the crystals", "legacy": [MIRRORED], "story": ["solve"]},
		{
			"name": "Collect the last crystal",
			"legacy": [
				MIRRORED,
				{
					"crystals": [1.0, 1.0, 1.0, 1.0, 1.0, 0.0],
					"collected": {0: true, 1: true, 2: true, 3: true, 4: true}
				}
			],
			"story": ["solve"]
		}
	],
	"Z1L2": [
		{"name": "Ring the bells"},
		{"name": "Clear the frozen race", "legacy": [BELLS]},
		{"name": "Thaw the sluice hinges", "legacy": [BELLS, RACE]},
		{"name": "Turn the crank", "legacy": [BELLS, RACE, {"hinges": [true, true]}]},
		{
			"name": "The scene after the puzzle",
			"legacy": [BELLS, RACE, {"hinges": [true, true], "sluice_open": true, "walkback_open": true}],
			"scene": true
		}
	],
	"Z1L3": [
		{"name": "Make the pool hold still"},
		{"name": "Freeze the still pool", "parts": {"dam/gate": "down", "dam/pool": "still"}},
		{
			"name": "Cross to the islet",
			"parts": {"dam/gate": "down", "dam/pool": "frozen"},
			"flags": {"predicted": true},
			"story": ["solve"],
			"walk": true
		}
	],
	"Z1L4": [
		{"name": "Melt the ice plug"},
		{"name": "Move the board", "parts": {"intake/plug": "liquid"}},
		{
			"name": "Freeze the road",
			"parts": {"intake/plug": "liquid", "fork/board": "road"},
			"flags": {"predicted": true}
		},
		SCENE
	],
	"Z1L5": [
		{"name": "Freeze the water in the pipe"},
		{"name": "Take the old tap off", "parts": {"pipe/water": "frozen"}, "flags": {"predicted": true}},
		{
			"name": "Fit the new tap",
			"parts": {"pipe/water": "frozen", "pipe/tap": "removed"},
			"flags": {"predicted": true}
		},
		{
			"name": "Melt the ice in the pipe",
			"parts": {"pipe/water": "frozen", "pipe/tap": "fitted"},
			"item": "FITTED_OWNER",
			"flags": {"predicted": true}
		},
		SCENE
	],
	"Z1L6": [
		{"name": "Melt the ice by the gate"},
		{"name": "Let the water in", "parts": {"harbour/ice": "liquid"}, "flags": {"predicted": true}},
		{"name": "The scene after the puzzle", "solved": true, "finn": true, "scene": true},
		{"name": "Answer Finn", "solved": true, "finn": true, "story": ["solve"]},
		{"name": "Board the boat", "solved": true, "story": ["solve"], "walk": true}
	],
	"Z2L1": [
		{"name": "Fill the whistle kettle"},
		{"name": "Carry the kettle", "parts": {"landing/kettle": "full"}},
		{
			"name": "Light the fire",
			"parts": {"landing/kettle": "full"},
			"item": "ON_FIRE",
			"flags": {"predicted": true},
			"story": ["vanish"]
		},
		{"name": "The scene after the puzzle", "solved": true, "story": ["vanish"], "scene": true}
	],
	"Z2L2": [
		{"name": "Take the wet belt"},
		{"name": "Dry the belt in the wind", "item": ["ON_LINE", "line_crest"], "flags": {"predicted": true}},
		{
			"name": "Fit the dry belt",
			"parts": {"orchard/belt": "dry"},
			"item": ["ON_LINE", "line_crest"],
			"flags": {"predicted": true}
		},
		SCENE
	],
	"Z2L3": [
		{"name": "Cool the window"},
		{"name": "Fill the watering can", "flags": {"predicted": true, "misted": true, "dewed": true}},
		{
			"name": "Water the plants",
			"parts": {"greenhouse/can": "full"},
			"flags": {"predicted": true, "misted": true, "dewed": true}
		},
		SCENE
	],
	"Z2L4": [
		{"name": "Open the sun shade"},
		{"name": "Turn on the spring tap", "parts": {"still/shade": "open"}, "flags": {"predicted": true}},
		{
			"name": "Bring the stream back",
			"parts": {"still/shade": "open", "still/spring": "on"},
			"flags": {"predicted": true}
		},
		SCENE
	],
	"Z2L5": [
		{"name": "Fill the boiler"},
		{"name": "Light the firebox", "parts": {"steam/boiler": "full"}},
		{
			"name": "Ride the lift",
			"parts": {"steam/boiler": "full", "steam/fire": "lit"},
			"flags": {"predicted": true},
			"live": {"_boil": "BOIL_AFTER"}
		},
		{
			"name": "Take the engine plan",
			"parts": {"steam/boiler": "full", "steam/fire": "lit", "steam/valve": "open"},
			"flags": {"predicted": true, "lifted": true},
			"live": {"_boil": "BOIL_AFTER", "lift": "RISE", "lift_move": ""},
			"stand": "desk"
		},
		SCENE
	],
	"Z2L6": [
		{"name": "Heat the water in the pan"},
		{
			"name": "Cool the top of the tower",
			"parts": {"tower/fire": "burning"},
			"flags": {"predicted": true},
			"live": {"_heat": "STEAM_AFTER"}
		},
		{
			"name": "Make it rain",
			"parts": {"tower/fire": "burning"},
			"item": "IN_CAP",
			"flags": {"predicted": true},
			"live": {"_heat": "STEAM_AFTER"}
		},
		{"name": "The scene after the puzzle", "solved": true, "finn": true, "scene": true},
		{"name": "Answer Finn", "solved": true, "finn": true, "story": ["solve"]}
	]
}

static func of(level: String) -> Array:
	if WORLD.has(level):
		return WORLD[level]
	var steps: Array = []
	match level:
		"Z3L1":
			for i in 3:
				steps.append({"name": "Board %d" % (i + 1), "flags": {"opened": true, "boards": i, "predicted": i > 1}})
		"Z3L2":
			for i in SORTER.ROUNDS.size():
				steps.append(
					{"name": "Round %d: %s" % [i + 1, SORTER.ROUNDS[i].name], "flags": {"opened": true, "rounds": i}}
				)
		"Z3L3":
			steps = _rooms(MAZE.ROOMS)
			steps.append({"name": "Add the heat to the diagram", "flags": {"opened": true, "rooms": MAZE.ROOMS.size()}})
		"Z3L4":
			steps = _rooms(PIPES.ROOMS)
			steps.append({"name": "Aster's question", "flags": {"opened": true, "rooms": PIPES.ROOMS.size()}})
		"Z3L5":
			steps = _rooms(WIPE.ROOMS)
			for i in steps.size():
				steps[i].flags.log_read = i >= 2
			steps.append(
				{"name": "Aster's question", "flags": {"opened": true, "rooms": WIPE.ROOMS.size(), "log_read": true}}
			)
		"Z3L6":
			for i in WHEEL.ROUNDS.size():
				steps.append(
					{
						"name": "Round %d: %s" % [i + 1, WHEEL.ROUNDS[i].name],
						"flags": {"opened": true, "rounds": i, "asked": i * 2}
					}
				)
				for k in 2:
					steps.append(
						{
							"name": "Finn's question %d" % (i * 2 + k + 1),
							"flags": {"opened": true, "rounds": i + 1, "asked": i * 2 + k}
						}
					)
			return steps # The last answer starts the ending: that is Finish.
	steps.append(SCENE)
	return steps

static func _rooms(rooms: Array) -> Array:
	var steps: Array = []
	for i in rooms.size():
		steps.append({"name": "Room %d: %s" % [i + 1, rooms[i].name], "flags": {"opened": true, "rooms": i}})
	return steps

## The state of the level's provider p at a step.
static func state(p: Node, step: Dictionary) -> Dictionary:
	if step.has("legacy"):
		var old: Dictionary = p._state.duplicate(true)
		for fields: Dictionary in step.legacy:
			old.legacy.merge(fields.duplicate(true), true)
		return old
	var result: Dictionary = p.solved_state() if step.get("solved", false) else p.default_state()
	for key: String in step.get("parts", {}):
		result.components[key].phase = step.parts[key]
	result.merge(step.get("flags", {}).duplicate(true), true)
	if step.has("item"):
		var owner: Variant = p.PARTS.get_script_constant_map()[step.item if step.item is String else step.item[0]]
		result.items[p.ITEM] = owner if step.item is String else owner[step.item[1]]
	if step.has("finn"):
		result.finn = p.finn.initial_state()
	if p.has_method("settle"):
		p.settle(result)
	return result

## Puts the level at a step, as a save would hold it. False: the level refused the state.
static func put(p: Node, step: Dictionary, profile: Node, world: Node) -> bool:
	var next := state(p, step)
	if not p._supported_state(next) or not profile.update_run_with_events(p.snapshot(next), [], [], world):
		return false
	await p.get_tree().process_frame
	await p.get_tree().physics_frame
	return true

## Where the explorer stands at a step, or Vector2.INF for beside the task.
static func place(p: Node, step: Dictionary) -> Vector2:
	return p.LAYOUT.STANDS[step.stand] if step.has("stand") else Vector2.INF

## True on the far side of water that is not crossed yet (Z1L3's islet, Z1L4's island): the level sends the explorer
## back.
static func cut_off(p: Node, at: Vector2) -> bool:
	if not is_instance_valid(p) or not p.get("_state") is Dictionary or p._state.get("crossed", true):
		return false
	if p.has_method("_on_islet"):
		return p._on_islet(at)
	return p.LAYOUT.on_island(at)

## The values that no save holds, once the level has taken the state in.
static func warm(p: Node, step: Dictionary) -> void:
	for key: String in step.get("live", {}):
		p.set(key, p.LAYOUT.get_script_constant_map().get(step.live[key], ""))
