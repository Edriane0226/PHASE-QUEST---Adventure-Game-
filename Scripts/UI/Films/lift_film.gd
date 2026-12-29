class_name LiftFilm
extends "res://Scripts/UI/Films/intro_film.gd"
## The lift ride between the Skybridge Engine and the Particle Lab, as a short film in the prologue's style. The first
## time it has three shots over the lines of story.gd's "Z2L6.ride": the car leaves the rainy Vale; high over the gorge
## the rain turns to snow and night falls; the car stops below the Laboratory and its last light goes out. Any later
## trip is one shot over the gorge, "crossing.lab" or, the other way, "crossing.engine". world_input.gd owns the pages;
## connected_world.gd moves the explorer when the last page is turned.
const FIRST := "Z2L6.ride"
const RIDE := [
	{"still": 5.4, "cues": [[1.0, "valve"], [1.7, "vent"]]},
	{"still": 7.4, "cues": []},
	{
		"still": 4.4,
		"cues": [
			[2.9, "valve"],
			[4.6, "step_snow0"],
			[5.1, "step_snow1"],
			[5.6, "step_snow2"],
			[6.1, "step_snow0"],
			[8.3, "freeze_complete"]
		]
	},
]
const TRIP := [{"still": 4.4, "cues": []}]

## How far the floor of the car swings in each of the eight frames (build_ride.lua has the same row).
const SWING := [0, 1, 2, 1, 0, -1, -2, -1]
const BEAT := 0.26

## From the cable to the middle of the car's 128x112 cell, and to the boards the people stand on.
const CAR := Vector2(0, 48)
const BOARDS := 83.0
const MIDDLE_PLACE := -8.0
const PIP_PLACE := 22.0
const WIRE := 17.0 # the cable's height at a landing
const COLD := Color(0.8, 0.85, 1.0)
const DARK := Color(0.66, 0.72, 0.96)

## Shot 1.
const AWAY := 1.7
const YARD_STOP := 128.0
const CLIMB := 0.07

## Shot 2: the rain ends and the snow begins.
const WET_END := 1.5
const NIGHT_AT := 8.5
const SLOPE := 0.11
const NEAR := 46.0

## Shot 3.
const STOP_AT := 3.2
const LAB_STOP := 206.0
const OUT_AT := 4.3
const OUT_END := 6.5
const FLICKER := 7.3
const OUT := 8.3

## Which scene plays; set before the first page.
var story_id := FIRST

## Pip is not always near (story_director.gd pip_present).
var with_pip := true

func shots() -> Array:
	return RIDE if story_id == FIRST else TRIP

func loop_kind() -> String:
	return "water_run" if story_id == FIRST and page == 0 else "wind"

func close() -> void:
	var played := visible and not reduced and not replay
	super.close()
	if played:
		_rise_from_dark()

func look() -> float:
	if story_id != FIRST:
		return 0.0
	if page == 0:
		return -0.75 + 1.35 * ease_in_out(time, AWAY + 0.3, AWAY + 7.0)
	if page == 2:
		return -0.5 + 1.3 * ease_in_out(time, 2.2, OUT_END)
	return 0.0

func scene() -> void:
	if story_id != FIRST:
		_trip(story_id == "crossing.engine")
	elif page == 0:
		_leaving()
	elif page == 1:
		_over(clampf((time - WET_END) / (NIGHT_AT - WET_END), 0.0, 1.0), 1.0, true)
	else:
		_arriving()

# ---------------------------------------------------------------- the cable and the car

## The cable passes through `at` and climbs to the right by `slope`, from x to x.
func _wire(at: Vector2, slope: float, from: float, to: float, frosted: bool) -> void:
	var x := from
	while x < to:
		var y := roundf(at.y - (x - at.x) * slope)
		# One level step of the line at a time.
		var next_x := x + 1.0
		while next_x < to and roundf(at.y - (next_x - at.x) * slope) == y:
			next_x += 1.0
		_dot(Vector2(x, y), Vector2(next_x - x, 1), Color("c8dcea") if frosted else Color("7e8886"))
		_dot(Vector2(x, y + 1), Vector2(next_x - x, 1), Color("2b2f3f"))
		x = next_x

## frost is 0, 1 or 2. side is 1 on the way to the Laboratory and -1 on the way back.
func _car(at: Vector2, moving: bool, frost: int, side: float, aboard: bool, tint: Color) -> void:
	var swings := moving and not reduced
	var held := time if swings else 0.0
	_put("story/ride_car_back", "idle_ride" if swings else "idle_still", at + CAR, held, true, tint)
	if aboard:
		var sway := float(SWING[int(time / BEAT) % 8]) if swings else 0.0
		var feet := at + Vector2(sway, BOARDS)
		var lamplit := tint.lerp(Color.WHITE, 0.5)
		_put(
			"cast/explorer",
			"idle_east" if side > 0 else "idle_west",
			feet + Vector2(MIDDLE_PLACE * side, 0),
			time,
			true,
			lamplit
		)
		if with_pip:
			_pip(feet + Vector2(PIP_PLACE * side, -1), 4.0, lamplit)
	# The lamp under the roof keeps its colour at night.
	if tint != Color.WHITE:
		for ring in [[17.0, 0.08], [11.0, 0.12], [7.0, 0.16]]:
			for row in range(-int(ring[0]), int(ring[0]) + 1):
				var half := roundf(sqrt(ring[0] * ring[0] - row * row))
				_dot(at + Vector2(-half, 28 + row), Vector2(half * 2.0, 1), Color(0.96, 0.7, 0.24, ring[1]))
		_dot(at + Vector2(-3, 25), Vector2(6, 5), Color("f5b23c"))
		_dot(at + Vector2(-2, 26), Vector2(3, 3), Color("fff0a3"))
	_put("story/ride_car_front", ("idle_ride%d" if swings else "idle_still%d") % frost, at + CAR, held, true, tint)

func _pip(at: Vector2, hop: float, tint: Color) -> void:
	_put(
		"cast/pip",
		"idle_drop",
		at - Vector2(0, 0.0 if reduced else roundf(absf(sin(time * 3.4)) * hop)),
		time,
		true,
		tint
	)

func _rain(amount: float, wind: float) -> void:
	for i in int(170.0 * amount):
		var fall := 150.0 + _spread(i, 8, 40.0)
		var at := Vector2(
			fposmod(_spread(i, 6, 480.0) - time * wind, 480.0),
			fposmod(_spread(i, 7, 134.0) + time * fall, 134.0) - 4.0
		)
		_dot(at, Vector2(1, 4 if i % 3 else 3), Color("dcefff") if i % 4 == 0 else Color("c8dcea"))

func _snow(amount: float, wind: float) -> void:
	for i in int(80.0 * amount):
		var fall := 14.0 + _spread(i, 8, 14.0)
		_dot(
			Vector2(
				fposmod(_spread(i, 16, 480.0) - time * wind, 480.0),
				fposmod(_spread(i, 17, 134.0) + time * fall, 134.0) - 2.0
			),
			Vector2(2, 2) if i % 5 == 0 else Vector2.ONE,
			Color("fcfdf5")
		)

# ---------------------------------------------------------------- the shots

## Shot 1: rain on the landing. Steam leaves the engine house, the wheel turns, and the car goes out over the gorge.
func _leaving() -> void:
	var run := maxf(0.0, time - AWAY)
	var gone := 178.0 * (ease_in_out(run, -1.5, 9.5) - ease_in_out(0.0, -1.5, 9.5))
	var at := Vector2(YARD_STOP + gone, WIRE - gone * CLIMB)
	_back("story/ride_yard", "idle_back", 0.0)
	_back("story/ride_yard", "idle_land", 0.0)
	# The engine breathes harder once it pulls.
	for i in (4 if time > 1.0 else 2):
		var up := fposmod(time * 0.45 + i * 0.25, 1.0)
		_put(
			"story/intro_wisp",
			"idle_rise",
			Vector2(15.0 + up * 9.0, 26.0 - up * 26.0),
			time + i * 0.3,
			true,
			Color(1, 1, 1, 0.85)
		)
	# Drops jump where they land on the boards and in the puddles.
	for i in 16:
		var beat := fposmod(time * 2.2 + _spread(i, 21, 1.0), 1.0)
		if beat < 0.35:
			var spot := Vector2(
				44.0 + fposmod(_spread(i, 22, 180.0) + floorf(time * 2.2 + _spread(i, 21, 1.0)) * 53.0, 180.0),
				96.0 + _spread(i, 23, 7.0)
			)
			_dot(spot + Vector2(-1.0 - beat * 6.0, -1), Vector2.ONE, Color("dcefff"))
			_dot(spot + Vector2(1.0 + beat * 6.0, -1), Vector2.ONE, Color("dcefff"))
	_wire(Vector2(YARD_STOP, WIRE), CLIMB, 70.0, 480.0, false)
	_car(at, run > 0.3, 0, 1.0, true, Color.WHITE)
	# Water runs off the roof's two ends.
	for end in [-52.0, 51.0]:
		for i in 3:
			_dot(at + Vector2(end, 21.0 + fposmod(time * 70.0 + i * 24.0, 72.0)), Vector2(1, 3), Color("b4f5e3"))
	_rain(1.0, 24.0)

## Shot 2, and every later trip: the rock towers slide by below. k runs from 0 (rain, the Vale) to 1 (snow, night).
func _over(k: float, side: float, first: bool) -> void:
	var eased := smoothstep(0.0, 1.0, k)
	var tint := Color.WHITE.lerp(DARK, ceilf(eased * 4.0) / 4.0)
	var step := roundi(eased * 8.0)
	_back("story/ride_sky", "idle_%d" % roundi(eased * 23.0), 0.0)
	# The way back runs over the same rocks, so it starts far along and comes home.
	var way := time if side > 0 else 9.0 - time
	for i in 4:
		var x := fposmod(_spread(i, 31, 620.0) - way * (9.0 + i * 2.0), 620.0) - 70.0
		_put("story/ride_cloud", "idle_night" if eased > 0.55 else "idle_wet", Vector2(x, 20.0 + i * 15.0), 0.0)
	_rocks("story/ride_far", way * 13.0, step, 0.0)
	# The mast slides under the cable, and the car rolls over its wheels.
	var from := fposmod(420.0 - way * NEAR, 760.0) - 60.0
	var wire := Vector2(240, 15)
	_put("story/ride_pylon", "idle", Vector2(from, wire.y - (from - wire.x) * SLOPE + 86.0), 0.0, true, tint)
	_wire(wire, SLOPE, 0.0, 480.0, eased > 0.55)
	_rocks("story/ride_near", way * NEAR, step, 6.0 * eased)
	_car(wire, true, 0 if eased < 0.45 else (1 if eased < 0.8 else 2), side, true, tint)
	var wet := clampf(1.0 - k / 0.5, 0.0, 1.0)
	_rain(wet, 40.0 * side)
	_snow(clampf((k - 0.3) / 0.5, 0.0, 1.0), (46.0 if first else 40.0) * side)

func _rocks(key: String, gone: float, step: int, down: float) -> void:
	var x := -fposmod(roundf(gone), ART.x)
	for copy in 2:
		_put(key, "idle_%d" % step, ART / 2.0 + Vector2(x + copy * ART.x, roundf(down)), 0.0)

## Shot 3: the car stops below the Laboratory. The explorer steps out into the snow and looks up; the last window dies.
func _arriving() -> void:
	var left := maxf(0.0, 1.0 - time / STOP_AT)
	var at := Vector2(LAB_STOP - 190.0 * left * left, WIRE + 190.0 * left * left * CLIMB)
	_back("story/ride_lab", "idle_back", 0.0)
	_back("story/ride_lab", "idle_land", 0.0)
	var lit := time < FLICKER or (time < OUT and int(time * 11.0) % 3 == 0)
	if lit:
		_back("story/ride_lab", "idle_light", 0.0)
	_wire(Vector2(LAB_STOP, WIRE), CLIMB, 0.0, 276.0, true)
	var inside := time < OUT_AT
	_car(at, time < STOP_AT - 0.3, 2, 1.0, inside, DARK)
	if not inside:
		var walk: Dictionary = _sheet("cast/explorer").clips["walk_east"]
		var speed := 36.0 / float(walk.length) # One walk loop covers 36 pixels.
		var walked := (minf(time, OUT_END) - OUT_AT) * speed
		var feet := Vector2(LAB_STOP + MIDDLE_PLACE + walked, 100.0 + 10.0 * ease_in_out(time, OUT_AT + 0.6, OUT_END))
		if walked > 30.0:
			_shadow(feet)
		_put("cast/explorer", "walk_east" if time < OUT_END else "idle_north_east", feet, time - OUT_AT, true, COLD)
		if with_pip:
			# Pip hurries ahead and waits.
			var ahead := minf(walked * 1.25, (OUT_END - OUT_AT) * speed + 8.0)
			_pip(Vector2(LAB_STOP + PIP_PLACE + ahead, feet.y + 1.0), 6.0 if time < OUT_END else 2.0, COLD)
	if time >= OUT:
		_shade(Color(NIGHT, 0.22 * ceilf(ease_in_out(time, OUT, OUT + 1.2) * 4.0) / 4.0))
	_snow(0.9, 10.0)

## Any later trip: over the gorge, from the rain to the snow or back.
func _trip(back: bool) -> void:
	var there := clampf((time - 0.8) / 6.0, 0.0, 1.0)
	_over(1.0 - there if back else there, -1.0 if back else 1.0, false)
