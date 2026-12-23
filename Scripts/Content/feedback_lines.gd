extends RefCounted
## PX-19 (stronger feedback): what each line on the feedback line means, by level. Made by
## tools/world/px19/make_table.ps1 from the levels' own lines: run it again after changing one; do not edit by hand.
## "right": a puzzle step that worked. "wrong": a try that did not, and the line says why. Any other line is
## information. tools/world/px19/check_feedback.gd checks that every line here is still said by its level.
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
		"Scaldwell: \"The water keeps moving. Put a tap on first.\"": "wrong",
	},
	"Z1L6": {
		"Pip: \"Ice doesn't pour. It has to be water first.\"": "wrong",
		"It's wood. Heat won't change it.": "wrong",
	},
	"Z2L1": {
		"Reed: \"The sun evaporates water slowly. The whistle needs steam fast.\"": "wrong",
		"There's nothing in it to boil.": "wrong",
		"Reed: \"Your beam stops when you let go. A fire keeps the heat going in.\"": "wrong",
		"Reed: \"It's wide and shallow. The heat spreads out.\"": "wrong",
		"Reed: \"Freezing it won't make steam.\"": "wrong",
		"The water splashes on the ground and soaks in.": "wrong",
	},
	"Z2L2": {
		"Reed: \"Dry already. Sun to warm it, wind to carry the vapor away.\"": "right",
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
		"Aster: \"Not like that! It would all melt at once. Look into the ice first.\"": "wrong",
		"It is frozen already. Which way should the heat go?": "wrong",
	},
	"Z3L2": {
		"Aster: \"Not on the cards! They're paper!\"": "wrong",
		"Cold won't sort the cards. What does each one show?": "wrong",
	},
	"Z3L3": {
		"Aster: \"Please don't heat my door! It only reads light.\"": "wrong",
		"The door stays shut. It reads light, not cold.": "wrong",
	},
	"Z3L4": {
		"Aster: \"Not the jar! The heaters on the pipe will do that.\"": "wrong",
		"The ice is frozen already.": "wrong",
	},
	"Z3L5": {
		"Aster: \"Not the beam! It is too strong for the mirror. Use the warm hand on the glass.\"": "wrong",
		"The mirror is cold already. Cold will not clear fog.": "wrong",
	},
	"Z3L6": {
		"The sun lamp lights. The Core hums.": "right",
		"Aster: \"Not the beam! The wheel freezes it, at its last gate. Turn the wheel at the cradle.\"": "wrong",
		"It is water already. Heat in will not make ice.": "wrong",
		"Finn: \"Heat with no cold. That's what I did.\"": "wrong",
		"The lamp needs heat, not cold.": "wrong",
	},
}

## The kind of a line said in a level: "right", "wrong" or "" (information).
static func kind(level: String, line: String) -> String:
	return str(LINES.get(level, {}).get(line, ""))
