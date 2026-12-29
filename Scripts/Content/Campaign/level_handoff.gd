class_name LevelHandoffContent
extends RefCounted
## The words for the end of a level: the order of the eighteen levels, and what each completion card says. "learned"
## is the change of state the level teaches; "line" and "speaker" are the level's Hook line. Content only: it grants
## and unlocks nothing. world_access.gd stays the only authority on whether the next level may be entered.
const ORDER: Array[String] = [
	"Z1L1", "Z1L2", "Z1L3", "Z1L4", "Z1L5", "Z1L6", "Z2L1", "Z2L2", "Z2L3", "Z2L4", "Z2L5", "Z2L6", "Z3L1",
	"Z3L2", "Z3L3", "Z3L4", "Z3L5", "Z3L6"
]
const ZONES: Array[String] = ["melting_and_freezing", "vaporization_and_condensation", "heat_and_particles"]
const CARDS := {
	"Z1L1": {
		"learned": "Melting. Ice that takes in heat turns into liquid water. It is still water.",
		"speaker": "Pip",
		"line": "My river runs past the Frozen Mill. The bootprints go that way too. Let's find out who made them!"
	},
	"Z1L2": {
		"learned": "Melting. Warm the ice that holds the wheel, and the water runs again.",
		"speaker": "The miller",
		"line": "The note? A boy in a grey coat left it, the night before I fell asleep. He was crying. Then he walked off toward the river crossing at Stillwater."
	},
	"Z1L3": {
		"learned": "Freezing. Still water gives up its heat and becomes solid ice.",
		"speaker": "The ferryman",
		"line": "A boy in a grey coat? He crossed the ice before I dozed off, pulling a sled. He took the path along the canal."
	},
	"Z1L4": {
		"learned": "Freezing and melting. Take heat out, and still water freezes. Put heat back in, and the ice melts.",
		"speaker": "Pip",
		"line": "If the boy has the clamp, he must know what happened to the Core. His tracks go to the workshop. Come on!"
	},
	"Z1L5": {
		"learned": "Freezing, then melting. Ice keeps its shape, so it can plug a pipe. Melting lets the water flow again.",
		"speaker": "Pip",
		"line": "Finn's plan says he keeps his boat at the Frozen Dock. If he wants to leave the Gardens, that's where he'll be!"
	},
	"Z1L6": {
		"learned": "Melting. Ice keeps its shape and can't flow. Once it melts, the water flows in and the boat floats.",
		"speaker": "Finn",
		"line": "It was me. I took the frost cartridge out of the Core. Its ice had cracks in it, and I thought I could mend it. Then everything stopped."
	},
	"Z2L1": {
		"learned": "Evaporation and boiling. Both turn liquid water into vapor. Evaporation is slow and happens at the top. Boiling is fast and happens all through the water.",
		"speaker": "Reed",
		"line": "Pip went up with the warm air, and the wind blows inland from here. Let's follow it through the orchard and look for your friend."
	},
	"Z2L2": {
		"learned": "Evaporation, and what speeds it up. The sun warms the water so it can leave. The wind carries the vapor away, so more water can follow.",
		"speaker": "Reed",
		"line": "I've been thinking about Pip. On cold mornings I find water on my windows, and I never put it there. Let's go to my greenhouse. The air in there is full of vapor."
	},
	"Z2L3": {
		"learned": "Condensation. Vapor that touches cold glass gives up heat and turns back into drops of liquid water.",
		"speaker": "Pip",
		"line": "I could see the whole valley from up there! Finn's at the old stream, and he's building a wall across it with planks. We have to talk to him."
	},
	"Z2L4": {
		"learned": "Evaporation and condensation. The same water leaves as vapor and comes back as drops.",
		"speaker": "",
		"line": "Finn stops beside you. \"I didn't know it could come back,\" he says quietly. Then he walks off east, toward the old steamworks."
	},
	"Z2L5": {
		"learned": "Boiling and condensation. Heat goes in to boil water into steam. Heat comes out again when the steam turns back into water.",
		"speaker": "Finn",
		"line": "The plan shows a tower that makes rain. I've started to build it on the hill. Will you help me finish it? Then I'll tell you everything about that night."
	},
	"Z2L6": {
		"learned": "The water circle. Heat evaporates water into vapor. Warm, wet air rises and cools, the vapor condenses into a cloud, and the cloud falls as rain.",
		"speaker": "Finn",
		"line": "This rain will last only as long as our snow does. To bring it back for good, the Core needs its cartridge, and I hid that in the Laboratory's cold store."
	},
	"Z3L1": {
		"learned": "Melting. Heat goes in, the particles move faster and break out of their places, and solid becomes liquid.",
		"speaker": "Aster",
		"line": "You didn't spill a drop! Come in, come in. I need your help with the Core, and I'm afraid the lab is in a terrible mess."
	},
	"Z3L2": {
		"learned": "Heat goes in for melting and evaporation, and the particles speed up. Heat goes out for freezing and condensation, and they slow down.",
		"speaker": "Aster",
		"line": "Scaldwell? Oh yes, he taught here for years. Finn was his favorite student. Didn't he say so?"
	},
	"Z3L3": {
		"learned": "A diagram shows the state a change starts from, the change, and the state it ends in. The four changes go round: solid, liquid, gas and back.",
		"speaker": "Aster",
		"line": "Wait, I can hear somebody knocking. There's a person shut in behind the next doors!"
	},
	"Z3L4": {
		"learned": "The same water can change and change back: melting, evaporation, condensation and freezing. These changes are reversible.",
		"speaker": "Finn",
		"line": "Before we go to the Core, come up to my observatory. My log of that night is there, and the telescope can show us if the Core is still alive."
	},
	"Z3L5": {
		"learned": "Choose the change the job needs: heat in to melt or evaporate, heat out to freeze or condense. Ice is not broken water: it is the same particles, set in place.",
		"speaker": "Finn",
		"line": "The cartridge has to be ice again before the Core will take it. I know how to do that now. Come on!"
	},
	"Z3L6": {
		"learned": "Freezing. Heat goes out, and water becomes ice again. Nothing breaks: ice is the same water with less heat. Heat in and heat out together keep the water circle turning.",
		"speaker": "",
		"line": ""
	}
}

static func region_for(zone: String, level: int) -> String:
	var index := ZONES.find(zone)
	if index < 0 or level < 1 or level > 6:
		return ""
	return ORDER[index * 6 + level - 1]

## The level after id: the next one in its zone, the next zone's first level after a zone's last, and "" after
## the last level of the game (its ending is the Phaseworks Core's own completion panel).
static func next_of(id: String) -> String:
	var index := ORDER.find(id)
	return ORDER[index + 1] if index >= 0 and index + 1 < ORDER.size() else ""

static func card(id: String) -> Dictionary:
	return CARDS.get(id, {})
