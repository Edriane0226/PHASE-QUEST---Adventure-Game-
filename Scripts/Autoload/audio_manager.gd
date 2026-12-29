extends Node
## Persistent, bounded audio playback. Original synthesized score and effects.
const RATE := 22050
const WET_STEPS := [
	preload("res://assets/audio/Footsteps/adv07/wet_step_0.wav"),
	preload("res://assets/audio/Footsteps/adv07/wet_step_1.wav"),
	preload("res://assets/audio/Footsteps/adv07/wet_step_2.wav"),
]
## ADV-07 step 4 (18 December 2026): the remade sound effects (tools/audio/adv07/sfx.mjs). Each one here replaces the
## cue of the same name that start-up used to make or load; "achievement" is new (the banner used the page turn).
const SFX_DIR := "res://assets/audio/Sfx/adv07/"
const SFX := ["hover","click","page","achievement","interact","collect","rotate","waypoint","warning","fail","win","right",
	"not_yet","bell_low","bell_middle","bell_high","valve","freeze_complete","melt","melt_finish","thaw_once","heater","vent",
	"ignite","whistle","land","step_snow0","step_snow1","step_snow2","step_cement0","step_cement1","step_cement2"]
const SFX_LOOPS := ["water_run","wind","wheel_turn"]
## The murmur of a voice while someone speaks in the dialogue box (28 December 2026, tools/audio/adv07/murmur.mjs): each
## speaker's own short syllables, a few at the start of each line, like a word or two of greeting. The story's
## narrator has no voice.
const MURMUR_DIR := "res://assets/audio/Sfx/murmur/"
const MURMURS := {"professor_z1":"scaldwell","professor_z2":"reed","professor_z3":"aster","finn":"finn","pip":"pip",
	"miller":"miller","ferryman":"ferryman","carter":"carter","keeper":"keeper"}
const MURMUR_SYLLABLES := 6
const MURMUR_DB := -15.0
const MURMUR_LONGEST := 0.9 # seconds; the user found 4.5 too long (29 December 2026)
var murmur_voice: AudioStreamPlayer
var _murmur := "" # who is speaking, or ""
var _murmur_words: Array = [] # syllables left in each word, and a pause (0) at each comma or full stop
var _murmur_wait := 0.0
var _murmur_left := 0.0
var _murmur_last := -1
var _murmur_clips: Dictionary = {}
var music_enabled := true
var sfx_enabled := true
var music: AudioStreamPlayer
var voices: Array[AudioStreamPlayer] = []
var clips: Dictionary = {}
var tracks: Dictionary = {}
var context := ""
var last_played: Dictionary = {}
var suspended := false
var loading := false
var scan_elapsed := 0.0
## ADV-07 step 4 (17 December 2026): new original music, made by tools/audio/adv07/music.mjs. The menu loops its
## theme. In the world the music comes and goes: a zone piece fades in, plays once to its end, and then the music rests
## in silence for a while before the next piece. Solving the level crossfades into the zone's calmer piece; changing
## zone, or going back to the menu, fades out first. The music also dips for a moment under each sound effect.
## Zone 3, the Laboratory (after ADV-14), has its own: cold to warm, chosen on 21 December 2026.
const MUSIC_TRACKS := {
	"menu":"res://assets/audio/Music/adv07/menu_theme.wav",
	"z1":"res://assets/audio/Music/adv07/zone1_theme.wav", "z1_solved":"res://assets/audio/Music/adv07/zone1_solved.wav",
	"z2":"res://assets/audio/Music/adv07/zone2_theme.wav", "z2_solved":"res://assets/audio/Music/adv07/zone2_solved.wav",
	"z3":"res://assets/audio/Music/adv07/zone3_theme.wav", "z3_solved":"res://assets/audio/Music/adv07/zone3_solved.wav",
}
const MUSIC_DB := -16.0
const PAUSED_DB := -7.0 # lower still while the game is paused
const DUCK_DB := -5.0 # under a sound effect
const DUCK_HOLD := 0.35 # seconds
const REST := Vector2(45.0,100.0) # seconds of silence between zone pieces
const FIRST_REST := Vector2(3.0,7.0) # after leaving the menu
const ZONE_REST := Vector2(6.0,12.0) # after walking into another zone
var music_b: AudioStreamPlayer
var deck: Array[AudioStreamPlayer] = []
var gain := [0.0,0.0] # each player's fade, 0 to 1
var target := [0.0,0.0]
var speed := [1.0,1.0] # fade per second
var active := 0
var piece := "" # the track on the active player; "" while the music rests
var rest_left := 0.0
var duck := 0.0
var duck_until := 0
## ADV-07 step 4: a quiet sound bed for each level (tools/audio/adv07/beds.mjs), and a solved variant that changes
## what plays (birds return, the wheel turns, rain falls; in the Laboratory, Zone 3 since ADV-14, the ice drips, water
## runs and the Core starts). The bed crossfades when the level changes or is solved. It stays on with Reduced Effects,
## follows the Sound effects setting, and is silent in the menus.
const BED_DIR := "res://assets/audio/Ambience/adv07/"
const BED_DB := -20.0
const BED_FADE := 2.5 # seconds
const VALE_RAIN := "z2rain_solved"
const BED_ZONES := ["Z1","Z2","Z3"]
var bed_deck: Array[AudioStreamPlayer] = []
var bed_gain := [0.0,0.0]
var bed_target := [0.0,0.0]
var bed_speed := [1.0,1.0]
var bed_active := 0
var bed := "" # the bed on the active player, such as "z1l2_solved"; "" for none
var _beds: Dictionary = {}
## Review tools only: 0 plays a level's piece as unsolved, 1 as solved, -1 (the game) follows the save.
var review_solved := -1
var _levels # level_handoff.gd, loaded the first time a level is checked

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var config := ConfigFile.new()
	if config.load("user://audio.cfg") == OK:
		music_enabled = bool(config.get_value("audio","music",true))
		sfx_enabled = bool(config.get_value("audio","sfx",true))
	music = AudioStreamPlayer.new()
	music.name = "BackgroundMusic"
	music_b = AudioStreamPlayer.new()
	music_b.name = "BackgroundMusicB"
	deck = [music,music_b]
	for i in range(2):
		deck[i].volume_db = -80.0
		add_child(deck[i])
		deck[i].finished.connect(_piece_finished.bind(i))
	rest_left = randf_range(FIRST_REST.x,FIRST_REST.y)
	for i in range(2):
		var player := AudioStreamPlayer.new()
		player.name = "SoundBed" if i == 0 else "SoundBedB"
		player.volume_db = -80.0
		add_child(player)
		bed_deck.append(player)
	murmur_voice = AudioStreamPlayer.new()
	murmur_voice.name = "Murmur"
	murmur_voice.volume_db = MURMUR_DB
	add_child(murmur_voice)
	for i in range(10):
		var voice := AudioStreamPlayer.new()
		voice.name = "SoundEffect%d"%i
		voice.volume_db = -17.0
		add_child(voice)
		voices.append(voice)
	for entry in [["hover",[880.0],0.045],["click",[660.0,880.0],0.06], ["interact",[330.0,440.0],0.09], ["collect",[659.25,830.61,987.77],0.13], ["melt",[440.0,587.33,783.99],0.22], ["ignite",[130.81,196.0,261.63],0.14], ["rotate",[220.0,293.66],0.08], ["page",[523.25,659.25],0.08], ["waypoint",[392.0,523.25,783.99],0.18], ["warning",[220.0,196.0],0.20], ["fail",[392.0,293.66,196.0],0.26], ["win",[523.25,659.25,783.99,1046.5],0.22], ["step",[95.0],0.055]]:
		clips[entry[0]] = _sequence(entry[1],float(entry[2]))
	# PX-19 (puzzle_feedback.gd): a right step rises, short and light (E5 to B5); a wrong try falls, soft and slower
	# (G4 to E-flat 4). Neither is the louder "win" or "fail".
	clips["right"] = _sequence([659.25,987.77],0.08)
	clips["not_yet"] = _sequence([392.0,311.13],0.12)
	for bell in [["bell_low",261.63], ["bell_middle",329.63], ["bell_high",392.0]]:
		clips[bell[0]] = _bell(bell[1])
	for cue in ["thaw","melting","heater","vent"]:
		clips[cue] = _texture_sound(cue)
	clips["melt"] = _texture_sound("melt_finish")
	# ADV-05 Z2L1: the landing's steam whistle, a breathy two-tone shriek that rises and falls.
	clips["whistle"] = _whistle_sound()
	for surface in ["snow","cement"]:
		for variant in range(3):
			clips["step_%s%d"%[surface,variant]] = _footstep_sound(surface,variant)
	for variant in range(WET_STEPS.size()):
		clips["step_water%d"%variant] = WET_STEPS[variant]
	# Puzzle cues recorded in the catalog that the procedural set above does not make: valve, freeze, latch and more.
	var catalog: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://assets/audio/World/r3_v1/catalog.json")) if FileAccess.file_exists("res://assets/audio/World/r3_v1/catalog.json") else null
	if catalog is Dictionary:
		for entry: Dictionary in catalog.get("clips",[]):
			var id: String = str(entry.get("id",""))
			if id.is_empty() or clips.has(id) or entry.get("loop",false) or not ResourceLoader.exists(str(entry.get("path",""))):continue
			if str(entry.get("use","")).contains("ambience") or str(entry.get("use","")).contains("music"):continue
			clips[id] = load(str(entry.path))
	# A crystal or a tray warming once: the thaw texture without its loop.
	var thaw_once: AudioStreamWAV = clips["thaw"].duplicate()
	thaw_once.loop_mode = AudioStreamWAV.LOOP_DISABLED
	clips["thaw_once"] = thaw_once
	for id in SFX:
		clips[id] = load(SFX_DIR+id+".wav")
	for key in MUSIC_TRACKS:
		tracks[key] = _track(MUSIC_TRACKS[key],key == "menu")
	get_tree().node_added.connect(_node_added)
	_wire_tree(get_tree().root)

func _sequence(notes: Array, beat: float) -> AudioStreamWAV:
	var data := PackedByteArray()
	data.resize(int(notes.size()*beat*RATE)*2)
	for i in range(data.size()/2):
		var t := float(i)/RATE
		var local := fmod(t,beat)
		var frequency := float(notes[mini(int(t/beat),notes.size()-1)])
		var envelope := minf(local/0.008,1.0)*pow(1.0-local/beat,2)
		var sample := (sin(TAU*frequency*t)+0.18*sin(TAU*frequency*2*t))*envelope*0.55
		data.encode_s16(i*2,int(clampf(sample,-1,1)*32767))
	return _wav(data,false)

func _bell(frequency: float) -> AudioStreamWAV:
	var data := PackedByteArray()
	data.resize(int(0.72 * RATE) * 2)
	for i in range(data.size() / 2):
		var t := float(i) / RATE
		var phase := TAU * frequency * t
		var partials := sin(phase) * exp(-6.0*t) + 0.38*sin(phase*2.41)*exp(-11.0*t)
		var envelope := minf(t/0.004, 1.0) * minf((0.72-t)/0.035, 1.0)
		data.encode_s16(i*2, int(partials * envelope * 18000.0))
	return _wav(data, false)

func _track(path: String, looped: bool) -> AudioStreamWAV:
	var stream := (load(path) as AudioStreamWAV).duplicate() as AudioStreamWAV
	stream.loop_mode = AudioStreamWAV.LOOP_FORWARD if looped else AudioStreamWAV.LOOP_DISABLED
	stream.loop_begin = 0
	# The scores import as QOA: encoded byte count is not PCM frame count.
	stream.loop_end = roundi(stream.get_length()*stream.mix_rate)-1
	return stream

func _wav(data: PackedByteArray, looped: bool) -> AudioStreamWAV:
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = RATE
	stream.data = data
	if looped:
		stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
		stream.loop_end = data.size()/2-1
	return stream

## ADV-04: running sounds that a level plays from a place in the world, looped: "water_run" (a canal flowing) and
## "wheel_turn" (a water wheel). Made once, here, like the other procedural cues. The caller owns the player node and
## asks loops_allowed() each frame, so Settings and a paused or hidden game silence it.
var _loops: Dictionary = {}
func loop_stream(kind: String) -> AudioStreamWAV:
	if _loops.has(kind): return _loops[kind]
	if kind in SFX_LOOPS:
		_loops[kind] = _track(SFX_DIR+"loop_"+kind+".wav",true)
		return _loops[kind]
	var duration := 2.4 if kind == "water_run" else 2.2
	var data := PackedByteArray()
	data.resize(int(duration*RATE)*2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 4417 if kind == "water_run" else (5531 if kind == "wind" else 9183)
	var low := 0.0
	var mid := 0.0
	for i in range(data.size()/2):
		var t := float(i)/RATE
		var noise := rng.randf_range(-1.0,1.0)
		low = lerpf(low,noise,0.05)
		mid = lerpf(mid,noise,0.22)
		var sample := 0.0
		if kind == "wind":
			# ADV-05 Z2L2: a soft wind over the orchard's crest, breathy, in two slow gusts a loop (no seam).
			var gust := 0.55+0.45*sin(TAU*t/duration*2.0-PI/2.0)*0.5+0.225
			sample = (low*0.9+(mid-low)*0.12)*gust*0.6
		elif kind == "water_run":
			# A steady rush with a slow swell; whole cycles of the swell, so the loop has no seam.
			var swell := 0.75+0.25*sin(TAU*t/duration*2.0)
			sample = (low*1.1+(mid-low)*0.35)*swell
		else:
			# Four paddles a loop: each one a soft knock and a splash, with the axle's low creak under it.
			var beat := fmod(t,duration/4.0)
			sample = sin(TAU*62.0*t)*exp(-beat*18.0)*0.45+mid*exp(-beat*6.0)*0.5+low*0.25
			sample += sin(TAU*(140.0+18.0*sin(TAU*t/duration))*t)*0.03
		data.encode_s16(i*2,int(clampf(sample*0.8,-1.0,1.0)*32767))
	_loops[kind] = _wav(data,true)
	return _loops[kind]

func loops_allowed() -> bool:
	return sfx_enabled and not suspended and not loading and not get_tree().paused

func play(cue: String) -> void:
	if not sfx_enabled or suspended or not clips.has(cue):
		return
	var now := Time.get_ticks_msec()
	if now-int(last_played.get(cue,-1000)) < (110 if cue=="hover" else 45):
		return
	last_played[cue] = now
	if not cue.begins_with("step") and cue != "hover":
		duck_until = now+int(DUCK_HOLD*1000.0)
	for voice in voices:
		if not voice.playing:
			voice.stream = clips[cue]
			voice.volume_db = -32.0 if cue.begins_with("step") else -17.0
			voice.pitch_scale = randf_range(0.93,1.07) if cue.begins_with("step") else 1.0
			voice.play()
			return

## Someone starts a line in the dialogue box. A speaker with no voice, or "", only stops the one before.
func murmur(speaker: String, line: String) -> void:
	hush_murmur()
	if not MURMURS.has(speaker) or not sfx_enabled: return
	_murmur = MURMURS[speaker]
	if not _murmur_clips.has(_murmur):
		_murmur_clips[_murmur] = range(MURMUR_SYLLABLES).map(func(k: int): return load("%s%s_%d.wav"%[MURMUR_DIR,_murmur,k]))
	for word: String in line.split(" ",false):
		_murmur_words.append(clampi(ceili(word.length()/3.5),1,3))
		if word.trim_suffix("\"").right(1) in [".",",","?","!",":"]: _murmur_words.append(0)
	_murmur_left = MURMUR_LONGEST

func hush_murmur() -> void:
	_murmur = ""
	_murmur_words.clear()
	_murmur_wait = 0.0
	if is_instance_valid(murmur_voice): murmur_voice.stop()

func _speak(delta: float) -> void:
	if _murmur.is_empty() or suspended: return
	_murmur_left -= delta
	_murmur_wait -= delta
	if _murmur_wait > 0.0: return
	if _murmur_words.is_empty() or _murmur_left <= 0.0:
		_murmur = "" # the last syllable rings out
		return
	if _murmur_words[0] == 0:
		_murmur_words.pop_front()
		_murmur_wait = 0.16
		return
	var k := randi_range(0,MURMUR_SYLLABLES-1)
	if k == _murmur_last: k = (k+1)%MURMUR_SYLLABLES
	_murmur_last = k
	murmur_voice.stream = _murmur_clips[_murmur][k]
	murmur_voice.pitch_scale = randf_range(0.94,1.08)
	murmur_voice.play()
	_murmur_wait = murmur_voice.stream.get_length()/murmur_voice.pitch_scale
	_murmur_words[0] -= 1
	if _murmur_words[0] == 0:
		_murmur_words.pop_front()
		_murmur_wait += 0.03 # between words

func play_footstep(surface: String) -> void:
	if surface not in ["snow","cement","water"]:
		surface = "snow"
	play("step_%s%d"%[surface,randi_range(0,2)])

func _footstep_sound(surface: String, variant: int) -> AudioStreamWAV:
	var duration := 0.24 if surface=="snow" else 0.10
	var data := PackedByteArray()
	data.resize(int(duration*RATE)*2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 1607+variant*379
	var low := 0.0
	var soft := 0.0
	var grain := 0.0
	var grain_remaining := 0
	for i in range(data.size()/2):
		var t := float(i)/RATE
		var noise := rng.randf_range(-1.0,1.0)
		low = lerpf(low,noise,0.16)
		soft = lerpf(soft,noise,0.045)
		var attack := minf(t/(0.003 if surface=="cement" else 0.012),1.0)
		var sample := 0.0
		match surface:
			"snow":
				# Irregular compressed-snow grains, without pitched or periodic tones.
				if grain_remaining<=0:
					grain = rng.randf_range(0.18,1.0)
					grain_remaining = rng.randi_range(90,360)
				grain_remaining -= 1
				var crunch := (noise-low)*0.16+low*0.8
				sample = crunch*grain*exp(-t*15.0)+soft*1.1*exp(-t*32.0)
			"cement":
				# Short, firm heel tap with a little grit.
				sample = sin(TAU*145.0*t)*exp(-t*65.0)*0.55+noise*exp(-t*100.0)*0.38
		var fade := minf((duration-t)/0.02,1.0)
		data.encode_s16(i*2,int(clampf(sample*attack*fade,-1,1)*32767))
	return _wav(data,false)

func set_enabled(kind: String, enabled: bool) -> void:
	if kind=="music":
		music_enabled = enabled
		_pause_music()
	else:
		sfx_enabled = enabled
		_pause_beds()
		if not enabled:
			hush_murmur()
			for voice in voices:
				voice.stop()
	var config := ConfigFile.new()
	config.set_value("audio","music",music_enabled)
	config.set_value("audio","sfx",sfx_enabled)
	config.save("user://audio.cfg")

func set_loading(value: bool) -> void:
	loading = value
	_pause_music()
	_pause_beds()

func _node_added(node: Node) -> void:
	_wire_instance.call_deferred(node.get_instance_id())

func _wire_instance(id: int) -> void:
	var node := instance_from_id(id) as Node
	if is_instance_valid(node) and node.is_inside_tree() and not node.is_queued_for_deletion(): _wire(node)

func _wire_tree(node: Node) -> void:
	_wire(node)
	for child in node.get_children():
		_wire_tree(child)

func _wire(node: Node) -> void:
	if not is_instance_valid(node) or node.has_meta("audio_wired"):
		return
	node.set_meta("audio_wired",true)
	if node is BaseButton:
		node.pressed.connect(func(): play("click"))
		node.mouse_entered.connect(func():
			if not node.disabled and node.is_visible_in_tree(): play("hover")
		)
		node.focus_entered.connect(func(): play("hover"))
		if node is CheckButton and node.get_parent()!=null and node.get_parent().name in ["MusicLabel","SfxLabel"]:
			var kind := "music" if node.get_parent().name=="MusicLabel" else "sfx"
			node.set_pressed_no_signal(music_enabled if kind=="music" else sfx_enabled)
			node.toggled.connect(func(enabled: bool): set_enabled(kind,enabled))
	if node is LineEdit:
		node.text_changed.connect(func(_value: String): play("hover"))

func _process(delta: float) -> void:
	_speak(delta)
	var ducked := Time.get_ticks_msec() < duck_until
	duck = move_toward(duck,DUCK_DB if ducked else 0.0,(60.0 if ducked else 8.0)*delta)
	for i in range(2):
		if _music_running(): gain[i] = move_toward(gain[i],target[i],speed[i]*delta)
		if gain[i] <= 0.0 and target[i] <= 0.0 and deck[i].playing: deck[i].stop()
		# An equal-power curve, so a crossfade does not dip in the middle.
		var level := sin(clampf(gain[i],0.0,1.0)*PI/2.0)
		deck[i].volume_db = MUSIC_DB+linear_to_db(maxf(level,0.0001))+duck+(PAUSED_DB if get_tree().paused else 0.0)
		if _beds_running(): bed_gain[i] = move_toward(bed_gain[i],bed_target[i],bed_speed[i]*delta)
		if bed_gain[i] <= 0.0 and bed_target[i] <= 0.0 and bed_deck[i].playing: bed_deck[i].stop()
		var bed_level := sin(clampf(bed_gain[i],0.0,1.0)*PI/2.0)
		bed_deck[i].volume_db = BED_DB+linear_to_db(maxf(bed_level,0.0001))+(PAUSED_DB if get_tree().paused else 0.0)
	scan_elapsed += delta
	if scan_elapsed<0.2: return
	_schedule(scan_elapsed)
	scan_elapsed = 0.0

## Which track the moment asks for: "menu", or a zone's piece ("z1", "z2", "z3"), with "_solved" once the level is solved.
func _wanted() -> String:
	var level: Variant = _world_level()
	if level == null: return "menu"
	var zone := "z3" if str(level).begins_with("Z3") else "z2" if str(level).begins_with("Z2") else "z1"
	return zone+("_solved" if _solved_now(level) else "")

## The level the explorer is in ("" between levels), or null outside the world. The campaign world (phase_world.gd) is
## the scene with a level id; anything else is a menu. (The check before ADV-07 looked for _interact, which the world
## does not have, so the menu theme played in the world as well.)
func _world_level() -> Variant:
	var scene := get_tree().current_scene
	if scene == null or not "active_subregion_id" in scene: return null
	return str(scene.active_subregion_id)

func _solved_now(level: String) -> bool:
	return _level_solved(level) if review_solved < 0 else review_solved == 1

## The bed the moment asks for: "z1l2_bed", "z1l2_solved", or "" for none.
func _wanted_bed() -> String:
	var level: Variant = _world_level()
	if level == null or str(level).length() < 4 or str(level).substr(0,2) not in BED_ZONES: return ""
	# Once the Skybridge Engine has made it rain, it rains over the whole Vale (weather_layer.gd RAINY).
	if str(level).begins_with("Z2") and _solved_now("Z2L6") and review_solved < 0: return VALE_RAIN
	return str(level).to_lower()+("_solved" if _solved_now(level) else "_bed")

func _schedule_bed() -> void:
	var want := _wanted_bed()
	if want == bed: return
	_bed_fade(bed_active,0.0,BED_FADE)
	bed = want
	if want.is_empty(): return
	if not _beds.has(want): _beds[want] = _track(BED_DIR+want+".wav",true)
	bed_active = 1-bed_active
	var player := bed_deck[bed_active]
	player.stream = _beds[want]
	bed_gain[bed_active] = 0.0
	_bed_fade(bed_active,1.0,BED_FADE)
	player.play()
	player.stream_paused = not _beds_running()

func _bed_fade(i: int, to: float, seconds: float) -> void:
	bed_target[i] = to
	bed_speed[i] = 1.0/maxf(seconds,0.01)

func _beds_running() -> bool:
	return sfx_enabled and not suspended and not loading

func _pause_beds() -> void:
	for player in bed_deck:
		player.stream_paused = not _beds_running()

func _level_solved(level: String) -> bool:
	var profile := get_node_or_null("/root/PlayerSave")
	if profile == null or level.is_empty(): return false
	if _levels == null: _levels = load("res://Scripts/Content/level_handoff.gd")
	var index: int = _levels.ORDER.find(level)
	return index >= 0 and profile.is_level_complete(_levels.ZONES[index/6],index%6+1)

func _schedule(step: float) -> void:
	_schedule_bed()
	var want := _wanted()
	context = "menu" if want == "menu" else "world"
	if want == "menu":
		if piece != "menu": _start("menu",2.5)
		return
	if piece == "menu":
		_fade(active,0.0,2.5)
		piece = ""
		rest_left = randf_range(FIRST_REST.x,FIRST_REST.y)
	elif piece != "" and piece != want:
		if piece.substr(0,2) == want.substr(0,2):
			_start(want,4.0) # solved: crossfade into the calmer piece
		else:
			_fade(active,0.0,3.0)
			piece = ""
			rest_left = randf_range(ZONE_REST.x,ZONE_REST.y)
	elif piece == "" and _music_running():
		rest_left -= step
		if rest_left <= 0.0: _start(want,1.5)

func _start(key: String, fade_seconds: float) -> void:
	_fade(active,0.0,fade_seconds)
	active = 1-active
	var player := deck[active]
	player.stream = tracks[key]
	gain[active] = 0.0
	_fade(active,1.0,fade_seconds)
	player.play()
	player.stream_paused = not _music_running()
	piece = key

func _fade(i: int, to: float, seconds: float) -> void:
	target[i] = to
	speed[i] = 1.0/maxf(seconds,0.01)

## A zone piece ended by itself: rest before the next one. The menu theme loops, so it never ends.
func _piece_finished(i: int) -> void:
	if i != active or piece == "menu": return
	gain[i] = 0.0
	target[i] = 0.0
	piece = ""
	rest_left = randf_range(REST.x,REST.y)

func _music_running() -> bool:
	return music_enabled and not suspended and not loading

func _pause_music() -> void:
	for player in deck:
		player.stream_paused = not _music_running()

func _notification(what: int) -> void:
	if what in [NOTIFICATION_APPLICATION_FOCUS_OUT,NOTIFICATION_APPLICATION_PAUSED]:
		suspended = true
	elif what in [NOTIFICATION_APPLICATION_FOCUS_IN,NOTIFICATION_APPLICATION_RESUMED]:
		suspended = false
	else:
		return
	if is_instance_valid(music): _pause_music()
	if not bed_deck.is_empty(): _pause_beds()
	if suspended: hush_murmur()
	for voice in voices:
		if suspended: voice.stop()

func _whistle_sound() -> AudioStreamWAV:
	var duration := 1.8
	var data := PackedByteArray()
	data.resize(int(duration*RATE)*2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 6113
	var air := 0.0
	var phase_a := 0.0
	var phase_b := 0.0
	for i in range(data.size()/2):
		var t := float(i)/RATE
		air = lerpf(air,rng.randf_range(-1.0,1.0),0.3)
		var swell := minf(t/0.25,1.0)*minf((duration-t)/0.35,1.0)
		var pitch := 1650.0+120.0*minf(t/0.4,1.0)+18.0*sin(TAU*6.0*t)
		phase_a += TAU*pitch/RATE
		phase_b += TAU*pitch*1.26/RATE
		var sample := (sin(phase_a)*0.32+sin(phase_b)*0.18+air*0.22)*swell
		data.encode_s16(i*2,int(clampf(sample*0.7,-1.0,1.0)*32767))
	return _wav(data,false)

func _texture_sound(cue: String) -> AudioStreamWAV:
	var duration := 2.0 if cue in ["thaw","melting"] else 0.65
	var data := PackedByteArray()
	data.resize(int(duration*RATE)*2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 8427
	var filtered := 0.0
	var crackle := 0.0
	var drip := 0.0
	for i in range(data.size()/2):
		var t := float(i)/RATE
		var noise := rng.randf_range(-1.0,1.0)
		filtered = lerpf(filtered,noise,0.12)
		var edge := minf(t/0.04,1.0)*minf((duration-t)/0.08,1.0)
		var sample := 0.0
		match cue:
			"thaw":
				var sparkle := pow(maxf(0.0,sin(TAU*4.0*t)),12.0)
				sample = filtered*0.35+sin(TAU*1320.0*t)*sparkle*0.13+noise*0.07
			"melting", "melt_finish":
				# Irregular ice fractures and soft wet drips, without pitched sweeps.
				if rng.randf()<0.00016:
					crackle = rng.randf_range(0.15,0.45)
				if rng.randf()<0.00012:
					drip = rng.randf_range(0.25,0.65)
				crackle *= 0.98
				drip *= 0.997
				sample = filtered*0.14+(noise-filtered)*crackle+filtered*drip*1.6
				if cue=="melt_finish":
					sample *= exp(-t*4.0)
			"heater":
				sample = (filtered*1.5+noise*0.18)*sin(PI*t/duration)+sin(TAU*75.0*t)*exp(-t*8.0)*0.25
			"vent":
				sample = filtered*sin(PI*t/duration)*0.9+sin(TAU*180.0*t)*exp(-fmod(t,0.12)*65.0)*0.17
		data.encode_s16(i*2,int(clampf(sample*edge,-1.0,1.0)*32767))
	return _wav(data,cue in ["thaw","melting"])
