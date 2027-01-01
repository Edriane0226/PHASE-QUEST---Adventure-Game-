class_name MechanicVisual
extends RefCounted
## The words of the lessons and puzzle explanations about game mechanics. Data only.

const PUZZLE_EXPLANATIONS := {
	"melt_heat_routing": "Selected pipes carry heat to ice. The ice gains heat and melts into the same water as a liquid.",
	"melt_direct": "The ice gained heat and became liquid water. This change is melting. It is still water.",
	"melt_fueled_airflow": "The wood is fuel for the fire, and the fan gives it air. The fire's heat went into the ice, and it melted into liquid water.",
	"melt_solar_relay": "The mirrors sent the lamp's light to the receiver, and the receiver got hot. Its heat went into the ice, and it melted into liquid water."
}

## Lesson text shared by the current Level 1 guides.
const LESSONS := {
	"task_sidebar": [
		"Task sidebar and objectives",
		[
			"The sidebar shows what to do next and all your tasks.",
			"DO: tap the arrow on its edge to slide the sidebar away, and tap it again to bring it back. Tap a heading to fold or open its tasks.",
			"A tick marks a finished task. A bar shows tasks you do many times, such as ice barriers and crystals."
		]
	],
	"warmth": [
		"Warmth %",
		[
			"The cold takes away your warmth.",
			"DO: stand near a lit heater or campfire to warm up again. If your warmth reaches 0%, you go back to your checkpoint.",
			"Your warmth rises when you stand beside heat."
		]
	],
	"coat": [
		"Insulated coat",
		[
			"Your coat protects you in these gardens.",
			"DO: explore with your insulated coat. Its protected warmth meter stays full in this zone.",
			"The protected meter stays at 100%."
		]
	],
	"crystals": [
		"Collecting crystals",
		[
			"Crystals are the lamps of the garden gate.",
			"DO: walk up to a crystal and interact. If frost covers it, stay close while it warms up, then interact again to collect it.",
			"RESULT: bring all six to the gate. They light its six lamps, and the gate opens."
		]
	],
	"fuel": [
		"Collecting wood",
		[
			"The second heater needs fuel.",
			"DO: approach the wood pile and interact to collect it. Take the wood to the second heater.",
			"Fuel collected. Repair airflow, then light the heater."
		]
	],
	"fan_blades": [
		"Fan blades",
		[
			"The fan needs its missing blades.",
			"DO: collect the blades, then interact with the fan housing to install them.",
			"The repaired fan supplies air to the heater."
		]
	],
	"sluice": [
		"Sluice valves",
		[
			"An empty basin needs water.",
			"DO: OPEN the sluice to fill the basin; CLOSE it when full before switching cooling on.",
			"Still water can freeze into a crossing."
		]
	],
	"coolant": [
		"Coolant crystals and sockets",
		[
			"Later cooling circuits need power.",
			"DO: collect the coolant crystal, carry it to its socket, then interact to install it.",
			"The socket lights up and enables its cooling circuit."
		]
	],
	"checkpoint": [
		"Checkpoint statues",
		[
			"Statues mark safe places to come back to.",
			"DO: walk up to a statue and interact to save your checkpoint there.",
			"If you start again, you come back to your last checkpoint."
		]
	],
	"map": [
		"Map and fast travel",
		[
			"Awake beacons become map destinations.",
			"DO: stand at an awake beacon and open Map. Choose another awake beacon to travel there.",
			"Your map shows lands, levels and awake beacons."
		]
	],
	"notes": [
		"Trail notes",
		[
			"Notes explain nearby puzzles.",
			"DO: approach the sign and interact to read its clue.",
			"Use the clue to solve the nearby equipment."
		]
	],
	"professor": [
		"Professor Scaldwell",
		[
			"The professor offers lessons and hints.",
			"DO: approach Professor Scaldwell and interact to ask about this level's mechanics.",
			"Choose a lesson or a hint when you need help."
		]
	],
	"altar": [
		"Knowledge altars",
		[
			"Altars test what you have learned.",
			"DO: approach the altar and interact. Answer its questions; incorrect answers explain what to try again.",
			"Earn knowledge seals or workshop materials."
		]
	],
	"exit": [
		"Exit gates",
		[
			"The exit opens when your tasks are done.",
			"DO: finish the puzzles and collect the crystals the gate asks for, then interact with the gate.",
			"When you finish a level, the next one opens."
		]
	],
	"movement": [
		"Moving and sprinting",
		[
			"Explore the trails to find machines and clues.",
			"DO: use the movement stick to walk. Hold Sprint to run. When you are close to something, interact with it.",
			"Walk up to new things to unlock more Guides."
		]
	],
	"melting": [
		"Melting",
		[
			"BEFORE: solid ice blocks the way. Ice keeps its shape, so it can't flow.",
			"DO: put heat into the ice with Thermal or a heater. The orange arrows show heat going into the ice.",
			"RESULT: the ice melts. It shrinks, and a puddle of liquid water grows. It is the same water, and now it can flow."
		]
	],
	"fuel_air": [
		"Fuel and airflow",
		[
			"BEFORE: the heater has no fire, so it gives no heat.",
			"DO: put wood in the heater and fit the fan blades. A fire needs both fuel and air.",
			"RESULT: the fan blows air, the fire grows, and its heat reaches the ice and melts it."
		]
	],
	"conduction": [
		"Copper conduction",
		[
			"BEFORE: a closed or wooden link carries too little heat.",
			"DO: choose COPPER and light the heater. Follow orange heat pulses.",
			"RESULT: heat travels through metal and melts the ice at the far end."
		]
	],
	"reflection": [
		"Mirror relay",
		[
			"BEFORE: the lamp's beam misses the receiver.",
			"DO: turn each mirror until the beam hits the next mirror, and the last mirror hits the receiver.",
			"RESULT: the light heats the receiver, and that heat melts the ice on the gate."
		]
	],
	"freezing": [
		"Freezing",
		[
			"BEFORE: liquid water can't hold you up, and moving water carries thin ice away.",
			"DO: make the water stand still, then take heat out of it with Cryo.",
			"RESULT: heat flows out of the water. Frost spreads until the water is solid ice, strong enough to walk on."
		]
	],
	"condensation": [
		"Condensation",
		[
			"Water vapor is water in its gas state. When humid air cools below its dew point at the pane, some vapor becomes liquid droplets.",
			"At Dewglass the regulated pane stays above 0°C. Water in the air supplies the droplets. The glass stays sealed.",
			"Freezing starts with liquid water. Cryo removes more heat from the separate cartridge until its water becomes solid ice. The cartridge cools the pane through the jacket while the collected water stays liquid."
		]
	],
	"particles": [
		"Particles and heat",
		[
			"Water is made of tiny particles. In ice they sit close together and vibrate in place. In liquid water they stay close but slide past each other. In water vapor they are far apart and move fast.",
			"Heat going in makes the particles move faster: melting and evaporation. Heat going out slows them down: freezing and condensation.",
			"The Lens shows a model of the particles. It changes nothing."
		]
	],
	"cycle": [
		"Melt, fill, close, freeze",
		[
			"BEFORE: frozen source, empty basin, no crossing.",
			"DO: HEAT source, OPEN sluice until full, CLOSE it, then choose COOL.",
			"RESULT: the same water changes solid > liquid > solid. The bridge opens."
		]
	],
	"pressure": [
		"Pressure safety",
		[
			"BEFORE: the exchanger's sealed hot loop shows a red pressure gauge.",
			"DO: OPEN the pressure release before switching the exchanger to HEAT.",
			"RESULT: vapor vents, the gauge falls into green, and heating is enabled."
		]
	],
	"routing": [
		"Water routing",
		[
			"BEFORE: the selector sends water to sea or drain, so the basin stays empty.",
			"DO: point the brass selector toward COOLING STATION, then open the sluice.",
			"RESULT: blue water pulses reach the reservoir and its water level rises."
		]
	],
	"insulation": [
		"Insulation",
		[
			"BEFORE: heat from warmer surroundings keeps entering the cold basin.",
			"DO: apply the thermal wrap before cooling the full, closed basin.",
			"RESULT: the wrap slows unwanted heat transfer. Frost can spread."
		]
	],
	"balance": [
		"Mass and balance",
		[
			"BEFORE: the empty counterweight tray leaves the beam tilted.",
			"DO: choose SAME MASS as the sealed water sample, not double mass.",
			"RESULT: the beam levels. Freezing changes state, not the sample's mass."
		]
	],
	"recovery": [
		"Recover heat, raise lift",
		[
			"BEFORE: the lift is down and the recovery tank is empty.",
			"DO: freeze the full basin. Capture the heat leaving the water; then RELEASE lift.",
			"RESULT: the recovery engine raises the platform and opens the crossing."
		]
	],
	"assembly": [
		"Build the thermal skiff",
		[
			"BEFORE: an empty hull waits at the dock.",
			"DO: solve four workshops and their questions. Bring plates, engine, runners and sail.",
			"RESULT: install all four parts, then LAUNCH to unlock Mistfall Highlands."
		]
	]
}
