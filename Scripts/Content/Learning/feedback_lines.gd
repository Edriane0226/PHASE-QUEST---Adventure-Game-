class_name FeedbackLines
extends RefCounted
## What each line on the feedback line means, by level. Made by tools/world/px19/make_table.ps1 from the levels' own
## lines: run it again after changing one; do not edit by hand. "right": a puzzle step that worked. "wrong": a try that
## did not, and the line says why. Any other line is information. tools/world/px19/check_feedback.gd checks that every
## line here is still said by its level.
const LINES := {
	"Z1L2": {
		"The water had nowhere to go, so it froze again. Melt the lump by the wheel first.": "wrong",
		"It won't budge. Ice on the hinges is holding the gate.": "wrong",
	},
	"Z1L3": {
		"Thin ice forms, and the moving water carries it away.": "wrong",
		"Scaldwell: \"Moving water carries the thin ice away. Can you make it hold still?\"": "wrong",
	},
	"Z1L4": {
		"Thin ice forms, and the moving water carries it away.": "wrong",
		"Scaldwell: \"The water keeps moving. Can you stop new water coming in?\"": "wrong",
		"No water here. The channel is dry.": "wrong",
		"Pip: \"They wanted water, not a skating rink.\"": "wrong",
	},
	"Z1L5": {
		"Pip: \"That's a lot of me! With no tap, the water just pours out.\"": "wrong",
		"Scaldwell: \"The water keeps moving. Put the old tap back on first.\"": "wrong",
		"The rushing water pushes the new tap off. Put it back on the bench, put the old tap back on, and freeze the pipe first.": "wrong",
	},
	"Z1L6": {
		"Pip: \"Ice doesn't pour. It has to be water first.\"": "wrong",
		"It's wood. Heat won't change it.": "wrong",
		"The boat is stuck in the ice, so it can't sail. Melt the ice in the dock before you board.": "wrong",
		"The gate is shut, so the boat can't get out. Turn the wheel to open it before you board.": "wrong",
	},
	"Z2L1": {
		"Reed: \"The sun evaporates water slowly. The whistle needs steam fast.\"": "wrong",
		"The kettle is empty, so there is nothing in it to boil. Fill it at the pump first.": "wrong",
		"The kettle is empty, so there is no water for the sun to warm. Fill it at the pump first.": "wrong",
		"The wood isn't burning, so the water stays cold. It needs a fire under it.": "wrong",
		"Reed: \"Your beam stops when you let go. A fire keeps the heat going in.\"": "wrong",
		"Reed: \"It's wide and shallow. The heat spreads out.\"": "wrong",
		"Reed: \"Freezing it won't make steam.\"": "wrong",
		"The water splashes on the ground and soaks in.": "wrong",
	},
	"Z2L2": {
		"Reed: \"Dry already. Sun to warm it, wind to carry the vapor away.\"": "right",
		"Reed: \"Just in time! The sun and wind together did most of the drying.\"": "right",
		"Reed: \"Time's up! Without sun, the water gets too little heat. The belt is stiff now, so soak it again.\"": "wrong",
		"Reed: \"Time's up! Without wind, the vapor stays around the belt. The belt is stiff now, so soak it again.\"": "wrong",
		"Reed: \"Time's up! The slower line used most of the time. The belt is stiff now, so soak it again.\"": "wrong",
		"Reed: \"The belt is too stiff to bend. Soak it in the trough first.\"": "wrong",
		"Reed: \"It's still wet. A wet belt slips.\"": "wrong",
		"Reed: \"Too much heat burns cloth, like Finn's belt. Sun and wind are enough.\"": "wrong",
		"Reed: \"Now the water in it is ice. A frozen belt won't grip either.\"": "wrong",
		"The belt is dry. There is no water in it to freeze.": "wrong",
	},
	"Z2L3": {
		"Reed: \"That's cold enough. Any colder and the drops would freeze.\"": "right",
		"The can is full.": "right",
		"Reed: \"Cold glass alone makes nothing. Where did the drops come from?\"": "wrong",
	},
	"Z2L4": {
		"Reed: \"One part must be warm and one part cool. Which is which?\"": "wrong",
		"Reed: \"Don't cool the pond. The sun has to warm it so the water can rise as vapor.\"": "wrong",
		"Reed: \"Warm glass can't turn vapor back into water.\"": "wrong",
		"Reed: \"That works while you hold it. What could keep the glass cool all the time?\"": "wrong",
	},
	"Z2L5": {
		"The fire catches under the boiler.": "right",
		"No water, no steam.": "wrong",
		"The heat goes in at the firebox.": "wrong",
		"Reed: \"A warm coil can't take heat from the steam. No drops.\"": "wrong",
		"Reed: \"The steam just blew away. Could you catch it?\"": "wrong",
		"Nothing moves. The steam gauge reads zero: there is no steam yet.": "wrong",
	},
	"Z2L6": {
		"The wood catches under the pan.": "right",
		"Reed: \"Evaporation, condensation, rain, and round again. The water circle.\"": "right",
		"Finn: \"More fire?\" Reed: \"That just sends it further. It has to cool up there.\"": "wrong",
		"Reed: \"Cold up top. But nothing's rising to meet it.\"": "wrong",
		"Pip: \"It needs to stay cold.\"": "wrong",
		"The top has to be cold, not hot.": "wrong",
	},
	"Z3L1": {
		"Pip is in the ice!": "right",
		"Aster: \"Not like that! It would all melt at once. Look into the ice with the Lens first.\"": "wrong",
		"It is frozen already. Which way should the heat go?": "wrong",
	},
	"Z3L2": {
		"Aster: \"Not on the cards! They're paper!\"": "wrong",
		"Cold won't sort the cards. Look at them with the Lens.": "wrong",
	},
	"Z3L3": {
		"Aster: \"Please don't heat my door! It only reads light.\"": "wrong",
		"The door stays shut. It reads light, not cold. Look into it with the Lens.": "wrong",
	},
	"Z3L4": {
		"Aster: \"Not the jar! The heaters on the pipe will do that.\"": "wrong",
		"The ice is frozen already. Look into it with the Lens.": "wrong",
	},
	"Z3L5": {
		"Aster: \"Not the beam! It is too strong for the mirror. Look with the Lens, then use the warm hand on the glass.\"": "wrong",
		"The mirror is cold already. Cold will not clear fog.": "wrong",
	},
	"Z3L6": {
		"The sun lamp lights. The Core hums.": "right",
		"Aster: \"Not the beam! The wheel freezes it, at its last gate. Look at the Core with the Lens and turn the wheel.\"": "wrong",
		"It is water already. Heat in will not make ice.": "wrong",
		"Finn: \"Heat with no cold. That's what I did.\"": "wrong",
		"The lamp needs heat, not cold.": "wrong",
	},
}

## The kind of a line said in a level: "right", "wrong" or "" (information).
static func kind(level: String, line: String) -> String:
	var lines: Dictionary = LINES.get(level, {})
	if lines.has(line):
		return lines[line]
	# The same words with a speaker before them: Pip:...
	return str(lines.get(line.trim_suffix('"').get_slice(': "', 1), ""))
