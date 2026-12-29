class_name EndingFilm
extends "res://Scripts/UI/Films/intro_film.gd"
## The ending of the game, a short film in the prologue's style over the four lines of story.gd's "Z3L6.ending". It
## undoes the prologue: the Laboratory's lights come on, the village that fell asleep wakes, Pip goes round the water
## circle once, and it rains on the Gardens. phaseworks_core_world.gd opens it once the level is saved complete, before
## the "Phase Quest complete" panel. The art is tools/art/pixel_v1/build_ending.lua; the village is the prologue's own.
const ENDING := [
	{"still": 8.0, "cues": [[1.4, "ignite"], [2.6, "valve"], [3.8, "valve"], [5.0, "valve"]]},
	{"still": 8.5, "cues": [[2.2, "melt"], [3.2, "valve"]]},
	{"still": 8.9, "cues": [[1.2, "vent"], [11.1, "melt"]]},
	{"still": 7.0, "cues": [[3.6, "melt"], [4.6, "win"]]},
]

## Shot 1: when each step of the lights comes on (the dome, the house, the wings, the lamps).
const LIGHTS := [1.4, 2.6, 3.8, 5.0]

## Shot 2: the water runs again, and the fog goes.
const WAKE := 2.2
const WOKEN := 4.6

## Shot 3: Pip rises, the cloud gathers and darkens, the rain takes Pip down to the lake.
const RISE := 1.2
const HIGH := 5.4
const HEAVY := 7.2
const DROP := 8.0
const SPLASH := 11.1
const TALL := 390.0
const LAKE := 372.0
const CLOUD := Vector2(240, 46)

## Shot 4: one drop lands in the pool and bobs up again.
const LANDS := 3.6
const POOL := Vector2(318, 112)

## Set by world_input.gd for every film but the prologue; this one has a single scene.
var story_id := "Z3L6.ending"
var with_pip := true

func shots() -> Array:
	return ENDING

func loop_kind() -> String:
	match page:
		0:
			return "wind"
		1:
			return "water_run" if time >= WAKE else "wind"
		2:
			return "water_run" if time >= DROP else "wind"
	return "water_run"

func close() -> void:
	var played := visible and not reduced and not replay
	super.close()
	if played:
		_rise_from_dark()

func look() -> float:
	if page == 3:
		return -0.35 + 0.7 * ease_in_out(time, 0.8, 3.4)
	return 0.0

func scene() -> void:
	match page:
		0:
			_laboratory()
		1:
			_village()
		2:
			_circle()
		3:
			_gardens()

func _person(key: String, clip: String, at: Vector2, t: float, loops := true, tint := Color.WHITE) -> void:
	_shadow(at)
	_put(key, clip, at, t, loops, tint)

## Shot 1: it is still night. The Core glows in the great dome, then the windows and the lamps follow.
func _laboratory() -> void:
	_back("story/end_lab", "idle_back", 0.0)
	_back("story/end_lab", "idle_land", 0.0)
	var step := 0
	for at: float in LIGHTS:
		if time >= at:
			step += 1
	# Each new step flickers for a moment before it holds.
	if step > 0:
		var since: float = time - LIGHTS[step - 1]
		var shown := step - 1 if since < 0.4 and int(since * 14.0) % 3 == 1 else step
		if shown > 0:
			_back("story/end_lab", "idle_light%d" % shown, 0.0)
	# Warm air leaves the great dome.
	if time > LIGHTS[1]:
		for i in 3:
			_put(
				"story/intro_wisp",
				"idle_rise",
				Vector2(228.0 + i * 12.0, -2.0 + i % 2 * 5.0),
				time + i * 0.3,
				true,
				Color(1, 1, 1, 0.75)
			)
	var tint := Color(0.66, 0.72, 0.96).lerp(Color(1.0, 0.96, 0.88), step / 4.0)
	var glad := time - LIGHTS[3] - 0.5
	_person(
		"cast/finn_unhooded",
		"success_north_east" if glad > 0.0 else "idle_north_east",
		Vector2(206, 118),
		maxf(0.0, glad) if glad > 0.0 else time,
		glad <= 0.0,
		tint
	)
	_person("cast/explorer", "idle_north", Vector2(240, 121), time, true, tint)
	_person("cast/aster", "idle_north_west", Vector2(276, 118), time + 0.4, true, tint)

## Shot 2: the prologue's village as the Hush left it. The water moves first, then the fog goes and the people wake.
func _village() -> void:
	var run := maxf(0.0, time - WAKE)
	var gone := ease_in_out(time, WAKE + 0.4, WAKE + 4.0)
	_back("story/intro_vale", "idle_flow", run)
	_fog("idle_back", time * 5.0, gone * 96.0, Color(1, 1, 1, 0.72))
	for i in VILLAGERS.size():
		var person: Array = VILLAGERS[i]
		var up := WOKEN + i * 0.7
		if time < up:
			_person(person[0], "idle_cold_" + person[1], person[2], 0.0)
		else:
			# A small start as each one wakes.
			var hop := roundf(sin(clampf((time - up) / 0.35, 0.0, 1.0) * PI) * 4.0)
			_shadow(person[2])
			_put(person[0], "idle_" + person[1], person[2] - Vector2(0, hop), time)
	# The held rain falls, thins out and ends.
	var left := 1.0 - ease_in_out(time, WAKE + 1.5, WAKE + 4.5)
	for i in int(70.0 * left):
		var y := fposmod(_spread(i, 5, 130.0) + run * 120.0, 134.0) - 4.0
		_dot(Vector2(_spread(i, 4, 480.0) - fposmod(run * 8.0, 480.0), y), Vector2(1, 4), Color("c8dcea"))
	_shade(Color(NIGHT, 0.22 * (1.0 - gone)))
	_fog("idle_front", -time * 7.0, gone * 60.0 + 6.0, Color(1, 1, 1, 0.85))
	for i in VILLAGERS.size():
		if time < WOKEN + i * 0.7 - 0.2:
			var over: Vector2 = VILLAGERS[i][2] + Vector2(13, -40)
			for side in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
				_put("story/sleep", "idle_asleep", over + side, time + i * 0.37, true, Color(NIGHT, 1.0))
			_put("story/sleep", "idle_asleep", over, time + i * 0.37)

## Shot 3: once round the circle. The camera climbs with Pip from the lake to the cold air, and comes down with the
## rain.
func _circle() -> void:
	var climb := ease_in_out(time, RISE, HIGH)
	var fall := clampf((time - DROP) / (SPLASH - DROP), 0.0, 1.0)
	fall *= fall
	var high := LAKE - 6.0
	var y := lerpf(high, CLOUD.y + 8.0, climb) if time < DROP else lerpf(CLOUD.y + 24.0, LAKE, fall)
	# The camera never leaves the picture.
	var top := roundf(clampf(y - 66.0, 0.0, TALL - ART.y))
	_put("story/end_sky", "idle", Vector2(240, TALL / 2.0 - top), 0.0)
	# Other vapor rises beside Pip, and thins out before the rain.
	for i in int(14.0 * (1.0 - ease_in_out(time, HIGH, HEAVY))):
		var up := _spread(i, 41, 1.0) + time * (0.09 + _spread(i, 42, 0.05))
		var at := lerpf(LAKE - 14.0, CLOUD.y + 40.0, fposmod(up, 1.0)) - top
		if at > -30.0 and at < ART.y + 30.0:
			_put(
				"story/intro_wisp",
				"idle_rise",
				Vector2(110.0 + _spread(i, 43, 260.0), at),
				time + i * 0.23,
				true,
				Color(1, 1, 1, 0.8)
			)
	var pip := Vector2(240.0 + (roundf(sin(time * 1.7) * 9.0 * (1.0 - climb)) if time < DROP else 0.0), y - top)
	if time < RISE - 0.5:
		_pip("idle_drop", pip, time, true)
	elif time < HIGH + 0.3:
		if time < RISE + 0.4:
			_pip("to_vapour_from_drop", pip, time - RISE + 0.5, false)
		else:
			_pip("follow_vapour", pip, time, true)
	# Far from the warm ground the vapor cools, and the cloud gathers.
	var formed := ceilf(ease_in_out(time, HIGH - 0.9, HIGH + 0.7) * 5.0) / 5.0
	var cloud := CLOUD - Vector2(0, top)
	if formed > 0.0 and cloud.y > -40.0:
		_put("story/end_cloud", "idle_white", cloud, 0.0, true, Color(1, 1, 1, formed))
		var heavy := ceilf(ease_in_out(time, HEAVY - 0.9, HEAVY) * 4.0) / 4.0
		if heavy > 0.0:
			_put("story/end_cloud", "idle_heavy", cloud, 0.0, true, Color(1, 1, 1, heavy))
	if time >= HEAVY:
		_rain_from(cloud.y + 24.0, time - HEAVY, 150.0, 330.0, 110, 150.0)
	if time >= DROP and time < SPLASH:
		_pip("idle_drop", pip, time, true)
	if time >= SPLASH:
		_rings(Vector2(240, LAKE - top), time - SPLASH)

func _pip(clip: String, at: Vector2, t: float, loops: bool) -> void:
	_put("cast/pip", clip, at + Vector2(0, 10), t, loops)

## Rain that starts at a height and reaches lower as it goes on.
func _rain_from(from: float, since: float, left: float, right: float, count: int, speed: float) -> void:
	var deep := ART.y - from + 8.0
	if deep <= 0.0:
		return
	for i in count:
		var fallen := since * speed + _spread(i, 51, deep)
		# A drop that has not left the cloud yet is not drawn.
		if since * speed < _spread(i, 52, deep):
			continue
		_dot(
			Vector2(left + _spread(i, 53, right - left), from + fposmod(fallen, deep)),
			Vector2(1, 4),
			Color("dcefff") if i % 3 == 0 else Color("2c5aa8")
		)

## Rings that spread on water where a drop has landed.
func _rings(at: Vector2, since: float) -> void:
	for k in 3:
		var age := since - k * 0.35
		if age < 0.0 or age > 1.6:
			continue
		var wide := 3.0 + age * 17.0
		for i in 40:
			var turn := i * TAU / 40.0
			if (i + k) % 4 != 3:
				_dot(
					at + Vector2(cos(turn) * wide, sin(turn) * wide * 0.4),
					Vector2.ONE,
					Color(0.99, 0.99, 0.96, ceilf((1.0 - age / 1.6) * 4.0) / 4.0)
				)

## Shot 4: everyone is in the Gardens. It rains in the sunshine, and one drop comes up to wave.
func _gardens() -> void:
	_back("story/end_garden", "idle_flow", time)
	var glad := time - LANDS - 1.1
	var cast := [
		["cast/scaldwell", Vector2(136, 113)],
		["cast/aster", Vector2(170, 120)],
		["cast/finn_unhooded", Vector2(206, 111)]
	]
	for i in cast.size():
		var since := glad - i * 0.25
		_person(
			cast[i][0],
			"success_east" if since > 0.0 and since < 1.6 else "idle_east",
			cast[i][1],
			since if since > 0.0 and since < 1.6 else time + i * 0.4,
			not (since > 0.0 and since < 1.6)
		)
	_person("cast/explorer", "idle_north_east" if time < LANDS - 0.6 else "idle_east", Vector2(240, 118), time)
	for i in 60:
		var fall := 110.0 + _spread(i, 61, 40.0)
		_dot(
			Vector2(_spread(i, 62, 480.0), fposmod(_spread(i, 63, 134.0) + time * fall, 134.0) - 4.0),
			Vector2(1, 3),
			Color("fcfdf5") if i % 3 else Color("4f85c9")
		)
	# Small rings where the other drops land.
	for i in 7:
		var beat := time * 0.8 + _spread(i, 64, 1.0)
		var spot := POOL + Vector2(
			_spread(i + int(beat) * 7, 65, 90.0) - 34.0,
			_spread(i + int(beat) * 7, 66, 12.0) - 6.0
		)
		var wide := 1.0 + fposmod(beat, 1.0) * 4.0
		_dot(spot - Vector2(wide, 0), Vector2(2, 1), Color("fcfdf5"))
		_dot(spot + Vector2(wide, 0), Vector2(2, 1), Color("fcfdf5"))
	if time < LANDS:
		var left := (LANDS - time) / 0.9
		if left < 1.0:
			_put("cast/pip", "idle_drop", POOL - Vector2(0, roundf(left * 130.0)), time)
		return
	_rings(POOL, time - LANDS)
	# Under the water for a moment, then up again, bobbing from side to side.
	var back := time - LANDS - 0.5
	if back < 0.0:
		return
	var jump := sin(clampf(back / 0.6, 0.0, 1.0) * PI) * 16.0 if back < 0.6 else absf(sin((back - 0.6) * 3.4)) * 5.0
	_put(
		"cast/pip",
		"talk_drop",
		POOL + Vector2(roundf(sin(back * 1.7) * 4.0) if back > 0.6 else 0.0, -roundf(jump)),
		time
	)
