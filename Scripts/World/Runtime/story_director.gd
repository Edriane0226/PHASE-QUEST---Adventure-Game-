class_name StoryDirector
extends Node
## The story in the world: decides when each scene of Scripts/Content/Campaign/story.gd plays, and keeps Pip, the sleepers and
## the clues. It only shows and records; world_input.gd opens the scenes (one at a time, never over a lesson,
## explanation, demonstration, toast, arrival title, fog lifting or panel) and the save keeps what was seen. Nothing
## here grants progress, collides, carries or blocks.

const STORY := preload("res://Scripts/Content/Campaign/story.gd")
const SHEET := preload("res://Scripts/World/Art/prop_sheet.gd")
const ANCHOR := preload("res://Scripts/World/Runtime/grounded_visual.gd")
const TRAIL := preload("res://Scripts/World/Runtime/track_trail.gd")

## Each sleeper's own pixel sheet: cold_<facing> asleep, warm_<facing> awake at their job.
const RESIDENT := "res://assets/pixel_v1/cast/%s_frames.tres"
const PIP_SHEET := "res://assets/pixel_v1/cast/pip"
const ART := "res://assets/pixel_v1/story/"

## Where each level's clue lies and how near the explorer must come. "art" is the sheet drawn there.
const CLUES := {
	"Z1L1": {"at": Vector2(3300, 2018), "reach": 72.0, "art": "tracks", "after": "Z1L1.solve"},
	"Z1L2": {"at": Vector2(5030, 2398), "reach": 110.0, "art": "note", "after": "Z1L2.start"},
	"Z1L3": {"at": Vector2(7612, 3032), "reach": 60.0, "art": "tracks", "after": "Z1L3.start"},
	"Z1L4": {"at": Vector2(6930, 4180), "reach": 64.0, "art": "tracks", "after": "Z1L4.start"},
	# Finn's notes lie on his bench, inside the workshop.
	"Z1L5": {"at": Vector2(4190, 5035), "reach": 40.0, "art": "note", "after": "Z1L5.start"},
	# Grey bootprints on the walk from the beacon to the harbor.
	"Z1L6": {"at": Vector2(7480, 6080), "reach": 64.0, "art": "tracks", "after": "Z1L6.start"},
	# Finn's boat, pulled up on the Sunlit Landing's shore; his bootprints lead off past it.
	"Z2L1": {"at": Vector2(8352, 6136), "reach": 64.0, "art": "tracks", "after": "Z2L1.start"},
	# Finn's scorched belt on a burnt-out fire by the Drying Orchard's trough; his bootprints by it.
	"Z2L2": {"at": Vector2(9972, 4872), "reach": 64.0, "art": "tracks", "after": "Z2L2.start"},
	# Finn's handprint shows in the mist on the Dewglass Greenhouse's cooled window. The window draws it, so there is
	# no art here; it plays once the level's "misted" is saved, wherever the explorer stands.
	"Z2L3": {"at": Vector2(11450, 6175), "reach": INF, "art": "", "after": "Z2L3.start", "flag": "misted"},
	# Finn's note, nailed to the planks of his dam on the Returning Stream. The dam's sheet draws it, so there is no
	# art here; it plays when the explorer comes near it on either bank (the west bank's edge is about 110 from it).
	"Z2L4": {"at": Vector2(10474, 7704), "reach": 140.0, "art": "", "after": "Z2L4.start"},
	# Finn's coat on its hook at the steam yard's edge (steam_layout.gd PLACES.coat). The coat_hook sheet draws it, so
	# there is no art here; it plays when the explorer comes near it.
	"Z2L5": {"at": Vector2(12896, 7270), "reach": 60.0, "art": "", "after": "Z2L5.start"},
	# The engine plan on its board beside the rain tower (rain_layout.gd PLACES.board). The board's sheet draws it, so
	# there is no art here; it plays when the explorer comes near it.
	"Z2L6": {"at": Vector2(13578, 5334), "reach": 60.0, "art": "", "after": "Z2L6.start"},
	# Aster's log, open on a lectern below the lab's slope (airlock_layout.gd PLACES.log). The aster_log
	# sheet draws it, so there is no art here; it plays when the explorer comes near it.
	"Z3L1": {"at": Vector2(14532, 3905), "reach": 60.0, "art": "", "after": "Z3L1.start"},
	# The old label on the lid of the sample box at the bench's left end (Z3L2, sorting_layout.gd PLACES.box). The
	# sort_bench sheet draws it, so there is no art here; it plays when the explorer comes near it.
	"Z3L2": {"at": Vector2(15766, 2293), "reach": 60.0, "art": "", "after": "Z3L2.start"},
	# Finn's crossed-out diagrams, pinned on the wall left of the light door (Z3L3, diagram_layout.gd PLACES.diagrams).
	# The finn_papers sheet draws them, so there is no art here; it plays when the explorer comes near them.
	"Z3L3": {"at": Vector2(18003, 3733), "reach": 60.0, "art": "", "after": "Z3L3.start"},
	# Finn himself, trapped in the glass gallery at door B (Z3L4, circuit_layout.gd PLACES.finn). The gallery's
	# works draw him, so there is no art here; it plays when the explorer comes near the gallery.
	"Z3L4": {"at": Vector2(18234, 5764), "reach": 220.0, "art": "", "after": "Z3L4.start"},
	# Finn's log, its last page in Scaldwell's hand, found on the fogged mirror (Z3L5, dome_layout.gd PLACES.mirror).
	# There is no art here; it plays once the level's "log_read" is saved (the mirror cleared on the wipe and reveal screen).
	"Z3L5": {"at": Vector2(16540, 7010), "reach": INF, "art": "", "after": "Z3L5.start", "flag": "log_read"},
}

## Finn's tracks (track_trail.gd): each path runs the way he walked. They light up while one of the "scenes" is open,
## the ones that speak of them. "sled": the two deep lines of his sled run beside the prints.
const TRAILS := [
	# From the Professor's camp, past the first barrier and out toward the mill.
	{"level": "Z1L1", "path": [Vector2(3226, 2018), Vector2(3372, 2018), Vector2(3412, 2036), Vector2(3420, 2110), Vector2(3500, 2134), Vector2(3620, 2134)], "scenes": ["Z1L1.clue", "Z1L1.hook"]},
	# Straight down to the water, where they stop.
	{"level": "Z1L3", "path": [Vector2(7566, 2846), Vector2(7596, 2930), Vector2(7612, 3040)], "sled": true, "scenes": ["Z1L3.clue"]},
	# Past the back of the carter's hut to the walkway over the plug, then on across the island toward the workshop.
	{"level": "Z1L4", "path": [Vector2(6700, 4052), Vector2(6850, 4080), Vector2(6930, 4130), Vector2(6990, 4146), Vector2(7056, 4170)], "sled": true, "scenes": ["Z1L4.clue"]},
	{"level": "Z1L4", "path": [Vector2(7130, 4366), Vector2(7050, 4392), Vector2(6970, 4414), Vector2(6884, 4418)], "sled": true, "scenes": ["Z1L4.solve", "Z1L4.hook"]},
	# Along the path to the harbor.
	{"level": "Z1L6", "path": [Vector2(7300, 6030), Vector2(7480, 6086), Vector2(7600, 6126), Vector2(7720, 6180)], "scenes": ["Z1L6.clue"]},
	# From the boat to the foot of the ramp, on the way to the orchard.
	{"level": "Z2L1", "path": [Vector2(8344, 6148), Vector2(8396, 6094), Vector2(8420, 6020), Vector2(8480, 5960), Vector2(8580, 5930), Vector2(8676, 5932)], "ground": "earth", "scenes": ["Z2L1.clue"]},
	# Away from the burnt-out fire.
	{"level": "Z2L2", "path": [Vector2(9972, 4872), Vector2(10060, 4896), Vector2(10190, 4940)], "ground": "earth", "scenes": ["Z2L2.clue"]},
]

## Sleepers in the Hush. They wake when the level's Solve scene plays (or the level is already done).
const SLEEPERS := {
	"Z1L2": [{"id": "miller", "at": Vector2(4990, 2338), "facing": "south_east"}],
	"Z1L3": [{"id": "ferryman", "at": Vector2(7690, 3410), "facing": "south_west"}],
	"Z1L4": [{"id": "carter", "at": Vector2(7000, 4460), "facing": "north_east"}],
	# The keeper of the Sunlit Landing, at her hut door on the stage, raised 60 (landing_layout.gd).
	"Z2L1": [{"id": "keeper", "at": Vector2(8812, 5914), "facing": "south_west", "height": 60.0}],
}

## Levels where Pip is away (story.md Act 2: gone from Z2L1's Solve until Z2L3's). Once Z2L3's Solve has played (or
## Z2L3 is done) Pip is back everywhere, these levels too. In Z2L1 Pip goes when the vanish
## scene plays (set piece 3), or is gone already once the level is done.
const PIP_AWAY := ["Z2L2", "Z2L3"]

## Where Pip plays in Z2L1 until the vanish: in the sunny basin (landing_layout.gd), once the waypoint scene has played.
const PIP_BASIN := Vector2(8520, 6086)
const PIP_SPEED := 150.0

## In front of the Z3L1 airlock's open door, beside the explorer (airlock_layout.gd STANDS.door).
const LAB_DOOR := Vector2(14475, 3332)
const PIP_NEAR := 20.0

var input: Node
var world: Node
var profile: Node
var queue: Array[String] = []
var pip: Node2D
var pip_art: Node2D
var pip_form := "drop"
var talking := false
var _pip_clip := ""
var _sleepers: Dictionary = {}
var _clues: Dictionary = {}

## The laid trails, by their place in TRAILS.
var _trails: Dictionary = {}

## The scene on screen now, or "".
var _scene := ""
var _started := false

## True while Z2L1's vanish scene is open: Pip is still there for it, shimmering away.
var _vanishing := false

## True while Z2L3's Solve is open: Pip is back for it.
var _reunion := false

## True while Z3L1's Solve is open: Pip has melted out of the ice and stands at the door.
var _thawed := false

## True while Z3L6's Solve (the ending) is open: Pip is still there for it, and rises as vapour on its last line.
var _leaving := false

## A tiny sheet player: one clip, looped or once, drawn with the sheet's pivot at the node.
class Clip extends Node2D:
	var sheet: RefCounted
	var clip := ""
	var loop := true
	var time := 0.0
	var done := false
	## The frame on screen, or -1 (cover_fade.gd reads it as it does for other pixel sheet actors).
	var frame := -1
	func play(name: String, loops := true) -> void:
		if clip == name and loops == loop and not done:
			return
		clip = name
		loop = loops
		time = 0.0
		done = false
		queue_redraw()
	func _process(delta: float) -> void:
		if sheet == null or clip.is_empty() or done:
			return
		time += delta
		var piece: Dictionary = sheet.clips.get(clip, {})
		if not loop and time >= float(piece.get("length", 0.0)):
			done = true
		queue_redraw()
	func _draw() -> void:
		frame = -1
		if sheet == null or done and not loop:
			return
		var piece: Dictionary = sheet.clips.get(clip, {})
		if piece.is_empty():
			return
		frame = int(SHEET.frame_at(piece, time, loop).x)
		draw_texture_rect_region(sheet.texture, Rect2(-sheet.pivot, sheet.cell), sheet.rects[frame])

## Connects this object to the parts of the game it works with. Call it once, before use.
func bind(owner_input: Node, host: Node, store: Node) -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	input = owner_input
	world = host
	profile = store
	profile.restored.connect(_restored)
	_listen()
	_build_world.call_deferred()

## The beacons are made after input binds, on entry; listen as soon as they exist.
func _listen() -> void:
	var service: Object = world.get("waypoints") if is_instance_valid(world) else null
	if service != null and service.has_signal("awoken") and not service.awoken.is_connected(_awoken):
		service.awoken.connect(_awoken)

## Scenes play in a window, like the demonstrations, so headless route checks keep their timing. A check that tests
## the story sets the world meta "force_story".
func enabled() -> bool:
	if not is_instance_valid(world) or world.get("demonstration_mode") == true \
			or world.get("development_preview") == true:
		return false
	return DisplayServer.get_name() != "headless" or world.get_meta("force_story", false)

func data() -> Dictionary:
	return profile.data

func seen(id: String) -> bool:
	return STORY.seen(profile.data, id)

## Whether a level is complete.
func done(level: String) -> bool:
	var i := STORY.LEVELS.find(level)
	return i >= 0 and profile.is_level_complete(STORY.ZONES[i / 6], i % 6 + 1)

## Puts a scene in the queue. False when it was seen or is waiting already.
func request(id: String) -> bool:
	if not enabled() or seen(id) or queue.has(id) or STORY.scene(id, profile.data).get("lines", []).is_empty():
		return false
	queue.append(id)
	return true

## The next scene to open, or "".
func next_scene() -> String:
	return queue[0] if not queue.is_empty() else ""

## Takes the next waiting scene, or "".
func pop() -> String:
	return queue.pop_front() if not queue.is_empty() else ""

## Records a scene as seen when it opens. Not saved: it still plays and may play once more later.
func mark_seen(id: String) -> void:
	var extras: Dictionary = profile.data.extras
	var previous: Variant = extras.get(STORY.SAVE_KEY)
	var record: Dictionary = STORY.record(extras).duplicate(true)
	if record.seen.get(id, false):
		return
	record.seen[id] = true
	record.order.append(id)
	extras[STORY.SAVE_KEY] = record
	if not profile.save_profile():
		if previous == null:
			extras.erase(STORY.SAVE_KEY)
		else:
			extras[STORY.SAVE_KEY] = previous

## A lesson waits while a scene is queued, and until the level's Start has played.
func holds_lessons() -> bool:
	if not enabled():
		return false
	if not queue.is_empty():
		return true
	var level := str(world.get("active_subregion_id"))
	return _start_due(level)

## The completion card waits for the level's Solve scene and anything queued.
func holds_card(level: String) -> bool:
	return enabled() \
			and (not queue.is_empty() or (_solved(level) and not seen(level + ".solve") and STORY.SCENES.has(level + ".solve")))

func _start_due(level: String) -> bool:
	return STORY.SCENES.has(level + ".start") and not seen(level + ".start") and not done(level) and _awake(level)

func _awake(level: String) -> bool:
	return not world.has_method("waypoint_ready") or world.waypoints == null or world.waypoints.is_awake(level)

## A new game gets the prologue. A save from before the story gets the two-line summary instead, and the scenes of
## the levels it has finished count as seen, so they are not played out of order.
func _begin() -> void:
	if _started or not enabled():
		return
	# Nothing is written while the world is still being entered: Continue checks that the save has not changed since
	# the title read it. _process tries again every frame.
	if world.get("restoration_pending") == true or world.get("entry_authorized") == false:
		return
	_started = true
	if profile.data.extras.has(STORY.SAVE_KEY):
		return
	var finished: Array = STORY.completed_levels(profile.data)
	if finished.is_empty():
		request("prologue")
		return
	var extras: Dictionary = profile.data.extras
	var record: Dictionary = STORY.record(extras).duplicate(true)
	for id: String in ["prologue"] + finished.map(
		func(l): return [l + ".waypoint", l + ".start", l + ".clue", l + ".solve", l + ".hook"]
	).reduce(func(a, b): return a + b, []):
		if STORY.SCENES.has(id) and not record.seen.has(id):
			record.seen[id] = true
			record.order.append(id)
	extras[STORY.SAVE_KEY] = record
	profile.save_profile()
	request("summary")

func _awoken(level: String) -> void:
	request(level + ".waypoint")
	if _start_due(level):
		request(level + ".start")

## Each level's change of state, read from its provider. Story never writes to it.
func _solved(level: String) -> bool:
	if done(level):
		return true
	var chunk: Node = world.chunks.get(level + ".shell") if world.get("chunks") is Dictionary else null
	var provider: Node = chunk.runtime_provider if chunk != null else null
	if provider == null or not provider.get("_state") is Dictionary or provider._state.is_empty():
		return false
	var legacy: Dictionary = provider._state.get("legacy", {})
	match level:
		"Z1L1":
			return legacy.get("melted", [0])[0] >= 1
		"Z1L2":
			return bool(legacy.get("sluice_open", false))
		"Z1L3":
			return str(provider._state.get("components", {}).get("dam/pool", {}).get("phase", "")) == "frozen"
		"Z1L4":
			return bool(provider._state.get("solved", false))
		"Z1L5":
			return bool(provider._state.get("solved", false))
		"Z1L6":
			return bool(provider._state.get("solved", false))
		"Z2L1":
			return bool(provider._state.get("solved", false))
		"Z2L2":
			return bool(provider._state.get("solved", false))
		"Z2L3":
			return bool(provider._state.get("solved", false))
		"Z2L4":
			return bool(provider._state.get("solved", false))
		"Z2L5":
			return bool(provider._state.get("solved", false))
		"Z2L6":
			return bool(provider._state.get("solved", false))
		"Z3L1":
			return bool(provider._state.get("solved", false))
		"Z3L2":
			return bool(provider._state.get("solved", false))
		"Z3L3":
			return bool(provider._state.get("solved", false))
		"Z3L4":
			return bool(provider._state.get("solved", false))
		"Z3L5":
			return bool(provider._state.get("solved", false))
		# The ending waits for set piece 8, and for the tour to start (the Solve is saved on the wheel's screen).
		"Z3L6":
			return bool(provider._state.get("solved", false)) \
					and not is_instance_valid(provider.get("_tour")) and not provider.get("_tour_due")
	return false

## A clue is found by walking up to it, or, if it names a flag, once its level's provider has saved that flag.
func _clue_found(level: String) -> bool:
	var spec: Dictionary = CLUES[level]
	if spec.has("flag"):
		return bool(_provider_state(level).get(spec.flag, false))
	var near: bool = world.player.global_position.distance_to(spec.at) <= float(spec.reach)
	# A clue drawn by its level's own art (no node here) is found by coming near it.
	if spec.art in ["", "tracks"]:
		return near
	return is_instance_valid(_clues.get(level)) and near

func _provider_state(level: String) -> Dictionary:
	var chunk: Node = world.chunks.get(level + ".shell") if world.get("chunks") is Dictionary else null
	var provider: Node = chunk.runtime_provider if chunk != null else null
	if provider == null or not provider.get("_state") is Dictionary:
		return {}
	return provider._state

func _restored() -> void:
	queue.clear()
	_started = false
	_begin.call_deferred()
	_refresh_people()

# ---------------------------------------------------------------- the world: Pip, sleepers, clues
func _build_world() -> void:
	if not is_instance_valid(world) or not world.is_node_ready() or world.get("chunks") == null:
		return
	_place()
	pip = ANCHOR.new()
	pip.name = "Pip"
	world.player.get_parent().add_child(pip)
	pip_art = Clip.new()
	pip_art.name = "Art"
	pip_art.sheet = SHEET.read(PIP_SHEET)
	pip.visuals.add_child(pip_art)
	# Pip talks while a scene holds the world still.
	pip_art.process_mode = Node.PROCESS_MODE_ALWAYS
	pip.position = world.player.global_position + Vector2(-20, 6)
	_refresh_people()
	_begin()

## Clues and sleepers live in their level's art, which is rebuilt when a level loads again: put back any that went.
func _place() -> void:
	for i in TRAILS.size():
		var chunk: Node = world.chunks.get(TRAILS[i].level + ".shell")
		if not is_instance_valid(chunk) or is_instance_valid(_trails.get(i)):
			continue
		var trail: Node2D = TRAIL.new()
		trail.name = "Tracks_%s_%d" % [TRAILS[i].level, i]
		if not trail.lay(TRAILS[i], _ground_height):
			trail.free()
			continue
		trail.watcher = world.player
		# The story holds the world still while it speaks of them.
		trail.process_mode = Node.PROCESS_MODE_ALWAYS
		world.district_art_parent(chunk).add_child(trail)
		_trails[i] = trail
	for level: String in CLUES:
		var chunk: Node = world.chunks.get(level + ".shell")
		if not is_instance_valid(chunk) or is_instance_valid(_clues.get(level)) or CLUES[level].art in ["", "tracks"]:
			continue
		var sheet: RefCounted = SHEET.read(ART + CLUES[level].art)
		if sheet == null:
			continue
		var anchor: Node2D = _anchor(chunk, CLUES[level].at, "Clue_" + level)
		var art := Clip.new()
		art.sheet = sheet
		art.play("idle")
		anchor.visuals.add_child(art)
		_clues[level] = anchor
	for level: String in SLEEPERS:
		var chunk: Node = world.chunks.get(level + ".shell")
		if not is_instance_valid(chunk):
			continue
		for spec: Dictionary in SLEEPERS[level]:
			if is_instance_valid(_sleepers.get(level + ":" + spec.id, {}).get("anchor")):
				continue
			var anchor: Node2D = _anchor(chunk, spec.at, "Sleeper_" + spec.id)
			if spec.has("height"):
				anchor.elevation = float(spec.height)
			var body := AnimatedSprite2D.new()
			body.name = "Body"
			body.sprite_frames = load(RESIDENT % spec.id)
			body.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			# The same 64 px cell, scale and place as the explorer (feet on the anchor).
			body.position = Vector2(0, -24)
			anchor.visuals.add_child(body)
			var marks := Clip.new()
			marks.name = "Sleep"
			marks.sheet = SHEET.read(ART + "sleep")
			marks.position = Vector2(8, -44)
			anchor.visuals.add_child(marks)
			var bang := Clip.new()
			bang.name = "Wake"
			bang.sheet = SHEET.read(ART + "wake")
			bang.position = Vector2(0, -46)
			anchor.visuals.add_child(bang)
			_sleepers[level + ":" + spec.id] = {
				"anchor": anchor,
				"body": body,
				"marks": marks,
				"bang": bang,
				"level": level,
				"facing": spec.facing,
				"awake": null
			}

func _ground_height(at: Vector2) -> float:
	return float(world.raised_surface(at).get("height", 0.0)) if world.has_method("raised_surface") else 0.0

## Tracks the story speaks of light up; the others give a faint glint now and then until their scene has been seen.
func _point_at_tracks() -> void:
	var calm: bool = profile.data.extras.get("level1_reduced_effects", false)
	for i: int in _trails:
		if not is_instance_valid(_trails[i]):
			continue
		_trails[i].pointed = _scene in TRAILS[i].scenes
		_trails[i].still = calm
		_trails[i].found = seen(TRAILS[i].scenes[0]) or done(TRAILS[i].level)

func _anchor(chunk: Node, at: Vector2, name: String) -> Node2D:
	var anchor: Node2D = ANCHOR.new()
	anchor.name = name
	anchor.position = at
	anchor.elevation = float(world.raised_surface(at).get("height", 0.0)) if world.has_method("raised_surface") else 0.0
	world.district_art_parent(chunk).add_child(anchor)
	return anchor

## Whether Pip is with the explorer now.
func pip_present() -> bool:
	if not is_instance_valid(pip) or world.get("demonstration_mode") == true:
		return false
	var awake := seen("Z1L1.solve") or done("Z1L1")
	var level := str(world.get("active_subregion_id"))
	if _leaving:
		return awake
	# The ending: Pip has gone with the water, and does not follow any more.
	if seen("Z3L6.solve") or done("Z3L6"):
		return false
	# Before the next line: by the lab Pip has long been back.
	if _frozen_in_lab():
		return false
	if _back():
		return awake
	if level == "Z2L1" and not _vanishing and (seen("Z2L1.vanish") or done("Z2L1")):
		return false
	return awake and not PIP_AWAY.has(level)

## In Z3L1 Pip goes ahead at the Start and is frozen in the ice of the lab door (the lab_ice sheet draws Pip there)
## until the Solve, when Pip has melted out of it.
func _frozen_in_lab() -> bool:
	return str(world.get("active_subregion_id")) == "Z3L1" and not _thawed and seen("Z3L1.start") \
			and not seen("Z3L1.solve") and not done("Z3L1")

## Pip is back from the Dewglass Greenhouse's Solve (set piece 4) on, and while that scene is open.
func _back() -> bool:
	return _reunion or seen("Z2L3.solve") or done("Z2L3")

## In Z2L1, between the waypoint and the vanish, Pip splashes in the sunny basin instead of following.
func _pip_in_basin() -> bool:
	return str(world.get("active_subregion_id")) == "Z2L1" and seen("Z2L1.waypoint") \
			and not seen("Z2L1.vanish") and not done("Z2L1")

## Pip changes state with the story: the change clip plays, then Pip rests in the new form. Only the drawn changes
## exist (drop and ice, drop to vapour, vapour to dew, dew to drop); any other change is a plain cut.
func set_pip_form(form: String) -> void:
	if form == pip_form or not is_instance_valid(pip_art):
		return
	var change := "to_%s_from_%s" % [form, pip_form]
	pip_form = form
	if pip_art.sheet != null and pip_art.sheet.clips.has(change):
		_pip_clip = change
		pip_art.play(change, false)
	else:
		_pip_clip = ""

func _refresh_people() -> void:
	for key: String in _sleepers:
		var s: Dictionary = _sleepers[key]
		if not is_instance_valid(s.body):
			continue
		var awake: bool = done(s.level) or seen(s.level + ".solve")
		if s.awake == awake:
			continue
		var first: bool = s.awake == null
		s.awake = awake
		s.body.play(("warm_" if awake else "cold_") + str(s.facing))
		if not awake:
			s.body.pause()
			s.body.frame = 0
		s.marks.visible = not awake
		if not awake:
			s.marks.play("idle_asleep")
		s.bang.visible = awake and not first
		if awake and not first:
			s.bang.play("pop", false)

func _process(delta: float) -> void:
	if not is_instance_valid(world) or not world.is_node_ready() or not is_instance_valid(pip):
		return
	_listen()
	if Engine.get_process_frames() % 15 == 0:
		_place()
	_refresh_people()
	_point_at_tracks()
	_follow(delta)
	if not enabled() or get_tree().paused:
		return
	if not _started:
		_begin()
	var level := str(world.get("active_subregion_id"))
	if _start_due(level) and not queue.has(level + ".start"):
		request(level + ".start")
	# The clue before the Solve, when both are due at once (the log is found on the puzzle screen, and the question
	# that solves the level comes on the same screen, before the world sees either).
	if CLUES.has(level) and seen(str(CLUES[level].after)) and _clue_found(level):
		request(level + ".clue")
	if _solved(level) and not done(level) and STORY.SCENES.has(level + ".solve"):
		request(level + ".solve")

func _follow(delta: float) -> void:
	var present := pip_present()
	pip.visible = present
	if not present:
		return
	var player: Node2D = world.player
	var behind := Vector2.RIGHT.rotated(
		player.DIRECTIONS.find(player._facing) * PI / 4
	) if player.get("DIRECTIONS") != null else Vector2.DOWN
	var target: Vector2 = player.global_position - behind * 22.0 + behind.orthogonal() * 10.0
	var basin := _pip_in_basin() and not talking
	if basin:
		target = PIP_BASIN
	var gap := target - pip.position
	if gap.length() > (900.0 if basin else 320.0):
		pip.position = target
		gap = Vector2.ZERO
	var moving := gap.length() > PIP_NEAR
	if moving and not get_tree().paused:
		pip.position += gap.limit_length(PIP_SPEED * delta * clampf(gap.length() / 60.0, 1.0, 2.5))
	# Pip floats at the explorer's own floor height, so a raised ledge beside the path never lifts or hides it.
	var floor_height: Variant = player.get("_floor_height")
	pip.elevation = 0.0 if basin else float(floor_height) if floor_height != null else (
		float(world.raised_surface(pip.position).get("height", 0.0)) if world.has_method("raised_surface") else 0.0
	)
	if absf(gap.x) > 2.0:
		pip_art.scale.x = -1.0 if gap.x < 0 else 1.0
	if _pip_clip.begins_with("to_") and not pip_art.done:
		return
	_pip_clip = ("talk_" if talking else ("follow_" if moving else "idle_")) + pip_form
	pip_art.play(_pip_clip)

## A scene opens: Pip talks on its own lines, and its form follows a line that names one.
func line_shown(line: Array) -> void:
	talking = line.size() > 0 and line[0] == "pip"
	if line.size() > 3:
		set_pip_form(str(line[3]))

## world_input.gd has opened a scene.
func scene_opened(id: String) -> void:
	_scene = id
	if id == "Z2L1.vanish":
		_vanishing = true
	# The last of the ice has melted: Pip is at the open door, a drop again (vanishing_ice_lab_world.gd).
	if id == "Z3L1.solve" and is_instance_valid(pip):
		_thawed = true
		pip.position = LAB_DOOR
		pip_form = "drop"
		_pip_clip = ""
	# The biggest drop on the greenhouse's cold window blinks: Pip comes off the glass as dew and becomes a drop.
	if id == "Z2L3.solve" and is_instance_valid(pip):
		_reunion = true
		pip.position = world.player.global_position + Vector2(16, -8)
		pip_form = "dew"
		_pip_clip = ""
	# The first wall melts and a drop wakes up: Pip appears out of the meltwater as ice and thaws into a drop.
	if id == "Z1L1.solve" and is_instance_valid(pip):
		pip.position = world.player.global_position + Vector2(18, -6)
		pip_form = "ice"
		_pip_clip = ""
	if id == "Z3L6.solve":
		_leaving = true
	if id.ends_with(".solve"):
		_refresh_people()

## The scene is over.
func scene_closed() -> void:
	_scene = ""
	talking = false
	_vanishing = false
	_leaving = false
	_thawed = false
