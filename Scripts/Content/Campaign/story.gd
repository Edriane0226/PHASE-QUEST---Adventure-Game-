class_name Story
extends RefCounted
## The story of the game. Content and the save record only: it grants nothing, unlocks nothing and adds no gate.
## Scripts/World/Runtime/story_director.gd decides when a scene plays; the lessons keep their own order and text.
##
## A scene is a short talk of up to six lines, in whole sentences that say what happened and why (a grade 6 reader). The
## films keep one line for each shot. Each line is [speaker, words], [speaker, words, expression] or, to change Pip's
## form as the line shows, [speaker, words, expression, form]. Speakers are portrait
## roles in assets/ui/support/r3_v1/portrait-index.json ("professor_z1" is Scaldwell, "pip", "miller"); "" is the
## narrator. "{name}" becomes the player's name.
##
## Per level: "goal" (the story goal shown above the task), and scenes "<level>.<kind>":
##   waypoint  when the level's beacon wakes
##   start     right after, before the level's first lesson
##   clue      when the explorer comes near the level's clue (story_director.gd CLUES)
##   vanish    Z2L1 only: Pip vanishes (set piece 3), asked for by sunlit_landing_world.gd
##   solve     when the level's change of state has happened and its own scene and explanation are over
##   voyage    Z1L6 only: the film of the boat crossing, asked for by connected_world.gd when the boat leaves
##   ride      Z2L6 only: the film of the lift over the gorge, when the explorer goes on to the Laboratory
##   hook      on the completion card, over the hand-off to the next level
## The ending goes in with Z3L6.
##
## The record lives in extras.story as {"version":1,"seen":{id:true},"order":[id...]}. A scene counts as seen when
## it opens, so a reload or a fall in the middle never plays it twice; the Field Log plays it again on request.
const SAVE_KEY := "story"
const VERSION := 1
const LEVELS := [
	"Z1L1", "Z1L2", "Z1L3", "Z1L4", "Z1L5", "Z1L6", "Z2L1", "Z2L2", "Z2L3", "Z2L4", "Z2L5", "Z2L6", "Z3L1",
	"Z3L2", "Z3L3", "Z3L4", "Z3L5", "Z3L6"
]
const ZONES := ["melting_and_freezing", "vaporization_and_condensation", "heat_and_particles"]

## Names on the completion card, where there is no portrait.
const NAMES := {
	"pip": "Pip",
	"professor_z1": "Professor Scaldwell",
	"professor_z2": "Professor Reed",
	"professor_z3": "Professor Aster",
	"finn": "Finn",
	"miller": "The miller",
	"ferryman": "The ferryman"
}

const GOALS := {
	"Z1L1": "Open a way through the ice",
	"Z1L2": "Wake the mill and the miller",
	"Z1L3": "Get across the river",
	"Z1L4": "Bring water back to the canal village",
	"Z1L5": "Find out who F. is",
	"Z1L6": "Get the boat afloat",
	"Z2L1": "Wake the keeper of the landing",
	"Z2L2": "Find Pip",
	"Z2L3": "Find Pip",
	"Z2L4": "Bring the stream back to the farms",
	"Z2L5": "Reach the plan for the rain engine",
	"Z2L6": "Make it rain in the Vale",
	"Z3L1": "Get into the Laboratory",
	"Z3L2": "Help Professor Aster sort the ledger",
	"Z3L3": "Open the light door",
	"Z3L4": "Free Finn and the cartridge",
	"Z3L5": "See if the Core still glows",
	"Z3L6": "Start the Core again",
}

const SCENES := {
	# The prologue plays as a film (Scripts/UI/Films/intro_film.gd): one shot for each line, so keep its four lines.
	"prologue": {"title": "Phase Quest", "lines": [
		["", "Water travels in a circle through three lands. Snow melts into streams, the sun turns stream water into vapor, and the vapor makes clouds that bring rain and snow."],
		["", "A great machine, the Phaseworks Core, keeps the circle moving. One night someone took a piece out of it, and the Core stopped."],
		["", "The water stopped too. A thick fog, the Hush, crept over the lands, and everyone it touched fell fast asleep."],
		["", "Professor Scaldwell has asked you for help. You carry the last working Phase Device. It can put heat into things, or take heat out of them."]]},
	# ------------------------------------------------------------------ Act 1, Z1L1 the Melting Garden
	"Z1L1.waypoint": {"title": "The Melting Garden", "lines": [
		["professor_z1", "You lit the beacon! Its warmth is clearing the fog around it. Light every beacon you find, and we'll always have a safe place to stand.", "happy"]]},
	"Z1L1.start": {"title": "The Melting Garden", "lines": [
		["professor_z1", "{name}, thank goodness you came. I'm Professor Scaldwell. I look after the Melting Gardens, or I did, until the Core stopped.", "cold"],
		["professor_z1", "Since that night nothing here melts. The streams are ice, and the fog we call the Hush comes closer to my camp every evening.", "cold"],
		["professor_z1", "Whoever gets caught in it falls asleep and can't be woken. The miller, the ferryman, the whole canal village are asleep already.", "cold"],
		["professor_z1", "But the Hush only settles where water has stopped moving. Get the water moving again and the fog has to go.", "explaining"],
		["professor_z1", "Three walls of ice block the way to the garden gate. Could you start with those?", "explaining"],
		["professor_z1", "The heater, the fan and the mirrors are my own tools for keeping this path clear. The fan has come apart and the mirrors have been knocked crooked, so you'll have to set them right.", "explaining"],
		["professor_z1", "The gate opens when its six lamps are lit, but their crystals are frozen into the snow. Warm them loose and bring them along.", "explaining"]]},
	"Z1L1.solve": {"title": "A drop wakes up", "lines": [
		["pip", "Whoa! I can move! I can really move!", "happy", "drop"],
		["pip", "I was part of that ice wall. I've been stuck in it for weeks. Then you put heat into it, and I melted out.", "neutral"],
		["pip", "My name's Pip, and I'm a drop of water. I was water when I was ice, too. I was just too cold to go anywhere.", "happy"],
		["pip", "Can I come with you? The rest of my river is still frozen, and I'd like it back.", "neutral"]]},
	"Z1L1.clue": {"title": "Grey bootprints", "lines": [
		["pip", "Look, bootprints! The new snow hasn't covered them, so somebody walked here after everything froze.", "worried"],
		["pip", "They come from the Professor's camp and go off toward the mill. Why would anyone come this close and not say hello?", "worried"]]},
	"Z1L1.hook": {"title": "The Melting Garden", "lines": [
		["pip", "My river runs past the Frozen Mill. The bootprints go that way too. Let's find out who made them!", "happy"]]},
	# ------------------------------------------------------------------ Act 1, Z1L2 the Frozen Mill
	"Z1L2.waypoint": {"title": "The Frozen Mill", "lines": [
		["pip", "The beacon's lit! I can feel the river down there, under all that ice. It wants to move.", "happy"]]},
	"Z1L2.start": {"title": "The Frozen Mill", "lines": [
		["professor_z1", "This mill grinds the flour for the whole valley. The river turns its wheel, but the river is frozen, so the wheel has stopped.", "cold"],
		["professor_z1", "The miller fell asleep at his own front door, and the Hush is sitting right on top of the roof.", "cold"],
		["professor_z1", "Those bells belong to the mill. Every winter the miller rings them in order, and the shaking cracks the ice on the crossing.", "explaining"],
		["pip", "So if we melt the ice, the river turns the wheel, and moving water pushes the fog away?", "neutral"],
		["professor_z1", "That's right. You learn quickly for a drop of water.", "happy"]]},
	"Z1L2.clue": {"title": "A note on the door", "lines": [
		["", "A note is pinned to the wheelhouse door. It says: \"I'm sorry about the mill. I will fix it. F.\""],
		["pip", "So F. is the one who made the bootprints. But what did F. do to the mill?", "worried"]]},
	"Z1L2.solve": {"title": "The mill wakes", "lines": [
		["miller", "Oh, my head. How long have I been asleep? Wait, is that my wheel turning?", "happy"],
		["pip", "We melted the ice, so the river's running again! And look, the fog's going back up the hill.", "happy"],
		["miller", "Then I owe you both a loaf of bread. Two loaves!", "happy"]]},
	"Z1L2.hook": {"title": "The Frozen Mill", "lines": [
		["miller", "The note? A boy in a grey coat left it, the night before I fell asleep. He was crying. Then he walked off toward the river crossing at Stillwater.", "neutral"]]},
	# ------------------------------------------------------------------ Act 1, Z1L3 Stillwater Crossing
	"Z1L3.waypoint": {"title": "Stillwater Crossing", "lines": [
		["pip", "That's Stillwater Crossing. The river's wide here, and I can't see a bridge anywhere.", "neutral"]]},
	"Z1L3.start": {"title": "Stillwater Crossing", "lines": [
		["professor_z1", "People used to cross on the ferry. It's on the far side, and the ferryman is asleep beside it.", "cold"],
		["professor_z1", "The ferryman built that dam gate to hold the water still, so his ferry could cross safely.", "explaining"],
		["professor_z1", "Until today you could have walked over on the ice. But you woke the mill, so the river is running again and its ice has broken up.", "neutral"],
		["pip", "Oops. So we fixed the river and lost the bridge?", "worried"],
		["professor_z1", "Yes, and you can make a new one out of the river itself. You have a Phase Device that takes heat out of things.", "explaining"]]},
	"Z1L3.clue": {"title": "Bootprints that stop", "lines": [
		["pip", "The grey boots walked straight out to here, with two long lines beside them. Then it all stops at the water.", "worried"],
		["pip", "He must have crossed while the river was still ice. So he's on the other side, and he's days ahead of us.", "neutral"]]},
	"Z1L3.solve": {"title": "An ice bridge", "lines": [
		["pip", "Brrr! You took my heat out, and now I'm solid. I thought freezing would hurt, but it's only cold.", "worried", "ice"],
		["pip", "And now I'm warm and runny again! Ice or water, I'm still me.", "happy", "drop"],
		["ferryman", "Hm? Who made a bridge of ice over my river? That's the best one I've ever seen!", "happy"]]},
	"Z1L3.hook": {"title": "Stillwater Crossing", "lines": [
		["ferryman", "A boy in a grey coat? He crossed the ice before I dozed off, pulling a sled. He took the path along the canal.", "neutral"]]},
	# ------------------------------------------------------------------ Act 1, Z1L4 Two-State Canal
	"Z1L4.waypoint": {"title": "The Two-State Canal", "lines": [
		["pip", "This is the canal village. There's no water in the canal at all. Something must be holding it back.", "neutral"]]},
	"Z1L4.start": {"title": "The Two-State Canal", "lines": [
		["professor_z1", "The village gets its water from this canal. A plug of ice has blocked it, so the waterwheel has stopped and everyone's asleep.", "cold"],
		["professor_z1", "There's a second problem. The road to the next beacon is over on the island, and the bridge to it is gone.", "cold"],
		["pip", "So the village needs water that moves, and we need ice that stays still. From one canal?", "worried"],
		["professor_z1", "The canal splits in two. Decide which side should flow and which side should freeze.", "explaining"]]},
	"Z1L4.clue": {"title": "Sled tracks", "lines": [
		["pip", "Look at the ground! Here are the grey boots again, and the two long lines beside them. The lines are from the sled the ferryman talked about.", "neutral"],
		["pip", "The lines are deep, so he was pulling something heavy. It looks like he was heading for the old workshop.", "worried"]]},
	"Z1L4.solve": {"title": "Water and a road", "lines": [
		["carter", "The wheel's turning! And there's a road of ice to the island. Did you do both of those at once?", "happy"],
		["pip", "It's all the same water. One side is moving and the other side is frozen.", "happy"],
		["carter", "I saw the boy with the sled, before I fell asleep. He had a big iron clamp on it, the kind that holds a frost cartridge. It was empty.", "neutral"],
		["professor_z1", "A frost cartridge? That's the piece that was taken out of the Core!", "cold"]]},
	"Z1L4.hook": {"title": "The Two-State Canal", "lines": [
		["pip", "If the boy has the clamp, he must know what happened to the Core. Look, his tracks go across the island toward the old workshop. Come on!", "neutral"]]},
	# ------------------------------------------------------------------ Act 1, Z1L5 Snowbound Workshop
	"Z1L5.waypoint": {"title": "The Snowbound Workshop", "lines": [
		["pip", "There's no smoke from the chimney, but I can hear water running inside. Somebody left a tap on!", "neutral"]]},
	"Z1L5.start": {"title": "The Snowbound Workshop", "lines": [
		["professor_z1", "The tap in the workshop is broken, and it won't close. The water the village just got back is pouring away onto the floor.", "cold"],
		["pip", "Can't we just put a new tap on?", "neutral"],
		["professor_z1", "With the water still running, you'd be soaked before you got it on. Find a way to stop the water inside the pipe first.", "explaining"]]},
	"Z1L5.clue": {"title": "Finn's bench", "lines": [
		["", "On the workbench lies the plan of a boat. Beside it is a page of notes, crossed out: \"Ice is broken water. Warm it up and it is mended.\" It is signed F."],
		["pip", "Broken water? That can't be right. I've been ice, and I wasn't broken.", "worried"],
		["pip", "Professor? You've gone very quiet.", "worried"]]},
	"Z1L5.solve": {"title": "Water and warmth", "lines": [
		["pip", "The tap works and the floor's drying. Professor, you know who F. is, don't you?", "neutral"],
		["professor_z1", "I know that handwriting. I used to have a student named Finn. This was his bench.", "cold"],
		["pip", "Why didn't you tell us?", "worried"],
		["professor_z1", "Because I hoped I was wrong. Let's find him first, and then I'll tell you the rest.", "cold"]]},
	"Z1L5.hook": {"title": "The Snowbound Workshop", "lines": [
		["pip", "Finn's plan says he keeps his boat at the Frozen Dock. If he wants to leave the Gardens, that's where he'll be!", "neutral"]]},
	# ------------------------------------------------------------------ Act 1, Z1L6 Frozen Dock
	"Z1L6.waypoint": {"title": "The Frozen Dock", "lines": [
		["pip", "Can you smell the salt? That's the sea. And there's a boat in the dock, just like the one on the plan.", "happy"]]},
	"Z1L6.start": {"title": "The Frozen Dock", "lines": [
		["professor_z1", "That's Finn's boat. It's sitting in a dry dock, and the harbor outside the gate has frozen solid.", "cold"],
		["professor_z1", "It's the only boat left, and the Hush is coming down the hill behind us. We have to get it afloat.", "cold"],
		["pip", "A boat needs water under it. There's plenty right outside the gate, but it's all ice.", "worried"],
		["professor_z1", "Then you know where to begin.", "explaining"]]},
	"Z1L6.clue": {"title": "Prints to the harbor", "lines": [
		["", "Grey bootprints lead down the path to the harbor. They are fresh."],
		["pip", "These are new! He's here. He's here right now!", "worried"]]},
	"Z1L6.solve": {"title": "The hooded figure", "lines": [
		["", "The boat floats. The hooded figure on the dock pulls back his hood. It is a boy of about your age, holding an empty iron clamp."],
		["finn", "I'm Finn. I watched you melt that ice, and the water was fine afterward. I don't understand how.", "concerned"],
		["finn", "I have three questions about it. Please answer them, and I'll take you across the sea.", "neutral"]]},
	"Z1L6.hook": {"title": "The Frozen Dock", "lines": [
		["finn", "It was me. I took the frost cartridge out of the Core. Its ice had cracks in it, and I thought I could mend it. Then everything stopped.", "concerned"],
		["finn", "Get in. The Vale is on the other side, and they need water even more than you do.", "neutral"]]},
	# The boat to the Vale, a film (Scripts/UI/Films/boat_film.gd): one shot for each line, so keep the three lines.
	"Z1L6.voyage": {"title": "Across the water", "lines": [
		["", "Finn takes the tiller and you raise the sail. Behind you, the Hush rolls down the hill and covers the dock."],
		["", "Hour by hour the air grows warmer. The snow stops, and the ice on the sea melts away."],
		["", "The boat slides onto the sand of the Sunpetal Vale. Finn jumps out and hurries off up the trail, too ashamed to talk."]]},
	# Any later trip is one shot. These two are not kept in the Field Log.
	"crossing.vale": {"title": "Across the water", "lines": [["", "You sail out of the snow, to the Sunlit Landing."]]},
	"crossing.dock": {"title": "Across the water", "lines": [["", "You sail back into the snow, to the Frozen Dock."]]},
	# ------------------------------------------------------------------ Act 2, Z2L1 Sunlit Landing
	"Z2L1.waypoint": {"title": "The Sunlit Landing", "lines": [
		["pip", "It's so warm here! Look at that sunny pool. I'm going in!", "happy"]]},
	"Z2L1.start": {"title": "The Sunlit Landing", "lines": [
		["professor_z2", "Visitors! I'm Marisol Reed, and I farm this valley. You've come at a bad time. It hasn't rained here since the Core stopped.", "concerned"],
		["pip", "But I can see water. There are big lakes everywhere!", "neutral"],
		["professor_z2", "That's salt water from the sea. You can't drink it, and it kills the crops. We need fresh water, and that only comes from rain.", "explaining"],
		["professor_z2", "The sun dries up every pool we fill. The water goes up into the air and never comes back down as rain.", "concerned"],
		["professor_z2", "The road inland is over that ramp, but the keeper pulled it up and then the Hush put her to sleep. Her steam whistle is loud enough to wake her.", "explaining"]]},
	"Z2L1.clue": {"title": "Finn's boat", "lines": [
		["", "Finn's boat lies empty on the shore. Grey bootprints lead away from it, up toward the orchard."],
		["professor_z2", "A boy ran past me this morning. He said he was sorry about the rain, and that he was going to bring it back by himself.", "concerned"],
		["professor_z2", "He ran over the ramp this morning. The keeper pulled it up behind him, and then the Hush put her to sleep.", "explaining"]]},
	# Set piece 3: in the sun Pip gets lighter, shimmers, and is gone mid-sentence. Pip stays away until Z2L3's Solve.
	"Z2L1.vanish": {"title": "Pip?", "lines": [
		["", "The water in the kettle grows hot and begins to steam. Over in the sunny pool, Pip is steaming too."],
		["pip", "The sun feels lovely. I'm getting lighter and lighter. I feel as if I could just float aw—", "happy", "vapour"],
		["", "Pip's voice stops. Where Pip was sitting there is only warm, empty air."],
		["professor_z2", "Your friend was in the sun too long. The heat turned that little drop into vapor, and vapor is a gas you can't see.", "concerned"],
		["professor_z2", "Pip isn't gone. Pip is in the air somewhere, and we'll find a way to get your friend back.", "explaining"]]},
	"Z2L1.solve": {"title": "The keeper wakes", "lines": [
		["", "The whistle screams. The door of the hut flies open, and the keeper looks out: \"Who's blowing my whistle? Oh, visitors! Come up, the ramp is down.\""],
		["professor_z2", "So water has two ways to leave. The sun takes it slowly, from the top of a pool. That's evaporation.", "explaining"],
		["professor_z2", "A hot fire makes it boil, and then vapor bubbles up all through the water at once. Either way, it ends up in the air.", "explaining"]]},
	"Z2L1.hook": {"title": "The Sunlit Landing", "lines": [
		["professor_z2", "Pip went up with the warm air, and the wind blows inland from here. Let's follow it through the orchard and look for your friend.", "concerned"]]},
	# ------------------------------------------------------------------ Act 2, Z2L2 Drying Orchard
	"Z2L2.waypoint": {"title": "The Drying Orchard", "lines": [
		["professor_z2", "This is my orchard. The trees haven't had a drop of rain for weeks, and half the leaves have fallen.", "concerned"]]},
	"Z2L2.start": {"title": "The Drying Orchard", "lines": [
		["professor_z2", "The wind that carried Pip off blows through my apple trees, so that's where we'll look first. They stand behind the harvest gate.", "concerned"],
		["professor_z2", "The fence keeps the deer away from the apples, and at harvest time we bring the full crates out through the gate. The windmill opens it with a canvas belt, but the belt has come off.", "explaining"],
		["professor_z2", "It fell into the horses' water trough, and it's soaked. A wet belt slips on the wheel, so the gate won't move.", "concerned"],
		["professor_z2", "We need it dry, and soon. You've seen what the sun did to Pip. The water in that belt can leave in the same way.", "explaining"],
		["professor_z2", "You'll have to be quick. Canvas that stays damp too long goes stiff, and then it won't bend round the wheel. If that happens, soak it in the trough until it's soft and try again.", "concerned"]]},
	"Z2L2.clue": {"title": "A scorched belt", "lines": [
		["", "A burnt canvas belt lies on the ashes of a small fire. The note beside it says: \"I tried to dry the spare belt faster. Now it is ruined. F.\""],
		["professor_z2", "So Finn tried to open the gate for us. He used far too much heat, but he was trying to help.", "concerned"]]},
	"Z2L2.solve": {"title": "The gate opens", "lines": [
		["", "The dry belt grips the wheel. The windmill winds up its rope, and the harvest gate swings open."],
		["professor_z2", "The sun warmed the water in the belt until it turned to vapor. The wind carried the vapor away and made room for more.", "explaining"],
		["professor_z2", "That's twice today I've watched water go into the air. Now I'd like to see some of it come back.", "neutral"]]},
	"Z2L2.hook": {"title": "The Drying Orchard", "lines": [
		["professor_z2", "Pip isn't among the apple trees, so the wind must have carried your friend farther.", "concerned"],
		["professor_z2", "I've been thinking about Pip. On cold mornings I find water on my windows, and I never put it there. Let's go to my greenhouse. The air in there is full of vapor.", "explaining"]]},
	# ------------------------------------------------------------------ Act 2, Z2L3 Dewglass Greenhouse
	"Z2L3.waypoint": {"title": "The Dewglass Greenhouse", "lines": [
		["professor_z2", "This is my greenhouse. The air in here is always damp.", "neutral"],
		["professor_z2", "A warm spring fills the pond. It's only a trickle, just enough for this one greenhouse.", "explaining"]]},
	"Z2L3.start": {"title": "The Dewglass Greenhouse", "lines": [
		["professor_z2", "The last seedlings in the valley are in here. The air is full of water, and still they're drying out.", "concerned"],
		["professor_z2", "That's because the water in the air is vapor. The plants can't drink it until it turns back into drops.", "explaining"],
		["professor_z2", "If your friend is anywhere, it's in this air. How could we turn vapor back into water?", "concerned"]]},
	# The clue shows in the mist on the cooled window, so it plays when the mist first forms.
	"Z2L3.clue": {"title": "A handprint", "lines": [
		["", "As the cold glass mists over, a handprint shows on it. Someone pressed a hand against this window not long ago."],
		["professor_z2", "That's too small to be mine. Finn stood here too, trying to work out where the water had gone.", "concerned"]]},
	# Set piece 4: the drops on the cold glass run together, and the biggest one blinks. Pip is back.
	"Z2L3.solve": {"title": "Pip!", "lines": [
		["", "The drops on the cold glass run together into one big drop. It opens its eyes and blinks."],
		["pip", "Hello? Is that you? I was spread out all over the sky, and then I touched something cold, and here I am!", "worried", "dew"],
		["pip", "I was so light that nobody could see me. I shouted, but vapor isn't very loud.", "happy", "drop"],
		["professor_z2", "The cold glass took the heat out of you, so you turned back into water. Welcome back, Pip. We missed you.", "happy"]]},
	"Z2L3.hook": {"title": "The Dewglass Greenhouse", "lines": [
		["pip", "I could see the whole valley from up there! Finn's at the old stream, and he's building a wall across it with planks. We have to talk to him.", "neutral"]]},
	# ------------------------------------------------------------------ Act 2, Z2L4 Returning Stream
	"Z2L4.waypoint": {"title": "The Returning Stream", "lines": [
		["professor_z2", "This stream used to bring fresh water down to every farm in the valley. Now look at it. There's nothing below that dam but dry stones.", "concerned"]]},
	"Z2L4.start": {"title": "The Returning Stream", "lines": [
		["professor_z2", "With no rain, the stream got smaller every week. Then somebody built a dam and shut off the little we had left.", "concerned"],
		["pip", "That's Finn, up there on the dam! Finn, let the water go!", "worried"],
		["", "Finn looks at you, shakes his head, and says nothing."],
		["professor_z2", "We won't wait for him. There's an old solar still on the bank. It can make fresh water out of that salty pond, if we set it up properly.", "explaining"]]},
	# Finn's note is nailed to his dam; it plays when the explorer comes near the dam.
	"Z2L4.clue": {"title": "A note on the dam", "lines": [
		["", "A note is nailed to the dam: \"Water keeps leaving and never comes back. I am keeping this last bit safe. F.\""],
		["pip", "He's scared that it will all disappear. But I left, and I came back! He just hasn't seen it happen.", "neutral"]]},
	# Finn says nothing, all level. At the solve he opens his dam himself.
	"Z2L4.solve": {"title": "The stream comes back", "lines": [
		["", "Fresh water runs out of the still and down the stream bed, past the dry stones, toward the farms."],
		["pip", "See, Finn? The water left the pond as vapor, and the cold glass turned it back into drops!", "happy"],
		["", "Finn watches the water for a long time. Then he lifts the planks out of his dam, one by one, and lets the rest of the stream go."]]},
	"Z2L4.hook": {"title": "The Returning Stream", "lines": [
		["", "Finn stops beside you. \"I didn't know it could come back,\" he says quietly. Then he walks off east, toward the old steamworks."]]},
	# ------------------------------------------------------------------ Act 2, Z2L5 Steamworks Garden
	"Z2L5.waypoint": {"title": "The Steamworks Garden", "lines": [
		["professor_z2", "These are the old steamworks. My grandmother worked here. They built engines that ran on boiling water.", "neutral"]]},
	"Z2L5.start": {"title": "The Steamworks Garden", "lines": [
		["professor_z2", "The still gives us a stream, but only rain can water the whole valley. There's an old plan for a rain engine, up on that high platform.", "explaining"],
		["professor_z2", "The steam lift is the only way up. Finn has been trying to start it, by the look of things.", "concerned"],
		["pip", "He's lit a fire, but his boiler is empty! You can't make steam without water.", "worried"]]},
	# Finn's coat hangs on a hook on a post at the yard's edge; it plays when the explorer comes near it.
	"Z2L5.clue": {"title": "A coat on a hook", "lines": [
		["", "Finn's grey coat hangs on a hook. There is soot on its sleeves."],
		["pip", "He's been working here all night. He isn't trying to hide any more. He's trying to put things right.", "neutral"]]},
	# Finn speaks from below, at the firebox, looking up at the explorer on the gantry with the engine plan.
	"Z2L5.solve": {"title": "The engine plan", "lines": [
		["", "At the top of the lift, the plan for the rain engine lies on a dusty desk. Finn calls up from the firebox below."],
		["finn", "I kept making more fire and losing all the steam! You cooled the steam and used the same water again. I should have thought of that.", "neutral"],
		["pip", "You could have asked us, you know.", "neutral"],
		["finn", "I know. I'm asking now.", "concerned"]]},
	"Z2L5.hook": {"title": "The Steamworks Garden", "lines": [
		["finn", "The plan shows a tower that makes rain. I've started to build it on the hill. Will you help me finish it? Then I'll tell you everything about that night.", "neutral"]]},
	# ------------------------------------------------------------------ Act 2, Z2L6 Skybridge Engine
	"Z2L6.waypoint": {"title": "The Skybridge Engine", "lines": [
		["professor_z2", "So this is the rain engine. If it works, it will be the first rain in the Vale since the Core stopped.", "neutral"]]},
	"Z2L6.start": {"title": "The Skybridge Engine", "lines": [
		["finn", "I built the tower just as the plan shows. There's water in the pan and wood under it, but I can't get any rain out of it.", "concerned"],
		["pip", "I've been ice, and I've been vapor, but I've never been rain! What do we have to do?", "happy"],
		["professor_z2", "You've made water leave, and you've made it come back. This tower has to do both, one after the other.", "explaining"]]},
	# The engine plan, pinned on a board beside the tower (rain_layout.gd PLACES.board); it plays when the explorer
	# comes near it.
	"Z2L6.clue": {"title": "The engine plan", "lines": [
		["", "The plan is pinned to a board. At the very top of the tower, it shows a slot for a frost cartridge."],
		["pip", "That's the piece that's missing from the Core! So a frost cartridge must be there to keep something cold.", "worried"]]},
	# Set piece 5: the cloud darkens over the tower and the first rain falls across the Vale; the dry pools fill.
	"Z2L6.solve": {"title": "The first rain", "lines": [
		["", "The cloud over the tower turns dark. Then rain begins to fall, all across the Vale, and the dry pools start to fill."],
		["professor_z2", "Rain! Look at it! Oh, my poor trees, drink up!", "happy"],
		["finn", "So the vapor needed to get cold. That's what the cartridge does in the Core. When I took it out, no more clouds could form.", "concerned"],
		["pip", "And now you know how to fix it.", "happy"]]},
	"Z2L6.hook": {"title": "The Skybridge Engine", "lines": [
		["finn", "This rain will last only as long as our snow does. To bring it back for good, the Core needs its cartridge, and I hid that in the Laboratory's cold store.", "concerned"],
		["finn", "It's been melting ever since. I know a path up the cliff, so I'll run ahead.", "neutral"],
		["finn", "The skybridge used to cross the gorge. Only the lift still runs. Take the lift, and meet me there!", "neutral"]]},
	# The lift ride to the Laboratory as a short film (lift_film.gd), one line for each shot. Finn is not on it: he is
	# next seen inside the Laboratory (Z3L4).
	"Z2L6.ride": {"title": "Over the gorge", "lines": [
		["", "Rain drums on the roof as the lift carries you up and out of the Vale."],
		["", "High over the gorge the air turns bitterly cold, and the raindrops freeze into snow."],
		["", "The lift stops below the Phaseworks Laboratory. As you step out, the light in its last window goes dark."]]},
	# Any later trip is one shot. These two are not kept in the Field Log.
	"crossing.lab": {"title": "Over the gorge", "lines": [["", "You ride up into the snow, to the Laboratory."]]},
	"crossing.engine": {"title": "Over the gorge", "lines": [["", "You ride back down to the Vale, to the Skybridge Engine."]]},
	# ------------------------------------------------------------------ Act 3, Z3L1 The Particle Lab Aster is only a
	# voice on the lab speakers until the doorway is clear. At the start Pip goes ahead to the lab door and freezes
	# into the ice there (the ice_block sheet draws Pip in it; story_director.gd hides Pip until the Solve).
	"Z3L1.waypoint": {"title": "The Particle Lab", "lines": [
		["professor_z3", "Hello? Is somebody out there? This is Professor Aster. I'm speaking through the loudspeaker. I've been locked in since the Core stopped!", "concerned"]]},
	"Z3L1.start": {"title": "The Particle Lab", "lines": [
		["professor_z3", "The door between us is full of ice. You could melt it, but please be careful! My instruments are right beside it.", "concerned"],
		["professor_z3", "If all that water comes down at once, it will ruin them, and we can't start the Core without them.", "concerned"],
		["pip", "I'm good with ice. I'll go and take a look!", "happy"],
		["", "Pip zooms up the slope to the door. It is so cold there that Pip freezes, and gets stuck in the ice."]]},
	# Aster's log, open on a lectern below the slope (airlock_layout.gd PLACES.log).
	"Z3L1.clue": {"title": "Aster's log", "lines": [
		["", "Professor Aster's log lies open. The last line says: \"Finn came in during the night, very upset. He put something in the cold store and ran off.\""]]},
	# After the third board: the block has melted into the tray and the drain, and Pip, frozen in it, is free at the
	# door.
	"Z3L1.solve": {"title": "Not one drop", "lines": [
		["", "The last of the ice melts into the tray and runs away down the drain. One drop jumps clear."],
		["pip", "I'm out! When I was ice, all my little particles could only shiver in one place.", "happy"],
		["pip", "Then the heat came in and they shook faster and faster, until they broke loose and started to slide around. That's what melting feels like!", "happy"]]},
	"Z3L1.hook": {"title": "The Particle Lab", "lines": [
		["professor_z3", "You didn't spill a drop! Come in, come in. I need your help with the Core, and I'm afraid the lab is in a terrible mess.", "happy"]]},
	# ------------------------------------------------------------------ Act 3, Z3L2 The Heat Ledger Aster in person,
	# by the bench (sorting_layout.gd PLACES.aster).
	"Z3L2.waypoint": {"title": "The Heat Ledger", "lines": [
		["professor_z3", "There you are. I'm in the sorting room, just up ahead. Please mind the floor when you come in. Everything fell off the shelves when the Core stopped.", "concerned"]]},
	"Z3L2.start": {"title": "The Heat Ledger", "lines": [
		["professor_z3", "These cards are my heat ledger. Each one shows water changing, and tells the Core whether heat has to go in or come out.", "explaining"],
		["professor_z3", "They're all mixed up, and I can't set the Core until they're sorted. It takes me hours by myself.", "concerned"],
		["pip", "Water changing? That's what I do! I've done all of these on the way here.", "happy"],
		["professor_z3", "Then you're just the helper I need.", "happy"]]},
	# The old paper label on the lid of the sample box at the bench's left end (the sort_bench sheet draws it).
	"Z3L2.clue": {"title": "An old label", "lines": [
		["", "There is an old label on the lid of a sample box, in faded handwriting: \"Cold store. Keep shut. Scaldwell.\""],
		["pip", "Professor Scaldwell worked here? He never told us that.", "worried"]]},
	"Z3L2.solve": {"title": "Both lamps", "lines": [
		["", "Both shelf lamps light up. One after another, the lights in the room come on."],
		["pip", "When heat goes in, my particles speed up. When heat comes out, they slow down. It works every time!", "happy"],
		["professor_z3", "That's the whole ledger in two sentences. Now I can set the Core. All we need is its cartridge.", "happy"]]},
	"Z3L2.hook": {"title": "The Heat Ledger", "lines": [
		["professor_z3", "Scaldwell? Oh yes, he taught here for years. Finn was his favorite student. Didn't he say so?", "neutral"],
		["pip", "No. He said he'd tell us the rest later. I think it's later now.", "worried"]]},
	# ------------------------------------------------------------------ Act 3, Z3L3 The Diagram Door Aster in front of
	# the light door (diagram_layout.gd PLACES.aster). Finn's diagrams lead from the beacon to it.
	"Z3L3.waypoint": {"title": "The Diagram Door", "lines": [
		["professor_z3", "The way to the cold store is behind this door, and the door won't open. It works by light, and the light has lost its way.", "concerned"]]},
	"Z3L3.start": {"title": "The Diagram Door", "lines": [
		["professor_z3", "The light has to travel right round the diagram: from ice to water, from water to vapor, and all the way back to ice.", "explaining"],
		["pip", "That's my whole trip! I was ice in the Gardens and vapor in the Vale.", "happy"],
		["professor_z3", "Good. Then you can tell us which change belongs at each gate.", "neutral"]]},
	# Finn's three crossed-out diagrams, pinned on the wall left of the door (the finn_papers sheet draws them). The
	# "broken water" is Finn's wrong idea that freezing breaks water; the last levels put it right.
	"Z3L3.clue": {"title": "Finn's diagrams", "lines": [
		["", "Three of Finn's old drawings are pinned to the wall. On each one, an arrow goes from \"water\" to \"ice\", and beside the ice he has written \"broken\"."],
		["pip", "There it is again. Why does Finn think that ice is broken water? Who told him that?", "worried"]]},
	"Z3L3.solve": {"title": "All the way round", "lines": [
		["", "The light runs all the way round the diagram and back to where it started. With a deep hum, the door opens, and so does the blue door at the end of the passage."],
		["pip", "Solid, liquid, gas, and back to solid! It goes round, and I'm the same water the whole way.", "happy"],
		["professor_z3", "If ice were broken, the circle would stop there. It doesn't. I wish I had shown this to Finn long ago.", "concerned"]]},
	"Z3L3.hook": {"title": "The Diagram Door", "lines": [
		["professor_z3", "Wait, I can hear somebody knocking. There's a person shut in behind the next doors!", "concerned"]]},
	# ------------------------------------------------------------------ Act 3, Z3L4 The Reversible Circuit Aster
	# outside door A (circuit_layout.gd PLACES.aster); Finn inside the glass gallery at door B. Finn's three notes lead
	# down from C0 to it. Each door opens when its window holds ice; the jar of ice is outside door A.
	"Z3L4.waypoint": {"title": "The Reversible Circuit", "lines": [
		["pip", "It's Finn! He's behind the glass, and he's holding the cartridge!", "worried"]]},
	"Z3L4.start": {"title": "The Reversible Circuit", "lines": [
		["finn", "I got to the cold store first, but the power failed and both doors shut behind me. I can't get out!", "worried"],
		["professor_z3", "Each door has a window, and it opens only when that window is filled with ice. All I have left is one jar.", "concerned"],
		["pip", "One jar for two doors? Then we'll have to use the same water twice.", "neutral"],
		["professor_z3", "Lay a pipe from the jar to each window. Think about where heat has to go in, and where it has to come out.", "explaining"]]},
	# The clue is Finn himself, stuck at the second door: it plays when the explorer comes near the gallery.
	"Z3L4.clue": {"title": "Finn, at the second door", "lines": [
		["", "Finn is standing behind the glass at door B. The window in his door is empty."],
		["finn", "I had some ice in here. I melted it so I could move it to the window, and it ran away down the drain. I always do that. I warm things up, and then they're gone.", "worried"]]},
	# Set piece: window B holds ice, door B slides open after the question is answered.
	"Z3L4.solve": {"title": "The same water, round and back", "lines": [
		["", "Window B fills with ice. The light shines through it, and Finn's door slides open."],
		["finn", "That's the same water that was in the jar! It melted, it turned to vapor, and now it's ice again. It isn't broken at all.", "happy"],
		["pip", "That's what I've been trying to tell you! Ice, water, vapor, I'm always me.", "happy"],
		["finn", "Then the cartridge isn't ruined either. It's only melted.", "happy"]]},
	"Z3L4.hook": {"title": "The Reversible Circuit", "lines": [
		["finn", "Before we go to the Core, come up to my observatory. My log of that night is there, and the telescope can show us if the Core is still alive.", "neutral"]]},
	# ------------------------------------------------------------------ Act 3, Z3L5 The Four-Change Observatory Finn's
	# observatory on the knoll (dome_layout.gd). Finn at his desk; Aster on the knoll's front. Finn's torn log pages
	# lead from C0 to it (observatory_world.gd PAGES). Scaldwell speaks only on the radio, voice only (set piece 7).
	"Z3L5.waypoint": {"title": "The Four-Change Observatory", "lines": [
		["professor_z3", "Finn's observatory is on top of this hill. He used to spend every night up here, watching the stars.", "explaining"]]},
	"Z3L5.start": {"title": "The Four-Change Observatory", "lines": [
		["finn", "This is where I was that night. I looked at the Core through the telescope, and I saw cracks in the cartridge's ice.", "concerned"],
		["finn", "I thought it was dying. So I ran down and pulled it out.", "concerned"],
		["professor_z3", "If the Core still has even a little light in it, we can start it again. If the light has gone out, we can't.", "concerned"],
		["professor_z3", "We need the telescope to find out. But the dome is covered in snow, and the mirror has fogged up.", "explaining"]]},
	# The clue is the last page of Finn's log, written on the fogged mirror: it plays once the level's "log_read" is saved
	# (the mirror cleared on the wipe and reveal screen).
	"Z3L5.clue": {"title": "Finn's log", "lines": [
		["", "The last page of the log was stuck to the mirror, under the fog. The handwriting is not Finn's. It says: \"Lesson 1. Ice is broken water.\""],
		["pip", "I know that writing. It was on the box in the lab. That's Professor Scaldwell's!", "worried"],
		["finn", "It was the first thing he ever taught me. I believed it, so I tried to mend the ice.", "concerned"]]},
	# Set piece 7: the slit open on the night sky, the telescope risen to it. The telescope's view: stars, and far away,
	# low down, the dim light of the Core. The radio on Finn's desk crackles.
	"Z3L5.solve": {"title": "The night sky", "lines": [
		["", "Through the telescope you can see the Core, far below. A small light is still glowing inside it. Then the radio on Finn's desk crackles."],
		["professor_z1", "Finn? It's Scaldwell. I've been listening. That lesson was wrong, and I found out years ago. I was too proud to tell you.", "cold"],
		["finn", "I walked to your camp that night to ask you for help. I stood behind your tent, and I was too scared to knock.", "concerned"],
		["professor_z1", "I wish you had. None of this was your fault alone. I'm sorry, Finn.", "cold"],
		["finn", "I'm sorry too. The Core still has some light, Professor. We can fix this.", "happy"]]},
	"Z3L5.hook": {"title": "The Four-Change Observatory", "lines": [
		["finn", "The cartridge has to be ice again before the Core will take it. I know how to do that now. Come on!", "happy"]]},
	# ------------------------------------------------------------------ Act 3, Z3L6 Phaseworks Core The Core on the
	# dais at the top of the Laboratory (core_layout.gd). Finn by the cartridge; Aster on the dais's front. The cable
	# leads to it from C0. There is no clue. The Solve is the ending: it plays after set piece 8 (the tour across the
	# three lands, phaseworks_core_world.gd), and Pip turns to rain on the last line Pip speaks (story.md: rain over
	# the Gardens) (story_director.gd: Pip does not follow after it). There is no Hook: the completion panel is the
	# ending.
	"Z3L6.waypoint": {"title": "The Phaseworks Core", "lines": [
		["professor_z3", "The Core is in the hall at the top of the Laboratory. Follow the thick cable and it will take you there.", "explaining"]]},
	"Z3L6.start": {"title": "The Phaseworks Core", "lines": [
		["finn", "Here's the cartridge. There's nothing in it but water now. I used to think that meant I'd broken it.", "concerned"],
		["pip", "It looks fine to me. It's just warm.", "neutral"],
		["professor_z3", "The Core needs the whole circle: ice, water, vapor, and back to ice. If you turn the wheel, somebody has to go round with it.", "explaining"],
		["pip", "I'll go! I've had plenty of practice.", "happy"]]},
	"Z3L6.solve": {"title": "The circle", "lines": [
		["finn", "It's frozen, and the Core is running! The ice was never broken. It was only water that had lost its heat.", "happy"],
		["pip", "I can feel my whole river moving again. I have to go with it now.", "neutral"],
		["finn", "Will we see you again?", "concerned"],
		["pip", "Of course you will! I'll be in the snow, and the streams, and the clouds. When it rains, look up and wave.", "happy", "rain"],
		["professor_z1", "This is Scaldwell on the radio. The brook is running past my tent, and the whole village is awake. Thank you, {name}. Thank you all.", "happy"]]},
	# The ending as a short film (ending_film.gd), one line for each shot, so keep the four lines. It plays after the
	# Solve, once the level is saved complete, and the completion panel follows it.
	"Z3L6.ending": {"title": "The water goes round", "lines": [
		["", "The Core hums again. One by one, the windows of the Laboratory light up."],
		["", "The Hush lifts from all three lands. In the village the mill wheel turns, and everyone wakes up."],
		["", "Pip rises into the sky as vapor, cools into a cloud, and comes back down as rain."],
		["", "Rain falls on the Melting Gardens. If you look closely, one of the drops is waving at you."]]},
	# ------------------------------------------------------------------ a save from before the story
	"summary": {"title": "The story so far", "lines": []},
}

## Two lines for a save made before the story was in the game, by how far it has come.
static func summary_lines(done: Array) -> Array:
	var count := 0
	for id: String in LEVELS:
		if done.has(id):
			count += 1
	var first := "The Core has stopped, the water has stopped with it, and a fog called the Hush has put the lands to sleep. You melted the first wall of ice, and a drop of water named Pip came out of it."
	var second := "A boy in a grey coat left a note at the mill: \"I will fix it. F.\" You are following his bootprints."
	if count < 2:
		second = "Grey bootprints lead from the Garden toward the Frozen Mill. Somebody came this way before you."
	if count >= 6:
		second = "The boy is Finn. He took the frost cartridge out of the Core because he thought its ice was broken. Now you are bringing water back to the Vale."
	if count >= 12:
		second = "The cartridge is in the Laboratory, and it is melting. Finn has gone ahead to save it, and you are on your way to help."
	return [["", first], ["", second]]

static func scene(id: String, data: Dictionary = {}) -> Dictionary:
	if id == "summary":
		return {"title": SCENES.summary.title, "lines": summary_lines(completed_levels(data))}
	return SCENES.get(id, {})

static func goal(level: String) -> String:
	return str(GOALS.get(level, ""))

## Levels finished in this save, by id.
static func completed_levels(data: Dictionary) -> Array:
	var done: Array = []
	var levels: Dictionary = data.get("completed", {})
	for i in ZONES.size():
		for level in range(1, 7):
			var value: Variant = levels.get("%s:%d" % [ZONES[i], level], false)
			if value is bool and value:
				done.append(LEVELS[i * 6 + level - 1])
	return done

static func record(extras: Dictionary) -> Dictionary:
	var value: Variant = extras.get(SAVE_KEY)
	if value is Dictionary and int(value.get("version", 0)) == VERSION and value.get("seen") is Dictionary:
		if not value.get("order") is Array:
			value["order"] = []
		return value
	return {"version": VERSION, "seen": {}, "order": []}

static func seen(data: Dictionary, id: String) -> bool:
	return bool(record(data.get("extras", {})).seen.get(id, false))

## Seen scenes in the order they first played, for the Field Log.
static func seen_ids(data: Dictionary) -> Array:
	return record(data.get("extras", {})).order.duplicate()

## Every line with {name} filled in.
static func lines_for(id: String, data: Dictionary, player_name: String) -> Array:
	var result: Array = []
	for line: Array in scene(id, data).get("lines", []):
		var copy := line.duplicate()
		copy[1] = str(copy[1]).replace("{name}", player_name if not player_name.is_empty() else "Explorer")
		result.append(copy)
	return result

## The level's Hook as one text for the completion card: each line as Name: "words".
static func hook_text(level: String, data: Dictionary, player_name: String) -> String:
	var parts: Array = []
	for line: Array in lines_for(level + ".hook", data, player_name):
		var who := str(NAMES.get(str(line[0]), ""))
		parts.append(("%s: \"%s\"" % [who, line[1]]) if not who.is_empty() else str(line[1]))
	return "\n".join(parts)
