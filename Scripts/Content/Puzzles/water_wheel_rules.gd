class_name WaterWheelRules
extends RefCounted
## The rules of the water wheel (The Phaseworks Core), with no pictures, sound or input, so a script can play it. Pip
## rides round four stations: solid, liquid, gas, liquid and back to solid. Between two stations is a gate, where the
## right change is needed. The wheel can turn back at a liquid station, because every change can be undone. A round
## always ends at solid: the Core needs its water frozen. The changes come from heat_particles.gd. There is no clock and
## no way to lose: Pip waits at a gate.

const CONTENT := preload("res://Scripts/Content/Learning/heat_particles.gd")

const STATIONS := ["solid", "liquid", "gas", "liquid"]

## "asks": the buttons, "heat" (in or out) or "change" (the four names). "turns": how often at least the wheel turns
## back. "named": the stations show their names; without them only their particles.
const ROUNDS := [
	{"name": "Heat in or heat out?", "asks": "heat", "gates": 8, "turns": 0, "named": true},
	{"name": "Name the change", "asks": "change", "gates": 8, "turns": 2, "named": true},
	{"name": "Full speed", "asks": "change", "gates": 12, "turns": 3, "named": false},
]

## Finn's six questions, two after each round: the four changes, particles and the circle. Finn answers the last one.
const QUESTIONS := [
	{
		"id": "melting",
		"prompt": "The ice wall in the Gardens took in heat. What did it turn into?",
		"choices": ["Liquid water", "Water vapor", "Nothing. It broke into pieces"],
		"correct": 0,
		"feedback": [
			"Yes. Heat went in, and the ice melted into liquid water.",
			"Vapor comes later, with more heat. The wall melted into liquid water first.",
			"Breaking only makes smaller ice. Heat changed it: the ice melted into liquid water."
		]
	},
	{
		"id": "evaporation",
		"prompt": "At the Skybridge, the fire heated the pan. Where did its water go?",
		"choices": ["Into the fire", "Into the air, as water vapor", "It was gone for good"],
		"correct": 1,
		"feedback": [
			"The fire only heated the pan. The water went into the air, as vapor.",
			"Yes. Heat went in, and the water evaporated into vapor, a gas in the air.",
			"It came back as rain. Water that leaves is still somewhere."
		]
	},
	{
		"id": "condensation",
		"prompt": "The vapor met the cold cap. What formed?",
		"choices": ["Ice", "Smoke", "Tiny drops of water: a cloud"],
		"correct": 2,
		"feedback": [
			"It was cold, but not cold enough for ice. The vapor turned into liquid drops.",
			"Smoke comes from burning. The vapor lost heat and turned into drops.",
			"Yes. Heat went out, and the vapor condensed into tiny drops."
		]
	},
	{
		"id": "particles",
		"prompt": "Water freezes. What do its particles do?",
		"choices": [
			"They break into smaller ones",
			"They slow down and settle in place",
			"They turn into ice particles"
		],
		"correct": 1,
		"feedback": [
			"No particle breaks. They slow down and settle in place.",
			"Yes. Heat goes out, and the same particles settle in place.",
			"They are the same particles in ice and in water. They only slow down and settle in place."
		]
	},
	{
		"id": "circle",
		"prompt": "Ice, water, vapor, water. Which change closes the circle?",
		"choices": ["Melting: heat goes in", "None. The water is used up", "Freezing: heat goes out"],
		"correct": 2,
		"feedback": [
			"Melting starts from ice. Here the water must become ice again: freezing, heat out.",
			"Nothing is used up. The same water freezes into ice again: heat out.",
			"Yes. Heat goes out, the water freezes, and the circle can start again."
		]
	},
	{
		"id": "broken",
		"prompt": "Is ice broken water? ... No. It is the same water, set in place.",
		"choices": ["That's right, Finn"],
		"correct": 0,
		"feedback": ["Freezing takes heat out. Nothing breaks. I know that now."]
	},
]
var index := 0

## Where Pip was last, a place in STATIONS, and the way the wheel turns: 1 on round the circle, -1 back.
var place := 0
var way := 1

## The ways still to come, one a gate; the first is the gate ahead.
var plan: Array[int] = []
var passed := 0
var streak := 0
var best := 0
var wrong := 0

func restart() -> void:
	passed = 0
	streak = 0
	best = 0
	wrong = 0

func start(number: int) -> void:
	index = clampi(number, 0, ROUNDS.size() - 1)
	place = 0
	plan = _draw_plan(ROUNDS[index].gates, ROUNDS[index].turns)
	way = plan[0]

## A way for each gate: it ends at solid, meets all four changes and turns back often enough.
func _draw_plan(gates: int, turns: int) -> Array[int]:
	while true:
		var found: Array[int] = []
		var at := 0
		var now := 1
		var turned := 0
		var met := {}
		for k in gates:
			if turns > 0 and at % 2 == 1 and randf() < 0.4:
				now = -now
				turned += 1
			found.append(now)
			met[change_between(at, now)] = true
			at = posmod(at + now, 4)
		if at == 0 and turned >= turns and met.size() == 4:
			return found
	return []

static func change_between(from: int, by: int) -> String:
	for slot: String in CONTENT.DIAGRAM:
		var row: Dictionary = CONTENT.DIAGRAM[slot]
		if row.from == STATIONS[from] and row.to == STATIONS[posmod(from + by, 4)]:
			return row.change
	return ""

func finished() -> bool:
	return plan.is_empty()

func ahead() -> int:
	return posmod(place + way, 4)

func from_state() -> String:
	return STATIONS[place]

func to_state() -> String:
	return STATIONS[ahead()]

## The change the gate ahead needs.
func change() -> String:
	return change_between(place, way)

## The buttons of this round.
func choices() -> Array:
	return CONTENT.HEATS if ROUNDS[index].asks == "heat" else CONTENT.CHANGES

## Answers the gate ahead with a button. A wrong one changes nothing but the run of right ones.
func answer(choice: String) -> bool:
	if finished():
		return false
	if choice == (CONTENT.change_heat(change()) if ROUNDS[index].asks == "heat" else change()):
		streak += 1
		best = maxi(best, streak)
		return true
	streak = 0
	wrong += 1
	return false

## Pip had to wait at the gate: the wheel loses half its run.
func slow() -> void:
	streak /= 2

## Pip is through the gate and at the next station. True if the wheel now turns back.
func go_on() -> bool:
	if finished():
		return false
	place = ahead()
	passed += 1
	plan.pop_front()
	if plan.is_empty() or plan[0] == way:
		return false
	way = plan[0]
	return true

## All gates of all rounds.
static func total() -> int:
	var count := 0
	for row: Dictionary in ROUNDS:
		count += row.gates
	return count
