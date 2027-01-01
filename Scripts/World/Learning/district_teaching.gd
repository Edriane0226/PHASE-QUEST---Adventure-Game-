class_name DistrictTeaching
extends RefCounted
## The teaching words of each level. They can be read even when the level itself is not loaded.

const LESSONS := {
	"Z1L1": {
		"melting": {
			"title": "First thaw · Thermal",
			"paragraphs": [
				"Ice is water in its solid state. When ice gains heat, it melts and becomes liquid water. It is still water, only in a different state.",
				"1. Tap Thermal in the device slot at the lower left.\n2. Walk up to the first ice barrier until its target ring appears.\n3. Push the Fire stick toward the ice, past the ring, and hold it. Heat goes into the ice and it melts into a puddle. Let go to stop.",
				"Thermal can't do every job here. You will also jump the marked low log, fuel and fix the fan heater, and turn three mirrors to aim the lamp's light. The Guides and their demonstrations are free to use.",
			]
		},
	},
	"Z1L2": {
		"resonance": {
			"title": "Bell yard · low, middle, high",
			"paragraphs": [
				"Ring the three bells in order: low, middle, then high. Their shaking cracks the ice on the bridge. This is breaking, not melting: the pieces are still solid ice.",
				"After checkpoint C1, the race (the channel that carries water to the mill wheel) is full of ice. Thermal can melt it, but the water needs somewhere to go.",
			]
		},
		"melting": {
			"title": "The frozen race · Thermal",
			"paragraphs": [
				"Choose Thermal. Stand on the bank, face a lump of ice in the race, and push the Fire stick past its ring. Keep heating it for four seconds in all. Let go, or turn away, to stop.",
				"The ice gains heat and melts into liquid water, and water runs downhill to the wheel. But if you melt a lump while the ice below it is still solid, its water has nowhere to go. In this cold it loses heat and freezes again.",
				"So melt the lump nearest the wheel first, then the next one, then the last. Lumps you clear stay clear, even if you start again from a checkpoint. Help and replays are free.",
			]
		},
		"balance": {
			"title": "The sluice",
			"paragraphs": [
				"The race is clear, but the sluice gate at the river is frozen shut. Ice covers both iron hinges.",
				"Use Thermal on each hinge for four seconds. The ice melts, but the iron stays solid, because iron needs far more heat to melt. Then turn the crank. The river turns the wheel, and the mill lowers the bridge and raises the lift. The question at the end is up to you.",
			]
		},
	},
	"Z1L3": {
		"freezing": {
			"title": "Stillwater Crossing · take the heat out",
			"paragraphs": [
				"I am Professor Scaldwell. Freezing turns liquid water into solid ice. It happens when the water loses heat. Cryo takes heat out of water. It does not make water, and it does not add some new cold stuff.",
				"Moving water keeps carrying thin ice away before it can grow. Water that stands still can freeze into one solid sheet.",
				"1. Turn the hand wheel on the pier to lower the dam gate.\n2. Wait until the pool lies still.\n3. Choose Cryo and push the Fire stick past its ring at the pool for three seconds. Heat leaves the water and ice spreads.\n4. Walk across the ice to the islet.",
			]
		},
		"melting": {
			"title": "Thermal on ice · heat goes back in",
			"paragraphs": [
				"Thermal puts heat back into the ice bridge, and it melts into liquid water again. It is the same water as before.",
				"Step off the ice before you melt it! With the gate down, the water stays still, so you can freeze it again.",
			]
		},
	},
	"Z1L4": {
		"canal": {
			"title": "Two-State Canal · which water flows, which stands",
			"paragraphs": [
				"The village needs running water for its wheel and a road to the island. One canal can give both. One channel must keep flowing as liquid water. The other must stand still and freeze into solid ice. Melting undoes freezing, so you can put every mistake right.",
				"1. From the walkway, melt the ice plug in the basin with Thermal.\n2. Slide the sluice board into the road channel. No new water comes in, so the water there stands still.\n3. Freeze the still road channel with Cryo.\n4. Walk over the ice to the island.",
			]
		},
	},
	"Z1L5": {
		"workshop": {
			"title": "Snowbound Workshop · a plug of ice",
			"paragraphs": [
				"Finn's tap is broken and will not close, so water keeps coming. Water flows, but ice keeps its shape. Ice in a pipe plugs it, so no water can get through. Plumbers use this trick to change a tap without turning the water off.",
				"1. Freeze the pipe with Cryo until the drip stops. Heat leaves the water inside, and it turns into a plug of ice.\n2. Take off the broken tap.\n3. Fetch the new tap from Finn's bench and fit it.\n4. Melt the pipe with Thermal. The ice turns back into liquid water and runs into the barrel.",
			]
		},
	},
	"Z1L6": {
		"dock": {
			"title": "Frozen Dock · ice in the way",
			"paragraphs": [
				"Finn's boat sits on blocks in a dry dock. The harbour outside the dock gate is frozen. Water flows and fills the space it is in, but ice keeps its shape. Ice cannot pour through a gate. Wood floats on liquid water.",
				"1. Melt the ice in front of the gate with Thermal.\n2. Turn the wheel on the south quay to open the gate. Water pours in, the dock fills, and the boat floats.",
				"If you open the gate first, nothing comes in until the ice is water. If you freeze the full dock, the ice holds the boat fast. Melt it again to set the boat free.",
			]
		},
		"melting": {
			"title": "Frozen Dock · melting",
			"paragraphs": [
				"Thermal adds heat to solid water. The ice melts into liquid water, and liquid water can flow.",
			]
		},
		"freezing": {
			"title": "Frozen Dock · freezing",
			"paragraphs": [
				"Cryo takes heat out of liquid water. It freezes into solid ice, which keeps its shape and does not flow.",
			]
		},
	},
	"Z2L1": {
		"vaporization": {
			"title": "Sunlit Landing · two ways water leaves",
			"paragraphs": [
				"Liquid water can turn into a gas in two ways. In the sun it evaporates: slowly, and only from the top. Heated hard, it boils: bubbles of water vapor form all through it, fast. Water vapor is a gas, and you can't see it.",
				"1. Fill the whistle kettle at the hand pump.\n2. Carry it to the fire pit and set it on the fire.",
				"3. Light the fire with Thermal. The fire keeps putting heat into the water until it boils, and the steam blows the whistle.\n4. The keeper wakes up and lowers her ramp. Walk up to her door.",
			]
		},
	},
	"Z2L2": {
		"vaporization": {
			"title": "Drying Orchard · what speeds up drying",
			"paragraphs": [
				"A wet thing dries when the water in it evaporates. The water leaves as water vapor, a gas you can't see, long before it could boil. The sun's warmth gives the water heat to leave. Moving air carries the vapor away, so more water can follow.",
				"1. Take the wet belt out of the trough.\n2. Hang it on one of the three clothes lines: in the shade with wind, in the sunny hollow with no wind, or on the sunny, windy hilltop. It has 10 seconds on the lines before it goes stiff, so pick the place where it dries fastest. If it goes stiff, soak it in the trough until it's soft and try another line.",
				"3. When the belt is light and dry, fit it to the pulley at the bottom of the windmill. A dry belt grips, the windmill winds the gate's rope, and the harvest gate opens.",
			]
		},
	},
	"Z2L3": {
		"condensation": {
			"title": "Dewglass Greenhouse · where drops come from",
			"paragraphs": [
				"Warm, damp air holds water you can't see: water vapor, a gas. The steaming pond keeps putting more into the greenhouse air. When that vapor touches something cold, it gives up heat to it and turns back into liquid drops. That change, gas to liquid, is condensation.",
				"1. Use Cryo on the window until its thermometer reaches the blue band: cool, but not freezing.\n2. Watch the glass. A mist comes first, then drops, which run down into the gutter and the watering can.",
				"3. When the can is full, carry it to the plant bed and pour.\n4. Next door, in the drying shed, the stove's fan keeps the air hot and dry. Cool that window too, and see what happens when the air has almost no vapor.",
			]
		},
	},
	"Z2L4": {
		"return_circuit": {
			"title": "Returning Stream · where the stream comes from",
			"paragraphs": [
				"Below the dam the stream bed is dry. On its west bank stands a solar still: a shallow pond of salty water under a sloping glass roof, with a gutter along the roof's low edge and a trough out to the bed.",
				"1. Open the sun shade. The sun warms the pond, and its water evaporates into water vapor, a gas you can't see. The salt stays behind in the pond.",
				"2. Turn on the spring tap. Cold water runs over the glass and keeps it cool. The vapor touches the cool glass, gives up heat to it and condenses into drops of fresh water. They run down to the gutter and along the trough. You need both, the sun and the cool glass, to bring the stream back.",
			]
		},
	},
	"Z2L5": {
		"steamworks": {
			"title": "Steamworks Garden · where the steam goes",
			"paragraphs": [
				"Finn's boiler stands on a brick firebox. Beside it, an old steam lift is the only way up to the gantry, where the engine plan lies. The used steam leaves the lift by a pipe with a red valve. When the valve is shut, the steam blows out of a vent. When it is open, the steam goes through a copper coil in a tub of cold spring water, and a pipe runs from the coil back to the boiler.",
				"1. Fill the boiler at the garden tap.\n2. Use Thermal on the firebox to put heat in. The water boils: it turns from liquid to gas (steam), with bubbles all through it.",
				"3. Stand on the lift. The steam pushes it up. With the valve shut, the used steam blows away, the boiler runs low, and the lift sinks back.",
				"4. Open the valve. The used steam gives its heat to the cold coil and condenses back into liquid water, which runs back to the boiler. The same water boils again, and the lift rides to the top. Heat goes in to boil water and comes out when steam turns back into water.",
			]
		},
	},
	"Z2L6": {
		"skybridge": {
			"title": "Skybridge Engine · the water circle",
			"paragraphs": [
				"Finn built a rain tower from the engine plan. It is a tall stone chimney with a wide copper pan of water over a wood fire at the bottom, and a metal cap on its open top. A rope hoist runs up its side. A basket of snow sits in the shade of the rocks at the north end of the hill.",
				"1. Use Thermal on the wood under the pan, so heat goes into the water. The water evaporates: it turns from liquid to water vapor, a gas. Warm, wet air rises, so the vapor goes up the tower. Watch the slot in its side.",
				"2. While the top is warm, the vapor only drifts away. Carry the snow basket to the hoist and hang it on the hook. It goes up and tips into the cap, and the cap turns cold.",
				"3. At the cold top, the vapor gives its heat away and condenses into tiny drops of water: a cloud. The drops grow and fall as rain. The sun warms the rain in the pools, it evaporates again, and round it goes. That is the water circle.",
			]
		},
	},
	"Z3L1": {
		"particles": {
			"title": "The Particle Lab · Melting",
			"paragraphs": [
				"Ice fills the lab door. It has to melt, but the water must not spill onto the instruments beside it.",
				"Everything is made of tiny particles, much too small to see. The Lens shows you a model of them. In ice, the particles sit close together and shake in place. That is why ice is a solid and keeps its shape.",
				"When heat goes in, the particles shake faster. With enough heat, they break out of their places and slide past each other. Now the ice is liquid water. It is the same water, made of the same particles.",
				"Choose the Lens, stand at the open door and push the Fire stick toward the ice. Then:\n1. Drag Heat onto a piece of ice. Its particles shake faster.\n2. Drag Heat onto the same piece again. It melts.\n3. The water runs into the tray. When the tray is nearly full, tap the drain wheel to empty it.",
			]
		},
	},
	"Z3L2": {
		"sorting": {
			"title": "The Heat Ledger · Heat in, heat out",
			"paragraphs": [
				"These cards show water changing. My ledger sorts them by one thing: where the heat goes.",
				"When heat goes into water, its particles speed up. That happens in melting (solid to liquid) and evaporation (liquid to gas). When heat goes out, the particles slow down. That happens in freezing (liquid to solid) and condensation (gas to liquid).",
				"For example, an ice cube on a warm plate turns into a puddle. It started as a solid and ended as a liquid, so it melted, and heat went in.",
				"Aim the Lens at the cards on the bench to start. Look at each card. What is the water at the start, and what is it at the end? Then swipe the card to its shelf: Heat in or Heat out.",
			]
		},
	},
	"Z3L3": {
		"diagram": {
			"title": "The Diagram Door · Four changes",
			"paragraphs": [
				"My light door reads the change-of-state diagram: solid, liquid and gas, and the changes between them.",
				"Each arrow on the diagram is one change, from the state it starts in to the state it ends in. Melting: solid to liquid. Freezing: liquid to solid. Evaporation: liquid to gas. Condensation: gas to liquid.",
				"The light starts as a solid. Each gate needs a change that starts from the light's state. For example, the light is a solid, so the first gate needs melting. After that gate, the light is a liquid.",
				"Aim the Lens at the door to start. Tap a mirror to turn it, so the light reaches every lamp. Drag a change tile into each gate. At the end, tap a tag on each arrow to show whether heat goes in or out.",
			]
		},
	},
	"Z3L4": {
		"circuit": {
			"title": "The Reversible Circuit · Change and change back",
			"paragraphs": [
				"Finn is shut in behind door B. Each door opens when ice fills its window, and there is only one jar of ice.",
				"Heat in melts ice and evaporates water. Heat out condenses vapor and freezes water.",
				"Each state moves in its own way. Ice can't flow. Liquid water runs down or along, but never up. Vapor, water as a gas, can go every way, even up. So to reach a high door, Pip has to become vapor on the way, and turn back into ice before the window.",
				"Aim the Lens at the jar of ice to start. Then:\n1. Drag a pipe to the door.\n2. Put heaters and coolers on the pipe.\n3. Open the valve and watch Pip ride. The same water changes and then changes back: these changes are reversible.",
			]
		},
	},
	"Z3L5": {
		"observatory": {
			"title": "The Four-Change Observatory · The right change",
			"paragraphs": [
				"Snow covers Finn's dome, and the telescope's mirror is fogged. Every job here needs one of the four changes.",
				"Heat in: melting and evaporation. Heat out: freezing and condensation.",
				"Snow is solid water. Heat in melts it, and it runs off. Fog is tiny drops of liquid water. Heat in evaporates them into vapor, and the glass clears. Taking heat out of fog only freezes it into frost, which still hides the glass.",
				"Aim the Lens at the telescope to start. Choose the warm hand (heat in) or the cold hand (heat out). Then rub the glass with your finger. Think first: which change does this job need?",
			]
		},
	},
	"Z3L6": {
		"core": {
			"title": "The Phaseworks Core · The whole circle",
			"paragraphs": [
				"Ice is not broken water. It is the same water with less heat in it. Freezing takes heat out, and no particle breaks. The Core needs its cartridge frozen, and it needs the whole circle of changes turning again.",
				"Heat in: melting and evaporation. Heat out: condensation and freezing. Water goes round: ice, water, vapor, water, and back to ice.",
				"Aim the Lens at the Core to start, then turn the wheel. Pip rides it from station to station. At each gate, look at what Pip is now and what Pip must become, and tap the change between them. Finn asks two questions after each round. The last gate is always freezing, because the Core needs ice.",
			]
		},
	},
}

const EXPLANATIONS := {
	"Z1L2": {
		"ice_resonance": "Low, middle, then high set the bells shaking. The shaking cracked the bridge ice into pieces and cleared it. Breaking ice is not melting: the pieces are still solid ice.",
		"mill_counterweight": "The ice on the hinges gained heat and became liquid water. The iron hinges stayed solid: they need far more heat to melt. With the gate raised, the river turns the wheel again.",
		"melt_direct": "The race ice gained heat and became liquid water. With the ice below already gone, the water drained down the race to the wheel.",
	},
	"Z1L3": {
		"freeze_controlled": "The dam gate held the pool apart from the river, so its water stopped moving. Cryo took heat out of the still water, and it froze from the banks inward into solid ice. It is the same water, now solid.",
		"stillwater_gate": "The gate dropped into the dam. The pool is cut off from the river, so its water stopped moving. Still water can freeze into one sheet.",
	},
	"Z1L4": {
		"melt_direct": "The ice plug gained heat and melted into liquid water. Now the water can run down both channels.",
		"canal_board": "The board keeps new water out of the road channel. The water already in it slows down and stands still.",
		"freeze_controlled": "Cryo took heat out of the still water, and it froze into solid ice. Moving water would have carried the thin ice away.",
		"canal_two_states": "The same canal now holds water in two states: liquid water flowing to the wheel, and solid ice for the road. Heat decides which: take it out to freeze, put it back to melt.",
	},
	"Z1L5": {
		"freeze_controlled": "Cryo took heat out of the water in the pipe, and it froze into solid ice. Ice keeps its shape, so it plugs the pipe and the drip stops.",
		"melt_direct": "Thermal put heat back into the ice in the pipe, and it melted into liquid water. Now it can flow again.",
		"freeze_jig_release": "The same water froze and then melted. Frozen, it held still as a plug while you changed the tap. Melted, it flowed again, through the new tap into the barrel.",
	},
	"Z1L6": {
		"melt_direct": "Thermal put heat into the ice, and it melted into liquid water. Now it can flow.",
		"freeze_controlled": "Cryo took heat out of the water, and it froze into solid ice. Ice keeps its shape, so it holds the boat still.",
		"dock_launch": "Ice keeps its shape, so it could not come through the gate. Once it melted, the liquid water flowed in and filled the dock. The wooden boat floats on it.",
	},
	"Z2L1": {
		"evaporate_surface": "Water left the top of the pool slowly, with no bubbles, and went into the air. That is evaporation. Water vapor is a gas you can't see.",
		"boil_volume": "Bubbles of water vapor formed all through the heated water, fast. That is boiling. Water vapor is a gas you cannot see.",
		"landing_boil": "The fire kept putting heat into the water. It reached boiling, and bubbles of water vapor formed all through it, fast. The vapor rushed out through the whistle. The sunny basin loses water too, but slowly, only from the top: that is evaporation.",
	},
	"Z2L2": {
		"evaporate_drying": "The water in the belt evaporated: it left the canvas as water vapor, far below boiling. The sun warmed the water so it could leave, and the wind carried the vapor away so more could follow. With both, the belt dried fastest.",
	},
	"Z2L3": {
		"condense_collect": "The drops on the window came from the air. Water vapor in the warm, damp greenhouse air touched the cold glass, gave up heat to it, and turned back into liquid. In the shed's hot, dry air there was almost no vapor, so its cold window stayed dry.",
	},
	"Z2L4": {
		"evaporate_condense_route": "The sun warmed the salty pond and its water evaporated, leaving the salt behind. The vapor touched the glass, cooled by the spring's running water, gave up heat to it and condensed into fresh drops. They ran down to the gutter and the trough, and the stream came back. The same water left as vapor and came back as liquid.",
	},
	"Z2L5": {
		"evaporate_drying": "The sun gave the water in the belt heat, so it evaporated. Moving air carried the water vapor away.",
		"boil_condense_lift": "Heat went in at the firebox and the water boiled: liquid turned to gas, steam, all through the water. The steam pushed the lift. With the valve shut it blew away and the boiler ran low. With the valve open the used steam gave its heat to the cold coil and condensed back into water, which ran back to the boiler, so the same water could boil again.",
		"boiler_reservoir_return": "Thermal put heat into the water, and it boiled. The vapor turned the turbine, then gave up its heat at the condenser and turned back into liquid water. The turbine has stopped now. To use the water again, it needs heat to boil it and cooling to condense it.",
	},
	"Z2L6": {
		"skybridge_return_test": "Vapor from externally heated water drove the wheel. Exhaust then gave up heat and condensed. The tank received two liquid measures. Cooling used a separate charge, and the next run would need fresh heat.",
		"rain_circle": "Heat went into the water in the pan and it evaporated into water vapor. Warm, wet air rose up the tower. At the cold cap the vapor gave its heat away and condensed into tiny drops: a cloud. The drops grew and fell as rain into the pools, where the sun will evaporate them again. That is the water circle.",
	},
	"Z3L6": {
		"freeze_the_cartridge": "Heat went out of the water in the cartridge, and it froze into ice: liquid to solid. Nothing broke. It was the same water, only colder. With the ice locked in and the sun lamp giving heat, the Core runs the whole circle again: ice melts, water evaporates, vapor condenses into cloud, rain falls, the cold freezes it again, and round again.",
	},
}
