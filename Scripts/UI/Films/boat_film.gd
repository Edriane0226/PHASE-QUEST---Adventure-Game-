class_name BoatFilm
extends "res://Scripts/UI/Films/intro_film.gd"
## The boat crossing between the Frozen Dock and the Sunlit Landing, as a short film in the prologue's style. The first
## time it has three shots over the lines of story.gd's "Z1L6.voyage": the boat leaves the dock as the Hush closes over
## it; the sea turns from ice to warm water; the boat lands in the Vale and Finn walks away. Any later trip is one shot
## of open sea, "crossing.vale" or, the other way, "crossing.dock". world_input.gd owns the pages; connected_world.gd
## moves the explorer when the last page is turned.
const CROSSING := [
	{"still": 6.0, "cues": [[0.9, "valve"], [5.2, "freeze_complete"]]},
	{"still": 5.6, "cues": []},
	{"still": 9.0, "cues": [[3.4, "valve"], [5.3, "step_snow0"]]},
]
const TRIP := [{"still": 4.6, "cues": []}]

## The boat's wave: how far its ends rise and fall in each of the eight frames (build_voyage.lua has the same row).
const PITCH := [0, 1, 2, 1, 0, -1, -2, -1]
const WAVE := 0.26
const HALF := 78.0 # half the hull
const LINE := 106.0 # the water line in the picture

## The boat's cell is 208x112; its water line stands at (104, 100).
const BOAT_PIVOT := Vector2(0, -44)

## Places on board, from the middle of the hull at the water line.
const TILLER := Vector2(-54, -7)
const MIDSHIP := Vector2(-6, -7)
const BOW := Vector2(50, -21)
const FORE := Vector2(44, -8)
const STERN := Vector2(-46, -19)
const SEA := 240.0

## Shot 1.
const RAISE := 0.9
const AWAY := 1.9

## Shot 2: the cold ends and the warm sea begins.
const COLD_END := 2.0
const WARM := 9.0

## Shot 3.
const LAND_AT := 3.4
const LEAP := 4.5
const LEAP_END := 5.3
const WALK_AT := 6.4
const BEACH := 252.0
const TRAIL := [
	Vector2(398, 103), Vector2(428, 96), Vector2(446, 88), Vector2(430, 80), Vector2(400, 74),
	Vector2(384, 67), Vector2(396, 60)
]
const FLOES := [
	[40.0, 4, 93.0], [150.0, 3, 89.0], [262.0, 4, 97.0], [350.0, 3, 92.0], [452.0, 3, 96.0], [540.0, 2, 90.0],
	[616.0, 2, 97.0], [700.0, 2, 92.0], [790.0, 1, 95.0], [880.0, 1, 90.0]
]

## Which scene plays; set before the first page.
var story_id := "Z1L6.voyage"

## Pip is not always near (story_director.gd pip_present).
var with_pip := true

func shots() -> Array:
	return CROSSING if story_id == "Z1L6.voyage" else TRIP

func loop_kind() -> String:
	return "wind" if story_id == "Z1L6.voyage" and page == 0 and time < 7.0 else "water_run"

func close() -> void:
	var played := visible and not reduced and not replay
	super.close()
	if played:
		_rise_from_dark()

func look() -> float:
	if story_id != "Z1L6.voyage":
		return 0.0
	if page == 0:
		return -0.8 + 1.5 * ease_in_out(time, AWAY + 0.4, AWAY + 6.5)
	if page == 2:
		return -0.5 + 1.2 * ease_in_out(time, 0.8, LAND_AT + 0.8)
	return 0.0

func scene() -> void:
	if story_id != "Z1L6.voyage":
		_trip(story_id == "crossing.dock")
	elif page == 0:
		_leaving()
	elif page == 1:
		_open_sea()
	else:
		_landing()

# ---------------------------------------------------------------- the sea and the boat

## A band of water: it wraps on x and drifts left by `gone` art pixels. warmth runs from 0 (cold) to 1.
func _sea(kind: String, y: float, gone: float, warmth: float) -> void:
	var clip := "idle_%s%d" % [kind, roundi(clampf(warmth, 0.0, 1.0) * 4.0)]
	var x := -fposmod(roundf(gone), SEA)
	while x < ART.x:
		_put("story/voyage_sea", clip, Vector2(x, y) + Vector2(SEA / 2.0, 15), time)
		x += SEA

func _pitch() -> int:
	return PITCH[int(time / WAVE) % 8] if not reduced else 0

## Where a thing on board is now: it rises and falls with its own part of the hull.
func _aboard(at: Vector2, place: Vector2, side: float, calm: bool) -> Vector2:
	var tilt := 0.0 if calm else floorf(_pitch() * place.x / HALF + 0.5)
	return at + Vector2(place.x * side, place.y + tilt)

func _flip(at: float) -> void:
	stage.draw_set_transform(Vector2(at * _scale * 2.0 - _pan * 2.0, 0), 0.0, Vector2(-1, 1))

## The boat with everyone in it. sail is "sail", "furled", "raise" or "drop"; since: when a raise or drop began.
## side is 1 when it sails right and -1 when it sails left. The boat is flipped; the people have their own pictures.
## crew: "explorer" and "finn" are places on board, "pip" is a place and the height of a hop, "looks" turns the explorer.
func _boat(at: Vector2, sail: String, since: float, side: float, crew: Dictionary, moving: bool) -> void:
	var calm := sail in ["raise", "drop"]
	if side < 0:
		_flip(at.x)
	if moving:
		_put("story/voyage_foam", "idle_wake", at + Vector2(-112, 0), time)
	match sail:
		"raise":
			_put("story/voyage_boat_back", "to_sail_from_furled", at + BOAT_PIVOT, time - since, false)
		"drop":
			_put("story/voyage_boat_back", "to_furled_from_sail", at + BOAT_PIVOT, time - since, false)
		_:
			_put("story/voyage_boat_back", "idle_" + sail, at + BOAT_PIVOT, 0.0 if reduced else time)
	stage.draw_set_transform(Vector2.ZERO)
	var facing := "east" if side > 0 else "west"
	if crew.has("finn"):
		_put("cast/finn_unhooded", "idle_" + facing, _aboard(at, crew.finn, side, calm), time)
	_put("cast/explorer", "idle_" + str(crew.get("looks", facing)), _aboard(at, crew.explorer, side, calm), time)
	if crew.has("pip"):
		var hop := 0.0 if reduced else roundf(absf(sin(time * 3.4)) * float(crew.pip[1]))
		if side < 0:
			_flip(at.x)
		_put("cast/pip", "idle_drop", _aboard(at, crew.pip[0] - Vector2(0, hop), 1.0, calm), time)
		stage.draw_set_transform(Vector2.ZERO)
	if side < 0:
		_flip(at.x)
	_put("story/voyage_boat_front", "idle_level" if calm else "idle_ride", at + BOAT_PIVOT, 0.0 if reduced else time)
	if moving:
		_put("story/voyage_foam", "idle_bow", at + Vector2(58, -3), time)
	stage.draw_set_transform(Vector2.ZERO)

func _snow(amount: float, wind: float) -> void:
	for i in int(70.0 * amount):
		var fall := 16.0 + _spread(i, 8, 14.0)
		_dot(
			Vector2(
				fposmod(_spread(i, 6, 480.0) - time * wind, 480.0),
				fposmod(_spread(i, 7, 130.0) + time * fall, 132.0) - 2.0
			),
			Vector2(2, 2) if i % 5 == 0 else Vector2.ONE,
			Color("fcfdf5")
		)

func _gulls(from: float, step: float) -> void:
	for i in 3:
		var x := 520.0 - (time - from) * (16.0 + i * 3.0) + i * 34.0 + step
		_put("story/voyage_gull", "idle_fly", Vector2(x, 30.0 + i * 9.0 + 3.0 * sin(time * 0.9 + i)), time + i * 0.19)

# ---------------------------------------------------------------- the shots

## Shot 1: the sail goes up, the boat leaves the quay, and the Hush closes over the dock behind it.
func _leaving() -> void:
	var run := maxf(0.0, time - AWAY)
	# It gathers way slowly and then keeps its place in the picture.
	var at := Vector2(152.0 + 200.0 * ease_in_out(run, -1.5, 9.0) - 200.0 * ease_in_out(0.0, -1.5, 9.0), LINE)
	_back("story/voyage_dock", "idle_back", 0.0)
	_sea("far", 78, time * 2.0, 0.0)
	_sea("mid", 88, time * 4.0, 0.0)
	_back("story/voyage_dock", "idle_quay", 0.0)
	for f: Array in [[300.0, 3, 92.0], [396.0, 4, 96.0], [452.0, 2, 89.0]]:
		_put(
			"story/voyage_floe",
			"idle_%d" % f[1],
			Vector2(f[0] - run * 3.0, f[2] + roundf(sin(time * 1.6 + f[0]))),
			0.0
		)
	# The bank rolls in from the left end of the quay.
	var rolled := ease_in_out(time, 2.0, 9.0)
	_put("story/voyage_hush", "idle", Vector2(-215.0 + 285.0 * rolled, 65), 0.0)
	_sea("near", 102, time * 8.0, 0.0)
	var sail := "furled" if time < RAISE else ("raise" if time < RAISE + 0.88 else "sail")
	_boat(
		at,
		sail,
		RAISE,
		1.0,
		{"finn": TILLER, "explorer": MIDSHIP, "pip": [BOW, 3.0], "looks": "west" if time > 4.4 else "east"},
		run > 0.4
	)
	_snow(1.0, 14.0)

## Shot 2: snow, grey water and ice floes fall behind; the ice gets smaller and the sea turns warm.
func _open_sea() -> void:
	_crossing(
		clampf((time - COLD_END) / (WARM - COLD_END), 0.0, 1.0),
		1.0,
		{"finn": TILLER, "explorer": MIDSHIP, "pip": [BOW, 5.0]}
	)
	if time > 7.0:
		_gulls(7.0, 0.0)

func _crossing(warmth: float, side: float, crew: Dictionary) -> void:
	var gone := time * side
	var eased := smoothstep(0.0, 1.0, warmth)
	_put("story/voyage_sky", "idle", Vector2(400.0 - roundf(320.0 * eased), 40), 0.0)
	_sea("far", 78, gone * 7.0, eased)
	_sea("mid", 88, gone * 18.0, eased)
	# A floe each 90 pixels or so of the way; the ones nearer the Vale have melted down. The way back is the same way.
	var way := time if side > 0 else 9.0 - time
	for f: Array in FLOES:
		var x: float = f[0] + 60.0 - way * 58.0
		if x > -40.0 and x < 520.0:
			_put("story/voyage_floe", "idle_%d" % f[1], Vector2(x, f[2] + roundf(sin(time * 1.6 + f[0]))), 0.0)
	_sea("near", 102, gone * 46.0, eased)
	_boat(Vector2(240, LINE), "sail", 0.0, side, crew, true)
	if warmth < 0.7:
		_snow(1.0 - warmth / 0.7, 50.0 * side)

## Shot 3: the boat slides up to the beach. Finn is out before the sail is down, and walks away up the path.
func _landing() -> void:
	var left := maxf(0.0, 1.0 - time / LAND_AT)
	var at := Vector2(BEACH - 190.0 * left * left, LINE)
	_back("story/voyage_shore", "idle_back", 0.0)
	_sea("far", 78, time * 3.0, 1.0)
	_sea("mid", 88, time * 6.0, 1.0)
	_sea("near", 102, time * 10.0, 1.0)
	_back("story/voyage_shore", "idle_land", 0.0)
	_gulls(-8.0, 0.0)
	if time > WALK_AT:
		_far_finn((time - WALK_AT) * 9.0)
	var crew := {"explorer": MIDSHIP, "pip": [STERN, 2.0 if time < LAND_AT else 7.0]}
	if time < LEAP:
		crew["finn"] = FORE
	var down := LAND_AT - 0.4
	_boat(
		at,
		"sail" if time < down else ("drop" if time < down + 0.72 else "furled"),
		down,
		1.0,
		crew,
		time < LAND_AT - 0.6
	)
	if time >= LEAP and time < LEAP_END:
		var t := (time - LEAP) / (LEAP_END - LEAP)
		_put(
			"cast/finn_unhooded",
			"idle_east",
			Vector2(lerpf(at.x + FORE.x, 404.0, t), lerpf(LINE + FORE.y, 132.0, t) - 34.0 * sin(PI * t)),
			0.0
		)
	_back("story/voyage_shore", "idle_reeds", 0.0)

func _far_finn(walked: float) -> void:
	for i in range(1, TRAIL.size()):
		var span: float = TRAIL[i - 1].distance_to(TRAIL[i])
		if walked <= span:
			_put("story/voyage_walker", "idle_walk", TRAIL[i - 1].lerp(TRAIL[i], walked / span) - Vector2(0, 6), time)
			return
		walked -= span

## Any later trip: open sea, from the snow to the Vale or back, with the explorer at the tiller.
func _trip(back: bool) -> void:
	var there := clampf((time - 0.8) / 6.0, 0.0, 1.0)
	var crew := {"explorer": TILLER}
	if with_pip:
		crew["pip"] = [BOW, 5.0]
	_crossing(1.0 - there if back else there, -1.0 if back else 1.0, crew)
