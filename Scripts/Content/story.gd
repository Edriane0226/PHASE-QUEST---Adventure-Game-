extends RefCounted
## The story (ADV-08), from the approved docs/plans/pixel-art/adv-10/story.md. Content and the save record only: it
## grants nothing, unlocks nothing and adds no gate. Scripts/World/Runtime/story_director.gd decides when a scene
## plays; the lessons keep their own order and text.
##
## A scene is at most four lines. Each line is [speaker, words], [speaker, words, expression] or, to change Pip's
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
##   hook      on the completion card, over the hand-off to the next level (ADV-12)
## ADV-04 to ADV-06 add the scenes of each later level with that level; the ending goes in with Z3L6.
##
## The record lives in extras.story as {"version":1,"seen":{id:true},"order":[id...]}. A scene counts as seen when
## it opens, so a reload or a fall in the middle never plays it twice; the Field Log plays it again on request.
const SAVE_KEY := "story"
const VERSION := 1
const LEVELS := ["Z1L1","Z1L2","Z1L3","Z1L4","Z1L5","Z1L6","Z2L1","Z2L2","Z2L3","Z2L4","Z2L5","Z2L6","Z3L1","Z3L2","Z3L3","Z3L4","Z3L5","Z3L6"]
const ZONES := ["melting_and_freezing","vaporization_and_condensation","heat_and_particles"]

## Names on the completion card, where there is no portrait.
const NAMES := {"pip":"Pip","professor_z1":"Professor Scaldwell","professor_z2":"Professor Reed","professor_z3":"Professor Aster","finn":"Finn","miller":"The miller","ferryman":"The ferryman"}

const GOALS := {
	"Z1L1":"Stop the Hush before it reaches the camp","Z1L2":"Wake the mill and the people inside",
	"Z1L3":"Follow the grey coat to Stillwater","Z1L4":"Bring water back to the canal village",
	"Z1L5":"Find out what F. was building","Z1L6":"Reach the boat before the Hush does",
	"Z2L1":"Bring rain back to the Vale","Z2L2":"Find Pip","Z2L3":"Find Pip",
	"Z2L4":"Follow Finn to the stream","Z2L5":"Find Finn in the steamworks","Z2L6":"Build the engine with Finn",
	"Z3L1":"Get into the Laboratory","Z3L2":"Find what F. left in the cold","Z3L3":"Get through the light door",
	"Z3L4":"Reach the cartridge","Z3L5":"Learn what happened that night","Z3L6":"Restart the water circle",
}

const SCENES := {
	"prologue":{"title":"Phase Quest","lines":[
		["","The water of three lands moves in a circle. Snow melts into streams. The sun turns stream water into vapor, the vapor makes clouds, and the clouds fall as rain."],
		["","One night the Phaseworks Core stopped, and the circle stopped with it."],
		["","A silent fog settled over the lands. People call it the Hush. Inside it nothing moves, and people fall asleep."],
		["","Professor Scaldwell has sent for you. You carry the last working Phase Device. It can put heat into things, or take heat out."]]},
	# ------------------------------------------------------------------ Act 1, Z1L1 the Melting Garden
	"Z1L1.waypoint":{"title":"The Melting Garden","lines":[
		["professor_z1","That beacon hasn't shone in weeks. See? The fog backs away from it.","happy"]]},
	"Z1L1.start":{"title":"The Melting Garden","lines":[
		["professor_z1","{name}! You came. The fog took the east hill last night. My fence is next.","cold"],
		["professor_z1","Nothing moves in the Hush. Not water. Not people. They just... sleep.","cold"],
		["professor_z1","Three ice walls stand between us and the sanctuary. Let's start there.","explaining"]]},
	"Z1L1.solve":{"title":"A drop wakes up","lines":[
		["pip","Whoa. Whoa! I'm... moving? I'm moving!","happy","drop"],
		["pip","I was ice. For a really long time. Then you warmed me up.","neutral"],
		["pip","I'm Pip. I'm water. Same water as before, just runny now.","happy"]]},
	"Z1L1.clue":{"title":"Grey bootprints","lines":[
		["pip","Footprints. Grey boots, going toward the mill.","worried"],
		["pip","Somebody walked here after the ice came. Who walks into the Hush on purpose?","worried"]]},
	"Z1L1.hook":{"title":"The Melting Garden","lines":[
		["pip","There's more of me down there. Lots more. All frozen. Can we go?","neutral"]]},
	# ------------------------------------------------------------------ Act 1, Z1L2 the Frozen Mill
	"Z1L2.waypoint":{"title":"The Frozen Mill","lines":[
		["pip","The beacon's awake! I can feel the river under all that ice.","happy"]]},
	"Z1L2.start":{"title":"The Frozen Mill","lines":[
		["professor_z1","The miller is asleep in there. The fog's sitting right on top of the mill.","cold"],
		["pip","The wheel's frozen solid. If it turns, the water moves. If the water moves, the fog goes back. Right?","neutral"],
		["professor_z1","Right. Clever drop.","happy"]]},
	"Z1L2.clue":{"title":"A note on the door","lines":[
		["pip","A note, stuck to the wheelhouse door. It's only signed with one letter: F.","worried"]]},
	"Z1L2.solve":{"title":"The mill wakes","lines":[
		["miller","...Who's making all that noise? Oh. Oh! The wheel!","happy"],
		["pip","Same water. It just remembered how to move.","happy"]]},
	"Z1L2.hook":{"title":"The Frozen Mill","lines":[
		["miller","A boy in a grey coat came through at night. He left that note. Then he ran to Stillwater.","neutral"],
		["pip","\"Sorry. I'll fix it. F.\" Fix what?","worried"]]},
	# ------------------------------------------------------------------ Act 1, Z1L3 Stillwater Crossing
	"Z1L3.waypoint":{"title":"Stillwater Crossing","lines":[
		["pip","Water everywhere, and no way over.","neutral"]]},
	"Z1L3.start":{"title":"Stillwater Crossing","lines":[
		["professor_z1","The ferry's stuck fast on the far side. The crossing's open water now.","cold"],
		["pip","I am not freezing. I'm just saying.","worried"],
		["professor_z1","Then we'll need a bridge. Not a wooden one.","explaining"]]},
	"Z1L3.clue":{"title":"Bootprints that stop","lines":[
		["pip","The bootprints go right to the edge... and stop. He crossed on ice that isn't there anymore.","worried"]]},
	"Z1L3.solve":{"title":"An ice bridge","lines":[
		["pip","Cold. Very cold. Still me, though.","worried","ice"],
		["pip","...And runny again. See? Totally fine.","happy","drop"],
		["ferryman","Hm? Who froze my crossing?","happy"]]},
	"Z1L3.hook":{"title":"Stillwater Crossing","lines":[
		["pip","The prints go on, along the canal. Same boots.","neutral"]]},
	# ------------------------------------------------------------------ Act 1, Z1L4 Two-State Canal
	"Z1L4.waypoint":{"title":"The Two-State Canal","lines":[
		["pip","A canal with no water in it. That's just a ditch.","neutral"]]},
	"Z1L4.start":{"title":"The Two-State Canal","lines":[
		["professor_z1","The village has no running water, and no road to the island.","cold"],
		["pip","Two problems. One canal.","worried"],
		["professor_z1","Then we choose which water flows, and which stands.","explaining"]]},
	"Z1L4.clue":{"title":"Prints that split","lines":[
		["pip","The prints split. One set goes toward the workshop. And this... something heavy was dragged across.","worried"]]},
	"Z1L4.solve":{"title":"Water and a road","lines":[
		["carter","Mm? The wheel's going... and the road's back.","happy"],
		["carter","He had a cartridge on that sled. Glowing. Cold.","neutral"]]},
	"Z1L4.hook":{"title":"The Two-State Canal","lines":[
		["pip","The other prints went to the workshop. Same boots.","neutral"]]},
	# ------------------------------------------------------------------ Act 1, Z1L5 Snowbound Workshop
	"Z1L5.waypoint":{"title":"The Snowbound Workshop","lines":[
		["pip","A workshop with no smoke. Nobody's lit that stove in a long time.","neutral"]]},
	"Z1L5.start":{"title":"The Snowbound Workshop","lines":[
		["professor_z1","The workshop's tap is broken, and it won't close.","cold"],
		["pip","So change it.","happy"],
		["professor_z1","With the water running? Think first.","explaining"]]},
	"Z1L5.clue":{"title":"Finn's bench","lines":[
		["","A boat plan, and a page of notes crossed out: \"Ice is broken water. Take the cold out and it's fixed.\" Signed F."],
		["pip","Professor? You've gone quiet.","worried"]]},
	"Z1L5.solve":{"title":"Water and warmth","lines":[
		["professor_z1","That handwriting. No. Not him.","cold"],
		["pip","...He won't say any more.","worried"]]},
	"Z1L5.hook":{"title":"The Snowbound Workshop","lines":[
		["pip","The boat on that plan. Where is it now?","neutral"]]},
	# ------------------------------------------------------------------ Act 1, Z1L6 Frozen Dock (ADV-04, 6 December 2026)
	"Z1L6.waypoint":{"title":"The Frozen Dock","lines":[
		["pip","Smell that? Salt. The sea is close.","happy"]]},
	"Z1L6.start":{"title":"The Frozen Dock","lines":[
		["professor_z1","There's a boat in the dry dock by the harbour. It's the only way to the Vale.","explaining"],
		["pip","So we sail it out.","happy"],
		["professor_z1","Through a frozen harbour? Think first.","cold"]]},
	"Z1L6.clue":{"title":"Prints to the harbour","lines":[
		["","Grey bootprints in the snow, going toward the harbour."],
		["pip","Someone got here first.","worried"]]},
	"Z1L6.solve":{"title":"The hooded figure","lines":[
		["","The boat floats. The figure on the quay pulls back his hood. It is Finn. He holds an iron clamp, with no cartridge in it."],
		["pip","What's that in his hand?","worried"],
		["finn","Answer my three questions. Then you can come.","neutral"]]},
	"Z1L6.hook":{"title":"The Frozen Dock","lines":[
		["finn","I took the cartridge out of the Core. I thought I could fix ice. Don't follow me.","neutral"]]},
	# ------------------------------------------------------------------ Act 2, Z2L1 Sunlit Landing (ADV-05, 7 December 2026)
	"Z2L1.waypoint":{"title":"The Sunlit Landing","lines":[
		["pip","It's so bright! Last one in the water is a snowball!","happy"]]},
	"Z2L1.start":{"title":"The Sunlit Landing","lines":[
		["professor_z2","Pools vanish here by noon, and the rain hasn't come for weeks.","concerned"],
		["pip","Where does the water go?","neutral"],
		["professor_z2","That's the question. The keeper could tell us, but she's asleep, and only the landing's whistle wakes her.","explaining"]]},
	"Z2L1.clue":{"title":"Finn's boat","lines":[
		["","Finn's boat, pulled up on the shore and empty. Bootprints lead away, up toward the Orchard trail."],
		["professor_z2","He came ashore here. He can't be far ahead.","concerned"]]},
	# Set piece 3: in the sun Pip gets lighter, shimmers, and is gone mid-sentence. Pip stays away until Z2L3's Solve.
	"Z2L1.vanish":{"title":"Pip?","lines":[
		["pip","Hey, I feel all floaty, like I could just—","happy","vapour"],
		["","Silence. Where Pip was, there is only shimmering air."],
		["professor_z2","Pip? Gone where?","concerned"]]},
	"Z2L1.solve":{"title":"The keeper wakes","lines":[
		["","The whistle screams. The keeper steps out of her hut, blinking: \"Who's blowing my whistle? Oh! Visitors, at last.\""],
		["professor_z2","Two ways water leaves. The sun takes it slowly, from the top. Boiling takes it fast, all through.","explaining"]]},
	"Z2L1.hook":{"title":"The Sunlit Landing","lines":[
		["","Silence where Pip was."],
		["","Find Pip."]]},
	# ------------------------------------------------------------------ Act 2, Z2L2 Drying Orchard (ADV-05, 7 December 2026)
	"Z2L2.waypoint":{"title":"The Drying Orchard","lines":[
		["professor_z2","Quiet without your friend, isn't it? Let's keep moving.","concerned"]]},
	"Z2L2.start":{"title":"The Drying Orchard","lines":[
		["professor_z2","The harvest gate is stuck. The windmill turns, but its belt is soaked through, and a wet belt slips.","explaining"]]},
	"Z2L2.clue":{"title":"A scorched belt","lines":[
		["","Finn's work. He tried to dry the spare belt on a fire, and burned it."],
		["","A note on the stake, in Finn's hand: \"Faster is better?\""]]},
	"Z2L2.solve":{"title":"The gate opens","lines":[
		["","The belt grips. The windmill winds its rope, and the harvest gate swings open."],
		["professor_z2","Sun warms the water so it can leave. Wind carries it away so more can follow. Two helpers, and no fire.","explaining"]]},
	"Z2L2.hook":{"title":"The Drying Orchard","lines":[
		["professor_z2","Your friend's not lost. Water that leaves is still somewhere. Look where it's cold.","concerned"]]},
	# ------------------------------------------------------------------ Act 2, Z2L3 Dewglass Greenhouse (ADV-05, 7 December 2026)
	"Z2L3.waypoint":{"title":"The Dewglass Greenhouse","lines":[
		["professor_z2","The greenhouse. Warm and damp in there, and still my plants are thirsty.","concerned"]]},
	"Z2L3.start":{"title":"The Dewglass Greenhouse","lines":[
		["professor_z2","My plants sit in warm, damp air all day, and not one drop ever falls on them.","concerned"],
		["professor_z2","The water is in there. We just can't see it.","explaining"]]},
	# The clue shows in the mist on the cooled window, so it plays when the mist first forms.
	"Z2L3.clue":{"title":"A handprint","lines":[
		["","In the mist on the cold glass, a handprint shows: someone pressed a hand on this window."],
		["professor_z2","Finn. He was here, looking for the same thing we are.","concerned"]]},
	# Set piece 4: the drops on the cold glass run together, and the biggest one blinks. Pip is back.
	"Z2L3.solve":{"title":"Pip!","lines":[
		["","The drops on the cold glass run together. The biggest one blinks."],
		["pip","...Hi. It's me. I was everywhere. It was weird.","worried","dew"],
		["pip","Don't do that again.","happy","drop"],
		["professor_z2","Water that leaves the air comes back on cold things. Welcome back, Pip.","happy"]]},
	"Z2L3.hook":{"title":"The Dewglass Greenhouse","lines":[
		["pip","I saw him. Finn. From up in the air. He's going to the stream.","neutral"]]},
	# ------------------------------------------------------------------ Act 2, Z2L4 Returning Stream (ADV-05, 7 December 2026)
	"Z2L4.waypoint":{"title":"The Returning Stream","lines":[
		["professor_z2","This stream fed the whole valley once. Listen: not a sound from it.","concerned"]]},
	"Z2L4.start":{"title":"The Returning Stream","lines":[
		["professor_z2","The stream used to run all summer. Now it stops up there, and the valley's dry.","concerned"],
		["pip","There's someone on that dam.","worried"]]},
	# Finn's note is nailed to his dam; it plays when the explorer comes near the dam.
	"Z2L4.clue":{"title":"A note on the dam","lines":[
		["","A note is nailed to the planks, in Finn's hand: \"To keep the water from leaving.\""],
		["pip","He's keeping it. But it was never going to leave for good.","neutral"]]},
	# Finn says nothing, all level. At the solve he opens his dam himself.
	"Z2L4.solve":{"title":"The stream comes back","lines":[
		["","Fresh water runs from the still's trough, and the stream comes back down its bed."],
		["","The hooded figure on the dam watches it run. Then he lifts out the middle boards, and the water he kept goes after it."]]},
	"Z2L4.hook":{"title":"The Returning Stream","lines":[
		["","Finn walks away east, toward the Steamworks, without a word."]]},
	# ------------------------------------------------------------------ Act 2, Z2L5 Steamworks Garden (ADV-05, 7 December 2026)
	"Z2L5.waypoint":{"title":"The Steamworks Garden","lines":[
		["professor_z2","The old steamworks. Engines were built here once, before the Hush.","neutral"]]},
	"Z2L5.start":{"title":"The Steamworks Garden","lines":[
		["professor_z2","This old lift is the only way up to the gantry. Someone's trying to run it.","concerned"],
		["pip","It's Finn. He's got no water in it.","worried"]]},
	# Finn's coat hangs on a hook on a post at the yard's edge; it plays when the explorer comes near it.
	"Z2L5.clue":{"title":"A coat on a hook","lines":[
		["","Finn's coat hangs on a hook, damp with steam that never came."],
		["pip","He's been here all night.","neutral"]]},
	# Finn speaks from below, at the firebox, looking up at the explorer on the gantry with the engine plan.
	"Z2L5.solve":{"title":"The engine plan","lines":[
		["","The engine plan lies on the desk at the top of the lift. Below, Finn looks up from the firebox."],
		["finn","You're doing what I should have done.","neutral"]]},
	"Z2L5.hook":{"title":"The Steamworks Garden","lines":[
		["finn","Help me build the engine. Then I'll tell you everything.","neutral"]]},
	# ------------------------------------------------------------------ Act 2, Z2L6 Skybridge Engine (ADV-05, 8 December 2026)
	"Z2L6.waypoint":{"title":"The Skybridge Engine","lines":[
		["professor_z2","The Skybridge Engine. Finn's plan says it makes rain.","neutral"]]},
	"Z2L6.start":{"title":"The Skybridge Engine","lines":[
		["finn","I built it from the plan. It won't rain.","neutral"],
		["pip","Rain! I've never been rain.","happy"]]},
	# The engine plan, pinned on a board beside the tower (rain_layout.gd PLACES.board); it plays when the explorer comes near it.
	"Z2L6.clue":{"title":"The engine plan","lines":[
		["","At the bottom of the plan, a slot is drawn for a frost cartridge. It is empty."],
		["pip","A frost cartridge? Like the one missing from the Core?","worried"]]},
	# Set piece 5: the cloud darkens over the tower and the first rain falls across the Vale; the dry pools fill.
	"Z2L6.solve":{"title":"The first rain","lines":[
		["","The cloud over the tower darkens. Then rain falls across the Vale, and the dry pools fill."],
		["finn","It's raining. I made it rain.","neutral"],
		["pip","We made it rain.","happy"]]},
	"Z2L6.hook":{"title":"The Skybridge Engine","lines":[
		["finn","The cartridge is in the Laboratory. I hid it in the cold store. But it's been melting: the ice in it is turning back into water.","neutral"],
		["","Far to the east, the Laboratory's lights go dark."]]},
	# ------------------------------------------------------------------ Act 3, Z3L1 The Particle Lab (ADV-06; rewritten for ADV-14, 20 December 2026)
	# Aster is only a voice on the lab speakers until the doorway is clear. At the start Pip goes ahead to the lab door
	# and freezes into the ice there (the ice_block sheet draws Pip in it; story_director.gd hides Pip until the Solve).
	"Z3L1.waypoint":{"title":"The Particle Lab","lines":[
		["professor_z3","Is someone there? The doors. The ice. Please, not a drop on the floor.","concerned"]]},
	"Z3L1.start":{"title":"The Particle Lab","lines":[
		["professor_z3","Ice in the lab door! If it melts, the water runs down onto the instruments below. All of them!","concerned"],
		["pip","Ice? I'll go and look!","happy"],
		["","Pip zooms off up the slope toward the lab door."]]},
	# Aster's log, open on a lectern by the worktop below the slope (airlock_layout.gd PLACES.log).
	"Z3L1.clue":{"title":"Aster's log","lines":[
		["","Aster's log lies open. The last line, in a hurried hand: \"F. came in at night. Left something in the cold store.\""]]},
	# After the third board: the block has melted into the tray and the drain, and Pip, frozen in it, is free at the door.
	"Z3L1.solve":{"title":"Not one drop","lines":[
		["","The last of the ice melts. The water runs down the drain, all but one drop."],
		["pip","First I was shivering in one spot. Then I was shivering faster.","happy"],
		["pip","Then I slipped loose, and whoosh! I nearly went down the drain!","happy"]]},
	"Z3L1.hook":{"title":"The Particle Lab","lines":[
		["professor_z3","Not one drop on the floor. Come in. Mind the step.","happy"]]},
	# ------------------------------------------------------------------ Act 3, Z3L2 The Heat Ledger (ADV-06; rewritten for ADV-14, 20 December 2026)
	# Aster in person, by the bench (sorting_layout.gd PLACES.aster).
	"Z3L2.waypoint":{"title":"The Heat Ledger","lines":[
		["professor_z3","My sample cards! The night the Core stopped, every one of them was mixed up.","concerned"]]},
	"Z3L2.start":{"title":"The Heat Ledger","lines":[
		["professor_z3","Each card shows water changing. My ledger keeps them on two shelves: heat in, and heat out.","explaining"],
		["pip","Water changing? That's me! I'm on all of them!","happy"],
		["professor_z3","Then help me sort them. Without the ledger I can't work out what the Core needs.","concerned"]]},
	# The old paper label on the lid of the sample box at the bench's left end (the sample_box sheet draws it).
	"Z3L2.clue":{"title":"An old label","lines":[
		["","On a sample box's lid, an old paper label in faded handwriting: \"Cold store. Keep shut. Scaldwell.\""],
		["pip","That writing looks old. Really old.","worried"]]},
	"Z3L2.solve":{"title":"Both lamps","lines":[
		["","Both shelf lamps light, and the room's own lights come on, bay by bay."],
		["pip","Heat in, and I speed up. Heat out, and I slow down!","happy"],
		["professor_z3","That is the whole ledger, in one drop. Thank you.","happy"]]},
	"Z3L2.hook":{"title":"The Heat Ledger","lines":[
		["pip","Why is the old man's writing here?","worried"]]},
	# ------------------------------------------------------------------ Act 3, Z3L3 The Diagram Door (ADV-06; rewritten for ADV-14, 21 December 2026)
	# Aster in front of the light door (diagram_layout.gd PLACES.aster). Finn's diagrams lead from the beacon to it.
	"Z3L3.waypoint":{"title":"The Diagram Door","lines":[
		["professor_z3","My light door is shut! It only reads light, and the light has lost its way.","concerned"]]},
	"Z3L3.start":{"title":"The Diagram Door","lines":[
		["professor_z3","The light must go all the way round the diagram: ice, water, vapor and back to ice.","explaining"],
		["pip","All the way round? I do that all the time!","happy"],
		["professor_z3","Then help me show the light. Each change needs its own gate.","neutral"]]},
	# Finn's three crossed-out diagrams, pinned on the wall left of the door (the finn_diagram sheet draws them). The
	# "broken water" is Finn's wrong idea that freezing breaks water; the last levels put it right.
	"Z3L3.clue":{"title":"Finn's diagrams","lines":[
		["","Three diagrams are pinned to the wall, all crossed out. On one, an arrow goes from \"ice\" to \"broken water\". Signed F."],
		["pip","Broken water? I'm not broken. Am I?","worried"]]},
	"Z3L3.solve":{"title":"All the way round","lines":[
		["","The light goes all the way round the diagram, and the door hums."],
		["pip","Solid, liquid, gas and back! And I'm still me!","happy"],
		["professor_z3","Where you start, how you change, and where you end. That is a diagram.","happy"]]},
	"Z3L3.hook":{"title":"The Diagram Door","lines":[
		["professor_z3","The cartridge is past the circuit. Its ice has almost all melted.","concerned"]]},
	# ------------------------------------------------------------------ Act 3, Z3L4 The Reversible Circuit (ADV-06; rewritten for ADV-14, 21 December 2026)
	# Aster outside door A (circuit_layout.gd PLACES.aster); Finn inside the glass gallery at door B. Finn's three notes
	# lead down from C0 to it. Each door opens when its window holds ice; the jar of ice is outside door A.
	"Z3L4.waypoint":{"title":"The Reversible Circuit","lines":[
		["professor_z3","Two doors, and one jar of ice. That's all the cold store had left.","concerned"]]},
	"Z3L4.start":{"title":"The Reversible Circuit","lines":[
		["finn","Each door opens when its window holds ice. Mine never did.","worried"],
		["pip","Finn!","happy"],
		["professor_z3","One jar of ice. Lay a pipe, and think where heat must go in and where it must come out.","explaining"]]},
	# The clue is Finn himself, stuck at the second door: it plays when the explorer comes near the gallery.
	"Z3L4.clue":{"title":"Finn, at the second door","lines":[
		["","Finn stands at door B, behind the glass. Window B is clear. The pipe from the jar runs past window A to it."],
		["finn","I melted the ice to move it. It just ran away down the drain.","worried"]]},
	# Set piece: window B holds ice, door B slides open after the question is answered.
	"Z3L4.solve":{"title":"The same water, round and back","lines":[
		["","Window B holds ice. Light shines through it, and door B slides open."],
		["finn","It was never broken. It just changed, and changed back.","happy"],
		["pip","Ice, water, vapor, water, ice. Same me!","happy"]]},
	"Z3L4.hook":{"title":"The Reversible Circuit","lines":[
		["finn","My log's in the observatory. You should read what I wrote that night.","worried"]]},
	# ------------------------------------------------------------------ Act 3, Z3L5 The Four-Change Observatory (ADV-06; rewritten for ADV-14, 21 December 2026)
	# Finn's observatory on the knoll (dome_layout.gd). Finn at his desk; Aster on the knoll's front. Finn's torn log pages
	# lead from C0 to it (observatory_world.gd PAGES). Scaldwell speaks only on the radio, voice only (set piece 7).
	"Z3L5.waypoint":{"title":"The Four-Change Observatory","lines":[
		["professor_z3","Finn's observatory is on the hill. He kept his log up there.","explaining"]]},
	"Z3L5.start":{"title":"The Four-Change Observatory","lines":[
		["finn","This is where I was that night.","concerned"],
		["pip","It's freezing up here.","worried"],
		["professor_z3","The dome is snowed shut, and the mirror is fogged. Each needs the right change.","explaining"]]},
	# The clue is the last page of Finn's log, written on the fogged mirror: it plays once the level's "log_read" is saved
	# (the mirror cleared on the wipe and reveal screen).
	"Z3L5.clue":{"title":"Finn's log","lines":[
		["","Under the fog, the last page of Finn's log is pinned to the mirror. It is in older handwriting, years old: \"Ice is broken water.\""],
		["pip","That's the old man's writing!","worried"],
		["finn","He taught me that. I believed him.","concerned"]]},
	# Set piece 7: the slit open on the night sky, the telescope risen to it. The telescope's view: stars, and far away,
	# low down, the dim light of the Core. The radio on Finn's desk crackles.
	"Z3L5.solve":{"title":"The night sky","lines":[
		["","Through the telescope: stars, and far away, low down, the dim light of the Core. The radio on Finn's desk crackles."],
		["professor_z1","Finn? I taught you wrong. I've been too ashamed to say it.","cold"],
		["finn","Then we both fix it. Together.","happy"]]},
	"Z3L5.hook":{"title":"The Four-Change Observatory","lines":[
		["finn","The cartridge needs to be ice again. Come on, to the Core.","happy"]]},
	# ------------------------------------------------------------------ Act 3, Z3L6 Phaseworks Core (ADV-06, 11 December 2026)
	# The Core on the dais at the top of the Laboratory (core_layout.gd). Finn by the cartridge; Aster on the dais's
	# front. The cable leads to it from C0. There is no clue. The Solve is the ending: it plays after set piece 8 (the tour
	# across the three lands, phaseworks_core_world.gd), and Pip turns to rain on the last line Pip speaks (story.md: rain over the Gardens)
	# (story_director.gd: Pip does not follow after it). There is no Hook: the completion panel is the ending.
	"Z3L6.waypoint":{"title":"The Phaseworks Core","lines":[
		["professor_z3","The Core is at the top of the Laboratory. Follow its cable.","explaining"]]},
	"Z3L6.start":{"title":"The Phaseworks Core","lines":[
		["finn","It's only water now. I broke it.","concerned"],
		["pip","It doesn't look broken. It looks... warm.","worried"],
		["professor_z3","What must happen to the heat, for water to become ice again?","explaining"]]},
	"Z3L6.solve":{"title":"The circle","lines":[
		["finn","It was never broken. It was only cold. I'm sorry it took me so long.","happy"],
		["pip","I have to go with the water now. I'm not leaving. I'm just moving.","happy"],
		["pip","Look up sometimes.","happy","rain"],
		["professor_z1","Listen.","neutral"]]},
	# ------------------------------------------------------------------ a save from before the story
	"summary":{"title":"The story so far","lines":[]},
}

## Two lines for a save made before the story was in the game, by how far it has come.
static func summary_lines(done: Array) -> Array:
	var count := 0
	for id: String in LEVELS:
		if done.has(id): count += 1
	var first := "The Hush has stopped the water and put the lands to sleep. You melted the first ice wall, and a drop of meltwater woke up: Pip."
	var second := "Grey bootprints and a note signed \"F.\" lead on toward Stillwater."
	if count < 2: second = "Grey bootprints lead on from the Garden toward the Frozen Mill. Someone came this way before you."
	if count >= 6: second = "A boy in a grey coat, Finn, took the frost cartridge from the Core. You are following him."
	if count >= 12: second = "Finn hid the frost cartridge in the Laboratory, in the cold. The circle is still stopped."
	return [["",first],["",second]]

static func scene(id: String, data: Dictionary = {}) -> Dictionary:
	if id == "summary":
		return {"title":SCENES.summary.title,"lines":summary_lines(completed_levels(data))}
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
			if value is bool and value: done.append(LEVELS[i * 6 + level - 1])
	return done

static func record(extras: Dictionary) -> Dictionary:
	var value: Variant = extras.get(SAVE_KEY)
	if value is Dictionary and int(value.get("version", 0)) == VERSION and value.get("seen") is Dictionary:
		if not value.get("order") is Array: value["order"] = []
		return value
	return {"version":VERSION,"seen":{},"order":[]}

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
