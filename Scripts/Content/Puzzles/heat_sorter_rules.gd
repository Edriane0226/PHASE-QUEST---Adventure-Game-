class_name HeatSorterRules
extends RefCounted
## The rules of the swipe sorter (The Heat Ledger), with no pictures, sound or input, so a script can play it. Each card
## shows water changing state; the player sorts it by where the heat goes: "in" to the water or "out" of it. The answers
## come from heat_particles.gd. A card on the wrong shelf goes to the back of the belt and comes round again. There is
## no clock and no way to lose.

const CONTENT := preload("res://Scripts/Content/Learning/heat_particles.gd")

## What a card shows ("words") and the change it is. The lens cards show only particles: words that name no change.
const CARDS := {
	"ice_cube": {"change": "melting", "words": "An ice cube on a warm plate"},
	"icicle": {"change": "melting", "words": "An icicle in the sun"},
	"snowman": {"change": "melting", "words": "A snowman on a warm day"},
	"cup": {"change": "freezing", "words": "A cup of water on the cold plate"},
	"pond": {"change": "freezing", "words": "A pond on a winter night"},
	"ice_tray": {"change": "freezing", "words": "A water tray in the freezer"},
	"puddle": {"change": "evaporation", "words": "A puddle on a sunny day"},
	"shirt": {"change": "evaporation", "words": "A wet shirt on the line"},
	"kettle": {"change": "evaporation", "words": "Water boiling in a kettle"},
	"glass": {"change": "condensation", "words": "A cold glass in damp air"},
	"mirror": {"change": "condensation", "words": "A cool mirror after a hot shower"},
	"leaf": {"change": "condensation", "words": "A leaf on a cool morning"},
	"lens_melting": {"change": "melting", "words": "What the Lens shows"},
	"lens_freezing": {"change": "freezing", "words": "What the Lens shows"},
	"lens_evaporation": {"change": "evaporation", "words": "What the Lens shows"},
	"lens_condensation": {"change": "condensation", "words": "What the Lens shows"},
}

## 1: one of each change, with its name on the card. 2: everyday water, no names. 3: particles only.
const ROUNDS := [
	{"name": "Four samples", "named": true, "cards": ["ice_cube", "cup", "puddle", "glass"]},
	{
		"name": "Water every day",
		"named": false,
		"cards": ["icicle", "snowman", "pond", "ice_tray", "shirt", "kettle", "mirror", "leaf"]
	},
	{
		"name": "Through the Lens",
		"named": false,
		"cards": ["lens_melting", "lens_freezing", "lens_evaporation", "lens_condensation"]
	},
]
var index := 0

## The cards still on the belt; the first is the one in hand.
var belt: Array[String] = []
var shelves := {"in": [], "out": []}
var streak := 0
var best := 0
var wrong := 0

## Starts a new game. The cards of the rounds before "from" are on their shelves already.
func restart(from := 0) -> void:
	shelves = {"in": [], "out": []}
	for k in from:
		for id: String in ROUNDS[k].cards:
			shelves[heat_of(id)].append(id)
	streak = 0
	best = 0
	wrong = 0

## Puts a round's cards on the belt in a random order. The shelves keep what earlier rounds put there.
func start(number: int) -> void:
	index = clampi(number, 0, ROUNDS.size() - 1)
	belt.assign(ROUNDS[index].cards)
	belt.shuffle()

func card() -> String:
	return "" if belt.is_empty() else belt[0]

static func change_of(id: String) -> String:
	return str(CARDS.get(id, {}).get("change", ""))

static func heat_of(id: String) -> String:
	return CONTENT.change_heat(change_of(id))

func finished() -> bool:
	return belt.is_empty()

## Sorts the card in hand. {"right", "card", "change", "heat" (where it belongs)}, or {} with no card or shelf.
func sort_card(shelf: String) -> Dictionary:
	if belt.is_empty() or not shelves.has(shelf):
		return {}
	var id: String = belt.pop_front()
	var right := heat_of(id) == shelf
	if right:
		shelves[shelf].append(id)
		streak += 1
		best = maxi(best, streak)
	else:
		belt.append(id)
		streak = 0
		wrong += 1
	return {"right": right, "card": id, "change": change_of(id), "heat": heat_of(id)}
