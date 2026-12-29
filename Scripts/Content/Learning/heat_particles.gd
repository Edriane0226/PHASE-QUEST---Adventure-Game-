class_name HeatParticles
extends RefCounted
## Heat and Particles: the change-of-state diagram, the flowcharts, how each is checked, and the Journal record of what
## the learner has built. It grants nothing by itself: levels decide what a correct diagram or flowchart opens.
##
## The record lives in extras.heat_and_particles_journal as
##   {"version":1, "diagram":{slot:{"change","heat"}}, "flowcharts":{id:[token,...]}, "looked":{change:true}}
## The four changes, in the words a Grade 6 learner meets in Zones 1 and 2.
const SAVE_KEY := "heat_and_particles_journal"
const VERSION := 1
const STATES := ["solid", "liquid", "gas"]
const STATE_NAMES := {"solid": "Solid (ice)", "liquid": "Liquid (water)", "gas": "Gas (water vapor)"}
const CHANGES := ["melting", "freezing", "evaporation", "condensation"]
const CHANGE_NAMES := {
	"melting": "Melting",
	"freezing": "Freezing",
	"evaporation": "Evaporation",
	"condensation": "Condensation"
}
const HEATS := ["in", "out"]
const HEAT_NAMES := {"in": "Heat in", "out": "Heat out"}

## The diagram's four arrows: the state each starts from and ends in, and the change and heat that belong there.
const DIAGRAM := {
	"solid_liquid": {"from": "solid", "to": "liquid", "change": "melting", "heat": "in"},
	"liquid_solid": {"from": "liquid", "to": "solid", "change": "freezing", "heat": "out"},
	"liquid_gas": {"from": "liquid", "to": "gas", "change": "evaporation", "heat": "in"},
	"gas_liquid": {"from": "gas", "to": "liquid", "change": "condensation", "heat": "out"},
}
const SLOTS := ["solid_liquid", "liquid_solid", "liquid_gas", "gas_liquid"]

## A flowchart is a row of boxes: a state, then a change with its heat, then a state, and so on. Each box names the
## token that belongs in it. "water_circle" is the reversible circuit of Z3L4: the same water goes round and back.
const FLOWCHARTS := {
	"water_circle": {"title": "The same water, round and back",
		"boxes": ["solid", "melting", "liquid", "evaporation", "gas", "condensation", "liquid", "freezing", "solid"]},
}

static func change_heat(change: String) -> String:
	for slot: String in DIAGRAM:
		if DIAGRAM[slot].change == change:
			return DIAGRAM[slot].heat
	return ""

static func token_kind(token: String) -> String:
	if token in STATES:
		return "state"
	if token in CHANGES:
		return "change"
	if token in HEATS:
		return "heat"
	return ""

static func token_name(token: String) -> String:
	return str(STATE_NAMES.get(token, CHANGE_NAMES.get(token, HEAT_NAMES.get(token, token))))

## The name on a tile or a box, where space is short: "Solid" rather than "Solid (ice)".
static func short_name(token: String) -> String:
	if token in STATES:
		return token.capitalize()
	return token_name(token)

## Checks a diagram: placed is {slot:{"change","heat"}}. Each slot is right, missing, or wrong with the reason a
## learner can act on. "correct" only when all four arrows and their heat are right.
static func check_diagram(placed: Dictionary) -> Dictionary:
	var slots := {}
	var all_right := true
	for slot: String in SLOTS:
		var want: Dictionary = DIAGRAM[slot]
		var got: Variant = placed.get(slot, {})
		var change := str(got.get("change", "")) if got is Dictionary else ""
		var heat := str(got.get("heat", "")) if got is Dictionary else ""
		var result := "right"
		var why := ""
		if change.is_empty() or heat.is_empty():
			result = "missing"
			why = "This arrow still needs a change and a heat tag."
		elif change != want.change:
			result = "wrong"
			why = "%s goes from %s to %s, not from %s to %s." % [
				CHANGE_NAMES.get(change, change),
				_state_word(_from_of(change)),
				_state_word(_to_of(change)),
				_state_word(want.from),
				_state_word(want.to)
			]
		elif heat != want.heat:
			result = "wrong"
			why = "%s needs heat to go %s: the particles %s." % [
				CHANGE_NAMES[change],
				want.heat,
				"speed up" if want.heat == "in" else "slow down"
			]
		if result != "right":
			all_right = false
		slots[slot] = {"result": result, "why": why}
	return {"correct": all_right, "slots": slots}

## Checks a flowchart: placed is one token per box, and heat is {box index: "in"/"out"} for the change boxes.
static func check_flowchart(id: String, placed: Array, heat: Dictionary) -> Dictionary:
	var chart: Dictionary = FLOWCHARTS.get(id, {})
	var boxes: Array = chart.get("boxes", [])
	var results := []
	var all_right := not boxes.is_empty()
	for i in boxes.size():
		var want: String = boxes[i]
		var got := str(placed[i]) if i < placed.size() else ""
		var result := "right"
		var why := ""
		if got.is_empty():
			result = "missing"
			why = "This box is still empty."
		elif got != want:
			result = "wrong"
			if token_kind(want) == "state":
				why = "After the change before it, the water is %s here." % _state_word(want)
			else:
				why = "From %s to %s is %s." % [
					_state_word(boxes[i - 1]),
					_state_word(boxes[i + 1]),
					CHANGE_NAMES[want]
				]
		elif token_kind(want) == "change" and str(heat.get(i, heat.get(str(i), ""))) != change_heat(want):
			result = "wrong"
			why = "%s needs heat %s." % [CHANGE_NAMES[want], change_heat(want)]
		if result != "right":
			all_right = false
		results.append({"result": result, "why": why})
	return {"correct": all_right, "boxes": results}

static func _from_of(change: String) -> String:
	for slot: String in DIAGRAM:
		if DIAGRAM[slot].change == change:
			return DIAGRAM[slot].from
	return ""

static func _to_of(change: String) -> String:
	for slot: String in DIAGRAM:
		if DIAGRAM[slot].change == change:
			return DIAGRAM[slot].to
	return ""

static func _state_word(state: String) -> String:
	return {"solid": "solid", "liquid": "liquid", "gas": "gas"}.get(state, state)

## The Journal record, or an empty one. A record of another version is read as empty.
static func record(extras: Dictionary) -> Dictionary:
	var raw: Variant = extras.get(SAVE_KEY)
	if raw is Dictionary and raw.get("version") == VERSION and raw.get("diagram") is Dictionary \
			and raw.get("flowcharts") is Dictionary and raw.get("looked") is Dictionary:
		return raw
	return {"version": VERSION, "diagram": {}, "flowcharts": {}, "looked": {}}

## Writes a correct diagram, a correct flowchart or a Lens look into extras. The caller saves the profile.
static func remember_diagram(extras: Dictionary, placed: Dictionary) -> void:
	var next := record(extras).duplicate(true)
	next.diagram = placed.duplicate(true)
	extras[SAVE_KEY] = next

static func remember_flowchart(extras: Dictionary, id: String, placed: Array) -> void:
	var next := record(extras).duplicate(true)
	next.flowcharts[id] = placed.duplicate()
	extras[SAVE_KEY] = next

static func remember_look(extras: Dictionary, change_or_state: String) -> void:
	var next := record(extras).duplicate(true)
	next.looked[change_or_state] = true
	extras[SAVE_KEY] = next
