class_name LevelQuestions
extends RefCounted
## The questions of the levels and their answers. Saves refer to them, so keep the ids and the order.

const BANKS := {
	1:
	[
		[
			"melting",
			"The ice blocking the expedition supply route became liquid water. What is this change called?",
			["Melting", "Freezing", "Condensation"],
			0,
			"Melting is the change from a solid to a liquid."
		],
		[
			"melting",
			"To thaw the frozen supply crossing, what happens to the ice?",
			["Ice loses heat", "Ice gains heat", "Heat is destroyed"],
			1,
			"Ice absorbs heat as it changes from solid to liquid."
		],
		[
			"melting",
			"After the ice beside the field supplies melts, what substance remains?",
			["A new substance", "Only air", "Water in liquid form"],
			2,
			"Melting changes the state of water, not its identity."
		]
	],
	2:
	[
		[
			"melting",
			"Which change clears an ice plug from the camp-water pipe?",
			[
				"An ice cube becomes liquid water",
				"Liquid water becomes ice",
				"Water vapor becomes liquid"
			],
			0,
			"A solid changing into a liquid is melting."
		],
		[
			"melting",
			"How does particle movement change when solid ice melts?",
			[
				"The particles stop moving",
				"The particles can move past one another",
				"All particles disappear"
			],
			1,
			"In a liquid, particles can move past one another instead of vibrating around fixed positions."
		],
		[
			"melting",
			"If a sealed water sample carried along this route melts without leaking, what happens to its mass?",
			["Its mass disappears", "Its mass doubles", "Its mass stays the same"],
			2,
			"Changing state does not change the amount of matter in a sealed container."
		],
		[
			"melting",
			"Why is melting a physical change?",
			[
				"The substance stays the same while its state changes",
				"It always creates a new substance",
				"It destroys the water particles"
			],
			0,
			"Melting changes a substance from solid to liquid without forming a new substance."
		]
	],
	3:
	[
		[
			"freezing",
			"What must happen to heat for the cold-supply pool to freeze?",
			["The water gains heat", "The water loses heat", "The water becomes a new substance"],
			1,
			"Freezing happens when liquid water loses heat and becomes solid ice."
		],
		[
			"freezing",
			"The returned supply water becomes solid ice in the cooled pool. What is this change called?",
			["Freezing", "Melting", "Evaporation"],
			0,
			"Freezing is the change from a liquid to a solid."
		],
		[
			"freezing",
			"What do water particles do after the water freezes?",
			["Stop moving completely", "Disappear", "Vibrate around fixed positions"],
			2,
			"Particles in solid ice still move, but they vibrate around fixed positions."
		],
		[
			"freezing",
			"After liquid water freezes, what substance is the ice?",
			["A completely new substance", "Only air", "Water in solid form"],
			2,
			"Freezing changes water's state. It remains the same substance."
		]
	]
}
