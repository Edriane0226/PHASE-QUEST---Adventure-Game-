extends RefCounted
## Leave on completion (ADV-12, plan D22): the order of the eighteen levels, and what each completion card says.
## "learned" is the change of state the level teaches; "line" and "speaker" are the level's Hook line from
## docs/plans/pixel-art/adv-10/story.md (section 4). Content only: it grants and unlocks nothing. world_access.gd
## stays the only authority on whether the next level may be entered.
const ORDER: Array[String] = ["Z1L1","Z1L2","Z1L3","Z1L4","Z1L5","Z1L6","Z2L1","Z2L2","Z2L3","Z2L4","Z2L5","Z2L6","Z3L1","Z3L2","Z3L3","Z3L4","Z3L5","Z3L6"]
const ZONES: Array[String] = ["melting_and_freezing","vaporization_and_condensation","heat_and_particles"]
const CARDS := {
	"Z1L1":{"learned":"Melting. Ice that takes in heat turns into liquid water. It is still water.","speaker":"Pip","line":"There's more of me down there. Lots more. Frozen."},
	"Z1L2":{"learned":"Melting. Warm the ice that holds the wheel, and the water runs again.","speaker":"The miller","line":"Someone in a grey coat went to Stillwater. In the middle of the night."},
	"Z1L3":{"learned":"Freezing. Still water gives up its heat and becomes solid ice.","speaker":"Pip","line":"Cold. Very cold. Still me, though."},
	"Z1L4":{"learned":"Freezing and melting. Take heat out, and still water freezes. Put heat back in, and the ice melts.","speaker":"The carter","line":"He had a cartridge on that sled. Glowing. Cold."},
	"Z1L5":{"learned":"Freezing, then melting. Ice keeps its shape, so it can plug a pipe. Melting lets the water flow again.","speaker":"Professor Scaldwell","line":"That handwriting. No. Not him."},
	"Z1L6":{"learned":"Melting. Ice keeps its shape and can't flow. Once it melts, the water flows in and the boat floats.","speaker":"Finn","line":"I took the cartridge out of the Core. I thought I could fix ice. Don't follow me."},
	"Z2L1":{"learned":"Evaporation and boiling. Both turn liquid water into vapor. Evaporation is slow and happens at the top. Boiling is fast and happens all through the water.","speaker":"","line":"Find Pip."},
	"Z2L2":{"learned":"Evaporation, and what speeds it up. The sun warms the water so it can leave. The wind carries the vapor away, so more water can follow.","speaker":"Reed","line":"Your friend's not lost. Water that leaves is still somewhere. Look where it's cold."},
	"Z2L3":{"learned":"Condensation. Vapor that touches cold glass gives up heat and turns back into drops of liquid water.","speaker":"Pip","line":"I saw him. Finn. From up in the air. He's going to the stream."},
	"Z2L4":{"learned":"Evaporation and condensation. The same water leaves as vapor and comes back as drops.","speaker":"","line":"Finn opens his dam himself, and leaves without a word."},
	"Z2L5":{"learned":"Boiling and condensation. Heat goes in to boil water into steam. Heat comes out again when the steam turns back into water.","speaker":"Finn","line":"Help me build the engine. Then I'll tell you everything."},
	"Z2L6":{"learned":"The water circle. Heat evaporates water into vapor. Warm, wet air rises and cools, the vapor condenses into a cloud, and the cloud falls as rain.","speaker":"Finn","line":"The cartridge is in the Laboratory. I hid it in the cold store. But it's been melting: the ice in it is turning back into water."},
	"Z3L1":{"learned":"Melting. Heat goes in, the particles move faster and break out of their places, and solid becomes liquid.","speaker":"Aster","line":"Not one drop on the floor. Come in. Mind the step."},
	"Z3L2":{"learned":"Heat goes in for melting and evaporation, and the particles speed up. Heat goes out for freezing and condensation, and they slow down.","speaker":"Pip","line":"Why is the old man's writing here?"},
	"Z3L3":{"learned":"A diagram shows the state a change starts from, the change, and the state it ends in. The four changes go round: solid, liquid, gas and back.","speaker":"Aster","line":"The cartridge is past the circuit. Its ice has almost all melted."},
	"Z3L4":{"learned":"The same water can change and change back: melting, evaporation, condensation and freezing. These changes are reversible.","speaker":"Finn","line":"My log's in the observatory. You should read what I wrote that night."},
	"Z3L5":{"learned":"Choose the change the job needs: heat in to melt or evaporate, heat out to freeze or condense. Ice is not broken water: it is the same particles, set in place.","speaker":"Finn","line":"The cartridge needs to be ice again. Come on, to the Core."},
	"Z3L6":{"learned":"Freezing. Heat goes out, and water becomes ice again. Nothing breaks: ice is the same water with less heat. Heat in and heat out together keep the water circle turning.","speaker":"","line":""}
}

static func region_for(zone: String, level: int) -> String:
	var index := ZONES.find(zone)
	if index < 0 or level < 1 or level > 6: return ""
	return ORDER[index * 6 + level - 1]

## The level after id: the next one in its zone, the next zone's first level after a zone's last, and "" after
## the last level of the game (its ending is the Phaseworks Core's own completion panel).
static func next_of(id: String) -> String:
	var index := ORDER.find(id)
	return ORDER[index + 1] if index >= 0 and index + 1 < ORDER.size() else ""

static func card(id: String) -> Dictionary:
	return CARDS.get(id, {})
